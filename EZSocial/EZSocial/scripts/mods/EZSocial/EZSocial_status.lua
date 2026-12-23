-- EZ Social, the "in the know" part: what happened to each Strike Team invite you sent, news about
-- friend requests, and the rows of the Status screen. Own code.
-- It only reads what the game already knows and never sends an invite or a request of its own.

local mod = get_mod("EZSocial")
local shared = mod.shared
local now, notify, social_service = shared.now, shared.notify, shared.social_service

-- "session" goes up on every sign-in and when the mod is turned off. Answers to something started in
-- an earlier session may belong to another account: they change and announce nothing.
local Status = { session = 0 }

local POLL_TIME = 1             -- seconds between looks at open invites
local SENDING_TIMEOUT = 30      -- no result by then: say it is not confirmed
local UNLISTED_TIME = 10        -- an invite missing from the server's list this long is over
local ONLINE_NEWS_TIME = 900    -- "is now in Darktide" is only news this long after the invite
local MAX_INVITES = 20
local NEWS_DELAY = 2            -- seconds after a server message before asking for the list
local NEWS_COOLDOWN = 30        -- least seconds between two such lookups
local MAX_NEWS = 3              -- more than this at once becomes one message

local function on(setting)
	return mod:is_enabled() and mod:get(setting)
end

-- "{#" starts a text style in the game's own text, so a name must not contain it.
local function clean(name)
	name = tostring(name or "")
	name = string.gsub(name, "{#", "(#")

	return name
end

local function ask(object, method, ...)
	local fn = object and object[method]

	if not fn then
		return nil
	end

	local ok, value = pcall(fn, object, ...)

	return ok and value or nil
end

local function player_name(info)
	-- The game saves the last name it built, with the platform icon in it. Put that one back.
	local saved = type(info) == "table" and info._user_display_name
	local name = ask(info, "user_display_name", false, true)

	if saved then
		info._user_display_name = saved
	end

	if not name or name == "" or name == "N/A" then
		name = ask(info, "character_name")
	end

	if not name or name == "" then
		return mod:localize("unknown_player")
	end

	return clean(name)
end

-- ---------------------------------------------------------------------------
-- Strike Team invites you sent this session
-- States: sending, sent, unconfirmed, accepted, joined, declined, canceled, expired, failed, ended, old_team
-- ---------------------------------------------------------------------------

local OPEN = { sending = true, sent = true, unconfirmed = true, accepted = true }
local WAITING = { sending = true, sent = true, unconfirmed = true }

local invites = {}      -- newest first
local current = nil     -- the invite the game is sending right now
local next_poll = 0
local early = {}        -- server news about an invite whose number is not known yet

local function party()
	return Managers.party_immaterium
end

local function entry_account(entry)
	return entry.account_id or ask(entry.info, "account_id") or nil
end

-- Every invite has its own number (token). Without it, news about an older invite to the same player
-- would land on the newer one. Second result: an invite to them is still waiting for its number.
local function find_invite(account_id, token, server_only)
	local unnumbered = false

	for i = 1, #invites do
		local entry = invites[i]

		if account_id and OPEN[entry.state] and entry_account(entry) == account_id and (entry.route == "server" or not server_only) then
			if token and entry.token == token then
				return entry
			end

			unnumbered = unnumbered or entry.route == "server" and not entry.token
		end
	end

	return nil, unnumbered
end

local function set_state(entry, state, detail)
	entry.state = state
	entry.detail = detail
	entry.t_state = now()

	mod:info("Strike Team invite: %s%s", state, detail and " (" .. tostring(detail) .. ")" or "")
end

local function invite_failed(entry, reason_key, quiet)
	if entry.session ~= Status.session or not WAITING[entry.state] then
		return
	end

	set_state(entry, "failed", mod:localize(reason_key))

	if not quiet and on("notify_failures") then
		notify(mod:localize("msg_invite_failed", entry.name, entry.detail), true)
	end
end

local function invite_sent(entry)
	if entry.session ~= Status.session or entry.state ~= "sending" and entry.state ~= "unconfirmed" then
		return
	end

	set_state(entry, "sent")

	if on("notify_invites") then
		notify(mod:localize("msg_invite_sent", entry.name), false)
	end
end

