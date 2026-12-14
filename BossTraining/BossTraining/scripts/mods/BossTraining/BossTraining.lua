-- Boss Training: 1v1 a chosen boss in the Psykhanium with real damage.
-- Psykhanium (game mode "shooting_range") runs with this PC as the server
-- (host_singleplay), so spawning and damage are local. Nothing online.
-- Method learned from (not copied): creature_spawner (Aussiemon),
-- DatatideTestSpawner (CNLenoli), SoloPlay (deluxghost), ImprovedMeatGrinder
-- and controlled_chaos (deathbeam repo), plus the game's own training steps.
--
-- Crash safety: every action runs inside pcall. If anything errors, the mod
-- stops itself for the rest of this Psykhanium visit, gives back the normal
-- Psykhanium, and prints one line in chat. All hooks pass straight through
-- whenever the mod is not active.
local mod = get_mod("BossTraining")

local PlayerUnitStatus = require("scripts/utilities/attack/player_unit_status")
local PlayerDeath = require("scripts/utilities/player_death")
local LiquidArea = require("scripts/extension_systems/liquid_area/utilities/liquid_area")
local LiquidAreaTemplates = require("scripts/settings/liquid_area/liquid_area_templates")
local NavQueries = require("scripts/utilities/nav_queries")
local PlayerMovement = require("scripts/utilities/player_movement")

local GAME_MODE = "shooting_range"
local MISSION = "tg_shooting_range"
local ENEMY_SIDE_ID = 2
local RESET_DELAY = 2
local ASSIST_RETRY = 3
local ASSIST_TIMEOUT = 10 -- give up waiting and reset anyway
local WATCHDOG_TIME = 15
local FIRE_RESPAWN_DELAY = 1
local KEY_DEBOUNCE = 0.5
-- The scab bomber's fire patch: same fire damage as a barrel, and its effects
-- are always loaded (every enemy type is loaded in every mission).
local FIRE_TEMPLATE = "renegade_grenadier_fire_grenade"
local FIRE_OFFSET = 7       -- meters to the right of the start point
local BOSS_DISTANCE = 15    -- meters in front of the start point

local BOSS_ORDER = {
	"twin_sword", "twin_pistol", "twins_both", "beast_of_nurgle", "plague_ogryn",
	"chaos_spawn", "scab_captain", "dreg_captain", "daemonhost",
}
local BOSSES = {
	twin_sword = { "renegade_twin_captain_two" },
	twin_pistol = { "renegade_twin_captain" },
	twins_both = { "renegade_twin_captain_two", "renegade_twin_captain" },
	beast_of_nurgle = { "chaos_beast_of_nurgle" },
	plague_ogryn = { "chaos_plague_ogryn" },
	chaos_spawn = { "chaos_spawn" },
	scab_captain = { "renegade_captain" },
	dreg_captain = { "cultist_captain" },
	daemonhost = { "chaos_daemonhost", passive = true },
}
local TWINS = { renegade_twin_captain = true, renegade_twin_captain_two = true }

-- Same challenge/resistance pairs as the real mission board.
local DIFFICULTIES = {
	sedition = { 1, 1 },
	uprising = { 2, 2 },
	malice = { 3, 3 },
	heresy = { 4, 4 },
	damnation = { 5, 4 },
	auric = { 5, 5 },
}

-- state ---------------------------------------------------------------------
local st = {
	setup = false,
	broken = false,
	phase = "idle",     -- idle | fight | down_wait | assisting
	reset_t = 0,
	assist_t = 0,
	assist_started_t = 0,
	bosses = {},
	fire = nil,
	fire_gone_t = nil,
	last_key_t = -100,
	setup_t = 0,
	fire_warned = false,
	stopped_loops = {},  -- enemy loops we stopped, restarted exactly on teardown
	watchdog_until = nil, -- keep reviving after teardown if you were down
	watchdog_t = 0,
}

local function now()
	return Managers.time and Managers.time:time("gameplay") or 0
end

