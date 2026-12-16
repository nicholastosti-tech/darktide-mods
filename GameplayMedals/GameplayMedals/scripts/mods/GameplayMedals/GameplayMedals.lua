-- Gameplay Medals v1.0 (formerly Streak Medals) (Nick / TostEZ28). Medal pop-ups, per-mission counters and a team medal panel.
-- Client-side and cosmetic: it only reads what the game already sends to every client (attack reports,
-- death messages, synced player state). It changes nothing in the game and gives no advantage.
-- Method credits (no code copied): m4a1deathDawn (Hit_Kill_Sounds: kill reports via
-- AttackReportManager.add_attack_result, kill-streak counter idea). Game source reference: Aussiemon/Darktide-Source-Code.
local mod = get_mod("GameplayMedals")

-- ---------------------------------------------------------------------------------------------------
-- THRESHOLDS: every tunable number and list in one table.
-- ---------------------------------------------------------------------------------------------------
local T = {
	-- Existing medals (unchanged from v0.5.1).
	chain_window = 4, -- next elite kill must land within this many seconds to keep a multi-kill going
	chain_max = 20, -- highest multi-kill medal
	streak_step = 10,
	streak_max = 100,

	-- Matching online kill reports (no unit) to the server's death messages.
	match_window = 1.5,
	min_direction_dot = 0.7,
	zero_direction_window = 0.3,
	match_dist_weight = 0.1, -- tie-break: each meter between hit point and corpse costs this much score
	match_dist_cap = 10,
	credit_lifetime = 15,

	-- Repeatable medals.
	longshot_distance = 50,
	overwatch_distance = 25,
	double_tap_window = 1,
	dead_eye_count = 3,
	dead_eye_window = 10,
	exterminatus_count = 10,
	exterminatus_window = 3,
	revved_up_count = 15,
	revved_up_window = 5,
	chain_weapon_patterns = { "chainsword", "chainaxe" }, -- in the primary weapon's item name
	brink_window = 5, -- Back from the Brink: seconds after being revived
	one_hit_window = 0.1, -- hits from the same attacker this close together count as one hit (pellets)
	executioner_breeds = {
		chaos_ogryn_executor = true, -- Crusher
		renegade_executor = true, -- Mauler
		chaos_ogryn_bulwark = true, -- Bulwark
	},
	collateral_window = 0.05,
	collateral_min_dot = 0.99,
	collateral_kinds = { shoot_hit_scan = true, shoot_pellets = true, shoot_projectile = true },
	collateral_exclude = { "flamer", "chain_lightning", "warpfire", "purgatus", "smite", "burning", "bleed" },
	disabler_window = 0.5, -- Savior / Guardian Angel: ally was held by the dead enemy this recently
	savior_types = { netted = true, pounced = true },
	guardian_types = { mutant_charged = true },
	assist_window = 1, -- helper's revive / pull-up / net interaction seen this recently
	give_window = 1.5, -- crate give/place action, then the pocketable slot empties
	field_assistant_templates = { ammo_cache_pocketable = true, medical_crate_pocketable = true },
	field_assistant_kinds = { place_pickup = true, place_deployable = true, give_pocketable = true },
	stim_types = {
		stimmed = true,
		syringe_corruption = true,
		syringe_power = true,
		syringe_speed = true,
		syringe_ability = true,
		syringe_dauntless = true,
	},
	minigame_window = 1,

	-- Streak-style medals.
	untouchable = { { 25, "untouchable_25" }, { 50, "untouchable_50" } },
	gunslinger = { { 10, "gunslinger_10" }, { 25, "gunslinger_25" } },
	sharpshooter_count = 5,
	cold_steel_count = 250,
	shot_kinds = { -- weapon action kinds that count as firing a shot (Cold Steel)
		shoot_hit_scan = true,
		shoot_pellets = true,
		shoot_projectile = true,
		spawn_projectile = true,
		shoot_beam = true,
		flamer_gas = true,
		flamer_gas_burst = true,
		chain_lightning = true,
	},
	health_epsilon = 0.5, -- health damage must rise by more than this to count as "lost health"

	-- Tiered medals.
	lifeline = { { 1, "lifeline_1" }, { 3, "lifeline_3" }, { 5, "lifeline_5" } },
	monster_hunter = { { 5, "monster_hunter_5" }, { 10, "monster_hunter_10" } },
	monstrosity_breeds = { chaos_plague_ogryn = true, chaos_beast_of_nurgle = true, chaos_spawn = true },
	titan = {
		{ 10000, "titan_10k" },
		{ 20000, "titan_20k" },
		{ 50000, "titan_50k" },
		{ 100000, "titan_100k" },
		{ 250000, "titan_250k" },
		{ 500000, "titan_500k" },
		{ 1000000, "titan_1000k" },
	},
	-- Damage dealt to non-boss enemies in one mission (boss damage counts toward Titan Breaker instead).
	damage_tiers = {
		{ 100000, "dmg_100k" },
		{ 250000, "dmg_250k" },
		{ 400000, "dmg_400k" },
		{ 600000, "dmg_600k" },
		{ 800000, "dmg_800k" },
		{ 1000000, "dmg_1000k" },
	},
	-- Total kills in one mission, any enemy. Counted from every "died" kill report whose attacker is the
	-- player (no report/death pairing needed, so no kill is lost in a dense horde).
	kill_tiers = {
		{ 100, "kills_100" },
		{ 200, "kills_200" },
		{ 300, "kills_300" },
		{ 500, "kills_500" },
		{ 750, "kills_750" },
		{ 1000, "kills_1000" },
		{ 1500, "kills_1500" },
		{ 2000, "kills_2000" },
	},
	-- Tank: toughness lost to enemy hits that cost no health (thresholds are first guesses). Like a kill streak,
	-- the running total and the tier index reset when the player is knocked down or dies (earned medals stay).
	tank_tiers = {
		{ 1000, "tank_1" },
		{ 2500, "tank_2" },
		{ 5000, "tank_3" },
		{ 10000, "tank_4" },
	},
	-- A toughness rise is matched to an enemy attack report for that player within this many seconds.
	tank_window = 0.5,
	-- Tag: different enemies the local player smart-tagged. Each enemy counts once per mission; the running
	-- count and tier index reset on knock-down or death like a kill streak (earned medals stay).
	tag_tiers = {
		{ 20, "tag_1" },
		{ 50, "tag_2" },
		{ 100, "tag_3" },
		{ 150, "tag_4" },
	},
	-- Reaper's Hour / Time Stands Still: this many kills (same raw counter) inside reaper_window seconds.
	-- After an award the window is cleared, so the next award needs that many fresh kills.
	reaper = { { 20, "reaper_20" }, { 40, "reaper_40" } },
	reaper_window = 5,
	-- Not Today: kill a Mutant before it has grabbed anyone this mission (Mutant only since 1.2.0: hounds have
	-- Sit!, Trappers have Nothing New for the Collection).
	disabler_breeds = {
		cultist_mutant = true,
		cultist_mutant_mutator = true,
	},
	-- Power Restored: a socketed power cell is credited to its last carrier if they held it this recently
	-- (covers both "interact while holding" and "throw or drop it in").
	power_cell_window = 10,
	power_cell_pattern = "battery", -- pickup names battery_01_luggable / battery_02_luggable
	-- Keeper of the Word / Forbidden Knowledge: pocketable item names carried at mission end.
	scripture_pattern = "tome_pocketable",
	grimoire_pattern = "grimoire_pocketable",
	-- Warp Aegis: one of the local psyker's Telekine Shields absorbs aegis_hits hits while a teammate is
	-- covered. The game takes 1 shield point per absorbed hit (at most one per 0.33 s) from a 20-point
	-- shield (wall and dome), so 10 = half its strength, at least ~3.3 s of sustained fire.
	-- "Covered" = inside the dome (game's own sphere test, 0.5 m body radius), or within aegis_wall_distance
	-- meters of a wall shield's center (the client cannot tell which side the shots came from).
	aegis_hits = 10,
	aegis_body_radius = 0.5,
	aegis_wall_distance = 6,
	-- Lights Out: the mission's circumstance template has this theme tag (covers every darkness variant).
	darkness_theme = "darkness",
	daemonhost_breeds = { chaos_daemonhost = true, chaos_daemonhost_torment = true, chaos_mutator_daemonhost = true },
	mutator_daemonhost = "chaos_mutator_daemonhost", -- counts only once released

	-- Return to Sender.
	bomber_breed = "chaos_poxwalker_bomber",
	bomber_instakill_profile = "poxwalker_bomber_instakill",
	bomber_explosion_prefix = "poxwalker_explosion",
	rts_push_window = 4, -- push, then the burster's stagger death, within this many seconds
	rts_watch_seconds = 2, -- nobody may be hit by a burster explosion for this long after it dies

	-- Grenadier: special kills by one grenade (kills grouped from the first one, this many seconds).
	-- Damage profile names from demolitions_damage_profile_templates.lua, grenade_damage_profile_templates.lua and
	-- broker_damage_profile_templates.lua, as used by player_grenade_explosion_templates.lua. Burn, bleed,
	-- shock-over-time, smoke and stun profiles are left out on purpose.
	grenade_window = 0.3,
	grenadier_specials = 3,
	grenade_profiles = {
		frag_grenade = true,
		close_frag_grenade = true,
		frag_grenade_impact = true,
		krak_grenade = true,
		close_krak_grenade = true,
		krak_grenade_impact = true,
		ogryn_grenade = true,
		close_ogryn_grenade = true,
		ogryn_grenade_impact = true,
		ogryn_grenade_box_impact = true,
		ogryn_box_cluster_frag_grenade = true,
		ogryn_box_cluster_close_frag_grenade = true,
		ogryn_grenade_box_cluster_impact = true,
		adamant_grenade = true,
		close_adamant_grenade = true,
		adamant_grenade_impact = true,
		arc_grenade = true,
		-- default_grenade / close_grenade left out: blessing explosions (burning enemies) use them too.
		fire_grenade_impact = true,
		broker_flash_grenade = true,
		broker_flash_grenade_close = true,
		broker_flash_grenade_impact = true,
		broker_tox_grenade = true,
		broker_missile_launcher_explosion = true,
		broker_missile_launcher_explosion_close = true,
		holy_grenade_explosion = true,
		holy_grenade_explosion_close = true,
	},
	-- Barrel Boom: prop_damage_profile_templates.lua (131, 268, 313, 318, 684, 719).
	barrel_profiles = {
		barrel_explosion = true,
		barrel_explosion_close = true,
		fire_barrel_explosion = true,
		fire_barrel_explosion_close = true,
		promethium_barrel_explosion = true,
		promethium_barrel_explosion_close = true,
	},
	-- Unstoppable: kills during one combat ability use.
	unstoppable_kills = 10,
	unstoppable_fixed = 4, -- dash / charge abilities with no "active" state or duration buff
	unstoppable_max = 20,
	unstoppable_retrigger = 1, -- a second cost call this soon is the same use (client prediction re-run)
	-- Counter Snipe: kill a Sniper whose laser is on you.
	sniper_breed = "renegade_sniper",
	sniper_laser_template = "renegade_sniper_laser",
	counter_snipe_radius = 1.5,
	counter_snipe_body_height = 2, -- laser point is measured to the player's body (feet up to this height)
	counter_snipe_grace = 0.5,
	-- Speed Run.
	speed_run_seconds = 900,
	-- Field Supplier (best guess, see _update_supplies).
	supplier_life = 120,
	supplier_radius = 4,
	supplier_cooldown = 10,
	supplier_heal = 0.25,

	-- Once per mission.
	blessed_buffs = 15,
	blessed_poll = 0.5,
	late_join_seconds = 180, -- joined after this much mission time: no First Strike / Germaphobe / Shoulder to Shoulder
	full_mission_grace = 120, -- a teammate first seen later than this is not "there from the start"

	-- MVP score (also the scoreboard's Total Score): kills of specialists and elites, damage, boss damage
	-- and revives/rescues add; downs, deaths and health lost subtract (never below 0).
	score_special_kill = 10,
	score_elite_kill = 15,
	score_damage_per_point = 1000,
	score_boss_damage_per_point = 100,
	score_assist = 25,
	score_down = 25,
	score_death = 50,
	score_damage_taken_per_point = 20,

	-- v1.1 medals (state in s3, code in G3; see "v1.1 medals" below).
	-- Last Round: a ranged kill reported this soon after the shot that emptied the magazine. Host / solo process
	-- the kill just before the ammo is taken (action_shoot.lua:310 _shoot, :346 _spend_ammunition).
	last_round_window = 0.6,
	last_round_early = 0.02,
	last_round_exclude = { "burning", "bleed", "warpfire" }, -- damage-over-time profiles
	-- Close Call: health (left of the full bar, corruption counts as lost) below this for close_call_hold seconds.
	close_call_health = 0.1,
	close_call_hold = 0.3,
	-- Ledge Clear: volume_event_functions.lua:26-35, locomotion_system.lua:103-131.
	ledge_profile = "kill_volume_and_off_navmesh",
	ledge_window = 5,
	-- Bulldozer: one action hits this many different enemies (grouped by damage profile + attack type).
	bulldozer_count = 10, -- was 6; earned too often (Nick, Dec 15)
	bulldozer_cooldown = 3,
	bulldozer_windows = { push = 0.15, explosion = 0.15, melee = 0.25, shout = 1 },
	-- Arbites shock mine (adamant_abilities.lua:119, weapon_buff_templates.lua:538-547, proximity_shock_mine.lua:110-158).
	mine_ability = "adamant_shock_mine",
	mine_profile = "shock_grenade_stun_interval",
	mine_armed = 60, -- a mine may wait this long for its first enemy
	mine_life = 16, -- then it zaps for 15 s (talent_settings_adamant.lua:84-86)
	ability_retrigger = 1,
	-- Perfect Guard: block.lua:183, 263, 269, 280-304 (0.3 s perfect window).
	perfect_guard_window = 0.25,
	perfect_guard_cooldown = 60,
	-- Warp Edge (warp_charge component, player_unit_data_component_config.lua:1105).
	warp_edge_peril = 0.95,
	warp_edge_window = 0.5,
	warp_edge_confirm = 2,
	warp_edge_fail_states = { exploding = true, dead = true, knocked_down = true },
	-- Rallying Cry: veteran_abilities.lua:72 (Voice of Command), zealot_abilities.lua:35 (Chorus relic).
	rally_abilities = { veteran_combat_ability_shout = true, zealot_relic = true },
	rally_allies = 2,
	-- Bomb Squad: the grenade-in-hand effect runs from windup to throw (renegade_grenadier_actions.lua:304-324:
	-- at least 1.85 s); a stop sooner than bomb_squad_throw means the throw never happened.
	bomb_squad_template = "renegade_grenadier_grenade",
	bomb_squad_throw = 1.8,
	bomb_squad_grace = 0.3,
	-- Trophy Hunter: different monster breeds (breed tag "monster") the team killed this mission.
	trophy_types = 3,
	-- Nothing New for the Collection: a Trapper that never fired. The net projectile effect starts on every shot,
	-- hit or miss (bt_shoot_net_action.lua:197-228, 401-406; renegade_netgunner_actions.lua:242).
	net_loss_breed = "renegade_netgunner",
	net_loss_template = "renegade_netgunner_net",
	-- Sit!: push a hound mid-leap. Clients see the leap only as the breed sound alias "sfx_leap" played through
	-- FlowCallbacks.minion_fx (flow_callbacks.lua:312-338; chaos_hound_sounds.lua:15). The leap action runs a
	-- 0.67-0.8 s windup then the flight (chaos_hound_actions.lua:43-44; bt_chaos_hound_leap_action.lua:86, 208-218).
	sit_breeds = { chaos_hound = true, chaos_hound_mutator = true, chaos_armored_hound = true },
	sit_sound = "sfx_leap",
	sit_window = 2,
	-- The game's own "pushed out of the leap" hit (bt_chaos_hound_leap_action.lua:129-137, attack_type nil).
	sit_profile = "chaos_hound_push",
	sit_cooldown = 3,

	-- HUD feed.
	feed_slots_max = 5,
	panel_max_lines = 17,
	panel_columns = 4,
	inactive_modes = { hub = true, prologue_hub = true },
}

mod.T = T

mod:register_hud_element({
	class_name = "HudElementGameplayMedals",
	filename = "GameplayMedals/scripts/mods/GameplayMedals/HudElementGameplayMedals",
	use_hud_scale = true,
	visibility_groups = {
		"alive",
	},
})

local AttackSettings = require("scripts/settings/damage/attack_settings")
local PlayerUnitStatus = require("scripts/utilities/attack/player_unit_status")
local WeaponTemplates = require("scripts/settings/equipment/weapon_templates/weapon_templates")
local Ammo = require("scripts/utilities/ammo")
-- Registry of FX templates by name (scripts/settings/fx/effect_templates.lua:5-10).
local ok_effects, EffectTemplates = pcall(require, "scripts/settings/fx/effect_templates")

if not ok_effects then
	EffectTemplates = nil
end

local DIED = AttackSettings.attack_results.died
local DODGED = AttackSettings.attack_results.dodged
local RANGED = AttackSettings.attack_types.ranged
local MELEE = AttackSettings.attack_types.melee
local PUSH = AttackSettings.attack_types.push

-- Medal catalog: list in panel order, plus lookup by id. Names are localized once.
local CATALOG_LIST = mod:io_dofile("GameplayMedals/scripts/mods/GameplayMedals/GameplayMedals_catalog") or {}
local CATALOG = {}

for i = 1, #CATALOG_LIST do
	local def = CATALOG_LIST[i]

	def.name = mod:localize(def.loc)
	CATALOG[def.id] = def
end

mod.catalog_list = CATALOG_LIST
mod.catalog = CATALOG
mod.panel = mod:io_dofile("GameplayMedals/scripts/mods/GameplayMedals/GameplayMedals_panel")
mod.scoreboard = mod:io_dofile("GameplayMedals/scripts/mods/GameplayMedals/GameplayMedals_scoreboard")

-- ---------------------------------------------------------------------------------------------------
-- State. Everything is per mission and wiped by _new_mission().
-- ---------------------------------------------------------------------------------------------------
local clock = 0

-- key (player unique id) -> player record; unit -> record for living player units.
local recs = {}
local unit_to_rec = {}

local mission = {
	active = nil, -- nil = not decided yet, false = hub, true = tracking
	ended = false,
	start_clock = 0,
}

-- unit -> time counted, so one kill never counts twice (pruned after a few seconds).
local credited = {}
-- Recent minion deaths and kill reports waiting to be paired (pooled tables, see _acquire).
local deaths = {}
local reports = {}
local pool = {}
-- Per enemy unit: first damaging hit (who, when), boss damage so far, Pox Burster pushes.
local first_hit_by = {}
local first_hit_t = {}
local boss_sum = {}
local boss_max = {}
local push_by = {}
local push_t = {}
local dh_released = {}
-- Not Today: disabler units that have pounced / netted / charged someone, and when last seen doing it.
local has_disabled = {}
-- Power Restored: luggable unit -> last player record holding it, and when; units already credited.
local lug_by = {}
local lug_t = {}
local lug_socketed = {}
-- Warp Aegis: the local player's live Telekine Shields, shield unit -> { ext, health, prev, covered, done }.
local shields = {}
-- Return to Sender checks waiting for the "nobody got hit" window: { rec, t, failed }.
local rts_pending = {}
-- Counter Snipe: Sniper units with the laser on; unit -> last time seen aiming at the local player; units that fired.
local lasers = {}
local snipe_flag = {}
local snipe_fired = {}
-- Unstoppable: the local player's open combat ability window, or nil ({ t, n, done }).
local unst = nil
-- Field Supplier: the local player's placed crates, { kind = "medical" / "ammo", t, x, y, z }.
local supplies = {}
-- One reusable kill description (no table per kill).
local K = {}
-- v1.1 medals: per-mission state (rebuilt by G3.fresh in _new_mission) and their functions.
local s3 = {}
local G3 = {}

local sweep_t = 0
local blessed_t = 0
local error_logged = {}

-- HUD feed: visible medals and the ones waiting for a free slot.
mod.feed = {}
mod.feed_wait = {}
mod.panel_visible = false
mod.panel_mode = "team"
mod.history_page = 1
mod.panel_dirty = true
mod.end_view_active = false
mod.end_panel_on = true

local function _now()
	return clock
end

mod.medal_time = function ()
	return clock
end

local function _log_error_once(where, err)
	if not error_logged[where] then
		error_logged[where] = true

		mod:error("%s: %s", where, tostring(err))
	end
end

-- The panel file (medal icons) logs through the same once-per-place logger.
mod.log_error_once = _log_error_once

local function _acquire()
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
	local player_manager = Managers.player

	return player_manager and player_manager:local_player_safe(1)
end

local function _breed(unit)
	local unit_data_extension = ScriptUnit.has_extension(unit, "unit_data_system")

	return unit_data_extension and unit_data_extension:breed()
end

local function _max_health(unit)
	local health_extension = ScriptUnit.has_extension(unit, "health_system")

	return health_extension and health_extension:max_health()
end

local function _safe_max_health(unit)
	local ok, value = pcall(_max_health, unit)

	return ok and type(value) == "number" and value > 0 and value or nil
end

-- "Elite" = elite or special, one group (the two options can turn either off).
local function _counted_tags(tags)
	if not tags then
		return false
	end

	if tags.elite and mod:get("count_elites") ~= false then
		return true
	end

	if tags.special and mod:get("count_specials") ~= false then
		return true
	end

	return false
end

local function _is_minion(breed)
	if not breed then
		return false
	end

	return breed.breed_type == "minion" or (breed.tags ~= nil and breed.tags.minion == true)
end

local function _is_boss_tags(tags)
	return tags and (tags.monster or tags.captain or tags.cultist_captain) and true or false
end

-- ---------------------------------------------------------------------------------------------------
-- Medal art, downloaded once from the mod's own public image repo. require_auth = false so the game
-- sends no login with the request (the same way the game loads outside avatar images).
-- New medals ("m_<id>" keys): add "m_<id> = file.png" lines here once the art is on GitHub. Until then
-- they are simply not requested and show the text placeholder.
-- ---------------------------------------------------------------------------------------------------
local IMAGE_BASE = "https://raw.githubusercontent.com/nicholastosti-tech/darktide-streak-medals/main/images/"
local IMAGE_FILES = {
	multi_2 = "mk02_double.png",
	multi_3 = "mk03_triple.png",
	multi_4 = "mk04_quad.png",
	multi_5 = "mk05_penta.png",
	multi_6 = "mk06_hexa.png",
	multi_7 = "mk07_hepta.png",
	multi_8 = "mk08_octa.png",
	multi_9 = "mk09_nona.png",
	multi_10 = "mk10_deca.png",
	multi_11 = "mk11_purgakill.png",
	multi_20 = "mk20_cleanser.png",
	streak_10 = "ks010_killing_spree.png",
	streak_20 = "ks020_killing_frenzy.png",
	streak_30 = "ks030_rampage.png",
	streak_40 = "ks040_purgation.png",
	streak_50 = "ks050_zealous_fury.png",
	streak_60 = "ks060_righteous_wrath.png",
	streak_70 = "ks070_unstoppable_faith.png",
	streak_80 = "ks080_hand_of_the_emperor.png",
	streak_90 = "ks090_living_saint.png",
	streak_100 = "ks100_emperors_chosen.png",
	m_headhunter = "m_headhunter.png",
	m_critical_judgment = "m_critical_judgment.png",
	m_one_and_done = "m_one_and_done.png",
	m_executioner = "m_executioner.png",
	m_longshot = "m_longshot.png",
	m_double_tap = "m_double_tap.png",
	m_untouchable_25 = "m_untouchable_25.png",
	m_untouchable_50 = "m_untouchable_50.png",
	m_gunslinger_10 = "m_gunslinger_10.png",
	m_gunslinger_25 = "m_gunslinger_25.png",
	m_back_from_brink = "m_back_from_the_brink.png",
	m_sharpshooter = "m_sharpshooter.png",
	m_collateral = "m_collateral.png",
	m_dead_eye = "m_dead_eye.png",
	m_exterminatus = "m_exterminatus.png",
	m_revved_up = "m_revved_up.png",
	m_savior = "m_savior.png",
	m_guardian_angel = "m_guardian_angel.png",
	m_overwatch = "m_overwatch.png",
	m_lifeline_1 = "m_lifeline_1.png",
	m_lifeline_3 = "m_lifeline_3.png",
	m_lifeline_5 = "m_lifeline_5.png",
	m_lifted_up = "m_lifted_up.png",
	m_hold_still = "m_hold_still.png",
	m_field_assistant = "m_field_assistant.png",
	m_first_strike = "m_first_strike.png",
	m_beep_booper = "m_beep_booper.png",
	m_titan_10k = "m_titan_10k.png",
	m_titan_20k = "m_titan_20k.png",
	m_titan_50k = "m_titan_50k.png",
	m_titan_100k = "m_titan_100k.png",
	m_titan_250k = "m_titan_250k.png",
	m_titan_500k = "m_titan_500k.png",
	m_titan_1000k = "m_titan_1000k.png",
	m_dmg_100k = "m_dmg_100k.png",
	m_dmg_250k = "m_dmg_250k.png",
	m_dmg_400k = "m_dmg_400k.png",
	m_dmg_600k = "m_dmg_600k.png",
	m_dmg_800k = "m_dmg_800k.png",
	m_dmg_1000k = "m_dmg_1000k.png",
	m_kills_100 = "m_kills_100.png",
	m_kills_200 = "m_kills_200.png",
	m_kills_300 = "m_kills_300.png",
	m_kills_500 = "m_kills_500.png",
	m_kills_750 = "m_kills_750.png",
	m_kills_1000 = "m_kills_1000.png",
	m_kills_1500 = "m_kills_1500.png",
	m_kills_2000 = "m_kills_2000.png",
	m_reaper_20 = "m_reaper_20.png",
	m_reaper_40 = "m_reaper_40.png",
	m_martyr_skull = "m_martyr_skull.png",
	m_scripture = "m_scripture.png",
	m_grimoire = "m_grimoire.png",
	m_power_cell = "m_power_cell.png",
	m_not_today = "m_not_today.png",
	m_warp_aegis = "m_warp_aegis.png",
	m_lights_out = "m_lights_out.png",
	m_banisher = "m_banisher.png",
	m_interdimensional_hero = "m_interdimensional_hero.png",
	m_monster_hunter_5 = "m_monster_hunter_5.png",
	m_monster_hunter_10 = "m_monster_hunter_10.png",
	m_return_to_sender = "m_return_to_sender.png",
	m_cold_steel = "m_cold_steel.png",
	m_blessed = "m_blessed_beyond_measure.png",
	m_germaphobe = "m_germaphobe.png",
	m_mvp = "m_mvp.png",
	m_shoulder_to_shoulder = "m_shoulder_to_shoulder.png",
	m_havoc_forged = "m_havoc_forged.png",
	m_grenadier = "m_grenadier.png",
	m_barrel_boom = "m_barrel_boom.png",
	m_unstoppable = "m_unstoppable.png",
	m_counter_snipe = "m_counter_snipe.png",
	m_speed_run = "m_speed_run.png",
	m_field_supplier = "m_field_supplier.png",
	m_last_standing = "m_last_standing.png",
	m_last_reject = "m_last_reject.png",
	m_tank_1 = "m_tank_1.png",
	m_tank_2 = "m_tank_2.png",
	m_tank_3 = "m_tank_3.png",
	m_tank_4 = "m_tank_4.png",
	m_tag_1 = "m_tag_1.png",
	m_tag_2 = "m_tag_2.png",
	m_tag_3 = "m_tag_3.png",
	m_tag_4 = "m_tag_4.png",
	m_last_round = "m_last_round.png",
	m_close_call = "m_close_call.png",
	m_ledge_clear = "m_ledge_clear.png",
	m_bulldozer = "m_bulldozer.png",
	m_perfect_guard = "m_perfect_guard.png",
	m_warp_edge = "m_warp_edge.png",
	m_rallying_cry = "m_rallying_cry.png",
	m_bomb_squad = "m_bomb_squad.png",
	m_trophy_hunter = "m_trophy_hunter.png",
	m_net_loss = "m_net_loss.png",
	m_sit = "m_sit.png",
}

-- Which image a multi-kill / streak medal uses: kills 11-19 all show the Purgakill art.
mod.medal_image_key = function (slot, value)
	if slot == "multi" and value > 11 and value < 20 then
		return "multi_11"
	end

	return slot .. "_" .. value
end
mod.medal_textures = mod.medal_textures or {}

local images_requested = false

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
		if not mod.medal_textures[key] then
			local ok, promise = pcall(url_loader.load_texture, url_loader, IMAGE_BASE .. file, false, "streak_medals")

			if ok and promise then
				promise:next(function (data)
					if data and data.texture then
						mod.medal_textures[key] = data.texture
					end
				end):catch(function ()
					return nil
				end)
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------------
-- Sounds: the game's own sound events, played by name (nothing is copied or shipped). Numbered for /gm_sound.
-- ---------------------------------------------------------------------------------------------------
local SOUNDS = {
	"wwise/events/weapon/play_indicator_weakspot",
	"wwise/events/weapon/play_indicator_crit",
	"wwise/events/weapon/play_indicator_weakspot_armored",
	"wwise/events/weapon/play_hit_indicator_vanguard_shield_break",
	"wwise/events/weapon/play_indicator_force_kill_2d",
	"wwise/events/ui/play_hud_objective_part_done",
	"wwise/events/ui/play_hud_objective_complete",
	"wwise/events/ui/play_hud_notifications_item_tier_1",
	"wwise/events/ui/play_hud_notifications_item_tier_2",
	"wwise/events/ui/play_hud_notifications_item_tier_3",
	"wwise/events/ui/play_hud_faith_ability_ready_full",
	"wwise/events/ui/play_hud_ability_off_cooldown",
	-- 13-16 (Nick, Dec 16): the weapon upgrade result tiers 1-3 and the mastery max rank-up.
	"wwise/events/ui/play_ui_item_result_ovelay_tier_1",
	"wwise/events/ui/play_ui_item_result_ovelay_tier_2",
	"wwise/events/ui/play_ui_item_result_ovelay_tier_3",
	"wwise/events/ui/play_ui_mastery_traits_rank_up_max",
	-- 17-20: more choices for the sound options.
	"wwise/events/ui/play_ui_mastery_traits_rank_up",
	"wwise/events/ui/play_ui_empower_weapon_max",
	"wwise/events/ui/play_ui_eor_mastery_xp_level_up",
	"wwise/events/ui/play_ui_havoc_eor_card_rank_up",
}

-- Small / medium / big medals each play the sound picked in the options (Nick, Dec 16).
-- Defaults: upgrade tier 1 / 2 / 3. The names match the option values.
local SOUND_CHOICES = {
	upgrade_1 = 13,
	upgrade_2 = 14,
	upgrade_3 = 15,
	rank_up_max = 16,
	rank_up = 17,
	empower_max = 18,
	eor_level_up = 19,
	havoc_rank_up = 20,
	objective_complete = 7,
}
local SOUND_DEFAULTS = {
	small = "upgrade_1",
	medium = "upgrade_2",
	big = "upgrade_3",
}

local function _size_sounds(size)
	local index = SOUND_CHOICES[mod:get("sound_" .. size) or SOUND_DEFAULTS[size]]

	return index and { index } or nil
end
-- The three levels for the new medals.
local SOUNDS_LEVEL = {
	normal = "small",
	rare = "medium",
	super = "big",
}

-- Sounds per multi-kill / streak medal (indexes into SOUNDS), rising with the medal.
local function _medal_sounds(slot, value)
	if slot == "multi" then
		if value >= 10 then
			return _size_sounds("big")
		elseif value >= 6 then
			return _size_sounds("medium")
		end

		return _size_sounds("small")
	end

	if value >= 90 then
		return _size_sounds("big")
	elseif value >= 50 then
		return _size_sounds("medium")
	end

	return _size_sounds("small")
end

local function _play_sound(index)
	local event = SOUNDS[index]
	local ui = Managers.ui

	if not event or not ui then
		return false
	end

	local ok = pcall(ui.play_2d_sound, ui, event)

	return ok
end

local function _play_sound_list(list)
	if mod:get("play_sounds") == false or not list then
		return
	end

	for i = 1, #list do
		_play_sound(list[i])
	end
end

-- ---------------------------------------------------------------------------------------------------
-- HUD feed. Multi-kill and streak medals each keep one slot and update in place (as before); every
-- other medal gets its own slot, repeats of the same medal stack as "x2", and extra medals wait.
-- ---------------------------------------------------------------------------------------------------
local function _feed_slots()
	local slots = mod:get("feed_slots") or 4

	return math.max(1, math.min(T.feed_slots_max, slots))
end

local function _feed_find(list, key)
	for i = 1, #list do
		if list[i].key == key then
			return list[i]
		end
	end

	return nil
end

local function _initials(name)
	local out = ""

	for word in string.gmatch(name or "", "%a+") do
		out = out .. string.upper(string.sub(word, 1, 1))

		if #out >= 3 then
			break
		end
	end

	return out
end

local function _feed_push(key, kind, value, name, image, level, label)
	local entry = _feed_find(mod.feed, key)
	local visible = entry ~= nil

	entry = entry or _feed_find(mod.feed_wait, key)

	if entry then
		if kind == "medal" then
			entry.times = entry.times + 1
			entry.name = entry.base_name .. " x" .. entry.times
		else
			entry.value = value
			entry.number_text = nil
			entry.name = name
			entry.base_name = name
			entry.image = image
		end

		if visible then
			entry.t_start = clock
		end

		return
	end

	entry = {
		key = key,
		kind = kind,
		value = value,
		name = name,
		base_name = name,
		image = image,
		level = level or "normal",
		label = label,
		times = 1,
		t_start = clock,
	}

	if #mod.feed < _feed_slots() then
		mod.feed[#mod.feed + 1] = entry
	else
		mod.feed_wait[#mod.feed_wait + 1] = entry
	end
end

local function _feed_update()
	local feed = mod.feed
	local wait = mod.feed_wait

	if #feed == 0 and #wait == 0 then
		return
	end

	local duration = math.max(mod:get("medal_seconds") or 3, 1)

	for i = #feed, 1, -1 do
		local age = clock - feed[i].t_start

		if age < 0 or age > duration then
			table.remove(feed, i)
		end
	end

	local slots = _feed_slots()

	while #wait > 0 and #feed < slots do
		local entry = table.remove(wait, 1)

		entry.t_start = clock
		feed[#feed + 1] = entry
	end
end

local function _feed_clear()
	mod.feed = {}
	mod.feed_wait = {}
end

local function _multi_id(count)
	if count >= T.chain_max then
		return "multi_20"
	end

	return "multi_" .. math.min(count, 11)
end

-- Pop a multi-kill ("multi") or kill streak ("streak") medal for the local player.
local function _show(slot, value)
	_play_sound_list(_medal_sounds(slot, value))

	local def = slot == "multi" and CATALOG[_multi_id(value)] or CATALOG["streak_" .. value]
	local name = def and def.name or ""

	_feed_push(slot, slot, value, name, mod.medal_image_key(slot, value), def and def.level)
end

-- Pop one of the new medals for the local player.
local function _show_medal(def)
	if mod:get("show_new_medals") == false then
		return
	end

	_play_sound_list(_size_sounds(SOUNDS_LEVEL[def.level] or "small"))
	_feed_push(def.id, "medal", 0, def.name, def.image, def.level, def.label or _initials(def.name))
end

-- ---------------------------------------------------------------------------------------------------
-- Player records and medal counting.
-- ---------------------------------------------------------------------------------------------------
local function _count(rec, id)
	rec.medals[id] = (rec.medals[id] or 0) + 1
	mod.panel_dirty = true
end

-- Give a medal: counted for the team panel for anyone, popped on the HUD only for the local player.
local function _award(rec, id)
	local def = CATALOG[id]

	if not def or not rec then
		return
	end

	_count(rec, id)

	if rec.is_local then
		_show_medal(def)
	end

	if mod:get("echo_kills") then
		mod:echo(tostring(rec.name) .. ": " .. def.name)
	end
end

local function _award_once(rec, id)
	if rec and not rec.medals[id] then
		_award(rec, id)
	end
end

-- Tier medals: each tier once per mission. `field` holds how many tiers this player already has.
local function _tier_check(rec, field, value, tiers)
	local index = rec[field] or 0

	while tiers[index + 1] and value >= tiers[index + 1][1] do
		index = index + 1
		rec[field] = index

		_award(rec, tiers[index][2])
	end
end

local function _new_rec(key, player)
	local local_player = _local_player()
	local ok_name, name = pcall(player.name, player)
	local ok_human, human = pcall(player.is_human_controlled, player)
	local rec = {
		key = key,
		name = ok_name and name or "?",
		is_local = local_player ~= nil and player == local_player,
		is_bot = ok_human and not human or false,
		created_t = clock,
		medals = {},
		kills = 0,
		elite_kills = 0,
		damage = 0,
		boss_damage = 0,
		gen_damage = 0,
		all_kills = 0,
		reap_n = {},
		reap_t = {},
		assists = 0,
		revives = 0,
		monster_kills = 0,
		chain_count = 0,
		last_kill_t = -math.huge,
		streak_count = 0,
		best_streak = 0,
		was_down = false,
		untouch = 0,
		gun = 0,
		sharp = 0,
		cold = 0,
		last_elite_t = -math.huge,
		de_n = 0,
		de_t = {},
		ext_n = 0,
		ext_t = {},
		rev_n = 0,
		rev_t = {},
		revived_t = -math.huge,
		col_t = -math.huge,
		lost_health = false,
		gren_t = -math.huge,
		gren_n = 0,
		gren_done = false,
		tank = 0,
		tank_pend = 0,
		tank_pend_t = -math.huge,
		tank_ok_t = -math.huge,
		tank_bad_t = -math.huge,
		tag_n = 0,
		tag_set = {},
		-- Scoreboard counts.
		special_kills = 0,
		elite_only_kills = 0,
		horde_kills = 0,
		melee_kills = 0,
		ranged_kills = 0,
		damage_taken = 0,
		friendly_fire = 0,
		downs = 0,
		deaths = 0,
		ammo_pickups = 0,
		health_stations = 0,
	}

	-- Class (name and icon) for the scoreboard header.
	local ok_profile, profile = pcall(player.profile, player)
	local archetype = ok_profile and type(profile) == "table" and profile.archetype

	if type(archetype) == "table" then
		local ok_loc, class_name = pcall(Localize, archetype.archetype_name)

		rec.class_name = ok_loc and type(class_name) == "string" and class_name or nil
		rec.class_icon = archetype.archetype_icon_large
	end

	for i = 1, T.dead_eye_count do
		rec.de_t[i] = -math.huge
	end

	for i = 1, T.exterminatus_count do
		rec.ext_t[i] = -math.huge
	end

	for i = 1, T.revved_up_count do
		rec.rev_t[i] = -math.huge
	end

	-- One timestamp ring per Reaper tier (ring size = that tier's kill count).
	for r = 1, #T.reaper do
		local times = {}

		for i = 1, T.reaper[r][1] do
			times[i] = -math.huge
		end

		rec.reap_n[r] = 0
		rec.reap_t[r] = times
	end

	recs[key] = rec
	mod.panel_dirty = true

	return rec
end

local function _rec_for_player(player)
	local key = player:unique_id()

	if key == nil then
		return nil
	end

	return recs[key] or _new_rec(key, player)
end

local function _rec_for_unit(unit)
	local rec = unit_to_rec[unit]

	if rec then
		return rec
	end

	local state_managers = Managers.state
	local spawn_manager = state_managers and state_managers.player_unit_spawn
	local player = spawn_manager and spawn_manager:owner(unit)

	if not player then
		return nil
	end

	return _rec_for_player(player)
end

-- A ring of the last `size` timestamps: true when all of them fall inside `window` seconds.
local function _ring_hit(times, index, size, window, t)
	index = index % size + 1
	times[index] = t

	local oldest = times[index % size + 1]

	return index, t - oldest <= window
end

local function _ring_clear(times, size)
	for i = 1, size do
		times[i] = -math.huge
	end
end

-- Every kill report ("died") from this player: total kills (kills_ tiers) and Reaper's Hour / Time Stands Still.
local function _on_raw_kill(rec)
	rec.all_kills = rec.all_kills + 1

	_tier_check(rec, "kills_i", rec.all_kills, T.kill_tiers)

	-- Unstoppable: kills while the local player's combat ability window is open (closed in _update_unstoppable).
	if rec.is_local and unst and not unst.done then
		unst.n = unst.n + 1

		if unst.n >= T.unstoppable_kills then
			unst.done = true

			_award(rec, "unstoppable")
		end
	end

	local reaper = T.reaper

	for r = 1, #reaper do
		local size = reaper[r][1]
		local times = rec.reap_t[r]

		if times then
			local hit

			rec.reap_n[r], hit = _ring_hit(times, rec.reap_n[r] or 0, size, T.reaper_window, clock)

			if hit then
				_award(rec, reaper[r][2])
				_ring_clear(times, size)
			end
		end
	end
end

-- The multi-kill chain is over: count its highest medal once for the team panel.
local function _end_chain(rec)
	local count = rec.chain_count

	if count >= 2 and mod:get("show_multikill") ~= false then
		_count(rec, _multi_id(count))
	end

	rec.chain_count = 0
	rec.last_kill_t = -math.huge
end

-- Downed or dead: the chain and streak end, but kill bookkeeping stays so late death messages are not recounted.
local function _reset_counts(rec)
	_end_chain(rec)

	rec.streak_count = 0
	-- Tank / Tag run like streaks: total and tier index start over (the tag "seen" set stays for the mission).
	rec.tank = 0
	rec.tank_pend = 0
	rec.tank_i = 0
	rec.tag_n = 0
	rec.tag_i = 0
end

-- An elite/special kill for the original multi-kill and kill-streak medals (same rules as v0.5.1).
local function _on_counted_kill(rec, t)
	if t - rec.last_kill_t > T.chain_window then
		_end_chain(rec)
	end

	rec.chain_count = rec.chain_count + 1
	rec.last_kill_t = t
	rec.streak_count = rec.streak_count + 1

	if rec.streak_count > rec.best_streak then
		rec.best_streak = rec.streak_count
	end

	local chain_count = rec.chain_count
	local streak_count = rec.streak_count

	if rec.is_local and mod:get("echo_kills") then
		mod:echo("kill  chain " .. chain_count .. "  streak " .. streak_count)
	end

	if rec.is_local and mod:get("show_multikill") ~= false and chain_count >= 2 and chain_count <= T.chain_max then
		_show("multi", chain_count)
	end

	if mod:get("show_streak") ~= false and streak_count <= T.streak_max and streak_count % T.streak_step == 0 then
		_count(rec, "streak_" .. streak_count)

		if rec.is_local then
			_show("streak", streak_count)
		end
	end
end

local function _score(rec)
	local plus = rec.special_kills * T.score_special_kill + rec.elite_only_kills * T.score_elite_kill + math.floor(rec.damage / T.score_damage_per_point) + math.floor(rec.boss_damage / T.score_boss_damage_per_point) + rec.assists * T.score_assist
	local minus = rec.downs * T.score_down + rec.deaths * T.score_death + math.floor(rec.damage_taken / T.score_damage_taken_per_point)

	return math.max(plus - minus, 0)
end

mod.player_score = _score

-- ---------------------------------------------------------------------------------------------------
-- A paired kill. K holds: rec, attacker_unit, unit, breed, t, weakspot, crit, damage, atype, profile,
-- dx/dy/dz (attack direction), dist (attacker to target, or nil), max_health.
-- ---------------------------------------------------------------------------------------------------
local function _collateral_excluded(rec, profile)
	local kind = rec.shot_kind

	if kind then
		return not T.collateral_kinds[kind]
	end

	if not profile then
		return true
	end

	local list = T.collateral_exclude

	for i = 1, #list do
		if string.find(profile, list[i], 1, true) then
			return true
		end
	end

	return false
end

local function _kill(k)
	local rec = k.rec
	local unit = k.unit
	local breed = k.breed
	local t = k.t
	local tags = breed and breed.tags
	local breed_name = breed and breed.name
	local elite = _counted_tags(tags)
	local boss = _is_boss_tags(tags)
	local ranged = k.atype == RANGED
	local damage = k.damage or 0
	local max_health = k.max_health

	-- Score: kills and damage (the killing hit is clamped to the health that was left).
	rec.kills = rec.kills + 1

	if elite then
		rec.elite_kills = rec.elite_kills + 1
	end

	-- Scoreboard: kills by enemy type (raw breed tags, not the medal options) and by attack type.
	if tags then
		if tags.special then
			rec.special_kills = rec.special_kills + 1
		elseif tags.elite then
			rec.elite_only_kills = rec.elite_only_kills + 1
		elseif tags.horde then
			rec.horde_kills = rec.horde_kills + 1
		end
	end

	if k.atype == MELEE then
		rec.melee_kills = rec.melee_kills + 1
	elseif ranged then
		rec.ranged_kills = rec.ranged_kills + 1
	end

	local credit = damage

	if boss then
		local sum = boss_sum[unit] or 0
		local full = max_health or boss_max[unit]

		if full and full > 0 then
			credit = math.min(damage, math.max(full - sum, 0))
		end
	elseif max_health then
		credit = math.min(damage, max_health)
	end

	rec.damage = rec.damage + credit

	if not boss then
		rec.gen_damage = rec.gen_damage + credit

		_tier_check(rec, "dmg_i", rec.gen_damage, T.damage_tiers)
	end

	local released = breed_name ~= T.mutator_daemonhost or dh_released[unit]

	if boss and released then
		rec.boss_damage = rec.boss_damage + credit

		_tier_check(rec, "titan_i", rec.boss_damage, T.titan)
	end

	-- One hit: nobody damaged it before, or only this attacker in the same instant (shotgun pellets).
	local first_by = first_hit_by[unit]
	local one_hit = first_by == nil or (first_by == k.attacker_unit and t - (first_hit_t[unit] or t) <= T.one_hit_window)

	-- Original medals.
	if elite then
		_on_counted_kill(rec, t)
	end

	-- First Strike: the first elite kill of the mission by anyone.
	if elite and not mission.first_strike_done then
		mission.first_strike_done = true

		if not mission.late_join then
			_award(rec, "first_strike")
		end
	end

	if elite then
		if k.weakspot then
			_award(rec, "headhunter")
		end

		if k.crit then
			_award(rec, "critical_judgment")
		end

		if one_hit then
			_award(rec, "one_and_done")
		end

		if t - rec.last_elite_t <= T.double_tap_window then
			_award(rec, "double_tap")

			rec.last_elite_t = -math.huge
		else
			rec.last_elite_t = t
		end

		if ranged then
			local hit

			rec.de_n, hit = _ring_hit(rec.de_t, rec.de_n, T.dead_eye_count, T.dead_eye_window, t)

			if hit then
				_award(rec, "dead_eye")
				_ring_clear(rec.de_t, T.dead_eye_count)
			end
		end

		local ext_hit

		rec.ext_n, ext_hit = _ring_hit(rec.ext_t, rec.ext_n, T.exterminatus_count, T.exterminatus_window, t)

		if ext_hit then
			_award(rec, "exterminatus")
			_ring_clear(rec.ext_t, T.exterminatus_count)
		end

		if t - rec.revived_t <= T.brink_window then
			_award(rec, "back_from_brink")
		end
	end

	if one_hit and breed_name and T.executioner_breeds[breed_name] then
		_award(rec, "executioner")
	end

	-- Savior / Guardian Angel / Overwatch / Interdimensional Hero: was this enemy holding a teammate?
	local daemonhost = breed_name and T.daemonhost_breeds[breed_name] or false
	local saved, guarded, warp_saved = false, false, false

	for _, other in pairs(recs) do
		if other ~= rec and other.dis_unit == unit and other.dis_t and other.dis_t >= t - T.disabler_window then
			local dis_type = other.dis_type

			if T.savior_types[dis_type] then
				saved = true
			elseif T.guardian_types[dis_type] then
				guarded = true
			elseif dis_type == "warp_grabbed" and other.prev_state ~= "dead" then
				warp_saved = true
			end

			other.dis_unit = nil
		end
	end

	if saved then
		_award(rec, "savior")
	end

	if guarded then
		_award(rec, "guardian_angel")
	end

	if (saved or guarded) and ranged and k.dist and k.dist >= T.overwatch_distance then
		_award(rec, "overwatch")
	end

	-- Not Today: a Mutant killed before it ever disabled anyone (seen in _sample_state).
	if breed_name and T.disabler_breeds[breed_name] and not has_disabled[unit] and not saved and not guarded then
		local holding = false

		for _, other in pairs(recs) do
			local dis = other.c_dis

			if dis and dis.is_disabled and dis.disabling_unit == unit then
				holding = true
			end
		end

		if not holding then
			_award(rec, "not_today")
		end
	end

	if daemonhost and released then
		_award(rec, "banisher")

		if warp_saved then
			_award(rec, "interdimensional_hero")
		end
	end

	if breed_name and T.monstrosity_breeds[breed_name] then
		rec.monster_kills = rec.monster_kills + 1

		-- Monster Hunter is a team medal: monsters killed by the whole team this mission. Everyone gets each tier once.
		mission.team_monster_kills = (mission.team_monster_kills or 0) + 1

		for _, r in pairs(recs) do
			_tier_check(r, "monster_i", mission.team_monster_kills, T.monster_hunter)
		end
	end

	-- v1.1: Trophy Hunter (team), and Last Round / Close Call / Ledge Clear / Warp Edge / Bomb Squad (local).
	local ok3, err3 = pcall(G3.kill, k, tags, breed_name, released)

	if not ok3 then
		_log_error_once("v1.1 kill", err3)
	end

	-- Return to Sender: this Pox Burster died from the stagger of this player's push. Now watch for anyone hit.
	if breed_name == T.bomber_breed and k.profile == T.bomber_instakill_profile and push_by[unit] == rec and t - (push_t[unit] or -math.huge) <= T.rts_push_window then
		rts_pending[#rts_pending + 1] = { rec = rec, t = clock, failed = false }
	end

	-- Local-player-only medals from the kill's damage profile and target.
	if rec.is_local then
		local profile = k.profile

		-- Grenadier: specials killed by one grenade (grenade kills grouped from the first one by time).
		if profile and T.grenade_profiles[profile] then
			if t - rec.gren_t > T.grenade_window then
				rec.gren_t = t
				rec.gren_n = 0
				rec.gren_done = false
			end

			if tags and tags.special then
				rec.gren_n = rec.gren_n + 1

				if rec.gren_n >= T.grenadier_specials and not rec.gren_done then
					rec.gren_done = true

					_award(rec, "grenadier")
				end
			end
		end

		-- Barrel Boom: killed by an exploding barrel this player set off.
		if profile and T.barrel_profiles[profile] then
			_award(rec, "barrel_boom")
		end

		-- Counter Snipe: this Sniper's laser was on the local player just now, and it had not hit anyone yet.
		local flag_t = snipe_flag[unit]

		if flag_t and breed_name == T.sniper_breed and not snipe_fired[unit] and t - flag_t <= T.counter_snipe_grace then
			_award(rec, "counter_snipe")
		end
	end

	snipe_flag[unit] = nil
	snipe_fired[unit] = nil
	lasers[unit] = nil

	-- Streak-style medals (any enemy).
	rec.untouch = rec.untouch + 1

	local untouchable = T.untouchable

	for i = 1, #untouchable do
		if rec.untouch == untouchable[i][1] then
			_award(rec, untouchable[i][2])
		end
	end

	if ranged then
		rec.gun = rec.gun + 1

		local gunslinger = T.gunslinger

		for i = 1, #gunslinger do
			if rec.gun == gunslinger[i][1] then
				_award(rec, gunslinger[i][2])
			end
		end

		-- A ranged kill is a shot fired.
		rec.cold = 0
	else
		rec.gun = 0
		rec.cold = rec.cold + 1

		if rec.cold > 0 and rec.cold % T.cold_steel_count == 0 then
			_award(rec, "cold_steel")
		end
	end

	if ranged and k.weakspot then
		rec.sharp = rec.sharp + 1

		if rec.sharp >= T.sharpshooter_count then
			_award(rec, "sharpshooter")

			rec.sharp = 0
		end
	else
		rec.sharp = 0
	end

	if ranged and k.dist and k.dist >= T.longshot_distance then
		_award(rec, "longshot")
	end

	-- Collateral: two kills by the same shot (same weapon profile, same instant, same direction).
	if ranged then
		local same = rec.col_profile ~= nil and rec.col_profile == k.profile and math.abs(t - rec.col_t) <= T.collateral_window

		if same then
			local dot = (rec.col_dx or 0) * k.dx + (rec.col_dy or 0) * k.dy + (rec.col_dz or 0) * k.dz

			same = dot >= T.collateral_min_dot
		end

		if same then
			if not rec.col_awarded and not _collateral_excluded(rec, k.profile) then
				rec.col_awarded = true

				_award(rec, "collateral")
			end
		else
			rec.col_profile = k.profile
			rec.col_dx, rec.col_dy, rec.col_dz = k.dx, k.dy, k.dz
			rec.col_awarded = false
		end

		rec.col_t = t
	end

	-- Revved Up: kills with a chain weapon (melee hit while the primary weapon is a chainsword / chainaxe).
	if k.atype == MELEE and rec.chain_weapon then
		local hit

		rec.rev_n, hit = _ring_hit(rec.rev_t, rec.rev_n, T.revved_up_count, T.revved_up_window, t)

		if hit then
			_award(rec, "revved_up")
			_ring_clear(rec.rev_t, T.revved_up_count)
		end
	end

	first_hit_by[unit] = nil
	first_hit_t[unit] = nil
	boss_sum[unit] = nil
	boss_max[unit] = nil
	push_by[unit] = nil
	push_t[unit] = nil
	dh_released[unit] = nil
end

-- ---------------------------------------------------------------------------------------------------
-- Pairing. Online clients get kill reports without the dead unit. Each such report is matched to the
-- server's death message: same damage profile, same attack direction, close in time.
-- ---------------------------------------------------------------------------------------------------
-- Safe position reads. Online, a stored position can be a value Vector3.to_elements rejects, and the
-- game removes its POSITION_LOOKUP and ALIVE tables while it changes state (leaving a mission).
local function _xyz(v)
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

local function _alive(unit)
	local alive = rawget(_G, "ALIVE")

	return alive ~= nil and unit ~= nil and alive[unit] ~= nil
end

local function _direction(v)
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

-- A zero direction (unknown) only matches when the two are almost simultaneous.
local function _direction_ok(a, b)
	if (a.x == 0 and a.y == 0 and a.z == 0) or (b.x == 0 and b.y == 0 and b.z == 0) then
		return math.abs(a.t - b.t) <= T.zero_direction_window, 0
	end

	local dot = a.x * b.x + a.y * b.y + a.z * b.z

	return dot >= T.min_direction_dot, dot
end

local function _distance(ax, ay, az, bx, by, bz)
	if not ax or not bx then
		return nil
	end

	local dx, dy, dz = ax - bx, ay - by, az - bz

	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function _fill_kill(report, death)
	K.rec = report.rec
	K.attacker_unit = report.attacker_unit
	K.unit = death.unit
	K.breed = death.breed
	K.t = report.t
	K.weakspot = report.weakspot
	K.crit = report.crit
	K.damage = report.damage
	K.atype = report.atype
	K.profile = report.profile
	K.dx, K.dy, K.dz = report.x, report.y, report.z
	K.max_health = death.max_health

	if report.hx then
		K.dist = _distance(report.ax, report.ay, report.az, report.hx, report.hy, report.hz)
	else
		K.dist = _distance(report.ax, report.ay, report.az, death.ux, death.uy, death.uz)
	end
end

-- Pair each no-unit kill report with the best matching death; both lists are pruned by age.
local function _match()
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

			if report.rec.is_local and mod:get("echo_kills") then
				mod:echo("online kill matched, gap " .. math.floor(math.abs(death.t - report.t) * 1000) .. " ms")
			end

			if not credited[death.unit] then
				credited[death.unit] = t

				_fill_kill(report, death)

				local ok, err = pcall(_kill, K)

				if not ok then
					_log_error_once("kill", err)
				end
			end

			_release(report)
			_release(death)
		elseif t - report.t > T.match_window then
			-- No death message ever matched (e.g. a destroyed prop): not counted.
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

-- A hit on a player: fails pending Return to Sender checks, and marks a ritual Daemonhost as released.
local function _on_player_hit(damage_profile, attacking_unit, attack_result, attacked_unit, damage)
	if attack_result == DODGED then
		return
	end

	-- Tank: the server sends every attack report to every client (attack_report_manager.lua:241), so this
	-- works for all players. toughness_absorbed(_melee) = the hit stayed inside toughness; `damage` is the
	-- health damage dealt (attack.lua:527, damage_taken_calculation.lua:339), > 0 for melee bleed-through.
	-- The report has no toughness amount, so _sample_tough reads it and pairs it with these marks.
	local victim = attacked_unit and unit_to_rec[attacked_unit]

	-- Scoreboard: health damage taken, and damage done to a teammate by a player.
	if victim and (damage or 0) > 0 then
		victim.damage_taken = victim.damage_taken + damage

		local shooter = attacking_unit and attacking_unit ~= attacked_unit and unit_to_rec[attacking_unit]

		if shooter then
			shooter.friendly_fire = shooter.friendly_fire + damage
		end
	end

	if victim then
		local results = AttackSettings.attack_results

		if (damage or 0) > 0 or attack_result == results.toughness_broken then
			victim.tank_bad_t = clock
		elseif attacking_unit and (attack_result == results.toughness_absorbed or attack_result == results.toughness_absorbed_melee) and _is_minion(_breed(attacking_unit)) then
			victim.tank_ok_t = clock
		end
	end

	if #rts_pending > 0 then
		local name = damage_profile and damage_profile.name
		local prefix = T.bomber_explosion_prefix

		if name and string.sub(name, 1, #prefix) == prefix then
			for i = 1, #rts_pending do
				rts_pending[i].failed = true
			end
		end
	end

	-- Counter Snipe: a Sniper that has hit any player has fired (missed shots cannot be seen by the client).
	if attacking_unit and (lasers[attacking_unit] ~= nil or snipe_flag[attacking_unit] ~= nil) then
		snipe_fired[attacking_unit] = true
	end

	if attacking_unit and not unit_to_rec[attacking_unit] then
		local breed = _breed(attacking_unit)

		if breed and breed.name == T.mutator_daemonhost then
			dh_released[attacking_unit] = true
		end
	end
end

local function _on_attack_result(damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, hit_weakspot, damage, attack_result, attack_type, is_critical_strike)
	if not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	if attacked_unit and unit_to_rec[attacked_unit] then
		_on_player_hit(damage_profile, attacking_unit, attack_result, attacked_unit, damage)

		return
	end

	local rec = attacking_unit and _rec_for_unit(attacking_unit)

	if not rec then
		return
	end

	-- v1.1: Ledge Clear hit times and Bulldozer groups (local player's reports only).
	if rec.is_local then
		local ok3, err3 = pcall(G3.report, rec, attacked_unit, damage_profile, attack_type)

		if not ok3 then
			_log_error_once("v1.1 report", err3)
		end
	end

	damage = damage or 0

	if attack_result == DIED then
		-- Raw kill count, online report without a unit (cannot be filtered to enemies; counted once here).
		if not attacked_unit then
			local raw_ok, raw_err = pcall(_on_raw_kill, rec)

			if not raw_ok then
				_log_error_once("raw kill", raw_err)
			end
		end

		local x, y, z = _direction(attack_direction)
		local ax, ay, az = _unit_xyz(attacking_unit)
		local hx, hy, hz = _xyz(hit_world_position)

		if attacked_unit then
			-- The report carries the unit (host/solo, or an online death that plays an animation).
			if credited[attacked_unit] then
				return
			end

			local breed = _breed(attacked_unit)

			if not _is_minion(breed) then
				return
			end

			credited[attacked_unit] = clock

			-- Raw kill count: a real enemy, counted once.
			local raw_ok, raw_err = pcall(_on_raw_kill, rec)

			if not raw_ok then
				_log_error_once("raw kill", raw_err)
			end

			-- Drop this unit's own death message so a later report cannot pair with it and be lost.
			for j = #deaths, 1, -1 do
				if deaths[j].unit == attacked_unit then
					_release(table.remove(deaths, j))
				end
			end

			K.rec = rec
			K.attacker_unit = attacking_unit
			K.unit = attacked_unit
			K.breed = breed
			K.t = clock
			K.weakspot = hit_weakspot
			K.crit = is_critical_strike
			K.damage = damage
			K.atype = attack_type
			K.profile = damage_profile and damage_profile.name
			K.dx, K.dy, K.dz = x, y, z
			K.max_health = _safe_max_health(attacked_unit)

			if hx then
				K.dist = _distance(ax, ay, az, hx, hy, hz)
			else
				local ux, uy, uz = _unit_xyz(attacked_unit)

				K.dist = _distance(ax, ay, az, ux, uy, uz)
			end

			_kill(K)

			return
		end

		-- Online client: no unit in the report; match it to the server's death message.
		local report = _acquire()

		report.rec = rec
		report.attacker_unit = attacking_unit
		report.profile = damage_profile and damage_profile.name
		report.x, report.y, report.z = x, y, z
		report.t = clock
		report.weakspot = hit_weakspot
		report.crit = is_critical_strike
		report.damage = damage
		report.atype = attack_type
		report.ax, report.ay, report.az = ax, ay, az
		report.hx, report.hy, report.hz = hx, hy, hz
		reports[#reports + 1] = report

		_match()

		return
	end

	-- A hit on a living enemy.
	if not attacked_unit then
		return
	end

	local is_push = attack_type == PUSH

	if damage <= 0 and not is_push then
		return
	end

	local breed = _breed(attacked_unit)
	if not _is_minion(breed) then
		return
	end

	local tags = breed.tags

	if is_push and breed.name == T.bomber_breed then
		push_by[attacked_unit] = rec
		push_t[attacked_unit] = clock
	end

	if damage <= 0 then
		return
	end

	local first_by = first_hit_by[attacked_unit]

	if first_by == nil then
		first_hit_by[attacked_unit] = attacking_unit
		first_hit_t[attacked_unit] = clock
	elseif first_by ~= attacking_unit then
		first_hit_by[attacked_unit] = false
	end

	rec.damage = rec.damage + damage

	if not _is_boss_tags(tags) then
		rec.gen_damage = rec.gen_damage + damage

		_tier_check(rec, "dmg_i", rec.gen_damage, T.damage_tiers)
	end

	if _is_boss_tags(tags) then
		if boss_max[attacked_unit] == nil then
			boss_max[attacked_unit] = _safe_max_health(attacked_unit) or false
		end

		boss_sum[attacked_unit] = (boss_sum[attacked_unit] or 0) + damage

		if breed.name ~= T.mutator_daemonhost or dh_released[attacked_unit] then
			rec.boss_damage = rec.boss_damage + damage

			_tier_check(rec, "titan_i", rec.boss_damage, T.titan)
		end
	end
end

local function _on_minion_dead(unit, attack_direction, hit_zone_name, damage_profile_name)
	if not mission.active or mission.ended or not mod:is_enabled() or not unit or credited[unit] then
		return
	end

	-- The game can report the same death twice (hit during the death animation).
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
	death.max_health = _safe_max_health(unit)

	death.ux, death.uy, death.uz = _unit_xyz(unit)

	deaths[#deaths + 1] = death

	_match()
end

mod:hook_safe(CLASS.AttackReportManager, "add_attack_result", function (self, damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, hit_weakspot, damage, attack_result, attack_type, damage_efficiency, is_critical_strike)
	local ok, err = pcall(_on_attack_result, damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, hit_weakspot, damage, attack_result, attack_type, is_critical_strike)

	if not ok then
		_log_error_once("kill report", err)
	end
end)

mod:hook_safe(CLASS.MinionDeathManager, "set_dead", function (self, unit, attack_direction, hit_zone_name, damage_profile_name)
	local ok, err = pcall(_on_minion_dead, unit, attack_direction, hit_zone_name, damage_profile_name)

	if not ok then
		_log_error_once("death", err)
	end
end)

-- ---------------------------------------------------------------------------------------------------
-- Team support medals from watching synced player state.
-- ---------------------------------------------------------------------------------------------------
-- `victim` was just revived / pulled up / freed / rescued: credit the teammate who was doing that interaction.
local function _on_assisted(victim, kind)
	if kind == "revive" then
		victim.revived_t = clock
	end

	local helper

	for _, other in pairs(recs) do
		if other ~= victim and other.int_tpl == kind and other.int_t and clock - other.int_t <= T.assist_window then
			if not helper or other.int_t > helper.int_t then
				helper = other
			end
		end
	end

	if not helper then
		return
	end

	helper.int_tpl = nil
	helper.assists = helper.assists + 1

	if kind == "revive" then
		helper.revives = helper.revives + 1

		_tier_check(helper, "lifeline_i", helper.revives, T.lifeline)
	elseif kind == "pull_up" or kind == "remove_net" then
		_award(helper, "lifted_up")
	end

	mod.panel_dirty = true
end

local function _bind_unit(rec, player, unit)
	if rec.unit then
		unit_to_rec[rec.unit] = nil
	end

	rec.unit = unit
	rec.c_state, rec.c_dis, rec.c_int, rec.c_inv, rec.c_wa, rec.c_mg, rec.c_sec, rec.c_lug = nil, nil, nil, nil, nil, nil, nil, nil
	rec.health_ext = nil
	rec.tough_ext = nil
	rec.prev_td = nil
	rec.prev_state = nil
	rec.prev_dmg = nil
	rec.prev_perm = nil
	rec.prev_clip = nil
	rec.prev_action = nil
	rec.prev_action_t = nil
	rec.prev_pocket = nil
	rec.prev_primary = nil
	rec.c_place = nil
	rec.sup_base = nil
	rec.prev_reserve = nil
	rec.was_down = false

	-- New mission, respawn or unit swap: the multi-kill chain and kill streak start fresh (as before).
	_reset_counts(rec)

	if not unit then
		return
	end

	unit_to_rec[unit] = rec

	local unit_data_extension = ScriptUnit.has_extension(unit, "unit_data_system")

	if unit_data_extension then
		rec.c_state = unit_data_extension:read_component("character_state")
		rec.c_dis = unit_data_extension:read_component("disabled_character_state")
		rec.c_int = unit_data_extension:read_component("interacting_character_state")
		rec.c_inv = unit_data_extension:read_component("inventory")
		rec.c_wa = unit_data_extension:read_component("weapon_action")
		rec.c_mg = unit_data_extension:read_component("minigame_character_state")
		rec.c_sec = unit_data_extension:read_component("slot_secondary")

		-- Optional: a failed read only turns off Power Restored for this player.
		local lug_ok, lug_component = pcall(unit_data_extension.read_component, unit_data_extension, "slot_luggable")

		rec.c_lug = lug_ok and lug_component or nil

		-- Field Supplier: where the local player's crate goes (action_place component, written by
		-- ActionPlaceBase for the local unit: action_place_base.lua:16, player_unit_data_component_config.lua:868).
		if rec.is_local then
			local place_ok, place_component = pcall(unit_data_extension.read_component, unit_data_extension, "action_place")

			rec.c_place = place_ok and place_component or nil
		end
	end

	-- Last Reject Standing: a teammate with no unit counts as dead only after they have had one (not still spawning).
	rec.had_unit = true

	rec.health_ext = ScriptUnit.has_extension(unit, "health_system")
	rec.name = player:name() or rec.name

	-- Did we join a mission already under way? (The client's gameplay clock follows the server's.)
	if rec.is_local and mission.late_join == nil then
		local time_manager = Managers.time
		local gameplay_t = time_manager and time_manager:has_timer("gameplay") and time_manager:time("gameplay") or 0

		mission.late_join = gameplay_t > T.late_join_seconds

		mod:info("late join check: gameplay_t " .. math.floor(gameplay_t) .. ", late_join " .. tostring(mission.late_join))
	end
end

local function _sample_state(rec)
	local character_state = rec.c_state

	if not character_state then
		return
	end

	local state = character_state.state_name
	local prev = rec.prev_state

	if state ~= prev then
		if prev == "knocked_down" and state == "walking" then
			_on_assisted(rec, "revive")
		elseif prev == "ledge_hanging" and state == "ledge_hanging_pull_up" then
			_on_assisted(rec, "pull_up")
		elseif prev == "netted" and state == "walking" then
			_on_assisted(rec, "remove_net")
		elseif prev == "hogtied" and state == "walking" then
			_on_assisted(rec, "rescue")
		end

		-- Scoreboard: downs and deaths.
		if state == "knocked_down" then
			rec.downs = rec.downs + 1
		elseif state == "dead" then
			rec.deaths = rec.deaths + 1
		end

		rec.prev_state = state
	end

	local down = PlayerUnitStatus.is_knocked_down(character_state) or PlayerUnitStatus.is_dead(character_state) or PlayerUnitStatus.is_hogtied(character_state)

	if down and not rec.was_down then
		_reset_counts(rec)

		mission.any_down = true
	end

	rec.was_down = down and true or false

	-- Snapshot of who is holding this player (the server clears it when the enemy dies).
	local disabled = rec.c_dis

	if disabled and disabled.is_disabled then
		local disabling_unit = disabled.disabling_unit

		if disabling_unit then
			local disabling_type = disabled.disabling_type

			rec.dis_unit = disabling_unit
			rec.dis_type = disabling_type
			rec.dis_t = clock
			has_disabled[disabling_unit] = clock

			if disabling_type == "warp_grabbed" then
				dh_released[disabling_unit] = true
			end
		end
	end

	local interacting = rec.c_int

	if interacting then
		local template = interacting.interaction_template

		if template and template ~= "none" then
			rec.int_tpl = template
			rec.int_t = clock
		end

		-- Scoreboard: ammo and health station uses (counted when the interaction starts).
		if template ~= rec.sb_tpl then
			if template == "ammunition" then
				rec.ammo_pickups = rec.ammo_pickups + 1
			elseif template == "health_station" then
				rec.health_stations = rec.health_stations + 1
			end

			rec.sb_tpl = template
		end
	end

	if state == "minigame" then
		local minigame = rec.c_mg

		if minigame then
			rec.mg_t = clock
			rec.mg_level = minigame.interface_is_level_unit
			rec.mg_lid = minigame.interface_level_unit_id
			rec.mg_gid = minigame.interface_game_object_id
		end
	end
end

-- Health damage only (toughness does not count): resets Untouchable and fails Germaphobe.
local function _sample_health(rec)
	local health_extension = rec.health_ext

	if not health_extension then
		return
	end

	local damage = health_extension:damage_taken() or 0
	local permanent = health_extension:permanent_damage_taken() or 0
	local epsilon = T.health_epsilon
	local prev_damage = rec.prev_dmg

	if prev_damage == nil then
		-- First look at this unit: already hurt means it lost health before we were watching.
		if damage > epsilon or permanent > epsilon then
			rec.lost_health = true
		end
	elseif damage > prev_damage + epsilon or permanent > rec.prev_perm + epsilon then
		rec.lost_health = true
		rec.untouch = 0
	end

	rec.prev_dmg = damage
	rec.prev_perm = permanent
end

-- Tank: toughness_damage() exists on every player's toughness extension, host or client, local or husk
-- (player_unit_toughness_extension.lua:92, player_husk_toughness_extension.lua:29 = synced game object field).
-- Rises are pooled from the first one; after tank_window seconds the pool counts if an enemy hit stayed inside
-- toughness (tank_ok_t) and no hit cost health or broke toughness (tank_bad_t) around it. Anything else that
-- drains toughness has no matching report and is dropped.
local function _sample_tough(rec)
	local ext = rec.tough_ext

	if ext == nil then
		ext = ScriptUnit.has_extension(rec.unit, "toughness_system") or false
		rec.tough_ext = ext
	end

	if not ext then
		return
	end

	local td = ext:toughness_damage() or 0
	local prev = rec.prev_td

	rec.prev_td = td

	if prev and td > prev then
		if rec.tank_pend <= 0 then
			rec.tank_pend_t = clock
		end

		rec.tank_pend = rec.tank_pend + (td - prev)
	end

	local pend = rec.tank_pend
	local window = T.tank_window

	if pend <= 0 or clock - rec.tank_pend_t < window then
		return
	end

	local from = rec.tank_pend_t - window

	rec.tank_pend = 0

	if rec.tank_bad_t >= from or rec.tank_ok_t < from then
		return
	end

	rec.tank = rec.tank + pend

	_tier_check(rec, "tank_i", rec.tank, T.tank_tiers)
end

local function _is_chain_weapon(item_name)
	if type(item_name) ~= "string" then
		return false
	end

	local list = T.chain_weapon_patterns

	for i = 1, #list do
		if string.find(item_name, list[i], 1, true) then
			return true
		end
	end

	return false
end

-- Field Supplier: a crate the local player just placed. The crate's own position comes from the action_place
-- component (the placement aim point); if that cannot be read, the player's own position is used.
-- medical_crate_pocketable.lua:23 = place_deployable, ammo_cache_pocketable.lua:22 = place_pickup.
local function _note_supply(rec)
	local kind

	if rec.give_tpl == "medical_crate_pocketable" then
		kind = "medical"
	elseif rec.give_tpl == "ammo_cache_pocketable" then
		kind = "ammo"
	else
		return
	end

	local place = rec.c_place
	local x, y, z

	if place then
		x, y, z = _xyz(place.position)
	end

	if not x or (x == 0 and y == 0 and z == 0) then
		x, y, z = _unit_xyz(rec.unit)
	end

	if not x then
		return
	end

	-- Fresh readings for every teammate, so nothing from before this crate counts.
	for _, other in pairs(recs) do
		other.sup_base = nil
		other.prev_reserve = nil
	end

	supplies[#supplies + 1] = { kind = kind, t = clock, x = x, y = y, z = z }
end

-- Weapon actions and inventory: shots fired (Cold Steel), crates given or placed (Field Assistant).
local function _sample_weapon(rec)
	local weapon_action = rec.c_wa
	local inventory = rec.c_inv

	if weapon_action then
		local action_name = weapon_action.current_action_name
		local start_t = weapon_action.start_t

		if action_name ~= rec.prev_action or start_t ~= rec.prev_action_t then
			rec.prev_action = action_name
			rec.prev_action_t = start_t

			if action_name and action_name ~= "none" then
				local template_name = weapon_action.template_name
				local template = template_name and WeaponTemplates[template_name]
				local action = template and template.actions and template.actions[action_name]
				local kind = action and action.kind

				if kind then
					if T.shot_kinds[kind] then
						rec.cold = 0
						rec.shot_kind = kind
					end

					if T.field_assistant_kinds[kind] and T.field_assistant_templates[template_name] then
						rec.give_t = clock
						rec.give_kind = kind
						rec.give_tpl = template_name
					end
				end
			end
		end
	end

	if not inventory then
		return
	end

	local primary = inventory.slot_primary

	if primary ~= rec.prev_primary then
		rec.prev_primary = primary
		rec.chain_weapon = _is_chain_weapon(primary)
	end

	local pocketable = inventory.slot_pocketable
	local prev_pocketable = rec.prev_pocket

	if prev_pocketable and prev_pocketable ~= "not_equipped" and pocketable == "not_equipped" and rec.give_t and clock - rec.give_t <= T.give_window then
		rec.give_t = nil

		_award(rec, "field_assistant")

		-- Field Supplier: remember where the local player placed a crate (not a hand-over).
		if rec.is_local and (rec.give_kind == "place_deployable" or rec.give_kind == "place_pickup") then
			local supply_ok, supply_err = pcall(_note_supply, rec)

			if not supply_ok then
				_log_error_once("field supplier place", supply_err)
			end
		end
	end

	rec.prev_pocket = pocketable

	-- Ammo leaving the clip while the gun is out = a shot, hit or miss.
	local secondary = rec.c_sec

	if secondary and inventory.wielded_slot == "slot_secondary" then
		local clip = Ammo.current_ammo_in_clips(secondary)
		local prev_clip = rec.prev_clip

		if prev_clip and clip < prev_clip then
			rec.cold = 0
		end

		rec.prev_clip = clip
	else
		rec.prev_clip = nil
	end
end

-- Power Restored: remember who last held each luggable (slot_luggable is synced for every player).
local function _sample_luggable(rec)
	local luggable = rec.c_lug
	local held = luggable and luggable.existing_unit_3p

	if held then
		lug_by[held] = rec
		lug_t[held] = clock
	end
end

local function _is_power_cell(unit)
	local ok, name = pcall(Unit.get_data, unit, "pickup_type")

	return ok and type(name) == "string" and string.find(name, T.power_cell_pattern, 1, true) ~= nil
end

-- A luggable was locked into a socket (server and clients both run this). Credit its last carrier.
local function _on_socketed(luggable_unit)
	if not mission.active or mission.ended or not mod:is_enabled() or not luggable_unit or lug_socketed[luggable_unit] then
		return
	end

	local rec = lug_by[luggable_unit]

	-- Never seen carried (e.g. sockets already filled when we joined, or a pre-placed cell): no credit.
	if not rec or clock - (lug_t[luggable_unit] or -math.huge) > T.power_cell_window then
		return
	end

	if not _is_power_cell(luggable_unit) then
		return
	end

	lug_socketed[luggable_unit] = true

	_award(rec, "power_cell")
end

mod:hook_safe(CLASS.LuggableSocketExtension, "socket_luggable", function (self, luggable_unit)
	local ok, err = pcall(_on_socketed, luggable_unit)

	if not ok then
		_log_error_once("power cell", err)
	end
end)

-- Relic Bearer: the local player picked up the mission's Martyr's Skull (this runs on the client for the
-- local player's own interaction; teammates' pickups are not visible to us).
local function _on_skull(interactor_unit, result)
	if not mission.active or mission.ended or not mod:is_enabled() or result ~= "success" or not interactor_unit then
		return
	end

	local rec = unit_to_rec[interactor_unit]

	if rec and rec.is_local then
		_award_once(rec, "martyr_skull")
	end
end

mod:hook_safe(CLASS.PenanceCollectibleInteraction, "stop", function (self, world, interactor_unit, unit_data_component, t, result, interactor_is_server)
	local ok, err = pcall(_on_skull, interactor_unit, result)

	if not ok then
		_log_error_once("martyr skull", err)
	end
end)

-- Warp Aegis: watch the local player's Telekine Shields (see T.aegis_* for the rule).
local function _on_shield_init(ext, unit)
	if not mission.active or mission.ended or not mod:is_enabled() or not ext or not unit then
		return
	end

	local player = _local_player()
	local local_unit = player and player.player_unit

	if local_unit and ext.owner_unit == local_unit then
		shields[unit] = { ext = ext, prev = 0, covered = 0, done = false }
	end
end

mod:hook_safe(CLASS.PsykerForceFieldUnitExtension, "init", function (self, extension_init_context, unit)
	local ok, err = pcall(_on_shield_init, self, unit)

	if not ok then
		_log_error_once("shield init", err)
	end
end)

mod:hook_safe(CLASS.PsykerForceFieldUnitExtension, "destroy", function (self)
	local unit = rawget(self, "_unit")

	if unit then
		shields[unit] = nil
	end
end)

-- Hits absorbed so far. The server's own extension reports damage_taken 0 (solo / host), so also use
-- max - current; on clients the husk extension's damage_taken is the synced hit count.
local function _shield_hits(health_extension)
	local taken = health_extension:damage_taken() or 0
	local max_health = health_extension:max_health() or 0
	local current = health_extension:current_health() or 0

	return math.max(taken, max_health - current)
end

-- Is any teammate (not the psyker) inside the dome, or near the wall?
local function _shield_covers_teammate(ext, shield_unit)
	local local_player = _local_player()
	local local_unit = local_player and local_player.player_unit
	local sphere = ext:is_sphere_shield()
	local sx, sy, sz = _unit_xyz(shield_unit)

	for _, rec in pairs(recs) do
		local unit = rec.unit

		if unit and unit ~= local_unit and _alive(unit) then
			local x, y, z = _unit_xyz(unit)

			if x then
				if sphere then
					if ext:is_unit_colliding(Vector3(x, y, z), T.aegis_body_radius) then
						return true
					end
				else
					local dist = _distance(x, y, z, sx, sy, sz)

					if dist and dist <= T.aegis_wall_distance then
						return true
					end
				end
			end
		end
	end

	return false
end

local function _update_shield(unit, shield)
	local ok_alive, alive = pcall(Unit.alive, unit)

	if not ok_alive or not alive or rawget(shield.ext, "is_expired") then
		shields[unit] = nil
	elseif not shield.done then
		shield.health = shield.health or ScriptUnit.has_extension(unit, "health_system")

		local health_extension = shield.health

		if health_extension then
			local hits = _shield_hits(health_extension)

			if hits > shield.prev then
				local gained = hits - shield.prev

				shield.prev = hits

				if _shield_covers_teammate(shield.ext, unit) then
					shield.covered = shield.covered + gained

					if shield.covered >= T.aegis_hits then
						shield.done = true

						local player = _local_player()
						local rec = player and player.player_unit and unit_to_rec[player.player_unit]

						if rec then
							_award(rec, "warp_aegis")
						end
					end
				end
			end
		end
	end
end

local function _update_shields()
	for unit, shield in pairs(shields) do
		local ok, err = pcall(_update_shield, unit, shield)

		if not ok then
			shields[unit] = nil

			_log_error_once("warp aegis", err)
		end
	end
end

local function _count_buffs(unit)
	local buff_extension = ScriptUnit.has_extension(unit, "buff_system")
	local buffs = buff_extension and buff_extension:buffs()

	if not buffs then
		return 0
	end

	local count = 0

	for i = 1, #buffs do
		local buff = buffs[i]

		if buff and buff:has_hud() and not buff:is_negative() then
			local show = true

			if buff._show_in_hud then
				show = buff:_show_in_hud()
			end

			if show then
				count = count + 1
			end
		end
	end

	return count
end

local function _sample_player(player)
	local rec = _rec_for_player(player)

	if not rec then
		return
	end

	local unit = player.player_unit

	rec.seen_t = clock

	if unit ~= rec.unit then
		local ok, err = pcall(_bind_unit, rec, player, unit)

		if not ok then
			_log_error_once("bind unit", err)
		end
	end

	if not _alive(unit) then
		return
	end

	local ok, err = pcall(_sample_state, rec)

	if not ok then
		_log_error_once("player state", err)
	end

	ok, err = pcall(_sample_health, rec)

	if not ok then
		_log_error_once("player health", err)
	end

	ok, err = pcall(_sample_tough, rec)

	if not ok then
		_log_error_once("player toughness", err)
	end

	ok, err = pcall(_sample_weapon, rec)

	if not ok then
		_log_error_once("player weapon", err)
	end

	ok, err = pcall(_sample_luggable, rec)

	if not ok then
		_log_error_once("player luggable", err)
	end

	-- v1.1: Close Call health, Perfect Guard block window, Warp Edge peril (local player only).
	if rec.is_local then
		ok, err = pcall(G3.sample, rec)

		if not ok then
			_log_error_once("v1.1 sample", err)
		end
	end
end

-- Hold Still: the server tells every client who stimmed whom.
local function _on_team_assist(assisting_peer_id, assisting_local_player_id, assist_type)
	if not mission.active or mission.ended or not mod:is_enabled() or not T.stim_types[assist_type] then
		return
	end

	local player_manager = Managers.player
	local player = player_manager and player_manager:player(assisting_peer_id, assisting_local_player_id)
	local rec = player and _rec_for_player(player)

	if rec then
		_award(rec, "hold_still")
	end
end

mod:hook_safe(CLASS.PlayerManager, "_show_team_assist_notification", function (self, assisting_peer_id, assisting_local_player_id, assisted_peer_id, assisted_local_player_id, assist_type)
	local ok, err = pcall(_on_team_assist, assisting_peer_id, assisting_local_player_id, assist_type)

	if not ok then
		_log_error_once("team assist", err)
	end
end)

-- Beep Booper: a minigame finished; the medal goes to the player who was using that terminal.
local function _on_minigame_done(unit_id, is_level_unit)
	if not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	-- The same completion can reach us twice (the network message and the game object's own call).
	if mission.mg_last_id == unit_id and mission.mg_last_t and clock - mission.mg_last_t <= T.minigame_window then
		return
	end

	mission.mg_last_id = unit_id
	mission.mg_last_t = clock

	local matched = false
	local recent, recent_count = nil, 0

	for _, rec in pairs(recs) do
		if rec.mg_t and clock - rec.mg_t <= T.minigame_window then
			recent = rec
			recent_count = recent_count + 1

			local same

			if is_level_unit then
				same = rec.mg_level and rec.mg_lid == unit_id
			else
				same = not rec.mg_level and rec.mg_gid == unit_id
			end

			if same then
				matched = true
				rec.mg_t = nil

				_award(rec, "beep_booper")
			end
		end
	end

	-- No id matched but exactly one player was in a minigame: it was theirs.
	if not matched and recent_count == 1 then
		recent.mg_t = nil

		_award(recent, "beep_booper")
	end
end

mod:hook_safe(CLASS.MinigameSystem, "rpc_minigame_sync_completed", function (self, channel_id, unit_id, is_level_unit)
	local ok, err = pcall(_on_minigame_done, unit_id, is_level_unit)

	if not ok then
		_log_error_once("minigame", err)
	end
end)

local function _on_minigame_complete(self)
	local ok, err = pcall(_on_minigame_done, self._minigame_unit_id, self._is_level_unit)

	if not ok then
		_log_error_once("minigame", err)
	end
end

-- class() copies parent methods into each subclass, so each minigame type is hooked on its own
-- (Drill has its own complete that calls MinigameBase's). Duplicate calls are filtered above.
mod:hook_safe(CLASS.MinigameBase, "complete", _on_minigame_complete)

for _, class_name in ipairs({ "MinigameBalance", "MinigameDecodeSearch", "MinigameDecodeSymbols", "MinigameExpeditionMap", "MinigameFrequency", "MinigameScan" }) do
	local class_table = CLASS[class_name]

	if class_table then
		local ok, err = pcall(mod.hook_safe, mod, class_table, "complete", _on_minigame_complete)

		if not ok then
			_log_error_once("minigame hook", err)
		end
	end
end

-- Tag: SmartTagSystem._create_tag_locally runs on the server and on every client for each new tag
-- (smart_tag_system.lua:560; client path rpc_set_smart_tag :855, hot-join resync :884 passes is_hotjoin_synced).
-- Enemy tags (enemy_over_here / _veteran, companion attack orders) only target enemy breeds
-- (smart_tag_extension.lua:205-219); _is_minion also drops companions (breed_type "companion").
local function _on_tag(template_name, tagger_unit, target_unit, is_hotjoin_synced)
	-- Player enemy pings only: companion attack orders could be spammed to farm tiers.
	if template_name ~= "enemy_over_here" and template_name ~= "enemy_over_here_veteran" then
		return
	end

	if is_hotjoin_synced or not tagger_unit or not target_unit then
		return
	end

	if not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local rec = unit_to_rec[tagger_unit]

	if not rec or not rec.is_local or rec.tag_set[target_unit] then
		return
	end

	local health_alive = rawget(_G, "HEALTH_ALIVE")

	if not _alive(target_unit) or (health_alive and not health_alive[target_unit]) or not _is_minion(_breed(target_unit)) then
		return
	end

	rec.tag_set[target_unit] = true
	rec.tag_n = rec.tag_n + 1

	_tier_check(rec, "tag_i", rec.tag_n, T.tag_tiers)
end

if CLASS.SmartTagSystem then
	local ok, err = pcall(mod.hook_safe, mod, CLASS.SmartTagSystem, "_create_tag_locally", function (self, tag_id, template_name, tagger_unit, target_unit, target_location, replies, is_hotjoin_synced)
		local tag_ok, tag_err = pcall(_on_tag, template_name, tagger_unit, target_unit, is_hotjoin_synced)

		if not tag_ok then
			_log_error_once("tag", tag_err)
		end
	end)

	if not ok then
		_log_error_once("tag hook", err)
	end
else
	_log_error_once("tag hook", "SmartTagSystem missing")
end

-- ---------------------------------------------------------------------------------------------------
-- Unstoppable, Counter Snipe, Field Supplier, Back in the Game, Last Reject Standing (local player only).
-- ---------------------------------------------------------------------------------------------------
local function _local_rec()
	local player = _local_player()
	local unit = player and player.player_unit

	return unit and unit_to_rec[unit] or nil, unit
end

local function _present(rec)
	return rec.seen_t ~= nil and clock - rec.seen_t <= 2
end

-- Unstoppable: the local player paid for a combat ability (player_unit_ability_extension.lua:962). On a client only
-- the local unit has a PlayerUnitAbilityExtension (others are husks); on a host bots have one too, so check the unit.
local function _on_ability_used(ext, ability_type)
	if not mission.active or mission.ended or not mod:is_enabled() or ability_type ~= "combat_ability" then
		return
	end

	local player = _local_player()
	local unit = rawget(ext, "_unit")

	if not player or not unit or unit ~= player.player_unit then
		return
	end

	if unst and clock - unst.t < T.unstoppable_retrigger then
		return
	end

	unst = { t = clock, n = 0, done = false, ext = ext, unit = unit }
end

mod:hook_safe(CLASS.PlayerUnitAbilityExtension, "consume_ability_usage_cost", function (self, ability_type)
	local ok, err = pcall(_on_ability_used, self, ability_type)

	if not ok then
		_log_error_once("unstoppable", err)
	end

	-- v1.1: Rallying Cry (shout / relic) and Bulldozer shock mine window.
	local ok3, err3 = pcall(G3.ability, self, ability_type)

	if not ok3 then
		_log_error_once("v1.1 ability", err3)
	end
end)

-- The ability's duration buff, as the HUD's ability icon reads it (hud_element_player_ability.lua:111-135;
-- ability_pause_resource_regen_settings player_unit_ability_extension.lua:1640, current_stacks buff_extension_base.lua:659).
local function _duration_buff_on(ext, unit)
	local settings = ext:ability_pause_resource_regen_settings("combat_ability")
	local buff_name = settings and settings.duration_tracking_buff
	local buff_extension = buff_name and ScriptUnit.has_extension(unit, "buff_system")

	if not buff_extension then
		return false
	end

	if type(buff_name) == "table" then
		for _, name in ipairs(buff_name) do
			if buff_extension:current_stacks(name) > 0 then
				return true
			end
		end

		return false
	end

	return buff_extension:current_stacks(buff_name) > 0
end

-- Window stays open while the ability is active (is_ability_active, player_unit_ability_extension.lua:1267) or its
-- duration buff runs; abilities with neither (dash / charge) get a fixed window. Hard cap either way.
local function _update_unstoppable()
	local age = clock - unst.t

	if age > T.unstoppable_max or not _alive(unst.unit) then
		unst = nil

		return
	end

	if age <= T.unstoppable_fixed then
		return
	end

	local ext = unst.ext
	local ok_active, active = pcall(ext.is_ability_active, ext, "combat_ability")
	local ok_buff, buff = pcall(_duration_buff_on, ext, unst.unit)

	if not (ok_active and active) and not (ok_buff and buff) then
		unst = nil
	end
end

-- Counter Snipe: the Sniper's laser effect turns on and off (renegade_sniper_laser.lua:35 start, :102 stop; called
-- as template.start / template.stop with template_data.unit = the Sniper, effect_templates_handler.lua:104,130,196).
local function _on_laser(template_data, on)
	local unit = template_data and template_data.unit

	if not unit or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	if on then
		lasers[unit] = true
	else
		lasers[unit] = nil
	end
end

local laser_template = EffectTemplates and EffectTemplates[T.sniper_laser_template]

if laser_template and type(laser_template.start) == "function" and type(laser_template.stop) == "function" then
	mod:hook_safe(laser_template, "start", function (template_data)
		local ok, err = pcall(_on_laser, template_data, true)

		if not ok then
			_log_error_once("sniper laser", err)
		end
	end)

	mod:hook_safe(laser_template, "stop", function (template_data)
		local ok, err = pcall(_on_laser, template_data, false)

		if not ok then
			_log_error_once("sniper laser", err)
		end
	end)
end

-- Is this Sniper aiming at the local player? Synced game object fields "target_unit_id" (minion_perception_extension.lua:673)
-- and "laser_aim_position" (bt_sniper_shoot_action.lua:55, read by clients in renegade_sniper_laser.lua:24).
local function _check_sniper(unit, local_unit, game_session, unit_spawner)
	local id = unit_spawner:game_object_id(unit)

	if not id then
		return
	end

	local target_id = GameSession.game_object_field(game_session, id, "target_unit_id")
	local target = target_id and unit_spawner:unit(target_id)

	if target ~= local_unit then
		return
	end

	local ok_laser, laser_position = pcall(GameSession.game_object_field, game_session, id, "laser_aim_position")
	local lx, ly, lz

	if ok_laser then
		lx, ly, lz = _xyz(laser_position)
	end

	if lx then
		local px, py, pz = _unit_xyz(local_unit)

		if not px then
			return
		end

		-- Distance from the laser point to the player's body (a vertical line from the feet up).
		local cz = math.max(pz, math.min(lz, pz + T.counter_snipe_body_height))
		local dist = _distance(lx, ly, lz, px, py, cz)

		if not dist or dist > T.counter_snipe_radius then
			return
		end
	end

	snipe_flag[unit] = clock
end

local function _update_snipers()
	local _, local_unit = _local_rec()
	local state_managers = Managers.state
	local session_manager = state_managers and state_managers.game_session
	local unit_spawner = state_managers and state_managers.unit_spawner
	local game_session = session_manager and session_manager:game_session()

	for unit in pairs(lasers) do
		if not _alive(unit) then
			lasers[unit] = nil
		elseif local_unit and game_session and unit_spawner then
			local ok, err = pcall(_check_sniper, unit, local_unit, game_session, unit_spawner)

			if not ok then
				lasers[unit] = nil

				_log_error_once("counter snipe", err)
			end
		end
	end
end

-- Field Supplier. BEST GUESS: the server owns the crate and who uses it, so the client cannot see that a teammate
-- used OUR crate. Instead, for supplier_life seconds after the local player places a crate, a teammate inside
-- supplier_radius of where it was placed who gains supplier_heal of health (medical; measured from the lowest
-- health seen while near it, current_health_percent player_husk_health_extension.lua:96) or whose ammo reserve
-- goes up (ammo; current_ammunition_reserve, read like hud_element_player_panel_base.lua:1080 and ammo.lua:252)
-- counts. Other healing or ammo pickups near the crate can also count. One medal per teammate per supplier_cooldown.
local function _update_supplies()
	for i = #supplies, 1, -1 do
		if clock - supplies[i].t > T.supplier_life then
			table.remove(supplies, i)
		end
	end

	local local_rec = _local_rec()

	if #supplies == 0 or not local_rec then
		return
	end

	for _, rec in pairs(recs) do
		if not rec.is_local and _present(rec) and rec.unit and _alive(rec.unit) then
			local x, y, z = _unit_xyz(rec.unit)
			local near_medical, near_ammo = false, false

			if x then
				for i = 1, #supplies do
					local supply = supplies[i]
					local dist = _distance(x, y, z, supply.x, supply.y, supply.z)

					if dist and dist <= T.supplier_radius then
						if supply.kind == "medical" then
							near_medical = true
						else
							near_ammo = true
						end
					end
				end
			end

			local ready = clock - (rec.sup_t or -math.huge) >= T.supplier_cooldown
			local health_extension = rec.health_ext

			if near_medical and health_extension and not rec.was_down then
				local fraction = health_extension:current_health_percent() or 0
				local base = rec.sup_base

				if base == nil or fraction < base then
					rec.sup_base = fraction
				elseif fraction - base >= T.supplier_heal and ready then
					rec.sup_base = fraction
					rec.sup_t = clock
					ready = false

					_award(local_rec, "field_supplier")
				end
			else
				rec.sup_base = nil
			end

			local secondary = rec.c_sec
			local reserve = secondary and Ammo.current_ammo_in_reserve(secondary)

			if type(reserve) == "number" then
				if near_ammo and rec.prev_reserve and reserve > rec.prev_reserve and ready then
					rec.sup_t = clock

					_award(local_rec, "field_supplier")
				end

				rec.prev_reserve = reserve
			else
				rec.prev_reserve = nil
			end
		end
	end
end

-- Back in the Game: every other teammate is down, disabled or dead (no unit or dead = out). Read like
-- hud_element_player_panel_base.lua:817-825 (PlayerUnitStatus.is_disabled player_unit_status.lua:94; its list includes dead).
local function _only_one_up()
	local others = 0

	for _, rec in pairs(recs) do
		if not rec.is_local and _present(rec) then
			others = others + 1

			local state = rec.c_state

			if rec.unit and _alive(rec.unit) and state and not PlayerUnitStatus.is_disabled(state) then
				return false
			end
		end
	end

	return others >= 1
end

-- Revive / rescue / pull-up interactions run for the local interactor (interactor_extension.lua:325 start, :383 stop;
-- result "success" from interaction_settings.lua:16). class() copies methods, so each class is hooked on its own.
local function _on_assist_start(interactor_unit)
	if not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local local_rec, local_unit = _local_rec()

	if local_rec and interactor_unit == local_unit then
		mission.last_standing_flag = _only_one_up()
	end
end

local function _on_assist_stop(interactor_unit, result)
	if not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local local_rec, local_unit = _local_rec()

	if not local_rec or interactor_unit ~= local_unit then
		return
	end

	local flag = mission.last_standing_flag

	mission.last_standing_flag = nil

	if flag and result == "success" then
		_award(local_rec, "last_standing")
	end
end

-- revive_interaction.lua:20, rescue_interaction.lua:20, pull_up_interaction.lua:22 (stop); start from
-- AssistBaseInteraction.start (assist_base_interaction.lua:8), copied into each class.
for _, class_name in ipairs({ "ReviveInteraction", "RescueInteraction", "PullUpInteraction" }) do
	local class_table = CLASS[class_name]

	if class_table then
		local ok_start, err_start = pcall(mod.hook_safe, mod, class_table, "start", function (self, world, interactor_unit)
			local ok, err = pcall(_on_assist_start, interactor_unit)

			if not ok then
				_log_error_once("assist start", err)
			end
		end)

		if not ok_start then
			_log_error_once("assist hook", err_start)
		end

		local ok_stop, err_stop = pcall(mod.hook_safe, mod, class_table, "stop", function (self, world, interactor_unit, unit_data_component, t, result)
			local ok, err = pcall(_on_assist_stop, interactor_unit, result)

			if not ok then
				_log_error_once("assist stop", err)
			end
		end)

		if not ok_stop then
			_log_error_once("assist hook", err_stop)
		end
	end
end

-- Last Reject Standing: the moment every other teammate (bots too) is dead while the local player is alive.
-- Dead = character_state "dead" (PlayerUnitStatus.is_dead player_unit_status.lua:240) or the unit is gone; a
-- teammate who never had a unit yet (still spawning) is not dead. Knocked down / disabled teammates are not dead.
local function _all_others_dead()
	local others = 0

	for _, rec in pairs(recs) do
		if not rec.is_local and _present(rec) then
			others = others + 1

			if not rec.unit or not _alive(rec.unit) then
				if not rec.had_unit then
					return false
				end
			elseif not rec.c_state or not PlayerUnitStatus.is_dead(rec.c_state) then
				return false
			end
		end
	end

	return others >= 1
end

local function _update_last_reject()
	local local_rec, local_unit = _local_rec()

	if not local_rec then
		mission.reject_prev = nil

		return
	end

	local all_dead = _all_others_dead()
	local state = local_rec.c_state
	local alive = local_unit ~= nil and _alive(local_unit) and state ~= nil and not PlayerUnitStatus.is_dead(state)

	if all_dead and mission.reject_prev == false and alive then
		_award_once(local_rec, "last_reject")
	end

	mission.reject_prev = all_dead
end

-- ---------------------------------------------------------------------------------------------------
-- v1.1 medals: Last Round, Close Call, Ledge Clear, Bulldozer, Perfect Guard, Warp Edge, Rallying Cry,
-- Bomb Squad (local player) and Trophy Hunter (team). State lives in s3, functions in G3 (keeps top-level
-- locals and upvalues low). Every entry point is pcall-guarded by its caller.
-- ---------------------------------------------------------------------------------------------------
G3.fresh = function ()
	return {
		hit = {}, -- enemy unit -> last time the local player's attack report hit it (Ledge Clear)
		bd = {}, -- "profile|attack_type" -> { t, n, set, done } (Bulldozer groups)
		bd_last = -math.huge,
		mine = nil, -- { t, first, n, set, done } (Bulldozer shock mine)
		gb = {}, -- Grenadier unit -> { t = effect start, stop = effect stop } (Bomb Squad)
		nf = {}, -- net-firing unit -> true while alive, then the clock when the sweep first saw it dead (Nothing New)
		lp = {}, -- hound unit -> clock of its last leap sound (Sit!)
		sit = {}, -- hound units already awarded Sit! (one award per hound)
		sit_last = -math.huge,
		trophy = {}, -- monster breed names killed this mission (Trophy Hunter)
		trophy_n = 0,
		trophy_done = false,
		lr_t = nil, -- when the last shot emptied the magazine (Last Round)
		lr_done = false,
		lr_kill_t = -math.huge,
		cc_low = false, -- Close Call: health is low now, since cc_from; cc_to = when the last low spell ended
		pb_t = -math.huge, -- last time is_perfect_blocking was seen true
		pg_last = -math.huge,
		wc_high = false, -- Warp Edge: peril high now, since wc_from; wc_last = last time seen high
		we = nil, -- Warp Edge pending since this time
		rc_t = -math.huge,
	}
end

s3 = G3.fresh()

local function _g3_dot(profile)
	if not profile then
		return false
	end

	local list = T.last_round_exclude

	for i = 1, #list do
		if string.find(profile, list[i], 1, true) then
			return true
		end
	end

	return false
end

local function _g3_bulldoze(rec)
	if clock - s3.bd_last < T.bulldozer_cooldown then
		return false
	end

	s3.bd_last = clock

	_award(rec, "bulldozer")

	return true
end

-- A paired kill (any player). k.t = when the kill report arrived.
G3.kill = function (k, tags, breed_name, released)
	local rec, unit, t = k.rec, k.unit, k.t
	local hit_t, grenadier, net_fired

	if unit then
		hit_t = s3.hit[unit]
		grenadier = s3.gb[unit]
		net_fired = s3.nf[unit]
		s3.hit[unit] = nil
		s3.gb[unit] = nil
		s3.nf[unit] = nil
	end

	-- Trophy Hunter: the team killed trophy_types different monster breeds (a ritual Daemonhost only once released).
	if tags and tags.monster and released and breed_name and not s3.trophy[breed_name] then
		s3.trophy[breed_name] = true
		s3.trophy_n = s3.trophy_n + 1

		if s3.trophy_n >= T.trophy_types and not s3.trophy_done then
			s3.trophy_done = true

			for _, r in pairs(recs) do
				_award_once(r, "trophy_hunter")
			end
		end
	end

	if not rec or not rec.is_local then
		return
	end

	local profile = k.profile

	-- Last Round: a ranged kill inside the window opened by the shot that emptied the magazine.
	if k.atype == RANGED and not _g3_dot(profile) then
		s3.lr_kill_t = t

		local lr_t = s3.lr_t

		if lr_t and not s3.lr_done and t >= lr_t - T.last_round_early and t - lr_t <= T.last_round_window then
			s3.lr_done = true

			_award(rec, "last_round")
		end
	end

	-- Close Call: elite / special kill while health stayed below close_call_health for close_call_hold seconds.
	local cc_from = s3.cc_from

	if not s3.cc_done and tags and (tags.elite or tags.special) and cc_from and cc_from <= t - T.close_call_hold and (s3.cc_low or (s3.cc_to and s3.cc_to >= t)) then
		s3.cc_done = true

		_award(rec, "close_call")
	end

	-- Ledge Clear: died in a kill volume / off the navmesh, credited to us, and we hit it recently.
	if profile == T.ledge_profile and hit_t and t - hit_t <= T.ledge_window then
		_award(rec, "ledge_clear")
	end

	-- Warp Edge: peril was high around this kill; confirmed in G3.update if we do not explode.
	if not s3.we and s3.wc_last and s3.wc_from and s3.we_from ~= s3.wc_from and s3.wc_last >= t - T.warp_edge_window and s3.wc_from <= t + 0.05 then
		s3.we = clock
		s3.we_from = s3.wc_from
	end

	-- Bomb Squad: killed during the grenade windup, or just after a windup cut short (the throw never came).
	if grenadier and t >= grenadier.t then
		local stop = grenadier.stop

		if stop == nil or (stop - grenadier.t < T.bomb_squad_throw and t - stop <= T.bomb_squad_grace) then
			_award(rec, "bomb_squad")
		end
	end

	-- Nothing New for the Collection: a Trapper killed before she ever fired a net (hit or miss; see G3.net).
	if unit and breed_name == T.net_loss_breed and not net_fired then
		_award(rec, "net_loss")
	end
end

-- Every attack report from the local player (any result).
G3.report = function (rec, attacked_unit, damage_profile, attack_type)
	local profile = damage_profile and damage_profile.name

	if attacked_unit then
		if not _is_minion(_breed(attacked_unit)) then
			return
		end

		s3.hit[attacked_unit] = clock

		-- Sit!: our push lands on a hound that started a leap just now and is not pinning anyone.
		local leap_t = s3.lp[attacked_unit]

		-- The game's leap-push hit, only on a hound that just leapt (the Arbites dog's shove uses the same
		-- profile, so the hound check and the leap window keep that out).
		local leap_push = profile == T.sit_profile and leap_t and clock - leap_t <= T.sit_window and T.sit_breeds[(_breed(attacked_unit) or {}).name]

		if (leap_push or (attack_type == PUSH and leap_t and clock - leap_t <= T.sit_window)) and not s3.sit[attacked_unit] and clock - s3.sit_last >= T.sit_cooldown and not (leap_t and has_disabled[attacked_unit] and has_disabled[attacked_unit] >= leap_t) then
			local holding = false

			for _, other in pairs(recs) do
				local dis = other.c_dis

				if dis and dis.is_disabled and dis.disabling_unit == attacked_unit then
					holding = true
				end
			end

			if not holding then
				s3.sit[attacked_unit] = true
				s3.sit_last = clock
				s3.lp[attacked_unit] = nil

				_award(rec, "sit")
			end
		end
	end

	-- Bulldozer, shock mine: distinct enemies zapped by one mine (buff ticks credited to the owner).
	if profile == T.mine_profile and attack_type == AttackSettings.attack_types.buff then
		local mine = s3.mine

		if mine and attacked_unit and not mine.done then
			local first = mine.first

			if (first == nil and clock - mine.t <= T.mine_armed) or (first ~= nil and clock - first <= T.mine_life) then
				mine.first = first or clock

				if not mine.set[attacked_unit] then
					mine.set[attacked_unit] = true
					mine.n = mine.n + 1

					if mine.n >= T.bulldozer_count and _g3_bulldoze(rec) then
						mine.done = true
					end
				end
			end
		end

		return
	end

	-- Bulldozer: one push / explosion / swing / shout (same profile + attack type, close in time).
	local window = attack_type and T.bulldozer_windows[attack_type]

	if not window or not profile then
		return
	end

	local key = profile .. "|" .. attack_type
	local group = s3.bd[key]

	if not group or clock - group.t > window then
		group = { t = clock, n = 0, set = {}, done = false }
		s3.bd[key] = group
	end

	if group.done then
		return
	end

	if attacked_unit then
		if group.set[attacked_unit] then
			return
		end

		group.set[attacked_unit] = true
	end

	-- Online kill reports carry no unit: each counts as one more enemy.
	group.n = group.n + 1

	if group.n >= T.bulldozer_count and _g3_bulldoze(rec) then
		group.done = true
	end
end

-- Per frame, local player.
G3.sample = function (rec)
	local unit = rec.unit

	if s3.unit ~= unit then
		s3.unit = unit
		s3.c_block = nil
		s3.c_warp = nil

		local unit_data_extension = unit and ScriptUnit.has_extension(unit, "unit_data_system")

		if unit_data_extension then
			local ok_block, block = pcall(unit_data_extension.read_component, unit_data_extension, "block")
			local ok_warp, warp = pcall(unit_data_extension.read_component, unit_data_extension, "warp_charge")

			s3.c_block = ok_block and block or nil
			s3.c_warp = ok_warp and warp or nil
		end
	end

	-- Close Call: current_health_percent = (max - damage) / max (player_unit_health_extension.lua:166).
	local health_extension = rec.health_ext

	if health_extension then
		local fraction = health_extension:current_health_percent() or 1
		local low = not rec.was_down and fraction < T.close_call_health

		if low and not s3.cc_low then
			s3.cc_low = true
			s3.cc_from = clock
			s3.cc_to = nil
			s3.cc_done = false
		elseif not low and s3.cc_low then
			s3.cc_low = false
			s3.cc_to = clock
		end
	end

	local block = s3.c_block

	if block and block.is_perfect_blocking then
		s3.pb_t = clock
	end

	local warp = s3.c_warp
	local peril = warp and warp.current_percentage

	if type(peril) == "number" and peril >= T.warp_edge_peril then
		if not s3.wc_high then
			s3.wc_high = true
			s3.wc_from = clock
		end

		s3.wc_last = clock
	else
		s3.wc_high = false
	end

	if s3.we then
		local state = rec.c_state and rec.c_state.state_name

		if rec.was_down or T.warp_edge_fail_states[state] then
			s3.we = nil
		end
	end
end

-- Warp Edge confirm: warp_edge_confirm seconds later we are still up (no overload explosion, not down).
G3.update = function ()
	if clock - s3.we < T.warp_edge_confirm then
		return
	end

	s3.we = nil

	local rec, unit = _local_rec()

	if rec and _alive(unit) and not rec.was_down then
		local state = rec.c_state and rec.c_state.state_name

		if not T.warp_edge_fail_states[state] then
			_award(rec, "warp_edge")
		end
	end
end

-- The local player paid for an ability (consume_ability_usage_cost hook).
G3.ability = function (ext, ability_type)
	if not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local _, local_unit = _local_rec()
	local unit = rawget(ext, "_unit")

	if not unit or unit ~= local_unit then
		return
	end

	local equipped = ext:equipped_abilities()
	local ability = equipped and equipped[ability_type]
	local name = ability and ability.name

	if ability_type == "grenade_ability" then
		if name == T.mine_ability and not (s3.mine and clock - s3.mine.t < T.ability_retrigger) then
			s3.mine = { t = clock, n = 0, set = {}, done = false }
		end
	elseif ability_type == "combat_ability" and name and T.rally_abilities[name] and clock - s3.rc_t >= T.ability_retrigger then
		s3.rc_t = clock

		-- Teammates in coherency (unit_coherency_extension.lua:51 / husk_coherency_extension.lua:25).
		local coherency = ScriptUnit.has_extension(unit, "coherency_system")
		local units = coherency and coherency:in_coherence_units()
		local count = 0

		if units then
			for other in pairs(units) do
				if other ~= unit and unit_to_rec[other] then
					count = count + 1
				end
			end
		end

		if count >= T.rally_allies and unit_to_rec[unit] then
			_award(unit_to_rec[unit], "rallying_cry")
		end
	end
end

-- Last Round: ammo in the local player's clips, read before and after ActionShoot._spend_ammunition.
G3.clip = function (action)
	if not mission.active or mission.ended then
		return nil
	end

	local _, unit = _local_rec()

	if not unit or rawget(action, "_player_unit") ~= unit then
		return nil
	end

	local slot = rawget(action, "_inventory_slot_component")

	return slot and Ammo.current_ammo_in_clips(slot) or nil
end

G3.spent = function (action, before)
	local slot = rawget(action, "_inventory_slot_component")
	local after = slot and Ammo.current_ammo_in_clips(slot)

	if not after or before <= 0 or after >= before or (Ammo.max_ammo_in_clips(slot) or 0) <= 1 then
		return
	end

	if after > 0 then
		s3.lr_t = nil

		return
	end

	s3.lr_t = clock
	s3.lr_done = false

	-- Host / solo: this shot's kill was already processed (just before the ammo was taken).
	if clock - s3.lr_kill_t <= T.last_round_early then
		local rec = _local_rec()

		if rec then
			s3.lr_done = true

			_award(rec, "last_round")
		end
	end
end

-- Perfect Guard: Block.player_blocked_attack runs on the server (with is_perfect_block, block.lua:263) and on
-- clients from rpc_player_blocked_attack (weapon_system.lua:481-488, no is_perfect_block: use our sampled window).
G3.block = function (target_unit, block_broken, is_perfect_block)
	if not mission.active or mission.ended or not mod:is_enabled() or block_broken then
		return
	end

	local rec, unit = _local_rec()

	if not rec or not unit or target_unit ~= unit then
		return
	end

	local perfect = is_perfect_block

	if perfect == nil then
		perfect = clock - s3.pb_t <= T.perfect_guard_window
	end

	if perfect and clock - s3.pg_last >= T.perfect_guard_cooldown then
		s3.pg_last = clock

		_award(rec, "perfect_guard")
	end
end

-- Bomb Squad: the Grenadier's grenade-in-hand effect (renegade_grenadier_grenade.lua:12 start, :33 stop),
-- started at windup and stopped at the throw or when the action is left (bt_grenadier_throw_action.lua:55-61, 101-131).
G3.grenadier = function (template_data, on)
	local unit = template_data and template_data.unit

	if not unit or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	if on then
		s3.gb[unit] = { t = clock }
	else
		local entry = s3.gb[unit]

		if entry and not entry.stop then
			entry.stop = clock
		end
	end
end

-- Nothing New for the Collection: the net projectile effect (renegade_netgunner_net.lua:36 start) is started only in
-- BtShootNetAction._start_shooting (bt_shoot_net_action.lua:223), once per net fired, hit or miss, and replayed on
-- clients by RPC (effect_templates_handler.lua:89, 94-98, 130; template_data.unit = the shooter, :104).
G3.net = function (template_data)
	local unit = template_data and template_data.unit

	if not unit or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	s3.nf[unit] = true
end

-- Sit!: a minion played its "sfx_leap" sound alias (flow_callbacks.lua:312-338, client side; only dedicated servers skip it).
G3.leap = function (params)
	local unit = params.unit

	if not unit or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local breed = _breed(unit)

	if breed and T.sit_breeds[breed.name] then
		if not G3.leap_seen then
			G3.leap_seen = true

			mod:info("Sit!: hound leap sound detected")
		end

		s3.lp[unit] = clock
	end
end

-- Once a second, from _sweep.
G3.sweep = function ()
	for unit, t in pairs(s3.hit) do
		if clock - t > T.ledge_window + T.match_window then
			s3.hit[unit] = nil
		end
	end

	for key, group in pairs(s3.bd) do
		if clock - group.t > 2 then
			s3.bd[key] = nil
		end
	end

	for unit, entry in pairs(s3.gb) do
		if clock - (entry.stop or entry.t) > T.credit_lifetime then
			s3.gb[unit] = nil
		end
	end

	-- Kept credit_lifetime after death so a late-paired kill still sees the shot (unit handles can be reused).
	for unit, v in pairs(s3.nf) do
		if v == true then
			if not _alive(unit) then
				s3.nf[unit] = clock
			end
		elseif clock - v > T.credit_lifetime then
			s3.nf[unit] = nil
		end
	end

	for unit, t in pairs(s3.lp) do
		if clock - t > T.sit_window + T.match_window then
			s3.lp[unit] = nil
		end
	end

	for unit in pairs(s3.sit) do
		if not _alive(unit) then
			s3.sit[unit] = nil
		end
	end

	local mine = s3.mine

	if mine and clock - (mine.first or mine.t) > (mine.first and T.mine_life or T.mine_armed) then
		s3.mine = nil
	end

	if s3.lr_t and clock - s3.lr_t > T.last_round_window + T.match_window then
		s3.lr_t = nil
	end
end

-- Hooks. ActionShoot subclasses get copies of its methods (class.lua:98-104), so each class is hooked on its own.
for _, class_name in ipairs({ "ActionShoot", "ActionShootHitScan", "ActionShootPellets", "ActionShootProjectile", "ActionShootBeam", "ActionShootFlamerGas", "ActionShootFlamerGasBurst" }) do
	local class_table = CLASS[class_name]

	if class_table and class_table._spend_ammunition then
		local ok_hook, err_hook = pcall(mod.hook, mod, class_table, "_spend_ammunition", function (func, self, ...)
			local ok_before, before = pcall(G3.clip, self)

			func(self, ...) -- returns nothing (action_shoot.lua:490)

			if ok_before and before then
				local ok, err = pcall(G3.spent, self, before)

				if not ok then
					_log_error_once("last round", err)
				end
			elseif not ok_before then
				_log_error_once("last round", before)
			end
		end)

		if not ok_hook then
			_log_error_once("last round hook", err_hook)
		end
	end
end

do
	local ok_block, Block = pcall(require, "scripts/utilities/attack/block")

	if ok_block and type(Block) == "table" and type(Block.player_blocked_attack) == "function" then
		local ok_hook, err_hook = pcall(mod.hook_safe, mod, Block, "player_blocked_attack", function (target_unit, attacking_unit, hit_world_position, block_broken, weapon_template, attack_type, block_cost, is_perfect_block)
			local ok, err = pcall(G3.block, target_unit, block_broken, is_perfect_block)

			if not ok then
				_log_error_once("perfect guard", err)
			end
		end)

		if not ok_hook then
			_log_error_once("perfect guard hook", err_hook)
		end
	else
		_log_error_once("perfect guard hook", "Block missing")
	end
end

do
	local grenade_template = EffectTemplates and EffectTemplates[T.bomb_squad_template]

	if grenade_template and type(grenade_template.start) == "function" and type(grenade_template.stop) == "function" then
		local ok_start, err_start = pcall(mod.hook_safe, mod, grenade_template, "start", function (template_data)
			local ok, err = pcall(G3.grenadier, template_data, true)

			if not ok then
				_log_error_once("bomb squad", err)
			end
		end)

		if not ok_start then
			_log_error_once("bomb squad hook", err_start)
		end

		local ok_stop, err_stop = pcall(mod.hook_safe, mod, grenade_template, "stop", function (template_data)
			local ok, err = pcall(G3.grenadier, template_data, false)

			if not ok then
				_log_error_once("bomb squad", err)
			end
		end)

		if not ok_stop then
			_log_error_once("bomb squad hook", err_stop)
		end
	else
		_log_error_once("bomb squad hook", "renegade_grenadier_grenade template missing")
	end
end

do
	local net_template = EffectTemplates and EffectTemplates[T.net_loss_template]

	if net_template and type(net_template.start) == "function" then
		local ok_start, err_start = pcall(mod.hook_safe, mod, net_template, "start", function (template_data)
			local ok, err = pcall(G3.net, template_data)

			if not ok then
				_log_error_once("net loss", err)
			end
		end)

		if not ok_start then
			_log_error_once("net loss hook", err_start)
		end
	else
		_log_error_once("net loss hook", "renegade_netgunner_net template missing")
	end
end

do
	-- Global table (flow_callbacks.lua:35); flow nodes call FlowCallbacks.minion_fx(params) for every minion sound alias.
	local flow_callbacks = rawget(_G, "FlowCallbacks")

	if flow_callbacks and type(flow_callbacks.minion_fx) == "function" then
		local ok_hook, err_hook = pcall(mod.hook_safe, mod, flow_callbacks, "minion_fx", function (params)
			-- Cheap filter first: this runs for every footstep and grunt of every minion.
			if type(params) ~= "table" or params.name ~= T.sit_sound then
				return
			end

			local ok, err = pcall(G3.leap, params)

			if not ok then
				_log_error_once("sit", err)
			end
		end)

		if not ok_hook then
			_log_error_once("sit hook", err_hook)
		end
	else
		_log_error_once("sit hook", "FlowCallbacks.minion_fx missing")
	end
end

-- ---------------------------------------------------------------------------------------------------
-- Mission start and end.
-- ---------------------------------------------------------------------------------------------------
local function _new_mission()
	for i = #reports, 1, -1 do
		_release(reports[i])

		reports[i] = nil
	end

	for i = #deaths, 1, -1 do
		_release(deaths[i])

		deaths[i] = nil
	end

	recs = {}
	unit_to_rec = {}
	credited = {}
	first_hit_by = {}
	first_hit_t = {}
	boss_sum = {}
	boss_max = {}
	push_by = {}
	push_t = {}
	dh_released = {}
	has_disabled = {}
	lug_by = {}
	lug_t = {}
	lug_socketed = {}
	shields = {}
	rts_pending = {}
	lasers = {}
	snipe_flag = {}
	snipe_fired = {}
	unst = nil
	supplies = {}
	s3 = G3.fresh()
	mission = {
		active = nil,
		ended = false,
		start_clock = clock,
	}
	mod.panel_visible = false
	mod.panel_mode = "team"
	mod.medal_scroll = 0
	mod.panel_dirty = true
	mod.mvp_key = nil

	_feed_clear()
end

-- Full reset (mod turned off).
local function _reset_all()
	_new_mission()
end

-- Havoc rank of this mission (0 when it is not a Havoc mission).
local function _havoc_rank()
	local ok, rank = pcall(function ()
		local difficulty = Managers.state.difficulty
		local data = difficulty and difficulty:get_parsed_havoc_data()

		return data and data.havoc_rank
	end)

	return ok and tonumber(rank) or 0
end

-- ---------------------------------------------------------------------------------------------------
-- Saved records: the local player's last missions and all-time medal totals. Stored with mod:set, which
-- DMF writes to the user settings file on every game state change (for example back to the hub).
-- ---------------------------------------------------------------------------------------------------
local HISTORY_MAX = 10

local function _saved_table(key)
	local value = mod:get(key)

	return type(value) == "table" and value or nil
end

local history = _saved_table("history") or {}
local career = _saved_table("career") or {}

career.missions = tonumber(career.missions) or 0
career.wins = tonumber(career.wins) or 0
career.mvp = tonumber(career.mvp) or 0
career.best_streak = tonumber(career.best_streak) or 0
career.medals = type(career.medals) == "table" and career.medals or {}

local function _mission_key()
	local ok, name = pcall(function ()
		local mission_manager = Managers.state.mission

		return mission_manager and mission_manager:mission_name()
	end)

	return ok and type(name) == "string" and name or "unknown"
end

-- Practice modes and the prologue end as "won" when you leave: never saved.
local NO_RECORD = { shooting_range = true, training_grounds = true, prologue = true }

local function _record_mission(won)
	if NO_RECORD[mission.mode] then
		return
	end

	local rec

	for _, r in pairs(recs) do
		if r.is_local then
			rec = r

			break
		end
	end

	if not rec then
		return
	end

	local medals = {}

	for id, count in pairs(rec.medals) do
		if type(count) == "number" and count > 0 then
			medals[id] = count
			career.medals[id] = (tonumber(career.medals[id]) or 0) + count
		end
	end

	local is_mvp = mod.mvp_key ~= nil and rec.key == mod.mvp_key
	local date_ok, date = pcall(os.date, "%b %d %H:%M")

	career.missions = career.missions + 1

	if won then
		career.wins = career.wins + 1
	end

	if is_mvp then
		career.mvp = career.mvp + 1
	end

	career.best_streak = math.max(career.best_streak, tonumber(rec.best_streak) or 0)

	table.insert(history, 1, {
		mission = _mission_key(),
		won = won and true or false,
		mvp = is_mvp,
		date = date_ok and date or "",
		kills = tonumber(rec.kills) or 0,
		score = tonumber(_score(rec)) or 0,
		best_streak = tonumber(rec.best_streak) or 0,
		medals = medals,
	})

	for i = #history, HISTORY_MAX + 1, -1 do
		history[i] = nil
	end

	mod:set("history", history)
	mod:set("career", career)
end

-- Lights Out: the mission's circumstance is a darkness theme (template() is nil-safe; active_theme_tag() is not).
local function _is_darkness()
	local ok, dark = pcall(function ()
		local circumstance = Managers.state.circumstance
		local template = circumstance and circumstance:template()

		return template ~= nil and template.theme_tag == T.darkness_theme
	end)

	return ok and dark == true
end

-- Keeper of the Word / Forbidden Knowledge: which book this player carries at the end ("scripture",
-- "grimoire" or nil). Dead or hogtied players do not count. Falls back to the last sampled slot.
local function _book_carried(rec)
	local state = rec.c_state

	if state and (PlayerUnitStatus.is_dead(state) or PlayerUnitStatus.is_hogtied(state)) then
		return nil
	end

	local inventory = rec.c_inv
	local pocketable = inventory and inventory.slot_pocketable

	if type(pocketable) ~= "string" or pocketable == "not_equipped" then
		pocketable = rec.prev_pocket
	end

	if type(pocketable) ~= "string" then
		return nil
	end

	if string.find(pocketable, T.scripture_pattern, 1, true) then
		return "scripture"
	elseif string.find(pocketable, T.grimoire_pattern, 1, true) then
		return "grimoire"
	end

	return nil
end

-- Mission over: close open multi-kills, then the end-of-mission medals and the MVP.
local function _finish_mission(outcome)
	if mission.ended or not mission.active then
		return
	end

	mission.ended = true
	mission.outcome = outcome
	mission.duration = clock - (mission.start_clock or clock)

	local won = outcome == "won"
	local havoc_40 = won and _havoc_rank() >= 40
	local dark = won and _is_darkness()
	local best, best_score = nil, 0

	for _, rec in pairs(recs) do
		_end_chain(rec)

		local there_from_start = not mission.late_join and rec.created_t - mission.start_clock <= T.full_mission_grace
		local present = rec.unit ~= nil and rec.seen_t ~= nil and clock - rec.seen_t <= 2

		if won and there_from_start and present then
			if not rec.lost_health then
				_award_once(rec, "germaphobe")
			end

			if not mission.any_down then
				_award_once(rec, "shoulder_to_shoulder")
			end
		end

		-- Havoc Forged: completed a Havoc rank 40 mission.
		if havoc_40 and present then
			_award_once(rec, "havoc_forged")
		end

		-- Lights Out: won a darkness (Lights Out) mission.
		if dark and present then
			_award_once(rec, "lights_out")
		end

		-- Speed Run: the local player won in under speed_run_seconds, there from the start (same clock as start_clock).
		if won and present and rec.is_local and not mission.late_join and not NO_RECORD[mission.mode] and clock - mission.start_clock < T.speed_run_seconds then
			_award_once(rec, "speed_run")
		end

		if won and present then
			local book_ok, book = pcall(_book_carried, rec)

			if book_ok and book then
				_award_once(rec, book)
			elseif not book_ok then
				_log_error_once("book", book)
			end
		end

		local score = _score(rec)

		if score > best_score then
			best, best_score = rec, score
		end
	end

	if best then
		mod.mvp_key = best.key

		_award_once(best, "mvp")
	end

	local record_ok, record_err = pcall(_record_mission, won)

	if not record_ok then
		_log_error_once("record mission", record_err)
	end

	if mod.sb_archive_save then
		local archive_ok, archive_err = pcall(mod.sb_archive_save, won)

		if not archive_ok then
			_log_error_once("scoreboard archive", archive_err)
		end
	end

	mod.panel_dirty = true
end

mod:hook_safe(CLASS.GameModeManager, "_set_end_conditions_met", function (self, outcome)
	if not mod:is_enabled() then
		return
	end

	local ok, err = pcall(_finish_mission, outcome)

	if not ok then
		_log_error_once("mission end", err)
	end
end)

mod.on_game_state_changed = function (status, state_name)
	if state_name == "StateGameplay" and status == "enter" then
		_new_mission()
	end
end

-- ---------------------------------------------------------------------------------------------------
-- Team medal panel data (used by the HUD panel and the end-of-mission screen).
-- ---------------------------------------------------------------------------------------------------
local panel_columns = {}
local panel_sorted = {}

local function _panel_sort(a, b)
	if a.is_local ~= b.is_local then
		return a.is_local
	end

	local score_a, score_b = _score(a), _score(b)

	if score_a ~= score_b then
		return score_a > score_b
	end

	return tostring(a.key) < tostring(b.key)
end

-- One panel row: its text, the medal art key (false for rows that are not a medal) and whether it is
-- greyed. The arrays live on the column and are reused, so a refill makes no new tables.
local function _panel_row(column, n, text, image, dim)
	local row_text = column.row_text or {}
	local row_image = column.row_image or {}
	local row_dim = column.row_dim or {}

	column.row_text, column.row_image, column.row_dim = row_text, row_image, row_dim
	row_text[n] = text
	row_image[n] = image or false
	row_dim[n] = dim and true or false
	column.rows = n
end

-- Medal scroll for the HUD panel (Up/Down keys): mod.medal_skip is how many medal rows every column
-- skips, set only while the HUD panel is filled; mod.medal_total_max is the longest column's medal count
-- from the last fill. Fields on mod, not locals: the main chunk is near LuaJIT's 200-local limit.
mod.medal_skip = 0
mod.medal_total_max = 0
mod.medal_scroll = 0

-- One player's medals as panel rows (tier families show only the highest tier earned).
local function _medal_lines(medals, column)
	local n = 0
	local total = 0
	local skipped = 0

	column.rows = 0

	for i = 1, #CATALOG_LIST do
		local def = CATALOG_LIST[i]
		local earned = tonumber(medals[def.id])

		if earned and earned > 0 then
			local show = true

			if def.collapse then
				local next_def = CATALOG_LIST[i + 1]

				if next_def and next_def.family == def.family and medals[next_def.id] then
					show = false
				end
			end

			if show then
				total = total + 1

				if skipped < mod.medal_skip then
					skipped = skipped + 1
				elseif n < T.panel_max_lines then
					n = n + 1
					_panel_row(column, n, earned > 1 and (earned .. "x " .. def.name) or def.name, def.image)
				end
			end
		end
	end

	if mod.medal_counting and total > mod.medal_total_max then
		mod.medal_total_max = total
	end

	if total > skipped + n then
		_panel_row(column, n + 1, "+" .. (total - skipped - n) .. " " .. mod:localize("panel_more"), false)
	elseif total > 0 and n == 0 then
		_panel_row(column, 1, "{#color(120,120,120)}" .. mod:localize("panel_no_more") .. "{#reset()}", false, true)
	elseif total == 0 then
		_panel_row(column, 1, mod:localize("panel_none"), false)
	end
end

-- Up to four columns: { name, sub, body, mvp }. Local player first, then by score.
mod.panel_data = function ()
	local count = 0

	for i = #panel_sorted, 1, -1 do
		panel_sorted[i] = nil
	end

	for _, rec in pairs(recs) do
		count = count + 1
		panel_sorted[count] = rec
	end

	table.sort(panel_sorted, _panel_sort)

	local columns = math.min(count, T.panel_columns)

	for c = 1, T.panel_columns do
		local column = panel_columns[c] or {}

		panel_columns[c] = column

		local rec = c <= columns and panel_sorted[c] or nil

		if rec then
			column.name = tostring(rec.name)
			column.mvp = mod.mvp_key ~= nil and rec.key == mod.mvp_key
			column.sub = mod:localize("panel_score") .. " " .. _score(rec) .. "   " .. mod:localize("panel_kills") .. " " .. rec.kills .. "   " .. mod:localize("panel_elites") .. " " .. rec.elite_kills
			_medal_lines(rec.medals, column)
			column.used = true
		else
			column.name = ""
			column.sub = ""
			column.rows = 0
			column.mvp = false
			column.used = false
		end
	end

	return panel_columns
end

-- Saved history: four missions per page, newest first.
local function _history_pages()
	return math.max(1, math.ceil(#history / T.panel_columns))
end

local function _mission_display_name(key)
	local ok, name = pcall(function ()
		local MissionTemplates = require("scripts/settings/mission/mission_templates")
		local template = MissionTemplates[key]

		return template and template.mission_name and Localize(template.mission_name)
	end)

	return ok and type(name) == "string" and name ~= "" and name or tostring(key)
end

local function _history_data(page)
	local first = (page - 1) * T.panel_columns

	for c = 1, T.panel_columns do
		local column = panel_columns[c] or {}

		panel_columns[c] = column

		local entry = history[first + c]

		if entry then
			local result = entry.won and mod:localize("history_won") or mod:localize("history_lost")

			column.name = _mission_display_name(entry.mission)
			column.mvp = entry.mvp and true or false
			-- Two spaces between parts so the line fits the column; older saved missions have no best streak.
			column.sub = result .. "  " .. tostring(entry.date or "") .. "  " .. mod:localize("panel_kills") .. " " .. tostring(entry.kills or 0)

			if entry.best_streak ~= nil then
				column.sub = column.sub .. "  " .. mod:localize("history_streak") .. " " .. tostring(entry.best_streak)
			end
			_medal_lines(type(entry.medals) == "table" and entry.medals or {}, column)
			column.used = true
		elseif c == 1 and first == 0 then
			column.name = ""
			column.mvp = false
			column.sub = ""
			_panel_row(column, 1, mod:localize("history_none"), false)
			column.used = true
		else
			column.name = ""
			column.sub = ""
			column.rows = 0
			column.mvp = false
			column.used = false
		end
	end

	return panel_columns
end

-- All-time totals: every medal, earned ones with a count, the rest in grey.
local GREY = "{#color(120,120,120)}"
local RESET = "{#reset()}"

local function _career_data()
	local per_column = math.ceil(#CATALOG_LIST / T.panel_columns)
	local total = 0

	for _, count in pairs(career.medals) do
		total = total + (tonumber(count) or 0)
	end

	local headers = {
		mod:localize("career_missions") .. " " .. career.missions,
		mod:localize("career_wins") .. " " .. career.wins,
		mod:localize("career_mvp") .. " " .. career.mvp,
		mod:localize("career_medals") .. " " .. total,
	}

	for c = 1, T.panel_columns do
		local column = panel_columns[c] or {}

		panel_columns[c] = column

		local n = 0

		column.rows = 0

		for i = (c - 1) * per_column + 1, math.min(c * per_column, #CATALOG_LIST) do
			local def = CATALOG_LIST[i]
			local count = tonumber(career.medals[def.id]) or 0

			n = n + 1

			if count > 0 then
				_panel_row(column, n, count .. "x " .. def.name, def.image)
			else
				_panel_row(column, n, GREY .. def.name .. RESET, def.image, true)
			end
		end

		column.name = headers[c] or ""
		column.mvp = false
		column.sub = c == 1 and (mod:localize("career_streak") .. " " .. career.best_streak) or ""
		column.used = true
	end

	return panel_columns
end

-- What the HUD panel shows now: columns and title.
mod.panel_view = function ()
	if mod.panel_mode == "career" then
		return _career_data(), mod:localize("panel_title_career")
	end

	mod.medal_skip = mod.medal_scroll or 0
	mod.medal_counting = true
	mod.medal_total_max = 0

	-- pcall so the skip is always cleared: the end screen and scoreboard fill the same columns unscrolled.
	local ok, columns, title = pcall(function ()
		if mod.panel_mode == "history" then
			local pages = _history_pages()
			local page = math.max(1, math.min(pages, mod.history_page or 1))

			return _history_data(page), mod:localize("panel_title_history") .. "  (" .. page .. "/" .. pages .. ")"
		end

		return mod.panel_data(), mod:localize("panel_title")
	end)

	mod.medal_skip = 0
	mod.medal_counting = false

	if not ok then
		error(columns)
	end

	if (mod.medal_scroll or 0) > 0 then
		title = title .. "  -  " .. mod:localize("panel_medals_from") .. " " .. (mod.medal_scroll + 1) .. "+"
	end

	-- Scroll hint (keyboard and controller) only when some medals are hidden under "+N more" or scrolled.
	local hint = nil

	if (mod.medal_scroll or 0) > 0 or (mod.medal_total_max or 0) > T.panel_max_lines then
		hint = mod:localize("panel_scroll_hint")
	end

	return columns, title, hint
end

-- Up/Down (keyboard keybinds) or D-pad Up/Down (controller, polled in HudElementGameplayMedals.update):
-- scroll every column's medal list by one screen of rows (HUD panel only, not career).
mod.medal_scroll_step = function (step)
	if not mod.panel_visible or mod.panel_mode == "career" or mod.sb_archive_visible then
		return
	end

	local max_skip = math.max(0, mod.medal_total_max - 1)
	local scroll = (mod.medal_scroll or 0) + step * T.panel_max_lines

	mod.medal_scroll = math.max(0, math.min(max_skip - max_skip % T.panel_max_lines, scroll))
	mod.panel_dirty = true
end

mod.medals_scroll_down = function ()
	mod.medal_scroll_step(1)
end

mod.medals_scroll_up = function ()
	mod.medal_scroll_step(-1)
end

local function _show_mode(mode, page)
	if mod.panel_visible and mod.panel_mode == mode and (mode ~= "history" or mod.history_page == page) then
		mod.panel_visible = false
	else
		mod.panel_mode = mode
		mod.history_page = page or 1
		mod.panel_visible = true
		mod.sb_archive_visible = false
	end

	mod.medal_scroll = 0
	mod.panel_dirty = true
end

mod.toggle_panel = function ()
	if mod.end_view_active then
		mod.end_panel_on = not mod.end_panel_on
		mod.panel_dirty = true
	elseif mod.panel_visible then
		mod.panel_visible = false
		mod.panel_dirty = true
	else
		_show_mode("team")
	end
end

-- The scoreboard and archive sections are one block: their locals end here (LuaJIT allows 200 locals per
-- function, and the main chunk is near that limit).
do
-- ---------------------------------------------------------------------------------------------------
-- Strike Team Scoreboard (end-of-mission screen). Every row can be turned off in the mod options.
-- ---------------------------------------------------------------------------------------------------
local function _thousands(n)
	local s = tostring(math.floor((tonumber(n) or 0) + 0.5))
	local sign, digits = string.match(s, "^(-?)(%d+)$")

	if not digits then
		return s
	end

	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))

	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end

	return sign .. out
end

-- Rows: setting id, label key, value function, how the best is marked ("high", "low" or nil = no mark).
local SB_SECTIONS = {
	{
		band = "sb_section_threat",
		rows = {
			{ "sb_specials", function (r) return r.special_kills end, "high" },
			{ "sb_elites", function (r) return r.elite_only_kills end, "high" },
			{ "sb_horde", function (r) return r.horde_kills end, "high" },
			{ "sb_boss", function (r) return r.boss_damage end, "high", true },
		},
	},
	{
		band = "sb_section_combat",
		rows = {
			{ "sb_damage", function (r) return r.damage end, "high", true },
			{ "sb_melee", function (r) return r.melee_kills end, "high" },
			{ "sb_ranged", function (r) return r.ranged_kills end, "high" },
			{ "sb_friendly_fire", function (r) return r.friendly_fire end, nil, true },
		},
	},
	{
		band = "sb_section_survival",
		rows = {
			{ "sb_taken", function (r) return r.damage_taken end, "low", true },
			{ "sb_downs", false },
			{ "sb_assists", function (r) return r.assists end, "high" },
			{ "sb_ammo", function (r) return r.ammo_pickups end, nil },
			{ "sb_heals", function (r) return r.health_stations end, nil },
		},
	},
}

local sb_players = {}
local sb_lines = {}
local sb_data = { players = sb_players, lines = sb_lines }

local function _sb_on(id)
	return mod:get(id) ~= false
end

local function _sb_row(columns, row)
	local id, value_of, best, big = row[1], row[2], row[3], row[4]
	local line = { label = mod:localize(id), values = {}, marks = {} }
	local numbers = {}

	for c = 1, #columns do
		local rec = columns[c]

		if value_of then
			local n = tonumber(value_of(rec)) or 0

			numbers[c] = n
			line.values[c] = big and _thousands(n) or tostring(math.floor(n))
		else
			line.values[c] = (rec.downs or 0) .. " / " .. (rec.deaths or 0)
		end

		line.marks[c] = false
	end

	-- Mark the best (ties all marked); nothing is marked when everyone has 0 or only one player is shown.
	if best and #columns > 1 then
		local target

		for c = 1, #columns do
			local n = numbers[c]

			if target == nil or (best == "high" and n > target) or (best == "low" and n < target) then
				target = n
			end
		end

		local all_same = true

		for c = 2, #columns do
			if numbers[c] ~= numbers[1] then
				all_same = false
			end
		end

		if not all_same and not (best == "high" and target <= 0) then
			for c = 1, #columns do
				if numbers[c] == target then
					line.marks[c] = best == "low" and "good" or "best"
				end
			end
		end
	end

	return line
end

local function _sb_time(seconds)
	seconds = math.max(math.floor(tonumber(seconds) or 0), 0)

	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- Builds the board's data from player columns: the live mission records, or a saved snapshot (archive).
-- meta = { live = true } or { mission, won, duration, title, footer }.
local function _sb_build(all_columns, meta)
	local columns = {}

	for c = 1, math.min(#all_columns, 4) do
		local rec = all_columns[c]

		-- "Only my column": the other players are left out.
		if mod:get("sb_only_me") ~= true or rec.is_local then
			columns[#columns + 1] = rec
		end
	end

	for c = #sb_players, 1, -1 do
		sb_players[c] = nil
	end

	for l = #sb_lines, 1, -1 do
		sb_lines[l] = nil
	end

	for c = 1, #columns do
		local rec = columns[c]
		local score = meta.live and _score(rec) or rec.score
		local mvp

		if meta.live then
			mvp = mod.mvp_key ~= nil and rec.key == mod.mvp_key
		else
			mvp = rec.mvp == true
		end

		sb_players[c] = {
			class = rec.class_name and string.upper(rec.class_name) or "",
			name = rec.name or "",
			icon = rec.class_icon,
			score = _thousands(score),
			mvp = mvp,
		}
	end

	for s = 1, #SB_SECTIONS do
		local section = SB_SECTIONS[s]
		local band_added = false

		for r = 1, #section.rows do
			local row = section.rows[r]

			if _sb_on(row[1]) then
				if not band_added then
					sb_lines[#sb_lines + 1] = { band = mod:localize(section.band) }
					band_added = true
				end

				sb_lines[#sb_lines + 1] = _sb_row(columns, row)
			end
		end
	end

	local mission_key, outcome, duration

	if meta.live then
		mission_key = _mission_key()
		outcome = mission.outcome
		duration = mission.duration or (clock - (mission.start_clock or clock))
	else
		mission_key = meta.mission
		outcome = meta.won and "won" or "lost"
		duration = meta.duration
	end

	sb_data.title = meta.title or mod:localize("sb_title")
	sb_data.mission = mod:localize("sb_mission") .. ": " .. string.upper(_mission_display_name(mission_key) or "?")
	sb_data.outcome = outcome == "won" and mod:localize("sb_won") or outcome and mod:localize("sb_lost") or ""
	sb_data.time = mod:localize("sb_time") .. ": " .. _sb_time(duration) .. (meta.date and meta.date ~= "" and ("   " .. meta.date) or "")
	sb_data.score_label = _sb_on("sb_score") and mod:localize("sb_score") or ""
	sb_data.mvp_label = mod:localize("panel_mvp")
	sb_data.footer = meta.footer or mod:localize("sb_footer")

	return sb_data
end

-- The live mission's players, in the medal panel's column order.
local function _sb_live_columns()
	local columns = {}

	for _, rec in pairs(recs) do
		columns[#columns + 1] = rec
	end

	table.sort(columns, _panel_sort)

	return columns
end

mod.scoreboard_data = function ()
	return _sb_build(_sb_live_columns(), { live = true })
end

-- ---------------------------------------------------------------------------------------------------
-- Scoreboard archive: every finished mission's scoreboard is saved (newest first); F5 shows it anywhere
-- outside the end screen, with older / newer page keys. Raw numbers are saved, so the row toggles in the
-- mod options also apply to old scoreboards.
-- ---------------------------------------------------------------------------------------------------
local SB_ARCHIVE_MAX = 30
local SB_FIELDS = {
	"special_kills", "elite_only_kills", "horde_kills", "boss_damage", "damage", "melee_kills", "ranged_kills",
	"friendly_fire", "damage_taken", "downs", "deaths", "assists", "ammo_pickups", "health_stations",
}

local sb_archive = _saved_table("sb_archive") or {}

mod.sb_archive_visible = false
mod.sb_archive_page = 1

-- Called once at mission end (after the MVP is chosen).
mod.sb_archive_save = function (won)
	if NO_RECORD[mission.mode] or not next(recs) then
		return
	end

	local players = {}
	local columns = _sb_live_columns()

	for c = 1, math.min(#columns, 4) do
		local rec = columns[c]
		local saved = {
			name = tostring(rec.name or ""),
			class_name = rec.class_name and tostring(rec.class_name) or nil,
			class_icon = type(rec.class_icon) == "string" and rec.class_icon or nil,
			is_local = rec.is_local and true or false,
			score = math.floor((tonumber(_score(rec)) or 0) + 0.5),
			mvp = mod.mvp_key ~= nil and rec.key == mod.mvp_key,
		}

		for f = 1, #SB_FIELDS do
			local field = SB_FIELDS[f]

			saved[field] = math.floor((tonumber(rec[field]) or 0) + 0.5)
		end

		players[c] = saved
	end

	local date_ok, date = pcall(os.date, "%b %d %H:%M")

	table.insert(sb_archive, 1, {
		mission = _mission_key(),
		won = won and true or false,
		duration = math.floor(tonumber(mission.duration) or 0),
		date = date_ok and date or "",
		players = players,
	})

	for i = #sb_archive, SB_ARCHIVE_MAX + 1, -1 do
		sb_archive[i] = nil
	end

	mod:set("sb_archive", sb_archive)
end

local archive_board = nil
local archive_frame = 0

local function _sb_archive_data()
	local count = #sb_archive
	local page = math.max(1, math.min(count, mod.sb_archive_page or 1))
	local entry = sb_archive[page]
	local title = mod:localize("sb_archive_title") .. (count > 0 and ("   " .. page .. " / " .. count) or "")

	if type(entry) ~= "table" or type(entry.players) ~= "table" then
		local data = _sb_build({}, { title = title, footer = mod:localize("sb_archive_footer") })

		data.mission = mod:localize("sb_archive_none")
		data.outcome = ""
		data.time = ""

		return data
	end

	return _sb_build(entry.players, {
		mission = entry.mission,
		won = entry.won,
		duration = entry.duration,
		date = entry.date,
		title = title,
		footer = mod:localize("sb_archive_footer"),
	})
end

-- Drawn by the HUD element (hub and missions); never on top of the end screen.
mod.draw_sb_archive = function (ui_renderer)
	if not mod.sb_archive_visible or mod.end_view_active or not mod.scoreboard or not mod:is_enabled() then
		return
	end

	local board = mod.scoreboard

	if not archive_board then
		archive_board = board.create_widget("gameplay_medals_sb_archive")
		archive_frame = 0
	end

	-- Refilled on open and page change, and every 30 frames (row toggles in the mod options).
	if archive_frame <= 0 or mod.sb_archive_dirty then
		mod.sb_archive_dirty = false
		archive_frame = 30
		board.fill(archive_board, _sb_archive_data())
	end

	archive_frame = archive_frame - 1
	board.draw(archive_board, ui_renderer)
end

mod.toggle_sb_archive = function ()
	if mod.end_view_active then
		return
	end

	mod.sb_archive_visible = not mod.sb_archive_visible
	mod.sb_archive_page = 1
	mod.sb_archive_dirty = true

	if mod.sb_archive_visible and mod.panel_visible then
		mod.panel_visible = false
		mod.panel_dirty = true
	end
end

local function _sb_archive_step(step)
	if not mod.sb_archive_visible then
		return
	end

	mod.sb_archive_page = math.max(1, math.min(math.max(#sb_archive, 1), (mod.sb_archive_page or 1) + step))
	mod.sb_archive_dirty = true
end

-- Older = further back in the list.
mod.sb_archive_older = function ()
	_sb_archive_step(1)
end

mod.sb_archive_newer = function ()
	_sb_archive_step(-1)
end

end

-- End-of-mission screen: the scoreboard or the medal panel is drawn inside the game's end view (it takes
-- no input of its own; the switch key and the controller's right-stick click are read here).
local end_widget = nil
local end_board = nil
local end_fill_t = -math.huge

-- The end screen always opens on the medals; the scoreboard follows (auto switch below). Nick, Dec 15.
local function _end_first_view()
	return "medals"
end

-- End-view frame count; a second toggle within 2 frames is ignored (the V key can be both the game's
-- inspect input and a user keybind, so one press could fire both).
local end_frame = 0
local toggle_frame = -10

mod.toggle_end_view = function ()
	if not mod.end_view_active or not mod.end_panel_on or mod:get("sb_enabled") == false or not mod.scoreboard then
		return
	end

	if end_frame - toggle_frame <= 2 then
		return
	end

	toggle_frame = end_frame
	mod.end_auto_done = true
	mod.end_view_mode = mod.end_view_mode == "scoreboard" and "medals" or "scoreboard"
	mod.panel_dirty = true
	mod:info("end view -> %s", mod.end_view_mode)
end

local function _draw_end_panel(view, ui_renderer)
	if not ui_renderer or not mod.end_panel_on or not next(recs) then
		return
	end

	-- Follow the end view's own fade: hidden while its rewards summary is open.
	local alpha = view._widget_alpha or 1

	if alpha <= 0 then
		return
	end

	local refill = mod.panel_dirty or clock - end_fill_t > 1

	if refill then
		mod.panel_dirty = false
		end_fill_t = clock
	end

	if mod.end_view_mode == "scoreboard" and mod.scoreboard then
		local board = mod.scoreboard

		if not end_board then
			end_board = board.create_widget("gameplay_medals_scoreboard")
			refill = true
		end

		if refill then
			board.fill(end_board, mod.scoreboard_data())
		end

		end_board.alpha_multiplier = alpha
		board.draw(end_board, ui_renderer)

		return
	end

	local panel = mod.panel

	if not panel then
		return
	end

	if not end_widget then
		end_widget = panel.create_widget("streak_medals_end_panel")
		refill = true
	end

	if refill then
		local title = mod:localize("panel_title_end")

		-- Tell the player the scoreboard is one button away (the medal panel never said so).
		if mod:get("sb_enabled") ~= false and mod.scoreboard then
			title = title .. "   " .. mod:localize("end_switch_hint")
		end

		panel.fill(end_widget, mod.panel_data(), title)
	end

	end_widget.alpha_multiplier = alpha

	panel.draw(end_widget, ui_renderer)
end

mod:hook_safe(CLASS.EndView, "on_enter", function (self)
	mod.end_view_active = true
	mod.sb_archive_visible = false
	mod.end_panel_on = mod:get("end_screen") ~= false and mod:is_enabled()
	mod.end_view_mode = _end_first_view()
	mod.end_seen = 0
	mod.end_auto_done = false
	mod.panel_dirty = true
	end_widget = nil
	end_board = nil
end)

mod:hook_safe(CLASS.EndView, "on_exit", function (self)
	mod.end_view_active = false
	end_widget = nil
	end_board = nil
end)

-- Controller: right-stick click (Xbox RS / PS R3) switches between the scoreboard and the medals. The end
-- view itself does not use this input (end_view.lua: continue, vote, session stats, rate match).
local SWITCH_INPUT = "hotkey_item_inspect"

mod:hook_safe(CLASS.EndView, "_draw_widgets", function (self, dt, t, input_service, ui_renderer, render_settings)
	if not mod.end_view_active then
		return
	end

	end_frame = end_frame + 1

	-- Auto switch: after the first view has been on screen for the set seconds, show the other one, so
	-- both appear with no button press (a manual switch cancels it; 0 seconds = off).
	if mod.end_panel_on and not mod.end_auto_done and (self._widget_alpha or 1) > 0 then
		mod.end_seen = (mod.end_seen or 0) + (tonumber(dt) or 0)

		local delay = tonumber(mod:get("sb_auto_switch")) or 10

		if delay > 0 and mod.end_seen >= delay and mod:get("sb_enabled") ~= false and mod.scoreboard then
			mod.end_auto_done = true
			mod.end_view_mode = mod.end_view_mode == "scoreboard" and "medals" or "scoreboard"
			mod.panel_dirty = true
			mod:info("end view auto -> %s", mod.end_view_mode)
		end
	end

	if input_service and mod.end_panel_on then
		local ok_input, pressed = pcall(input_service.get, input_service, SWITCH_INPUT)

		if ok_input and pressed then
			mod.toggle_end_view()
		end
	end

	local ok, err = pcall(_draw_end_panel, self, ui_renderer)

	if not ok then
		_log_error_once("end screen", err)

		-- A broken scoreboard falls back to the medal panel; a broken medal panel turns the panel off.
		if mod.end_view_mode == "scoreboard" then
			mod.end_view_mode = "medals"
			end_board = nil
		else
			mod.end_panel_on = false
		end
	end
end)

-- ---------------------------------------------------------------------------------------------------
-- Update.
-- ---------------------------------------------------------------------------------------------------
local function _decide_active()
	local state_managers = Managers.state
	local game_mode_manager = state_managers and state_managers.game_mode

	if not game_mode_manager then
		return
	end

	local ok, name = pcall(game_mode_manager.game_mode_name, game_mode_manager)

	mission.mode = ok and name or "unknown"
	mission.active = not T.inactive_modes[mission.mode]
end

-- Slow housekeeping (about once a second).
local function _sweep()
	for unit, t in pairs(credited) do
		if clock - t > T.credit_lifetime then
			credited[unit] = nil
		end
	end

	for unit in pairs(first_hit_by) do
		if not _alive(unit) then
			first_hit_by[unit] = nil
			first_hit_t[unit] = nil
		end
	end

	for unit in pairs(boss_sum) do
		if not _alive(unit) then
			boss_sum[unit] = nil
			boss_max[unit] = nil
		end
	end

	for unit in pairs(push_by) do
		if not _alive(unit) then
			push_by[unit] = nil
			push_t[unit] = nil
		end
	end

	for unit in pairs(dh_released) do
		if not _alive(unit) then
			dh_released[unit] = nil
		end
	end

	-- Kept a while after death, so a kill paired late still sees that this disabler had grabbed someone.
	for unit, t in pairs(has_disabled) do
		if clock - t > T.credit_lifetime and not _alive(unit) then
			has_disabled[unit] = nil
		end
	end

	-- Counter Snipe: drop dead or despawned Snipers (kept a while so a late paired kill still sees the flag).
	for unit, t in pairs(snipe_flag) do
		if clock - t > T.credit_lifetime and not _alive(unit) then
			snipe_flag[unit] = nil
			snipe_fired[unit] = nil
		end
	end

	for unit in pairs(snipe_fired) do
		if snipe_flag[unit] == nil and lasers[unit] == nil and not _alive(unit) then
			snipe_fired[unit] = nil
		end
	end

	for unit in pairs(lasers) do
		if not _alive(unit) then
			lasers[unit] = nil
		end
	end

	-- Tag: a dead enemy cannot be tagged again, so drop it (its unit handle may be reused).
	for _, rec in pairs(recs) do
		local tag_set = rec.tag_set

		for unit in pairs(tag_set) do
			if not _alive(unit) then
				tag_set[unit] = nil
			end
		end
	end

	-- Luggables are not minions: drop a carrier record once it is too old to be credited.
	for unit, t in pairs(lug_t) do
		if clock - t > T.power_cell_window then
			lug_by[unit] = nil
			lug_t[unit] = nil
		end
	end

	local ok3, err3 = pcall(G3.sweep)

	if not ok3 then
		_log_error_once("v1.1 sweep", err3)
	end
end

local function _update_rts()
	for i = #rts_pending, 1, -1 do
		local pending = rts_pending[i]

		if clock - pending.t >= T.rts_watch_seconds then
			table.remove(rts_pending, i)

			if not pending.failed then
				_award(pending.rec, "return_to_sender")
			end
		end
	end
end

local function _update_blessed()
	local player = _local_player()
	local unit = player and player.player_unit
	local rec = unit and unit_to_rec[unit]

	if not rec or rec.medals.blessed then
		return
	end

	local ok, count = pcall(_count_buffs, unit)

	if ok and count >= T.blessed_buffs then
		_award(rec, "blessed")
	elseif not ok then
		_log_error_once("buffs", count)
	end
end

mod.update = function (dt)
	clock = clock + (dt or 0)

	if not mod:is_enabled() then
		return
	end

	_feed_update()

	if _local_player() then
		_request_images()
	end

	if mission.active == nil then
		_decide_active()
	end

	if not mission.active then
		return
	end

	if mission.ended then
		return
	end

	local player_manager = Managers.player
	local players = player_manager and player_manager:players()

	if players then
		for _, player in pairs(players) do
			local ok, err = pcall(_sample_player, player)

			if not ok then
				_log_error_once("player", err)
			end
		end
	end

	for _, rec in pairs(recs) do
		if rec.chain_count > 0 and clock - rec.last_kill_t > T.chain_window then
			local ok, err = pcall(_end_chain, rec)

			if not ok then
				_log_error_once("end chain", err)
			end
		end
	end

	if #reports > 0 or #deaths > 0 then
		local ok, err = pcall(_match)

		if not ok then
			_log_error_once("match", err)
		end
	end

	if #rts_pending > 0 then
		local ok, err = pcall(_update_rts)

		if not ok then
			_log_error_once("rts", err)
		end
	end

	if next(shields) then
		_update_shields()
	end

	if unst then
		local ok, err = pcall(_update_unstoppable)

		if not ok then
			unst = nil

			_log_error_once("unstoppable update", err)
		end
	end

	if s3.we then
		local ok, err = pcall(G3.update)

		if not ok then
			s3.we = nil

			_log_error_once("warp edge", err)
		end
	end

	if next(lasers) then
		local ok, err = pcall(_update_snipers)

		if not ok then
			_log_error_once("counter snipe update", err)
		end
	end

	if #supplies > 0 then
		local ok, err = pcall(_update_supplies)

		if not ok then
			supplies = {}

			_log_error_once("field supplier", err)
		end
	end

	do
		local ok, err = pcall(_update_last_reject)

		if not ok then
			_log_error_once("last reject", err)
		end
	end

	if clock - blessed_t >= T.blessed_poll then
		blessed_t = clock

		_update_blessed()
	end

	if clock - sweep_t >= 1 then
		sweep_t = clock

		local ok, err = pcall(_sweep)

		if not ok then
			_log_error_once("sweep", err)
		end
	end
end

mod.on_disabled = function ()
	_reset_all()
end

-- ---------------------------------------------------------------------------------------------------
-- Commands.
-- ---------------------------------------------------------------------------------------------------
mod:command("gm_sound", mod:localize("cmd_sound"), function (a)
	local index = tonumber(a)

	if index and SOUNDS[index] then
		local ok = _play_sound(index)

		mod:echo(index .. ": " .. SOUNDS[index] .. (ok and "" or "  (failed)"))

		return
	end

	for i = 1, #SOUNDS do
		mod:echo(i .. ": " .. SOUNDS[i])
	end
end)

mod:command("gm_test", mod:localize("cmd_test"), function (a, b)
	if a == "streak" then
		local value = tonumber(b) or 10

		value = math.max(T.streak_step, math.min(T.streak_max, math.floor(value / T.streak_step) * T.streak_step))
		_show("streak", value)
	elseif a == "medal" then
		local def = b and CATALOG[b]

		if def and def.kind == "medal" then
			_show_medal(def)
		else
			mod:echo(mod:localize("cmd_test_unknown"))
		end
	elseif a == "feed" then
		-- Several medals at once, to check the feed layout.
		_show("multi", 3)
		_show("streak", 10)
		_show_medal(CATALOG.headhunter)
		_show_medal(CATALOG.headhunter)
		_show_medal(CATALOG.titan_1000k)
		_show_medal(CATALOG.interdimensional_hero)
		_show_medal(CATALOG.lifeline_3)
	else
		local value = tonumber(a) or 2

		value = math.max(2, math.min(T.chain_max, math.floor(value)))
		_show("multi", value)
	end
end)

-- Keybinds from Mod Options > Medal Commands (same as /gm_history and /gm_career).
mod.show_history = function ()
	_show_mode("history", 1)
end

mod.show_career = function ()
	_show_mode("career")
end

-- Page keys for the mission history panel (open page 1 if it is not showing).
local function _history_step(step)
	-- The scoreboard archive pages with the same arrow keys; it owns them while it is open.
	if mod.sb_archive_visible then
		return
	end

	if not (mod.panel_visible and mod.panel_mode == "history") then
		_show_mode("history", 1)

		return
	end

	local pages = _history_pages()

	mod.history_page = math.max(1, math.min(pages, (mod.history_page or 1) + step))
	mod.medal_scroll = 0
	mod.panel_dirty = true
end

mod.history_next = function ()
	_history_step(1)
end

mod.history_prev = function ()
	_history_step(-1)
end

mod:command("gm_medals", mod:localize("cmd_medals"), function ()
	mod.toggle_panel()
end)

mod:command("gm_history", mod:localize("cmd_history"), function (a)
	local page = math.floor(tonumber(a) or 1)

	_show_mode("history", math.max(1, math.min(_history_pages(), page)))
end)

mod:command("gm_scoreboard", mod:localize("cmd_sb_archive"), function (a)
	if mod.end_view_active then
		return
	end

	mod.sb_archive_visible = true
	mod.sb_archive_page = math.max(1, math.floor(tonumber(a) or 1))
	mod.sb_archive_dirty = true
	mod.panel_visible = false
	mod.panel_dirty = true
end)

mod:command("gm_career", mod:localize("cmd_career"), function ()
	_show_mode("career")
end)
