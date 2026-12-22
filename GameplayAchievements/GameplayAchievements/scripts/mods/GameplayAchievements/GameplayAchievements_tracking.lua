-- Gameplay Achievements: tracking engine, all 25 (design: Reference/Achievements_tracking_plan.md; #21-#25 =
-- the Exalted set, Dec 16).
-- Local player only. Unlocks go through mod.unlock(id). The INSTANT set (count goals) unlocks mid-mission
-- the moment the goal is reached; all others only at a mission win (#13's teammate-penance message may
-- arrive on the end screen after the win).
-- Fail safe: when anything is unknown or throws an error, the achievement does not unlock this mission.
-- Kill, mission, difficulty and Havoc methods are copied from our own Gameplay Medals mod (GM below =
-- GameplayMedals.lua line numbers). Standalone: nothing here needs Gameplay Medals to be installed.
-- Game API names were checked in the public decompiled source (Aussiemon/Darktide-Source-Code); the
-- file is named next to each use ("src: ...").
--
-- Loaded by GameplayAchievements.lua with mod:io_dofile. Returns { update, on_state, reset }.
local mod = get_mod("GameplayAchievements")

local AttackSettings = require("scripts/settings/damage/attack_settings")
-- Same requires as GM l.138-139 (proven in real play).
local WeaponTemplates = require("scripts/settings/equipment/weapon_templates/weapon_templates")
local Ammo = require("scripts/utilities/ammo")

-- Same constants as GM l.141-145.
local DIED = AttackSettings.attack_results.died
local RANGED = AttackSettings.attack_types.ranged
local MELEE = AttackSettings.attack_types.melee
local PUSH = AttackSettings.attack_types.push

