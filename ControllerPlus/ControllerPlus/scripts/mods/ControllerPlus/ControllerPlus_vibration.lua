-- Extra Vibration: a short rumble when something happens to the player's own character. Only things the player has
-- already done or felt, nothing about hidden enemies or teammates.
-- The game's own vibrations (Wwise) never reach some controllers. The engine's rumble effects do. Every effect has its
-- own end, so nothing can get stuck.
local mod = get_mod("ControllerPlus")
local InputDevice = require("scripts/managers/input/input_device")

local PAD = "xbox_controller"
local MOTORS = { "left", "right" } -- the engine's names for the two motors of an Xbox controller
local MOTOR_CALLS = { "num_rumble_motors", "rumble_motor_id", "rumble_effect", "stop_rumble_effect", "set_rumble_enabled" }
local GAP = 0.1 -- seconds between two starts
local WAIT = 0.15 -- a moment that could not start by then is forgotten
local BIG_LOSS = 0.1 -- part of the full health
local LOSS_TIME = 0.2 -- seconds

-- { seconds, strength 0 to 1 }
local LEVELS = {
	enhanced = {
		shot = { 0.12, 0.35 },
		light = { 0.2, 0.5 },
		push = { 0.2, 0.5 },
		heavy = { 0.3, 0.8 },
		toughness = { 0.25, 1 },
		landing = { 0.25, 1 },
		health = { 0.25, 1 },
		guard = { 0.5, 1 },
		down = { 0.5, 1 },
	},
	intense = {
		shot = { 0.15, 0.6 },
		block = { 0.15, 0.6 },
		light = { 0.25, 0.8 },
		push = { 0.25, 0.8 },
		heavy = { 0.4, 1 },
		toughness = { 0.5, 1 },
		landing = { 0.5, 1 },
		health = { 0.5, 1 },
		guard = { 1, 1 },
		down = { 1, 1 },
	},
}
local TEST = { "light", "heavy", "guard" }

local vibration = {}
local level -- the chosen table of LEVELS, or nil = off
local waiting -- { name, seconds, strength, at, unit }
local running -- { device, raw, id, strength, ends, effects }
local last_start = -1
local step = 0
local failed, switched_on = false, false
local played = {} -- how often each moment was played, for the log

-- What the last frame looked like
local own_unit, was_down, full_health
local seen_at, seen_health = {}, {}
local swing, swing_t

local function now()
	return Application.time_since_launch()
end

local function say(id, ...)
	mod:echo(mod:localize(id, ...))
end

-- What stands in the way ---------------------------------------------------------------------------------

-- Why the player must not get a vibration now, or nil. Only reads the game's own state, never changes it.
local function game_says_no(device)
	if not device:raw_device().active() then
		return "vibration_use_pad" -- the game may notice that a moment later
	end

	local input_manager = Managers.input
	local state, time = Managers.state, Managers.time

	if not input_manager or not state or not state.game_mode or not time or not time:has_timer("gameplay") or Managers.ui:view_active("loading_view") then
		return "vibration_not_ready"
	elseif not Window.has_focus() then
		return "vibration_not_ready"
	elseif not input_manager._user_rumble_state then
		return "vibration_game_off"
	elseif not input_manager._device_wwise_rumble_state or input_manager._wwise_rumble_suppression then
		return "vibration_paused"
	elseif (Managers.save:account_data().input_settings.rumble_intensity or 50) <= 0 then
		return "vibration_strength_zero"
	end

	return nil
end

local function blocked()
	local device = InputDevice.last_pressed_device

	if not device or not device:can_rumble() or not device:active() then
		return "vibration_use_pad"
	elseif device.device_type ~= PAD then
		return "vibration_xbox_only"
	end

	local ok, reason = pcall(game_says_no, device)

	return not ok and "vibration_not_ready" or reason
end

-- The motors ---------------------------------------------------------------------------------------------

-- The controller's own number, where the engine has one.
local function device_id(raw)
	return type(raw.device_id) == "function" and raw.device_id() or nil
end

-- Both motors by name, never by a guessed number.
local function find_motors(raw)
	for _, name in ipairs(MOTOR_CALLS) do
		assert(type(raw[name]) == "function", "the engine has no " .. name)
	end

	local count = raw.num_rumble_motors()

	assert(type(count) == "number" and count >= 2, "motors: " .. tostring(count))

	local ids = {}

	for i, name in ipairs(MOTORS) do
		local id = raw.rumble_motor_id(name)

		assert(type(id) == "number" and id >= 0 and id % 1 == 0, name .. " motor: " .. tostring(id))

		ids[i] = id
	end

	assert(ids[1] ~= ids[2], "both motors have the same number")

	return ids
end

