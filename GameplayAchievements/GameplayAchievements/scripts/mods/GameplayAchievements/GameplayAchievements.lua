-- Gameplay Achievements v1.0.0-beta (Nick / TostEZ28).
-- 20 base achievements plus the Exalted set, Purity Seals, ranks, an unlock pop-up and a real in-game
-- achievement menu (/ach or a hotkey). Tracking (all of them): GameplayAchievements_tracking.lua.
-- 100% reward: /saint <message> sends a rainbow message to team chat.
-- Client-side and cosmetic. Standalone: needs only the Darktide Mod Framework.
-- Pop-up, panel, sound, saving and web-image methods reused from our own Gameplay Medals mod.
-- Menu method (our own code): DMF register_view (Darktide-Mod-Framework team), list and input legend as
-- in ColorViewer (deluxghost), opened in hub and missions as in Scoreboard (grasmann).
local mod = get_mod("GameplayAchievements")

mod:register_hud_element({
	class_name = "HudElementGameplayAchievements",
	filename = "GameplayAchievements/scripts/mods/GameplayAchievements/HudElementGameplayAchievements",
	use_hud_scale = true,
	visibility_groups = {
		"alive",
		"dead",
	},
})

-- ---------------------------------------------------------------------------------------------------
-- Achievement menu (a game view). The options-menu package is used because it is safe to load in a
-- mission (as Scoreboard does); the Penances package is not, so Penances frames are only drawn when the
-- game already has that package loaded (see the view file).
-- ---------------------------------------------------------------------------------------------------
local VIEW_NAME = "gameplay_achievements_view"
local VIEW_PATH = "GameplayAchievements/scripts/mods/GameplayAchievements/view/gameplay_achievements_view"

mod.VIEW_NAME = VIEW_NAME

mod:add_require_path(VIEW_PATH)

