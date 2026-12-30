-- Remember Weapon Special: the game forgets a special pressed too early in a swing (mostly after 0.2 to 0.4
-- seconds). This gives such a press one more try, at the moment the game would accept it, and never later than
-- MAX_AGE. The first press always goes through untouched. The second one is an ordinary press in the player's own
-- input, written before the game reads and sends that frame. Anything unclear means no second try.
-- Idea: Guarantee Special Action by KamiUnitY. Own code, own method.
local mod = get_mod("ControllerPlus")

local PRESS = "weapon_extra_pressed"
local MAX_AGE = 0.5 -- seconds
-- Only specials that are one quick move. Nothing that stays on, is held or gets charged.
local QUICK = { sweep = true, push = true, ranged_load_special = true }
local SLOTS = { slot_primary = true, slot_secondary = true }
local STATES = { walking = true, sprinting = true, dodging = true, sliding = true, jumping = true, falling = true }
-- A new press of any of these ends the memory.
local OTHER = {
	"action_one_pressed", "action_two_pressed", "weapon_reload_pressed", "interact_pressed", "interact_inspect_pressed",
	"quick_wield", "wield_scroll_down", "wield_scroll_up", "wield_1", "wield_2", "wield_3", "wield_3_gamepad", "wield_4",
	"wield_5", "combat_ability_pressed", "grenade_ability_pressed", "jump", "sprint", "dodge",
}

local special = {}
local routes = setmetatable({}, { __mode = "k" }) -- weapon template -> name of its quick special, or false
local request = nil -- the one press that may get a second try
local on, failed = false, false

-- Which weapons ------------------------------------------------------------------------------------------

-- What an action input can start: how many places, and whether all of them are quick moves.
local function targets(template, name)
	local count, quick = 0, true
	local function add(action_name)
		local action = template.actions[action_name]
		count = count + 1
		quick = quick and action ~= nil and QUICK[action.kind] == true
	end
	-- Started or stopped by the game itself: not a plain press.
	local function automatic(list)
		for _, config in pairs(list or {}) do
			if config.input_name == name then count, quick = count + 1, false end
		end
	end
	for action_name, action in pairs(template.actions) do
		if action.start_input == name then add(action_name) end
		if action.stop_input == name then count, quick = count + 1, false end
		local chain = action.allowed_chain_actions and action.allowed_chain_actions[name]
		if chain then
			if chain.action_name then add(chain.action_name) end
			for i = 1, #chain do add(chain[i].action_name) end
		end
		automatic(action.running_action_state_to_action_input)
		automatic(action.conditional_state_to_action_input)
	end
	automatic(template.conditional_state_to_action_input)
	return count, quick
end

local function uses_special_key(input)
	if type(input) ~= "table" then return type(input) == "string" and input:find("^weapon_extra") ~= nil end
	for _, name in ipairs(input) do
		if uses_special_key(name) then return true end
	end
	return false
end

-- The name of the weapon's special if the key does exactly one thing on it: one press, one quick move.
special.find_route = function(template)
	local found
	for name, config in pairs(template.action_inputs or {}) do
		local sequence, uses = config.input_sequence or {}, false
		for _, element in ipairs(sequence) do
			for _, input in ipairs(element.inputs or { element }) do
				uses = uses or uses_special_key(input.input) or uses_special_key(input.hold_input)
			end
		end
		if uses then
			local count, quick = targets(template, name)
			if count > 0 then
				local first = sequence[1]
				local plain = #sequence == 1 and first.input == PRESS and first.value == true and not (first.inputs or first.duration or first.time_window or first.hold_input or first.input_setting)
				if found or not quick or not plain or type(config.buffer_time) ~= "number" or config.buffer_time >= MAX_AGE then return false end
				found = name
			end
		end
	end
	return found or false
end

local function route(template)
	if routes[template] == nil then routes[template] = special.find_route(template) end
	return routes[template]
end

-- Now ----------------------------------------------------------------------------------------------------

