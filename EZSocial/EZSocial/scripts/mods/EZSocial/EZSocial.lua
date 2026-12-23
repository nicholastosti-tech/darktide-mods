-- EZSocial: tells you what the game leaves out about friends and Strike Team invites, and makes the
-- Social menu more dependable. Client side only.
-- Own code. Hooks the game's own social functions; sends nothing new to anyone.
-- Invite tracking, request news and the Status screen's rows are in EZSocial_status.lua.

local mod = get_mod("EZSocial")

local Promise = require("scripts/foundation/utilities/promise")
local BackendUtilities = require("scripts/foundation/managers/backend/utilities/backend_utilities")

local LIST_RETRY_DELAY = 10      -- seconds before re-trying a friends lookup that failed
local BLOCKED_BACKOFF = 20       -- seconds between blocked-list lookups after a failure
local REFRESH_COOLDOWN = 5       -- seconds between manual refreshes
local REFRESH_SLOW = 2           -- say "refreshing" only when the answer takes this long
local REFRESH_TIMEOUT = 45       -- stop waiting for a refresh that never answers
local REQUEST_HOLD = 60           -- a friend request with no answer blocks a repeat this long
local PROFILE_TTL = 1800         -- seconds an Xbox profile stays saved
local PROFILE_BATCH_WINDOW = 0.5 -- seconds to gather Xbox lookups into one call
local PROFILE_MAX_HOLD = 30      -- longest a lookup waits for call budget
local PROFILE_TIMEOUT = 20        -- give up on an Xbox lookup that never answers
local PROFILE_BATCH_IDS = 50     -- most players in one merged call
local PROFILE_BURST_MAX = 8      -- game limit is 10 calls per 15 s
local PROFILE_SUSTAIN_MAX = 25   -- game limit is 30 calls per 300 s
local BURST_TIME = 15
local SUSTAIN_TIME = 300

local function now()
	return Application.time_since_launch()
end

local function notify(text, is_alert)
	if not Managers.event then
		return
	end

	if is_alert then
		Managers.event:trigger("event_add_notification_message", "alert", { text = text })
	else
		Managers.event:trigger("event_add_notification_message", "default", text)
	end
end

local function error_text(err)
	if type(err) == "table" and err.code ~= nil then
		return mod:localize("err_server", tostring(err.code))
	end

	return mod:localize("err_unknown")
end

local function notify_failure(loc_key, err, hint)
	if mod:is_enabled() and mod:get("notify_failures") then
		notify(mod:localize(loc_key, error_text(err)) .. (hint or ""), true)
	end
end

local function social_service()
	return Managers.data_service and Managers.data_service.social
end

local list_error = nil    -- { err = ... } when the last lookup failed

mod.shared = {
	now = now,
	notify = notify,
	social_service = social_service,
	list_failed = function ()
		return list_error ~= nil
	end,
}

local Status = mod:io_dofile("EZSocial/scripts/mods/EZSocial/EZSocial_status")

mod.status = Status

-- ---------------------------------------------------------------------------
-- Friend counts, read from the friends answer the game already asks for
-- ---------------------------------------------------------------------------

local friend_counts = nil -- { friends, received, sent, max } from the last good answer
local counts_logged = nil
local fetch_id = 0        -- only the newest lookup may change the two values above
local expired_fetch = 0   -- lookups up to this id were given up on: their late answers are thrown away