-- Server news about a sent invite.
local function apply_news(entry, news)
	if not OPEN[entry.state] then
		return
	end

	set_state(entry, news.state, news.detail and mod:localize(news.detail))

	-- The game says nothing in this case.
	if news.full and on("notify_failures") then
		notify(mod:localize("msg_invite_full", entry.name), true)
	end
end

local function invite_news(account_id, token, server_only, news)
	local entry, unnumbered = find_invite(account_id, token, server_only)

	if entry then
		apply_news(entry, news)
	elseif unnumbered and token then
		early[token] = news
	end
end

local function begin_invite(info)
	local account_id = ask(info, "account_id") or nil
	local platform_id = ask(info, "platform_user_id")

	platform_id = platform_id and platform_id ~= "" and tostring(platform_id) or nil

	-- A new invite to the same player replaces the old line.
	for i = #invites, 1, -1 do
		local old = invites[i]

		if old.info == info or account_id and entry_account(old) == account_id or platform_id and old.platform_id == platform_id then
			table.remove(invites, i)
		end
	end

	local party_id = ask(party(), "party_id")
	local entry = {
		info = info,
		session = Status.session,
		account_id = account_id,
		platform_id = platform_id,
		name = player_name(info),
		was_online = ask(info, "online_status") == "online",
		party_id = party_id and party_id ~= "" and party_id or nil,
		state = "sending",
		t = now(),
		t_state = now(),
	}

	table.insert(invites, 1, entry)

	invites[MAX_INVITES + 1] = nil

	return entry
end

Status.send_party_invite_hook = function (func, self, info)
	if not info or not mod:is_enabled() then
		return func(self, info)
	end

	local entry = begin_invite(info)
	local previous = current

	current = entry

	local ok, result = pcall(func, self, info)

	current = previous

	if not ok then
		invite_failed(entry, "why_unknown")
		error(result, 0)
	end

	-- The game took neither way of sending. It only writes that to its log.
	if not entry.route then
		invite_failed(entry, ask(party(), "party_id") == nil and "why_no_team" or "why_not_online")
	end

	return result
end

-- Invites the Darktide server delivers. The game shows its own message for most errors.
Status.invite_to_party_hook = function (func, self, account_id)
	local entry = current
	local promise = func(self, account_id)

	if entry and promise then
		entry.route = "server"
		entry.account_id = entry.account_id or account_id

		promise:next(function (response)
			invite_sent(entry)

			local token = type(response) == "table" and response.invite_token or nil

			if token and entry.session == Status.session then
				entry.token = token

				if early[token] then
					apply_news(entry, early[token])

					early[token] = nil
				end
			end
		end, function (err)
			local no_team = type(err) == "table" and err.error_details == "NOT_IN_A_PARTY"

			invite_failed(entry, no_team and "why_no_team" or "why_refused", not no_team)
		end)
	end

	return promise
end

-- Invites Xbox, PlayStation or Steam delivers, using your Strike Team's shared invite code.
Status.watch_invite_code = function (platform, promise)
	local entry = current

	if not entry or not promise then
		return
	end

	entry.route = "platform"

	promise:next(function (code)
		-- "i:<Strike Team>:<token>". Everyone invited this way shares the one token.
		entry.token = type(code) == "string" and string.match(code, "^i:[^:]*:(.+)$") or nil

		-- Only Xbox answers whether it took the invite (see xbox_send_invite_hook). The others never say.
		if platform ~= "xbox" and entry.session == Status.session and entry.state == "sending" then
			set_state(entry, "unconfirmed")
		end
	end, function ()
		-- The message about the missing code is already shown by the main file.
		invite_failed(entry, "why_no_code", true)
	end)
end

-- Same single call the game makes. The game throws the answer away; this keeps it.
Status.xbox_send_invite_hook = function (func, self, xuid, invite_address)
	local entry = nil

	if mod:is_enabled() then
		for i = 1, #invites do
			local candidate = invites[i]

			if candidate.route == "platform" and candidate.state == "sending" and candidate.platform_id == tostring(xuid) then
				entry = candidate

				break
			end
		end
	end

	if not entry then
		return func(self, xuid, invite_address)
	end

	if Managers.account:user_detached() then
		invite_failed(entry, "why_signed_out")

		return
	end

	local async_block, error_code = XboxLiveMPA.send_invites(Managers.account:user_id(), { xuid }, true, invite_address)

	if not async_block then
		mod:info("Xbox did not take the invite: %s", tostring(error_code))
		invite_failed(entry, "why_xbox")

		return
	end

	Managers.xasync:wrap(async_block):next(function ()
		invite_sent(entry)
	end, function (err)
		mod:info("Xbox did not send the invite: %s", type(err) == "table" and tostring(err[1]) or tostring(err))
		invite_failed(entry, "why_xbox")
	end)
