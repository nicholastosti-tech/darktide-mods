-- Controller Plus: move controller actions to any button from Mod Options.
-- Uses the game's own input calls (same ones its Custom layout uses).
-- Changes live only in memory: turning the mod off and restarting restores the game's binds.
local mod = get_mod("ControllerPlus")
local Shared = mod:io_dofile("ControllerPlus/scripts/mods/ControllerPlus/ControllerPlus_shared")
local InputUtils = require("scripts/managers/input/input_utils")
local InputDevice = require("scripts/managers/input/input_device")

local SERVICE = "Ingame"
local DEVICES = {
	{ type = "ps4_controller",  index = 1, field = "ps" },
	{ type = "xbox_controller", index = 2, field = "xbox" },
}

local BUTTON_BY_ID = {}
for _, b in ipairs(Shared.BUTTONS) do BUTTON_BY_ID[b.id] = b end

local ACTIONS = {}
for _, group in ipairs(Shared.GROUPS) do
	for _, action in ipairs(group.actions) do ACTIONS[#ACTIONS + 1] = action end
end

-- Turned off, or about to be reloaded. Our hooks may already be off then, but callbacks we built can live on
-- until the game rebuilds its binds.
local function mod_off()
	return mod._force_default or not mod:is_enabled()
end

local rebuild_due = false -- the last rebuild of the binds failed: the next apply_binds tries again
local close_talks -- see Push to Talk below

-- What each game input was bound to before we touched it: original[alias][device_type] = key string or false
local original = {}

local function key_info(key_string)
	if not key_string then return nil end
	local info = {}
	InputUtils.split_key_to_table(key_string, info)
	return info
end

local function current_pad_key(alias_obj, alias_name, device_type)
	local row = alias_obj._aliases and alias_obj._aliases[alias_name]
	if type(row) ~= "table" then return false end
	for _, element in ipairs(row) do
		if type(element) == "string" then
			local main = InputUtils.split_key(element)
			if InputUtils.key_device_type(main) == device_type then return element end
		end
	end
	return false
end

-- What this mod itself set: applied[alias][device_type] = key string
local applied = {}

local function remember(alias_obj, alias_name)
	if not original[alias_name] then
		original[alias_name] = {}
		for _, d in ipairs(DEVICES) do
			original[alias_name][d.type] = current_pad_key(alias_obj, alias_name, d.type)
		end
		return
	end
	-- If the game changed this bind since we set it (e.g. layout switch), take the new one as the original.
	for _, d in ipairs(DEVICES) do
		local cur = current_pad_key(alias_obj, alias_name, d.type)
		local ours = applied[alias_name] and applied[alias_name][d.type]
		if cur ~= ours then original[alias_name][d.type] = cur end
	end
end

local function set_pad_key(alias_obj, alias_name, d, key_string)
	if not key_string then
		-- Clear the slot cleanly (the game's own call would leave a gap in the list).
		local row = alias_obj._aliases and alias_obj._aliases[alias_name]
		if type(row) ~= "table" then return end
		for i, element in ipairs(row) do
			if type(element) == "string" and InputUtils.key_device_type((InputUtils.split_key(element))) == d.type then
				table.remove(row, i)
				return
			end
		end
		return
	end
	pcall(alias_obj.set_keys_for_alias, alias_obj, alias_name, { d.type }, key_info(key_string), d.index)
	if current_pad_key(alias_obj, alias_name, d.type) == key_string then return end
	-- The game's call failed: write the slot ourselves, so a bind never gets stuck.
	local row = alias_obj._aliases and alias_obj._aliases[alias_name]
	if type(row) ~= "table" then return end
	for i, element in ipairs(row) do
		if type(element) == "string" and InputUtils.key_device_type((InputUtils.split_key(element))) == d.type then
			row[i] = key_string
			return
		end
	end
	row[#row + 1] = key_string
end

-- Put the game's own binds back in the list.
-- Returns false if any of them did not go back, plus the names of those: failed[alias] = true
local function restore_originals(alias_obj)
	local ok, failed = true, {}
	for alias_name, keys in pairs(original) do
		for _, d in ipairs(DEVICES) do
			local want = keys[d.type] or nil
			if (current_pad_key(alias_obj, alias_name, d.type) or nil) ~= want then
				pcall(set_pad_key, alias_obj, alias_name, d, want)
				if (current_pad_key(alias_obj, alias_name, d.type) or nil) ~= want then
					ok = false
					failed[alias_name] = true
				end
			end
		end
	end
	return ok, failed
end

-- Key string without its disablers, e.g. "lb+y" or "y". Used to compare binds.
local function key_signature(key_string)
	if not key_string then return nil end
	local main, enablers = InputUtils.split_key(key_string)
	local e = {}
	for _, k in ipairs(enablers or {}) do e[#e + 1] = k end
	table.sort(e)
	e[#e + 1] = main
	return table.concat(e, "+")
end

-- Pairs the game itself puts on one button (tap vs hold, or move vs stand still): no warning.
local NATURAL_PAIRS = {
	jump = { dodge = true }, dodge = { jump = true },
	weapon_reload = { interact = true }, interact = { weapon_reload = true },
}

local EXTRA_CHECK = { "wield_3", "wield_3_gamepad", "wield_4", "wield_5", "tactical_overlay", "weapon_inspect" }

-- Warn about any two actions on the same controller button, counting game defaults too.
-- Only warns when at least one of the two was changed in this mod.
local function warn_conflicts()
	local alias_obj = Managers.input and Managers.input:alias_object(SERVICE)
	if not alias_obj then return end

	local warned = {}
	for _, d in ipairs(DEVICES) do
		local by_key = {}
		local combos = {} -- { id, main button, whole combo }
		local function add(alias_name, id)
			local key_string = current_pad_key(alias_obj, alias_name, d.type) or nil
			local key = key_signature(key_string)
			if key then
				by_key[key] = by_key[key] or {}
				table.insert(by_key[key], id)
				local main, enablers = InputUtils.split_key(key_string)
				if enablers and #enablers > 0 then combos[#combos + 1] = { id = id, main = main, key = key } end
			end
		end
		for _, action in ipairs(ACTIONS) do add(action.aliases[1], action.id) end
		-- Game actions this mod doesn't move, still checked so you know what you're covering up.
		for _, alias_name in ipairs(EXTRA_CHECK) do add(alias_name, "game_" .. alias_name) end

		for _, ids in pairs(by_key) do
			for i = 1, #ids do
				for j = i + 1, #ids do
					local a, b = ids[i], ids[j]
					local pair = a .. "|" .. b
					local changed = (mod:get(a) or "default") ~= "default" or (mod:get(b) or "default") ~= "default"
					local natural = NATURAL_PAIRS[a] and NATURAL_PAIRS[a][b]
					if changed and not natural and not warned[pair] then
						warned[pair] = true -- same clash on Xbox and PlayStation: say it once
						mod:echo(mod:localize("conflict", mod:localize(a), mod:localize(b)))
					end
				end
			end
		end
		-- Two combos with the same last button: with both first buttons held, one press is both.
		for i = 1, #combos do
			for j = i + 1, #combos do
				local a, b = combos[i], combos[j]
				local pair = a.id .. "|" .. b.id
				if a.main == b.main and a.key ~= b.key and not warned[pair] then
					warned[pair] = true
					local talk = a.id == "push_to_talk" or b.id == "push_to_talk"
					mod:echo(mod:localize(talk and "conflict_combo_talk" or "conflict_combo", mod:localize(a.id), mod:localize(b.id)))
				end
			end
		end
	end
end

-- What a bind should be: the player's choice, or the original with "ignore while held" rules
-- so a combo's second button doesn't also fire its normal action.
local function desired_binds()
	local desired = {}   -- alias -> device_type -> key string (player's choices)
	local combos = {}    -- device_type -> list of { main, enablers }
	for _, action in ipairs(ACTIONS) do
		local choice = (mod:is_enabled() and not mod._force_default) and mod:get(action.id) or "default"
		local button = BUTTON_BY_ID[choice]
		if button and button.id ~= "default" then
			for _, alias_name in ipairs(action.aliases) do
				desired[alias_name] = {}
				for _, d in ipairs(DEVICES) do
					local key = button[d.field]
					desired[alias_name][d.type] = key
					local main, enablers = InputUtils.split_key(key)
					if enablers and #enablers > 0 then
						combos[d.type] = combos[d.type] or {}
						table.insert(combos[d.type], { main = main, enablers = enablers })
					end
				end
			end
		end
	end
	return desired, combos
end

-- Plain bind on a combo's second button: add the combo's first button as "ignore while held".
local function with_disablers(key_string, device_type, combos)
	if not key_string or not combos[device_type] then return key_string end
	local main, enablers, disablers = InputUtils.split_key(key_string)
	if enablers and #enablers > 0 then return key_string end
	local add = {}
	for _, combo in ipairs(combos[device_type]) do
		if combo.main == main then
			for _, e in ipairs(combo.enablers) do
				if not table.contains(disablers or {}, e) and not table.contains(add, e) then add[#add + 1] = e end
			end
		end
	end
	if #add == 0 then return key_string end
	local out = key_string
	for _, e in ipairs(add) do out = out .. "-" .. e end
	return out
end

mod.apply_binds = function(announce)
	local input_manager = Managers.input
	if not input_manager then return false end
	local alias_obj = input_manager:alias_object(SERVICE)
	if not alias_obj or type(alias_obj._aliases) ~= "table" then return false end

	local desired, combos = desired_binds()
	local changed = false

	for alias_name, _ in pairs(alias_obj._aliases) do
		if alias_obj:bindable(alias_name) then
			remember(alias_obj, alias_name)
			local touched = false -- still on our bind, or should be
			for _, d in ipairs(DEVICES) do
				local base = original[alias_name][d.type] or nil
				local want = with_disablers((desired[alias_name] and desired[alias_name][d.type]) or base, d.type, combos)
				local cur = current_pad_key(alias_obj, alias_name, d.type) or nil
				if want ~= cur then
					set_pad_key(alias_obj, alias_name, d, want)
					mod:info("bind %s (%s): %s -> %s", alias_name, d.type, tostring(cur), tostring(want))
					changed = true
				end
				if want ~= base or (current_pad_key(alias_obj, alias_name, d.type) or nil) ~= base then touched = true end
			end
			if touched then
				applied[alias_name] = {}
				for _, d in ipairs(DEVICES) do applied[alias_name][d.type] = current_pad_key(alias_obj, alias_name, d.type) end
			else
				original[alias_name] = nil
				applied[alias_name] = nil
			end
		end
	end

	if changed or rebuild_due then
		mod._applying = true
		local ok, err = pcall(input_manager.apply_alias_changes, input_manager, SERVICE)
		mod._applying = false
		if not ok then
			if not rebuild_due then mod:error("the binds could not be rebuilt, next try at the next change: %s", tostring(err)) end
			rebuild_due = true
			close_talks()
			return false
		end
		rebuild_due = false
		if announce then mod:echo(mod:localize("applied")) end
	end
	return true
end

-- Each help line's button posts only that line's explanation (shown to you only).
for i = 1, 4 do
	mod["show_help_" .. i] = function()
		mod:echo(mod:localize("help_line_" .. i .. "_description"))
	end
end

mod.on_all_mods_loaded = function()
	pcall(mod.apply_binds, false)
end

mod.on_game_state_changed = function(status, state_name)
	if mod.vibration then mod.vibration.stop() mod.vibration.report() end
	if status == "enter" then pcall(mod.apply_binds, false) end
	if mod.special then mod.special.forget() end
end

-- If the game re-applies a controller layout, put our binds back on top.
mod:hook_safe("InputManager", "apply_alias_changes", function(self, service_type)
	if service_type == SERVICE and not mod._applying then
		pcall(mod.apply_binds, false)
	end
end)

-- Never let the game save our binds: put the originals back just for the save, then ours again.
mod:hook("InputManager", "save_key_mappings", function(func, self, service_type, ...)
	if service_type ~= SERVICE or next(original) == nil then
		return func(self, service_type, ...)
	end
	local alias_obj = self:alias_object(SERVICE)
	if not alias_obj then return func(self, service_type, ...) end
	local ours = {}
	for alias_name, _ in pairs(original) do
		local row = {}
		for i, element in ipairs(alias_obj._aliases[alias_name] or {}) do row[i] = element end
		ours[alias_name] = row
	end
	local ok, result = restore_originals(alias_obj), nil
	if ok then
		ok, result = pcall(func, self, service_type, ...)
		if not ok then mod:error("save failed: %s", tostring(result)) end
	else
		-- Skipping one save is safer than writing our binds into the game's settings.
		mod:error("could not put the game's binds back, so this save was skipped")
	end
	for alias_name, row in pairs(ours) do
		local live = alias_obj._aliases[alias_name]
		if live then
			for i = 1, math.max(#row, #live) do live[i] = row[i] end
		end
	end
	return ok and result or nil
end)

-- The game is about to rewrite its controller binds (layout picked, keybinds reset, settings loaded).
-- Take ours off first, so it works on its own binds only. Ours go back on in apply_alias_changes above.
local function before_game_rewrite(alias_obj)
	if next(original) == nil or not Managers.input or alias_obj ~= Managers.input:alias_object(SERVICE) then return end
	local _, failed = restore_originals(alias_obj)
	-- Anything still on our bind keeps its record, so the next save stays guarded and it can be put back later.
	for alias_name, _ in pairs(original) do
		if not failed[alias_name] then
			original[alias_name] = nil
			applied[alias_name] = nil
		end
	end
end

for _, method in ipairs({ "restore_default", "restore_default_by_devices", "load" }) do
	mod:hook("InputAliases", method, function(func, self, ...)
		pcall(before_game_rewrite, self)
		return func(self, ...)
	end)
end

-- Combos: the game re-checks the held button on every read, so letting go of it first loses the
-- release (a held attack or special gets stuck) and can start the plain action on the other button.
-- Instead, decide which action a press belongs to when the button goes down, and keep it until it's up.
local watches = {}     -- key string -> { device, index, enablers, disablers, allowed }
local old_watches = {}

-- Push to Talk (controller): the mic opens only for a press that started outside menus (player's option), and
-- stays off until that button is let go and pressed again. So a button still held when a menu closes, or
-- already down when the bind is made or changed, never opens it. A press started in play pauses while a menu is open.
local talks = {}       -- bind (key string) -> { name, device, index, down, ok }
local old_talks = {}

local function talk_blocked()
	return not mod:get("talk_in_menus") and Managers.ui ~= nil and Managers.ui:using_input(true)
end

-- Shut until the button is let go and pressed again.
close_talks = function()
	for _, list in ipairs({ talks, old_talks }) do
		for _, talk in pairs(list) do talk.down, talk.ok = true, false end
	end
end

-- Is this still the Push to Talk bind? Not if the mod is off, a rebuild failed or another button was picked.
local function talk_live(talk)
	if rebuild_due or mod_off() then return false end
	local alias_obj = Managers.input and Managers.input:alias_object(SERVICE)
	local row = alias_obj and alias_obj._aliases and alias_obj._aliases.voip_push_to_talk
	if type(row) ~= "table" then return false end
	for _, element in ipairs(row) do
		if element == talk.name then return true end
	end
	return false
end

-- Another action's combo is set off by this same press (both first buttons are held).
local function talk_unclear(talk)
	for name, watch in pairs(watches) do
		if name ~= talk.name and watch.device == talk.device and watch.index == talk.index and watch.allowed and watch.enablers and #watch.enablers > 0 then return true end
	end
	return false
end

-- Add these checks to a Push to Talk bind the game just built. The keyboard key is left alone.
local function guard_talk(action_rule, slot, info, name)
	local held = action_rule.key_alias == "voip_push_to_talk" and action_rule.callbacks[slot]
	if not held then return end
	-- Same bind on the same controller: binds were only rebuilt, so carry on. Anything else needs a new press.
	local talk = old_talks[name]
	if not talk or talk.device ~= info.device or talk.index ~= info.index then
		talk = { name = name, device = info.device, index = info.index, down = true, ok = false }
	end
	talks[name] = talk
	action_rule.callbacks[slot] = function()
		return talk.ok and talk_live(talk) and talk.device:active() and not talk_blocked() and held() or false
	end
end

-- Every frame, before the game reads the bind.
local function update_talks()
	for _, talk in pairs(talks) do
		if not talk.device:active() or not talk_live(talk) then
			talk.down, talk.ok = true, false -- controller dropped out or bind gone: wait for a real let go once it's back
		else
			local down = talk.device:held(talk.index)
			if not down then
				talk.ok = false
			elseif not talk.down then
				talk.ok = not talk_blocked() and not talk_unclear(talk)
			end
			talk.down = down
		end
	end
end

-- Both stick clicks: the left one is also Sprint, so "left is down" is not enough. A right click counts as the
-- pair only if the left one went down just before it. Otherwise it does its own job, at once: nothing ever waits.
-- One choice per right click, used by the pair and by the plain button, so they can never disagree.
local STICK_WINDOW = 0.2 -- seconds
local STICKS = {
	xbox_controller = { left = "xbox_controller_left_thumb", right = "xbox_controller_right_thumb" },
	ps4_controller = { left = "ps4_controller_l3", right = "ps4_controller_r3" },
}
local sticks = {}      -- device -> { left, right, left_down, left_t, together, tick }
local stick_tick = 0
local stick_t = 0

-- The left stick is old news until it is let go and clicked again.
local function forget_left(state)
	state.left_down, state.left_t = true, nil
end

local function stick_state(device)
	local state = sticks[device]
	local names = STICKS[device.device_type]
	if not state and names then
		state = { left = device:button_index(names.left), right = device:button_index(names.right), together = false }
		forget_left(state)
		sticks[device] = state
	end
	return state
end

-- Every frame, before any bind is decided.
local function update_sticks(t)
	t = t or stick_t
	local went_back = t < stick_t
	stick_t = t
	stick_tick = stick_tick + 1
	for _, watch in pairs(watches) do
		local device, state = watch.device, watch.sticks
		if state and state.tick ~= stick_tick then
			state.tick = stick_tick
			if went_back or not device:active() then
				forget_left(state)
			end
			if device:active() then
				local down = device:held(state.left)
				if not down then
					state.left_t = nil
				elseif not state.left_down then
					state.left_t = t
				end
				state.left_down = down
				if device:raw_device().pressed(state.right) then
					state.together = down and state.left_t ~= nil and t - state.left_t <= STICK_WINDOW + 0.000001
				end
			end
		end
	end
	-- Not in use any more (other device, other binds): start over when it comes back.
	for device, state in pairs(sticks) do
		if state.tick ~= stick_tick then sticks[device] = nil end
	end
end

local function modifier_on(watch, e)
	local state = watch.sticks
	if state and not mod_off() and e.device == watch.device and e.index == state.left then return state.together end
	return e.device:held(e.index)
end

local function modifiers_match(watch)
	for _, e in ipairs(watch.enablers or {}) do
		if not modifier_on(watch, e) then return false end
	end
	for _, e in ipairs(watch.disablers or {}) do
		if modifier_on(watch, e) then return false end
	end
	return true
end

-- The stick state for a bind on the right stick click that looks at the left one, else nil.
local function sticks_for(watch)
	local names = STICKS[watch.device.device_type]
	if not names or watch.index ~= watch.device:button_index(names.right) then return nil end
	local left = watch.device:button_index(names.left)
	for _, list in ipairs({ watch.enablers or {}, watch.disablers or {} }) do
		for _, e in ipairs(list) do
			if e.device == watch.device and e.index == left then return stick_state(watch.device) end
		end
	end
	return nil
end

mod:hook("InputService", "_rework_actions", function(func, self, ...)
	if self.type ~= SERVICE then return func(self, ...) end
	old_watches, watches = watches, {}
	old_talks, talks = talks, {}
	func(self, ...)
	old_watches, old_talks = {}, {}
end)

mod:hook("InputService", "_add_callback_to_action_rule", function(func, self, action_rule, name, ...)
	local info = self.type == SERVICE and self._active_keys_and_axes[name]
	local device_type = info and info.device.device_type
	if device_type ~= "xbox_controller" and device_type ~= "ps4_controller" then
		return func(self, action_rule, name, ...)
	end
	local count = #action_rule.callbacks
	if not (info.enablers or info.disablers) then
		func(self, action_rule, name, ...)
		guard_talk(action_rule, count + 1, info, name)
		return
	end

	local watch = watches[name]
	if not watch then
		watch = { device = info.device, index = info.index, enablers = info.enablers, disablers = info.disablers }
		watch.sticks = sticks_for(watch)
		local old = old_watches[name]
		if old and old.device == watch.device then
			watch.allowed = old.allowed -- binds rebuilt in the middle of a press
		else
			watch.allowed = modifiers_match(watch)
		end
		watches[name] = watch
	end

	-- Let the game build its plain callback, then add our check in place of its own.
	info.enablers, info.disablers = nil, nil
	func(self, action_rule, name, ...)
	info.enablers, info.disablers = watch.enablers, watch.disablers
	local plain = action_rule.callbacks[count + 1]
	if not plain then return end
	local default = self.ACTION_TYPES[action_rule.type].default_device_func
	action_rule.callbacks[count + 1] = function()
		-- Only if this outlives the mod being turned off: nothing else decides new presses then.
		if mod_off() and watch.device:raw_device().pressed(watch.index) then watch.allowed = modifiers_match(watch) end
		if watch.allowed then return plain() end
		return default()
	end
	guard_talk(action_rule, count + 1, info, name)
end)

mod:hook_safe("InputService", "update", function(self, dt, t)
	if self.type ~= SERVICE then return end
	update_sticks(t)
	for _, watch in pairs(watches) do
		if watch.device:raw_device().pressed(watch.index) then watch.allowed = modifiers_match(watch) end
	end
	update_talks()
end)

-- A Push to Talk button does nothing unless the game's Voice Chat setting is Push to Talk (2, also the PC default).
local function hint_voice_mode()
	if not mod:is_enabled() or (mod:get("push_to_talk") or "default") == "default" then return end
	local mode = Application.user_setting and Application.user_setting("sound_settings", "voice_chat")
	if mode == 0 or mode == 1 then mod:echo(mod:localize("voice_mode")) end
end

-- Extra Vibration lives in its own file. If it can't load, everything else still works.
do
	local ok, result = pcall(mod.io_dofile, mod, "ControllerPlus/scripts/mods/ControllerPlus/ControllerPlus_vibration")
	if ok and type(result) == "table" and type(result.stop) == "function" then
		mod.vibration = result
	else
		mod:error("extra vibration could not load: %s", tostring(result))
	end
end

mod.update = function()
	if mod.vibration then mod.vibration.update() end
end

-- Remember Weapon Special lives in its own file. If it can't load, everything else still works.
do
	local ok, result = pcall(mod.io_dofile, mod, "ControllerPlus/scripts/mods/ControllerPlus/ControllerPlus_special")
	if ok and type(result) == "table" and type(result.refresh) == "function" then
		mod.special = result
		pcall(result.refresh)
	else
		mod:error("remember special could not load: %s", tostring(result))
	end
end

mod.on_setting_changed = function(setting_id)
	if setting_id == "remember_special" then
		if mod.special then pcall(mod.special.refresh) end
		return -- no bind changes
	end
	if setting_id == "extra_vibration" then
		if mod.vibration then mod.vibration.refresh() end
		return
	end
	if setting_id == "talk_in_menus" then return end -- read live, no bind changes
	if setting_id == "reset_all" then
		if mod:get("reset_all") then
			for _, action in ipairs(ACTIONS) do mod:set(action.id, "default") end
			mod:set("reset_all", false)
		end
	end
	pcall(mod.apply_binds, true)
	pcall(warn_conflicts)
	if setting_id == "push_to_talk" then pcall(hint_voice_mode) end
end

mod.on_enabled = function()
	if mod.special then pcall(mod.special.refresh) end
	pcall(mod.apply_binds, true)
end

-- Mod reload (Ctrl+Shift+R): put every bind back first, so nothing of ours is left behind or saved.
mod.on_unload = function()
	if mod.vibration then mod.vibration.stop() end
	mod._force_default = true
	if mod.special then mod.special.forget() end
	close_talks()
	pcall(mod.apply_binds, false)
end

mod.on_disabled = function()
	if mod.vibration then mod.vibration.stop() end
	close_talks()
	talks, watches, sticks = {}, {}, {}
	if mod.special then mod.special.forget() end
	pcall(mod.apply_binds, false)
end