local function in_psykhanium()
	local gm = Managers.state and Managers.state.game_mode
	local session = Managers.state and Managers.state.game_session
	if not gm or not session then
		return false
	end
	return gm:game_mode_name() == GAME_MODE and session:is_server() or false
end

local function active()
	return not st.broken and mod:is_enabled() and in_psykhanium()
end

local function local_player()
	return Managers.player and Managers.player:local_player(1)
end

local function player_unit()
	local player = local_player()
	local unit = player and player.player_unit
	return (unit and ALIVE[unit]) and unit or nil
end

local function scenario_system()
	local ext = Managers.state and Managers.state.extension
	return ext and ext:system("scripted_scenario_system")
end

local function start_pose()
	local system = scenario_system()
	if not system then
		return nil
	end
	local ok, unit = pcall(system.get_directional_unit, system, "arena_middle")
	if not ok or not unit then
		return nil
	end
	return Unit.local_position(unit, 1), Unit.local_rotation(unit, 1)
end

local function on_nav(position)
	local system = scenario_system()
	local p = NavQueries.position_on_mesh(system:nav_world(), position, 2, 2, system:traverse_logic())
	return p
end

local function set_invulnerable(value)
	local unit = player_unit()
	local health = unit and ScriptUnit.has_extension(unit, "health_system")
	if health then
		health:set_invulnerable(value)
	end
end

local function teleport_to_start()
	local player = local_player()
	local position, rotation = start_pose()
	if player and player.player_unit and position then
		PlayerMovement.teleport(player, position, rotation)
	end
end

local function boss_label(key)
	return mod:localize("opt_" .. key)
end

-- forward declarations
local teardown

-- Runs fn safely. On error: report once, give back the normal Psykhanium.
local function safe(what, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not st.broken then
		st.broken = true
		mod:echo("Boss Training stopped itself after an error (" .. what .. "). Normal Psykhanium restored. Error saved to the game log.")
		mod:error("%s: %s", what, tostring(err))
		pcall(teardown, true)
	end
	return ok
end

-- Psykhanium overrides (all pass through when not active) -------------------

-- 1) No target-enemy loops while Boss Training is on.
local function is_enemy_loop(alias, name)
	return alias == "shooting_range" and type(name) == "string" and string.find(name, "enemies_loop", 1, true) ~= nil
end

mod:hook("ScriptedScenarioSystem", "start_parallel_scenario", function(func, self, alias, name, t)
	if active() and is_enemy_loop(alias, name) then
		return
	end
	return func(self, alias, name, t)
end)

local function stop_enemy_loops()
	local system = scenario_system()
	local running = system and system._parallel_scenarios and system._parallel_scenarios.shooting_range
	if not running then
		return
	end
	local names = {}
	for name in pairs(running) do
		if is_enemy_loop("shooting_range", name) then
			names[#names + 1] = name
		end
	end
	for _, name in ipairs(names) do
		system:stop_parallel_scenario("shooting_range", name, now(), true)
		st.stopped_loops[name] = true
	end
end

-- 2) Enemies can see you (the Psykhanium normally hides you every frame).
-- The step keeps calling step.boss_training_fn, which each mod load replaces,
-- so a mod reload never leaves an old copy in charge.
local function unperceivable_override(system, player)
	if not active() then
		return nil -- let the game's own condition run
	end
	if player and player.player_unit and system:has_scenario_buff(player.player_unit, "tg_player_unperceivable") then
		system:remove_scenario_buff(player.player_unit, "tg_player_unperceivable")
	end
	return false
end

local function wrap_unperceivable(steps)
	local step = steps and steps.sr_unperceivable_loop
	if not step then
		return
	end
	step.boss_training_fn = unperceivable_override
	if step.boss_training_original then
		return
	end
	local original = step.condition_func
	step.boss_training_original = original
	step.condition_func = function(system, player, ...)
		local override = step.boss_training_fn
		if override then
			local ok, result = pcall(override, system, player)
			if ok and result ~= nil then
				return result
			end
		end
		return original(system, player, ...)
	end
end

mod:hook_require("scripts/extension_systems/training_grounds/shooting_range_steps", wrap_unperceivable)

