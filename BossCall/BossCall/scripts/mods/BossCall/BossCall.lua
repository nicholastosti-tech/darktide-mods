-- Boss Call: posts a line to team chat when a boss (monstrosity) spawns.
-- Uses the same boss hook as SpawnFeed and the same send method as HavocPost.
local mod = get_mod("BossCall")

local GROUP_WINDOW = 0.15  -- seconds: bosses spawning together (twins, boss + captain) become one line
local MIN_GAP      = 2     -- seconds: never post more often than this

local pending = {}         -- name -> { count, color, cat }
local pending_since = nil
local last_post = -math.huge
local announced = {}       -- unit -> true, so one boss is never posted twice

-- Skip Repeats: a teammate's Boss Call may already have posted the line that waits here.
local CALLER_WAIT  = 0.75  -- seconds: each teammate who goes first gets this much time
local MAX_PLACE    = 3
local callers = {}         -- account id -> true: teammates whose Boss Call was heard
local caller_session = nil -- the chat session they were heard in
local batch_session = nil  -- the chat session when the waiting line began
local batch_mode = nil     -- who the waiting line is for
local extra_wait = 0       -- seconds added for teammates, set once when a waiting line begins
local arrived = {}         -- teammates' standard lines that the chat window has not shown yet, oldest first
local SHOWN_WITHIN = 1     -- seconds
local caller_wait
local unsure = {}          -- names seen here without being counted, so their numbers can't be compared
-- Bosses may have come before this mod was watching (loaded or switched on in the middle of a mission).
local missed_some = Managers.state ~= nil and Managers.state.difficulty ~= nil

local function now()
	return os.clock()
end

local ChatManagerConstants = require("scripts/foundation/managers/chat/chat_manager_constants")
local ChannelTags = ChatManagerConstants.ChannelTag

-- Mission (team) chat, found the same way ForTheEmperor finds it.
local function send_team_chat(message)
	local chat_mgr = Managers.chat
	if not chat_mgr or type(chat_mgr.sessions) ~= "function" then return false, "no chat manager" end

	local sessions = chat_mgr:sessions()
	if type(sessions) ~= "table" or next(sessions) == nil then return false, "no chat channels (solo?)" end

	local tags = {}
	for handle, session in pairs(sessions) do
		local tag = type(session) == "table" and session.tag or nil
		tags[#tags + 1] = tostring(tag)
		if tag == ChannelTags.MISSION then
			local ok = pcall(chat_mgr.send_channel_message, chat_mgr, handle, message)
			if ok then return true end
		end
	end

	return false, "no mission channel; channels: " .. table.concat(tags, ", ")
end

local function mission_session()
	local sessions = Managers.chat and Managers.chat:sessions()
	for handle, session in pairs(sessions or {}) do
		if type(session) == "table" and session.tag == ChannelTags.MISSION then return session, handle end
	end
end

local function is_daemonhost(breed)
	return (breed.name or ""):find("daemonhost", 1, true) ~= nil
end

-- Hexbound Daemonhost: the daemonhost the Havoc "chaos rituals" modifier spawns.
local function is_hexbound(breed)
	return (breed.name or ""):find("mutator_daemonhost", 1, true) ~= nil
end

local function boss_name(self, breed)
	if is_hexbound(breed) then
		local ok, loc = pcall(Localize, "loc_mutator_daemonhost_name")
		if ok and type(loc) == "string" and loc ~= "" and not loc:find("<unlocalized", 1, true) then return loc end
	end
	local display_name = breed.display_name
	local ok, ext_name = pcall(function() return self:display_name() end)
	if ok and type(ext_name) == "string" then display_name = ext_name end
	local ok2, loc = pcall(Localize, display_name)
	if ok2 and type(loc) == "string" and loc ~= "" then return loc end
	return breed.name
end

-- Colors match SpawnFeed's menu names exactly (game's own Color table):
-- monsters ui_difficulty_5 (red), weakened monsters ui_difficulty_4 (orange),
-- captains yellow, Havoc twins (Rodin/Rinda Karnak) lime.
local TextUtils = require("scripts/utilities/ui/text")