do
	local sound_ok, UISoundEvents = pcall(require, "scripts/settings/ui/ui_sound_events")
	local wwise_ok, WwiseGameSyncSettings = pcall(require, "scripts/settings/wwise_game_sync/wwise_game_sync_settings")
	local enter_sound = sound_ok and UISoundEvents and UISoundEvents.system_menu_enter
	local exit_sound = sound_ok and UISoundEvents and UISoundEvents.system_menu_exit
	local menu_state = wwise_ok and WwiseGameSyncSettings and WwiseGameSyncSettings.state_groups
		and WwiseGameSyncSettings.state_groups.options and WwiseGameSyncSettings.state_groups.options.ingame_menu

	mod:register_view({
		view_name = VIEW_NAME,
		view_settings = {
			init_view_function = function (ingame_ui_context)
				return true
			end,
			class = "GameplayAchievementsView",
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
			wwise_states = menu_state and { options = menu_state } or nil,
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

-- ---------------------------------------------------------------------------------------------------
-- Catalog: list, tiers, ranks. Seals come from the tier; the 20 base ones must total 1,000, and each
-- Exalted achievement adds 100 on top (the catalog computes the total).
-- ---------------------------------------------------------------------------------------------------
local CATALOG = mod:io_dofile("GameplayAchievements/scripts/mods/GameplayAchievements/GameplayAchievements_catalog") or {}
local LIST = CATALOG.list or {}
local TIERS = CATALOG.tiers or {}
local RANKS = CATALOG.ranks or {}
local TOTAL_SEALS = CATALOG.total_seals or 1000
local BASE_SEALS = CATALOG.base_seals or 1000
local BASE_COUNT = 20
local BY_ID = {}

-- Splits text into lines of at most `limit` characters, at spaces (used by the menu for goal text).
local function _wrap(text, limit)
	local lines = {}
	local line = ""

	for word in string.gmatch(text or "", "%S+") do
		if line == "" then
			line = word
		elseif #line + 1 + #word <= limit then
			line = line .. " " .. word
		else
			lines[#lines + 1] = line
			line = word
		end
	end

	if line ~= "" then
		lines[#lines + 1] = line
	end

	return table.concat(lines, "\n")
end

mod.wrap_text = _wrap

-- Up to three initials for the placeholder icon ("Kat's Humble Challenge" = KHC, "Off-Class" = OC).
local function _initials(name)
	local out = ""

	for word in string.gmatch(name or "", "[%a']+") do
		out = out .. string.upper(string.sub(word, 1, 1))

		if #out >= 3 then
			break
		end
	end

	return out
end

local seal_sum = 0
local base_count, base_sum, exalted_count = 0, 0, 0
local community_count, community_sum = 0, 0

for i = 1, #LIST do
	local def = LIST[i]
	local tier = TIERS[def.tier]

	def.number = i
	-- Community achievements carry their own seals (set by difficulty); every other tier has a fixed value.
	def.seals = tier and tier.seals or def.seals or 0
	def.tier_name = mod:localize("tier_" .. tostring(def.tier))
	def.initials = _initials(def.name)
	def.exalted = def.tier == "exalted"
	def.community = def.tier == "community"
	seal_sum = seal_sum + def.seals
	BY_ID[def.id] = def

	if def.exalted then
		exalted_count = exalted_count + 1
	elseif def.community then
		community_count = community_count + 1
		community_sum = community_sum + def.seals
	else
		base_count = base_count + 1
		base_sum = base_sum + def.seals
	end
end

-- Data check: 20 base achievements worth 1,000 seals, and the whole list (base + Exalted at 100 each)
-- matching the total. Reported once in chat if wrong (no crash).
local expected_total = BASE_SEALS + 100 * exalted_count + community_sum

mod.data_ok = base_count == BASE_COUNT and base_sum == BASE_SEALS and seal_sum == TOTAL_SEALS and TOTAL_SEALS == expected_total

if not mod.data_ok then
	mod:error(mod:localize("echo_data_error", tostring(#LIST), tostring(seal_sum), tostring(base_count + exalted_count + community_count), tostring(expected_total)))
end

mod.list = LIST
mod.tiers = TIERS
mod.TOTAL_SEALS = TOTAL_SEALS

-- Seal counts with thousands commas for the menu header ("1,500").
mod.seals_text = function (n)
	local text = tostring(math.floor(tonumber(n) or 0))
	local out, count = "", 0

	for i = #text, 1, -1 do
		local c = string.sub(text, i, i)

		if count > 0 and count % 3 == 0 and c ~= "-" then
			out = "," .. out
		end

		out = c .. out
		count = count + 1
	end

	return out
end

-- ---------------------------------------------------------------------------------------------------
-- Saved state (mod:set / mod:get, written to the user settings file by DMF).
--   unlocked: id -> { date = "Dec 13, 2026", time = <os.time> }
--   progress: id -> count (achievements with progress_max only)
--   sets:     id -> { [key] = true } (things collected across missions, e.g. off_class = { zealot = true })
-- ---------------------------------------------------------------------------------------------------
local function _saved_table(key)
	local value = mod:get(key)

	return type(value) == "table" and value or {}
end

local unlocked = _saved_table("unlocked")
local progress = _saved_table("progress")
local sets = _saved_table("sets")

for id, set in pairs(sets) do
	if not BY_ID[id] or type(set) ~= "table" then
		sets[id] = nil
	end
end

-- Drop entries for ids that no longer exist or have the wrong shape.
for id, entry in pairs(unlocked) do
	if not BY_ID[id] or type(entry) ~= "table" then
		unlocked[id] = nil
	end
end

for id, count in pairs(progress) do
	if not BY_ID[id] or type(count) ~= "number" or count ~= count or not BY_ID[id].progress_max then
		progress[id] = nil
	else
		-- M15: a hand-edited or old save is brought back to a whole number from 0 to progress_max.
		progress[id] = math.max(0, math.min(BY_ID[id].progress_max, math.floor(count)))
	end
end

-- #9 Scavenger changed from 10 piles in one mission to 500 in total (v1.0): an unlock saved under the
-- old rule (progress below the new total) is dropped so the 500 count starts fresh.
if unlocked.scavenger and BY_ID.scavenger and (progress.scavenger or 0) < (BY_ID.scavenger.progress_max or 0) then
	unlocked.scavenger = nil
	progress.scavenger = nil
end

local function _save()
	mod:set("unlocked", unlocked)
	mod:set("progress", progress)
	mod:set("sets", sets)
end

-- M16: saves; if the save throws, undo() puts the in-memory change back and the error is raised again, so
-- the caller's pcall fails and the same write is tried again later (never reported as done unsaved).
local function _save_or_undo(undo)
	local ok, err = pcall(_save)

	if not ok then
		undo()
		error(err, 0)
	end
end

mod.unlock_info = function (id)
	return unlocked[id]
end

mod.progress_of = function (id)
	return progress[id] or 0
end

-- Tracker API: saved progress (clamped to progress_max; never lowered on an unlocked achievement).
mod.set_progress = function (id, n)
	local def = BY_ID[id]

	if not def or not def.progress_max or type(n) ~= "number" then
		return
	end

	n = math.max(0, math.min(def.progress_max, math.floor(n)))

	if unlocked[id] and n < (progress[id] or 0) then
		return
	end

	if progress[id] ~= n then
		local old = progress[id]

		progress[id] = n
		_save_or_undo(function ()
			progress[id] = old
		end)
		mod.catalog_dirty = true
	end
end

-- Number of entries in a saved set.
mod.set_size = function (id)
	local set = sets[id]
	local n = 0

	if type(set) == "table" then
		for _, value in pairs(set) do
			if value == true then
				n = n + 1
			end
		end
	end

	return n
end

-- Tracker API: adds a key to a saved set (saved) and returns the set's new size.
mod.add_to_set = function (id, key)
	if not BY_ID[id] or key == nil then
		return mod.set_size(id)
	end

	key = tostring(key)

	local set = sets[id]

	if type(set) ~= "table" then
		set = {}
		sets[id] = set
	end

	if set[key] ~= true then
		local old = set[key]

		set[key] = true
		_save_or_undo(function ()
			set[key] = old
		end)
	end

	return mod.set_size(id)
end

mod.unlocked_count = function ()
	local n = 0

	for i = 1, #LIST do
		if unlocked[LIST[i].id] then
			n = n + 1
		end
	end

	return n
end

-- Base (non-Exalted) achievements still locked; /saint needs only these, so earlier owners keep it.
mod.base_left = function ()
	local n = 0

	for i = 1, #LIST do
		local def = LIST[i]

		if not def.exalted and not def.community and not unlocked[def.id] then
			n = n + 1
		end
	end

	return n
end

mod.total_seals = function ()
	local sum = 0

	for i = 1, #LIST do
		local def = LIST[i]

		if unlocked[def.id] then
			sum = sum + def.seals
		end
	end

	return sum
end

-- Current rank and the next one (nil at the top).
mod.rank_for = function (seals)
	local current, next_rank = RANKS[1], nil

	for i = 1, #RANKS do
		if seals >= RANKS[i].seals then
			current = RANKS[i]
			next_rank = RANKS[i + 1]
		end
	end

	return current, next_rank
end

-- ---------------------------------------------------------------------------------------------------
-- Art, downloaded once per game session from the mod's own public image repo (same method as our
-- Gameplay Medals mod). require_auth = false so the game sends no login with the request. Until an
-- image has loaded (or if it never does, e.g. offline), the pop-up and the menu show the plain
-- placeholder instead. Both read mod.texture every frame, so art that arrives later just appears.
-- ---------------------------------------------------------------------------------------------------
local IMAGE_BASE = "https://raw.githubusercontent.com/nicholastosti-tech/darktide-streak-medals/main/achievements/"
local IMAGE_FILES = {
	medal_bronze = "medal_bronze.png",
	medal_silver = "medal_silver.png",
	medal_gold = "medal_gold.png",
	medal_diamond = "medal_diamond.png",
	medal_exalted = "medal_exalted.png",
	medal_community = "medal_community.png",
	medal_locked = "medal_locked.png",
	toast_frame = "toast_frame.png",
	purity_seal = "purity_seal.png",
	catalog_banner = "catalog_banner.png",
}

mod.textures = mod.textures or {}

-- Keys that show other art while their own is missing (not uploaded yet, or the download failed).
local TEXTURE_FALLBACK = {
	medal_exalted = "medal_diamond",
	medal_community = "medal_diamond",
}

-- The loaded texture for an image key, or nil (not loaded yet, failed, or art turned off).
mod.texture = function (key)
	if mod:get("use_images") == false then
		return nil
	end

	local texture = mod.textures[key]

	if texture == nil and TEXTURE_FALLBACK[key] then
		texture = mod.textures[TEXTURE_FALLBACK[key]]
	end

	return texture
end

local images_requested = false

local function _local_player()
	local player_manager = Managers.player

	return player_manager and player_manager:local_player_safe(1)
end

local function _request_images()
	if mod:get("use_images") == false then
		return
	end

	-- Once per game session: the game caches a failed download, so asking again would not help.
	if images_requested then
		return
	end

	local url_loader = Managers.url_loader
	local backend = Managers.backend

	if not url_loader or not backend then
		return
	end

	images_requested = true

	for key, file in pairs(IMAGE_FILES) do
		if not mod.textures[key] then
			local ok, promise = pcall(url_loader.load_texture, url_loader, IMAGE_BASE .. file, false, "gameplay_achievements")

			if ok and promise then
				promise:next(function (data)
					if data and data.texture then
						mod.textures[key] = data.texture
					end
				end):catch(function ()
					return nil
				end)
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------------
-- Unlock pop-ups (toasts). A queue: [1] is on screen. The HUD element starts each one when it first
-- draws it, so a pop-up waits while no HUD is shown (loading, end screen) instead of timing out unseen.
-- ---------------------------------------------------------------------------------------------------
local clock = 0
local TOAST_QUEUE_MAX = 40

-- The game's own UI sounds, played by name (nothing shipped). Same events Gameplay Medals uses.
local SOUNDS = {
	-- Picked per tier in the options (Nick, Dec 16). The names match the option values.
	upgrade_1 = "wwise/events/ui/play_ui_item_result_ovelay_tier_1",
	upgrade_2 = "wwise/events/ui/play_ui_item_result_ovelay_tier_2",
	upgrade_3 = "wwise/events/ui/play_ui_item_result_ovelay_tier_3",
	rank_up_max = "wwise/events/ui/play_ui_mastery_traits_rank_up_max",
	rank_up = "wwise/events/ui/play_ui_mastery_traits_rank_up",
	empower_max = "wwise/events/ui/play_ui_empower_weapon_max",
	eor_level_up = "wwise/events/ui/play_ui_eor_mastery_xp_level_up",
	havoc_rank_up = "wwise/events/ui/play_ui_havoc_eor_card_rank_up",
	objective_complete = "wwise/events/ui/play_hud_objective_complete",
}
-- Defaults (Nick, Dec 16): upgrade tier 2, tier 3, then the mastery max rank-up.
local SOUND_DEFAULTS = {
	bronze = "upgrade_2",
	silver = "upgrade_3",
	gold = "rank_up_max",
	diamond = "rank_up_max",
	exalted = "rank_up_max",
	community = "rank_up_max",
}

mod.toasts = {}

mod.toast_time = function ()
	return clock
end

mod.toast_duration = function ()
	return math.max(mod:get("toast_seconds") or 6, 1)
end

local function _play_sounds(tier)
	local ui = Managers.ui
	local event = SOUNDS[mod:get("sound_" .. tostring(tier)) or SOUND_DEFAULTS[tier] or ""]

	if mod:get("play_sounds") == false or not ui or not event then
		return
	end

	pcall(ui.play_2d_sound, ui, event)
end

-- Called by the HUD element the first time it draws a queued pop-up.
mod.toast_started = function (entry)
	entry.t_start = clock
	_play_sounds(entry.def.tier)
end

local function _toast_push(def)
	if #mod.toasts < TOAST_QUEUE_MAX then
		mod.toasts[#mod.toasts + 1] = { def = def }
	end
end

local function _toast_update()
	local entry = mod.toasts[1]

	if entry and entry.t_start and clock - entry.t_start > mod.toast_duration() then
		table.remove(mod.toasts, 1)
	end
end

-- Unlocks one achievement: saves it with today's date and queues its pop-up.
-- show_again: pop-up even if it was already unlocked. Returns true if newly unlocked.
mod.unlock = function (id, show_again)
	local def = BY_ID[id]

	if not def then
		return false
	end

	local is_new = unlocked[id] == nil

	if is_new then
		local old_progress = progress[id]
		local date_ok, date = pcall(os.date, "%b %d, %Y")
		local time_ok, time = pcall(os.time)

		unlocked[id] = {
			date = date_ok and date or "",
			time = time_ok and time or 0,
		}

		if def.progress_max then
			progress[id] = def.progress_max
		end

		_save_or_undo(function ()
			unlocked[id] = nil
			progress[id] = old_progress
		end)
	end

	if is_new or show_again then
		_toast_push(def)
	end

	mod.catalog_dirty = true

	return is_new
end

-- ---------------------------------------------------------------------------------------------------
-- Tracking engine (batch 1). Loaded after mod.list, mod.unlock, mod.set_progress and mod.add_to_set
-- exist. If it fails to load, the list and pop-ups still work.
-- ---------------------------------------------------------------------------------------------------
local tracker = mod:io_dofile("GameplayAchievements/scripts/mods/GameplayAchievements/GameplayAchievements_tracking")
local tracker_error_logged = false

local function _tracker_call(fn, a, b)
	if not tracker or not fn then
		return
	end

	local ok, err = pcall(fn, a, b)

	if not ok and not tracker_error_logged then
		tracker_error_logged = true

		mod:error("tracking: %s", tostring(err))
	end
end

-- ---------------------------------------------------------------------------------------------------
-- Data for the achievement menu (view/gameplay_achievements_view.lua). The menu reads these each time
-- it is built; catalog_dirty tells an open menu that an unlock or progress changed.
-- ---------------------------------------------------------------------------------------------------
mod.catalog_dirty = true

-- Filter order: the tabs left to right, and the order Xbox LB / PS L1 and Xbox RB / PS R1 cycle through.
mod.FILTER_ORDER = {
	"all",
	"unlocked",
	"locked",
	"bronze",
	"silver",
	"gold",
	"diamond",
	"exalted",
	"community",
}

local FILTERS = {}

for i = 1, #mod.FILTER_ORDER do
	FILTERS[mod.FILTER_ORDER[i]] = true
end

-- The filter the menu shows; kept for the game session so the menu reopens where it was left.
mod.view_filter = "all"

mod.is_filter = function (filter)
	return FILTERS[filter] == true
end

local function _passes_filter(def, filter)
	if filter == "unlocked" then
		return unlocked[def.id] ~= nil
	elseif filter == "locked" then
		return unlocked[def.id] == nil
	elseif TIERS[filter] then
		return def.tier == filter
	end

	return true
end

mod.filter_name = function (filter)
	if TIERS[filter] then
		return mod:localize("tier_" .. filter)
	end

	return mod:localize("filter_" .. tostring(filter))
end

-- Every achievement that passes the filter, in list order: { def, unlocked (info or nil), progress }.
mod.catalog_rows = function (filter)
	local rows = {}

	for i = 1, #LIST do
		local def = LIST[i]

		if _passes_filter(def, filter) then
			rows[#rows + 1] = {
				def = def,
				unlocked = unlocked[def.id],
				progress = progress[def.id] or 0,
			}
		end
	end

	return rows
end

-- Header numbers: seals, rank, next rank, unlocked count and total.
mod.catalog_header = function ()
	local seals = mod.total_seals()
	local rank, next_rank = mod.rank_for(seals)

	return {
		seals = seals,
		rank = rank,
		next_rank = next_rank,
		unlocked = mod.unlocked_count(),
		total = #LIST,
	}
end

-- ---------------------------------------------------------------------------------------------------
-- Opening and closing the menu. The hotkey goes through DMF (keybind_type "view_toggle"); /ach comes
-- here. Opening is skipped while loading, without a local player, or while the menu is closing.
-- ---------------------------------------------------------------------------------------------------
local view_error_logged = false

local function _view_error(err)
	if not view_error_logged then
		view_error_logged = true

		mod:error(mod:localize("echo_view_error", tostring(err)))
	end
end

local function _view_state()
	local ui = Managers.ui

	if not ui then
		return nil
	end

	local ok_active, active = pcall(ui.view_active, ui, VIEW_NAME)
	local ok_closing, closing = pcall(ui.is_view_closing, ui, VIEW_NAME)

	if not ok_active or not ok_closing then
		return nil
	end

	return ui, active and true or false, closing and true or false
end

mod.close_achievements_view = function ()
	local ui, active, closing = _view_state()

	if ui and active and not closing then
		local ok, err = pcall(ui.close_view, ui, VIEW_NAME, true)

		if not ok then
			_view_error(err)
		end
	end
end

-- Opens the menu (on `filter` if given). If it is already open, a filter just switches the open menu.
-- Returns true if the menu is open or opening.
mod.open_achievements_view = function (filter)
	if filter and FILTERS[filter] then
		mod.view_filter = filter
	end

	local ui, active, closing = _view_state()

	if not ui or closing then
		return false
	end

	if active then
		local ok, instance = pcall(ui.view_instance, ui, VIEW_NAME)

		if ok and instance and instance.set_filter and filter then
			pcall(instance.set_filter, instance, mod.view_filter)
		end

		return true
	end

	local ok_loading, loading = pcall(ui.view_active, ui, "loading_view")

	if not ok_loading or loading or not _local_player() then
		return false
	end

	local ok, err = pcall(ui.open_view, ui, VIEW_NAME, nil, false, false, nil, {
		filter = mod.view_filter,
	})

	if not ok then
		_view_error(err)

		return false
	end

	return true
end

mod.update = function (dt)
	clock = clock + (dt or 0)

	if not mod:is_enabled() then
		return
	end

	_toast_update()

	if _local_player() then
		_request_images()
	end

	_tracker_call(tracker and tracker.update, dt)
end

mod.on_disabled = function ()
	mod.toasts = {}
	mod.close_achievements_view()
	_tracker_call(tracker and tracker.reset)
end

mod.on_game_state_changed = function (status, state_name)
	_tracker_call(tracker and tracker.on_state, status, state_name)
end

-- ---------------------------------------------------------------------------------------------------
-- Commands.
-- ---------------------------------------------------------------------------------------------------
mod:command("ach", mod:localize("cmd_ach"), function (arg)
	arg = arg and string.lower(arg) or nil

	if not arg then
		local _, active = _view_state()

		if active then
			mod.close_achievements_view()
		elseif not mod.open_achievements_view() then
			mod:echo(mod:localize("echo_view_unavailable"))
		end

		return
	end

	if arg == "close" then
		mod.close_achievements_view()
	elseif FILTERS[arg] then
		if not mod.open_achievements_view(arg) then
			mod:echo(mod:localize("echo_view_unavailable"))
		end
	else
		mod:echo(mod:localize("echo_ach_help"))
	end
end)

-- ---------------------------------------------------------------------------------------------------
-- 100% reward: /saint <message> sends the message to team (mission) chat in cycling rainbow colors.
-- Send method from our own BossCall mod. Game source (reference only):
--   scripts/foundation/managers/chat/chat_manager_constants.lua (ChannelTag.MISSION)
--   scripts/managers/chat/chat_manager.lua (sessions, send_channel_message)
--   scripts/utilities/ui/text.lua (color markup "{#color(r,g,b)}text{#reset()}")
--   scripts/ui/constant_elements/elements/chat/constant_element_chat_settings.lua (max_message_length 256)
-- ---------------------------------------------------------------------------------------------------
local SAINT_COOLDOWN = 30
local SAINT_MAX_TEXT = 100 -- bytes of plain text; the colored result is always kept to SAINT_MAX_SEND
local SAINT_MAX_SEND = 256
local SAINT_RESET = "{#reset()}"
local SAINT_COLORS = {
	"{#color(255,60,60)}",
	"{#color(255,150,40)}",
	"{#color(255,230,60)}",
	"{#color(80,220,90)}",
	"{#color(60,170,255)}",
	"{#color(120,100,255)}",
	"{#color(220,90,255)}",
}
local saint_next_t = nil

local function _saint_chars(text)
	local chars = {}

	for ch in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
		chars[#chars + 1] = ch
	end

	return chars
end

-- Groups of `size` visible characters share one color; spaces never start a group.
local function _saint_build(chars, size)
	local parts = {}
	local in_group = size
	local color = 0

	for i = 1, #chars do
		local ch = chars[i]

		if ch ~= " " then
			if in_group >= size then
				color = color % #SAINT_COLORS + 1
				parts[#parts + 1] = SAINT_COLORS[color]
				in_group = 0
			end

			in_group = in_group + 1
		end

		parts[#parts + 1] = ch
	end

	parts[#parts + 1] = SAINT_RESET

	return table.concat(parts)
end

local function _saint_send(message)
	local chat_mgr = Managers and Managers.chat

	if not chat_mgr or type(chat_mgr.sessions) ~= "function" then
		return false, "no chat manager"
	end

	local ok_c, ChatManagerConstants = pcall(require, "scripts/foundation/managers/chat/chat_manager_constants")
	local mission_tag = ok_c and ChatManagerConstants and ChatManagerConstants.ChannelTag and ChatManagerConstants.ChannelTag.MISSION

	if not mission_tag then
		return false, "chat constants missing"
	end

	local sessions = chat_mgr:sessions()

	if type(sessions) ~= "table" or next(sessions) == nil then
		return false, "no chat channels (solo?)"
	end

	for handle, session in pairs(sessions) do
		if type(session) == "table" and session.tag == mission_tag then
			if pcall(chat_mgr.send_channel_message, chat_mgr, handle, message) then
				return true
			end
		end
	end

	return false, "no mission channel"
end

mod:command("saint", mod:localize("cmd_saint"), function (...)
	local ok, err = pcall(function (...)
		local left = mod.base_left()

		if left > 0 then
			mod:echo("%s", mod:localize("echo_saint_locked", tostring(left)))

			return
		end

		if saint_next_t and clock < saint_next_t then
			mod:echo("%s", mod:localize("echo_saint_cooldown", tostring(math.ceil(saint_next_t - clock))))

			return
		end

		local text = table.concat({ ... }, " ")

		text = string.gsub(text, "[{}]", "") -- no braces at all, so no markup can reach chat
		text = string.gsub(text, "%s+", " ")
		text = string.gsub(text, "^ ", "")
		text = string.gsub(text, " $", "")

		if text == "" then
			mod:echo("%s", mod:localize("echo_saint_usage"))

			return
		end

		local chars = _saint_chars(text)
		local trimmed = false

		if #text > SAINT_MAX_TEXT then
			local kept, bytes = {}, 0

			for i = 1, #chars do
				if bytes + #chars[i] > SAINT_MAX_TEXT then
					break
				end

				kept[#kept + 1] = chars[i]
				bytes = bytes + #chars[i]
			end

			chars = kept
			trimmed = true
		end

		local message = nil

		for size = 1, #chars do
			local built = _saint_build(chars, size)

			if #built <= SAINT_MAX_SEND then
				message = built

				break
			end
		end

		if not message then
			mod:echo("%s", mod:localize("echo_saint_failed", "message too long"))

			return
		end

		local sent, reason = _saint_send(message)

		if sent then
			saint_next_t = clock + SAINT_COOLDOWN

			if trimmed then
				mod:echo("%s", mod:localize("echo_saint_trimmed", tostring(SAINT_MAX_TEXT)))
			end
		else
			mod:echo("%s", mod:localize("echo_saint_failed", tostring(reason)))
		end
	end, ...)

	if not ok then
		mod:echo("%s", mod:localize("echo_saint_failed", tostring(err)))
	end
end)