local T = {
	-- EZ Does It: alternate fire start animations that are a real sight aim (src: weapon_templates/*,
	-- alternate_fire_settings.start_anim_event). "to_braced" and the rest are bracing or charging, not sights.
	ads_anims = {
		to_ironsight = true,
		to_reflex = true,
	},
	-- Weapons whose aim is a zoomed sight aim even though the start animation is "to_braced"
	-- (src: crossbows/crossbow_p1_m1.lua, secondary action type "ads", toughness "killshot_zoomed").
	ads_templates = {
		crossbow_p1_m1 = true,
	},
	-- Joined a mission already under way: gameplay clock above this at the first alive frame (GM l.108 uses 180).
	late_join_seconds = 60,

	-- Online kill report to death matching (GM l.19-24, same values).
	match_window = 1.5,
	min_direction_dot = 0.7,
	zero_direction_window = 0.3,
	match_dist_weight = 0.1,
	match_dist_cap = 10,
	credit_lifetime = 15,

	-- M15: after a weapon swap, a kill report this soon still credits the weapon wielded before the swap (the
	-- report reaches the client a moment after the hit).
	swap_grace = 0.5,
	-- M15: retry reading the local unit's components this long after a bind when the first read was incomplete.
	bind_retry = 10,

	-- Never tracked: hub (GM l.122) and practice / prologue modes (GM l.2093).
	inactive_modes = {
		hub = true,
		prologue_hub = true,
		shooting_range = true,
		training_grounds = true,
		prologue = true,
	},

	-- Only normal missions count (review fix, fail safe). Any other mode (e.g. "survival" = Mortis Trials)
	-- is tracked for the debug lines but never unlocks. UNVERIFIED: Havoc uses this same mode name.
	counted_modes = { coop_complete_objective = true },

	-- #19 Off-Class: the 4 original classes.
	core_classes = { psyker = true, ogryn = true, veteran = true, zealot = true },

	-- #14 Melee Only: weapon action kinds that fire the ranged weapon (GM T.shot_kinds l.70-79) plus
	-- trigger_explosion (force staff blast; src: weapon_templates/force_staffs/*). Counted only while
	-- slot_secondary is wielded, so grenades, blitz and Smite stay allowed.
	shot_kinds = {
		shoot_hit_scan = true,
		shoot_pellets = true,
		shoot_projectile = true,
		spawn_projectile = true,
		shoot_beam = true,
		flamer_gas = true,
		flamer_gas_burst = true,
		chain_lightning = true,
		trigger_explosion = true,
	},
	-- Reload action kinds (src: weapon/actions/action_reload_state.lua, action_reload_shotgun.lua).
	reload_kinds = { reload_state = true, reload_shotgun = true },

	-- #8 Spray and Pray: kills reported this soon after a reload starts were fired before it (not counted).
	reload_grace = 0.5,
	spray_target = 10,

	-- #11 Combat Medic: team assist types that are a stimm (GM l.55-62).
	stim_types = {
		stimmed = true,
		syringe_corruption = true,
		syringe_power = true,
		syringe_speed = true,
		syringe_ability = true,
		syringe_dauntless = true,
	},

	-- #18 Specialist (NICK D7): breed name (without "_mutator") -> one of the 7 special types.
	-- src: settings/breed/breeds/* (all tagged special; chaos_poxwalker_spewer is special too but not one of the 7).
	special_types = {
		chaos_poxwalker_bomber = "Pox Burster",
		chaos_hound = "Pox Hound",
		chaos_armored_hound = "Pox Hound",
		cultist_mutant = "Mutant",
		renegade_netgunner = "Trapper",
		renegade_sniper = "Sniper",
		cultist_flamer = "Flamer",
		renegade_flamer = "Flamer",
		cultist_grenadier = "Bomber",
		renegade_grenadier = "Bomber",
	},
	special_order = { "Pox Burster", "Pox Hound", "Mutant", "Trapper", "Sniper", "Flamer", "Bomber" },

	-- #9 Scavenger: material types (src: pickups/consumable/*_metal_pickup.lua, *_platinum_pickup.lua).
	materials = { plasteel = true, diamantine = true },
	scavenger_total = 500, -- #9: piles picked up in total, across missions (Nick, Dec 14)
	-- M15: no merge window. The game sends exactly one notification per pile (pickup_system.lua
	-- register_material_collected: host shows it, clients get one RPC), so a merge only lost real piles.

	-- #10 / #12: the pocketable slot must change this soon after your own pickup.
	own_pickup_window = 1.5,

	-- #17 I Can Do This All Day: the revived teammate must leave knocked_down within this time.
	revive_confirm = 3,

	-- #20 Iron Will: pocketable items that are banned pickups (stimms, medical crate, ammo crate).
	-- src: pickups/pocketable/*_pickup.lua inventory_item names.
	iron_banned_items = { "syringe_", "med_crate", "medical_crate", "ammo_cache" },
	iron_window = 1.5, -- a resource rise this soon after a banned interaction = that pickup happened
	medicae_hold = 2.8, -- health_station interaction lasts 3 s (src: interaction_templates.lua)
	iron_log_max = 40, -- resource-change log lines per mission (pickups are always logged)

	-- #13 (src: achievements/definitions/game_mode/campaign_achievement_definitions.lua, stat_definitions.lua).
	twins_penance = "difficult_mission_twins_hard_mode_win",
	twins_circumstance = "player_journey_010",

	-- Exalted set (Dec 16).
	-- Roster rule (#22, #24, #25): after the start, wait this long (mod clock, seconds) for teammates still
	-- loading before the human list is locked; locked at once when 4 humans are in.
	roster_settle = 20,
	roster_max = 4,
	-- #21 THIS, IS, ATOMA!: Daemonhost breeds (src: settings/breed/breeds/chaos/chaos_daemonhost_breed.lua:28,
	-- chaos_daemonhost_torment_breed.lua:28, chaos_mutator_daemonhost_breed.lua:28) and the kill-volume
	-- damage profiles (src: settings/damage/damage_profiles/common_damage_profile_templates.lua:920, 940).
	daemonhost_breeds = { chaos_daemonhost = true, chaos_daemonhost_torment = true, chaos_mutator_daemonhost = true },
	fall_profiles = { kill_volume_and_off_navmesh = true, kill_volume_with_gibbing = true },
	-- #23 Cleanser of Chaos: boss damage in one mission, and the debug step size.
	boss_damage_target = 1000000,
	boss_damage_step = 100000,
	-- M24: how long a dead boss's last health is kept for a late (online) killing report.
	boss_dead_keep = 10,
	mate_grace = 5, -- M27 (#24): seconds a teammate's unit may lack readable class / ammo / items / health before it fails
	-- #22 / #25 Havoc ranks, #24 blitz names (src: settings/ability/player_abilities/abilities/zealot_abilities.lua:106,
	-- ogryn_abilities.lua:144).
	yivar_havoc = 30,
	jacks_havoc = 40,
	canon_classes = { psyker = true, zealot = true, veteran = true, ogryn = true },
	canon_blitz = { zealot = "zealot_throwing_knives", ogryn = "ogryn_grenade_friend_rock" },
	-- #24: character states that mean down or dead (src: utilities/attack/player_unit_status.lua:90-92, 240-244).
	down_states = { knocked_down = true, dead = true, hogtied = true },
	team_sample = 0.25,
	-- M18: a deployed medicae crate heals everyone within proximity_radius 3 m with no interaction
	-- (src: settings/deployables/templates/medical_crate.lua:8-10, proximity/side_relation_gameplay_logic/proximity_heal.lua).
	canon_crate_radius = 3, -- M20: the game heals within 3 m (settings/deployables/templates/medical_crate.lua:8-10)
	canon_crate_description = "loc_pickup_deployable_medical_crate_01", -- medical_crate_deployable_unit_template.lua:10 -- #24: seconds between team reads (downs last much longer)
	-- Better Pair logger (no achievement): game log lines per mission and the dedupe window.
	flow_log_max = 300,
	flow_log_dedupe = 1,
}

-- ---------------------------------------------------------------------------------------------------
-- State. `run` is one mission for the local player; replaced on every StateGameplay enter.
-- ---------------------------------------------------------------------------------------------------
local clock = 0
local run
local credited = {} -- enemy unit -> time its kill was handled (GM l.178)
-- M15: enemy unit -> true when its death was used only by another player's paired report. A later report
-- from the local player that names this unit still counts (the identified report wins over a guess).
local pair_only = {}
local deaths = {} -- recent minion deaths waiting for a report (GM l.180)
local reports = {} -- online kill reports waiting for a death (GM l.181)
local pool = {} -- reused tables for deaths and reports (GM l.182)
local K = {} -- one reusable kill record (GM l.194)
local EMPTY = {}
local sweep_t = 0
local error_logged = {}

local function _log_error_once(where, err)
	-- GM l.218-224.
	if not error_logged[where] then
		error_logged[where] = true

		mod:error("%s: %s", where, tostring(err))
	end
end

local function _debug_on()
	return mod:get("debug_echo") == true
end

-- Chat line for Nick's test runs (only with "Debug messages" on). Callers that build a string per kill
-- check _debug_on() first, so nothing is built while it is off.
local function _debug(text)
	if mod:get("debug_echo") == true then
		mod:echo("%s", "[GA] " .. text)
	end
end

-- Always written to the game log (read after Nick's tests).
local function _log(text)
	mod:info("%s", text)
end

local function _acquire()
	-- GM l.226-238.
	local n = #pool

	if n > 0 then
		local entry = pool[n]

		pool[n] = nil

		return entry
	end

	return {}
end

local function _release(entry)
	pool[#pool + 1] = entry
end

local function _local_player()
	-- GM l.244-248.
	local player_manager = Managers.player

	return player_manager and player_manager:local_player_safe(1)
end

local function _breed(unit)
	-- GM l.250-254.
	local unit_data_extension = ScriptUnit.has_extension(unit, "unit_data_system")

	return unit_data_extension and unit_data_extension:breed()
end

local function _is_minion(breed)
	-- GM l.285-291.
	if not breed then
		return false
	end

	return breed.breed_type == "minion" or (breed.tags ~= nil and breed.tags.minion == true)
end

local function _alive(unit)
	-- GM l.1200-1204.
	local alive = rawget(_G, "ALIVE")

	return alive ~= nil and unit ~= nil and alive[unit] ~= nil
end

-- M24 (#23): a boss's health left, or nil (src: extension_systems/health/husk_health_extension.lua:41-45,
-- health_extension.lua:61).
local function _boss_health(unit)
	local ok, value = pcall(function ()
		local health = ScriptUnit.has_extension(unit, "health_system")

		return health and health:current_health() or nil
	end)

	if ok and type(value) == "number" and value == value and value >= 0 and value ~= math.huge then
		return value
	end

	return nil
end

local function _xyz(v)
	-- GM l.1146-1166.
	if v == nil then
		return nil
	end

	local ok, x, y, z = pcall(Vector3.to_elements, v)

	if ok and x then
		return x, y, z
	end

	ok, x, y, z = pcall(function ()
		return Vector3.to_elements(v:unbox())
	end)

	if ok and x then
		return x, y, z
	end

	return nil
end

local function _unit_xyz(unit)
	-- GM l.1168-1198.
	if not unit then
		return nil
	end

	local ok, x, y, z = pcall(function ()
		if Unit.alive(unit) then
			return Vector3.to_elements(Unit.world_position(unit, 1))
		end
	end)

	if ok and x then
		return x, y, z
	end

	local lookup = rawget(_G, "POSITION_LOOKUP")

	if not lookup then
		return nil
	end

	local found, position = pcall(function ()
		return lookup[unit]
	end)

	if found then
		return _xyz(position)
	end

	return nil
end

local function _direction(v)
	-- GM l.1206-1224.
	if not v then
		return 0, 0, 0
	end

	local x, y, z = _xyz(v)

	if not x then
		return 0, 0, 0
	end

	local len = math.sqrt(x * x + y * y + z * z)

	if len < 0.0001 then
		return 0, 0, 0
	end

	return x / len, y / len, z / len
end

local function _direction_ok(a, b)
	-- GM l.1227-1235.
	if (a.x == 0 and a.y == 0 and a.z == 0) or (b.x == 0 and b.y == 0 and b.z == 0) then
		return math.abs(a.t - b.t) <= T.zero_direction_window, 0
	end

	local dot = a.x * b.x + a.y * b.y + a.z * b.z

	return dot >= T.min_direction_dot, dot
end

local function _distance(ax, ay, az, bx, by, bz)
	-- GM l.1237-1245.
	if not ax or not bx then
		return nil
	end

	local dx, dy, dz = ax - bx, ay - by, az - bz

	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Is this unit a player's unit? (GM _rec_for_unit l.757-773, spawn manager owner.)
local function _is_player_unit(unit)
	local state_managers = Managers.state
	local spawn_manager = state_managers and state_managers.player_unit_spawn
	local player = spawn_manager and spawn_manager:owner(unit)

	return player ~= nil
end

-- "content/items/weapons/player/melee/combatsword_p1_m1" -> "combatsword_p1_m1".
local function _tail(name)
	if type(name) ~= "string" then
		return tostring(name)
	end

	return string.match(name, "([^/]+)$") or name
end

-- The weapon's in-game name, for the debug start line (confirms the Devil's Claw / Heavy Sword mapping).
-- UNVERIFIED API (MasterItems.get_item + Localize); any error just prints "?".
local function _display_name(item_name)
	if type(item_name) ~= "string" then
		return "?"
	end

	local ok, text = pcall(function ()
		local MasterItems = require("scripts/backend/master_items")
		local item = MasterItems.get_item(item_name)

		return item and item.display_name and Localize(item.display_name)
	end)

	return ok and type(text) == "string" and text or "?"
end

local function _contains(name, pattern)
	return type(name) == "string" and string.find(name, pattern, 1, true) ~= nil
end

local function _yn(value)
	return value and "yes" or "no"
end

-- ---------------------------------------------------------------------------------------------------
-- Run object (plan 1.3).
-- ---------------------------------------------------------------------------------------------------
local function _clear_matching()
	-- GM _new_mission l.2008-2022.
	for i = #reports, 1, -1 do
		_release(reports[i])

		reports[i] = nil
	end

	for i = #deaths, 1, -1 do
		_release(deaths[i])

		deaths[i] = nil
	end

	credited = {}
	pair_only = {}
end

-- from_state_enter: false when the run starts any other way (mod turned on mid-mission, first frame
-- without a state change). Such a run never unlocks anything (whole-mission rule).
local function _new_run(from_state_enter, invalid_reason)
	_clear_matching()

	run = {
		active = nil, -- nil until the game mode is known
		mode = nil,
		map = nil,
		started = false, -- start checks done (first alive frame)
		valid = false,
		invalid_reason = invalid_reason or (not from_state_enter and "mod started mid-mission" or nil),
		late_join = nil,
		gameplay_t = nil,
		first_gameplay_t = nil, -- M15: gameplay clock the first frame it was readable in this mission
		ended = false,
		won = false,
		challenge = nil,
		resistance = nil,
		is_auric = nil,
		havoc_rank = nil,
		archetype = nil,
		start_primary = nil,
		start_secondary = nil,
		circumstance = nil,
		unit = nil,
		c_inv = nil,
		c_wa = nil,
		c_state = nil, -- character_state
		c_int = nil, -- interacting_character_state
		c_ia = nil, -- interaction (interactor's own component)
		c_sec = nil, -- slot_secondary
		c_gren = nil, -- grenade_ability
		c_abil = nil, -- equipped_abilities
		c_sprint = nil, -- sprint_character_state (EZ Does It)
		c_alt = nil, -- alternate_fire (EZ Does It)
		tough_ext = nil,
		bind_t = nil, -- M15: clock of the last unit bind
		bind_retry = false, -- M15: some components were missing at the bind; read again
		prev_primary = nil,
		wield_cur = nil, -- M15: wielded slot and weapon template as last sampled
		wield_tpl = nil,
		wield_prev = nil, -- M15: slot and template before the last swap, and when it happened
		wield_prev_tpl = nil,
		wield_change_t = nil,
		report_hook_seen = false, -- M16: the attack report hook fired at least once this mission (Guns Only)
		station_stop = nil, -- M15: { result, t } of your last medicae station stop (#20)
		closed = false, -- StateGameplay exited (#13 listener stops)
		party_start = nil, -- #17: party account ids at StateGameplay enter (nil = API unavailable)
		fail = {}, -- id -> first fail reason (sticky)
		broken = {}, -- id -> true if its tracker threw an error
		n = {}, -- id -> counter
		flag = {}, -- id -> per-run flag (e.g. #1 Devil's Claw seen)
		popped = {}, -- id -> true once an instant achievement unlocked during the mission
		s = {}, -- id -> per-run scratch (kept across respawns)
		u = {}, -- id -> per-unit scratch (cleared at every unit bind: baselines such as last clip)
		int_seen = {}, -- interaction type -> last time the local player was seen doing it
		own_pick = nil, -- { item, t }: last pocketable you picked up yourself (interaction hook)
		pick_any_t = nil, -- time of your last pocketable pickup, item known or not (#20 backup)
		pick_unknown_t = nil, -- M22: time of your last pocketable pickup whose item could not be read (#24, used once)
		pocket = {}, -- { item, own }: what slot_pocketable holds and whether you picked it up yourself
		revives = {}, -- #17: revives waiting for the teammate to stand up
		iron_logs = 0,
		-- Exalted set: human list (account ids in memory only, never logged), see _roster_tick.
		roster = { ids = {}, now = {}, locked = false, start_t = nil, humans = nil, bots = nil, changed = nil },
		atoma_seen = {}, -- #21: Daemonhost units already judged
		flow_lines = 0, -- Better Pair logger lines this mission
		flow_last = {}, -- Better Pair logger: line text -> clock it was last written
		flow_on = nil, -- Better Pair logger: nil = not decided yet, then true / false
	}
end

-- ---------------------------------------------------------------------------------------------------
-- Threat helpers (plan 1.5 + NICK D1, Dec 14): Havoc counts for "Malice+" and "Damnation+" only at
-- Havoc rank 20 or higher; below 20 it does not count. Auric is not Havoc.
-- Challenge: Malice 3, Heresy 4, Damnation 5 (Auric is challenge 5).
-- ---------------------------------------------------------------------------------------------------
local function _malice_plus()
	local havoc = run.havoc_rank or 0

	return havoc >= 20 or (havoc == 0 and (run.challenge or 0) >= 3)
end

local function _damnation_plus()
	local havoc = run.havoc_rank or 0

	return havoc >= 20 or (havoc == 0 and (run.challenge or 0) >= 5)
end

local function _auric()
	return run.is_auric == true and (run.havoc_rank or 0) == 0
end

local function _havoc(n)
	return (run.havoc_rank or 0) >= n
end

-- Why this run's threat does not qualify (nil = it does).
local function _threat_reason(needs)
	local havoc = run.havoc_rank or 0

	if needs == "malice" then
		if not _malice_plus() then
			return havoc > 0 and "Havoc rank under 20" or "threat below Malice"
		end
	elseif needs == "damnation" then
		if not _damnation_plus() then
			return havoc > 0 and "Havoc rank under 20" or "threat below Damnation"
		end
	elseif needs == "auric" then
		if run.is_auric == nil then
			return "Auric status unknown"
		elseif not _auric() then
			return "not an Auric mission"
		end
	elseif needs == "havoc20" then
		if not _havoc(20) then
			return "Havoc rank under 20"
		end
	end

	return nil
end

-- ---------------------------------------------------------------------------------------------------
-- Achievement definitions (batch 1). Fields:
--   needs   = "malice" | "damnation" | "auric" | "havoc20" | nil (any threat)
--   target  = kills needed in this mission (with kill = function (k) return true if this kill counts)
--   start   = function () at the first alive frame (may call _fail)
--   frame   = function () every frame while alive
--   report  = function (atype) on every raw local kill report, before matching (#15)
--   win     = function () at a valid win; returns unlocked?, text (if absent: unlock)
-- ---------------------------------------------------------------------------------------------------
local A = {}
local BY_ID = {}

local function _def(id, def)
	local list = mod.list or EMPTY

	for i = 1, #list do
		if list[i].id == id then
			def.id = id
			def.num = list[i].number or i
			def.name = list[i].name or id
			A[#A + 1] = def
			BY_ID[id] = def

			return def
		end
	end

	_log_error_once("tracking def " .. id, "id not in catalog")

	return nil
end

local function _label(def)
	return "#" .. tostring(def.num) .. " " .. def.name
end

local function _fail(def, reason)
	if run.fail[def.id] then
		return
	end

	run.fail[def.id] = reason

	_log("achievement " .. def.id .. " failed: " .. reason)
	_debug(_label(def) .. " failed: " .. reason)
end

local function _broken(def, where, err)
	if not run.broken[def.id] then
		run.broken[def.id] = true

		_log("achievement " .. def.id .. " error in " .. where .. ": " .. tostring(err))
		_debug(_label(def) .. " error (" .. where .. "): will not unlock this mission")
	end
end

-- Counter step line (debug only).
local function _step(def, text)
	if _debug_on() then
		_debug(_label(def) .. " " .. text)
	end
end

-- Adds 1 to an achievement's mission counter and echoes the step.
local function _count(def, note)
	local n = (run.n[def.id] or 0) + 1

	run.n[def.id] = n

	if _debug_on() then
		_step(def, tostring(n) .. " / " .. tostring(def.target or "?") .. (note and (" (" .. note .. ")") or ""))
	end

	return n
end

-- Per-run scratch table for one achievement (kept across respawns).
local function _state(id)
	local s = run.s[id]

	if not s then
		s = {}
		run.s[id] = s
	end

	return s
end

-- Per-unit scratch table (baselines like the last clip; cleared when the local unit changes).
local function _ustate(id)
	local s = run.u[id]

	if not s then
		s = {}
		run.u[id] = s
	end

	return s
end

-- A hook may count something now: a valid run that has started and not ended, mod on.
local function _live()
	return run ~= nil and run.active and run.started and run.valid and not run.ended and not run.closed and mod:is_enabled()
end

-- Usable achievement (in the catalog, not failed, not broken this run).
local function _open(id)
	local def = BY_ID[id]

	if def and not run.fail[id] and not run.broken[id] then
		return def
	end

	return nil
end

-- Kind of the weapon action now running (GM _sample_weapon l.1771-1776).
local function _action_kind(weapon_action, action_name)
	if not action_name or action_name == "none" then
		return nil
	end

	local template_name = weapon_action.template_name
	local template = template_name and WeaponTemplates[template_name]
	local action = template and template.actions and template.actions[action_name]

	return action and action.kind
end

-- Was the local player doing this interaction within `window` seconds?
local function _recent_interaction(kind, window)
	local t = run.int_seen[kind]

	return t ~= nil and clock - t <= window
end

-- Kill tests (plan 1.7). Push, explosion, bleed/burn and unknown attack types never count as a weapon kill.
-- M15: the slot wielded just before a swap (k.prev_wielded, kept T.swap_grace s) also counts, so a kill whose
-- report arrives right after switching weapons is not lost.
local function _melee_with(k, pattern)
	return k.atype == MELEE and (k.wielded == "slot_primary" or k.prev_wielded == "slot_primary") and _contains(k.primary, pattern)
end

-- Damage profile words that mean a thrown weapon or grenade, never the gun (review fix: Zealot knives,
-- grenades, Ogryn rock can land while the gun is in hand).
local THROWN_WORDS = { "knife", "throw", "grenade", "rock" }

local function _thrown_profile(profile)
	if type(profile) ~= "string" then
		return false
	end

	for i = 1, #THROWN_WORDS do
		if string.find(profile, THROWN_WORDS[i], 1, true) then
			return true
		end
	end

	return false
end

-- Ranged kill with the gun: ranged attack, gun wielded at report time (or just before a swap, M15), no
-- thrown/grenade damage profile, and the weapon action's template for that slot is the gun's own template.
-- M15: a missing template reading no longer passes (fail safe).
local function _ranged_with(k, pattern)
	if k.atype ~= RANGED or not _contains(k.secondary, pattern) then
		return false
	end

	if _thrown_profile(k.profile) then
		return false
	end

	local template

	if k.wielded == "slot_secondary" then
		template = k.template
	elseif k.prev_wielded == "slot_secondary" then
		template = k.prev_template
	else
		return false
	end

	return type(template) == "string" and _contains(template, pattern)
end

-- #3 Shovel Knight: Malice+, 30 elite kills with the Ogryn shovel (ogryn_club_p1_*).
_def("shovel_knight", {
	needs = "malice",
	victim = true, -- M15: needs the exact enemy; skips a kill whose online pairing was uncertain
	target = 30,
	kill = function (k)
		return k.tags.elite == true and _melee_with(k, "ogryn_club_p1_")
	end,
})

-- #5 Old Reliable: Malice+, 100 kills (any enemy) with an Infantry Lasgun (lasgun_p1_*), shots only.
_def("old_reliable", {
	needs = "malice",
	target = 100,
	kill = function (k)
		return _ranged_with(k, "lasgun_p1_")
	end,
})

-- #6 Chain Butcher: Malice+, 10 elite kills with an Assault Chainaxe (chainaxe_p1_*) or Assault
-- Chainsword (chainsword_p1_*), one shared total. Not GM's chain patterns (GM l.36): "chainsword" would
-- also match the Heavy Eviscerator (chainsword_2h_p1_*), which is excluded.
_def("chain_butcher", {
	needs = "malice",
	victim = true, -- M15: needs the exact enemy; skips a kill whose online pairing was uncertain
	target = 10,
	kill = function (k)
		return k.tags.elite == true and (_melee_with(k, "chainaxe_p1_") or _melee_with(k, "chainsword_p1_"))
	end,
})

-- #4 Double Trouble: Malice+, 10 special kills with the double-barrel shotgun (shotgun_p2_*), shots
-- only (a bash with it is not counted). No carry-all-mission rule (NICK D3).
_def("double_trouble", {
	needs = "malice",
	victim = true, -- M15: needs the exact enemy; skips a kill whose online pairing was uncertain
	target = 10,
	kill = function (k)
		return k.tags.special == true and _ranged_with(k, "shotgun_p2_")
	end,
})

-- #2 Weight of Faith: Malice+, 50 elite kills with a Heavy Sword (combatsword_p2_*, inferred mapping).
_def("weight_of_faith", {
	needs = "malice",
	victim = true, -- M15: needs the exact enemy; skips a kill whose online pairing was uncertain
	target = 50,
	kill = function (k)
		return k.tags.elite == true and _melee_with(k, "combatsword_p2_")
	end,
})

-- #1 Hellspawn's Talon: any Auric mission (not Havoc), Devil's Claw (combatsword_p1_*, inferred mapping)
-- in the melee slot the whole mission; no kill needed (NICK D2). Fails the moment the melee slot holds any
-- other weapon item; empty readings ("not_equipped", nil) are ignored.
local TALON = "combatsword_p1_"

_def("hellspawns_talon", {
	needs = "auric",
	frame = function ()
		local inventory = run.c_inv
		local primary = inventory and inventory.slot_primary

		if primary == run.prev_primary then
			return
		end

		run.prev_primary = primary

		if type(primary) ~= "string" or primary == "not_equipped" then
			return
		end

		if _contains(primary, TALON) then
			run.flag.hellspawns_talon = true
		else
			_fail(BY_ID.hellspawns_talon, "melee weapon is " .. _tail(primary))
		end
	end,
	-- At the win: seen at least once and never failed (fails are checked before win). The slot is not
	-- read again, so being dead or down at extraction still counts (spec global rule).
	win = function ()
		if not run.flag.hellspawns_talon then
			return false, "Devil's Claw never seen this mission"
		end

		return true
	end,
})

-- #15 Guns Only: Malice+, no melee kill. Any raw local kill report of type melee or push fails it,
-- checked before online matching so a missed match cannot hide a melee kill (NICK D6: push kills fail;
-- bleed kills from an earlier melee hit are not melee-type kills and are allowed).
_def("guns_only", {
	needs = "malice",
	report = function (atype)
		if atype == MELEE then
			_fail(BY_ID.guns_only, "melee kill")
		elseif atype == PUSH then
			_fail(BY_ID.guns_only, "push kill")
		end
	end,
	win = function ()
		-- M16: proof the attack report hook ran this mission (any result, anyone's report; set at the top of
		-- _on_attack_result). A broken hook must not pass by default; no kill of your own is needed.
		if not run.report_hook_seen then
			return false, "kill report hook never ran"
		end

		return true
	end,
})

-- #19 Off-Class: Malice+, a won mission with each of Psyker, Ogryn, Veteran, Zealot (saved set, a / 4).
_def("off_class", {
	needs = "malice",
	start = function ()
		if not T.core_classes[run.archetype or ""] then
			_fail(BY_ID.off_class, "class " .. tostring(run.archetype) .. " does not count")
		end
	end,
	win = function ()
		local size = mod.add_to_set("off_class", run.archetype)

		mod.set_progress("off_class", size)

		if size >= 4 then
			return true
		end

		return false, run.archetype .. " added, " .. tostring(size) .. " / 4"
	end,
})

-- ---------------------------------------------------------------------------------------------------
-- Batch 2 (plan section 2).
-- ---------------------------------------------------------------------------------------------------

-- #14 Melee Only: Malice+, never fire the ranged weapon (NICK D5: bayonet / bash allowed, only shooting
-- fails). Two signals while slot_secondary is wielded: (a) a weapon action of a shot kind starts
-- (GM l.1764-1790), (b) ammo leaves the gun (clip down AND clip + reserve down, GM l.1814-1828). A reload
-- moves the clip back to the reserve first (src: weapon/utilities/reload_states.lua
-- reimburse_clip_to_reserve sets the clip to 0), so clip + reserve stays the same and does not fail it.
_def("melee_only", {
	needs = "malice",
	frame = function ()
		local def = BY_ID.melee_only
		local weapon_action, inventory = run.c_wa, run.c_inv

		if not weapon_action or not inventory then
			return
		end

		_state("melee_only").seen = true

		local u = _ustate("melee_only")
		local wielded = inventory.wielded_slot
		local action_name, start_t = weapon_action.current_action_name, weapon_action.start_t
		local kind = _action_kind(weapon_action, action_name)

		if action_name ~= u.action or start_t ~= u.action_t then
			u.action, u.action_t = action_name, start_t

			if wielded == "slot_secondary" and kind and T.shot_kinds[kind] then
				_fail(def, "ranged weapon fired (" .. kind .. ")")

				return
			end
		end

		local secondary = run.c_sec

		if secondary and wielded == "slot_secondary" then
			local clip = Ammo.current_ammo_in_clips(secondary) or 0
			local total = clip + (Ammo.current_ammo_in_reserve(secondary) or 0)

			if u.clip and clip < u.clip and total < u.total and not (kind and T.reload_kinds[kind]) then
				_fail(def, "ammo left the ranged weapon")

				return
			end

			u.clip, u.total = clip, total
		else
			u.clip, u.total = nil, nil
		end
	end,
	win = function ()
		if not _state("melee_only").seen then
			return false, "weapon state never read"
		end

		return true
	end,
})

-- #16 Unbroken: Damnation+, toughness never breaks. Every frame: remaining toughness from the
-- toughness_system extension (local client = PlayerHuskToughnessExtension, host/solo =
-- PlayerUnitToughnessExtension; both have remaining_toughness(), src: extension_systems/toughness/*,
-- unit_templates/player_character_unit_template.lua). Armed at the first reading above 0 (spawn can read
-- 0). Fails at 0, when knocked down, or when the unit dies (plan section 2 #16).
_def("unbroken", {
	needs = "damnation",
	frame = function ()
		local def = BY_ID.unbroken
		local s = _state("unbroken")
		local u = _ustate("unbroken")
		local extension = run.tough_ext

		if not extension then
			u.missing_t = u.missing_t or clock

			if clock - u.missing_t > 5 then
				_broken(def, "frame", "toughness_system extension missing for 5 s")
			end

			return
		end

		local remaining = extension:remaining_toughness()

		if type(remaining) ~= "number" then
			error("remaining_toughness() is not a number: " .. tostring(remaining))
		end

		if not s.armed then
			if remaining > 0 then
				s.armed = true

				_step(def, "watching toughness (start " .. tostring(math.floor(remaining)) .. ")")
			end

			return
		end

		if remaining <= 0 then
			_fail(def, "toughness broke")

			return
		end

		local character_state = run.c_state
		local state_name = character_state and character_state.state_name

		if state_name == "knocked_down" or state_name == "dead" then
			_fail(def, "went down (" .. state_name .. ")")
		end
	end,
	-- Called when the local unit is replaced after the start (death and respawn).
	unit_lost = function ()
		_fail(BY_ID.unbroken, "died")
	end,
	win = function ()
		if not _state("unbroken").armed then
			return false, "toughness never read"
		end

		return true
	end,
})

-- #11 Combat Medic: any threat, stimm 3 different teammates (bots count). Counted by the team assist
-- hook below; run.n = number of different teammates.
_def("combat_medic", {
	target = 3,
})

-- #18 Specialist: Malice+, kill one of each of the 7 special types (NICK D7, armored hound = Pox Hound).
-- Any local kill counts (any weapon or attack type). run.n = number of types killed.
local function _special_type(breed)
	local name = breed and breed.name

	if type(name) ~= "string" then
		return nil, tostring(name)
	end

	local base = (string.gsub(name, "_mutator$", ""))

	return T.special_types[base], name
end

_def("specialist", {
	needs = "malice",
	victim = true, -- M15: needs the exact enemy; skips a kill whose online pairing was uncertain
	target = #T.special_order,
	kill = function (k)
		if k.tags.special ~= true then
			return false
		end

		local kind, name = _special_type(k.breed)
		local s = _state("specialist")

		if not kind then
			if not s["other:" .. name] then
				s["other:" .. name] = true

				_step(BY_ID.specialist, "special " .. name .. " is not one of the 7 types (ignored)")
			end

			return false
		end

		if s[kind] then
			return false
		end

		s[kind] = true

		return true, kind
	end,
	summary = function ()
		local s = _state("specialist")
		local missing = {}

		for i = 1, #T.special_order do
			if not s[T.special_order[i]] then
				missing[#missing + 1] = T.special_order[i]
			end
		end

		return "missing: " .. table.concat(missing, ", ")
	end,
})

-- #8 Spray and Pray: Malice+, 10 Shredder Autopistol (autopistol_p1_*, the only autopistol; dual
-- autopistols are "dual_autopistols_p1_*" and do not match) kills from one magazine. The magazine count
-- resets when a reload action starts (kind reload_state, src: autopistols/autopistol_p1_m1.lua) or the clip
-- goes up. Weapon swaps keep the clip, so they keep the count. Reaching 10 is kept for the mission.
local SHREDDER = "autopistol_p1_"

-- M16: kills are now paired up to 3 s after their report (deferred pairing), so a reload can be seen before
-- the kills fired just before it. Each magazine is kept as { from = report time it starts at, kills }, and a
-- kill is counted in the magazine its report time falls in. The last MAG_KEEP magazine starts are kept.
local MAG_KEEP = 8 -- M17: reload start and clip increase each add one; 8 covers the 3 s pairing horizon

local function _mags()
	local s = _state("spray_and_pray")

	if not s.mags then
		s.mags = { { from = -math.huge, kills = 0 } }
	end

	return s, s.mags
end

local function _mag_reset(t_from, reason, strict)
	local _, mags = _mags()
	local cur = mags[#mags]

	if cur.kills > 0 then
		_step(BY_ID.spray_and_pray, reason .. ": magazine count reset (was " .. tostring(cur.kills) .. ")")
	end

	mags[#mags + 1] = { from = math.max(cur.from, t_from), kills = 0, strict = strict }

	if #mags > MAG_KEEP then
		table.remove(mags, 1)
	end
end

_def("spray_and_pray", {
	needs = "malice",
	frame = function ()
		local inventory, secondary = run.c_inv, run.c_sec
		local u = _ustate("spray_and_pray")

		if not inventory or not secondary or not _contains(inventory.slot_secondary, SHREDDER) then
			u.clip = nil

			return
		end

		local clip = Ammo.current_ammo_in_clips(secondary) or 0

		if u.clip and clip > u.clip then
			_mag_reset(clock, "magazine refilled")
		end

		u.clip = clip

		local weapon_action = run.c_wa

		if weapon_action then
			local action_name, start_t = weapon_action.current_action_name, weapon_action.start_t

			if action_name ~= u.action or start_t ~= u.action_t then
				u.action, u.action_t = action_name, start_t

				if _contains(weapon_action.template_name, SHREDDER) then
					local kind = _action_kind(weapon_action, action_name)

					if kind and T.reload_kinds[kind] then
						-- Kills reported in the next moment were fired before the reload: they count for the old magazine.
						_mag_reset(clock + T.reload_grace, "reload")
					end
				end
			end
		end
	end,
	kill = function (k)
		if not _ranged_with(k, SHREDDER) then
			return false
		end

		local s, mags = _mags()
		local mag = nil

		for m = #mags, 1, -1 do
			local kt, from = k.t or 0, mags[m].from

			-- M30 (Codex): a magazine opened by a death / respawn takes only kills stamped after that moment.
			if kt > from or (kt == from and not mags[m].strict) then
				mag = mags[m]

				break
			end
		end

		if not mag then
			return false -- older than every magazine still kept
		end

		mag.kills = mag.kills + 1
		s.best = math.max(s.best or 0, mag.kills)

		_step(BY_ID.spray_and_pray, "magazine kills " .. tostring(mag.kills) .. " / " .. tostring(T.spray_target)
			.. (mag ~= mags[#mags] and " (an earlier magazine)" or ""))

		if mag.kills >= T.spray_target and not s.done then
			s.done = true

			_step(BY_ID.spray_and_pray, "goal reached")
		end

		return false
	end,
	win = function ()
		local s = _state("spray_and_pray")

		if s.done then
			return true
		end

		return false, "best magazine " .. tostring(s.best or 0) .. " / " .. tostring(T.spray_target)
	end,
	-- M15: a respawn gives a fresh magazine; kills from the old life must not carry over.
	unit_lost = function ()
		_mag_reset(clock, "unit lost (death or respawn)", true)
	end,
})

-- #9 Scavenger: Malice+, pick up 500 plasteel or diamantine piles yourself in total. Counted by the materials
-- hook below; small and large piles both count as 1. The total is saved across missions (mod.set_progress)
-- and unlocks at T.scavenger_total; piles from a lost mission still count (instant achievement).
_def("scavenger", {
	needs = "malice",
	win = function ()
		local total = mod.progress_of("scavenger")

		return total >= T.scavenger_total, tostring(total) .. " / " .. tostring(T.scavenger_total) .. " piles in total"
	end,
})

-- #10 Every Word / #12 Collector: Damnation+, at the win you are alive and not down, slot_pocketable holds
-- the scripture (tome_pocketable) / grimoire (grimoire_pocketable) and you picked that one up yourself
-- (shared pocketable sampler below). Then the map is added to the saved set; unlock at 5 maps.
-- src: pickups/side_mission/tome_pickup.lua, grimoire_pickup.lua (slot_pocketable, interaction pocketable).
local function _carry_win(id, word, noun)
	local unit = run.unit
	local character_state = run.c_state
	local state_name = character_state and character_state.state_name

	if not _alive(unit) or state_name == "knocked_down" or state_name == "dead" or state_name == "hogtied" then
		return false, "not carrying at the end (dead or down)"
	end

	-- M15: an unreadable character state is no proof of being up (fail safe).
	if type(state_name) ~= "string" then
		return false, "character state unknown at the end"
	end

	local item = run.c_inv and run.c_inv.slot_pocketable

	if not _contains(item, word) then
		return false, "not carrying a " .. noun .. " at the end"
	end

	local pocket = run.pocket

	if pocket.item ~= item or not pocket.own then
		return false, "the " .. noun .. " you carried was not picked up by you"
	end

	if not run.map then
		return false, "map unknown"
	end

	local size = mod.add_to_set(id, run.map)

	mod.set_progress(id, size)

	if size >= 5 then
		return true
	end

	return false, tostring(run.map) .. " added, " .. tostring(size) .. " / 5 maps"
end

_def("every_word", {
	needs = "damnation",
	win = function ()
		return _carry_win("every_word", "tome_pocketable", "scripture")
	end,
})

_def("collector", {
	needs = "damnation",
	win = function ()
		return _carry_win("collector", "grimoire_pocketable", "grimoire")
	end,
})

-- #7 Voice of Faith: Havoc 20+, Zealot, combat ability Chorus of Spiritual Fortitude = ability
-- "zealot_relic" (ability_group bolstering_prayer, src: ability/player_abilities/abilities/zealot_abilities.lua;
-- name set from the key in player_abilities.lua). Read with ability_system:ability_name("combat_ability")
-- (src: extension_systems/ability/player_unit_ability_extension.lua; the local client also has this
-- extension, src: player_character_unit_template.lua), else the equipped_abilities component.
-- Checked at the start, for every new unit (respawn) and again at the win while alive.
local CHORUS = "zealot_relic"

local function _combat_ability()
	local unit = run.unit
	local extension = unit and ScriptUnit.has_extension(unit, "ability_system")

	if extension and type(extension.ability_name) == "function" then
		local ok, name = pcall(extension.ability_name, extension, "combat_ability")

		if ok and type(name) == "string" then
			return name
		end
	end

	local equipped = run.c_abil
	local name = equipped and equipped.combat_ability

	return type(name) == "string" and name or nil
end

-- Returns true if the ability is Chorus; otherwise fails #7 with the reason.
local function _check_chorus()
	local def = BY_ID.voice_of_faith
	local name = _combat_ability()

	if not name then
		_fail(def, "combat ability could not be read")

		return false
	elseif name ~= CHORUS then
		_fail(def, "combat ability is " .. name)

		return false
	end

	_state("voice_of_faith").ok = true

	return true
end

_def("voice_of_faith", {
	needs = "havoc20",
	start = function ()
		if run.archetype ~= "zealot" then
			_fail(BY_ID.voice_of_faith, "class is " .. tostring(run.archetype))

			return
		end

		if _check_chorus() then
			_step(BY_ID.voice_of_faith, "Zealot with Chorus of Spiritual Fortitude")
		end
	end,
	frame = function ()
		local u = _ustate("voice_of_faith")

		if not u.checked then
			u.checked = true

			_check_chorus()
		end
	end,
	win = function ()
		if _alive(run.unit) and not _check_chorus() then
			return false, run.fail.voice_of_faith
		end

		if not _state("voice_of_faith").ok then
			return false, "ability never confirmed"
		end

		return true
	end,
})

-- ---------------------------------------------------------------------------------------------------
-- Batch 3 (fail safe: no unlock unless the signal is confirmed; raw data always written to the log).
-- ---------------------------------------------------------------------------------------------------

-- #13 Kat's Humble Challenge: a teammate's penance unlock arrives as
-- AchievementsManager.rpc_ally_unlocked_achievement(channel, peer_id, local_player_id, index); the game's
-- own handler maps it with self._achievement_lookup[index] (src: managers/achievements/achievements_manager.lua).
-- Counts when the id is the Twins hard-mode penance and this mission's circumstance is player_journey_010
-- (The Orthus Offensive). NICK D4: only this path, no fallback.
_def("kats_humble_challenge", {
	start = function ()
		if run.circumstance == nil then
			_fail(BY_ID.kats_humble_challenge, "circumstance unknown")
		elseif run.circumstance ~= T.twins_circumstance then
			_fail(BY_ID.kats_humble_challenge, "not The Orthus Offensive (" .. tostring(run.circumstance) .. ")")
		end
	end,
	win = function ()
		if not run.flag.kats_humble_challenge then
			return false, "teammate penance not seen (yet)"
		end

		return true
	end,
})

-- #17 I Can Do This All Day: Malice+, 3 revives of teammates who are human, not bots and not in your party.
-- Your revive = ReviveInteraction.stop with result "success" and you as the interactor (src:
-- interaction/interactions/revive_interaction.lua; the local client runs stop too). It counts once the
-- teammate leaves knocked_down within 3 s. Party = Managers.party_immaterium:other_members_account_ids()
-- at mission start or at the revive (src: managers/party_immaterium/party_immaterium_manager.lua).
-- If the party list cannot be read, the revive does not count.
_def("lone_survivor", {
	needs = "malice",
	target = 3,
	frame = function ()
		local def = BY_ID.lone_survivor
		local pending = run.revives

		for i = #pending, 1, -1 do
			local entry = pending[i]
			local state_name = nil

			if _alive(entry.unit) then
				local read_ok, value = pcall(function ()
					return entry.c_state and entry.c_state.state_name
				end)

				state_name = read_ok and value or nil
			end

			-- M15: the deadline is checked first, so a stand-up first seen after the 3 s window never counts.
			if clock - entry.t > T.revive_confirm then
				table.remove(pending, i)

				_log("lone_survivor: revive not confirmed (teammate state " .. tostring(state_name) .. ")")
				_step(def, "revive not confirmed, not counted")
			elseif state_name and state_name ~= "knocked_down" and state_name ~= "dead" and state_name ~= "hogtied" then
				table.remove(pending, i)

				_state("lone_survivor")["confirmed:" .. tostring(entry.unit)] = clock
				_log("lone_survivor: revive confirmed (teammate state " .. tostring(state_name) .. ")")
				_count(def, "teammate stood up")
			end
		end
	end,
})

-- #20 Iron Will: any Auric mission, no banned pickups. Primary signal: the pickup interactions' own stop
-- (hooks below): AmmunitionInteraction (ammo, ammo crates), GrenadeInteraction, HealthStationInteraction,
-- PocketableInteraction with a stimm / medical crate / ammo crate. HealthInteraction (a charge from a
-- deployed medical crate) is "healing from a medical crate" and allowed. Backup signal (this sampler):
-- a banned interaction seen and the matching resource rising within 1.5 s, or a medicae hold of 2.8 s that the
-- stop hook did not report as cancelled (M15).
-- A resource rise with no interaction (talents, a teammate's gift) is only logged (NICK D8 gap accepted).
local IRON_WATCH = {
	ammunition = true,
	grenade = true,
	health = true,
	health_station = true,
	pocketable = true,
}

local function _iron_banned_item(item)
	if type(item) ~= "string" then
		return false
	end

	for i = 1, #T.iron_banned_items do
		if string.find(item, T.iron_banned_items[i], 1, true) then
			return true
		end
	end

	return false
end

-- resource = true: a resource-change line (capped per mission, talents can refill often); pickups and
-- interactions are always logged.
local function _iron_log(text, resource)
	if resource then
		if run.iron_logs >= T.iron_log_max then
			return
		end

		run.iron_logs = run.iron_logs + 1
	end

	_log("iron_will: " .. text)

	if _debug_on() then
		_debug(_label(BY_ID.iron_will) .. " " .. text)
	end
end

_def("iron_will", {
	needs = "auric",
	frame = function ()
		local def = BY_ID.iron_will
		local u = _ustate("iron_will")

		-- M15: "seen" only once the pickup state can actually be read (inventory and an interaction component).
		if run.c_inv and (run.c_ia or run.c_int) then
			_state("iron_will").seen = true
		end

		-- Interaction now running (interaction component first, then the interacting character state).
		local current
		local interaction = run.c_ia

		if interaction and interaction.state == "is_interacting" then
			current = interaction.type
		end

		if not current then
			local interacting = run.c_int
			local template = interacting and interacting.interaction_template

			if template and template ~= "none" then
				current = template
			end
		end

		if current ~= u.int then
			-- M15: a long medicae hold is judged when it ends. The station heals only on a completed use
			-- (src: health_station_interaction.lua stop, Health.add only when result is "success"), so a hold
			-- that the stop hook reports as cancelled does not fail. Backup only: a completed use already
			-- failed this through the stop hook.
			if u.int == "health_station" and u.int_t and clock - u.int_t >= T.medicae_hold then
				local stop = run.station_stop
				local cancelled = stop ~= nil and clock - stop.t <= T.iron_window and stop.result ~= "success"

				if not cancelled then
					_fail(def, "used a medicae station (held " .. string.format("%.1f", clock - u.int_t) .. " s)")
				end
			end

			u.int, u.int_t = current, clock

			if current and IRON_WATCH[current] then
				_iron_log("interaction " .. current)
			end
		end

		-- Ammo: clip + reserve (a reload only moves ammo between them).
		local secondary = run.c_sec

		if secondary then
			local total = (Ammo.current_ammo_in_clips(secondary) or 0) + (Ammo.current_ammo_in_reserve(secondary) or 0)

			if u.ammo and total > u.ammo then
				_iron_log("ammo +" .. tostring(total - u.ammo), true)

				if _recent_interaction("ammunition", T.iron_window) then
					_fail(def, "picked up ammo")

					return
				end
			end

			u.ammo = total
		end

		local grenades = run.c_gren
		local charges = grenades and grenades.num_charges

		if type(charges) == "number" then
			if u.grenades and charges > u.grenades then
				_iron_log("grenade charges +" .. tostring(charges - u.grenades), true)

				if _recent_interaction("grenade", T.iron_window) then
					_fail(def, "picked up a grenade")

					return
				end
			end

			u.grenades = charges
		end

		local inventory = run.c_inv

		if inventory then
			local small, big = inventory.slot_pocketable_small, inventory.slot_pocketable

			if small ~= u.small or big ~= u.big then
				local new_item = small ~= u.small and small or big

				u.small, u.big = small, big

				if not u.pocket_init then
					-- First look at this unit: items you start with (or respawn with) are allowed.
					u.pocket_init = true
				elseif _iron_banned_item(new_item) then
					local own = _recent_interaction("pocketable", T.iron_window)
						or (run.pick_any_t ~= nil and clock - run.pick_any_t <= T.iron_window)

					_iron_log("pocketable now " .. _tail(new_item) .. (own and " (your pickup)" or " (no pickup seen: given or start item)"))

					if own then
						_fail(def, "picked up " .. _tail(new_item))
					end
				end
			end
		end
	end,
	win = function ()
		if not _state("iron_will").seen then
			return false, "pickup state never read"
		end

		return true
	end,
})

-- ---------------------------------------------------------------------------------------------------
-- Shared samplers (batch 2/3): run every frame before the achievement frames, once for all users.
-- ---------------------------------------------------------------------------------------------------

-- Local interactions (GM _sample_state l.1693-1702): time each interaction type was last seen.
local function _sample_interaction()
	local interacting = run.c_int
	local template = interacting and interacting.interaction_template

	if template and template ~= "none" then
		run.int_seen[template] = clock
	end

	local interaction = run.c_ia

	if interaction and interaction.state == "is_interacting" and interaction.type then
		run.int_seen[interaction.type] = clock
	end
end

-- slot_pocketable ownership (#10, #12): when the slot changes to a scripture or grimoire, it is yours only
-- if your own pocketable pickup (hook, or the interaction seen) happened within 1.5 s. A teammate's
-- give has no pickup of yours (src: tome_pocketable action_give kind give_pocketable).
local function _sample_pocket()
	local inventory = run.c_inv

	if not inventory then
		return
	end

	local item = inventory.slot_pocketable
	local pocket = run.pocket

	if item == pocket.item then
		return
	end

	local own = false
	local carried = _contains(item, "tome_pocketable") or _contains(item, "grimoire_pocketable")

	if carried then
		local pick = run.own_pick

		if pick and clock - pick.t <= T.own_pickup_window and _tail(pick.item) == _tail(item) then
			own = true
		elseif (not pick or clock - pick.t > T.own_pickup_window) and _recent_interaction("pocketable", T.own_pickup_window) then
			-- Backup only when the pickup hook named no recent item (otherwise a stimm pickup could vouch for a
			-- scripture handed over by a teammate a moment later).
			own = true
		end
	end

	pocket.item, pocket.own = item, own

	if carried then
		local text = "carrying " .. _tail(item) .. ", picked up yourself: " .. _yn(own)

		_log(text)
		_debug(text)
	end
end

-- M15: wielded slot and weapon template, and what they were before the last swap (see _snapshot).
-- M16: the slot and the template are read separately; a failed template read leaves the template unknown
-- (the gun goals then fail safe) instead of breaking the melee goals that need only the slot.
local function _read_template(weapon_action)
	return weapon_action.template_name
end

local function _sample_wield()
	local inventory = run.c_inv
	local weapon_action = run.c_wa
	local wielded = inventory and inventory.wielded_slot
	local template = nil

	if weapon_action then
		local ok, value = pcall(_read_template, weapon_action)

		template = ok and value or nil
	end

	if wielded ~= run.wield_cur then
		if run.wield_cur ~= nil then
			run.wield_prev, run.wield_prev_tpl, run.wield_change_t = run.wield_cur, run.wield_tpl, clock
		end

		run.wield_cur = wielded
	end

	run.wield_tpl = template
end

-- ---------------------------------------------------------------------------------------------------
-- Exalted set (#21-#25, Dec 16). Same engine as above; the hooks they need are further down (attack
-- reports, minion deaths, pickups, player list).
-- ---------------------------------------------------------------------------------------------------

-- Protected reads for any player's unit (nil on a missing extension or an error).
local function _ext(unit, name)
	local ok, extension = pcall(ScriptUnit.has_extension, unit, name)

	return ok and extension or nil
end

local function _comp(unit_data_extension, name)
	local ok, component = pcall(unit_data_extension.read_component, unit_data_extension, name)

	return ok and component or nil
end

-- The humans now in the mission (src: foundation/managers/player/player_manager.lua:420 players;
-- managers/player/remote_player.lua:98 account_id, :114 is_human_controlled). Fills `ids` (account id ->
-- true) and returns humans, bots; nil when any player cannot be read (fail safe). Account ids stay in
-- memory only and are never logged or shown (counts only).
local function _read_humans(ids)
	for key in pairs(ids) do
		ids[key] = nil
	end

	local player_manager = Managers.player
	local players = player_manager and player_manager:players()

	if type(players) ~= "table" then
		return nil
	end

	local humans, bots = 0, 0

	for _, player in pairs(players) do
		local ok_human, human = pcall(player.is_human_controlled, player)

		if not ok_human then
			return nil
		end

		if human then
			local ok_account, account = pcall(player.account_id, player)

			if not ok_account or account == nil or account == "no_account_id" then
				return nil
			end

			account = tostring(account)

			if ids[account] then
				return nil
			end

			ids[account] = true
			humans = humans + 1
		else
			bots = bots + 1
		end
	end

	return humans, bots
end

-- Class of every human now in the mission: counts[archetype] = n. False when any cannot be read.
local function _class_counts(counts)
	for key in pairs(counts) do
		counts[key] = nil
	end

	local player_manager = Managers.player
	local players = player_manager and player_manager:players()

	if type(players) ~= "table" then
		return false
	end

	for _, player in pairs(players) do
		local ok_human, human = pcall(player.is_human_controlled, player)

		if not ok_human then
			return false
		end

		if human then
			local ok_class, class = pcall(player.archetype_name, player)

			if not ok_class or type(class) ~= "string" then
				return false
			end

			counts[class] = (counts[class] or 0) + 1
		end
	end

	return true
end

-- Roster rule (#22, #24, #25). The list is read from the first alive frame and locked once 4 humans are in,
-- or T.roster_settle s later (teammates still loading may arrive in that time; a join after the lock is a
-- change). A human leaving at any time after the start is a change (hooks on PlayerManager below), even
-- when the same account comes back. A change fails all three.
local ROSTER_IDS = { "trials_of_yivar", "the_canon_way", "thy_jacks" }

local function _roster_wanted()
	for i = 1, #ROSTER_IDS do
		if _open(ROSTER_IDS[i]) then
			return true
		end
	end

	return false
end

local function _sample_roster()
	local roster = run.roster

	if roster.locked or roster.changed or not _roster_wanted() then
		return
	end

	roster.start_t = roster.start_t or clock

	local humans, bots = _read_humans(roster.ids)

	if not humans then
		roster.changed = "player list could not be read"

		_log("roster: player list could not be read")

		return
	end

	roster.humans, roster.bots = humans, bots

	if humans >= T.roster_max or clock - roster.start_t >= T.roster_settle then
		roster.locked = true

		local text = "roster locked: " .. tostring(humans) .. " human player(s), " .. tostring(bots) .. " bot(s)"

		_log(text)
		_debug(text)
	end
end

-- During the mission: fails `def` on a change or a locked list of the wrong size. True while it passes.
local function _roster_ok(def, n)
	local roster = run.roster

	if roster.changed then
		_fail(def, roster.changed)

		return false
	end

	if roster.locked and roster.humans ~= n then
		_fail(def, tostring(roster.humans) .. " human players (needs exactly " .. tostring(n) .. ")")

		return false
	end

	return true
end

-- At the win: the list must be locked with n humans and the humans now must be exactly the locked ones.
-- Returns ok, reason, bots.
local function _roster_final(n)
	local roster = run.roster

	if roster.changed then
		return false, roster.changed
	end

	if not roster.locked then
		return false, "player list never locked"
	end

	if roster.humans ~= n then
		return false, tostring(roster.humans) .. " human players (needs exactly " .. tostring(n) .. ")"
	end

	local humans, bots = _read_humans(roster.now)

	if not humans then
		return false, "player list could not be read at the end"
	end

	if humans ~= roster.humans then
		return false, "human player count changed"
	end

	for account in pairs(roster.ids) do
		if not roster.now[account] then
			return false, "a player was replaced"
		end
	end

	return true, nil, bots
end

-- PlayerManager hooks (src: player_manager.lua:301 add_human_player, :397 _remove_human_player, which
-- remove_player :341 calls only for humans; create_players_from_sync_data :675 adds remote players).
local function _on_human_added()
	local roster = run and run.roster

	if roster and run.started and not run.ended and roster.locked and not roster.changed then
		roster.changed = "a player joined after the start"

		_log("roster: a human player joined after the start")
	end
end

local function _on_human_removed()
	local roster = run and run.roster

	-- M20: from the first gameplay frame (a player leaving and rejoining before your own spawn still counts).
	if roster and (run.started or run.first_gameplay_t ~= nil) and not run.ended and not roster.changed then
		roster.changed = "a player left"

		_log("roster: a human player left")
	end
end

-- Community: EZ Does It (idea: TostEZ28, a nod to Halo): Damnation+, win without ever sprinting and without ever
-- aiming down sights with the ranged weapon. Every frame while alive: sprint_character_state.is_sprinting and
-- alternate_fire.is_active (src: extension_systems/unit_data/player_unit_data_component_config.lua). Alternate
-- fire only fails when the ranged slot is wielded and its weapon template's alternate fire is a sight aim
-- (T.ads_anims); bracing and charging are allowed. Dying does not reset it (the fail is sticky for the run).
do
	-- One sample of the sprint and aim state. Sprint is checked on its own, so a missing aim component can
	-- never hide a sprint. An aim that cannot be classified marks the run as not unlockable (fail closed).
	local function _ez_sample()
		local def = BY_ID.ez_does_it
		local u = _ustate("ez_does_it")
		local sprint, alternate_fire = run.c_sprint, run.c_alt

		if sprint and sprint.is_sprinting then
			_fail(def, "sprinted")

			return
		end

		if alternate_fire and alternate_fire.is_active then
			local inventory, weapon_action = run.c_inv, run.c_wa

			if not inventory or not weapon_action then
				_broken(def, "frame", "aim active but inventory or weapon action component missing")

				return
			end

			if inventory.wielded_slot == "slot_secondary" then
				local template_name = weapon_action.template_name
				local template = template_name and WeaponTemplates[template_name]

				if not template then
					_broken(def, "frame", "aim active with unknown ranged template " .. tostring(template_name))

					return
				end

				local settings = template.alternate_fire_settings
				local anim = settings and settings.start_anim_event

				if T.ads_templates[template_name] or anim and T.ads_anims[anim] then
					_fail(def, "aimed down sights (" .. tostring(template_name) .. ")")

					return
				end
			end
		end

		if not sprint or not alternate_fire then
			u.missing_t = u.missing_t or clock

			if clock - u.missing_t > 5 then
				_broken(def, "frame", "sprint or alternate fire component missing for 5 s")
			end

			return
		end

		u.missing_t = nil
		_state("ez_does_it").seen = true
	end

	_def("ez_does_it", {
		needs = "damnation",
		frame = _ez_sample,
		win = function ()
			_ez_sample()

			if run.fail.ez_does_it or run.broken.ez_does_it then
				return false, "failed or not readable at the final sample"
			end

			-- Alive at the win: the final reading must be complete (a dead or unbound player has nothing to read).
			if _alive(run.unit) and (not run.c_sprint or not run.c_alt) then
				return false, "sprint or alternate fire component missing at the final sample"
			end

			if not _state("ez_does_it").seen then
				return false, "sprint state never read"
			end

			return true
		end,
	})
end

-- #21 THIS, IS, ATOMA!: any difficulty. A Daemonhost (any of the 3 breeds) dying with a kill-volume damage
-- profile, read at MinionDeathManager.set_dead (hook below). No attacker needed: the whole team unlocks it.
-- Instant (the mission result does not matter).
_def("this_is_atoma", {
	win = function ()
		if run.flag.this_is_atoma then
			return true
		end

		return false, "no Daemonhost fell off the map"
	end,
})

-- #22 Trials of Yivar: a won Havoc mission at rank 30+ with exactly 2 humans, the same 2 throughout. Bots allowed.
_def("trials_of_yivar", {
	start = function ()
		if not _havoc(T.yivar_havoc) then
			_fail(BY_ID.trials_of_yivar, "Havoc rank " .. tostring(run.havoc_rank) .. " (needs " .. tostring(T.yivar_havoc) .. "+)")
		end
	end,
	frame = function ()
		_roster_ok(BY_ID.trials_of_yivar, 2)
	end,
	win = function ()
		local ok, reason = _roster_final(2)

		if not ok then
			return false, reason
		end

		return true
	end,
})

-- #23 Cleanser of Chaos: 1,000,000 boss damage by your own attacks in one mission, any difficulty. M29 (Nick): the
-- same number as Gameplay Medals' boss damage (see _boss_damage / _boss_kill). Instant.
_def("cleanser_of_chaos", {
	target = T.boss_damage_target,
})

-- #25 Thy Jacks of All Tradiths: a won Havoc mission at rank 40+ with exactly 4 humans, all Zealots, the same 4
-- throughout, no bots.
_def("thy_jacks", {
	start = function ()
		if not _havoc(T.jacks_havoc) then
			_fail(BY_ID.thy_jacks, "Havoc rank " .. tostring(run.havoc_rank) .. " (needs " .. tostring(T.jacks_havoc) .. ")")
		end
	end,
	frame = function ()
		local def = BY_ID.thy_jacks

		if not _roster_ok(def, 4) then
			return
		end

		local s = _state("thy_jacks")

		if run.roster.locked and not s.checked then
			s.checked = true
			s.counts = s.counts or {}

			if not _class_counts(s.counts) then
				_fail(def, "classes could not be read")
			elseif s.counts.zealot ~= 4 then
				_fail(def, "not all four players are Zealots")
			elseif (run.roster.bots or 0) > 0 then
				_fail(def, "bots in the mission")
			end
		end
	end,
	win = function ()
		local ok, reason, bots = _roster_final(4)

		if not ok then
			return false, reason
		end

		if bots ~= 0 then
			return false, "bots in the mission"
		end

		local s = _state("thy_jacks")

		s.counts = s.counts or {}

		if not _class_counts(s.counts) then
			return false, "classes could not be read"
		end

		if s.counts.zealot ~= 4 then
			return false, "not all four players are Zealots"
		end

		return true
	end,
})

-- #24 The Canon Way helpers.
-- Private match (src: managers/party_immaterium/party_immaterium_manager.lua:1057-1065). nil = unreadable.
local function _private_match()
	local party = Managers.party_immaterium

	if not party or type(party.is_in_private_session) ~= "function" then
		return nil
	end

	local ok, value = pcall(party.is_in_private_session, party)

	if not ok then
		return nil
	end

	return value == true
end

-- Maelstrom: mechanism_data().is_flash (src: settings/boss/grudge_marks/grudge_marks_utils.lua:32-35) is set only
-- on the mission host (src: managers/mechanism/mechanisms/mechanism_adventure.lua:57, 114; the client sync
-- rpc_sync_mechanism_data_adventure :152-185 does not carry it). So the circumstance name is used too: the
-- Maelstrom circumstances (src: settings/circumstance/templates/flash_mission_circumstance_template.lua:6-769).
local function _maelstrom()
	local ok, flash = pcall(function ()
		local mechanism_manager = Managers.mechanism
		local data = mechanism_manager and mechanism_manager:mechanism_data()

		return data and data.is_flash
	end)

	if ok and flash == true then
		return true
	end

	local name = run.circumstance

	if type(name) ~= "string" then
		return false
	end

	return string.find(name, "^flash_mission_%d+$") ~= nil or string.find(name, "^high_flash_mission_%d+$") ~= nil
		or string.find(name, "^six_one_flash_mission_%d+$") ~= nil
end

-- Pickup stop hooks (below) for #24: ammo, grenades, a deployed medicae crate's heal, banned pocketables.
local function _canon_fail(interactor_unit, result, reason)
	if result ~= "success" or not _live() or interactor_unit ~= run.unit then
		return
	end

	local def = _open("the_canon_way")

	if def then
		_fail(def, reason)
	end
end

-- Local gun check (same two signals as #14 Melee Only): a shot-kind action starts, or ammo leaves the gun,
-- while slot_secondary is wielded. A force staff (item or template "forcestaff") is allowed.
local function _canon_gun(def)
	local weapon_action, inventory = run.c_wa, run.c_inv

	if not weapon_action or not inventory then
		return
	end

	_state("the_canon_way").gun_seen = true

	local u = _ustate("the_canon_way")
	local wielded = inventory.wielded_slot
	local staff = _contains(inventory.slot_secondary, "forcestaff") or _contains(weapon_action.template_name, "forcestaff")
	local action_name, start_t = weapon_action.current_action_name, weapon_action.start_t
	local kind = _action_kind(weapon_action, action_name)

	if action_name ~= u.action or start_t ~= u.action_t then
		u.action, u.action_t = action_name, start_t

		if wielded == "slot_secondary" and not staff and kind and T.shot_kinds[kind] then
			_fail(def, "fired a gun (" .. kind .. ")")

			return
		end
	end

	local secondary = run.c_sec

	if secondary and wielded == "slot_secondary" and not staff then
		local clip = Ammo.current_ammo_in_clips(secondary) or 0
		local total = clip + (Ammo.current_ammo_in_reserve(secondary) or 0)

		if u.clip and clip < u.clip and total < u.total and not (kind and T.reload_kinds[kind]) then
			_fail(def, "ammo left the gun")

			return
		end

		u.clip, u.total = clip, total
	else
		u.clip, u.total = nil, nil
	end
end

-- Local pickups, backup to the stop hooks (as #20): a banned interaction seen and the matching resource rising
-- within T.iron_window. And a stimm / medical crate / ammo crate leaving your pocketable slots = used or
-- handed over (items you start or respawn with are only a baseline).
local function _canon_items(def)
	local u = _ustate("the_canon_way")
	local secondary = run.c_sec

	if secondary and run.archetype ~= "veteran" then
		local total = (Ammo.current_ammo_in_clips(secondary) or 0) + (Ammo.current_ammo_in_reserve(secondary) or 0)

		if u.ammo and total > u.ammo and _recent_interaction("ammunition", T.iron_window) then
			_fail(def, "picked up ammo")

			return
		end

		u.ammo = total
	end

	-- M25: grenade pickups are allowed (Nick): Ogryn rock, Zealot knives and Psyker blitzes cannot pick them up
	-- (src: grenade_interaction.lua:29-52 disable_grenade_pickups / max charges), so only a Veteran can.
	local inventory = run.c_inv

	if not inventory then
		return
	end

	local small, big = inventory.slot_pocketable_small, inventory.slot_pocketable

	if u.pocket_init then
		-- M20/M22: a banned item that shows up in your slots right after your own pickup whose item could not be
		-- read = that pickup. Known pickups never vouch here (a teammate's gift after them is not a pickup), and
		-- the unknown pickup is used once.
		local unknown_pick = run.pick_unknown_t and clock - run.pick_unknown_t <= T.iron_window

		if unknown_pick and small ~= u.small and _iron_banned_item(small) then
			run.pick_unknown_t = nil

			_fail(def, "picked up " .. _tail(small))

			return
		end

		if unknown_pick and big ~= u.big and _iron_banned_item(big) then
			run.pick_unknown_t = nil

			_fail(def, "picked up " .. _tail(big))

			return
		end

		if small ~= u.small and _iron_banned_item(u.small) then
			_fail(def, "used or handed over " .. _tail(u.small))

			return
		end

		if big ~= u.big and _iron_banned_item(u.big) then
			_fail(def, "used or handed over " .. _tail(u.big))

			return
		end
	end

	u.pocket_init = true
	u.small, u.big = small, big

	-- M18: any deployed medicae crate (yours or a teammate's) heals by standing near it. Your health rising while
	-- within T.canon_crate_radius of one fails it (a talent heal at that moment also counts: the client cannot
	-- tell heal sources apart).
	local crates = _state("the_canon_way").crates
	local health = run.unit and _ext(run.unit, "health_system")
	local ok_hp, hp = false, nil

	if health then
		ok_hp, hp = pcall(health.current_health_percent, health)
	end

	if not ok_hp or type(hp) ~= "number" then
		u.hp = nil

		return
	end

	if crates and u.hp and hp > u.hp + 0.0001 then
		local x, y, z = _unit_xyz(run.unit)

		for crate in pairs(crates) do
			if not _alive(crate) then
				crates[crate] = nil
			else
				local d = _distance(x, y, z, _unit_xyz(crate))

				if d and d <= T.canon_crate_radius then
					_fail(def, "healed at a medicae crate")

					return
				end
			end
		end
	end

	u.hp = hp
end

-- M25: teammates, from the husk components the team panel reads (src: player_husk_data_component_config.lua:86-120,
-- hud_element_player_panel_base.lua:1066-1083). Ammo leaving their guns (clips + reserve; a reload keeps the
-- total) = they fired a gun (a force staff has no ammo). Ammo pickups and ammo crates need missing ammo
-- (src: ammunition_interaction.lua), so they cannot happen without that first. A medkit, stimm or crate showing up
-- in their carry slots = picked up (or handed over by someone who picked it up). Their health rising within
-- T.canon_crate_radius of a deployed medicae crate = a crate heal (same estimate as yours).
local CANON_GUN_SLOTS = { "slot_primary", "slot_secondary" }

local function _canon_ammo(unit_data_extension)
	local total, max = 0, 0

	for i = 1, #CANON_GUN_SLOTS do
		local slot = _comp(unit_data_extension, CANON_GUN_SLOTS[i])

		if not slot then
			return nil -- M27: a missing slot is unread, not empty
		end

		do
			local ok, clip, reserve, max_clip = pcall(function ()
				return Ammo.current_ammo_in_clips(slot) or 0, slot.current_ammunition_reserve or 0, Ammo.max_ammo_in_clips(slot) or 0
			end)

			if not ok then
				return nil
			end

			total = total + clip + reserve
			max = max + max_clip + (slot.max_ammunition_reserve or 0)
		end
	end

	return total, max
end

local function _canon_mates(def, s)
	local player_manager = Managers.player
	local players = player_manager and player_manager:players()

	if type(players) ~= "table" then
		return
	end

	s.mates = s.mates or {}

	local crates = s.crates

	for _, player in pairs(players) do
		local ok_human, human = pcall(player.is_human_controlled, player)
		local unit = player.player_unit

		if ok_human and human and unit ~= nil and unit ~= run.unit and _alive(unit) then
			local m = s.mates[player]

			if not m or m.unit ~= unit then
				m = { unit = unit, t = clock }
				s.mates[player] = m
			end

			-- M27 (Codex M25-2/4): a read that stays missing past T.mate_grace fails it (a husk's data can arrive a
			-- little after its unit).
			local late = clock - m.t > T.mate_grace
			local ok_class, class = pcall(player.archetype_name, player)

			if not ok_class or type(class) ~= "string" or class == "" then
				if late then
					_fail(def, "a teammate's class could not be read")

					return
				end
			else
				local unit_data_extension = _ext(unit, "unit_data_system")
				local inventory = unit_data_extension and _comp(unit_data_extension, "inventory")

				if not inventory then
					if late then
						_fail(def, "a teammate's items could not be read")

						return
					end
				else
					m.seen = true

					-- M27: holding a banned item at any time fails it (nobody may carry them).
					local small, big = inventory.slot_pocketable_small, inventory.slot_pocketable

					if _iron_banned_item(small) then
						_fail(def, "a teammate has " .. _tail(small))

						return
					end

					if _iron_banned_item(big) then
						_fail(def, "a teammate has " .. _tail(big))

						return
					end

					if class == "veteran" then
						-- M26: the Veteran may fire a gun and pick up ammo (Nick).
						m.gun_checked = true
					else
						local total, max = _canon_ammo(unit_data_extension)

						if total == nil or max == nil then
							if late then
								_fail(def, "a teammate's ammo could not be read")

								return
							end
						else
							if max > 0 and m.max == max and m.ammo and total < m.ammo then
								_fail(def, "a teammate fired a gun (ammo left their gun)")

								return
							end

							m.ammo, m.max = total, max
							m.gun_checked = true
						end
					end
				end
			end

			local health = _ext(unit, "health_system")
			local ok_hp, hp = false, nil

			if health then
				ok_hp, hp = pcall(health.current_health_percent, health)
			end

			if ok_hp and type(hp) == "number" then
				if crates and m.hp and hp > m.hp + 0.0001 then
					local x, y, z = _unit_xyz(unit)

					for crate in pairs(crates) do
						if _alive(crate) then
							local d = _distance(x, y, z, _unit_xyz(crate))

							if d and d <= T.canon_crate_radius then
								_fail(def, "a teammate healed at a medicae crate")

								return
							end
						end
					end
				end

				m.hp = hp
			else
				m.hp = nil

				if late then
					_fail(def, "a teammate's health could not be read")

					return
				end
			end
		end
	end
end

-- Team read every T.team_sample s: every human's character state (husk component, src:
-- extension_systems/unit_data/player_husk_data_component_config.lua:4) and grenade ability
-- (src: extension_systems/ability/player_husk_ability_extension.lua:171-180, player_unit_ability_extension.lua:377-379;
-- ability type "grenade_ability", src: settings/player_character/player_character_constants.lua:777).
-- Down, dead or hogtied fails; so does a human's unit going away after it was seen (death and respawn).
local function _canon_team(def, s)
	local player_manager = Managers.player
	local players = player_manager and player_manager:players()

	if type(players) ~= "table" then
		_fail(def, "player list could not be read")

		return
	end

	for _, player in pairs(players) do
		local ok_human, human = pcall(player.is_human_controlled, player)

		if not ok_human then
			_fail(def, "player list could not be read")

			return
		end

		if human then
			local entry = s.team[player]

			if not entry then
				entry = {}
				s.team[player] = entry
			end

			-- M18: read again until known, so a failed first read never skips the blitz check.
			if type(entry.class) ~= "string" then
				local ok_class, class = pcall(player.archetype_name, player)

				entry.class = ok_class and type(class) == "string" and class or nil
			end

			local unit = player.player_unit

			if entry.unit ~= nil and (unit ~= entry.unit or not _alive(unit)) then
				_fail(def, "a player went down or died")

				return
			end

			if unit ~= nil and entry.unit == nil and _alive(unit) then
				local unit_data_extension = _ext(unit, "unit_data_system")

				entry.unit = unit
				entry.state = unit_data_extension and _comp(unit_data_extension, "character_state") or nil
				entry.ability = _ext(unit, "ability_system")
			end

			-- M20: read again until found (a husk extension can arrive after the unit).
			if entry.unit ~= nil and entry.unit == unit then
				if not entry.state then
					local unit_data_extension = _ext(unit, "unit_data_system")

					entry.state = unit_data_extension and _comp(unit_data_extension, "character_state") or nil
				end

				entry.ability = entry.ability or _ext(unit, "ability_system")
			end

			if entry.unit ~= nil then
				local state_name = entry.state and entry.state.state_name

				if type(state_name) == "string" then
					entry.state_seen = true

					if T.down_states[state_name] then
						_fail(def, "a player went down or died (" .. state_name .. ")")

						return
					end
				end

				local wanted = T.canon_blitz[entry.class or ""]

				if wanted and entry.ability then
					local ok_name, name = pcall(entry.ability.equipped_ability_name, entry.ability, "grenade_ability")

					if ok_name and type(name) == "string" and name ~= "none" and name ~= "not_equipped" then
						if name ~= wanted then
							_fail(def, "a " .. tostring(entry.class) .. " has the wrong blitz (" .. name .. ")")

							return
						end

						entry.blitz_ok = true
					end
				end
			end
		end
	end
end

-- Exactly one Psyker, Zealot, Veteran and Ogryn among the humans. Returns ok, reason.
local function _canon_classes(counts)
	if not _class_counts(counts) then
		return false, "classes could not be read"
	end

	for class in pairs(T.canon_classes) do
		if counts[class] ~= 1 then
			return false, "team is not one Psyker, one Zealot, one Veteran and one Ogryn"
		end
	end

	return true
end

-- #24 The Canon Way: a won Auric Maelstrom (not Havoc) in a private match, the same 4 humans throughout, one of
-- each original class, Zealot knives / Ogryn rock, nobody down or dead, no gun shots and no banned pickups or
-- item use by you (medicae stations allowed).
_def("the_canon_way", {
	needs = "auric",
	start = function ()
		local def = BY_ID.the_canon_way
		local s = _state("the_canon_way")

		s.team = {}
		s.counts = {}
		s.next_t = 0

		if not _maelstrom() then
			_fail(def, "not a Maelstrom mission (or it could not be read)")
		elseif _private_match() ~= true then
			_fail(def, "not a private match (or it could not be read)")
		end
	end,
	frame = function ()
		local def = BY_ID.the_canon_way

		if not _roster_ok(def, 4) then
			return
		end

		-- M26: the Veteran may fire a gun and pick up ammo (Nick).
		if run.archetype ~= "veteran" then
			_canon_gun(def)
		end

		if run.fail.the_canon_way then
			return
		end

		_canon_items(def)

		if run.fail.the_canon_way then
			return
		end

		local s = _state("the_canon_way")

		_canon_mates(def, s)

		if run.fail.the_canon_way then
			return
		end

		if run.roster.locked and not s.classes_checked then
			s.classes_checked = true

			local ok, reason = _canon_classes(s.counts)

			if not ok then
				_fail(def, reason)

				return
			end
		end

		if clock >= s.next_t then
			s.next_t = clock + T.team_sample

			_canon_team(def, s)
		end
	end,
	win = function ()
		local def = BY_ID.the_canon_way
		local s = _state("the_canon_way")

		-- M28 (Codex M27-3): without the team ammo hook a knife Zealot's ammo pickup could go unseen.
		if not T.canon_ammo_hook_ok then
			return false, "team ammo hook unavailable"
		end

		local ok, reason = _roster_final(4)

		if not ok then
			return false, reason
		end

		if _private_match() ~= true then
			return false, "not a private match at the end (or it could not be read)"
		end

		if not s.team or not s.counts then
			return false, "start checks never ran"
		end

		ok, reason = _canon_classes(s.counts)

		if not ok then
			return false, reason
		end

		-- One last team read at the win (a fail found now still blocks the unlock).
		_canon_team(def, s)
		_canon_mates(def, s)

		if run.fail.the_canon_way then
			return false, run.fail.the_canon_way
		end

		if not s.gun_seen and run.archetype ~= "veteran" then
			return false, "weapon state never read"
		end

		local player_manager = Managers.player
		local players = player_manager and player_manager:players()

		for _, player in pairs(players or EMPTY) do
			local ok_human, human = pcall(player.is_human_controlled, player)

			if not ok_human then
				return false, "player list could not be read at the end"
			end

			if human then
				local entry = s.team[player]

				if not entry or not entry.state_seen then
					return false, "a player's state was never read"
				end

				if type(entry.class) ~= "string" then
					return false, "a player's class was never read"
				end

				if T.canon_blitz[entry.class or ""] and not entry.blitz_ok then
					return false, "a " .. tostring(entry.class) .. "'s blitz was never read"
				end

				local m = s.mates and s.mates[player]

				if player.player_unit ~= run.unit and not (m and m.seen and m.gun_checked and m.unit == player.player_unit) then
					return false, "a teammate's items or ammo were never read"
				end
			end
		end

		return true
	end,
})

local SHARED = {
	{ fn = _sample_interaction, ids = { "every_word", "collector", "iron_will", "the_canon_way" }, name = "interaction sampler" },
	{ fn = _sample_pocket, ids = { "every_word", "collector" }, name = "pocketable sampler" },
	{ fn = _sample_wield, ids = { "shovel_knight", "old_reliable", "chain_butcher", "double_trouble", "weight_of_faith", "spray_and_pray" }, name = "wield sampler" },
	{ fn = _sample_roster, ids = ROSTER_IDS, name = "roster sampler" },
}

-- ---------------------------------------------------------------------------------------------------
-- Hooks for batch 2/3. Every body is pcall'd; an error marks only its achievements broken this run.
-- ---------------------------------------------------------------------------------------------------
local function _hook_error(where, err, ids)
	_log_error_once(where, err)

	if run then
		for i = 1, #ids do
			local def = BY_ID[ids[i]]

			if def then
				_broken(def, where, err)
			end
		end
	end
end

-- #11: the server tells every client who stimmed whom (GM l.1902-1923; src: utilities/player_assist_notifications.lua
-- show_team_notification also calls this on a host, so solo play is covered).
local function _on_team_assist(assisting_peer_id, assisting_local_player_id, assisted_peer_id, assisted_local_player_id, assist_type)
	if not _live() or not T.stim_types[assist_type] then
		return
	end

	local player_manager = Managers.player
	local me = _local_player()
	local def = _open("combat_medic")

	if not def or not player_manager or not me then
		return
	end

	if player_manager:player(assisting_peer_id, assisting_local_player_id) ~= me then
		return
	end

	local assisted = player_manager:player(assisted_peer_id, assisted_local_player_id)

	if assisted == me then
		return
	end

	local key = tostring(assisted_peer_id) .. ":" .. tostring(assisted_local_player_id)
	local s = _state("combat_medic")

	_log("combat_medic: " .. tostring(assist_type) .. " on a teammate" .. (s[key] and " (again)" or " (new)")) -- M16: no peer id

	if s[key] then
		_step(def, "same teammate again, not counted")

		return
	end

	s[key] = true

	-- M16 (privacy): no player name or peer id in the log.
	_count(def, "a teammate")
end

-- #24 (M20): anyone's medical stimm healing you fails The Canon Way (assist type "syringe_corruption",
-- src: settings/equipment/weapon_templates/pocketables/syringe_corruption_pocketable.lua:29). Other stimms do not heal.
local function _on_team_assist_canon(assisted_peer_id, assisted_local_player_id, assist_type)
	if assist_type ~= "syringe_corruption" or not _live() then
		return
	end

	local canon = _open("the_canon_way")
	local player_manager = Managers.player
	local me = _local_player()

	if canon and player_manager and me and player_manager:player(assisted_peer_id, assisted_local_player_id) == me then
		_fail(canon, "a medical stimm healed you")
	end
end

mod:hook_safe(CLASS.PlayerManager, "_show_team_assist_notification", function (self, assisting_peer_id, assisting_local_player_id, assisted_peer_id, assisted_local_player_id, assist_type)
	local ok, err = pcall(_on_team_assist, assisting_peer_id, assisting_local_player_id, assisted_peer_id, assisted_local_player_id, assist_type)

	if not ok then
		_hook_error("team assist", err, { "combat_medic" })
	end

	-- M22: own protected call, so an error in one goal never breaks the other.
	local ok_canon, err_canon = pcall(_on_team_assist_canon, assisted_peer_id, assisted_local_player_id, assist_type)

	if not ok_canon then
		_hook_error("team assist (canon)", err_canon, { "the_canon_way" })
	end
end)

-- #9: one material pile notification per pile. The host calls this directly, clients through
-- rpc_player_collected_materials (src: extension_systems/pickups/pickup_system.lua
-- register_material_collected / rpc_player_collected_materials). Collectible plasteel skips the
-- notification (optional_ignore_notification, src: managers/collectibles/collectibles_manager.lua).
local function _on_materials(peer_id, material_type, material_size)
	if not _live() then
		return
	end

	local def = _open("scavenger")
	local me = _local_player()

	if not def or not me then
		return
	end

	if peer_id ~= me:peer_id() or not T.materials[material_type] then
		return
	end

	-- M15: every notification is one pile (see T.scavenger_total); two piles in one frame both count.
	-- M16: a failed save keeps the pile in memory (pending) and tries again with the next pile; it no longer
	-- marks Scavenger broken for the run.
	local s = _state("scavenger")
	local total = mod.progress_of("scavenger") + 1 + (s.pending or 0)
	local saved, err = pcall(mod.set_progress, "scavenger", total)

	if not saved then
		s.pending = (s.pending or 0) + 1
		_log_error_once("scavenger save", err)

		return
	end

	s.pending = 0
	_step(def, "pile (" .. tostring(material_size) .. " " .. tostring(material_type) .. "), total " .. tostring(total) .. " / " .. tostring(T.scavenger_total))
end

-- M17: piles whose save failed are tried again at mission end and on exit, not only with the next pile.
local function _scavenger_retry()
	local s = run and run.s and run.s.scavenger

	if not s or (s.pending or 0) <= 0 then
		return
	end

	local total = mod.progress_of("scavenger") + s.pending
	local saved, err = pcall(mod.set_progress, "scavenger", total)

	if not saved then
		_log_error_once("scavenger save", err)

		return
	end

	s.pending = 0
	_log("scavenger: pending piles saved, total " .. tostring(total))
end

mod:hook_safe(CLASS.PickupSystem, "_show_collected_materials_notification", function (self, peer_id, material_type, material_size)
	local ok, err = pcall(_on_materials, peer_id, material_type, material_size)

	if not ok then
		_hook_error("materials", err, { "scavenger" })
	end
end)

-- #13: every teammate penance message is logged (peer, index, resolved id) for checking Nick's game log.
local function _unlock_late(def)
	-- The penance message came after the win (end screen): the mission is already won and valid.
	local is_new = mod.unlock(def.id)

	_log("achievement " .. def.id .. (is_new and " unlocked (after the win)" or " done again (already unlocked)"))
	_debug(_label(def) .. ": " .. (is_new and "UNLOCKED" or "done (already unlocked)"))
end

local function _on_ally_penance(manager, peer_id, local_player_id, achievement_index)
	local lookup = manager and manager._achievement_lookup
	local id = type(lookup) == "table" and lookup[achievement_index] or nil
	-- M16 (privacy): no peer id in the log.
	local line = "ally penance: a teammate, index " .. tostring(achievement_index) .. ", id " .. tostring(id)

	_log(line)
	_debug(line)

	if id ~= T.twins_penance then
		return
	end

	local def = BY_ID.kats_humble_challenge

	if not def then
		return
	end

	local why

	if not run or not run.active or not run.started then
		why = "no mission running"
	elseif run.closed then
		why = "mission already left"
	elseif not run.valid then
		why = "this run does not count (" .. tostring(run.invalid_reason) .. ")"
	elseif run.fail[def.id] then
		why = "failed: " .. run.fail[def.id]
	elseif run.broken[def.id] then
		why = "error earlier this mission"
	elseif run.ended and not run.won then
		why = "mission not won"
	end

	if why then
		_log("kats_humble_challenge: Twins penance seen, not counted: " .. why)
		_debug(_label(def) .. " Twins penance seen, not counted: " .. why)

		return
	end

	local first = not run.flag.kats_humble_challenge

	run.flag.kats_humble_challenge = true

	_step(def, "a teammate earned The Bell Tolls for Thee")

	if run.ended and first then
		_unlock_late(def)
	end
end

mod:hook_safe(CLASS.AchievementsManager, "rpc_ally_unlocked_achievement", function (self, channel_id, peer_id, local_player_id, achievement_index)
	local ok, err = pcall(_on_ally_penance, self, peer_id, local_player_id, achievement_index)

	if not ok then
		_hook_error("ally penance", err, { "kats_humble_challenge" })
	end
end)

-- #17: party list helpers. Returns a set of account id strings, or nil if the API is missing.
local function _party_ids()
	local party = Managers.party_immaterium

	if not party or type(party.other_members_account_ids) ~= "function" then
		return nil
	end

	local ok, list = pcall(party.other_members_account_ids, party)

	if not ok or type(list) ~= "table" then
		return nil
	end

	local set = {}

	for i = 1, #list do
		if list[i] ~= nil then
			set[tostring(list[i])] = true
		end
	end

	return set
end

-- M16 (privacy): the log shows how many accounts, never the account ids.
local function _set_text(set)
	if not set then
		return "unavailable"
	end

	local n = 0

	for _ in pairs(set) do
		n = n + 1
	end

	return tostring(n)
end

-- Human players in the mission other than you, for the log (M16: a count only, no account ids).
local function _humans_text()
	local player_manager = Managers.player
	local players = player_manager and player_manager:players()
	local me = _local_player()
	local list = {}

	for _, player in pairs(players or EMPTY) do
		local ok_human, human = pcall(player.is_human_controlled, player)

		if ok_human and human and player ~= me then
			list[#list + 1] = true
		end
	end

	return tostring(#list)
end

-- Is this revived player a stranger human? Returns ok, reason/account.
local function _stranger(player)
	if not player then
		return false, "no player for the revived unit"
	end

	if player == _local_player() then
		return false, "yourself"
	end

	local ok_human, human = pcall(player.is_human_controlled, player)

	if not ok_human or not human then
		return false, "bot"
	end

	local ok_account, account = pcall(player.account_id, player)

	if not ok_account or account == nil then
		return false, "account id unknown"
	end

	account = tostring(account)

	local live = _party_ids()

	if not run.party_start or not live then
		return false, "party list unavailable"
	end

	if run.party_start[account] or live[account] then
		return false, "in your party"
	end

	return true, account
end

local function _on_revive(interactor_unit, interaction_component, result)
	if result ~= "success" or not _live() or interactor_unit ~= run.unit then
		return
	end

	local def = _open("lone_survivor")

	if not def then
		return
	end

	local target_unit = interaction_component and interaction_component.target_unit
	local spawn_manager = Managers.state.player_unit_spawn
	local player = target_unit and spawn_manager and spawn_manager:owner(target_unit)
	local ok, info = _stranger(player)

	-- M16 (privacy): no account id in the log; party sizes only.
	_log("lone_survivor: your revive of a teammate, other humans " .. _humans_text()
		.. ", party at start " .. _set_text(run.party_start) .. ", party now " .. _set_text(_party_ids())
		.. ", counts: " .. (ok and "yes (waiting for them to stand up)" or ("no (" .. tostring(info) .. ")")))

	if not ok then
		_step(def, "revive not counted: " .. tostring(info))

		return
	end

	-- One real revive can call stop twice (input replay after a misprediction): skip a target that is
	-- already waiting or was confirmed in the last few seconds.
	for i = 1, #run.revives do
		if run.revives[i].unit == target_unit then
			return
		end
	end

	local confirmed_t = _state("lone_survivor")["confirmed:" .. tostring(target_unit)]

	if confirmed_t and clock - confirmed_t <= T.revive_confirm then
		return
	end

	local unit_data_extension = ScriptUnit.has_extension(target_unit, "unit_data_system")

	run.revives[#run.revives + 1] = {
		unit = target_unit,
		t = clock,
		c_state = unit_data_extension and unit_data_extension:read_component("character_state"),
	}
end

mod:hook_safe(CLASS.ReviveInteraction, "stop", function (self, world, interactor_unit, unit_data_component, t, result, interactor_is_server)
	local ok, err = pcall(_on_revive, interactor_unit, unit_data_component, result)

	if not ok then
		_hook_error("revive", err, { "lone_survivor" })
	end
end)

-- #20 primary signal + #10/#12 own pickups: the pickup interactions' stop with result "success" and you
-- as the interactor (src: interaction/interactions/*_interaction.lua; the interactor runs stop on the
-- local client too, and on a host for every player, hence the interactor check).
local function _iron_fail(interactor_unit, result, reason)
	if result ~= "success" or not _live() or interactor_unit ~= run.unit then
		return
	end

	_iron_log("pickup: " .. reason)

	local def = _open("iron_will")

	if def then
		_fail(def, reason)
	end
end

mod:hook_safe(CLASS.AmmunitionInteraction, "stop", function (self, world, interactor_unit, unit_data_component, t, result)
	local ok, err = pcall(_iron_fail, interactor_unit, result, "picked up ammo")

	if not ok then
		_hook_error("ammo pickup", err, { "iron_will" })
	end

	-- #24 (its own pcall, so an error here never touches #20). M26: the Veteran may pick up ammo.
	local canon_ok, canon_err = true, nil

	if _live() and run.archetype ~= "veteran" then
		canon_ok, canon_err = pcall(_canon_fail, interactor_unit, result, "picked up ammo")
	end

	if not canon_ok then
		_hook_error("ammo pickup (canon)", canon_err, { "the_canon_way" })
	end
end)

mod:hook_safe(CLASS.GrenadeInteraction, "stop", function (self, world, interactor_unit, unit_data_component, t, result)
	local ok, err = pcall(_iron_fail, interactor_unit, result, "picked up a grenade")

	if not ok then
		_hook_error("grenade pickup", err, { "iron_will" })
	end
end)

mod:hook_safe(CLASS.HealthStationInteraction, "stop", function (self, world, interactor_unit, unit_data_component, t, result)
	local ok, err = pcall(function ()
		-- M15: every result of your own station use is kept, so the backup sampler can tell a cancel.
		if run and interactor_unit ~= nil and interactor_unit == run.unit then
			run.station_stop = { result = result, t = clock }
		end

		_iron_fail(interactor_unit, result, "used a medicae station")
	end)

	if not ok then
		_hook_error("medicae station", err, { "iron_will" })
	end
end)

mod:hook_safe(CLASS.HealthInteraction, "stop", function (self, world, interactor_unit, unit_data_component, t, result)
	local ok, err = pcall(function ()
		if result == "success" and _live() and interactor_unit == run.unit then
			_iron_log("healed from a deployed medical crate (allowed)")
		end
	end)

	if not ok then
		_log_error_once("medical crate heal", err)
	end

	-- #24: a heal from a deployed medicae crate is not a medicae station (src: interaction_templates.lua:94 health,
	-- :113 health_station).
	local canon_ok, canon_err = pcall(_canon_fail, interactor_unit, result, "healed from a medicae crate")

	if not canon_ok then
		_hook_error("medical crate heal (canon)", canon_err, { "the_canon_way" })
	end
end)

-- M27 (Codex M25-1): every successful ammo interaction (pickups and deployed ammo crates) by anyone; host and clients
-- both run InteracteeExtension.stopped with the interactor (src: interactee_system.lua:41-48,
-- interactee_extension.lua:649-655). A Zealot with knives can take ammo at full gun ammo to refill knives
-- (src: zealot_talents.lua:214-223, ammunition_interaction.lua:105-120), so ammo totals alone miss it.
-- Only the Veteran may take ammo.
local function _canon_ammo_taken(extension, result, interactor_unit)
	if result ~= "success" or not _live() then
		return
	end

	local def = _open("the_canon_way")

	if not def or extension:interaction_type() ~= "ammunition" then
		return
	end

	local spawn = Managers.state and Managers.state.player_unit_spawn
	local player = interactor_unit and spawn and spawn:owner(interactor_unit)

	if not player then
		_fail(def, "ammo taken by an unknown player")

		return
	end

	local ok_class, class = pcall(player.archetype_name, player)

	if not ok_class or class ~= "veteran" then
		_fail(def, "a non-Veteran took ammo")
	end
end

-- M28 (Codex M27-3): Canon can only be won when this hook is in place.
T.canon_ammo_hook_ok = false

if CLASS.InteracteeExtension then
	local hook_ok, hook_err = pcall(mod.hook, mod, CLASS.InteracteeExtension, "stopped", function (func, self, result, interactor_unit, ...)
		local ok, err = pcall(_canon_ammo_taken, self, result, interactor_unit)

		if not ok then
			_hook_error("team ammo (canon)", err, { "the_canon_way" })
		end

		return func(self, result, interactor_unit, ...)
	end)

	T.canon_ammo_hook_ok = hook_ok and true or false

	if not hook_ok then
		_log_error_once("team ammo hook", hook_err)
	end
end

-- M18: remember every deployed medicae crate (host and clients) for The Canon Way's crate-heal check.
if CLASS.InteracteeExtension then
	local hook_ok, hook_err = pcall(mod.hook_safe, mod, CLASS.InteracteeExtension, "init", function (self, extension_init_context, unit, extension_init_data)
		local ok, err = pcall(function ()
			local context = type(extension_init_data) == "table" and extension_init_data.override_context

			if run and run.s and unit and type(context) == "table" and context.description == T.canon_crate_description then
				local s = _state("the_canon_way")

				s.crates = s.crates or {}
				s.crates[unit] = true
			end
		end)

		if not ok then
			_hook_error("medicae crate spawn (canon)", err, { "the_canon_way" })
		end
	end)

	if not hook_ok then
		_log_error_once("medicae crate spawn hook", hook_err)
	end
end

local function _on_pocketable_pickup(interactor_unit, interaction_component, result)
	if result ~= "success" or not _live() or interactor_unit ~= run.unit then
		return
	end

	-- The pickup unit is only marked for deletion inside stop (src: pickup_system.lua despawn_pickup ->
	-- mark_for_deletion), so it can still be read here; any read error just leaves the item unknown.
	local target_unit = interaction_component and interaction_component.target_unit
	local name_ok, pickup_name = pcall(function ()
		return target_unit and Unit.alive(target_unit) and Unit.get_data(target_unit, "pickup_type") or nil
	end)

	pickup_name = name_ok and pickup_name or nil

	local item = pickup_name

	local ok, inventory_item = pcall(function ()
		local Pickups = require("scripts/settings/pickup/pickups")
		local data = pickup_name and Pickups.by_name[pickup_name]

		return data and data.inventory_item
	end)

	if ok and type(inventory_item) == "string" then
		item = inventory_item
	end

	-- Any pocketable you picked up (#20 backup check, even when the item could not be read).
	run.pick_any_t = clock

	-- Unknown item: no own-pickup stamp (fail safe for #10 / #12; the interaction backup still works).
	if item then
		run.own_pick = { item = item, t = clock }
		run.pick_unknown_t = nil
	else
		run.pick_unknown_t = clock -- M22: #24 slot check may match it once
	end

	_log("pocketable pickup: " .. tostring(pickup_name) .. " -> " .. tostring(item))

	if _iron_banned_item(item) or _iron_banned_item(pickup_name) then
		_iron_fail(interactor_unit, result, "picked up " .. _tail(item))

		-- #24: same banned list (stimms, medical crate, ammo crate).
		local canon_ok, canon_err = pcall(_canon_fail, interactor_unit, result, "picked up " .. _tail(item))

		if not canon_ok then
			_hook_error("pocketable pickup (canon)", canon_err, { "the_canon_way" })
		end
	end
end

mod:hook_safe(CLASS.PocketableInteraction, "stop", function (self, world, interactor_unit, interaction_context, t, result)
	local ok, err = pcall(_on_pocketable_pickup, interactor_unit, interaction_context, result)

	if not ok then
		_hook_error("pocketable pickup", err, { "every_word", "collector", "iron_will" })
	end
end)

-- ---------------------------------------------------------------------------------------------------
-- Kill pipeline (plan 1.7; GM l.1269-1548). Every player's kill reports are matched, so a teammate's
-- report cannot be paired with our death by mistake; only the local player's kills are credited.
-- The local weapon is copied into the report when it arrives (matching can finish up to 1.5 s later).
-- ---------------------------------------------------------------------------------------------------
local function _on_kill(k)
	if not _is_minion(k.breed) then
		return
	end

	k.tags = k.breed.tags or EMPTY

	for i = 1, #A do
		local def = A[i]

		-- M15: a kill whose enemy is uncertain (k.ambig) never counts for a goal that needs the exact enemy.
		if def.kill and not run.broken[def.id] and not (k.ambig and def.victim) then
			local ok, counted, note = pcall(def.kill, k)

			if not ok then
				_broken(def, "kill", counted)
			elseif counted then
				_count(def, _debug_on() and (note or (tostring(k.template) .. ", " .. tostring(k.profile))) or nil)
			end
		end
	end
end

-- Weapon at report time (local player only).
local function _snapshot(entry)
	local inventory = run.c_inv
	local weapon_action = run.c_wa

	entry.wielded = inventory and inventory.wielded_slot
	entry.primary = inventory and inventory.slot_primary
	entry.secondary = inventory and inventory.slot_secondary
	-- M17: protected read (same getter as the wield sampler); a failed read leaves the template unknown.
	local template_ok, template = false, nil

	if weapon_action then
		template_ok, template = pcall(_read_template, weapon_action)
	end

	entry.template = template_ok and template or nil

	-- M15: the weapon before a recent swap. A swap the sampler has not seen yet (it happened this frame) uses
	-- the last sampled slot.
	if run.wield_cur ~= nil and entry.wielded ~= run.wield_cur then
		entry.prev_wielded, entry.prev_template = run.wield_cur, run.wield_tpl
	elseif run.wield_change_t and clock - run.wield_change_t <= T.swap_grace then
		entry.prev_wielded, entry.prev_template = run.wield_prev, run.wield_prev_tpl
	else
		entry.prev_wielded, entry.prev_template = nil, nil
	end
end

-- M15: what the achievements can learn from an enemy (minion, elite, special and which special). Two deaths
-- with the same key give every achievement the same result, so swapping them cannot change a credit.
local function _victim_key(breed)
	if not _is_minion(breed) then
		return "?"
	end

	local tags = breed.tags or EMPTY
	local key = tags.elite == true and "e" or "-"

	if tags.special == true then
		local kind, name = _special_type(breed)

		key = key .. "s:" .. tostring(kind or name)
	end

	return key
end

-- Could this report have killed this death? (profile, time window, direction; GM l.1269-1290)
local function _fits(report, death)
	if not report.profile or death.profile ~= report.profile or math.abs(death.t - report.t) > T.match_window then
		return false, 0
	end

	return _direction_ok(death, report)
end

-- #23: your own hits on a boss (breed.is_boss, src: settings/breed/breeds/*/*_breed.lua). damage is the report's
-- damage_dealt (src: utilities/attack/attack.lua:396). Only add_attack_result is hooked, and the client RPC forwards
-- to it (src: managers/attack_report/attack_report_manager.lua:147-158), so each report counts once.
local function _boss_number(damage)
	return type(damage) == "number" and damage > 0 and damage == damage and damage ~= math.huge
end

local function _boss_add(def, s, amount)
	local before = s.damage or 0
	local total = before + amount

	-- Exact sum kept in the run scratch; the counter (read by the instant check and the results) is whole points.
	s.damage = total
	run.n.cleanser_of_chaos = math.floor(total)

	if math.floor(total / T.boss_damage_step) > math.floor(before / T.boss_damage_step) then
		local text = string.format("%d / %d boss damage", math.floor(total), T.boss_damage_target)

		_log("cleanser_of_chaos: " .. text)
		_step(def, text)
	end
end

-- M29 (Nick): #23 is the same boss damage number as Gameplay Medals' scoreboard (Titan Breaker, GM l.1694-1721,
-- 2532-2543): bosses are monster / captain enemies; every hit counts in full, the killing blow counts only the health
-- left (max health minus all damage the boss took from everyone); a mutator daemonhost counts only once released.
local BOSS_MUTATOR_DH = "chaos_mutator_daemonhost"