local function game_color(name, fallback)
	local f = Color[name]
	if f then
		local ok, c = pcall(f, 255, true)
		if ok and c then return c end
	end
	return fallback
end

-- Same weakened check SpawnFeed uses (by Zombine).
local function is_weakened(unit, breed)
	if not breed.is_boss or breed.ignore_weakened_boss_name then return false end
	local ok, result = pcall(function()
		local health_extension = ScriptUnit.extension(unit, "health_system")
		local max_health = health_extension:max_health()
		local initial = math.floor(Managers.state.difficulty:get_minion_max_health(breed.name))
		if max_health < initial then return true end
		local is_havoc = Managers.state.difficulty:get_parsed_havoc_data()
		if is_havoc then
			local havoc_extension = Managers.state.game_mode:game_mode():extension("havoc")
			local v = havoc_extension and havoc_extension:get_modifier_value("modify_monster_health")
			if v and max_health < initial + initial * v then return true end
		end
		return false
	end)
	return ok and result or false
end

-- Boss type: hexbound, daemonhost, twins, captain, weakened or monster.
local function boss_category(unit, breed)
	local tags = breed.tags or {}
	if is_hexbound(breed) then return "hexbound" end
	if is_daemonhost(breed) then return "daemonhost" end
	if (breed.name or ""):find("twin") then return "twins" end
	if tags.captain or tags.cultist_captain then return "captain" end
	if is_weakened(unit, breed) then return "weakened" end
	return "monster"
end

-- Daemonhosts use fixed colors (Nick): subtle purple, Hexbound very light green.
local CATEGORY_COLORS = {
	hexbound   = { nil, { 255, 190, 255, 190 } },
	daemonhost = { nil, { 255, 180, 140, 220 } },
	twins    = { "lime", { 255, 0, 255, 0 } },
	captain  = { "yellow", { 255, 255, 255, 0 } },
	weakened = { "ui_difficulty_4", { 255, 255, 100, 0 } },
	monster  = { "ui_difficulty_5", { 255, 255, 0, 0 } },
}

-- Optional color picks (Nexus request, Dec 15): a small fixed pool so names stay readable.
-- Values are { alpha, red, green, blue }. "default" keeps the colors above.
local PALETTE = {
	red         = { 255, 230, 40, 40 },
	orange      = { 255, 255, 140, 0 },
	yellow      = { 255, 255, 230, 0 },
	lime        = { 255, 0, 255, 0 },
	green       = { 255, 40, 180, 60 },
	light_green = { 255, 190, 255, 190 },
	cyan        = { 255, 0, 220, 255 },
	blue        = { 255, 70, 130, 255 },
	purple      = { 255, 180, 140, 220 },
	violet      = { 255, 170, 80, 255 },
	pink        = { 255, 255, 120, 200 },
	white       = { 255, 255, 255, 255 },
}

local function category_color(cat)
	local pick = mod:get("color_" .. cat)
	if pick and pick ~= "default" and PALETTE[pick] then return PALETTE[pick] end
	local c = CATEGORY_COLORS[cat]
	if not c[1] then return c[2] end
	return game_color(c[1], c[2])
end

local function colored(text, color)
	local ok, out = pcall(TextUtils.apply_color_to_text, text, color)
	return ok and out or text
end

-- How many of each boss name have spawned this mission (Nick, Dec 11):
-- the 2nd Plague Ogryn posts as "Plague Ogryn #2", so a new spawn is never
-- mistaken for an old message. The first of each type has no number.
local mission_counts = {}

-- Which "Announce these bosses" box a boss belongs to (weakened = same box).
-- Anything not listed falls under "Other bosses", so new bosses still post.
local ANNOUNCE_KEYS = {
	{ "mutator_daemonhost", "announce_hexbound" },
	{ "daemonhost", "announce_daemonhost" },
	{ "twin", "announce_twins" },
	{ "renegade_captain", "announce_scab_captain" },
	{ "cultist_captain", "announce_dreg_captain" },
	{ "beast_of_nurgle", "announce_beast_of_nurgle" },
	{ "plague_ogryn", "announce_plague_ogryn" },
	{ "chaos_spawn", "announce_chaos_spawn" },
	{ "ogryn_houndmaster", "announce_houndmaster" },
}

