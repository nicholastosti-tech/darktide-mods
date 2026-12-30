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
local ASSIST_NOTICE = 10 -- seconds of failed revives before saying so in chat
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

-- Blight Marks (the game calls them grudge marks). Menu order. Which boss can
-- get which mark, the limits and the "can't go together" rules all come from
-- the game's own mark data, read at fight start, so patches stay in step.
-- Method: the game's GrudgeMarksUtils (apply each mark as a buff on the boss).
local MARKS = {
	"life_steal", "health_regeneration", "sacrificial_link", "stagger_immunity",
	"cursed_aura", "rotflies_aura",
	"captain_stimmed", "captain_tactical",
	"upset_stomach", "fuming", "combustion", "malign_influence",
	"shared_flesh", "mirror_step", "separation_anxiety",
}

local MARK_LOAD_TIMEOUT = 8 -- seconds to wait for mark effects before giving up

local function try_require(path)
	local ok, result = pcall(require, path)
	return ok and result or nil
end

local MarkTemplates = try_require("scripts/settings/boss/grudge_marks/grudge_marks_templates")
local MarkSettings = try_require("scripts/settings/boss/grudge_marks/grudge_marks_settings")
local MarkUtils = try_require("scripts/settings/boss/grudge_marks/grudge_marks_utils")
local MarkBuffTemplates = try_require("scripts/settings/buff/grudge_marks_buff_templates")
local ExplosionTemplates = try_require("scripts/settings/damage/explosion_templates")
local LiquidAreaTemplates = try_require("scripts/settings/liquid_area/liquid_area_templates")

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
	assist_notice_t = nil,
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
	-- The game removes this timer between missions; asking for it then is an error.
	local time = Managers.time
	return time and time:has_timer("gameplay") and time:time("gameplay") or 0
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
		st.stopped_loops[name] = true -- held back: comes back when the mod is turned off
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

-- Blight Marks ---------------------------------------------------------------

local function mark_template(name)
	for _, template in ipairs(MarkTemplates or {}) do
		if template.name == name then
			return template
		end
	end
	return nil
end

-- Plain mark name for chat (the menu label also says which bosses).
local function mark_label(short)
	return mod:localize("name_" .. short)
end

local function list_has(list, value)
	for _, v in ipairs(list or {}) do
		if v == value then
			return true
		end
	end
	return false
end

local function breed_allowed(template, breed_name)
	local required = template.required_breeds
	if required and #required > 0 and not list_has(required, breed_name) then
		return false
	end
	return not list_has(template.forbidden_breeds, breed_name)
end

local function clashes(template, picked)
	for _, other in ipairs(picked) do
		if list_has(template.mutually_exclusive_with, other.name) or list_has(other.mutually_exclusive_with, template.name) then
			return other
		end
	end
	return nil
end

