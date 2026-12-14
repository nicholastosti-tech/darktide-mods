-- Controller Plus: move controller actions to any button from Mod Options.
-- Uses the game's own input calls (same ones its Custom layout uses).
-- Changes live only in memory: turning the mod off and restarting restores the game's binds.
local mod = get_mod("ControllerPlus")
local Shared = mod:io_dofile("ControllerPlus/scripts/mods/ControllerPlus/ControllerPlus_shared")
local InputUtils = require("scripts/managers/input/input_utils")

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
	alias_obj:set_keys_for_alias(alias_name, { d.type }, key_info(key_string), d.index)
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

local EXTRA_CHECK = { "wield_3_gamepad", "wield_5", "tactical_overlay", "weapon_inspect" }

-- Warn about any two actions on the same controller button, counting game defaults too.
-- Only warns when at least one of the two was changed in this mod.
local function warn_conflicts()
	local alias_obj = Managers.input and Managers.input:alias_object(SERVICE)
	if not alias_obj then return end

	local by_key = {}
	for _, action in ipairs(ACTIONS) do
		local key = key_signature(current_pad_key(alias_obj, action.aliases[1], "xbox_controller") or nil)
		if key then
			by_key[key] = by_key[key] or {}
			table.insert(by_key[key], action.id)
		end
	end

	-- Game actions this mod doesn't move, still checked so you know what you're covering up.
	for _, alias_name in ipairs(EXTRA_CHECK) do
		local key = key_signature(current_pad_key(alias_obj, alias_name, "xbox_controller") or nil)
		if key then
			by_key[key] = by_key[key] or {}
			table.insert(by_key[key], "game_" .. alias_name)
		end
	end

	for _, ids in pairs(by_key) do
		for i = 1, #ids do
			for j = i + 1, #ids do
				local a, b = ids[i], ids[j]
				local changed = (mod:get(a) or "default") ~= "default" or (mod:get(b) or "default") ~= "default"
				local natural = NATURAL_PAIRS[a] and NATURAL_PAIRS[a][b]
				if changed and not natural then
					mod:echo(mod:localize("conflict", mod:localize(a), mod:localize(b)))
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
			local touched = false
			for _, d in ipairs(DEVICES) do
				local base = original[alias_name][d.type] or nil
				local want = with_disablers((desired[alias_name] and desired[alias_name][d.type]) or base, d.type, combos)
				local cur = current_pad_key(alias_obj, alias_name, d.type) or nil
				if want ~= cur then
					set_pad_key(alias_obj, alias_name, d, want)
					mod:info("bind %s (%s): %s -> %s", alias_name, d.type, tostring(cur), tostring(want))
					changed = true
				end
				if want ~= base then touched = true end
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

	if changed then
		mod._applying = true
		pcall(input_manager.apply_alias_changes, input_manager, SERVICE)
		mod._applying = false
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
	if status == "enter" then pcall(mod.apply_binds, false) end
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
	for alias_name, keys in pairs(original) do
		for _, d in ipairs(DEVICES) do pcall(set_pad_key, alias_obj, alias_name, d, keys[d.type] or nil) end
	end
	local result = func(self, service_type, ...)
	for alias_name, keys in pairs(applied) do
		for _, d in ipairs(DEVICES) do pcall(set_pad_key, alias_obj, alias_name, d, keys[d.type] or nil) end
	end
	return result
end)

mod.on_setting_changed = function(setting_id)
	if setting_id == "reset_all" then
		if mod:get("reset_all") then
			for _, action in ipairs(ACTIONS) do mod:set(action.id, "default") end
			mod:set("reset_all", false)
		end
	end
	pcall(mod.apply_binds, true)
	pcall(warn_conflicts)
end

mod.on_enabled = function()
	pcall(mod.apply_binds, true)
end

-- Mod reload (Ctrl+Shift+R): put every bind back first, so nothing of ours is left behind or saved.
mod.on_unload = function()
	mod._force_default = true
	pcall(mod.apply_binds, false)
end

mod.on_disabled = function()
	pcall(mod.apply_binds, false)
end