-- Only our own effects, and only on the controller they were started on.
local function cut_short()
	local pulse = running

	running = nil

	if pulse and now() < pulse.ends and pulse.raw.active() and device_id(pulse.raw) == pulse.id then
		for _, effect in ipairs(pulse.effects) do
			pulse.raw.stop_rumble_effect(effect[1], effect[2])
		end
	end
end

local function start(seconds, strength)
	local device = InputDevice.last_pressed_device
	local raw = device:raw_device()
	local motors = find_motors(raw)
	local slider = math.min(math.max((Managers.save:account_data().input_settings.rumble_intensity or 50) / 100, 0), 1)
	local power = strength * slider

	if not switched_on then
		raw.set_rumble_enabled(true) -- stays on until the game is restarted, no saved setting

		switched_on = true
	end

	cut_short()

	last_start = now()
	running = { device = device, raw = raw, id = device_id(raw), strength = strength, ends = last_start + seconds, effects = {} }

	for _, motor in ipairs(motors) do
		local effect = raw.rumble_effect(motor, { frequency = 0, attack = 0, attack_level = power, decay = 0, sustain = seconds, sustain_level = power, release = 0 })

		assert(type(effect) == "number", "no effect number: " .. tostring(effect))

		running.effects[#running.effects + 1] = { motor, effect }
	end
end

-- One error is enough: nothing more until the mod reloads or the game restarts. Binds are not touched by this.
local function give_up(err)
	failed, waiting = true, nil

	pcall(cut_short)
	mod:error("extra vibration is off: %s", tostring(err))
	say("vibration_failed")
end

-- Which moment ------------------------------------------------------------------------------------------

local function local_unit()
	local player = Managers.player and Managers.player:local_player_safe(1)
	local unit = player and player.player_unit

	return unit and Unit.alive(unit) and unit or nil
end

-- The strongest one waits for its turn, then the longest. It belongs to the body it happened to.
local function offer(name)
	local pulse = level and not failed and mod:is_enabled() and level[name]

	local unit = pulse and local_unit()

	if not unit then
		return
	end

	local t = now()

	if waiting and waiting.unit == unit and t - waiting.at <= WAIT and (waiting.strength > pulse[2] or waiting.strength == pulse[2] and waiting.seconds >= pulse[1]) then
		return
	end

	waiting = { name = name, seconds = pulse[1], strength = pulse[2], at = t, unit = unit }
end

local function play_waiting(t)
	if t - waiting.at > WAIT or waiting.unit ~= local_unit() then
		waiting = nil

		return
	elseif t - last_start < GAP then
		return
	elseif running and (running.strength > waiting.strength or running.strength == waiting.strength and running.ends >= t + waiting.seconds) then
		return
	end

	local pulse = waiting

	waiting = nil

	start(pulse.seconds, pulse.strength)

	played[pulse.name] = (played[pulse.name] or 0) + 1
end

local function forget_health()
	for i = #seen_at, 1, -1 do
		seen_at[i], seen_health[i] = nil, nil
	end
end

-- The next look only learns how things are. Nothing that happened in between is played.
local function forget_player()
	own_unit, was_down, full_health = nil, nil, nil

	forget_health()
end

-- Health really lost within a moment, whatever caused it. One loss counts once.
local function watch_health(unit, t)
	local health = ScriptUnit.has_extension(unit, "health_system")

	if not health then
		return forget_health()
	end

	local current, full = health:current_health(), health:max_health()

	if full ~= full_health then
		full_health = full

		forget_health()
	end

	while seen_at[1] and t - seen_at[1] > LOSS_TIME do
		table.remove(seen_at, 1)
		table.remove(seen_health, 1)
	end

	local highest = current

	for i = 1, #seen_health do
		highest = math.max(highest, seen_health[i])
	end

	if full > 0 and highest - current >= full * BIG_LOSS then
		forget_health()
		offer("health")
	end

	seen_at[#seen_at + 1], seen_health[#seen_health + 1] = t, current
end

local function watch_player(t)
	local unit = local_unit()

	if unit ~= own_unit then
		forget_player()

		own_unit = unit
	end

	local data = unit and ScriptUnit.has_extension(unit, "unit_data_system")

	if not data or data.is_resimulating then
		return forget_player()
	end

	local down = data:read_component("character_state").state_name == "knocked_down"

	if down and was_down == false then
		offer("down")
	end

	if down ~= was_down then
		was_down = down

		forget_health()
	end

	if not down then
		watch_health(unit, t)
	end
end

vibration.stop = function ()
	waiting = nil

	forget_player()

	local ok, err = pcall(cut_short)

	if not ok then
		give_up(err)
	end
end

-- Every frame
local function update()
	local t = now()

	if running and t >= running.ends then
		running = nil
	end

	local free = mod:is_enabled() and not blocked()

	if not free or running and InputDevice.last_pressed_device ~= running.device then
		waiting = nil

		cut_short()
	end

	if free and level then
		watch_player(t)
	else
		forget_player()
	end

	if waiting then
		play_waiting(t)
	end
end

vibration.update = function ()
	if failed or not level and not running and not waiting then
		return
	end

	local ok, err = pcall(update)

	if not ok then
		give_up(err)
	end
end

vibration.refresh = function ()
	level = LEVELS[mod:get("extra_vibration")]

	vibration.stop()
end

-- For the log: does it do what it should in a mission?
vibration.report = function ()
	local list = {}

	for name, count in pairs(played) do
		list[#list + 1] = name .. " " .. count
	end

	table.sort(list)

	if #list > 0 then
		mod:info("vibrations played: %s", table.concat(list, ", "))
	end

	played = {}
end

-- The moments --------------------------------------------------------------------------------------------

-- Our part never gets in the game's way.
local function watch(object, method, handler)
	mod:hook_safe(object, method, function (...)
		if not level or failed then
			return
		end

		local ok, err = pcall(handler, ...)

		if not ok then
			give_up(err)
		end
	end)
end

local function is_enemy(unit)
	local data = ScriptUnit.has_extension(unit, "unit_data_system")
	local breed = data and data:breed()

	return breed and breed.breed_type == "minion"
end

local function is_own(unit)
	return unit == local_unit()
end

local function replaying(unit)
	local data = ScriptUnit.has_extension(unit, "unit_data_system")

	return not data or data.is_resimulating
end

-- A swing counts once, with the first enemy it hurts.
local function melee_hit(action, hit_unit, damage_profile, _, _, damage)
	if not damage or damage <= 0 or not is_own(action._player_unit) or replaying(action._player_unit) then
		return
	end

	local started = action._weapon_action_component.start_t

	if swing == action and swing_t == started or not is_enemy(hit_unit) then
		return
	end

	swing, swing_t = action, started

	offer(damage_profile and damage_profile.melee_attack_strength == "heavy" and "heavy" or "light")
end

local function shot(action)
	if is_own(action._player_unit) and not replaying(action._player_unit) then
		offer("shot")
	end
end

-- A class copies what it inherits, so the second one needs its own.
for _, class_name in ipairs({ "ActionSweep", "ActionMeleeExplosive" }) do
	watch(class_name, "_play_hit_effects", melee_hit)
end

for _, class_name in ipairs({ "ActionShootHitScan", "ActionShootPellets", "ActionShootProjectile", "ActionShootBeam", "ActionShootFlamerGas", "ActionShootFlamerGasBurst" }) do
	watch(class_name, "_shoot", shot)
end

watch("ActionPush", "_play_push_rumble", function (action, count)
	if count and count > 0 and is_own(action._player_unit) then
		offer("push")
	end
end)

watch("PlayerUnitWeaponExtension", "blocked_attack", function (weapons, _, _, block_broken)
	if is_own(weapons._unit) then
		offer(block_broken and "guard" or "block")
	end
end)

watch("AttackReportManager", "add_attack_result", function (_, _, attacked_unit, _, _, _, _, _, attack_result)
	if attack_result == "toughness_broken" and is_own(attacked_unit) then
		offer("toughness")
	end
end)

-- Waits until the game itself loads this file. Loading it ourselves would be too early for it.
-- DMF can hand us the same table more than once, and hooking it again puts a warning in the chat.
local hooked_fall = setmetatable({}, { __mode = "k" })

mod:hook_require("scripts/extension_systems/character_state_machine/character_states/utilities/fall", function (Fall)
	if type(Fall) ~= "table" or type(Fall.trigger_impact_sound) ~= "function" or hooked_fall[Fall] then
		return
	end

	watch(Fall, "trigger_impact_sound", function (unit, _, constants, locomotion, in_air)
		if is_own(unit) and not replaying(unit) and Fall.can_damage(unit, constants, locomotion, in_air) then
			offer("landing")
		end
	end)

	hooked_fall[Fall] = true
end)

-- Test Vibration ----------------------------------------------------------------------------------------

-- One press = one vibration, at the chosen level. With Extra Vibration off it shows Enhanced.
mod.test_vibration = function ()
	if not mod:is_enabled() or running and now() < running.ends or now() - last_start < GAP then
		return
	elseif failed then
		return say("vibration_failed")
	end

	local reason = blocked()

	if reason then
		return say(reason)
	end

	step = step % #TEST + 1

	local name = TEST[step]
	local pulse = (level or LEVELS.enhanced)[name]
	local ok, err = pcall(start, pulse[1], pulse[2])

	if not ok then
		return give_up(err)
	end

	say("vibration_test_" .. name)
end

vibration.refresh()

return vibration