end

local function is_me(self, account_id)
	return account_id ~= nil and ask(self._myself, "account_id") == account_id
end

Status.invite_canceled_hook = function (func, self, token, platform, invitee_id, inviter_id, canceler_id, answer_code)
	if platform == "" and is_me(self, inviter_id) then
		local news

		if answer_code == "PARTY_FULL" then
			news = { state = "canceled", detail = "detail_full", full = true }
		elseif answer_code and answer_code ~= "" then
			news = { state = "canceled", detail = "detail_error" }
		elseif invitee_id == canceler_id then
			news = { state = "declined" }
		else
			news = { state = "canceled" }
		end

		invite_news(invitee_id, token, true, news)
	end

	return func(self, token, platform, invitee_id, inviter_id, canceler_id, answer_code)
end

Status.invite_timeout_hook = function (func, self, token, platform, invitee_id, inviter_id)
	if platform == "" and is_me(self, inviter_id) then
		invite_news(invitee_id, token, true, { state = "expired" })
	end

	return func(self, token, platform, invitee_id, inviter_id)
end

Status.invite_accepted_hook = function (func, self, token, invitee_id, inviter_id)
	if is_me(self, inviter_id) then
		invite_news(invitee_id, token, false, { state = "accepted" })
	end

	return func(self, token, invitee_id, inviter_id)
end

local function is_member(entry)
	local account_id = entry_account(entry)
	local members = ask(party(), "other_members")

	if not account_id or type(members) ~= "table" then
		return false
	end

	for _, member in pairs(members) do
		if ask(member, "account_id") == account_id then
			return true
		end
	end

	return false
end

local function update_invite(entry, t, party_id)
	if is_member(entry) then
		set_state(entry, "joined")

		return
	end

	if not WAITING[entry.state] then
		return
	end

	if party_id and entry.party_id and party_id ~= entry.party_id then
		set_state(entry, "old_team")

		return
	end

	if entry.state == "sending" and t - entry.t >= SENDING_TIMEOUT then
		set_state(entry, "unconfirmed")
	end

	if entry.route == "server" then
		local account_id = entry_account(entry)

		local listed = account_id and ask(party(), "get_invite_by_account_id", account_id)

		if listed and (not entry.token or listed.invite_token == entry.token) then
			entry.listed = true
			entry.unlisted_at = nil
		elseif entry.listed then
			entry.unlisted_at = entry.unlisted_at or t

			if t - entry.unlisted_at >= UNLISTED_TIME then
				set_state(entry, "ended")
			end
		end

		return
	end

	if not entry.was_online and ask(entry.info, "online_status") == "online" then
		entry.was_online = true
		entry.came_online = true

		if t - entry.t < ONLINE_NEWS_TIME and on("notify_invites") then
			notify(mod:localize("msg_invite_online", entry.name), false)
		end
	end
end

local function update_invites(t)
	if t < next_poll then
		return
	end

	next_poll = t + POLL_TIME

	local party_id = ask(party(), "party_id")

	party_id = party_id and party_id ~= "" and party_id or nil

	for i = 1, #invites do
		if OPEN[invites[i].state] then
			update_invite(invites[i], t, party_id)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Friend request news: compares each good answer with the one before it
-- ---------------------------------------------------------------------------

local snapshot = nil        -- { by_id = { id = { name, status, assumed } }, order = { id, ... } }
local snapshot_time = nil
local canceled = {}         -- requests you canceled yourself: not news
local news_at = nil         -- when to ask for the list after a server message
local last_news = -math.huge