-- 3) Enemy perception on for units spawned while this is on.
mod:hook("GameModeManager", "should_disable_minion_perception", function(func, self, ...)
	if active() then
		return false
	end
	return func(self, ...)
end)

-- 4) Boss health bar (normally blocked in this game mode).
mod:hook("HudElementBossHealth", "event_boss_encounter_start", function(func, self, ...)
	local gm = Managers.state and Managers.state.game_mode
	if not (active() and gm) then
		return func(self, ...)
	end
	gm.game_mode_name = function()
		return "boss_training"
	end
	local ok, err = pcall(func, self, ...)
	gm.game_mode_name = nil -- back to the class method
	if not ok then
		mod:error("boss bar: %s", tostring(err))
	end
end)

-- 5) Difficulty, set when the Psykhanium loads.
mod:hook_safe("MechanismOnboarding", "init", function(self)
	if not mod:is_enabled() then
		return
	end
	local data = self._mechanism_data
	local context = self._context
	if not data or not context or context.mission_name ~= MISSION then
		return
	end
	local pick = DIFFICULTIES[mod:get("difficulty")]
	if pick then
		data.challenge = pick[1]
		data.resistance = pick[2]
	end
end)

-- 6) No real death while this is on: anything that would kill you downs you.
mod:hook(PlayerDeath, "die", function(func, unit, ...)
	if active() and unit == player_unit() then
		local ok = pcall(function()
			local unit_data = ScriptUnit.has_extension(unit, "unit_data_system")
			local character_state = unit_data and unit_data:read_component("character_state")
			if character_state and not PlayerUnitStatus.is_knocked_down(character_state) then
				PlayerDeath.knock_down(unit)
			end
		end)
		if ok then
			return
		end
	end
	return func(unit, ...)
end)

-- fire ----------------------------------------------------------------------

local function spawn_fire()
	st.fire = nil
	st.fire_gone_t = now()
	local position, rotation = start_pose()
	local template = LiquidAreaTemplates[FIRE_TEMPLATE]
	if not position or not template then
		return
	end
	-- The fire needs the liquid system's navigation data. If the Psykhanium
	-- has not set it up (yet), skip and try again later instead of erroring.
	local ext = Managers.state and Managers.state.extension
	local liquid_system = ext and ext:system("liquid_area_system")
	if not (liquid_system and liquid_system:is_traverse_logic_initialized()) then
		if not st.fire_warned and now() - st.setup_t > 10 then
			st.fire_warned = true
			mod:echo("Boss Training: the fire patch is not available here.")
		end
		return
	end
	local system = scenario_system()
	st.fire = LiquidArea.try_create(position + Quaternion.right(rotation) * FIRE_OFFSET, Vector3.down(), system:nav_world(), template)
	if st.fire then
		st.fire_gone_t = nil
	end
end

local function delete_unit(unit)
	if unit and ALIVE[unit] then
		Managers.state.unit_spawner:mark_for_deletion(unit)
	end
end

-- fight ---------------------------------------------------------------------

local function clear_minions()
	local spawn = Managers.state and Managers.state.minion_spawn
	if spawn then
		spawn:delete_units() -- keeps minions with an owner (e.g. your dog)
	end
	st.bosses = {}
end