-- A mark's own effects (particles, Tactical's flare) spawn inside the game's
-- buff code, often seconds later, where pcall cannot help. So a mark only goes
-- on when every model and particle it names is loaded here.
-- Follows the buffs, explosions and liquid areas a mark names, so their
-- effects count too.
local function collect_resources(value, out, seen, key)
	if type(value) == "string" then
		if string.sub(value, 1, 8) == "content/" then
			if not seen[value] and not string.find(value, "/ui/", 1, true) then
				seen[value] = true
				out[#out + 1] = value
			end
		elseif type(key) == "string" then
			local ref, required
			if string.find(key, "explosion_template_name$") then
				ref, required = ExplosionTemplates and ExplosionTemplates[value], true
			elseif string.find(key, "liquid_area_template_name$") then
				ref, required = LiquidAreaTemplates and LiquidAreaTemplates[value], true
			elseif string.find(key, "buff_name$") then
				ref = MarkBuffTemplates and MarkBuffTemplates[value]
			end
			if ref then
				collect_resources(ref, out, seen)
			elseif required then
				out.unresolved = key .. " " .. value -- cannot see its effects: not safe
			end
		end
	elseif type(value) == "table" and not seen[value] then
		seen[value] = true
		for k, v in pairs(value) do
			collect_resources(v, out, seen, k)
		end
	end
end

-- Effects a mark uses from inside game functions, where the mod cannot see them.
local EXTRA_RESOURCES = {
	grudge_mark_life_steal = {
		"content/fx/particles/enemies/grudgemarks/grudge_mark_life_steal_beam",
		"content/fx/particles/enemies/grudgemarks/grudge_marks_regeneration_burst",
	},
	grudge_mark_fuming = {
		"content/fx/particles/enemies/grudgemarks/grudge_mark_fumes_linger",
	},
	grudge_mark_combustion = {
		"content/fx/particles/enemies/buff_burning_stack_lvl04",
	},
}

-- Every model and particle a mark needs: one list, used both to load them and
-- to decide the mark is safe to put on.
local mark_resources = {}

local function template_resources(template)
	local cached = mark_resources[template.name]
	if cached then
		return cached
	end
	local resources, seen = {}, {}
	local prefix = template.buff_name
	for buff_name, settings in pairs(MarkSettings and MarkSettings.buffs or {}) do
		if string.sub(buff_name, 1, #prefix) == prefix then
			collect_resources(settings, resources, seen)
		end
	end
	for buff_name, buff_template in pairs(MarkBuffTemplates or {}) do
		if string.sub(buff_name, 1, #prefix) == prefix then
			collect_resources(buff_template, resources, seen)
		end
	end
	collect_resources(EXTRA_RESOURCES[template.name] or {}, resources, seen)
	if not (MarkBuffTemplates and ExplosionTemplates and LiquidAreaTemplates) then
		resources.unresolved = "game templates missing"
	end
	mark_resources[template.name] = resources
	return resources
end

local function resource_loaded(name)
	local can_get = Application and Application.can_get_resource
	if not can_get then
		return false
	end
	local kind = string.find(name, "/fx/particles/", 1, true) and "particles" or "unit"
	local ok, loaded = pcall(can_get, kind, name)
	return ok and loaded and true or false
end

local function effects_loaded(template)
	if not (MarkSettings and MarkSettings.buffs) then
		return false
	end
	local resources = template_resources(template)
	if resources.unresolved then
		mod:error("blight mark %s: %s", tostring(template.name), resources.unresolved)
		return false
	end
	for _, name in ipairs(resources) do
		if not resource_loaded(name) then
			mod:error("blight mark %s: %s not loaded here", tostring(template.name), name)
			return false
		end
	end
	return true
end

-- The Psykhanium does not load the Blight Mark effects. Every model and
-- particle is its own package (the game's DecalManager loads models the same
-- way), so the mod loads what the ticked marks need and keeps it until you
-- leave. A mark whose effects cannot be loaded is skipped, never forced.
local mark_packages = {} -- resource name -> package load id

local function request_package(name, waiting)
	if resource_loaded(name) then
		return
	end
	if not mark_packages[name] then
		local can_get = Application and Application.can_get_resource
		local ok, known = pcall(can_get, "package", name)
		if not (ok and known and Managers.package) then
			mod:error("blight mark effect has no package: %s", name)
			return
		end
		local loaded, id = pcall(Managers.package.load, Managers.package, name, "BossTraining")
		if not (loaded and id) then
			mod:error("blight mark effect did not load: %s (%s)", name, tostring(id))
			return
		end
		mark_packages[name] = id
	end
	waiting[#waiting + 1] = name
end

-- Starts loading what these marks need. Returns the resources to wait for.
local function request_mark_effects(templates, breed_name)
	local waiting = {}
	for _, template in ipairs(templates) do
		for _, name in ipairs(template_resources(template)) do
			request_package(name, waiting)
		end
	end
	if #templates > 0 then
		local visual_name = MarkSettings and MarkSettings.marked_visual_buff_name
		local visual = visual_name and MarkSettings.buffs and MarkSettings.buffs[visual_name]
		local spears = visual and (visual.units_by_breed and visual.units_by_breed[breed_name] or visual.units)
		for _, spear in ipairs(spears or {}) do
			if type(spear.unit_name) == "string" then
				request_package(spear.unit_name, waiting)
			end
		end
	end
	return waiting
end

local function release_mark_packages()
	for name, id in pairs(mark_packages) do
		if Managers.package then
			pcall(Managers.package.release, Managers.package, id)
		end
		mark_packages[name] = nil
	end
end

-- The ticked marks this breed can have, within the game's limits.
-- Returns the picked templates and a list of "name (reason)" for the rest.
local function pick_marks(breed_name, both_twins, skip_effects_check)
	local picked, skipped = {}, {}
	if not (MarkTemplates and MarkSettings and MarkSettings.rules) then
		return picked, skipped
	end
	local rules = MarkSettings.rules
	local limits = rules.restrictions or {}
	local max_marks = limits.max_grudge_marks_applied or 3
	local max_aoe = limits.max_num_aoe_buffs_applied or 1
	local category = rules.category or {}
	local num_aoe, num_paired = 0, 0
	for _, short in ipairs(MARKS) do
		if mod:get("mark_" .. short) then
			local template = mark_template("grudge_mark_" .. short)
			local is_aoe = template and template.category == category.AOE
			local is_paired = template and template.category == category.paired
			local reason, other
			if not template then
				reason = "skip_missing"
			elseif not breed_allowed(template, breed_name) then
				reason = "skip_boss"
			elseif not skip_effects_check and not effects_loaded(template) then
				reason = "skip_effects"
			elseif is_paired and not both_twins then
				reason = "skip_twins"
			elseif #picked >= max_marks then
				reason = "skip_max"
			elseif is_aoe and num_aoe >= max_aoe then
				reason = "skip_aura"
			elseif is_paired and num_paired >= 1 then
				reason = "skip_paired"
			else
				other = clashes(template, picked)
				if other then
					reason = "skip_clash"
				end
			end
			if reason then
				local text = mod:localize(reason)
				if other then
					text = text .. " " .. mark_label((string.gsub(other.name, "^grudge_mark_", "")))
				end
				skipped[#skipped + 1] = mark_label(short) .. " (" .. text .. ")"
			else
				picked[#picked + 1] = template
				num_aoe = is_aoe and num_aoe + 1 or num_aoe
				num_paired = is_paired and num_paired + 1 or num_paired
			end
		end
	end
	return picked, skipped
end

-- Spears on the boss's back, like in real missions. Only when the spear
-- models are loaded here: spawning a model that is not loaded would crash
-- the game, and pcall cannot catch that.
local function add_spears(boss, buff_extension, t)
	local visual_name = MarkSettings and MarkSettings.marked_visual_buff_name
	local visual = visual_name and MarkSettings.buffs and MarkSettings.buffs[visual_name]
	local can_get = Application and Application.can_get_resource
	if not (visual and can_get and MarkUtils and MarkUtils.has_any_node) then
		return
	end
	local unit_data = ScriptUnit.has_extension(boss, "unit_data_system")
	local breed = unit_data and unit_data:breed()
	local spears = breed and visual.units_by_breed and visual.units_by_breed[breed.name] or visual.units
	for _, spear in ipairs(spears or {}) do
		local ok, loaded = pcall(can_get, "unit", spear.unit_name)
		if not (ok and loaded) then
			return
		end
	end
	if MarkUtils.has_any_node(boss, visual.attach_nodes) then
		buff_extension:add_internally_controlled_buff(visual_name, t)
	end
end

-- Returns the names of the marks that went on.
local function apply_marks(boss, marks)
	local names = {}
	local buff_extension = ALIVE[boss] and HEALTH_ALIVE[boss] and ScriptUnit.has_extension(boss, "buff_system")
	if not buff_extension or #marks == 0 then
		return names
	end
	local t = now()
	for _, template in ipairs(marks) do
		local ok, err = pcall(buff_extension.add_internally_controlled_buff, buff_extension, template.buff_name, t)
		if ok then
			-- The game can refuse a buff without saying so: only count it when it is on.
			local checked, has = pcall(buff_extension.has_buff_using_buff_template, buff_extension, template.buff_name)
			ok = checked and has and true or false
			err = "the game did not add it"
		end
		if ok then
			names[#names + 1] = mark_label((string.gsub(template.name, "^grudge_mark_", "")))
		else
			mod:error("blight mark %s: %s", tostring(template.name), tostring(err))
		end
	end
	if #names > 0 then
		local ok, err = pcall(add_spears, boss, buff_extension, t)
		if not ok then
			mod:error("blight mark spears: %s", tostring(err))
		end
	end
	return names
end

-- Puts the ticked marks on every boss of this fight and says so in chat.
local function finish_marks(breed_name)
	local alive = 0
	for _, boss in ipairs(st.bosses) do
		if ALIVE[boss] and HEALTH_ALIVE[boss] then
			alive = alive + 1
		end
	end
	if alive == 0 then
		return
	end
	-- Twin marks need both Twins still alive after the wait.
	local picked, skipped = pick_marks(breed_name, alive > 1 and alive == #st.bosses)
	local shown
	for _, boss in ipairs(st.bosses) do
		local names = apply_marks(boss, picked)
		shown = shown or (#names > 0 and names)
	end
	if shown then
		mod:echo("Blight Marks: " .. table.concat(shown, ", "))
	end
	if #skipped > 0 then
		mod:echo("Blight Marks skipped: " .. table.concat(skipped, ", "))
	end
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
	-- Blight Marks go on after every boss is in, so the Twins find each other.
	-- Their effects load first if the Psykhanium does not have them yet.
	st.marks_wait = nil
	if not pick.passive then
		local wanted = pick_marks(pick[1], #st.bosses > 1, true)
		local ok, waiting = pcall(request_mark_effects, wanted, pick[1])
		if not ok then
			mod:error("blight mark effects: %s", tostring(waiting))
		end
		if ok and #waiting > 0 then
			st.marks_wait = waiting
			st.marks_breed = pick[1]
			st.marks_until = now() + MARK_LOAD_TIMEOUT
		else
			finish_marks(pick[1])
		end
	end
end

local function stop_fight()
	st.marks_wait = nil
	clear_minions()
	st.phase = "idle"
	mod:echo("Boss Training: fight stopped.")
end

local function key_ok()
	if not active() or not st.setup then
		return false
	end
	-- The clock starts over at 0 every visit, so a later last press means an old visit.
	local t = now()
	local since = t - st.last_key_t
	if since >= 0 and since < KEY_DEBOUNCE then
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
			st.assist_notice_t = now() + ASSIST_NOTICE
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
			if st.assist_notice_t and now() >= st.assist_notice_t then
				st.assist_notice_t = nil
				mod:echo("Boss Training: still trying to get you up. If it doesn't work, leave the Psykhanium and come back.")
			end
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
		if any_alive and st.marks_wait then
			local ready = true
			for _, name in ipairs(st.marks_wait) do
				ready = ready and resource_loaded(name)
			end
			if ready or now() >= st.marks_until then
				st.marks_wait = nil
				finish_marks(st.marks_breed)
			end
		end
		if not any_alive then
			st.marks_wait = nil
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

-- Psykhanium button: opens the game's own terminal menu on the Meat Grinder page. The game does the rest.
-- Works in the Mourningstar, where the rest of this mod sleeps, so it has its own clock and its own guard.
local TERMINAL = "training_grounds_view"
local OPEN_LIMIT = 5 -- seconds
local waiting -- for our menu to close, then for the terminal to open

-- An error here only cancels the button. The fight code never hears of it.
local function guard_shortcut(fn)
	local ok, err = pcall(fn)
	if not ok then
		waiting = nil
		mod:info("Psykhanium button: %s", tostring(err))
		mod:notify("The Meat Grinder menu did not open. Try again, or use the terminal.")
	end
end

local function start_shortcut()
	local state = Managers.state
	local game_mode = state and state.game_mode
	local name = game_mode and game_mode:game_mode_name()
	if name ~= "hub" then
		mod:notify(name == GAME_MODE and "You are already in the Psykhanium." or "This only works from the Mourningstar.")
	elseif not waiting then
		waiting = { since = Application.time_since_launch() }
		Managers.ui:close_all_views()
	end
end

-- The options page runs a button even while its mod is off
mod.open_meat_grinder = function()
	if mod:is_enabled() then
		guard_shortcut(start_shortcut)
	end
end

-- Presses the page's own button, so a page the game has locked stays locked
local function press_meat_grinder(view)
	local title = Localize("loc_training_grounds_view_shooting_range_text")
	for _, widget in ipairs(view._button_widgets) do
		local content = widget.content
		local hotspot = content.hotspot
		if content.text == title and hotspot.pressed_callback and not hotspot.disabled then
			hotspot.pressed_callback()
			return
		end
	end
	mod:notify("The Meat Grinder is locked for this character right now.")
end

local function update_shortcut()
	local ui = Managers.ui
	local game_mode = Managers.state.game_mode
	if not game_mode or game_mode:game_mode_name() ~= "hub" then
		waiting = nil
	elseif Application.time_since_launch() - waiting.since > OPEN_LIMIT then
		waiting = nil
		mod:notify("The Meat Grinder menu did not open. Try again, or use the terminal.")
	elseif not waiting.opened then
		if #ui:active_views() == 0 then
			waiting.opened = true
			ui:open_view(TERMINAL, nil, nil, nil, nil, {})
		end
	else
		local view = ui:view_active(TERMINAL) and ui:view_instance(TERMINAL)
		if view and view:entered() and view._button_widgets then
			waiting = nil
			press_meat_grinder(view)
		end
	end
end

mod.update = function(dt)
	if active() then
		safe("update", tick)
	end
	pcall(service_watchdog)
	if waiting then
		guard_shortcut(update_shortcut)
	end
end

mod.on_enabled = function()
	st.setup = false
	st.broken = false
end

mod.on_disabled = function()
	waiting = nil
	-- Also when turned off before setup ran, if the targets were already held back.
	if st.setup or next(st.stopped_loops) ~= nil then
		pcall(teardown, true)
	end
end

mod.on_game_state_changed = function(status, state_name)
	-- Loading has many small states of its own. Only the level itself counts, or the setup starts over at each of them.
	if state_name ~= "StateGameplay" then
		return
	end
	waiting = nil
	st.marks_wait = nil
	if status == "enter" then
		release_mark_packages() -- the old level and its bosses are gone by now
	end
	st.watchdog_until = nil
	st.stopped_loops = {}
	st.setup = false
	st.broken = false
	st.fire, st.fire_gone_t = nil, nil
	st.bosses = {}
	st.phase = "idle"
end
