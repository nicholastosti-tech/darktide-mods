-- Gameplay Achievements: tracking engine, all 20 (design: Reference/Achievements_tracking_plan.md).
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
	-- Joined a mission already under way: gameplay clock above this at the first alive frame (GM l.108 uses 180).
	late_join_seconds = 60,

	-- Online kill report to death matching (GM l.19-24, same values).
	match_window = 1.5,
	min_direction_dot = 0.7,
	zero_direction_window = 0.3,
	match_dist_weight = 0.1,
	match_dist_cap = 10,
	credit_lifetime = 15,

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
	pile_merge = 0.2, -- same pile type within this time = one pile (guard against a doubled message)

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
}

-- ---------------------------------------------------------------------------------------------------
-- State. `run` is one mission for the local player; replaced on every StateGameplay enter.
-- ---------------------------------------------------------------------------------------------------
local clock = 0
local run
local credited = {} -- enemy unit -> time its kill was handled (GM l.178)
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
		tough_ext = nil,
		prev_primary = nil,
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
		pocket = {}, -- { item, own }: what slot_pocketable holds and whether you picked it up yourself
		revives = {}, -- #17: revives waiting for the teammate to stand up
		iron_logs = 0,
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
	return run ~= nil and run.active and run.started and run.valid and not run.ended and mod:is_enabled()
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
local function _melee_with(k, pattern)
	return k.atype == MELEE and k.wielded == "slot_primary" and _contains(k.primary, pattern)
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

-- Ranged kill with the gun: ranged attack, gun wielded at report time, no thrown/grenade damage profile,
-- and the weapon action's template (when readable) is the gun's own template too.
local function _ranged_with(k, pattern)
	if k.atype ~= RANGED or k.wielded ~= "slot_secondary" or not _contains(k.secondary, pattern) then
		return false
	end

	if _thrown_profile(k.profile) then
		return false
	end

	if type(k.template) == "string" and not _contains(k.template, pattern) then
		return false
	end

	return true
end

-- #3 Shovel Knight: Malice+, 30 elite kills with the Ogryn shovel (ogryn_club_p1_*).
_def("shovel_knight", {
	needs = "malice",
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
	target = 10,
	kill = function (k)
		return k.tags.elite == true and (_melee_with(k, "chainaxe_p1_") or _melee_with(k, "chainsword_p1_"))
	end,
})

-- #4 Double Trouble: Malice+, 10 special kills with the double-barrel shotgun (shotgun_p2_*), shots
-- only (a bash with it is not counted). No carry-all-mission rule (NICK D3).
_def("double_trouble", {
	needs = "malice",
	target = 10,
	kill = function (k)
		return k.tags.special == true and _ranged_with(k, "shotgun_p2_")
	end,
})

-- #2 Weight of Faith: Malice+, 50 elite kills with a Heavy Sword (combatsword_p2_*, inferred mapping).
_def("weight_of_faith", {
	needs = "malice",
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

local function _mag_reset(t_from, reason)
	local s = _state("spray_and_pray")

	if (s.kills or 0) > 0 then
		_step(BY_ID.spray_and_pray, reason .. ": magazine count reset (was " .. tostring(s.kills) .. ")")
	end

	s.kills = 0
	s.reset_t = math.max(s.reset_t or 0, t_from)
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
						-- Kills reported in the next moment were fired before the reload: not counted.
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

		local s = _state("spray_and_pray")

		if (k.t or 0) < (s.reset_t or 0) then
			return false
		end

		s.kills = (s.kills or 0) + 1
		s.best = math.max(s.best or 0, s.kills)

		_step(BY_ID.spray_and_pray, "magazine kills " .. tostring(s.kills) .. " / " .. tostring(T.spray_target))

		if s.kills >= T.spray_target and not s.done then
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

			if state_name and state_name ~= "knocked_down" and state_name ~= "dead" and state_name ~= "hogtied" then
				table.remove(pending, i)

				_state("lone_survivor")["confirmed:" .. tostring(entry.unit)] = clock
				_log("lone_survivor: revive confirmed (teammate state " .. tostring(state_name) .. ")")
				_count(def, "teammate stood up")
			elseif clock - entry.t > T.revive_confirm then
				table.remove(pending, i)

				_log("lone_survivor: revive not confirmed (teammate state " .. tostring(state_name) .. ")")
				_step(def, "revive not confirmed, not counted")
			end
		end
	end,
})