local function _boss_breed(breed)
	local tags = breed and breed.tags

	return tags and (tags.monster or tags.captain or tags.cultist_captain) and true or false
end

local function _boss_max(unit)
	local ok, value = pcall(function ()
		local health = ScriptUnit.has_extension(unit, "health_system")

		return health and health:max_health() or nil
	end)

	return ok and type(value) == "number" and value > 0 and value or nil
end

local function _boss_store()
	local s = _state("cleanser_of_chaos")

	s.sum = s.sum or {}
	s.max = s.max or {}
	s.dh = s.dh or {}
	s.dead = s.dead or {}

	return s
end

-- Any hit on a living boss (anyone's): adds to that boss's damage taken; your own adds to the count.
local function _boss_damage(attacked_unit, attacking_unit, damage)
	if not _boss_number(damage) or not _live() then
		return
	end

	local def = _open("cleanser_of_chaos")

	if not def or run.popped.cleanser_of_chaos then
		return
	end

	local s = _boss_store()

	-- A mutator daemonhost is released once it attacks someone (GM l.2335-2341).
	if attacking_unit ~= nil then
		local attacker = _breed(attacking_unit)

		if attacker and attacker.name == BOSS_MUTATOR_DH then
			s.dh[attacking_unit] = true
		end
	end

	local breed = _breed(attacked_unit)

	if not _boss_breed(breed) then
		return
	end

	if s.max[attacked_unit] == nil then
		s.max[attacked_unit] = _boss_max(attacked_unit) or false
	end

	s.sum[attacked_unit] = (s.sum[attacked_unit] or 0) + damage

	if attacking_unit ~= nil and attacking_unit == run.unit and (breed.name ~= BOSS_MUTATOR_DH or s.dh[attacked_unit]) then
		_boss_add(def, s, damage)
	end
end

-- Your killing blow on a boss: counts only the health it had left (a 60,000 hit with 50,000 left counts 50,000).
local function _boss_kill(unit, breed, damage)
	if not unit or not _boss_number(damage) or not _live() then
		return
	end

	local def = _open("cleanser_of_chaos")

	if not def or run.popped.cleanser_of_chaos then
		return
	end

	breed = breed or _breed(unit)

	if not _boss_breed(breed) then
		return
	end

	local s = _boss_store()

	-- M30 (Codex): one killing blow per boss; a repeated report for the same death must not count again.
	if s.dead[unit] then
		return
	end

	s.dead[unit] = true

	local full = s.max[unit] or _boss_max(unit)
	local credit = damage

	if full and full > 0 then
		credit = math.min(damage, math.max(full - (s.sum[unit] or 0), 0))
	end

	local released = breed.name ~= BOSS_MUTATOR_DH or s.dh[unit]

	s.sum[unit], s.max[unit], s.dh[unit] = nil, nil, nil

	if released and credit > 0 then
		_boss_add(def, s, credit)
	end
end

local function _boss_guard(fn, ...)
	local ok, err = pcall(fn, ...)

	if not ok then
		_log_error_once("boss damage", err)

		if BY_ID.cleanser_of_chaos then
			_broken(BY_ID.cleanser_of_chaos, "boss damage", err)
		end
	end
end

-- M15: two waiting reports that would credit the same thing (both other players', or both ours with the same
-- weapon reading), so which of them takes a death changes nothing.
local function _same_credit(a, b)
	if a.is_local ~= b.is_local then
		return false
	end

	if not a.is_local then
		return true
	end

	return a.atype == b.atype and a.wielded == b.wielded and a.template == b.template
		and a.prev_wielded == b.prev_wielded and a.prev_template == b.prev_template
end

local function _credit_report(report, death, ambig, boss_sure)
	-- Like GM _fill_kill l.1247-1266, only what the achievements use.
	K.ambig = ambig and true or false -- M15: the enemy of this pairing is uncertain (see _match)
	K.breed = death.breed
	K.atype = report.atype
	K.wielded = report.wielded
	K.primary = report.primary
	K.secondary = report.secondary
	K.template = report.template
	K.prev_wielded = report.prev_wielded
	K.prev_template = report.prev_template
	K.profile = report.profile
	K.t = report.t

	-- M24/M27: #23 killing blow paired online; only a pairing that is sure for damage counts (Codex M24-2: the kind
	-- key mixes bosses with trash, and same-weapon reports can differ in damage).
	-- M29: the paired killing blow counts like Medals' scoreboard (health left only).
	-- M30 (Codex): boss_sure was computed but ignored; an unsure pairing no longer counts for #23.
	if boss_sure then
		_boss_guard(_boss_kill, death.unit, death.breed, report.damage)
	end

	if K.ambig and _debug_on() then
		_debug("kill pairing uncertain (" .. tostring(report.profile) .. "): elite / special goals skip it")
	end

	_on_kill(K)