local function tell(names, one_key, many_key)
	if #names == 0 or not on("notify_requests") then
		return
	end

	if #names > MAX_NEWS then
		notify(mod:localize(many_key, #names), false)

		return
	end

	for i = 1, #names do
		notify(mod:localize(one_key, names[i]), false)
	end
end

local function friend_name(data)
	if type(data.accountName) == "string" and data.accountName ~= "" then
		return clean(data.accountName)
	end

	local service = social_service()

	return player_name(service and ask(service, "get_player_info_by_account_id", data.accountId))
end

Status.record_friends = function (list)
	local old = snapshot and snapshot.by_id
	local fresh = { by_id = {}, order = {} }
	local received, accepted, gone = {}, {}, {}

	for i = 1, #list do
		local data = list[i]
		local id = type(data) == "table" and data.accountId

		if id then
			local before = old and old[id]
			local entry = { name = friend_name(data), status = data.status }

			fresh.by_id[id] = entry
			fresh.order[#fresh.order + 1] = id

			if data.status == "invite" and old and (not before or before.status ~= "invite") then
				received[#received + 1] = entry.name
			elseif data.status == "friend" and before and before.status == "invited" then
				accepted[#accepted + 1] = entry.name
			end
		end
	end

	if old then
		for i = 1, #snapshot.order do
			local id = snapshot.order[i]
			local before = old[id]

			if before.status == "invited" and not fresh.by_id[id] and not before.assumed and not canceled[id] then
				gone[#gone + 1] = before.name
			end
		end
	end

	for id in pairs(canceled) do
		if not fresh.by_id[id] then
			canceled[id] = nil
		end
	end

	snapshot = fresh
	snapshot_time = now()

	tell(received, "msg_request_received", "msg_requests_received")
	tell(accepted, "msg_request_accepted_by", "msg_requests_accepted_by")
	tell(gone, "msg_request_gone", "msg_requests_gone")
end

-- Your own cancel is not news. A request you just sent counts as waiting before the next list arrives.
Status.own_request = function (account_id, method, failed)
	if account_id == nil then
		return
	end

	if method == "DELETE" then
		canceled[account_id] = not failed or nil
	elseif method == "POST" and not failed then
		canceled[account_id] = nil

		if snapshot and not snapshot.by_id[account_id] then
			local name = friend_name({ accountId = account_id })

			snapshot.by_id[account_id] = { name = name, status = "invited", assumed = true }
			snapshot.order[#snapshot.order + 1] = account_id
		end
	end
end

-- The server says something changed. The game waits until you open the Social menu; ask once now.
Status.friend_event_hook = function (func, self, data)
	if on("notify_requests") then
		news_at = news_at or math.max(now() + NEWS_DELAY, last_news + NEWS_COOLDOWN)
	end

	return func(self, data)
end

local function update_news(t)
	if not news_at or t < news_at then
		return
	end

	local service = social_service()
	local pending = service and service._friends_list_promise
	local lookup = service and service._fatshark_friends_promise

	-- A lookup that started before the message may miss the change: wait for it to finish first.
	if pending and pending:is_pending() or lookup and lookup:is_pending() then
		news_at = t + 1

		return
	end

	news_at = nil

	if service and on("notify_requests") then
		last_news = t
		service._friends_list_has_changed = true
		service._friend_invites_has_changed = true

		pcall(service.fetch_friends, service)
	end
end

-- ---------------------------------------------------------------------------
-- Status screen rows
-- ---------------------------------------------------------------------------

local GOOD, WAIT, BAD, DIM = "good", "wait", "bad", "dim"
local INVITE_COLORS = {
	sending = WAIT, sent = WAIT, unconfirmed = WAIT, accepted = GOOD, joined = GOOD,
	declined = BAD, canceled = DIM, expired = BAD, failed = BAD, ended = DIM, old_team = DIM,
}

local function age_text(t)
	local minutes = math.floor((now() - t) / 60)

	if minutes < 1 then
		return mod:localize("age_now")
	elseif minutes < 60 then
		return mod:localize("age_minutes", minutes)
	end

	return mod:localize("age_hours", math.floor(minutes / 60))
end

local function add(rows, kind, name, detail, state, color)
	rows[#rows + 1] = { kind = kind, name = name or "", detail = detail or "", state = state or "", color = color }
end

local function invite_detail(entry)
	if entry.detail then
		return entry.detail
	elseif entry.state == "sent" and entry.came_online then
		return mod:localize("detail_came_online")
	elseif entry.state == "sent" and entry.route == "platform" then
		return mod:localize("detail_platform")
	elseif entry.state == "sent" then
		return mod:localize("detail_server")
	elseif entry.state == "old_team" then
		return mod:localize("detail_old_team")
	elseif entry.state == "unconfirmed" then
		return mod:localize("detail_unconfirmed")
	end

	return ""
end

local function friend_activity(info)
	local parts = {}
	local character = ask(info, "character_name")
	local activity = ask(info, "player_activity_loc_string")

	if character and character ~= "" then
		parts[#parts + 1] = clean(character)
	end

	if activity then
		local ok, text = pcall(Localize, activity)

		if ok and text then
			parts[#parts + 1] = text
		end
	end

	return table.concat(parts, "  -  ")
end

local function by_name(a, b)
	return string.lower(a.name) < string.lower(b.name)
end

local function add_requests(rows, status, title_key, empty_key, state_key)
	local found = {}

	for i = 1, #snapshot.order do
		local entry = snapshot.by_id[snapshot.order[i]]

		if entry.status == status then
			found[#found + 1] = entry
		end
	end

	table.sort(found, by_name)
	add(rows, "header", mod:localize(title_key, #found))

	if #found == 0 then
		add(rows, "note", mod:localize(empty_key))
	end

	for i = 1, #found do
		add(rows, "row", found[i].name, "", mod:localize(state_key), WAIT)
	end
end

Status.rows = function ()
	local rows = {}

	add(rows, "header", mod:localize("title_invites"))

	if #invites == 0 then
		add(rows, "note", mod:localize("empty_invites"))
	end

	for i = 1, #invites do
		local entry = invites[i]
		local state = mod:localize("state_" .. entry.state)

		add(rows, "row", entry.name, invite_detail(entry), state .. "  (" .. age_text(entry.t_state) .. ")", INVITE_COLORS[entry.state])
	end

	if snapshot then
		add_requests(rows, "invite", "title_received", "empty_received", "state_received")
		add_requests(rows, "invited", "title_sent", "empty_sent", "state_waiting")
	else
		add(rows, "header", mod:localize("title_requests"))
		add(rows, "note", mod:localize("empty_requests"))
	end

	local service = social_service()
	local friends = service and service._friends_list
	local online, platform, offline = {}, {}, 0

	for i = 1, type(friends) == "table" and #friends or 0 do
		local info = friends[i]
		local status = ask(info, "online_status")

		if status == "online" or status == "reconnecting" then
			online[#online + 1] = { name = player_name(info), info = info, status = status }
		elseif status == "platform_online" then
			platform[#platform + 1] = { name = player_name(info) }
		else
			offline = offline + 1
		end
	end

	table.sort(online, by_name)
	table.sort(platform, by_name)

	add(rows, "header", mod:localize("title_online", #online))

	if #online == 0 then
		add(rows, "note", mod:localize("empty_online"))
	end

	for i = 1, #online do
		local info = online[i].info
		local size = ask(info, "num_party_members") or 1
		local state, color = mod:localize("state_online"), GOOD

		if online[i].status == "reconnecting" then
			state, color = mod:localize("state_reconnecting"), WAIT
		elseif ask(info, "party_status") == "mine" then
			state = mod:localize("state_my_team")
		elseif size > 1 then
			state = mod:localize("state_team", size)
		end

		add(rows, "row", online[i].name, friend_activity(info), state, color)
	end

	add(rows, "header", mod:localize("title_platform", #platform))

	if #platform == 0 then
		add(rows, "note", mod:localize("empty_platform"))
	end

	for i = 1, #platform do
		add(rows, "row", platform[i].name, "", mod:localize("state_platform"), DIM)
	end

	add(rows, "note", mod:localize("count_offline", offline))

	return rows
end

-- One line under the title: how fresh the list is.
Status.freshness = function ()
	if shared.list_failed() then
		return mod:localize("fresh_failed"), true
	elseif snapshot_time then
		return mod:localize("fresh_ok", age_text(snapshot_time)), false
	end

	return mod:localize("fresh_none"), false
end

-- ---------------------------------------------------------------------------

Status.update = function ()
	if not mod:is_enabled() then
		return
	end

	local t = now()

	update_invites(t)
	update_news(t)
end

Status.reset = function ()
	Status.session = Status.session + 1
	invites = {}
	early = {}
	current = nil
	snapshot = nil
	snapshot_time = nil
	canceled = {}
	news_at = nil
	last_news = -math.huge
end

return Status