local function announce_key(breed)
	local name = breed.name or ""
	for _, pair in ipairs(ANNOUNCE_KEYS) do
		if name:find(pair[1], 1, true) then return pair[2] end
	end
	return "announce_other"
end

-- Havoc Only: quiet everywhere else, and also when the game can't tell.
local function wanted_here()
	if mod:get("call_where") ~= "havoc" then return true end
	local ok, havoc = pcall(function() return Managers.state.difficulty:get_parsed_havoc_data() end)
	return ok and type(havoc) == "table"
end

local function drop_waiting()
	pending = {}
	pending_since = nil
	batch_session, batch_mode, extra_wait = nil, nil, 0
end

local function forget_callers()
	callers, caller_session, arrived = {}, nil, {}
end

local function on_boss_spawned(self, unit, breed)
	if announced[unit] then return end
	announced[unit] = true
	local name = boss_name(self, breed)
	local cat = boss_category(unit, breed)
	if cat == "weakened" then
		local ok, w = pcall(Localize, "loc_weakened_monster_prefix", true, { breed = name })
		if ok and type(w) == "string" and w ~= "" then name = w end
	end
	-- Box unticked: skip it completely (not posted, not counted for #2, #3).
	if mod:get(announce_key(breed)) == false then
		unsure[name] = true
		return
	end
	mission_counts[name] = (mission_counts[name] or 0) + 1
	-- Boss Call off (a teammate runs it): still counted, so the #2, #3 numbers stay right if it is turned
	-- back on, but nothing is queued, shown or sent.
	if mod:get("team_chat") == false or not wanted_here() then return end
	if not pending[name] then
		pending[name] = { count = 0, color = category_color(cat), cat = cat }
	end
	pending[name].count = pending[name].count + 1
	pending[name].last_num = mission_counts[name]
	if not pending_since then
		pending_since = now()
		batch_mode = mod:get("call_mode")
		local ok, session = pcall(mission_session)
		batch_session = ok and session or nil
		local ok2, wait = pcall(caller_wait)
		extra_wait = ok2 and wait or 0
	end
end

mod:hook_safe("BossExtension", "extensions_ready", function(self)
	local unit = self._unit
	if not ALIVE[unit] then return end
	local breed = self._breed
	if not breed then return end
	on_boss_spawned(self, unit, breed)
end)

-- Backup for daemonhosts in case a daemonhost type has no boss extension
-- (same health hook SpawnFeed uses for non-boss enemies).
local function on_health_init(_, _, unit)
	if not ALIVE[unit] or announced[unit] then return end
	local ok, breed = pcall(function()
		local ext = ScriptUnit.has_extension(unit, "unit_data_system")
		return ext and ext:breed()
	end)
	if not ok or type(breed) ~= "table" or breed.is_boss or not is_daemonhost(breed) then return end
	on_boss_spawned(nil, unit, breed)
end
mod:hook_safe("HealthExtension", "init", on_health_init)
mod:hook_safe("HuskHealthExtension", "init", on_health_init)

local CATEGORY_ORDER = { "hexbound", "daemonhost", "twins", "captain", "weakened", "monster" }

-- The player's own line for this boss type, or nil to use the normal line.
local function fun_text(cat)
	if not mod:get("fun_messages") then return nil end
	local text = mod:get("fun_" .. cat)
	if type(text) ~= "string" or text:match("^%s*$") then return nil end
	return text
end

-- "Plague Ogryn", "Plague Ogryn #2" or "Plague Ogryn #2-3"
local function shown_name(name, info)
	local last_num = info.last_num or info.count
	local first_num = last_num - info.count + 1
	if info.count > 1 then
		return first_num > 1 and (name .. " #" .. first_num .. "-" .. last_num) or name
	end
	return last_num > 1 and (name .. " #" .. last_num) or name
end

-- Only a plain line can be left to a teammate: one boss of each name, no fun text, every number known.
local function can_skip()
	if mod:get("skip_repeats") == false or mod:get("call_mode") == "private" or batch_mode == "private" then return false end
	if missed_some or not batch_session or mission_session() ~= batch_session then return false end
	for name, info in pairs(pending) do
		if info.count ~= 1 or unsure[name] or fun_text(info.cat) then return false end
	end
	return true
end

local function account(participant)
	local id = participant.account_id
	return type(id) == "string" and id ~= "" and id:lower() ~= "n/a" and id or nil
end

local function my_account(session)
	for _, participant in pairs(session.participants or {}) do
		if participant.is_current_user then return account(participant) end
	end
end

-- Everybody sorts the callers the same way, so one goes first and the others listen.
caller_wait = function()
	if caller_session ~= batch_session or not can_skip() then return 0 end
	local me = my_account(batch_session)
	if not me then return 0 end
	local place = 0
	for id in pairs(callers) do
		if id < me then place = place + 1 end
	end
	return CALLER_WAIT * math.min(place, MAX_PLACE)
end

-- The names in a standard Boss Call line, or nil for anything else.
local function read_line(body)
	local start = mod:localize("spawn_line", "")
	if type(body) ~= "string" or body:sub(1, #start) ~= start then return nil end
	local names, count, at = {}, 0, #start + 1
	while true do
		local _, stop, name = body:find("^{#color%(%d+,%d+,%d+%)}(.-){#reset%(%)}", at)
		if not stop or name == "" or name:find("{#", 1, true) or names[name] then return nil end
		names[name], count = true, count + 1
		if stop == #body then return names, count end
		if body:sub(stop + 1, stop + 2) ~= ", " then return nil end
		at = stop + 3
	end
end

-- Is this teammate's line exactly the line that waits here?
local function same_line(session, names, count)
	if not pending_since or batch_session ~= session or not can_skip() then return false end
	for name, info in pairs(pending) do
		if not names[shown_name(name, info)] then return false end
		count = count - 1
	end
	return count == 0
end

-- A line reached this PC. It counts only once the chat window has really added it, see on_line_shown.
local function on_line_arrived(chat, handle, participant, message)
	if mod:get("skip_repeats") == false or mod:get("team_chat") == false or mod:get("call_mode") == "private" then return end
	if type(participant) ~= "table" or type(message) ~= "table" then return end
	if message.is_current_user or participant.is_current_user or participant.is_text_muted_for_me then return end

	local session, mission_handle = mission_session()
	if not session or handle ~= mission_handle or session.session_text_state ~= ChatManagerConstants.ChannelConnectionState.CONNECTED then return end
	if not session.participants or session.participants[participant.participant_uri] ~= participant then return end
	local sender, me = account(participant), my_account(session)
	if not sender or not me or sender == me then return end

	local names, count = read_line(message.message_body)
	if not names then return end
	-- The chat window shows nothing when it can't find the sender's name
	local shown_as = chat:_participant_displayname(participant)
	if not shown_as then return end
	arrived[#arrived + 1] = { text = message.message_body, shown_as = shown_as, session = session, sender = sender, names = names, count = count, at = now(),
		matched = same_line(session, names, count) and pending or nil }
end

local function on_line_shown(text, shown_as, session)
	local line
	for i = #arrived, 1, -1 do
		if now() - arrived[i].at > SHOWN_WITHIN then table.remove(arrived, i) end
	end
	for i, one in ipairs(arrived) do
		if one.text == text and one.shown_as == shown_as and one.session == session then
			line = table.remove(arrived, i)
			break
		end
	end
	if not line or mission_session() ~= session then return end
	if mod:get("skip_repeats") == false or mod:get("team_chat") == false or mod:get("call_mode") == "private" then return end

	if caller_session ~= session then
		callers, caller_session = {}, session
	end
	callers[line.sender] = true

	-- The same line waited here when it arrived and still does: leave it to the teammate.
	-- Nothing heard is ever kept for a later boss.
	if line.matched == pending and same_line(session, line.names, line.count) then
		drop_waiting()
		last_post = now()
	end
end

mod:hook_safe("ConstantElementChat", "cb_chat_manager_message_recieved", function(self, handle, participant, message)
	if not pcall(on_line_arrived, self, handle, participant, message) then extra_wait = 0 end
end)

mod:hook_safe("ConstantElementChat", "_add_message", function(_, text, shown_as, session)
	if not pcall(on_line_shown, text, shown_as, session) then extra_wait = 0 end
end)

-- Sent only if it was meant for the team from start to end; otherwise it shows on this screen.
local function flush()
	local private = batch_mode == "private" or mod:get("call_mode") == "private"
	local by_cat = {}
	for name, info in pairs(pending) do
		local label = colored(shown_name(name, info), info.color)
		label = info.count > 1 and (info.count .. "x " .. label) or label
		local list = by_cat[info.cat] or {}
		list[#list + 1] = label
		by_cat[info.cat] = list
	end
	drop_waiting()

	-- Each boss type gets either the player's fun line or the normal line, never both.
	local fun_lines, normal = {}, {}
	for _, cat in ipairs(CATEGORY_ORDER) do
		local list = by_cat[cat]
		if list then
			local names = table.concat(list, ", ")
			local text = fun_text(cat)
			if text then
				if text:find("{boss}", 1, true) then
					text = text:gsub("{boss}", (names:gsub("%%", "%%%%")))
				else
					text = text .. " (" .. names .. ")"
				end
				fun_lines[#fun_lines + 1] = text
			else
				normal[#normal + 1] = names
			end
		end
	end
	if #normal > 0 then
		fun_lines[#fun_lines + 1] = mod:localize("spawn_line", table.concat(normal, ", "))
	end
	if #fun_lines == 0 then return end

	local message = table.concat(fun_lines, "  ")
	-- Boss Call turned off after this line was queued: drop it (nothing shown or sent).
	if mod:get("team_chat") == false or not wanted_here() then return end
	-- Only Me: shown in this player's own chat window, never sent.
	if private then
		mod:echo("%s", message)
		last_post = now()
		return
	end
	local ok, why = send_team_chat(message)
	if ok then
		last_post = now()
	else
		mod:echo("could not send (%s): %s", tostring(why), message)
	end
end

-- Hotkey: turn Boss Call on or off without opening the menu.
mod.toggle_team_chat = function()
	local on = mod:get("team_chat") == false
	mod:set("team_chat", on)
	if not on then
		drop_waiting()
		forget_callers()
	end
	local on_text = mod:get("call_mode") == "private" and "team_chat_now_on_private" or "team_chat_now_on"
	mod:echo("%s", mod:localize(on and on_text or "team_chat_now_off"))
end

mod.update = function(dt)
	-- Forget dead units, so a reused unit handle can still be posted later.
	for unit in pairs(announced) do
		if not ALIVE[unit] then announced[unit] = nil end
	end
	if not pending_since then return end
	if extra_wait > 0 then
		local ok, still = pcall(can_skip)
		if not (ok and still) then extra_wait = 0 end
	end
	if now() - pending_since >= GROUP_WINDOW + extra_wait and now() - last_post >= MIN_GAP + extra_wait then
		flush()
	end
end

mod.on_game_state_changed = function(status, state_name)
	drop_waiting()
	forget_callers()
	unsure, missed_some = {}, false
	announced = {}
	mission_counts = {}
end

-- Boss Call On unticked in the menu: drop anything waiting, so a quick Off/On never posts an old line or a
-- wrong #2-3 range (the boss counts are kept). Same when Havoc Only is picked outside Havoc.
mod.on_setting_changed = function(setting_id)
	if setting_id == "team_chat" and mod:get("team_chat") == false or setting_id == "call_where" and not wanted_here() then
		drop_waiting()
	end
	-- Who sees it really changed: what still waits is shown here only, so nothing private is ever sent.
	-- The options menu also reports a pick that is the same as before; that changes nothing.
	if setting_id == "call_mode" and pending_since and mod:get("call_mode") ~= batch_mode then flush() end
	if mod:get("team_chat") == false or mod:get("call_mode") == "private" or mod:get("skip_repeats") == false then
		forget_callers()
		extra_wait = 0
	end
end

-- Turned off: drop anything waiting so nothing posts afterwards.
mod.on_disabled = function()
	drop_waiting()
	forget_callers()
	missed_some = true -- until the next mission
	announced = {}
end