end

-- M16: flush = pair everything still waiting now (mission end).
local function _match(flush)
	-- GM l.1269-1332.
	local t = clock

	for i = #reports, 1, -1 do
		local report = reports[i]
		-- M16 (deferred pairing): a report is paired only once it is match_window old, so every death that can
		-- fit it has arrived, and only with a death that is match_window old too, so every other report that
		-- can fit that death has arrived. The ambiguity guard below then sees all competitors in any arrival
		-- order, and a named report (unit path) removes its own death from the queue before any guess can use it.
		local ready = flush or t - report.t >= T.match_window
		local best_index, best_score = nil, -math.huge
		local first_key, mixed = nil, false
		local fit_count = 0 -- M27: deaths fitting this report (for #23)

		for j = 1, #deaths do
			local death = deaths[j]
			local ok, dot = _fits(report, death)

			if ok and ready then
				fit_count = fit_count + 1

				-- M15: another fitting death of a different kind makes the enemy uncertain.
				if first_key == nil then
					first_key = death.key
				elseif death.key ~= first_key then
					mixed = true
				end

				local score = dot
				local dist = _distance(report.hx, report.hy, report.hz, death.ux, death.uy, death.uz)

				if dist then
					score = score - T.match_dist_weight * math.min(dist, T.match_dist_cap)
				end

				if score > best_score then
					best_index, best_score = j, score
				end
			end
		end

		if best_index and not flush and t - deaths[best_index].t < T.match_window then
			-- M16: the chosen death is too new; another report may still arrive for it. Wait (at most
			-- match_window more, since a fitting death is at most match_window newer than the report).
			-- M17: keep the doubt while waiting; the other fitting death may expire before this pair forms.
			if mixed then
				report.amb = true
			end
		elseif best_index then
			-- M15 (GM M9/M10 guard): ambiguous when another death of a different kind also fitted this report,
			-- when another waiting report that would credit something else also fits this death (reversed
			-- arrival: that report may own it), or when either side was left over from an earlier ambiguous
			-- pairing (amb mark).
			local chosen = deaths[best_index]
			-- M17: a flush (mission end or exit) cannot wait, so a pair whose report or death is still younger than
			-- match_window may be missing a competitor that has not arrived yet: treat it as uncertain.
			local immature = flush and (t - report.t < T.match_window or t - chosen.t < T.match_window)
			local ambig = mixed or immature or report.amb == true or chosen.amb == true
			-- M27 (#23): exactly one fitting death and no other waiting report that fits it (any report).
			local boss_sure = not ambig and fit_count == 1

			if boss_sure then
				for r = 1, #reports do
					if r ~= i and _fits(reports[r], chosen) then
						boss_sure = false

						break
					end
				end
			end

			if not ambig then
				for r = 1, #reports do
					local other = reports[r]

					if r ~= i and _fits(other, chosen) and not _same_credit(other, report) then
						ambig = true

						break
					end
				end
			end

			-- M15 (GM M10): carry the doubt to the rest of the group, so the next pair formed from it is ambiguous too.
			if ambig then
				for j = 1, #deaths do
					if j ~= best_index and _fits(report, deaths[j]) then
						deaths[j].amb = true
					end
				end

				for r = 1, #reports do
					if r ~= i and _fits(reports[r], chosen) then
						reports[r].amb = true
					end
				end
			end

			local death = table.remove(deaths, best_index)

			table.remove(reports, i)

			if not credited[death.unit] then
				credited[death.unit] = t

				if report.is_local then
					_credit_report(report, death, ambig, boss_sure)
				else
					-- M15: only a guess used this death; a later local report naming the unit still counts.
					pair_only[death.unit] = true
				end
			end

			_release(report)
			_release(death)
		elseif ready then
			-- Never matched (e.g. a prop): not counted (undercount, safe direction).
			table.remove(reports, i)
			_release(report)
		end
	end

	-- M16: a death is kept 2 x match_window: a report up to match_window newer may wait up to match_window
	-- more for it (see above).
	for j = #deaths, 1, -1 do
		if t - deaths[j].t > 2 * T.match_window then
			_release(table.remove(deaths, j))
		end
	end
end

local function _on_attack_result(damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, attack_result, attack_type, damage)
	-- M16: the hook works this mission (Guns Only needs this proof; any report counts, before every filter).
	if run and not run.closed and not run.report_hook_seen then
		run.report_hook_seen = true
	end

	-- #23 (own pcall: an error here marks only #23 broken, never the kill goals).
	if attacked_unit and run and attack_result ~= DIED then
		-- M29: every hit on a boss (anyone's) for the health-left sum, like Medals.
		_boss_guard(_boss_damage, attacked_unit, attacking_unit, damage)
	elseif attacked_unit and run and run.unit ~= nil and attacking_unit == run.unit then
		-- Your killing blow naming the boss.
		_boss_guard(_boss_kill, attacked_unit, nil, damage)
	end

	if attack_result ~= DIED or not attacking_unit or not run or not run.active or run.ended or run.closed or not mod:is_enabled() then
		return
	end

	local is_local = run.unit ~= nil and attacking_unit == run.unit

	if attacked_unit then
		-- Unit path (host/solo, or an online death with an animation): GM l.1384-1429.
		-- M15: a local report naming the unit is reserved first: it still counts when only another player's
		-- guessed pairing used this death (pair_only), and its raw check (#15) runs even when the kill was
		-- already handled.
		local handled = credited[attacked_unit] ~= nil and not (is_local and pair_only[attacked_unit])

		if handled and not is_local then
			return
		end

		local breed = _breed(attacked_unit)

		if not _is_minion(breed) then
			return
		end

		if not is_local and not _is_player_unit(attacking_unit) then
			return
		end

		if is_local then
			for i = 1, #A do
				local def = A[i]

				if def.report and not run.broken[def.id] then
					local ok, err = pcall(def.report, attack_type)

					if not ok then
						_broken(def, "report", err)
					end
				end
			end
		end

		if handled then
			return
		end

		pair_only[attacked_unit] = nil
		credited[attacked_unit] = clock

		for j = #deaths, 1, -1 do
			if deaths[j].unit == attacked_unit then
				_release(table.remove(deaths, j))
			end
		end

		if not is_local then
			return
		end

		_snapshot(K)

		K.ambig = false
		K.breed = breed
		K.atype = attack_type
		K.profile = damage_profile and damage_profile.name
		K.t = clock

		_on_kill(K)

		return
	end

	-- Online path: no unit in the report; pair it with the server's death message (GM l.1431-1449).
	if not is_local and not _is_player_unit(attacking_unit) then
		return
	end

	if is_local then
		-- Raw report check (#15), before matching: an unmatched melee kill still fails it (plan 1.10 rule 5).
		for i = 1, #A do
			local def = A[i]

			if def.report and not run.broken[def.id] then
				local ok, err = pcall(def.report, attack_type)

				if not ok then
					_broken(def, "report", err)
				end
			end
		end
	end

	local x, y, z = _direction(attack_direction)
	local report = _acquire()

	report.is_local = is_local
	report.profile = damage_profile and damage_profile.name
	report.x, report.y, report.z = x, y, z
	report.t = clock
	report.atype = attack_type
	report.hx, report.hy, report.hz = _xyz(hit_world_position)
	report.amb = false -- M15: pooled tables are reused, so the mark is reset here
	report.damage = damage -- M24: #23 killing blow, counted when paired with a boss death

	if is_local then
		_snapshot(report)
	else
		report.wielded, report.primary, report.secondary, report.template = nil, nil, nil, nil
		report.prev_wielded, report.prev_template = nil, nil
	end

	reports[#reports + 1] = report

	_match()
end

local function _on_minion_dead(unit, attack_direction, damage_profile_name)
	-- GM l.1505-1532.
	if not unit or not run or not run.active or run.ended or run.closed or not mod:is_enabled() or credited[unit] then
		return
	end

	for j = 1, #deaths do
		if deaths[j].unit == unit then
			return
		end
	end

	local x, y, z = _direction(attack_direction)
	local death = _acquire()

	death.unit = unit
	death.profile = damage_profile_name
	death.x, death.y, death.z = x, y, z
	death.t = clock
	death.breed = _breed(unit)
	death.key = _victim_key(death.breed) -- M15
	death.amb = false -- M15: pooled tables are reused, so the mark is reset here
	death.ux, death.uy, death.uz = _unit_xyz(unit)

	deaths[#deaths + 1] = death

	_match()
end

-- GM l.1534-1540.
mod:hook_safe(CLASS.AttackReportManager, "add_attack_result", function (self, damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, hit_weakspot, damage, attack_result, attack_type, damage_efficiency, is_critical_strike)
	local ok, err = pcall(_on_attack_result, damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, attack_result, attack_type, damage)

	if not ok then
		_log_error_once("kill report", err)

		-- Fail safe: a report we could not read may have been a melee kill (#15) or a counted kill.
		if run then
			for i = 1, #A do
				if A[i].report then
					_broken(A[i], "kill report", err)
				end
			end
		end
	end
end)

-- #21: a Daemonhost that died to a kill volume or off the navmesh. set_dead runs on the host directly and on
-- clients from rpc_minion_set_dead (src: managers/minion/minion_death_manager.lua:161, 259-266; utilities/
-- minion_death.lua:29-35); the breed is still readable there (set_dead itself reads it, :163-164). Each unit is
-- judged once. Checked before the kill pipeline's own early return for units already credited.
local function _on_atoma(unit, damage_profile_name)
	if not unit or not T.fall_profiles[damage_profile_name or ""] or not _live() or run.atoma_seen[unit] then
		return
	end

	run.atoma_seen[unit] = true

	local breed = _breed(unit)
	local name = breed and breed.name

	if not T.daemonhost_breeds[name or ""] then
		return
	end

	local def = _open("this_is_atoma")

	if not def then
		return
	end

	run.flag.this_is_atoma = true

	_log("this_is_atoma: a Daemonhost fell to its death (" .. tostring(name) .. ", " .. tostring(damage_profile_name) .. ")")
	_step(def, "a Daemonhost fell off the map")
end

-- GM l.1542-1548.
mod:hook_safe(CLASS.MinionDeathManager, "set_dead", function (self, unit, attack_direction, hit_zone_name, damage_profile_name)
	local atoma_ok, atoma_err = pcall(_on_atoma, unit, damage_profile_name)

	if not atoma_ok then
		_log_error_once("death (atoma)", atoma_err)

		if run and BY_ID.this_is_atoma then
			_broken(BY_ID.this_is_atoma, "death", atoma_err)
		end
	end

	local ok, err = pcall(_on_minion_dead, unit, attack_direction, damage_profile_name)

	if not ok then
		_log_error_once("death", err)
	end
end)

-- Roster hooks (#22, #24, #25): see _on_human_added / _on_human_removed.
mod:hook_safe(CLASS.PlayerManager, "add_human_player", function (self)
	local ok, err = pcall(_on_human_added)

	if not ok then
		_hook_error("roster join", err, ROSTER_IDS)
	end
end)

mod:hook_safe(CLASS.PlayerManager, "_remove_human_player", function (self)
	local ok, err = pcall(_on_human_removed)

	if not ok then
		_hook_error("roster leave", err, ROSTER_IDS)
	end
end)

-- ---------------------------------------------------------------------------------------------------
-- Better Pair logger (no achievement). Only on the Twins mission (circumstance player_journey_010, src:
-- settings/circumstance/templates/player_journey_circumstance_template.lua:215), writes the level's networked
-- flow traffic to the game log so one logged Twins run shows which flow state means "hard mode on". Client
-- RPCs only (the host and solo play do not receive them). Identical lines within T.flow_log_dedupe s are
-- skipped; at most T.flow_log_max lines per mission. Nothing here names a player.
-- ---------------------------------------------------------------------------------------------------
local function _flow_on()
	if not run or not run.active or not mod:is_enabled() or run.flow_lines >= T.flow_log_max then
		return false
	end

	if run.flow_on == nil then
		local ok, name = pcall(function ()
			local circumstance_manager = Managers.state.circumstance

			return circumstance_manager and circumstance_manager:circumstance_name()
		end)

		if not ok or type(name) ~= "string" then
			return false -- not readable yet: decided at a later call
		end

		run.flow_on = name == T.twins_circumstance

		if run.flow_on then
			_log("flow logger on (" .. name .. ")")
		end
	end

	return run.flow_on
end

local function _flow_log(text)
	if run.flow_lines >= T.flow_log_max then
		return
	end

	local last = run.flow_last[text]

	if last and clock - last < T.flow_log_dedupe then
		return
	end

	run.flow_last[text] = clock
	run.flow_lines = run.flow_lines + 1

	local ok, t = pcall(function ()
		local time_manager = Managers.time

		return time_manager and time_manager:has_timer("gameplay") and time_manager:time("gameplay") or nil
	end)

	local stamp = ok and type(t) == "number" and string.format("%.1f", t) or "?"

	_log("flow " .. stamp .. " s: " .. text)

	if run.flow_lines >= T.flow_log_max then
		_log("flow logger: " .. tostring(T.flow_log_max) .. " lines reached, no more this mission")
	end
end

-- src: managers/networked_flow_state/networked_flow_state_manager.lua:338-358 (client_flow_state_changed: the
-- unit from the unit spawner, the state name from _object_states[unit].lookup[flow_state_id]).
local function _on_flow_state(manager, kind, unit_id, flow_state_id, new_state, only_set, is_game_object)
	if not _flow_on() then
		return
	end

	local found, state_name = pcall(function ()
		local unit = Managers.state.unit_spawner:unit(unit_id, not is_game_object)
		local unit_states = unit and manager._object_states and manager._object_states[unit]

		return unit_states and unit_states.lookup and unit_states.lookup[flow_state_id]
	end)

	_flow_log(kind .. " state: unit " .. tostring(unit_id) .. (is_game_object and "" or " (level unit)")
		.. ", id " .. tostring(flow_state_id) .. " = " .. (found and state_name ~= nil and tostring(state_name) or "?")
		.. ", value " .. tostring(new_state) .. (only_set and " (set only)" or ""))
end

mod:hook_safe(CLASS.NetworkedFlowStateManager, "rpc_flow_state_bool_changed", function (self, channel_id, unit_id, flow_state_id, new_state, only_set, is_game_object)
	local ok, err = pcall(_on_flow_state, self, "bool", unit_id, flow_state_id, new_state, only_set, is_game_object)

	if not ok then
		_log_error_once("flow logger", err)
	end
end)

mod:hook_safe(CLASS.NetworkedFlowStateManager, "rpc_flow_state_number_changed", function (self, channel_id, unit_id, flow_state_id, new_state, only_set, is_game_object)
	local ok, err = pcall(_on_flow_state, self, "number", unit_id, flow_state_id, new_state, only_set, is_game_object)

	if not ok then
		_log_error_once("flow logger", err)
	end
end)

-- src: networked_flow_state_manager.lua:123-129 (_story_lookup[level_id] = { level, node_id }).
mod:hook_safe(CLASS.NetworkedFlowStateManager, "rpc_flow_state_story_played", function (self, channel_id, level_id, start_time)
	local ok, err = pcall(function ()
		if not _flow_on() then
			return
		end

		local story = self._story_lookup and self._story_lookup[level_id]

		_flow_log("story played: level id " .. tostring(level_id) .. ", node " .. tostring(story and story.node_id) .. ", start " .. tostring(start_time))
	end)

	if not ok then
		_log_error_once("flow logger", err)
	end
end)

-- src: managers/terror_event/terror_event_manager.lua:635-640 (name from _flow_events_network_lookup).
mod:hook_safe(CLASS.TerrorEventManager, "rpc_terror_event_trigger_level_flow", function (self, channel_id, level_id, flow_event_id)
	local ok, err = pcall(function ()
		if not _flow_on() then
			return
		end

		local lookup = self._flow_events_network_lookup
		local name = lookup and lookup[flow_event_id]

		_flow_log("terror level flow: " .. tostring(name or "?") .. " (id " .. tostring(flow_event_id) .. ")")
	end)

	if not ok then
		_log_error_once("flow logger", err)
	end
end)

-- src: extension_systems/fx/fx_system.lua:624-629 (name from NetworkLookup.flow_events).
mod:hook_safe(CLASS.FxSystem, "rpc_trigger_flow_event", function (self, channel_id, unit_id, event_id)
	local ok, err = pcall(function ()
		if not _flow_on() then
			return
		end

		local network_lookup = rawget(_G, "NetworkLookup")
		local events = network_lookup and network_lookup.flow_events
		local name = events and events[event_id]

		_flow_log("unit flow event: unit " .. tostring(unit_id) .. ", " .. tostring(name or "?") .. " (id " .. tostring(event_id) .. ")")
	end)

	if not ok then
		_log_error_once("flow logger", err)
	end
end)

-- ---------------------------------------------------------------------------------------------------
-- Start of the run: mode, from-start check, mission settings locked once (plan 1.4).
-- ---------------------------------------------------------------------------------------------------
local function _decide_active()
	-- GM l.2545-2557.
	local state_managers = Managers.state
	local game_mode_manager = state_managers and state_managers.game_mode

	if not game_mode_manager then
		return
	end

	local ok, name = pcall(game_mode_manager.game_mode_name, game_mode_manager)

	run.mode = ok and type(name) == "string" and name or "unknown"
	run.active = not T.inactive_modes[run.mode]

	if run.active and run.mode == "unknown" then
		run.invalid_reason = run.invalid_reason or "game mode unknown"
	elseif run.active and not T.counted_modes[run.mode] then
		run.invalid_reason = run.invalid_reason or ("game mode " .. run.mode .. " does not count")
	end
end

local function _mission_key()
	-- GM l.2082-2090.
	local ok, name = pcall(function ()
		local mission_manager = Managers.state.mission

		return mission_manager and mission_manager:mission_name()
	end)

	return ok and type(name) == "string" and name or nil
end

-- Reads one number from the difficulty manager; nil if the method is missing or fails.
local function _difficulty_number(difficulty, method)
	local fn = difficulty[method]

	if type(fn) ~= "function" then
		return nil
	end

	local ok, value = pcall(fn, difficulty)

	return ok and tonumber(value) or nil
end

local function _read_mission_settings(player)
	local state_managers = Managers.state
	local difficulty = state_managers and state_managers.difficulty

	if difficulty then
		-- Initial values: circumstances can change challenge later (plan 1.4). Fallback: the current value,
		-- read at the first alive frame. UNVERIFIED method names (from the research, not run yet).
		run.challenge = _difficulty_number(difficulty, "get_initial_challenge") or _difficulty_number(difficulty, "get_challenge")
		run.resistance = _difficulty_number(difficulty, "get_initial_resistance") or _difficulty_number(difficulty, "get_resistance")

		if type(difficulty.get_danger_settings) == "function" then
			local ok, danger = pcall(difficulty.get_danger_settings, difficulty)

			if ok and type(danger) == "table" then
				run.is_auric = danger.is_auric == true
			end
		end

		-- GM _havoc_rank l.2050-2059, but an error means "unknown" (run invalid), not "not Havoc".
		if type(difficulty.get_parsed_havoc_data) == "function" then
			local ok, data = pcall(difficulty.get_parsed_havoc_data, difficulty)

			if ok then
				run.havoc_rank = type(data) == "table" and tonumber(data.havoc_rank) or 0
			end
		end
	end

	run.map = _mission_key()

	-- #13: Managers.state.circumstance:circumstance_name() (src: managers/circumstance/circumstance_manager.lua).
	local circumstance_ok, circumstance = pcall(function ()
		local circumstance_manager = Managers.state.circumstance

		return circumstance_manager and circumstance_manager:circumstance_name()
	end)

	run.circumstance = circumstance_ok and type(circumstance) == "string" and circumstance or nil

	local ok, archetype = pcall(player.archetype_name, player)

	run.archetype = ok and type(archetype) == "string" and archetype or nil

	local inventory = run.c_inv

	run.start_primary = inventory and inventory.slot_primary
	run.start_secondary = inventory and inventory.slot_secondary
end

local function _start(player)
	run.started = true

	-- Late join: gameplay clock at the first alive frame (GM l.1629-1637). No clock = late join (fail safe).
	-- M15: the clock the first frame it could be read in this mission is used when known. A client's gameplay
	-- clock starts at the server's mission time when it joins (src: adaptive_clock_handler_client.lua
	-- rpc_sync_clock), so a late joiner still reads a high value, while a player loaded from the start whose
	-- unit spawns late (long intro, slow spawn) is no longer counted as a late join.
	local time_manager = Managers.time
	local alive_t

	if time_manager and time_manager:has_timer("gameplay") then
		alive_t = time_manager:time("gameplay")
	end

	local gameplay_t = run.first_gameplay_t

	if type(gameplay_t) ~= "number" then
		gameplay_t = alive_t
	end

	run.gameplay_t = gameplay_t
	run.late_join = type(gameplay_t) ~= "number" or gameplay_t > T.late_join_seconds

	local ok, err = pcall(_read_mission_settings, player)

	if not ok then
		run.invalid_reason = run.invalid_reason or ("start read error: " .. tostring(err))
	end

	if not run.invalid_reason then
		if run.late_join then
			run.invalid_reason = "late join"
		elseif not run.challenge then
			run.invalid_reason = "difficulty unknown"
		elseif not run.havoc_rank then
			run.invalid_reason = "Havoc rank unknown"
		elseif not run.map then
			run.invalid_reason = "map unknown"
		end
	end

	run.valid = run.invalid_reason == nil

	local summary = "run start: map " .. tostring(run.map) .. ", mode " .. tostring(run.mode)
		.. ", challenge " .. tostring(run.challenge) .. " / resistance " .. tostring(run.resistance)
		.. ", Auric " .. (run.is_auric == nil and "?" or _yn(run.is_auric))
		.. ", Havoc " .. tostring(run.havoc_rank)
		.. ", class " .. tostring(run.archetype)
		.. ", circumstance " .. tostring(run.circumstance)
		.. ", time " .. (type(gameplay_t) == "number" and tostring(math.floor(gameplay_t)) or "?") .. " s"
		.. " (alive at " .. (type(alive_t) == "number" and tostring(math.floor(alive_t)) or "?") .. " s)"
		.. ", late join " .. _yn(run.late_join)
		.. (run.valid and ", VALID" or (", NOT VALID (" .. tostring(run.invalid_reason) .. ")"))

	_log(summary)

	-- #17 raw data for checking the party rule in Nick's game log (teammates may still be loading).
	-- pcall: an error here must not make the whole run invalid.
	local party_ok, party_line = pcall(function ()
		return "lone_survivor at start: other humans " .. _humans_text() .. ", party at mission enter "
			.. _set_text(run.party_start) .. ", party now " .. _set_text(_party_ids())
	end)

	if not party_ok then
		party_line = "lone_survivor at start: party read error: " .. tostring(party_line)
	end

	_log(party_line)

	if _debug_on() then
		_debug(summary)
		_debug("melee " .. _tail(run.start_primary) .. " = " .. _display_name(run.start_primary)
			.. ", ranged " .. _tail(run.start_secondary) .. " = " .. _display_name(run.start_secondary))
		_debug(party_line)
	end

	if not run.valid then
		return
	end

	for i = 1, #A do
		local def = A[i]
		local reason = def.needs and _threat_reason(def.needs)

		if reason then
			_fail(def, reason)
		elseif def.start then
			local start_ok, start_err = pcall(def.start)

			if not start_ok then
				_broken(def, "start", start_err)
			end
		end
	end
end

-- Local unit (re)bind: new mission or respawn. Components only; never resets counters or the
-- late-join verdict (plan 1.4; GM l.1587-1638 resets streaks, we must not).
-- Reads one component; nil if it is missing or the read fails (only its achievements lose data).
local function _component(unit_data_extension, name)
	local ok, component = pcall(unit_data_extension.read_component, unit_data_extension, name)

	return ok and component or nil
end

-- M15: reads the components (also called again by tracker.update while some were missing after a bind).
-- M16: every read is protected on its own, a component already read is kept, and the retry continues while
-- ANY of them is still missing (for T.bind_retry s after the bind).
local function _has_extension(unit, name)
	local ok, extension = pcall(ScriptUnit.has_extension, unit, name)

	return ok and extension or nil
end

local function _read_components(unit)
	local unit_data_extension = _has_extension(unit, "unit_data_system")

	if unit_data_extension then
		-- GM l.1614-1621.
		run.c_inv = run.c_inv or _component(unit_data_extension, "inventory")
		run.c_wa = run.c_wa or _component(unit_data_extension, "weapon_action")
		-- Batch 2/3 (GM reads the first four the same way; the last three are named in
		-- src: extension_systems/unit_data/player_unit_data_component_config.lua).
		run.c_state = run.c_state or _component(unit_data_extension, "character_state")
		run.c_int = run.c_int or _component(unit_data_extension, "interacting_character_state")
		run.c_sec = run.c_sec or _component(unit_data_extension, "slot_secondary")
		run.c_ia = run.c_ia or _component(unit_data_extension, "interaction")
		run.c_gren = run.c_gren or _component(unit_data_extension, "grenade_ability")
		run.c_abil = run.c_abil or _component(unit_data_extension, "equipped_abilities")
		run.c_sprint = run.c_sprint or _component(unit_data_extension, "sprint_character_state")
		run.c_alt = run.c_alt or _component(unit_data_extension, "alternate_fire")
	end

	run.tough_ext = run.tough_ext or _has_extension(unit, "toughness_system")
	run.bind_retry = run.c_inv == nil or run.c_wa == nil or run.c_state == nil or run.c_int == nil
		or run.c_sec == nil or run.c_ia == nil or run.c_gren == nil or run.c_abil == nil or run.tough_ext == nil
		or run.c_sprint == nil or run.c_alt == nil
end

local function _bind(unit)
	run.unit = unit
	run.c_inv = nil
	run.c_wa = nil
	run.c_state = nil
	run.c_int = nil
	run.c_ia = nil
	run.c_sec = nil
	run.c_gren = nil
	run.c_abil = nil
	run.c_sprint = nil
	run.c_alt = nil
	run.tough_ext = nil
	run.bind_t = clock
	run.bind_retry = false
	run.prev_primary = nil
	run.wield_cur, run.wield_tpl = nil, nil
	run.wield_prev, run.wield_prev_tpl, run.wield_change_t = nil, nil, nil
	run.u = {}
	run.pocket = {}

	if not unit then
		return
	end

	_read_components(unit)
end

-- ---------------------------------------------------------------------------------------------------
-- End of the run (plan 1.8): only a won, valid run unlocks, except the INSTANT set below (mid-mission).
-- ---------------------------------------------------------------------------------------------------
-- Instant achievements (Nick, Dec 14): goals met inside one mission that do not need the mission
-- won. They unlock the moment the goal is reached on a valid run (Malice+ etc. still apply via the
-- start checks). All others unlock only in _finish on a won run.
local INSTANT = {
	weight_of_faith = true,
	shovel_knight = true,
	double_trouble = true,
	old_reliable = true,
	chain_butcher = true,
	spray_and_pray = true,
	scavenger = true,
	combat_medic = true,
	lone_survivor = true,
	specialist = true,
	this_is_atoma = true, -- #21 (Exalted)
	cleanser_of_chaos = true, -- #23 (Exalted)
}

local function _instant_check()
	if not _live() then
		return
	end

	for i = 1, #A do
		local def = A[i]
		local id = def.id

		if INSTANT[id] and not run.popped[id] and _open(id) then
			local done = false

			if def.target then
				done = (run.n[id] or 0) >= def.target
			elseif id == "spray_and_pray" then
				done = _state(id).done == true
			elseif id == "scavenger" then
				done = mod.progress_of(id) >= T.scavenger_total
			elseif def.win then
				local ok, result = pcall(def.win)

				if ok then
					done = result == true
				else
					_broken(def, "win", result)
				end
			end

			if done then
				-- M15: marked popped only after the unlock went through, so a failed save is tried again and
				-- does not stop the achievements after it.
				local unlock_ok, is_new = pcall(mod.unlock, id)

				if unlock_ok then
					run.popped[id] = true

					_log("achievement " .. id .. (is_new and " unlocked (instant)" or " done again (already unlocked, instant)"))
					_debug(_label(def) .. ": " .. (is_new and "UNLOCKED" or "done (already unlocked)"))
				else
					_log_error_once("unlock " .. id, is_new)
				end
			end
		end
	end
end

local function _finish(outcome)
	if not run or run.ended or run.closed or not run.active then
		return
	end

	-- Pair any reports still waiting before the run closes (M16: flush, no waiting at the end).
	local match_ok, match_err = pcall(_match, true)

	if not match_ok then
		_log_error_once("match", match_err)
	end

	local scav_ok, scav_err = pcall(_scavenger_retry)

	if not scav_ok then
		_log_error_once("scavenger retry", scav_err)
	end

	-- A kill paired just now may finish an instant achievement (counts even if the mission is lost).
	local instant_ok, instant_err = pcall(_instant_check)

	if not instant_ok then
		_log_error_once("instant", instant_err)
	end

	run.ended = true
	run.won = outcome == "won"

	_log("mission end: " .. tostring(outcome) .. ", valid " .. _yn(run.valid))

	if not run.won then
		-- M15: wording fixed. Instant goals (count goals) already unlocked during the mission stay unlocked
		-- (Nick, Dec 14); only the win goals need the win.
		_debug("mission end: " .. tostring(outcome) .. ". Goals reached during the mission stay unlocked; the rest need a win.")

		return
	end

	if not run.valid then
		_debug("mission won, but this run does not count: " .. tostring(run.invalid_reason or "start not seen"))

		return
	end

	-- M15: one fresh reading of the interaction and the pocketable slot, so a scripture or grimoire picked up
	-- in the last frame before the win is seen (#10, #12). An error here leaves the last sample in place.
	if _alive(run.unit) then
		pcall(_sample_interaction)
		pcall(_sample_pocket)
	end

	_debug("mission won. Results:")

	for i = 1, #A do
		local def = A[i]
		local id = def.id
		local text

		if run.popped[id] then
			text = "unlocked during the mission"
		elseif run.fail[id] then
			text = "failed: " .. run.fail[id]
		elseif run.broken[id] then
			text = "error, not unlocked"
		elseif def.target and (run.n[id] or 0) < def.target then
			text = tostring(run.n[id] or 0) .. " / " .. tostring(def.target) .. ", not reached"

			if def.summary then
				local ok, extra = pcall(def.summary)

				if ok and extra then
					text = text .. " (" .. tostring(extra) .. ")"
				end
			end
		else
			local unlock, note = true, nil

			if def.win then
				local ok, result, extra = pcall(def.win)

				if ok then
					unlock, note = result, extra
				else
					unlock, note = false, "error at the end"

					_broken(def, "win", result)
				end
			end

			if unlock then
				-- M15: a failed save stops only this achievement, not the ones after it.
				local unlock_ok, is_new = pcall(mod.unlock, id)

				if unlock_ok then
					text = is_new and "UNLOCKED" or "done (already unlocked)"

					_log("achievement " .. id .. (is_new and " unlocked" or " done again (already unlocked)"))
				else
					text = "error while saving the unlock"

					_log_error_once("unlock " .. id, is_new)
				end
			else
				text = note or "not done"
			end

			if def.target then
				text = tostring(run.n[id] or 0) .. " / " .. tostring(def.target) .. ", " .. text
			end
		end

		_debug(_label(def) .. ": " .. text)
	end
end

-- GM l.2213-2223.
mod:hook_safe(CLASS.GameModeManager, "_set_end_conditions_met", function (self, outcome)
	if not mod:is_enabled() then
		return
	end

	local ok, err = pcall(_finish, outcome)

	if not ok then
		_log_error_once("mission end", err)
	end
end)

-- ---------------------------------------------------------------------------------------------------
-- Per frame (plan 1.6). Each sampler runs in its own pcall; no tables are built per frame.
-- ---------------------------------------------------------------------------------------------------
local function _sweep()
	-- GM l.2561-2565.
	for unit, t in pairs(credited) do
		if clock - t > T.credit_lifetime then
			credited[unit] = nil
			pair_only[unit] = nil
		end
	end
end

local tracker = {}

tracker.update = function (dt)
	clock = clock + (dt or 0)

	if not run then
		_new_run(false)
	end

	-- M15: the gameplay clock the first frame it exists in this mission (late-join check in _start).
	if run.first_gameplay_t == nil and not run.started then
		local ok, value = pcall(function ()
			local time_manager = Managers.time

			return time_manager and time_manager:has_timer("gameplay") and time_manager:time("gameplay") or nil
		end)

		if ok and type(value) == "number" then
			run.first_gameplay_t = value
		end
	end

	if run.active == nil then
		_decide_active()
	end

	if not run.active or run.ended or run.closed then
		return
	end

	local player = _local_player()

	if player then
		local unit = player.player_unit

		if unit ~= run.unit then
			-- The unit changed after the start: death and respawn (counters are kept, plan 1.4).
			if run.started and run.unit ~= nil and run.valid then
				for i = 1, #A do
					local def = A[i]

					if def.unit_lost and not run.broken[def.id] and not run.fail[def.id] then
						local lost_ok, lost_err = pcall(def.unit_lost)

						if not lost_ok then
							_broken(def, "unit lost", lost_err)
						end
					end
				end
			end

			local ok, err = pcall(_bind, unit)

			if not ok then
				_log_error_once("bind unit", err)

				run.invalid_reason = run.invalid_reason or "bind error"
				run.valid = false
			end
		elseif unit and run.bind_retry and clock - (run.bind_t or clock) <= T.bind_retry then
			-- M15: some components were missing at the bind (extension not ready yet): read them again.
			local ok, err = pcall(_read_components, unit)

			if not ok then
				-- M16: logged once; the retry keeps going until the window ends.
				_log_error_once("bind retry", err)
			end
		end

		if _alive(unit) then
			if not run.started then
				local ok, err = pcall(_start, player)

				if not ok then
					_log_error_once("run start", err)

					run.started = true
					run.invalid_reason = run.invalid_reason or "start error"
					run.valid = false
				end
			end

			if run.valid then
				-- Shared samplers first (one read for several achievements).
				for i = 1, #SHARED do
					local sampler = SHARED[i]
					local ok, err = pcall(sampler.fn)

					if not ok then
						for j = 1, #sampler.ids do
							local def = BY_ID[sampler.ids[j]]

							if def then
								_broken(def, sampler.name, err)
							end
						end
					end
				end

				for i = 1, #A do
					local def = A[i]

					if def.frame and not run.broken[def.id] and not run.fail[def.id] then
						local ok, err = pcall(def.frame)

						if not ok then
							_broken(def, "frame", err)
						end
					end
				end
			end
		end
	end

	if #reports > 0 or #deaths > 0 then
		local ok, err = pcall(_match)

		if not ok then
			_log_error_once("match", err)
		end
	end

	do
		local ok, err = pcall(_instant_check)

		if not ok then
			_log_error_once("instant", err)
		end
	end

	if clock - sweep_t >= 1 then
		sweep_t = clock

		local ok, err = pcall(_sweep)

		if not ok then
			_log_error_once("sweep", err)
		end
	end
end

tracker.on_state = function (status, state_name)
	if state_name ~= "StateGameplay" then
		return
	end

	if status == "enter" then
		-- GM l.2225-2229. A mission that starts while the mod is off never counts.
		_new_run(true, not mod:is_enabled() and "mod was off at mission start" or nil)

		-- #17: party members before the mission (nil = the party list cannot be read).
		local ok, party = pcall(_party_ids)

		run.party_start = ok and party or nil
	elseif status == "exit" and run then
		-- M16: kills still waiting to be paired (up to 3 s) are paired now when the mission is left early,
		-- as they were before deferred pairing.
		if run.active and not run.ended then
			if #reports > 0 or #deaths > 0 then
				local ok, err = pcall(_match, true)

				if not ok then
					_log_error_once("match", err)
				end
			end

			local scav_ok, scav_err = pcall(_scavenger_retry)

			if not scav_ok then
				_log_error_once("scavenger retry", scav_err)
			end

			local instant_ok, instant_err = pcall(_instant_check)

			if not instant_ok then
				_log_error_once("instant", instant_err)
			end
		end

		-- #13 listens until the mission is left (plan 1.8).
		run.closed = true
	end
end

-- Mod turned off: the current mission can no longer count, even if it is turned back on (plan 1.4).
tracker.reset = function ()
	_new_run(false, "mod turned off during the mission")
end

return tracker