-- #20 Iron Will: any Auric mission, no banned pickups. Primary signal: the pickup interactions' own stop
-- (hooks below): AmmunitionInteraction (ammo, ammo crates), GrenadeInteraction, HealthStationInteraction,
-- PocketableInteraction with a stimm / medical crate / ammo crate. HealthInteraction (a charge from a
-- deployed medical crate) is "healing from a medical crate" and allowed. Backup signal (this sampler):
-- a banned interaction seen and the matching resource rising within 1.5 s, or a medicae hold of 2.8 s.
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

		_state("iron_will").seen = true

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
			u.int, u.int_t = current, clock

			if current and IRON_WATCH[current] then
				_iron_log("interaction " .. current)
			end
		end

		if current == "health_station" and clock - u.int_t >= T.medicae_hold then
			_fail(def, "used a medicae station (held " .. string.format("%.1f", clock - u.int_t) .. " s)")

			return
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

local SHARED = {
	{ fn = _sample_interaction, ids = { "every_word", "collector", "iron_will" }, name = "interaction sampler" },
	{ fn = _sample_pocket, ids = { "every_word", "collector" }, name = "pocketable sampler" },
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

	local def = _open("combat_medic")
	local player_manager = Managers.player
	local me = _local_player()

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

	_log("combat_medic: " .. tostring(assist_type) .. " on " .. key .. (s[key] and " (again)" or " (new)"))

	if s[key] then
		_step(def, "same teammate again, not counted")

		return
	end

	s[key] = true

	local ok, name = pcall(function ()
		return assisted and assisted:name()
	end)

	_count(def, ok and name and tostring(name) or key)
end

mod:hook_safe(CLASS.PlayerManager, "_show_team_assist_notification", function (self, assisting_peer_id, assisting_local_player_id, assisted_peer_id, assisted_local_player_id, assist_type)
	local ok, err = pcall(_on_team_assist, assisting_peer_id, assisting_local_player_id, assisted_peer_id, assisted_local_player_id, assist_type)

	if not ok then
		_hook_error("team assist", err, { "combat_medic" })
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

	local s = _state("scavenger")
	local key = tostring(material_type) .. ":" .. tostring(material_size)

	if s.last_key == key and clock - (s.last_t or -math.huge) < T.pile_merge then
		return
	end

	s.last_key, s.last_t = key, clock

	local total = mod.progress_of("scavenger") + 1

	mod.set_progress("scavenger", total)
	_step(def, "pile (" .. tostring(material_size) .. " " .. tostring(material_type) .. "), total " .. tostring(total) .. " / " .. tostring(T.scavenger_total))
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
	local line = "ally penance: peer " .. tostring(peer_id) .. ", player " .. tostring(local_player_id)
		.. ", index " .. tostring(achievement_index) .. ", id " .. tostring(id)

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

local function _set_text(set)
	if not set then
		return "unavailable"
	end

	local keys = {}

	for key in pairs(set) do
		keys[#keys + 1] = key
	end

	table.sort(keys)

	return "{" .. table.concat(keys, ", ") .. "}"
end

-- Human players in the mission (account ids), for the log.
local function _humans_text()
	local player_manager = Managers.player
	local players = player_manager and player_manager:players()
	local me = _local_player()
	local list = {}

	for _, player in pairs(players or EMPTY) do
		local ok_human, human = pcall(player.is_human_controlled, player)

		if ok_human and human and player ~= me then
			local ok_account, account = pcall(player.account_id, player)

			list[#list + 1] = ok_account and tostring(account) or "?"
		end
	end

	table.sort(list)

	return "{" .. table.concat(list, ", ") .. "}"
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
	local account = "?"

	if player then
		local ok_account, value = pcall(player.account_id, player)

		account = ok_account and tostring(value) or "?"
	end

	_log("lone_survivor: your revive of account " .. account .. ", humans " .. _humans_text()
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
end)

mod:hook_safe(CLASS.GrenadeInteraction, "stop", function (self, world, interactor_unit, unit_data_component, t, result)
	local ok, err = pcall(_iron_fail, interactor_unit, result, "picked up a grenade")

	if not ok then
		_hook_error("grenade pickup", err, { "iron_will" })
	end
end)

mod:hook_safe(CLASS.HealthStationInteraction, "stop", function (self, world, interactor_unit, unit_data_component, t, result)
	local ok, err = pcall(_iron_fail, interactor_unit, result, "used a medicae station")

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
end)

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
	end

	_log("pocketable pickup: " .. tostring(pickup_name) .. " -> " .. tostring(item))

	if _iron_banned_item(item) or _iron_banned_item(pickup_name) then
		_iron_fail(interactor_unit, result, "picked up " .. _tail(item))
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

		if def.kill and not run.broken[def.id] then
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
	entry.template = weapon_action and weapon_action.template_name
end

local function _credit_report(report, death)
	-- Like GM _fill_kill l.1247-1266, only what the achievements use.
	K.breed = death.breed
	K.atype = report.atype
	K.wielded = report.wielded
	K.primary = report.primary
	K.secondary = report.secondary
	K.template = report.template
	K.profile = report.profile
	K.t = report.t

	_on_kill(K)
end

local function _match()
	-- GM l.1269-1332.
	local t = clock

	for i = #reports, 1, -1 do
		local report = reports[i]
		local best_index, best_score = nil, -math.huge

		for j = 1, #deaths do
			local death = deaths[j]

			if report.profile and death.profile == report.profile and math.abs(death.t - report.t) <= T.match_window then
				local ok, dot = _direction_ok(death, report)

				if ok then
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
		end

		if best_index then
			local death = table.remove(deaths, best_index)

			table.remove(reports, i)

			if not credited[death.unit] then
				credited[death.unit] = t

				if report.is_local then
					_credit_report(report, death)
				end
			end

			_release(report)
			_release(death)
		elseif t - report.t > T.match_window then
			-- Never matched (e.g. a prop): not counted (undercount, safe direction).
			table.remove(reports, i)
			_release(report)
		end
	end

	for j = #deaths, 1, -1 do
		if t - deaths[j].t > T.match_window then
			_release(table.remove(deaths, j))
		end
	end
end

local function _on_attack_result(damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, attack_result, attack_type)
	if attack_result ~= DIED or not attacking_unit or not run or not run.active or run.ended or not mod:is_enabled() then
		return
	end

	local is_local = run.unit ~= nil and attacking_unit == run.unit

	if attacked_unit then
		-- Unit path (host/solo, or an online death with an animation): GM l.1384-1429.
		if credited[attacked_unit] then
			return
		end

		local breed = _breed(attacked_unit)

		if not _is_minion(breed) then
			return
		end

		if not is_local and not _is_player_unit(attacking_unit) then
			return
		end

		credited[attacked_unit] = clock

		for j = #deaths, 1, -1 do
			if deaths[j].unit == attacked_unit then
				_release(table.remove(deaths, j))
			end
		end

		if not is_local then
			return
		end

		for i = 1, #A do
			local def = A[i]

			if def.report and not run.broken[def.id] then
				local ok, err = pcall(def.report, attack_type)

				if not ok then
					_broken(def, "report", err)
				end
			end
		end

		_snapshot(K)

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

	if is_local then
		_snapshot(report)
	else
		report.wielded, report.primary, report.secondary, report.template = nil, nil, nil, nil
	end

	reports[#reports + 1] = report

	_match()
end

local function _on_minion_dead(unit, attack_direction, damage_profile_name)
	-- GM l.1505-1532.
	if not unit or not run or not run.active or run.ended or not mod:is_enabled() or credited[unit] then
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
	death.ux, death.uy, death.uz = _unit_xyz(unit)

	deaths[#deaths + 1] = death

	_match()
end

-- GM l.1534-1540.
mod:hook_safe(CLASS.AttackReportManager, "add_attack_result", function (self, damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, hit_weakspot, damage, attack_result, attack_type, damage_efficiency, is_critical_strike)
	local ok, err = pcall(_on_attack_result, damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, attack_result, attack_type)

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

-- GM l.1542-1548.
mod:hook_safe(CLASS.MinionDeathManager, "set_dead", function (self, unit, attack_direction, hit_zone_name, damage_profile_name)
	local ok, err = pcall(_on_minion_dead, unit, attack_direction, damage_profile_name)

	if not ok then
		_log_error_once("death", err)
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
	local time_manager = Managers.time
	local gameplay_t

	if time_manager and time_manager:has_timer("gameplay") then
		gameplay_t = time_manager:time("gameplay")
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
		.. ", late join " .. _yn(run.late_join)
		.. (run.valid and ", VALID" or (", NOT VALID (" .. tostring(run.invalid_reason) .. ")"))

	_log(summary)

	-- #17 raw data for checking the party rule in Nick's game log (teammates may still be loading).
	-- pcall: an error here must not make the whole run invalid.
	local party_ok, party_line = pcall(function ()
		return "lone_survivor at start: humans " .. _humans_text() .. ", party at mission enter "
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
	run.tough_ext = nil
	run.prev_primary = nil
	run.u = {}
	run.pocket = {}

	if not unit then
		return
	end

	local unit_data_extension = ScriptUnit.has_extension(unit, "unit_data_system")

	if unit_data_extension then
		-- GM l.1614-1621.
		run.c_inv = unit_data_extension:read_component("inventory")
		run.c_wa = unit_data_extension:read_component("weapon_action")
		-- Batch 2/3 (GM reads the first four the same way; the last three are named in
		-- src: extension_systems/unit_data/player_unit_data_component_config.lua).
		run.c_state = _component(unit_data_extension, "character_state")
		run.c_int = _component(unit_data_extension, "interacting_character_state")
		run.c_sec = _component(unit_data_extension, "slot_secondary")
		run.c_ia = _component(unit_data_extension, "interaction")
		run.c_gren = _component(unit_data_extension, "grenade_ability")
		run.c_abil = _component(unit_data_extension, "equipped_abilities")
	end

	run.tough_ext = ScriptUnit.has_extension(unit, "toughness_system")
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
				run.popped[id] = true

				local is_new = mod.unlock(id)

				_log("achievement " .. id .. (is_new and " unlocked (instant)" or " done again (already unlocked, instant)"))
				_debug(_label(def) .. ": " .. (is_new and "UNLOCKED" or "done (already unlocked)"))
			end
		end
	end
end

local function _finish(outcome)
	if not run or run.ended or not run.active then
		return
	end

	-- Pair any reports still waiting before the run closes.
	local match_ok, match_err = pcall(_match)

	if not match_ok then
		_log_error_once("match", match_err)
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
		_debug("mission end: " .. tostring(outcome) .. ". Nothing unlocks without a win.")

		return
	end

	if not run.valid then
		_debug("mission won, but this run does not count: " .. tostring(run.invalid_reason or "start not seen"))

		return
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
				local is_new = mod.unlock(id)

				text = is_new and "UNLOCKED" or "done (already unlocked)"

				_log("achievement " .. id .. (is_new and " unlocked" or " done again (already unlocked)"))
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
		end
	end
end

local tracker = {}

tracker.update = function (dt)
	clock = clock + (dt or 0)

	if not run then
		_new_run(false)
	end

	if run.active == nil then
		_decide_active()
	end

	if not run.active or run.ended then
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
		-- #13 listens until the mission is left (plan 1.8).
		run.closed = true
	end
end

-- Mod turned off: the current mission can no longer count, even if it is turned back on (plan 1.4).
tracker.reset = function ()
	_new_run(false, "mod turned off during the mission")
end

return tracker