local function start_fight()
	local unit = player_unit()
	local position, rotation = start_pose()
	local key = mod:get("boss")
	local pick = BOSSES[key]
	if not pick then
		key, pick = "twin_sword", BOSSES.twin_sword
	end
	if not unit or not position then
		return
	end
	clear_minions()
	set_invulnerable(false)
	local forward = Quaternion.forward(rotation)
	local facing = Quaternion.look(-forward, Vector3.up())
	for i, breed_name in ipairs(pick) do
		local side = Quaternion.right(rotation) * ((i - 1) * 4)
		local pos = on_nav(position + forward * BOSS_DISTANCE + side) or on_nav(position + forward * 6 + side)
		if pos then
			local params = Managers.state.minion_spawn:request_param_table()
			if not pick.passive then
				params.optional_aggro_state = "aggroed"
				params.optional_target_unit = unit
			end
			local boss = Managers.state.minion_spawn:spawn_minion(breed_name, pos, facing, ENEMY_SIDE_ID, params)
			if boss then
				st.bosses[#st.bosses + 1] = boss
				if TWINS[breed_name] then
					-- Twins spawn with their void shield down; a real fight starts it up.
					local toughness = ScriptUnit.has_extension(boss, "toughness_system")
					if toughness then
						toughness:set_toughness_damage(0, true)
					end
				end
			end
		end
	end
	if #st.bosses == 0 then
		mod:echo("Boss Training: no room to spawn the boss here.")
		return
	end
	st.phase = "fight"
	mod:echo("Boss Training: " .. boss_label(key) .. " - fight!")
end

local function stop_fight()
	clear_minions()
	st.phase = "idle"
	mod:echo("Boss Training: fight stopped.")
end

local function key_ok()
	local t = now()
	if not active() or not st.setup or t - st.last_key_t < KEY_DEBOUNCE then
		return false
	end
	st.last_key_t = t
	return true
end

-- F6 (default): start / stop
mod.toggle_fight = function()
	if not key_ok() then
		return
	end
	if st.phase == "idle" then
		safe("start fight", start_fight)
	elseif st.phase == "fight" then
		safe("stop fight", stop_fight)
	end
end

-- F7 (default): next boss
mod.next_boss = function()
	if not key_ok() then
		return
	end
	local current = mod:get("boss")
	local index = 1
	for i, key in ipairs(BOSS_ORDER) do
		if key == current then
			index = i % #BOSS_ORDER + 1
		end
	end
	mod:set("boss", BOSS_ORDER[index])
	mod:echo("Boss Training: next boss = " .. boss_label(BOSS_ORDER[index]) .. " (F6 to fight)")
end

-- down -> wait 2 s -> revive -> full heal ------------------------------------

local function restore_player(unit)
	-- Same recipe as the game's own training step "ensure_player_healthy".
	local toughness = ScriptUnit.has_extension(unit, "toughness_system")
	if toughness then
		toughness:recover_max_toughness()
	end
	local health = ScriptUnit.has_extension(unit, "health_system")
	if health then
		local corruption_to_remove = health:max_wounds() - health:num_wounds()
		health:remove_wounds(-corruption_to_remove)
		health:add_damage(-health:damage_taken(), 0)
	end
end

local function is_down(unit_data)
	local character_state = unit_data:read_component("character_state")
	local down_input = unit_data:read_component("knocked_down_state_input")
	return PlayerUnitStatus.is_knocked_down(character_state) or (down_input and down_input.knock_down) or false
end

local function force_assist(unit_data)
	local assisted = unit_data:write_component("assisted_state_input")
	assisted.force_assist = true
end

local function update_player(unit)
	local unit_data = ScriptUnit.has_extension(unit, "unit_data_system")
	if not unit_data then
		return
	end
	local down = is_down(unit_data)

	if st.phase == "idle" or st.phase == "fight" then
		if down then
			set_invulnerable(true)
			clear_minions()
			teleport_to_start() -- also gets you out of a pit/kill zone
			st.phase = "down_wait"
			st.reset_t = now() + RESET_DELAY
		end
	elseif st.phase == "down_wait" then
		if now() >= st.reset_t then
			force_assist(unit_data)
			st.phase = "assisting"
			st.assist_t = now() + ASSIST_RETRY
			st.assist_started_t = now()
		end
	elseif st.phase == "assisting" then
		-- No first-person check: third-person mods would block it forever.
		-- Still down: the retry below keeps asking until the revive lands.
		if not down then
			restore_player(unit)
			set_invulnerable(false)
			st.phase = "idle"
			mod:echo("Boss Training: reset. F6 to fight again.")
		elseif now() >= st.assist_t then
			-- knocked down again before the revive landed: ask again
			force_assist(unit_data)
			st.assist_t = now() + ASSIST_RETRY
		end
	end
end

-- setup / teardown ----------------------------------------------------------

local function setup()
	local system = scenario_system()
	if not system or not player_unit() or not start_pose() then
		return
	end
	st.setup = true -- set first: a failure must never repeat setup every frame
	st.setup_t = now()
	st.fire_warned = false
	wrap_unperceivable(require("scripts/extension_systems/training_grounds/shooting_range_steps"))
	stop_enemy_loops()
	clear_minions()
	set_invulnerable(false)
	spawn_fire()
	st.phase = "idle"
	mod:echo("Boss Training ready: F6 start/stop fight, F7 next boss (now: " .. boss_label(mod:get("boss") or "twin_sword") .. ").")
end

teardown = function(restore_psykhanium)
	-- If you are down, get you up first, so you are never left stuck.
	local unit = player_unit()
	local unit_data = unit and ScriptUnit.has_extension(unit, "unit_data_system")
	if unit_data and is_down(unit_data) then
		pcall(force_assist, unit_data)
		-- the revive can be cleared if the down lands this frame; keep retrying
		st.watchdog_until = now() + WATCHDOG_TIME
		st.watchdog_t = now() + ASSIST_RETRY
	end
	if unit then
		pcall(restore_player, unit)
	end
	pcall(clear_minions)
	pcall(delete_unit, st.fire)
	st.fire, st.fire_gone_t = nil, nil
	st.phase = "idle"
	st.setup = false
	if restore_psykhanium and in_psykhanium() then
		pcall(set_invulnerable, true)
		local system = scenario_system()
		local running = system and system._parallel_scenarios and system._parallel_scenarios.shooting_range
		local to_restart = st.stopped_loops
		if next(to_restart) == nil then
			to_restart = { enemies_loop = true }
		end
		for name in pairs(to_restart) do
			if system and not (running and running[name]) then
				pcall(system.start_parallel_scenario, system, "shooting_range", name, now())
			end
		end
	end
	st.stopped_loops = {}
end

-- Runs even when the mod is off or stopped: never leave you stuck down.
local function service_watchdog()
	if not st.watchdog_until then
		return
	end
	local unit = player_unit()
	local unit_data = unit and ScriptUnit.has_extension(unit, "unit_data_system")
	if not unit_data or now() >= st.watchdog_until or not in_psykhanium() then
		st.watchdog_until = nil
		return
	end
	if not is_down(unit_data) then
		pcall(restore_player, unit)
		st.watchdog_until = nil
	elseif now() >= st.watchdog_t then
		pcall(force_assist, unit_data)
		st.watchdog_t = now() + ASSIST_RETRY
	end
end

local function tick()
	if not st.setup then
		setup()
		return
	end
	local unit = player_unit()
	if unit then
		if st.phase ~= "down_wait" and st.phase ~= "assisting" then
			local health = ScriptUnit.has_extension(unit, "health_system")
			if health and health._is_invulnerable then
				health:set_invulnerable(false)
			end
		end
		update_player(unit)
	end
	-- fight over when every boss is dead
	if st.phase == "fight" then
		local any_alive = false
		for _, boss in ipairs(st.bosses) do
			if ALIVE[boss] and HEALTH_ALIVE[boss] then
				any_alive = true
			end
		end
		if not any_alive then
			st.phase = "idle"
			st.bosses = {}
			mod:echo("Boss Training: boss down! F6 to fight again.")
		end
	end
	-- fire: always there, back 1 s after it burns out
	if not (st.fire and ALIVE[st.fire]) then
		st.fire = nil
		st.fire_gone_t = st.fire_gone_t or now()
		if now() - st.fire_gone_t >= FIRE_RESPAWN_DELAY then
			spawn_fire()
		end
	end
end

mod.update = function(dt)
	if active() then
		safe("update", tick)
	end
	pcall(service_watchdog)
end

mod.on_enabled = function()
	st.setup = false
	st.broken = false
end

mod.on_disabled = function()
	if st.setup then
		pcall(teardown, true)
	end
end

mod.on_game_state_changed = function()
	st.watchdog_until = nil
	st.stopped_loops = {}
	st.setup = false
	st.broken = false
	st.fire, st.fire_gone_t = nil, nil
	st.bosses = {}
	st.phase = "idle"
end