-- The local player's weapon and the game's own parts that decide about it, or nil.
local function current(input_handler)
	local player = input_handler._player
	if not player or player ~= Managers.player:local_player_safe(1) then return nil end
	local unit = player.player_unit
	if not unit or not Unit.alive(unit) then return nil end
	local weapons = ScriptUnit.has_extension(unit, "weapon_system")
	local inputs = ScriptUnit.has_extension(unit, "action_input_system")
	local data = ScriptUnit.has_extension(unit, "unit_data_system")
	local parser = inputs and inputs._action_input_parsers.weapon_action
	if not weapons or not parser or not data or not STATES[data:read_component("character_state").state_name] then return nil end
	local slot = weapons._inventory_component.wielded_slot
	local weapon = SLOTS[slot] and weapons._weapons[slot]
	local actions = weapons._action_handler
	local weapon_action = actions._registered_components.weapon_action
	if not weapon or actions._block_actions or weapon_action.component.template_name ~= weapon.weapon_template.name then return nil end
	return { weapon = weapon, template = weapon.weapon_template, weapons = weapons, inputs = inputs, parser = parser, actions = actions, running = weapon_action.running_action }
end

-- The one action the special would start from here, or nil (none, several, or an attack is being charged).
local function target(now, name)
	if now.running then
		local settings = now.running:action_settings()
		local chain = settings.kind ~= "windup" and settings.allowed_chain_actions and settings.allowed_chain_actions[name]
		return chain and chain.action_name or nil -- a list has no name of its own
	end
	local found
	for action_name, action in pairs(now.template.actions) do
		if action.start_input == name then
			if found then return nil end
			found = action_name
		end
	end
	return found
end

-- No press is waiting (except our special, if its name is given) and no attack, block or aim is going on in the
-- game's input queue.
local function idle(parser, name)
	local i = parser._ring_buffer_index
	local waiting = parser:peek_next_input()
	return (waiting == nil or waiting == name) and parser:_hierarchy_position_is_base(parser._hierarchy_position[i]) and not parser:_has_running_sequences(parser._sequences[i])
end

-- A part of the interface (a vote, a wheel) has taken the special's key.
local function taken_by_ui(service)
	local rule = service._actions[PRESS]
	for _, key in ipairs(rule and service._aliases[rule.key_alias] or {}) do
		if Managers.ui:inputs_in_use()[key] then return true end
	end
	return false
end

-- Right before the game reads this step's input. t is the game's fixed time.
local function step(input_handler, t, frame, service)
	local lookup, cache, offset = input_handler._action_lookup, input_handler._ephemeral_action_cache, input_handler._num_actions
	local index = lookup[PRESS] - offset
	local pressed, other = cache[index], false
	for i = 1, #OTHER do other = other or cache[lookup[OTHER[i]] - offset] end

	-- The game empties the cache at every step and we only write below, so this is always a real press.
	if pressed or other or service:is_null_service() then
		request = nil
		if not pressed or other or service:is_null_service() then return end
		local now = current(input_handler)
		local name = now and route(now.template)
		local wanted = name and idle(now.parser, name) and target(now, name)
		if wanted then
			request = { frame = frame, deadline = t + MAX_AGE, name = name, target = wanted, weapon = now.weapon, actions = now.actions, inputs = now.inputs }
		end
		return
	end

	if not request then return end
	local now = frame > request.frame and t <= request.deadline and current(input_handler)
	if not now or now.weapon ~= request.weapon or taken_by_ui(service) then
		request = nil
		return
	end
	if not idle(now.parser) then return end
	if target(now, request.name) ~= request.target then
		request = nil
		return
	end
	if now.running and not now.running:allow_chain_actions() then return end
	if now.weapons:action_input_is_currently_valid("weapon_action", request.name, PRESS, t) then
		request = nil
		cache[index] = true
	end
end

-- Called by the main file -------------------------------------------------------------------------------

special.forget = function()
	request = nil
end

special.refresh = function()
	request = nil
	on = mod:get("remember_special") == true
end

mod:hook("HumanInputHandler", "fixed_update", function(func, self, dt, t, frame, service, ...)
	if on and not failed then
		local ok, err = pcall(step, self, t, frame, service)
		if not ok then
			failed, request = true, nil
			mod:error("remember special: %s", tostring(err))
		end
	end
	return func(self, dt, t, frame, service, ...)
end)

-- The input starts over, or the server corrected us: nothing old may come back.
mod:hook_safe("HumanInputHandler", "initialize_client_fixed_frame", special.forget)
mod:hook_safe("PlayerUnitActionInputExtension", "mispredict_happened", function(self)
	if request and self == request.inputs then request = nil end
end)

-- Something started on the weapon: the special itself, or anything else. Both end the memory.
mod:hook_safe("ActionHandler", "start_action", function(self)
	if request and self == request.actions then request = nil end
end)

return special