local function record_counts(body)
	local list = type(body) == "table" and body.friends

	-- Not a real list: the old numbers no longer say anything about now.
	if type(list) ~= "table" then
		friend_counts = nil
		list_error = {}

		return
	end

	local counts = { friends = 0, received = 0, sent = 0, max = tonumber(body.maxFriends) }

	for i = 1, #list do
		local status = list[i].status

		if status == "friend" then
			counts.friends = counts.friends + 1
		elseif status == "invite" then
			counts.received = counts.received + 1
		elseif status == "invited" then
			counts.sent = counts.sent + 1
		end
	end

	friend_counts = counts

	local line = string.format("friends %d, max %s, received %d, sent %d, entries %d", counts.friends, tostring(counts.max), counts.received, counts.sent, #list)

	if line ~= counts_logged then
		counts_logged = line

		mod:info("Friends list: %s", line)
	end

	Status.record_friends(list)
end

local function backend_fetch_friends_hook(func, self)
	fetch_id = fetch_id + 1

	local id = fetch_id

	return func(self):next(function (body)
		-- The game would write this old answer into the live player data, over newer answers.
		if id <= expired_fetch then
			return Promise.rejected("EZ Social: answer came too late")
		end

		if id == fetch_id then
			list_error = nil

			record_counts(body)
		end

		return body
	end, function (err)
		if id == fetch_id and id > expired_fetch then
			list_error = { err = err }
			friend_counts = nil
		end

		return Promise.rejected(err)
	end)
end

-- Extra sentence for a failed send or accept. Only said when the numbers fit.
local function full_list_hint()
	local counts = friend_counts

	if not counts or not counts.max or counts.max <= 0 then
		return ""
	end

	if counts.friends >= counts.max then
		return " " .. mod:localize("hint_list_full", counts.friends, counts.max)
	end

	local total = counts.friends + counts.received + counts.sent

	if total >= counts.max then
		return " " .. mod:localize("hint_pending_full", total, counts.max)
	end

	return ""
end

-- ---------------------------------------------------------------------------
-- Friend requests
-- The game shares one options table between "send request" and "unfriend" and
-- reads it later, so two quick actions can go out with the wrong method. Each
-- call here gets its own table. Failures are shown instead of only logged.
-- No retry here: the game already retries server errors five times.
-- ---------------------------------------------------------------------------

local FAIL_KEYS = {
	POST = "msg_request_failed",
	PUT = "msg_accept_failed",
	PATCH = "msg_decline_failed",
	DELETE = "msg_cancel_failed",
}
local SUCCESS_KEYS = {
	POST = "msg_request_sent",
	PUT = "msg_request_accepted",
}

local function friend_request(account_id, method)
	local options = { method = method }

	return BackendUtilities.make_account_title_request("friends", BackendUtilities.url_builder(account_id):path("/invite"), options, nil, "social"):next(function (data)
		return data.body
	end)
end

-- After a failed cancel or unfriend the game keeps showing the player as gone.
-- Asking for the list again shows what the server really has.
local function reload_lists()
	local service = social_service()

	if service and mod:is_enabled() then
		service._friends_list_has_changed = true
		service._friend_invites_has_changed = true
	end
end

local requests_in_flight = {}

local function send_friend_request_hook(func, self, account_id, method)
	method = method or "POST"

	-- The game keeps retrying for about 15 seconds. Pressing the same button
	-- again in that time must not start a second round of retries.
	local flight_key = method .. ":" .. tostring(account_id)
	local running = requests_in_flight[flight_key]

	if running and running.promise:is_pending() and now() - running.t < REQUEST_HOLD then
		return running.promise
	end

	local flight = { t = now() }
	local session = Status.session

	-- A late answer must not clear a newer request's entry.
	local function landed()
		if requests_in_flight[flight_key] == flight then
			requests_in_flight[flight_key] = nil
		end
	end

	-- Known before the answer, so a list that arrives first does not report it as news.
	if method == "DELETE" then
		Status.own_request(account_id, method)
	end

	local promise = friend_request(account_id, method):next(function (body)
		landed()

		if session ~= Status.session then
			return body
		end

		if method == "POST" then
			Status.own_request(account_id, method)
		end

		local key = SUCCESS_KEYS[method]

		if key and mod:is_enabled() and mod:get("notify_success") then
			notify(mod:localize(key), false)
		end

		return body
	end, function (err)
		landed()

		if session ~= Status.session then
			return Promise.rejected(err)
		end

		Status.own_request(account_id, method, true)
		reload_lists()
		notify_failure(FAIL_KEYS[method] or "msg_request_failed", err, (method == "POST" or method == "PUT") and full_list_hint())

		return Promise.rejected(err)
	end)

	flight.promise = promise
	requests_in_flight[flight_key] = flight

	return promise
end

local function unfriend_player_hook(func, self, account_id)
	local options = { method = "DELETE" }
	local session = Status.session

	return BackendUtilities.make_account_title_request("friends", BackendUtilities.url_builder(account_id), options, nil, "social"):next(function (data)
		return data.body
	end, function (err)
		if session == Status.session then
			reload_lists()
			notify_failure("msg_unfriend_failed", err)
		end

		return Promise.rejected(err)
	end)
end

-- ---------------------------------------------------------------------------
-- Friends and blocked lists: keep the last good list when a lookup fails
-- ---------------------------------------------------------------------------

local list_retry_at = nil
local blocked_backoff_until = 0
local blocked_failed_promise = nil -- the lookup that started the backoff

local function keep_last(self, field, friends, session)
	-- Asked before a sign-in: may be another account's list.
	if session ~= Status.session then
		return friends
	end

	if friends then
		self[field] = friends

		return friends
	end

	local last = self[field]

	if last and mod:get("keep_last_list") then
		-- The game would otherwise mark the list as fine and stop asking.
		-- Keep the earliest retry time: this runs on every menu poll.
		list_retry_at = list_retry_at or now() + LIST_RETRY_DELAY

		return last
	end

	return friends
end

local function fetch_platform_friends_hook(func, self)
	local session = Status.session

	return func(self):next(function (friends)
		return keep_last(self, "_ezs_last_platform_friends", friends, session)
	end)
end

local function fetch_fatshark_friends_hook(func, self, force_update)
	local cached = self._fatshark_friends_promise

	if cached and cached:is_canceled() then
		self._friends_list_has_changed = true
	end

	local session = Status.session

	return func(self, force_update):next(function (friends)
		-- The game never fills in this number, so its own "friends list is full"
		-- check on the Accept button can never trigger.
		-- Without fresh numbers it goes back to the game's own 0, which never blocks Accept.
		if mod:is_enabled() then
			self._num_fatshark_friends = friend_counts and friend_counts.max and friend_counts.friends or 0
		end

		return keep_last(self, "_ezs_last_fatshark_friends", friends, session)
	end)
end

local function fetch_friends_hook(func, self, force_update)
	local cached = self._friends_list_promise

	if cached and cached:is_canceled() then
		self._friends_list_has_changed = true
	end

	return func(self, force_update)
end

local function fetch_friend_invites_hook(func, self, force_update)
	local cached = self._friend_invites_promise

	if cached and cached:is_canceled() then
		self._friend_invites_has_changed = true
	end

	return func(self, force_update)
end

local function fetch_blocked_accounts_hook(func, self, force_update, skip_platform)
	local cached = self._blocked_accounts_list_promise

	if cached and cached:is_canceled() then
		self._blocked_accounts_list_changed = true
	elseif cached and not force_update and cached == blocked_failed_promise and mod:get("keep_last_list") and now() < blocked_backoff_until then
		-- That lookup just failed. Do not hammer the server every two seconds.
		return cached
	end

	local promise = func(self, force_update, skip_platform)

	if promise ~= cached and promise then
		promise:catch(function ()
			blocked_failed_promise = promise
			blocked_backoff_until = now() + BLOCKED_BACKOFF
		end)
	end

	return promise
end

local function fetch_blocked_players_hook(func, self, force_update)
	return func(self, force_update):catch(function (err)
		if mod:get("keep_last_list") then
			-- Without this a blocked-list failure also stops the friends list.
			return self._blocked_players_list or {}
		end

		return Promise.rejected(err)
	end)
end

-- ---------------------------------------------------------------------------
-- Strike Team invite to a same-platform Xbox / PlayStation friend
-- ---------------------------------------------------------------------------

local function invite_code_hook(func, self, platform, platform_user_id)
	if not self._standing_invite_code and mod:get("notify_failures") then
		notify(mod:localize("msg_invite_not_ready"), true)
	end

	local promise = func(self, platform, platform_user_id)

	Status.watch_invite_code(platform, promise)

	return promise
end

-- ---------------------------------------------------------------------------
-- Xbox profile lookups (names and avatars)
-- The game may make 30 lookups per 5 minutes and then every lookup fails. It
-- spends them on many tiny calls and asks for the same players again. Lookups
-- are saved for the session and gathered into fewer, bigger calls.
-- ---------------------------------------------------------------------------

local profile_cache = {}
local profile_queue = {}     -- waiting requests, oldest first
local profile_batch = nil    -- the one call in flight
local profile_call_times = {}
local profile_orig = nil

-- Copies saved profiles into the waiter, so one that expires while the waiter
-- is queued cannot go missing from its answer. Returns the ids still needed.
local function fill_from_cache(waiter, t)
	local missing = {}

	for i = 1, #waiter.xuids do
		local key = tostring(waiter.xuids[i])

		if not waiter.found[key] then
			local entry = profile_cache[key]

			if entry and t - entry.t < PROFILE_TTL then
				waiter.found[key] = entry.profile
			else
				missing[#missing + 1] = waiter.xuids[i]
			end
		end
	end

	return missing
end

local function waiter_result(waiter)
	local profiles = {}

	for i = 1, #waiter.xuids do
		local profile = waiter.found[tostring(waiter.xuids[i])]

		if profile then
			profiles[#profiles + 1] = profile
		end
	end

	return profiles
end

local function profile_budget_ok(t)
	local burst = 0
	local kept = {}

	for i = 1, #profile_call_times do
		local age = t - profile_call_times[i]

		if age < SUSTAIN_TIME then
			kept[#kept + 1] = profile_call_times[i]

			if age < BURST_TIME then
				burst = burst + 1
			end
		end
	end

	profile_call_times = kept

	return burst < PROFILE_BURST_MAX and #kept < PROFILE_SUSTAIN_MAX
end

-- Runs once per batch. A late answer after a timeout finds batch.done set.
local function finish_batch(batch, err, timed_out)
	if batch.done then
		return
	end

	batch.done = true

	if profile_batch == batch then
		profile_batch = nil
	end

	local waiters = batch.waiters
	local merged = #waiters > 1
	local requeued = 0

	for i = 1, #waiters do
		local waiter = waiters[i]
		local incomplete = err == nil and #fill_from_cache(waiter, now()) > 0

		if merged and not timed_out and (err ~= nil or incomplete) then
			-- A merged call must never do worse than the game's own separate
			-- calls: ask once more, alone, for whatever this one still needs.
			requeued = requeued + 1
			waiter.solo = true
			waiter.t = now()
			table.insert(profile_queue, requeued, waiter)
		elseif err == nil then
			-- Alone and still incomplete: Xbox does not know that player. The
			-- game accepts such an answer, so it is passed on unchanged.
			waiter.promise:resolve(waiter_result(waiter))
		else
			waiter.promise:reject(err)
		end
	end
end

local function send_batch(waiters, ids, t)
	local batch = { waiters = waiters, deadline = t + PROFILE_TIMEOUT }

	profile_batch = batch
	profile_call_times[#profile_call_times + 1] = t

	local ok, promise = pcall(profile_orig, ids)

	if not ok or not promise then
		finish_batch(batch, { message = "EZSocial: profile lookup could not start" })

		return
	end

	promise:next(function (profiles)
		-- Timed out earlier: a newer answer may already be saved.
		if batch.done then
			return
		end

		local done_at = now()

		profiles = profiles or {}

		-- Drop expired entries so a long session does not keep them all.
		for key, entry in pairs(profile_cache) do
			if done_at - entry.t >= PROFILE_TTL then
				profile_cache[key] = nil
			end
		end

		for i = 1, #profiles do
			local profile = profiles[i]

			if profile and profile.xuid ~= nil then
				profile_cache[tostring(profile.xuid)] = { profile = profile, t = done_at }
			end
		end

		finish_batch(batch, nil)
	end, function (err)
		finish_batch(batch, err == nil and { message = "EZSocial: profile lookup failed" } or err)
	end)
end

local function get_user_profiles_hook(func, xuids)
	profile_orig = func

	if type(xuids) ~= "table" or not mod:get("profile_cache") then
		return func(xuids)
	end

	local t = now()
	local waiter = { xuids = {}, found = {}, t = t }

	for i = 1, #xuids do
		waiter.xuids[i] = xuids[i]
	end

	if #fill_from_cache(waiter, t) == 0 then
		return Promise.resolved(waiter_result(waiter))
	end

	waiter.promise = Promise:new()
	profile_queue[#profile_queue + 1] = waiter

	return waiter.promise
end

local function update_profiles()
	local t = now()

	if profile_batch then
		if t < profile_batch.deadline then
			return
		end

		finish_batch(profile_batch, { message = "EZSocial: profile lookup timed out" }, true)
	end

	local first = profile_queue[1]

	if not first or t - first.t < PROFILE_BATCH_WINDOW then
		return
	end

	if not profile_budget_ok(t) and t - first.t < PROFILE_MAX_HOLD then
		return
	end

	local waiters, ids, seen = {}, {}, {}

	while profile_queue[1] do
		local waiter = profile_queue[1]

		if #waiters > 0 and (waiter.solo or waiters[1].solo) then
			break
		end

		local missing = fill_from_cache(waiter, t)
		local added = 0

		for i = 1, #missing do
			if not seen[tostring(missing[i])] then
				added = added + 1
			end
		end

		-- Only whole requests are merged. One that is bigger than the limit by
		-- itself goes out alone, the same call the game would have made.
		if #waiters > 0 and #ids + added > PROFILE_BATCH_IDS then
			break
		end

		table.remove(profile_queue, 1)

		if #missing == 0 then
			-- An earlier call already brought everything this one needs.
			waiter.promise:resolve(waiter_result(waiter))
		else
			waiters[#waiters + 1] = waiter

			for i = 1, #missing do
				local key = tostring(missing[i])

				if not seen[key] then
					seen[key] = true
					ids[#ids + 1] = missing[i]
				end
			end
		end
	end

	if #waiters > 0 then
		send_batch(waiters, ids, t)
	end
end

-- ---------------------------------------------------------------------------
-- Manual refresh
-- ---------------------------------------------------------------------------

local last_refresh = -math.huge
local refresh_wait = nil -- the refresh still waiting for its answer

-- The game keeps waiting on a Darktide friends lookup that never answers and starts no new one.
-- Answer it the way the game answers a failed lookup: everything waiting on it then finishes by
-- itself, and the next try really asks again. Only the lookup this refresh waited for is given up.
local function release_hung_lookup(wait)
	local lookup = wait.lookup

	if not lookup or not lookup:is_pending() then
		return
	end

	expired_fetch = math.max(expired_fetch, wait.fetch_id)
	friend_counts = nil

	lookup:resolve(nil)

	local service = social_service()

	if service then
		service._friends_list_has_changed = true
		service._friend_invites_has_changed = true
	end
end

local function finish_refresh(wait, failed, err)
	if refresh_wait ~= wait then
		return
	end

	refresh_wait = nil

	if not mod:is_enabled() then
		return
	end

	if list_error or failed then
		notify(mod:localize("msg_refresh_failed", error_text(list_error and list_error.err or err)), true)
	elseif friend_counts and friend_counts.max then
		notify(mod:localize("msg_refresh_counts", friend_counts.friends, friend_counts.max, friend_counts.received, friend_counts.sent), false)
	else
		notify(mod:localize("msg_refresh_done"), false)
	end
end

local function update_refresh()
	local wait = refresh_wait

	if not wait then
		return
	end

	local age = now() - wait.t

	if age >= REFRESH_TIMEOUT then
		refresh_wait = nil

		if mod:is_enabled() then
			release_hung_lookup(wait)
			notify(mod:localize("msg_refresh_failed", mod:localize("err_no_answer")), true)
		end
	elseif age >= REFRESH_SLOW and not wait.told then
		wait.told = true

		if mod:is_enabled() then
			notify(mod:localize("msg_refreshed"), false)
		end
	end
end

mod.refresh_social = function ()
	if not mod:is_enabled() then
		return
	end

	local service = social_service()

	if not service then
		return
	end

	local t = now()

	-- One message per refresh: extra presses are ignored.
	if refresh_wait or t - last_refresh < REFRESH_COOLDOWN then
		return
	end

	last_refresh = t

	if rawget(_G, "IS_GDK") and Managers.account and Managers.account.get_friends then
		pcall(Managers.account.get_friends, Managers.account, true)
	end

	service._friends_list_has_changed = true
	service._friend_invites_has_changed = true
	service._recent_companions_has_changed = true
	service._blocked_accounts_list_changed = true
	blocked_backoff_until = 0
	list_retry_at = nil

	local roster_view = Managers.ui and Managers.ui:view_instance("social_menu_roster_view")

	if roster_view then
		roster_view._refresh_roster_delay = 0
	end

	local wait = { t = t }

	refresh_wait = wait

	-- Ask now, so the hotkey also works while the Social menu is closed.
	local ok, promise = pcall(service.fetch_friends, service)

	if ok and promise then
		-- Still pending means it is the newest lookup: the game never starts a second one beside it.
		wait.lookup = service._fatshark_friends_promise
		wait.fetch_id = fetch_id

		promise:next(function ()
			finish_refresh(wait)
		end, function (err)
			finish_refresh(wait, true, err)
		end)
	else
		refresh_wait = nil

		notify(mod:localize("msg_refresh_failed", mod:localize("err_unknown")), true)
	end
end

-- ---------------------------------------------------------------------------
-- Status screen (a game view, registered the way our Gameplay Achievements menu is)
-- ---------------------------------------------------------------------------

local VIEW_NAME = "ez_social_status_view"
local VIEW_PATH = "EZSocial/scripts/mods/EZSocial/view/ez_social_status_view"

mod:add_require_path(VIEW_PATH)

do
	local sound_ok, UISoundEvents = pcall(require, "scripts/settings/ui/ui_sound_events")
	local enter_sound = sound_ok and UISoundEvents.system_menu_enter
	local exit_sound = sound_ok and UISoundEvents.system_menu_exit

	mod:register_view({
		view_name = VIEW_NAME,
		view_settings = {
			init_view_function = function ()
				return true
			end,
			class = "EZSocialStatusView",
			path = VIEW_PATH,
			package = "packages/ui/views/options_view/options_view",
			state_bound = true,
			load_always = true,
			load_in_hub = true,
			close_on_hotkey_pressed = true,
			disable_game_world = false,
			game_world_blur = 1.1,
			enter_sound_events = enter_sound and { enter_sound } or nil,
			exit_sound_events = exit_sound and { exit_sound } or nil,
		},
		view_transitions = {},
		view_options = {
			close_all = false,
			close_previous = false,
			close_transition_time = nil,
			transition_time = nil,
		},
	})
end

local function status_view_state()
	local ui = Managers.ui

	if not ui then
		return nil
	end

	local ok, active, closing = pcall(function ()
		return ui:view_active(VIEW_NAME), ui:is_view_closing(VIEW_NAME)
	end)

	if ok then
		return ui, active, closing
	end
end

mod.close_status = function ()
	local ui, active, closing = status_view_state()

	if ui and active and not closing then
		pcall(ui.close_view, ui, VIEW_NAME, true)
	end
end

mod.open_status = function ()
	local ui, active, closing = status_view_state()

	if not ui or active or closing or not mod:is_enabled() then
		return
	end

	local players = Managers.player

	-- Nothing to show it over yet: still starting up or loading.
	if ui:view_active("loading_view") or not players or not players:local_player_safe(1) then
		return
	end

	local ok, err = pcall(ui.open_view, ui, VIEW_NAME, nil, false, false, nil, {})

	if not ok then
		mod:error("Status screen could not open: %s", tostring(err))
	end
end

mod.toggle_status = function ()
	local _, active = status_view_state()

	if active then
		mod.close_status()
	else
		mod.open_status()
	end
end

mod:command("social", mod:localize("cmd_social"), function ()
	mod.open_status()
end)

-- ---------------------------------------------------------------------------
-- Refresh and Status buttons in the Social menu
-- ---------------------------------------------------------------------------

mod:add_global_localize_strings({
	loc_ez_social_refresh = {
		en = mod:localize("legend_refresh"),
	},
	loc_ez_social_status = {
		en = mod:localize("legend_status"),
	},
})

local function legend_visible(parent)
	if not mod:is_enabled() then
		return false
	end

	return not parent._active_view_instance or not parent._active_view_instance._popup_menu
end

mod:hook_require("scripts/ui/views/social_menu_view/social_menu_view_definitions", function (definitions)
	local params = definitions and definitions.input_legend_params
	local buttons = params and params.buttons_params

	if not buttons then
		return
	end

	for i = 1, #buttons do
		if buttons[i].on_pressed_callback == "cb_ez_social_refresh_pressed" then
			return
		end
	end

	buttons[#buttons + 1] = {
		alignment = "right_alignment",
		display_name = "loc_ez_social_refresh",
		input_action = "hotkey_item_inspect",
		on_pressed_callback = "cb_ez_social_refresh_pressed",
		visibility_function = legend_visible,
	}
	buttons[#buttons + 1] = {
		alignment = "right_alignment",
		display_name = "loc_ez_social_status",
		input_action = "hotkey_item_sort",
		on_pressed_callback = "cb_ez_social_status_pressed",
		visibility_function = legend_visible,
	}
end)

mod:hook_require("scripts/ui/views/social_menu_view/social_menu_view", function (SocialMenuView)
	SocialMenuView.cb_ez_social_refresh_pressed = function (self)
		if mod:is_enabled() then
			mod.refresh_social()
		end
	end

	SocialMenuView.cb_ez_social_status_pressed = function (self)
		mod.open_status()
	end
end)

-- Forget everything that belongs to one signed-in account. Answers still on their way are dropped too.
local function start_session(service)
	fetch_id = fetch_id + 1
	refresh_wait = nil
	last_refresh = -math.huge
	list_retry_at = nil
	friend_counts = nil
	list_error = nil
	requests_in_flight = {}
	blocked_backoff_until = 0
	blocked_failed_promise = nil

	if service then
		service._ezs_last_platform_friends = nil
		service._ezs_last_fatshark_friends = nil
		-- The game's own starting value: an old full list must not block Accept for the next account.
		service._num_fatshark_friends = 0
	end

	Status.reset()
end

-- ---------------------------------------------------------------------------
-- Hooks
-- ---------------------------------------------------------------------------

mod:hook_require("scripts/backend/social", function (Social)
	mod:hook(Social, "fetch_friends", backend_fetch_friends_hook)
	mod:hook(Social, "send_friend_request", send_friend_request_hook)
	mod:hook(Social, "unfriend_player", unfriend_player_hook)
end)

mod:hook_require("scripts/managers/data_service/services/social_service", function (SocialService)
	mod:hook(SocialService, "_fetch_platform_friends", fetch_platform_friends_hook)
	mod:hook(SocialService, "_fetch_fatshark_friends", fetch_fatshark_friends_hook)
	mod:hook(SocialService, "fetch_friends", fetch_friends_hook)
	mod:hook(SocialService, "fetch_friend_invites", fetch_friend_invites_hook)
	mod:hook(SocialService, "fetch_blocked_accounts", fetch_blocked_accounts_hook)
	mod:hook(SocialService, "fetch_blocked_players", fetch_blocked_players_hook)
	mod:hook(SocialService, "send_party_invite", Status.send_party_invite_hook)
	mod:hook(SocialService, "_event_friend_invite", Status.friend_event_hook)
	mod:hook(SocialService, "_event_friend_invite_accepted", Status.friend_event_hook)
	mod:hook(SocialService, "on_profile_signed_in", function (func, self, ...)
		-- Another account may be signing in: nothing of the old one may show up for it.
		start_session(self)

		return func(self, ...)
	end)
end)

mod:hook_require("scripts/managers/party_immaterium/party_immaterium_manager", function (PartyImmateriumManager)
	mod:hook(PartyImmateriumManager, "get_invite_code_for_platform_invite", invite_code_hook)
	mod:hook(PartyImmateriumManager, "invite_to_party", Status.invite_to_party_hook)
	mod:hook(PartyImmateriumManager, "_handle_invite_canceled", Status.invite_canceled_hook)
	mod:hook(PartyImmateriumManager, "_handle_invite_timeout", Status.invite_timeout_hook)
	mod:hook(PartyImmateriumManager, "_handle_invite_accepted", Status.invite_accepted_hook)
end)

mod:hook_require("scripts/managers/data_service/services/invites/invites_xbox_live", function (InvitesXboxLive)
	mod:hook(InvitesXboxLive, "send_invite", Status.xbox_send_invite_hook)
end)

mod:hook_require("scripts/foundation/utilities/xbox_live_utils", function (XboxLiveUtils)
	mod:hook(XboxLiveUtils, "get_user_profiles", get_user_profiles_hook)
end)

-- ---------------------------------------------------------------------------
-- Per-frame work
-- ---------------------------------------------------------------------------

mod.update = function (dt)
	-- Also runs while the mod is off, so queued lookups still get answered.
	update_profiles()
	update_refresh()
	Status.update()

	if not list_retry_at or now() < list_retry_at then
		return
	end

	if not mod:is_enabled() then
		list_retry_at = nil

		return
	end

	local service = social_service()
	local pending = service and service._friends_list_promise

	-- A lookup still running would clear the flags again when it finishes.
	if pending and pending:is_pending() then
		return
	end

	list_retry_at = nil

	if service then
		service._friends_list_has_changed = true
		service._friend_invites_has_changed = true
	end
end

mod.on_disabled = function ()
	start_session(social_service())
	mod.close_status()
end

-- Mods reloading: never leave a lookup hanging.
mod.on_unload = function ()
	local err = { message = "EZSocial: mod unloaded" }

	if profile_batch then
		finish_batch(profile_batch, err, true)
	end

	for i = 1, #profile_queue do
		profile_queue[i].promise:reject(err)
	end

	profile_queue = {}
end
