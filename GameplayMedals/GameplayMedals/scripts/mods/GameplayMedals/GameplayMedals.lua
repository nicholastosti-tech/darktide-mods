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
	match_settle = 0.3, -- M21: a no-unit report waits this long before pairing, so a death arriving just after it still counts as a rival (ambiguous)
	min_direction_dot = 0.7,
	zero_direction_window = 0.3,
	match_dist_weight = 0.1, -- tie-break: each meter between hit point and corpse costs this much score
	match_dist_cap = 10,
	credit_lifetime = 15,

	-- Repeatable medals.
	longshot_distance = 35, -- was 50; only 2 awards in 18 missions (Nick, Dec 16). The game's own Veteran long-range penance uses 30 m.
	-- Overwatch: a special or elite shot dead while it was going for a teammate: in reach of its target (m, below; the game's
	-- own attack ranges, breed_actions/*), charging, aiming a laser or fire at it, throwing a grenade, or shooting at it.
	-- Enemies with a gun (reach 0) must be aiming or shooting: standing near a player is not an attack.
	ow_poll = 0.15,
	ow_window = 0.5, -- the danger was still there this close to the killing shot
	-- After a single shot: the next one is due by then (minion_difficulty_settings.lua:818). Only for enemies that show
	-- nothing else: the others have a laser or a firing effect.
	ow_shot_window = 1.5,
	ow_single_shot = { renegade_shocktrooper = true, cultist_shocktrooper = true },
	ow_reach_default = 3,
	ow_reach = {
		chaos_ogryn_executor = 5,
		chaos_ogryn_bulwark = 4.5,
		chaos_ogryn_gunner = 0,
		renegade_gunner = 0,
		cultist_gunner = 0,
		renegade_shocktrooper = 0,
		cultist_shocktrooper = 0,
		renegade_plasma_gunner = 0,
		renegade_radio_operator = 0,
		renegade_sniper = 0,
		renegade_grenadier = 0,
		cultist_grenadier = 0,
		renegade_flamer = 0,
		renegade_flamer_mutator = 0,
		cultist_flamer = 0,
		renegade_executor = 4.5,
		renegade_berzerker = 4.5,
		cultist_berzerker = 4.5,
		cultist_mutant = 5,
		cultist_mutant_mutator = 5,
		chaos_hound = 10, -- pounces from up to 10 m
		chaos_hound_mutator = 10,
		chaos_armored_hound = 10,
		renegade_netgunner = 14, -- the net flies up to 14 m
		chaos_poxwalker_bomber = 10, -- lunges from 6 m, at a run
		chaos_poxwalker_spewer = 6, -- sprays 5 m
	},
	-- A Scab Bomber killed late in its windup drops its grenade, which looks like a throw: one seen this close to its
	-- death may be that. A Dreg never drops one (only renegade_grenadier_actions.lua:325, 351 has the timing for it).
	ow_drop_window = { renegade_grenadier = 0.1 },
	ow_flame = { cultist_flamer = true, renegade_flamer = true, renegade_flamer_mutator = true },
	ow_flame_range = 22,
	ow_laser_template = "renegade_plasma_gunner_laser",
	ow_gun_templates = { "renegade_gunner_hellgun", "cultist_gunner_stubber" }, -- the Reaper's comes with Blue 42's hook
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
	-- Lifeline I-V = 1-5 revives. Ids kept from the old 1/3/5/7/10 tiers so saved medals and art keys stay valid.
	lifeline = { { 1, "lifeline_1" }, { 2, "lifeline_3" }, { 3, "lifeline_5" }, { 4, "lifeline_7" }, { 5, "lifeline_10" } },
	monster_hunter = { { 5, "monster_hunter_5" }, { 10, "monster_hunter_10" } },
	monstrosity_breeds = { chaos_plague_ogryn = true, chaos_beast_of_nurgle = true, chaos_spawn = true },
	titan = {
		{ 10000, "titan_10k" },
		{ 20000, "titan_20k" },
		{ 50000, "titan_50k" },
		{ 100000, "titan_100k" },
		{ 250000, "titan_250k" },
		{ 500000, "titan_500k" },
		{ 750000, "titan_1000k" },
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
		{ 1250, "kills_1500" },
		{ 1500, "kills_2000" },
	},
	-- Tank: toughness lost to enemy hits that cost no health (thresholds are first guesses). Like a kill streak,
	-- the running total and the tier index reset when the player is knocked down or dies (earned medals stay).
	tank_tiers = {
		{ 500, "tank_1" },
		{ 1000, "tank_2" },
		{ 1500, "tank_3" },
		{ 2000, "tank_4" },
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
	-- Reaper's Hour: 20 ranged kills (raw reports, attack_type "ranged": gun or staff shots; not melee, grenades or
	-- fire ticks) inside reaper_window seconds. Time Stands Still: 40 kills of any kind (Nick, Dec 21).
	-- After an award the window is cleared, so the next award needs that many fresh kills.
	reaper = { { 20, "reaper_20", true }, { 40, "reaper_40" } }, -- third field: ranged kills only
	reaper_window = 5,
	-- Not Today (v1.5): kill a Mutant mid-charge. Hounds have Sit!, Trappers have Nothing New for the Collection,
	-- and a Mutant holding a teammate is Guardian Angel.
	disabler_breeds = {
		cultist_mutant = true,
		cultist_mutant_mutator = true,
	},
	-- Charge runs at 8-12 m/s (cultist_mutant_actions.lua charge_speed_min/max); its run_speed is 6.
	not_today_speed = 7.5,
	-- The kill must come within this long of the last moment the Mutant moved at charge speed.
	not_today_window = 0.75,
	-- Devoted (v1.5): start the revive / pull-up / net removal within this many seconds of the teammate going down
	-- (and finish it without letting go), or kill the enemy holding them within this many seconds of the grab.
	devoted_window = 3,
	-- My Dream on Fire (v1.5): fire_kills kills by fire within fire_window s. Fire is told by damage profile name only
	-- (clients get the profile, not the damage type): flamers, Purgatus, burning, fire grenades / barrels, phosphor,
	-- incendiary shells. Flamer pistol special pushes and friendly-fire profiles are left out.
	fire_kills = 10,
	fire_window = 3,
	fire_words = { "fire", "flame", "burn", "promethium", "phosphor" },
	fire_exclude = { "push", "friendly_fire" },
	-- Cow Tipper (v1.5): a Crusher's attack voice starts a wind-up (chaos_ogryn_executor_sounds.lua, played through
	-- FlowCallbacks.minion_fx on clients); a player hit or push lands within cow_hit_window s and no swing sound follows
	-- by cow_decide s while the Crusher lives = its attack was broken. Clients cannot see stagger itself.
	cow_breed = "chaos_ogryn_executor",
	cow_windup_sounds = { vce_short_attack = true, vce_long_attack = true, vce_special_attack = true },
	cow_swing_sounds = { executor_cleave = true, executor_sweep = true },
	cow_hit_window = 1.1,
	cow_decide = 1.8,
	-- Safety's On (v1.5): a ranged minion fired at (shot sound with a target, or a ranged hit on) a teammate within
	-- safety_window s before another player killed it. Burst shooters play the shot sound once per burst.
	safety_window = 2.5,
	-- Demoted / Not Enough Sport / Bubble Burster (v1.5).
	captain_breeds = { renegade_captain = true, cultist_captain = true },
	twin_breeds = { renegade_twin_captain = true, renegade_twin_captain_two = true },
	-- Bubble Burster: the void shield break and the breaking hit's report may arrive in either order.
	bubble_window = 0.3,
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
	-- Meat Shield (v1.8.0), any class: or aegis_blocks unbroken blocks (any weapon) within aegis_block_window s, each with a teammate
	-- within aegis_guard_distance m of you; then aegis_block_cooldown s before it can be earned this way again.
	aegis_blocks = 5,
	aegis_block_window = 5,
	aegis_guard_distance = 5,
	aegis_block_cooldown = 60,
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

	-- Grenadier: elite and special kills by one grenade (kills grouped from the first one, this many seconds).
	-- Damage profile names from demolitions_damage_profile_templates.lua, grenade_damage_profile_templates.lua and
	-- broker_damage_profile_templates.lua, as used by player_grenade_explosion_templates.lua. Burn, bleed,
	-- shock-over-time, smoke and stun profiles are left out on purpose.
	grenade_window = 0.3,
	grenadier_kills = 3,
	knife_profiles = { zealot_throwing_knives = true }, -- or this many throwing knife kills within knife_window s
	knife_window = 3,
	-- Dexterous (v1.8.0; id quick_draw): a ranged and a melee weapon kill on elites / specialists within this many seconds.
	draw_window = 5,
	-- Reported as RANGED or MELEE by the game but no gun or melee weapon hit. Grenades and blitzes have their own lists.
	draw_reject = {
		zealot_throwing_knives = true, -- player_projectile_templates.lua
		ogryn_friendly_rock_impact = true,
		broker_missile_launcher_impact = true,
		luggable_battery = true,
		expedition_artillery_strike_grenade_impact = true,
		ogryn_dodge_impact = true, -- ogryn_buff_templates.lua:3064
		sticky_dodge_push = true,
		ogryn_charge_impact = true, -- lunge templates
		ogryn_charge_impact_damage = true,
		adamant_charge_impact = true,
		zealot_dash_impact = true,
		slide_knockdown = true, -- player_character_state_sliding.lua:30
		dauntless_whip = true, -- dauntless_whip.lua (combat ability)
		dauntless_whip_flay = true,
		chordclaw_main = true, -- cryptic_transonic_claw.lua (combat ability)
		chordclaw_horizontal = true,
		chordclaw_sticky = true,
		chordclaw_sticky_dodge = true,
		chordclaw_stab_bleed = true,
	},
	-- Disabled Disablers (v1.8.0): every breed with the game's own disabler tag, by type.
	disabler_types = {
		chaos_hound = "hound",
		chaos_hound_mutator = "hound",
		chaos_armored_hound = "hound",
		renegade_netgunner = "trapper",
		cultist_mutant = "mutant",
		cultist_mutant_mutator = "mutant",
	},
	disabler_count = 3,
	pockets_amount = 100, -- Deep Pockets: Plasteel + Diamantine this player picked up in one mission, added together
	-- Own fire grenade: its fire burns pool_life s (player_liquid_area_templates.lua:12). pool_count kills = Frag Out,
	-- grenadier_kills elites / specialists = Grenadier. The burn after leaving the fire has another profile: not counted.
	pool_profile = "flame_grenade_liquid_area_fire_burning",
	pool_life = 15,
	pool_count = 20,
	pool_trap = "expedition_trap_fire", -- a player's fire trap: same kill profile and burn time
	pool_off_modes = { expedition = true, unknown = true },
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
	-- Cross Mapped (v1.5): grenade / blitz kill from this far (attacker position to the hit). Zealot knives and the
	-- Ogryn rock are not in grenade_profiles (zealot / ogryn damage_profile_templates).
	cross_mapped_distance = 30,
	cross_mapped_group = 1,
	-- Own fire grenade: a direct hit can come this long before the blast (player_projectile_templates.lua:294: fuse 1.7 s
	-- from the throw, plus frag_lag). Both belong to the same throw: one medal.
	cross_fire_profile = "fire_grenade_impact",
	cross_fuse = 2.2,
	cross_mapped_extra = { zealot_throwing_knives = true, ogryn_friendly_rock_impact = true },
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
	-- Binked (v1.8.0; id last_round): one ranged weakspot hit kills an unhurt elite or specialist.
	binked_exclude = { "burning", "bleed", "warpfire", "toxin" }, -- damage-over-time profiles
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
	warp_edge_peril = 0.95, -- v1.5: Peril, or weapon heat (plasma gun / power weapon overheat) on either slot
	warp_edge_window = 0.5,
	warp_edge_confirm = 2,
	warp_edge_fail_states = { exploding = true, dead = true, knocked_down = true },
	-- Rallying Cry: veteran_abilities.lua:72 (Voice of Command), zealot_abilities.lua:35 (Chorus relic).
	rally_abilities = { veteran_combat_ability_shout = true, zealot_relic = true },
	rally_allies = 2,
	-- Bomb Squad: the grenade-in-hand effect runs from windup to throw (renegade_grenadier_actions.lua:304-324:
	-- at least 1.85 s; Dreg cultist_grenadier_actions.lua:306-317: 2.0 s, low throw 1.87 s); a stop sooner than
	-- bomb_squad_throw means the throw never happened.
	bomb_squad_templates = { "renegade_grenadier_grenade", "cultist_grenadier_grenade" },
	bomb_squad_throw = 1.8,
	bomb_squad_grace = 0.3,
	-- M10: the stop may come at most this long after the kill report. A kill mid-windup stops the effect itself, on the
	-- unit's next behavior update (minion_death_manager.lua:84-89 sets "dead" before attack.lua:396 reports the kill;
	-- ai_brain.lua:107-121 only switches the node), so the stop can trail the kill by a frame. 0 = stop never after kill.
	bomb_squad_stop_lag = 0.1,
	-- M9: decided bomb_squad_settle s after the kill, once the stop is known (a kill report can arrive before the stop
	-- of a windup that did end in a throw). Dregs never drop a grenade at death (cultist_grenadier_actions.lua:306-351
	-- has no start_drop_grenade_timing), so a Dreg grenade built since the windup began is a confirmed throw.
	bomb_squad_settle = 1,
	bomb_squad_breeds = { renegade_grenadier = true, cultist_grenadier = true },
	-- Trophy Hunter: different monster breeds (breed tag "monster") the team killed this mission.
	trophy_types = 3,
	-- Nothing New for the Collection: a Trapper that never fired. The net projectile effect starts on every shot,
	-- hit or miss (bt_shoot_net_action.lua:197-228, 401-406; renegade_netgunner_actions.lua:242).
	net_loss_breed = "renegade_netgunner",
	net_loss_template = "renegade_netgunner_net",
	-- Swift: the game itself decides a net was dodged (bt_shoot_net_action.lua:235-272: the target was dodging and the
	-- net is past it) and plays the dodger this sound (dodge.lua:192; from the server by RPC online). Every special,
	-- hound and mutant included, has the same sound, so the net itself must agree: aimed at us, flew past within
	-- swift_reach m (level distance), and the sound came within swift_match s of that moment. Decided swift_settle s
	-- after the net landed: a net that caught us never counts.
	swift_sound = "wwise/events/player/play_player_dodge_melee_success_specials",
	swift_match = 0.25,
	swift_reach = 4,
	swift_settle = 0.6,
	swift_flight = 3, -- a net whose landing was never seen (14 m at 20 m/s is 0.7 s)
	swift_keep = 1.5, -- decided nets stay this long, so a net that caught us can still claim its own sound
	-- Sit!: push a hound mid-leap. Clients see the leap only as the breed sound alias "sfx_leap" played through
	-- FlowCallbacks.minion_fx (flow_callbacks.lua:312-338; chaos_hound_sounds.lua:15). The leap action runs a
	-- 0.67-0.8 s windup then the flight (chaos_hound_actions.lua:43-44; bt_chaos_hound_leap_action.lua:86, 208-218).
	sit_breeds = { chaos_hound = true, chaos_hound_mutator = true, chaos_armored_hound = true },
	sit_sound = "sfx_leap",
	sit_window = 2,
	-- The game's own "pushed out of the leap" hit (bt_chaos_hound_leap_action.lua:129-137, attack_type nil).
	sit_profile = "chaos_hound_push",
	sit_cooldown = 3,

	-- v1.2 medals (state in s3, code in G3.kill4 / G3.rager / G3.lead / G3.defused / G3.cleave).
	-- Gun to a Knife Fight: melee kill of a ranged elite / special (breed.ranged, renegade_gunner_breed.lua:44 etc.),
	-- flamers left out (they are not shooters; renegade_flamer_breed.lua:44, cultist_flamer_breed.lua:44).
	knife_fight_exclude = { renegade_flamer = true, renegade_flamer_mutator = true, cultist_flamer = true },
	-- v1.5: the enemy must have its gun out (last wielded slot, minion_visual_loadout_extension.lua:346-398; clients
	-- get it from rpc_minion_wield_slot). A Gunner or Shotgunner that swapped to its melee weapon does not count.
	knife_fight_slot = "slot_ranged_weapon",
	-- Holy Rounds (v1.5): a ranged killing blow (gun or staff shot, attack_type "ranged") on a Crusher or Mauler.
	heavy_shot_breeds = { chaos_ogryn_executor = true, renegade_executor = true },
	-- Defused: the two flamers with a fuel tank (flamer_backpack_counter spawn buff, renegade_flamer_breed.lua:110,
	-- cultist_flamer_breed.lua:110; the mutator flamer has none). Their death explosion templates come from
	-- renegade_flamer_actions.lua:600-601 / cultist_flamer_actions.lua:600-601 (minion_explosion_templates.lua:543-650).
	defused_breeds = { renegade_flamer = true, cultist_flamer = true },
	defused_templates = {
		explosion_settings_renegade_flamer = true,
		explosion_settings_interrupted_renegade_flamer = true,
		explosion_settings_cultist_flamer = true,
		explosion_settings_interrupted_cultist_flamer = true,
	},
	defused_wait = 1, -- seconds after the kill before deciding (the explosion RPC and the kill report can arrive in either order)
	defused_before = 2, -- an explosion this long before the kill report still counts (kill pairing can lag by match_window)
	defused_radius = 2, -- position fallback when the explosion has no unit
	-- Gained The Lead: checked every gained_lead_poll seconds; the new sole leader needs at least this score
	-- (about 7 elite kills; keeps the opening seconds of a mission from flip-flopping the lead).
	gained_lead_poll = 2,
	gained_lead_min_score = 100,
	-- Cleaver: kills from one melee swing (same damage profile, counted from the first kill of the group). A sweep
	-- hits enemies over a few frames, so the window is a bit wider than one frame (Bulldozer uses 0.25 for melee).
	cleaver_count = 4,
	cleaver_window = 0.2,
	-- Pest Control: one of each specialist type (breed files in settings/breed/breeds/; poxwalker bomber and
	-- spewer are not on the list).
	pest_types = {
		renegade_netgunner = "trapper",
		chaos_hound = "hound",
		chaos_hound_mutator = "hound",
		chaos_armored_hound = "hound",
		cultist_mutant = "mutant",
		cultist_mutant_mutator = "mutant",
		renegade_grenadier = "bomber",
		cultist_grenadier = "bomber",
		renegade_flamer = "flamer",
		renegade_flamer_mutator = "flamer",
		cultist_flamer = "flamer",
		renegade_sniper = "sniper",
	},
	pest_count = 6,
	-- Equally Ugly (v1.5): this many different specialist types (the pest_types list) killed within ugly_window s.
	ugly_count = 3,
	-- Equally Ugly also counts these specials as their own types (they are not in Pest Control's list).
	ugly_extra = { chaos_poxwalker_bomber = "poxburster", chaos_poxwalker_spewer = "spewer" },
	ugly_window = 5,
	-- Show Stopper: a Rager killed before it started any attack. Attack start = one of its melee sound aliases
	-- played through FlowCallbacks.minion_fx (renegade_berzerker_sounds.lua:12-22, cultist_berzerker_sounds.lua:12-22;
	-- none of them use proximity culling, so clients always get them).
	show_stopper_breeds = { renegade_berzerker = true, cultist_berzerker = true },
	show_stopper_sounds = {
		swing = true,
		swing_large = true,
		vce_melee_attack_anim_attack_01 = true,
		vce_melee_attack_anim_combo_attack_01 = true,
		vce_melee_attack_final_vce = true,
		vce_melee_attack_normal = true,
		vce_melee_attack_short = true,
	},
	show_stopper_distance = 10, -- some player was this close to the Rager when it died

	-- v1.3 medals (state in s3, code in G3.kill5 and the G3 functions after it).
	-- Shock Therapy: electric kills by the local player (raw kill reports, profile name only). Profile names from
	-- demolitions_damage_profile_templates.lua, power_maul(_shield)_damage_profile_templates.lua,
	-- psyker_damage_profile_templates.lua, force_staff_damage_profile_templates.lua, arc_rifle_damage_profile_templates.lua,
	-- cryptic_damage_profile_templates.lua, dauntless_damage_profile_templates.lua, buff_damage_profile_templates.lua.
	-- Also every "powermaul_" profile except the Ogryn maul's "powermaul_2h_" / "powermaul_explosion" ones, any name with
	-- "chain_light" / "arc_chain", and profiles whose own damage_type / stagger_category is electric. Thunder hammer
	-- (blunt_thunder) and shotgun shock shells (pellet_shock, profile names shared with normal shells) are not electric.
	shock_count = 5,
	shock_window = 10,
	shock_profiles = {
		arc_grenade = true,
		arc_grenade_chain_jump_damage = true,
		shock_grenade = true,
		shock_grenade_stun_interval = true,
		shock_mine_self_destruct = true,
		shockmaul_stun_interval_damage = true,
		shockmaul_shield_stun_interval_damage = true,
		psyker_heavy_swings_shock = true,
		psyker_stun = true,
		psyker_shield_stagger = true,
		chain_lightning_killing_blow = true,
		default_chain_lighting_attack = true,
		default_chain_lighting_interval = true,
		dauntless_whip_electrocution = true,
		arc_rifle_p1_m1_damage = true,
		arc_rifle_p1_m1_damage_braced = true,
		cryptic_discharge_shock_damage = true,
		cryptic_discharge_weapon_shock = true,
		cryptic_arc_grenade_shock_damage = true,
		cryptic_arc_shock_damage = true,
		arc_damage_on_melee_hit = true,
	},
	-- Hive Scum toxin stun ticks carry damage_type electrocution (buff_damage_profile_templates.lua:781), but they are a toxin.
	-- Brain Burst (psyker_smite_*, talent icon psyker_blitz_brain_burst, psyker_talents.lua:185-190) is not electric.
	shock_exclude = { primer_stun = true, broker_toxin_stacks_stun_interval = true },
	shock_exclude_prefix = "psyker_smite",
	shock_types = {
		electrocution = true,
		arc_chain = true,
		shock_mine = true,
		blunt_shock = true,
		blunt_shock_active = true,
		blunt_arc_active = true,
		shock_stuck = true,
		arc_rifle = true,
	},
	-- Curb Stomp: only the killing blow on an elite / special / monster after other players dealt this share of its
	-- max health. Any earlier local damage > 0 blocks it (the killing report goes down the DIED branch and is never added).
	curb_share = 0.9,
	curb_stale = 120, -- a tracked enemy nobody hit for this long is dropped (unit handles can be reused)
	-- By the Book: not knocked down / killed for this long (or a won mission never downed, there from the start).
	by_the_book_seconds = 900,
	book_exclude_modes = { shooting_range = true, training_grounds = true, prologue = true }, -- same as NO_RECORD (Speed Run)
	book_down_states = { knocked_down = true, dead = true, hogtied = true, netted = true }, -- "ever down" for the win path
	-- Cleansed: corruption (permanent damage) drops by a full wound segment (wound_max_health / max_wounds,
	-- health.lua:127-137) in one sampled step (no pooling; cleanse_tolerance health points of rounding allowed). Not within
	-- cleanse_block s of being knocked down / dead / hogtied (corruption reads 0 while down), not within cleanse_station s
	-- of a successful medicae station use; confirmed cleanse_confirm s later if no down was seen and the unit is the same.
	cleanse_tolerance = 0.5,
	cleanse_block = 1,
	cleanse_station = 2,
	cleanse_confirm = 0.5,
	cleanse_bad_states = { knocked_down = true, dead = true, hogtied = true },
	-- Eye for an Eye: a minion's ranged hit on the local player (attack_type "ranged", minion_attack.lua:382,
	-- projectile_damage_extension.lua:122) that landed (attack_settings.lua:5), then the local player kills it.
	eye_window = 3,
	eye_results = { damaged = true, toughness_absorbed = true, toughness_broken = true, knock_down = true, golden_health_damaged = true },
	-- Frag Out: kills from one grenade blast. A group is opened only by a local grenade explosion seen in the
	-- Explosion.create_husk_explosion hook (player_grenade_explosion_templates.lua); kills count only with that template's
	-- blast profiles (frag_profiles: profile -> template; *_impact direct hits, burn and the fire grenade's shared
	-- default_grenade blast are left out). A second local blast inside the group's window makes the new group ambiguous
	-- (no award); a repeat of the same template within frag_blast_dedupe s and frag_replica_dist m is the same blast
	-- (predicted + synced). Ogryn box cluster bomblets cannot be tied to one throw, so they are not counted.
	frag_count = 10,
	-- v1.5 universal: Psyker blitz kills (Brain Burst, Assail, Smite) count for Grenadier, and kills from one blitz
	-- use (grouped from the first kill, frag_window + frag_lag s) count for Frag Out
	-- (psyker_damage_profile_templates.lua:143, 288-394, 470).
	blitz_profiles = {
		psyker_smite_kill = true,
		psyker_throwing_knives = true,
		psyker_throwing_knives_aimed = true,
		psyker_throwing_knives_aimed_pierce = true,
		psyker_throwing_knives_pierce = true,
		psyker_throwing_knives_psychic_fortress = true,
		psyker_protectorate_channel_chain_lightning_activated = true,
		psyker_protectorate_spread_chain_lightning_interval = true,
	},
	frag_window = 1, -- kills within 1 s of the blast...
	frag_lag = 0.5, -- ...plus kill report delay (attack_report_manager.lua:24, 77-85)
	frag_blast_dedupe = 0.2,
	frag_replica_dist = 1,
	frag_profiles = {
		frag_grenade = "frag_grenade",
		close_frag_grenade = "frag_grenade",
		shock_grenade = "shock_grenade",
		broker_flash_grenade = "broker_flash_grenade",
		broker_flash_grenade_close = "broker_flash_grenade",
		broker_tox_grenade = "broker_tox_grenade",
		broker_missile_launcher_explosion = "broker_missile_launcher",
		broker_missile_launcher_explosion_close = "broker_missile_launcher",
		krak_grenade = "krak_grenade",
		close_krak_grenade = "krak_grenade",
		ogryn_grenade = "ogryn_grenade_frag",
		close_ogryn_grenade = "ogryn_grenade_frag",
		adamant_grenade = "adamant_grenade",
		close_adamant_grenade = "adamant_grenade",
		arc_grenade = "arc_grenade",
		holy_grenade_explosion = "dauntless_holy_grenade",
		holy_grenade_explosion_close = "dauntless_holy_grenade",
	},
	frag_templates = {
		frag_grenade = true,
		shock_grenade = true,
		broker_flash_grenade = true,
		broker_tox_grenade = true,
		broker_missile_launcher = true,
		krak_grenade = true,
		ogryn_grenade_frag = true,
		adamant_grenade = true,
		arc_grenade = true,
		dauntless_holy_grenade = true,
	},
	-- Layup: the local player kills an enemy a teammate (bots too) pushed, shouted at or hit with an explosion this
	-- recently (clients cannot see stagger itself: stagger.lua:455 is server-only blackboard data).
	layup_window = 2.5,
	layup_reject = { blocked = true, shield_blocked = true, shield_absorbed = true, dodged = true, friendly_fire = true }, -- attack.lua:483-521; M10: + shield_absorbed (attack_settings.lua:5)
	-- Hazard Pay: special killed while the local player has an in-liquid buff (liquid_area_extension.lua:932, synced).
	hazard_buffs = {
		cultist_flamer_in_fire_liquid = true,
		renegade_flamer_in_fire_liquid = true,
		renegade_grenadier_in_fire_liquid = true,
		prop_in_liquid_fire_burning_movement_slow = true,
		fire_trap_liquid_area = true,
		promethium_liquid_area = true,
		in_toxic_gas = true,
		in_cultist_grenadier_gas = true,
		in_twin_toxic_gas = true,
		in_buildup_twin_toxic_gas = true,
	},
	hazard_poll = 0.1, -- also the only grace at either end of an in-liquid interval
	hazard_intervals = 4, -- last in-liquid intervals kept (covers re-entry before a late kill pairing)
	-- Efficient Usage: one medicae station use (health_station_interaction.lua:71-115) heals this share of max health.
	-- Host / solo: health just before and just after the original stop (the heal happens inside it). Client: the first
	-- health jump in efficient_watch s after a successful stop (the heal arrives through the synced damage field).
	efficient_fraction = 0.5,
	efficient_watch = 1.5,

	-- v1.4 medals (state in s3, code in G3.kill6 and the G3 functions after it). M9 rule: no award without proof; an
	-- event the client cannot tie to its source is never credited (a swiftdal is fine, a false one is not).
	-- Denied: a Scab / Dreg Bomber killed before it ever threw. A grenade is seen when its projectile is built
	-- (ProjectileFxExtension.init gets owner_unit + projectile_template_name: host item_projectile_unit_template.lua:112-117,
	-- clients husk_init :160-188; minion_projectile_templates.lua:13, 169). Any grenade from that bomber, up to
	-- denied_settle s after the kill, vetoes: a Scab killed late in its windup drops its grenade at death
	-- (bt_grenadier_throw_action.lua:47-58) and the client cannot tell that drop from a throw. The bomber must have been
	-- spawned (MinionFxExtension.init) more than denied_join_grace s after this mission's state began (a hot join does not
	-- show earlier throws) and not before a grenade whose owner was unknown (item_projectile_unit_template.lua:166-170).
	denied_breeds = { renegade_grenadier = true, cultist_grenadier = true },
	denied_projectiles = { renegade_grenadier_fire_grenade = true, cultist_grenadier_grenade = true },
	denied_settle = 1,
	denied_join_grace = 10,
	-- M10: denied_burst_count minion builds within denied_burst_window s = a join / load burst (history unknown).
	denied_burst_window = 1,
	denied_burst_count = 12,
	-- Beacon: on a Lights Out mission the local player starts beacon_fires fires: own fire grenade blasts
	-- (player_grenade_explosion_templates.lua:104; a repeat within frag_blast_dedupe s and frag_replica_dist m of any
	-- recent own fire blast is the same blast), tank flamers whose tank blast names that exact flamer
	-- (bt_flamer_check_backpack_action.lua:23-37) when we killed it and no other player damaged it (so the tank hits were
	-- ours), and fire barrels that went idle -> triggered (hazard_prop_extension.lua:142-160, 243-265: the first hit lights
	-- the fuse, a second only speeds it up) with a local hit report on that barrel and no hit report from anyone else
	-- within beacon_barrel_window s of the trigger. BEST GUESS that prop hit reports reach the client; if not, barrels
	-- never count.
	beacon_fires = 5,
	beacon_grenade = "fire_grenade",
	beacon_barrel_window = 0.25,
	-- M10: a barrel also needs the server's add_damage to name the local player as the one who lit it, so barrels count
	-- on a host / solo only. Flamers need our own earlier damaging hit (first_hit_by = our unit).
	-- Valiant: valiant_kills confirmed kills within valiant_window s with no health, corruption or toughness lost. A loss
	-- is a rise of damage_taken / permanent_damage_taken / toughness_damage above valiant_epsilon, a damaging or
	-- toughness hit report on the local player, being down, a new unit or a missing reading. A full streak is only
	-- awarded after valiant_settle s with fresh health and toughness readings and no loss.
	valiant_kills = 50,
	valiant_window = 15,
	valiant_epsilon = 0.001,
	valiant_settle = 0.5,
	valiant_loss_results = {
		damaged = true,
		died = true,
		knock_down = true,
		toughness_absorbed = true,
		toughness_absorbed_melee = true,
		toughness_broken = true,
		golden_health_damaged = true,
		golden_health_broken = true,
	},
	-- Juiced (Nick, Dec 27): every elite or special kill during a stimm buff on the local player gives one medal (syringe_buff_templates.lua:49,
	-- 183, 250, 293; broker_buff_templates.lua:4082). Every buff application is its own interval, from the first to the
	-- last poll that saw it (the heal stimm can run beside another one). A kill counts only if its report time is inside
	-- an interval; a kill after the last poll waits for the next one. Closed intervals are kept juiced_keep s for late
	-- kill pairing.
	juiced_buffs = {
		syringe_heal_corruption_buff = true,
		syringe_ability_boost_buff = true,
		syringe_power_boost_buff = true,
		syringe_speed_boost_buff = true,
		syringe_broker_buff = true,
	},
	juiced_keep = 3,
	-- Doctor on Duty: doctor_count different teammates healed (health up by more than doctor_heal) inside doctor_radius
	-- of the medicae crate the local player placed (proximity_radius 3, medical_crate.lua:9-18). The crate is the
	-- deployable unit (InteracteeExtension.init with the medicae crate description,
	-- medical_crate_deployable_unit_template.lua:6-14, host and client) that appeared within doctor_link_time s and
	-- doctor_link_dist m of our placement, and the only one that did. A teammate inside another crate's radius is not
	-- counted, readings start over when a teammate leaves, and a gone crate stops counting. BEST GUESS: another heal
	-- while standing at our crate also counts (the client cannot see heal sources).
	doctor_count = 3,
	doctor_radius = 3,
	doctor_heal = 0.02,
	doctor_link_time = 3,
	doctor_link_dist = 3,
	-- M10: the crate's placer is read from the server's proximity extension where it exists (host / solo). On a client
	-- a crate is ours only if it appeared within doctor_link_fast s of our placement and within doctor_link_dist m of us.
	doctor_link_fast = 1,
	doctor_crate_description = "loc_pickup_deployable_medical_crate_01",
	-- Can Opener: the local player's shove or direct hit (push / melee / ranged report) that made contact with a Bulwark
	-- (damaged, or stopped by its shield; damage_taken_calculation.lua:171), then our kill of it within
	-- can_opener_window s. Dodged / other results and the killing report do not count. Stagger is server only.
	can_opener_breed = "chaos_ogryn_bulwark",
	can_opener_window = 2.5,
	can_opener_types = { push = true, melee = true, ranged = true },
	can_opener_results = { damaged = true, shield_blocked = true, shield_absorbed = true },
	-- Jackpot: a chest the local player opened, confirmed by the server (ChestInteraction.stop with interactor_is_server,
	-- chest_interaction.lua:7-14), that yielded jackpot_need pickups of any kind (v1.5: any 3 items, all ammo counts) whose pickup_spawner_unit is
	-- that chest (pickup_spawner_extension.lua:288-298). Only the server knows the spawner.
	-- Online (every normal mission): the server tells everyone who opened a chest (InteracteeExtension.stopped). A pickup
	-- belongs to the nearest chest opened between jackpot_before s after and jackpot_after s before it appeared, within
	-- jackpot_reach m. It is decided after jackpot_settle s, so an item swapped out by a player can be ruled out first.
	-- Two chests about equally near (jackpot_tie m) decide nothing. The reach is a guess: the log shows real distances.
	jackpot_need = 3,
	jackpot_window = 2,
	jackpot_before = 0.5,
	jackpot_after = 1,
	jackpot_reach = 2,
	jackpot_tie = 0.5,
	jackpot_settle = 0.6,
	-- Put down or lost by a player, never in a chest.
	jackpot_not_loot = {
		ammo_cache_deployable = true,
		medical_crate_deployable = true,
		expedition_loot_player_drop = true,
	},
	-- Bonk (v1.8.0): one melee hit takes bonk_damage health or more, overkill not counted, once per enemy.
	bonk_damage = 3000,
	bonk_reject = { ogryn_dodge_impact = true, sticky_dodge_push = true }, -- melee reports that are no weapon hit
	bonk_poll = 0.1, -- synced health is read this often, only for enemies with bonk_damage health or more
	bonk_fresh = 0.3, -- a killing hit needs a reading at most this old
	bonk_heal = 1, -- synced damage dropped by more than this: healed, so its killing hit is not judged
	bonk_ring = 96, -- readings and hits remembered per enemy (a kill can be paired late)

	-- HUD feed.
	feed_slots_max = 5,
	panel_max_lines = 17,
	panel_columns = 4, -- team and history pages: one column per player / mission
	career_columns = 5,
	guide_columns = 2,
	guide_rows = 18, -- career page 1: 156 medals / 5 = 32 rows
	career_pages = 2, -- 2 = enemy medals, one row per enemy, one column per tier (T.enemy_tiers)

	-- Enemy medals (Nick, Dec 26): kills of one enemy type this mission (not reset by going down), any player.
	-- Scab / Dreg / armored / mutator versions of an enemy share one count. Every special and elite breed in
	-- settings/breed/breeds/ is here except chaos_poxwalker_spewer (only in one Havoc modifier) and
	-- renegade_radio_operator (event enemy).
	enemy_tiers = { 5, 10, 15, 20 },
	-- Online ledger (G3.enemy_*): a melee / ranged kill report can only belong to an enemy that died within
	-- enemy_reach m of its hit point (wide: only rules out other fights). A contested group is dropped after
	-- enemy_max_wait s.
	enemy_reach = 8,
	enemy_max_wait = 6,
	-- Blue 42 (Nick, Dec 26): melee kill on a Reaper while its gun fires. The gun effect runs only while it shoots
	-- (chaos_ogryn_gunner_heavy_stubber.lua, started and stopped on every client); dying stops it just before the
	-- death message, so a stop at most blue_grace s earlier still counts. A burst that ended by itself that shortly
	-- before the kill counts too: the client cannot tell the two apart.
	blue_breed = "chaos_ogryn_gunner",
	blue_template = "chaos_ogryn_gunner_heavy_stubber",
	blue_grace = 0.15,
	-- Special Sniper (Nick, Dec 26): this many ranged elite / special kills with no melee kill on one in between.
	-- Grenades, burning and other kills neither count nor break it; horde and monster kills do not matter.
	snipe_count = 10,
	enemy_types = {
		chaos_hound = "hound",
		chaos_hound_mutator = "hound",
		chaos_armored_hound = "hound",
		renegade_netgunner = "trapper",
		cultist_mutant = "mutant",
		cultist_mutant_mutator = "mutant",
		renegade_sniper = "sniper",
		renegade_flamer = "flamer",
		renegade_flamer_mutator = "flamer",
		cultist_flamer = "flamer",
		renegade_grenadier = "bomber",
		cultist_grenadier = "bomber",
		chaos_poxwalker_bomber = "poxburster",
		chaos_ogryn_executor = "crusher",
		renegade_executor = "mauler",
		chaos_ogryn_bulwark = "bulwark",
		chaos_ogryn_gunner = "reaper",
		renegade_berzerker = "rager",
		cultist_berzerker = "rager",
		renegade_gunner = "gunner",
		cultist_gunner = "gunner",
		renegade_shocktrooper = "shotgunner",
		cultist_shocktrooper = "shotgunner",
		renegade_plasma_gunner = "plasma",
	},
	inactive_modes = { hub = true, prologue_hub = true },
}

mod.T = T

mod:register_hud_element({
	class_name = "HudElementGameplayMedals",
	filename = "GameplayMedals/scripts/mods/GameplayMedals/HudElementGameplayMedals",
	use_hud_scale = true,
	visibility_groups = {
		"alive",
		"cutscene", -- v1.5.7: medals awarded at extraction stay on screen into the outro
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
local SHOUT = AttackSettings.attack_types.shout
local EXPLOSION = AttackSettings.attack_types.explosion

-- Medal catalog: list in panel order, plus lookup by id. Names are localized once.
local CATALOG_LIST = mod:io_dofile("GameplayMedals/scripts/mods/GameplayMedals/GameplayMedals_catalog") or {}
local CATALOG = {}

-- v1.5: a few words under each medal on the HUD (GameplayMedals_hints.lua).
local HINTS = mod:io_dofile("GameplayMedals/scripts/mods/GameplayMedals/GameplayMedals_hints") or {}

for i = 1, #CATALOG_LIST do
	local def = CATALOG_LIST[i]

	def.name = mod:localize(def.loc)
	def.hint = type(HINTS) == "table" and HINTS[def.id] or nil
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
-- Boss damage / Daemonhost marks of a dead unit are kept this long after it is first seen dead, so an online kill
-- report still waiting to pair (match_window + match_settle) reads them before the sweep drops them.
local gone_t = {}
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
-- v1.5 Not Today: Mutant unit -> its locomotion extension, and the last clock time it moved at charge speed.
local mutant_loco = setmetatable({}, { __mode = "k" })
local mutant_charge_t = setmetatable({}, { __mode = "k" })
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

-- "Elite" = elite or special, one group.
local function _counted_tags(tags)
	if not tags then
		return false
	end

	return (tags.elite or tags.special) and true or false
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
-- 256 px copies: medals show at 116 px (232 at 4K), so 512 px art only cost memory (217 MB down to 54).
local IMAGE_BASE = "https://raw.githubusercontent.com/nicholastosti-tech/darktide-streak-medals/main/images_256/"
local IMAGE_FILES = {
	multi_2 = "mk02_double_v2.png",
	multi_3 = "mk03_triple_v2.png",
	multi_4 = "mk04_quad_v2.png",
	multi_5 = "mk05_penta_v2.png",
	multi_6 = "mk06_hexa_v2.png",
	multi_7 = "mk07_hepta_v2.png",
	multi_8 = "mk08_octa_v2.png",
	multi_9 = "mk09_nona_v2.png",
	multi_10 = "mk10_deca_v2.png",
	multi_11 = "mk11_purgakill_v2.png",
	multi_20 = "mk20_cleanser_v2.png",
	streak_10 = "ks010_killing_spree_v2.png",
	streak_20 = "ks020_killing_frenzy_v2.png",
	streak_30 = "ks030_rampage_v2.png",
	streak_40 = "ks040_purgation_v2.png",
	streak_50 = "ks050_zealous_fury_v2.png",
	streak_60 = "ks060_righteous_wrath_v2.png",
	streak_70 = "ks070_unstoppable_faith_v2.png",
	streak_80 = "ks080_hand_of_the_emperor_v2.png",
	streak_90 = "ks090_living_saint_v2.png",
	streak_100 = "ks100_emperors_chosen.png",
	m_headhunter = "m_headhunter_v2.png",
	m_critical_judgment = "m_critical_judgment_v2.png",
	m_one_and_done = "m_one_and_done_v2.png",
	m_executioner = "m_executioner_v2.png",
	m_longshot = "m_longshot_v2.png",
	m_double_tap = "m_double_tap_v2.png",
	m_untouchable_25 = "m_untouchable_25_v2.png",
	m_untouchable_50 = "m_untouchable_50_v2.png",
	m_gunslinger_10 = "m_gunslinger_10_v2.png",
	m_gunslinger_25 = "m_gunslinger_25_v2.png",
	m_back_from_brink = "m_back_from_the_brink_v2.png",
	m_sharpshooter = "m_sharpshooter_v2.png",
	m_collateral = "m_collateral_v2.png",
	m_dead_eye = "m_dead_eye.png",
	m_exterminatus = "m_exterminatus.png",
	m_revved_up = "m_revved_up_v2.png",
	m_savior = "m_savior_v2.png",
	m_guardian_angel = "m_guardian_angel_v2.png",
	m_overwatch = "m_overwatch_v2.png",
	m_lifeline_1 = "m_lifeline_1.png",
	m_lifeline_3 = "m_lifeline_3.png",
	m_lifeline_5 = "m_lifeline_5.png",
	m_lifeline_7 = "m_lifeline_7.png",
	m_lifeline_10 = "m_lifeline_10.png",
	m_lifted_up = "m_lifted_up_v2.png",
	m_hold_still = "m_hold_still_v2.png",
	m_field_assistant = "m_field_assistant_v2.png",
	m_first_strike = "m_first_strike_v2.png",
	m_beep_booper = "m_beep_booper_v2.png",
	m_titan_10k = "m_titan_10k_v2.png",
	m_titan_20k = "m_titan_20k_v2.png",
	m_titan_50k = "m_titan_50k_v2.png",
	m_titan_100k = "m_titan_100k_v2.png",
	m_titan_250k = "m_titan_250k_v2.png",
	m_titan_500k = "m_titan_500k_v2.png",
	m_titan_1000k = "m_titan_1000k_v2.png",
	m_dmg_100k = "m_dmg_100k_v2.png",
	m_dmg_250k = "m_dmg_250k_v2.png",
	m_dmg_400k = "m_dmg_400k_v2.png",
	m_dmg_600k = "m_dmg_600k_v2.png",
	m_dmg_800k = "m_dmg_800k_v2.png",
	m_dmg_1000k = "m_dmg_1000k_v2.png",
	m_kills_100 = "m_kills_100.png",
	m_kills_200 = "m_kills_200.png",
	m_kills_300 = "m_kills_300.png",
	m_kills_500 = "m_kills_500.png",
	m_kills_750 = "m_kills_750.png",
	m_kills_1000 = "m_kills_1000.png",
	m_kills_1500 = "m_kills_1500_v2.png",
	m_kills_2000 = "m_kills_2000.png",
	m_reaper_20 = "m_reaper_20_v2.png",
	m_reaper_40 = "m_reaper_40_v2.png",
	m_martyr_skull = "m_martyr_skull_v2.png",
	m_scripture = "m_scripture_v2.png",
	m_grimoire = "m_grimoire_v2.png",
	m_power_cell = "m_power_cell_v2.png",
	m_not_today = "m_not_today_v2.png",
	m_warp_aegis = "m_warp_aegis_v2.png",
	m_lights_out = "m_lights_out_v2.png",
	m_banisher = "m_banisher_v2.png",
	m_interdimensional_hero = "m_interdimensional_hero_v2.png",
	m_monster_hunter_5 = "m_monster_hunter_5_v2.png",
	m_monster_hunter_10 = "m_monster_hunter_10_v2.png",
	m_return_to_sender = "m_return_to_sender_v2.png",
	m_cold_steel = "m_cold_steel_v2.png",
	m_blessed = "m_blessed_beyond_measure_v2.png",
	m_germaphobe = "m_germaphobe_v2.png",
	m_mvp = "m_mvp_v2.png",
	m_shoulder_to_shoulder = "m_fist_bump_v2.png", -- renamed medal Fist Bump Yall (id kept)
	m_havoc_forged = "m_havoc_forged_v2.png",
	m_grenadier = "m_grenadier.png",
	m_barrel_boom = "m_barrel_boom.png",
	m_unstoppable = "m_unstoppable_v2.png",
	m_counter_snipe = "m_counter_snipe.png",
	m_speed_run = "m_speed_run.png",
	m_field_supplier = "m_field_supplier_v2.png",
	m_last_standing = "m_last_standing_v2.png",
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
	m_ledge_clear = "m_ledge_clear_v2.png",
	m_bulldozer = "m_bulldozer_v2.png",
	m_perfect_guard = "m_perfect_guard_v2.png",
	m_warp_edge = "m_warp_edge_v2.png",
	m_rallying_cry = "m_rallying_cry_v2.png",
	m_bomb_squad = "m_bomb_squad_v2.png",
	m_trophy_hunter = "m_trophy_hunter_v2.png",
	m_net_loss = "m_net_loss.png",
	m_swift = "m_swift.png",
	m_sit = "m_sit.png",
	-- Bundles 3-5 (Dec 17)
	m_knife_fight = "m_knife_fight_v2.png",
	m_heavy_shot = "m_heavy_shot.png",
	m_looter = "m_looter.png",
	m_quick_draw = "m_quick_draw.png",
	m_disabled_disablers = "m_disabled_disablers.png",
	m_deep_pockets = "m_deep_pockets.png",
	m_dream_on_fire = "m_dream_on_fire.png",
	m_cross_mapped = "m_cross_mapped_v2.png",
	m_cow_tipper = "m_cow_tipper.png",
	m_safetys_on = "m_safetys_on_v2.png",
	m_devoted = "m_devoted_v2.png",
	m_demoted = "m_demoted_v2.png",
	m_equally_ugly = "m_equally_ugly_v2.png",
	m_bubble_burster = "m_bubble_burster_v2.png",
	m_twins = "m_twins.png",
	m_oops_sorry = "m_oops_sorry_v2.png",
	m_defused = "m_defused_v2.png",
	m_gained_lead = "m_gained_lead_v2.png",
	m_up_close = "m_up_close_v2.png",
	m_cleaver = "m_cleaver_v2.png",
	m_show_stopper = "m_show_stopper_v2.png",
	m_pest_control = "m_pest_control_v2.png",
	m_shock_therapy = "m_shock_therapy.png",
	m_curb_stomp = "m_curb_stomp_v2.png",
	m_by_the_book = "m_by_the_book_v2.png",
	m_cleansed = "m_corruption_cure.png",
	m_eye_for_an_eye = "m_eye_for_eye_v2.png",
	m_frag_out = "m_frag_out_v2.png",
	m_layup = "m_layup_v2.png",
	m_hazard_pay = "m_hazard_pay_v2.png",
	m_efficient_usage = "m_efficient_usage_v2.png",
	m_denied = "m_denied.png",
	m_beacon = "m_pyre_v2.png",
	m_valiant = "m_valiant_v2.png",
	m_juiced = "m_juiced_v2.png",
	m_doctor_on_duty = "m_doctor_on_duty.png",
	m_can_opener = "m_can_opener.png",
	m_jackpot = "m_jackpot_v2.png",
	m_bonk = "m_bonk.png",
	m_blue_42 = "m_blue_42.png",
	m_special_sniper = "m_special_sniper.png",
}

-- Enemy medals: "m_enemy_<enemy>_<tier>.png".
for _, enemy in pairs(T.enemy_types) do
	for tier = 1, #T.enemy_tiers do
		local key = "m_enemy_" .. enemy .. "_" .. tier

		IMAGE_FILES[key] = key .. ".png"
	end
end

-- Kill distance medals: "m_longshot_d30.png" and so on, one picture per 10 m, the last one for everything from there on.
-- Cross Mapped has none yet and shows its usual picture.
for step = 30, 70, 10 do
	IMAGE_FILES["m_longshot_d" .. step] = "m_longshot_d" .. step .. ".png"
end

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

local function _feed_push(key, kind, value, name, image, level, label, hint, distance_image)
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
			entry.hint = hint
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
		distance_image = distance_image, -- shown instead of image once it has loaded
		level = level or "normal",
		label = label,
		hint = hint,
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

	_feed_push(slot, slot, value, name, mod.medal_image_key(slot, value), def and def.level, nil, def and def.hint)
end

-- Pop one of the new medals for the local player.
-- distance: only from medals for a far kill. With Show Kill Distance on, every 10 m step is its own pop.
local function _show_medal(def, distance)
	if mod:get("show_new_medals") == false then
		return
	end

	_play_sound_list(_size_sounds(SOUNDS_LEVEL[def.level] or "small"))

	local key, name, distance_image = def.id, def.name, nil

	if type(distance) == "number" and distance >= 0 and distance < 10000 and mod:get("show_kill_distance") == true then
		local step = math.floor(distance / 10) * 10 -- rounded down: 52 m shows 50 m

		key = key .. "_" .. step
		name = name .. "\n" .. step .. " m"
		distance_image = def.image .. "_d" .. math.max(30, math.min(step, 70))
	end

	_feed_push(key, "medal", 0, name, def.image, def.level, def.label or _initials(def.name), def.hint, distance_image)
end

-- ---------------------------------------------------------------------------------------------------
-- Player records and medal counting.
-- ---------------------------------------------------------------------------------------------------
local function _count(rec, id)
	rec.medals[id] = (rec.medals[id] or 0) + 1
	mod.panel_dirty = true
end

-- Give a medal: counted for the team panel for anyone, popped on the HUD only for the local player.
local function _award(rec, id, distance)
	local def = CATALOG[id]

	if not def or not rec then
		return
	end

	_count(rec, id)

	if rec.is_local then
		_show_medal(def, distance)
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
		chain_kills = {}, -- kills { t, on } waiting for G3.settle_chains
		chain_downs = {}, -- when this player went down (splits chains)
		streak_count = 0,
		best_streak = 0,
		was_down = false,
		state_ok = false,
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
		corrupted = false, -- Germaphobe: corruption was seen on this player at any time
		perm_seen = false, -- ... and it could be read while up
		tank = 0,
		tank_pend = 0,
		tank_pend_t = -math.huge,
		tank_ok_t = -math.huge,
		tank_bad_t = -math.huge,
		tag_n = 0,
		tag_set = {},
		snipes = {}, -- Special Sniper: ranged kills and melee breaks waiting for their turn, last break, current run
		snipe_breaks = {},
		snipe_break = 0,
		snipe_n = 0,
		enemy_kills = {}, -- enemy type (T.enemy_types) -> kills this mission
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

-- M9: kill times kept sorted (paired kills can arrive out of order). Inserts t, drops times too old to share a window
-- with any later report (newest - window - match_window), and returns true when `size` of them fit inside `window` s.
local function _window_add(list, size, window, t)
	local n = #list
	local i = n + 1

	while i > 1 and list[i - 1] > t do
		list[i] = list[i - 1]
		i = i - 1
	end

	list[i] = t
	n = n + 1

	local cut = list[n] - window - T.match_window
	local drop = 0

	while drop < n and list[drop + 1] < cut do
		drop = drop + 1
	end

	if drop > 0 then
		for j = 1, n - drop do
			list[j] = list[j + drop]
		end

		for j = n - drop + 1, n do
			list[j] = nil
		end

		n = n - drop
	end

	for j = 1, n - size + 1 do
		if list[j + size - 1] - list[j] <= window then
			return true
		end
	end

	return false
end

local function _list_clear(list)
	for j = #list, 1, -1 do
		list[j] = nil
	end
end

-- Every kill report ("died") from this player: total kills (kills_ tiers) and Reaper's Hour / Time Stands Still.
local function _on_raw_kill(rec, profile, atype)
	rec.all_kills = rec.all_kills + 1

	-- v1.2 Cleaver: kills from one melee swing (raw reports, so dense-horde kills are not lost to pairing).
	if atype == MELEE then
		local ok_cl, err_cl = pcall(G3.cleave, rec, profile)

		if not ok_cl then
			_log_error_once("cleaver", err_cl)
		end
	end

	_tier_check(rec, "kills_i", rec.all_kills, T.kill_tiers)

	-- v1.3 Shock Therapy / Frag Out (local player, raw reports so horde kills are not lost to pairing).
	if rec.is_local and profile then
		local ok_rk, err_rk = pcall(G3.raw5, rec, profile)

		if not ok_rk then
			_log_error_once("v1.3 raw kill", err_rk)
		end
	end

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
		local times = (not reaper[r][3] or atype == RANGED) and rec.reap_t[r]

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

-- The live multi-kill chain (the pop-ups) is over.
local function _end_chain(rec)
	rec.chain_count = 0
	rec.last_kill_t = -math.huge
end

-- Multi-kill totals (Nick, Dec 27): every medal a chain passes counts, like Halo. Online a kill can be confirmed late,
-- after a newer one or after we went down, so the totals are counted from the sorted kill times once nothing that
-- belongs to them can still arrive. force = mission end.
G3.settle_chains = function (rec, force)
	local kills, downs = rec.chain_kills, rec.chain_downs

	if #kills == 0 then
		return
	end

	table.sort(kills, function (a, b)
		return a.t < b.t
	end)

	if not force and clock - kills[#kills].t <= T.chain_window + T.match_window + T.match_settle + 0.1 then
		return
	end

	rec.chain_kills = {}

	local n, last = 0, nil

	for i = 1, #kills do
		local t = kills[i].t
		local new_chain = not last or t - last > T.chain_window

		for k = 1, #downs do
			-- A kill at the moment of going down still belongs to the life that ended.
			new_chain = new_chain or last <= downs[k] and downs[k] < t
		end

		n = new_chain and 1 or n + 1
		last = t

		-- Kills 12 to 19 are still the same Purgakill.
		if kills[i].on and (n >= 2 and n <= 11 or n == T.chain_max) then
			_count(rec, _multi_id(n))
		end
	end

	for k = #downs, 1, -1 do
		if downs[k] < last then
			table.remove(downs, k)
		end
	end
end

-- Downed or dead: the chain and streak end, but kill bookkeeping stays so late death messages are not recounted.
local function _reset_counts(rec)
	_end_chain(rec)

	rec.chain_downs[#rec.chain_downs + 1] = clock
	rec.reset_t = clock -- v1.5.7: kills that happened before this moment belong to the life that just ended
	rec.streak_count = 0
	-- Tank / Tag run like streaks: total and tier index start over (the tag "seen" set stays for the mission).
	rec.tank = 0
	rec.tank_pend = 0
	rec.tank_i = 0
	rec.tag_n = 0
	rec.tag_i = 0
end

-- An elite/special kill for the original multi-kill and kill-streak medals (same rules as v0.5.1).
local function _on_counted_kill(rec, t, on)
	-- on: a medal is only counted for a kill made while multi-kill medals are turned on, like the pop-up. Read at the kill
	-- itself: online kills get here a moment later.
	rec.chain_kills[#rec.chain_kills + 1] = { t = t, on = on }

	-- v1.5.7: a kill made before the last down/death but paired after it (online settle delay) must not start the
	-- new life's chain or streak. Mission totals are counted elsewhere and keep it.
	if t <= (rec.reset_t or -math.huge) then
		return
	end

	if t - rec.last_kill_t > T.chain_window then
		_end_chain(rec)
	end

	rec.chain_count = rec.chain_count + 1
	rec.last_kill_t = math.max(rec.last_kill_t, t) -- never rewound by an out-of-order kill
	rec.streak_count = rec.streak_count + 1

	if rec.streak_count > rec.best_streak then
		rec.best_streak = rec.streak_count
	end

	local chain_count = rec.chain_count
	local streak_count = rec.streak_count

	if rec.is_local and mod:get("echo_kills") then
		mod:echo("kill  chain " .. chain_count .. "  streak " .. streak_count)
	end

	if on and rec.is_local and mod:get("show_multikill") ~= false and chain_count >= 2 and chain_count <= T.chain_max then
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

G3.next_seq = function ()
	mission.seq = (mission.seq or 0) + 1

	return mission.seq
end

-- First Strike goes to the earliest elite kill once no older kill report is still waiting (force = mission end).
G3.first_strike = function (force)
	local rec = mission.strike_rec

	if not rec then
		return
	end

	for i = 1, #reports do
		local report = reports[i]

		-- Two reports in one frame have the same time: seq is the order they arrived in.
		if not force and (report.t < mission.strike_t or report.t == mission.strike_t and report.seq < mission.strike_seq) then
			return
		end
	end

	mission.first_strike_done = true
	mission.strike_rec = nil

	if not mission.late_join then
		_award(rec, "first_strike")
	end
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
		-- v1.5.7: only the health left after earlier player damage (boss_sum now tracks every enemy), so overkill on
		-- the last hit is not counted. Damage by bots' DoTs / the environment and healing are not seen: estimate.
		credit = math.min(damage, math.max(max_health - (boss_sum[unit] or 0), 0))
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

	k.one_hit = one_hit

	-- Original medals.
	if elite then
		_on_counted_kill(rec, t, k.multi)
	end

	-- First Strike: the first elite kill of the mission by anyone.
	-- An online kill can still be waiting for its death message, so the earliest report wins, not the first processed.
	if elite and not mission.first_strike_done then
		if not mission.strike_t or t < mission.strike_t or t == mission.strike_t and k.seq < mission.strike_seq then
			mission.strike_t, mission.strike_seq, mission.strike_rec = t, k.seq, rec
		end

		G3.first_strike()
	end

	if elite then
		if k.weakspot then
			_award(rec, "headhunter")
		end

		if k.crit then
			_award(rec, "critical_judgment")
		end

		if one_hit and not k.swap then
			_award(rec, "one_and_done")
		end

		-- A kill paired late is processed after a newer one, so the gap can be negative: its size decides (two kills
		-- within the window in either order), and the newest time is kept. A used pair resets to -huge.
		local dt_gap = t - rec.last_elite_t

		if math.abs(dt_gap) <= T.double_tap_window then
			_award(rec, "double_tap")

			rec.last_elite_t = -math.huge
		elseif dt_gap > 0 then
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

		-- v1.5.7: the kill must come after the revive (an older kill paired late gave a negative gap).
		if t >= rec.revived_t and t - rec.revived_t <= T.brink_window then
			_award(rec, "back_from_brink")
		end
	end

	-- The medals from here to Interdimensional Hero need this exact enemy: not when it may be another player's.
	local sure = not k.swap

	if sure and one_hit and breed_name and T.executioner_breeds[breed_name] then
		_award(rec, "executioner")
	end

	-- Savior / Guardian Angel / Interdimensional Hero: was this enemy holding a teammate?
	local daemonhost = breed_name and T.daemonhost_breeds[breed_name] or false
	local saved, guarded, warp_saved = false, false, false
	local devoted_quick = false

	for _, other in pairs(recs) do
		if sure and other ~= rec and other.dis_unit == unit and other.dis_t and other.dis_t >= t - T.disabler_window then
			local dis_type = other.dis_type

			if other.dis_start and t - other.dis_start <= T.devoted_window then
				devoted_quick = true
			end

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

	-- v1.5 Devoted: the held teammate was freed within devoted_window s of being grabbed.
	if (saved or guarded or warp_saved) and devoted_quick then
		_award(rec, "devoted")
	end

	if guarded then
		_award(rec, "guardian_angel")
	end

	-- Not Today (v1.5): a Mutant killed mid-charge (it moved at charge speed just before dying), holding nobody.
	local charge_t = unit and mutant_charge_t[unit]

	if sure and breed_name and T.disabler_breeds[breed_name] and charge_t and math.abs(t - charge_t) <= T.not_today_window and not saved and not guarded then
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

	if sure and daemonhost and released then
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

	-- v1.2: Gun to a Knife Fight, Up Close and Personal, Pest Control, Show Stopper, Defused (any player).
	local ok4, err4 = pcall(G3.kill4, k, tags, breed_name, released)

	if not ok4 then
		_log_error_once("v1.2 kill", err4)
	end

	-- v1.3: Curb Stomp, Eye for an Eye, Layup, Hazard Pay (local player); clears their per-enemy marks.
	local ok5, err5 = pcall(G3.kill5, k, tags)

	if not ok5 then
		_log_error_once("v1.3 kill", err5)
	end

	-- v1.4: Valiant, Denied, Can Opener, Juiced, Bonk (local player); clears the Can Opener mark (M9: throw marks stay).
	local ok6, err6 = pcall(G3.kill6, k, tags, breed_name)

	if not ok6 then
		_log_error_once("v1.4 kill", err6)
	end

	-- Quick Draw and Disabled Disablers (v1.8.0): every player.
	local ok_or, err_or = pcall(G3.order_kill, k, elite, breed_name)

	if not ok_or then
		_log_error_once("ordered kill", err_or)
	end

	-- Return to Sender: this Pox Burster died from the stagger of this player's push. Now watch for anyone hit.
	if breed_name == T.bomber_breed and k.profile == T.bomber_instakill_profile and push_by[unit] == rec and t - (push_t[unit] or -math.huge) <= T.rts_push_window then
		rts_pending[#rts_pending + 1] = { rec = rec, t = clock, failed = false }
	end

	-- Local-player-only medals from the kill's damage profile and target.
	if rec.is_local then
		local profile = k.profile

		-- Cross Mapped (v1.5): a grenade / blitz kill at cross_mapped_distance m or more from the thrower (one per
		-- throw: kills within cross_mapped_group s of the last award are the same throw).
		if profile and k.dist and k.dist >= T.cross_mapped_distance and (T.grenade_profiles[profile] or T.blitz_profiles[profile] or T.cross_mapped_extra[profile]) then
			if t - (rec.cross_t or -math.huge) > T.cross_mapped_group and not (profile == T.cross_fire_profile and G3.cross_fire(t)) then
				rec.cross_t = t

				_award(rec, "cross_mapped", k.dist)
			end
		end

		-- Grenadier and the fire part of Frag Out (v1.8.0).
		if profile then
			local ok_bl, err_bl = pcall(G3.blitz_kill, k, tags)

			if not ok_bl then
				_log_error_once("grenadier kill", err_bl)
			end
		end

		-- Frag Out (v1.5 universal): frag_count kills from one Psyker blitz use, grouped from the first kill.
		if profile and T.blitz_profiles[profile] then
			if t - (rec.bz_t or -math.huge) > T.frag_window + T.frag_lag then
				rec.bz_t = t
				rec.bz_n = 0
				rec.bz_done = false
			end

			rec.bz_n = rec.bz_n + 1

			if rec.bz_n >= T.frag_count and not rec.bz_done then
				rec.bz_done = true

				_award(rec, "frag_out")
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

	-- Streak-style medals (any enemy). v1.5.7: a kill made before the last health loss / new unit does not count.
	local untouch_ok = t >= (rec.untouch_t or -math.huge)

	if untouch_ok then
		rec.untouch = rec.untouch + 1
	end

	local untouchable = T.untouchable

	for i = 1, #untouchable do
		if untouch_ok and rec.untouch == untouchable[i][1] then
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
		_award(rec, "longshot", k.dist)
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

	-- Revved Up (v1.5 universal): melee kills with any melee weapon.
	if k.atype == MELEE then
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
	gone_t[unit] = nil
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

local function _fill_kill(report, death, ambig)
	K.ambig = ambig and true or false -- M9: another death or report could have made this pairing (v1.4 medals skip it)
	K.seq = report.seq
	K.multi = report.multi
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
	K.hp = death.hp

	if report.hx then
		K.dist = _distance(report.ax, report.ay, report.az, report.hx, report.hy, report.hz)
	else
		K.dist = _distance(report.ax, report.ay, report.az, death.ux, death.uy, death.uz)
	end
end

-- True when this pairing may be another player's enemy: another player's waiting report also fits the chosen death,
-- and this report fits more than one death (same breed too: which of the two was hit before matters). The other
-- player's report is marked too, because it gets what is left. Used by the older medals that need one exact enemy
-- (One and Done, Executioner, saves, Not Today, Banisher). The scoreboard's kill types and the general elite medals
-- still use the best guess, so the team total stays right. The enemy medals do not use pairings (ledger below).
G3.rival_swap = function (report, chosen)
	local swap = report.swap == true
	local several = swap

	for j = 1, #deaths do
		local death = deaths[j]

		if not several and death ~= chosen and report.profile and death.profile == report.profile and math.abs(death.t - report.t) <= T.match_window and _direction_ok(death, report) then
			several = true
		end
	end

	if several then
		for r = 1, #reports do
			local other = reports[r]

			if other ~= report and other.rec ~= report.rec and other.profile == chosen.profile and math.abs(chosen.t - other.t) <= T.match_window and _direction_ok(chosen, other) then
				other.swap = true
				swap = true
			end
		end
	end

	return swap
end

-- True when another player's waiting report also fits the chosen death, even when it is the only death around: the enemy
-- may be theirs (v1.8.0, Grenadier only). The doubt goes on to whatever is left over, like the amb mark.
G3.rival_claim = function (report, chosen)
	local rival = report.rival == true or chosen.rival == true

	for r = 1, #reports do
		local other = reports[r]

		if not rival and other ~= report and other.rec ~= report.rec and other.profile == chosen.profile and math.abs(chosen.t - other.t) <= T.match_window and _direction_ok(chosen, other) then
			rival = true
		end
	end

	if rival then
		for r = 1, #reports do
			local other = reports[r]

			if other ~= report and other.profile == chosen.profile and math.abs(chosen.t - other.t) <= T.match_window and _direction_ok(chosen, other) then
				other.rival = true
			end
		end

		for j = 1, #deaths do
			local death = deaths[j]

			if death ~= chosen and death.profile == report.profile and math.abs(death.t - report.t) <= T.match_window and _direction_ok(death, report) then
				death.rival = true
			end
		end
	end

	return rival
end

-- ---------------------------------------------------------------------------------------------------
-- Enemy medal ledger (online). The game sends "this player killed something" and "this enemy died" as two messages
-- with no shared id (minion_death.lua:25-35, attack_report_manager.lua:211-241), so these counts never guess a pair.
-- Every death and every no-unit kill report is kept until no message that could still change the answer can arrive
-- (match_window), then:
--   1. every report that fits the death is from one player: that player killed it.
--   2. several players fit, but the whole linked group is one enemy type with as many reports as deaths: each
--      report counts one of that type (who got which does not matter).
--   3. anything else is not counted.
-- Reports that carry the unit (host / solo, animated deaths) are exact and counted at once by G3.enemy_direct.
-- ---------------------------------------------------------------------------------------------------
do
	local function ledger()
		local led = s3.enemy

		if not led then
			led = { deaths = {}, reports = {}, done = {} }
			s3.enemy = led
		end

		return led
	end

	-- Could this report be this death? Unknown data (no direction, no position) always counts as "yes".
	local function fits(death, report)
		if death.profile ~= report.profile or math.abs(death.t - report.t) > T.match_window then
			return false
		end

		local no_direction = (death.x == 0 and death.y == 0 and death.z == 0) or (report.x == 0 and report.y == 0 and report.z == 0)

		if not no_direction and death.x * report.x + death.y * report.y + death.z * report.z < T.min_direction_dot then
			return false
		end

		if report.atype == MELEE or report.atype == RANGED then
			local dist = _distance(report.hx, report.hy, report.hz, death.ux, death.uy, death.uz)

			if dist and dist > T.enemy_reach then
				return false
			end
		end

		return true
	end

	-- Special Sniper. Each elite / special kill of a player is an event on the order their kill reports arrived in
	-- (seq): lo..hi = the first and last report it can be (the same when the exact report is known).
	-- melee = it breaks the run (also when it only may be this player's).
	local function snipe(rec, lo, hi, atype)
		if not rec or not lo or atype ~= RANGED and atype ~= MELEE then
			return
		end

		local list = atype == MELEE and rec.snipe_breaks or rec.snipes

		list[#list + 1] = { lo = lo, hi = hi }
	end

	-- The first and last of this player's reports that fit a death.
	local function span(led, death, rec, atype)
		local lo, hi

		for r = 1, #led.reports do
			local report = led.reports[r]

			if report.rec == rec and report.atype == atype and fits(death, report) then
				lo = lo and math.min(lo, report.seq) or report.seq
				hi = hi and math.max(hi, report.seq) or report.seq
			end
		end

		return lo, hi
	end

	-- The oldest report of this player that can still turn into an event: any type, and melee only.
	local function open_reports(led, rec)
		local any, melee = math.huge, math.huge

		for r = 1, #led.reports do
			local report = led.reports[r]

			if report.rec == rec and (report.atype == MELEE or report.atype == RANGED) and report.seq < (report.atype == MELEE and melee or any) then
				local open = clock - report.t <= T.match_window

				for i = 1, #led.deaths do
					if open then
						break
					end

					local death = led.deaths[i]

					open = not death.decided and death.what and fits(death, report) and true or false
				end

				if open then
					any = math.min(any, report.seq)

					if report.atype == MELEE then
						melee = report.seq
					end
				end
			end
		end

		return any, melee
	end

	-- A ranged kill counts once no melee kill can turn up before it. A break waits until every older kill is known,
	-- so a run finished before it is not lost. A ranged kill that may be on either side of a break is dropped.
	-- last = mission end: nothing more can come, only what is certain now counts.
	local function snipe_run(led, rec, last)
		local kills, breaks = rec.snipes, rec.snipe_breaks

		if not kills[1] and not breaks[1] then
			return
		end

		local any, melee = open_reports(led, rec)

		while true do
			local first

			for i = 1, #breaks do
				if not first or breaks[i].lo < breaks[first].lo then
					first = i
				end
			end

			local limit = math.min(melee, first and breaks[first].lo or math.huge)

			for i = #kills, 1, -1 do
				local kill = kills[i]

				if kill.lo <= rec.snipe_break then
					table.remove(kills, i)
				elseif kill.hi < limit then
					table.remove(kills, i)

					rec.snipe_n = rec.snipe_n + 1

					if rec.snipe_n >= T.snipe_count then
						rec.snipe_n = 0

						_award(rec, "special_sniper")
					end
				end
			end

			if not first or breaks[first].hi >= (last and melee or any) then
				return
			end

			rec.snipe_break = math.max(rec.snipe_break, breaks[first].hi)
			rec.snipe_n = 0

			table.remove(breaks, first)
		end
	end

	local function count(rec, kind)
		if not rec or not kind then
			return
		end

		local kills = rec.enemy_kills
		local n = (kills[kind] or 0) + 1

		kills[kind] = n

		for tier = 1, #T.enemy_tiers do
			if n == T.enemy_tiers[tier] then
				_award(rec, "enemy_" .. kind .. "_" .. tier)
			end
		end
	end

	G3.is_special = function (breed)
		local tags = breed and breed.tags

		return tags and (tags.elite or tags.special) and not tags.monster and true or false
	end

	-- Blue 42: Reaper unit -> { on, stop } from its gun effect.
	local reapers = setmetatable({}, { __mode = "k" })

	G3.reaper_gun = function (template_data, on)
		local unit = template_data and template_data.unit

		if unit then
			reapers[unit] = { on = on, stop = clock }
		end
	end

	G3.reaper_firing = function (unit, breed_name)
		local gun = breed_name == T.blue_breed and reapers[unit]

		return gun and (gun.on or clock - gun.stop <= T.blue_grace) or false
	end

	-- rec = false: a kill report whose player is not known (it still blocks a claim by someone else).
	G3.enemy_report = function (rec, profile, x, y, z, atype, hx, hy, hz)
		local list = ledger().reports

		list[#list + 1] = { rec = rec, profile = profile, x = x, y = y, z = z, atype = atype, hx = hx, hy = hy, hz = hz, t = clock, seq = G3.next_seq() }
	end

	G3.enemy_death = function (death)
		local led = ledger()

		if led.done[death.unit] then
			return
		end

		local name = death.breed and death.breed.name
		local kind = T.enemy_types[name] or false

		led.done[death.unit] = clock
		led.deaths[#led.deaths + 1] = {
			-- what: false = not an elite or special (kept as evidence only).
			unit = death.unit, kind = kind, what = kind or G3.is_special(death.breed) and name or false, profile = death.profile, t = death.t,
			firing = G3.reaper_firing(death.unit, name), ow = G3.ow_close(death.unit),
			x = death.x, y = death.y, z = death.z, ux = death.ux, uy = death.uy, uz = death.uz,
		}
	end

	-- The report names the enemy: exact. Takes its death out of the ledger, unless that death was decided already.
	-- rec = false: killed by nobody we know.
	G3.enemy_direct = function (rec, unit, breed, atype)
		local led = ledger()
		local firing = G3.reaper_firing(unit, breed.name)
		local ow = G3.ow_close(unit)
		local kill_t = clock

		if led.done[unit] then
			local found = false

			for i = #led.deaths, 1, -1 do
				local death = led.deaths[i]

				if death.unit == unit and not death.decided then
					firing = firing or death.firing
					ow = ow or death.ow
					kill_t = death.t -- the death was seen first: this report is late
					found = true

					table.remove(led.deaths, i)
				end
			end

			if not found then
				return
			end
		end

		led.done[unit] = clock

		if not rec then
			return
		end

		count(rec, T.enemy_types[breed.name])

		if G3.is_special(breed) then
			local seq = G3.next_seq()

			snipe(rec, seq, seq, atype)
		end

		if firing and atype == MELEE then
			_award(rec, "blue_42")
		end

		if atype == RANGED then
			G3.ow_award(rec, ow, kill_t, breed.name)
		end
	end

	-- Rule 1. More deaths than reports among the ones only this player's reports fit means a report is missing:
	-- then it only counts when they are all the same type, and never more than there are reports.
	-- Returns nil = ask again: a death so new that its own report may still be on the way makes the difference.
	-- Second result: this very enemy is certainly this player's, not only one of its type (Overwatch needs that).
	local function single(led, death, fit)
		local deaths_n, counted, same, young = 0, 0, true, false

		for i = 1, #led.deaths do
			local other = led.deaths[i]

			do
				local any, inside = false, true

				for r = 1, #led.reports do
					local report = led.reports[r]

					if fits(other, report) then
						any = true

						if not fit[report] then
							inside = false

							break
						end
					end
				end

				if any and inside then
					deaths_n = deaths_n + 1
					counted = counted + (other.by and 1 or 0)
					same = same and other.what == death.what
					young = young or clock - other.t < T.match_settle
				end
			end
		end

		if deaths_n <= fit.n then
			return true, true
		end

		if same and counted < fit.n then
			return true, false
		end

		if young then
			return nil
		end

		return false
	end

	-- A kill that cannot be given to anyone breaks Special Sniper for everyone whose melee report fits it.
	local function maybe_melee(led, death)
		local told = {}

		for r = 1, #led.reports do
			local report = led.reports[r]

			if report.rec and not told[report.rec] and report.atype == MELEE and fits(death, report) then
				told[report.rec] = true

				local lo, hi = span(led, death, report.rec, MELEE)

				snipe(report.rec, lo, hi, MELEE)
			end
		end
	end

	-- Rule 2. Returns true when decided (counted or given up), false = wait for the group to close.
	local function group(led, death)
		local in_deaths, in_reports = { [death] = true }, {}
		local queue, reports_n, newest = { death }, 0, death.t
		local at = 1

		while queue[at] do
			local one = queue[at]

			at = at + 1

			for r = 1, #led.reports do
				local report = led.reports[r]

				if not in_reports[report] and fits(one, report) then
					in_reports[report] = true
					reports_n = reports_n + 1
					newest = math.max(newest, report.t)

					for i = 1, #led.deaths do
						local other = led.deaths[i]

						if not in_deaths[other] and fits(other, report) then
							if other.what ~= death.what then
								maybe_melee(led, death)

								return true
							end

							in_deaths[other] = true
							queue[#queue + 1] = other
							newest = math.max(newest, other.t)
						end
					end
				end
			end
		end

		if clock - newest <= T.match_window then
			if clock - death.t <= T.enemy_max_wait then
				return false
			end

			maybe_melee(led, death)

			return true
		end

		if reports_n == #queue then
			local owed, by_rec = {}, {}

			for report in pairs(in_reports) do
				local rec = report.rec

				owed[rec] = (owed[rec] or 0) + 1

				if rec then
					by_rec[rec] = by_rec[rec] or {}

					table.insert(by_rec[rec], report)
				end
			end

			-- Deaths of this group already counted by rule 1 are part of that player's share.
			for i = 1, #queue do
				local by = queue[i].by

				if by then
					owed[by] = (owed[by] or 0) - 1
				end
			end

			for rec, n in pairs(owed) do
				for _ = 1, n do
					count(rec, death.kind)
				end
			end

			-- Special Sniper. Every report of the group is one kill, so its place in the order is known, unless rule 1
			-- already counted some of this player's. Then it is not known which reports those were: only the ranged
			-- kills left when all of them were ranged are certain, and any melee report breaks the run.
			for rec, all in pairs(by_rec) do
				local before = 0

				for i = 1, #queue do
					before = before + (queue[i].by == rec and 1 or 0)
				end

				if before == 0 then
					for i = 1, #all do
						snipe(rec, all[i].seq, all[i].seq, all[i].atype)
					end
				else
					local ranged_n, lo, hi = 0, math.huge, 0
					local melee_lo, melee_hi

					for i = 1, #all do
						local seq = all[i].seq

						if all[i].atype == RANGED then
							ranged_n = ranged_n + 1
							lo, hi = math.min(lo, seq), math.max(hi, seq)
						elseif all[i].atype == MELEE then
							melee_lo = math.min(melee_lo or seq, seq)
							melee_hi = math.max(melee_hi or seq, seq)
						end
					end

					for _ = 1, ranged_n - before do
						snipe(rec, lo, hi, RANGED)
					end

					snipe(rec, melee_lo, melee_hi, MELEE)
				end
			end
		else
			maybe_melee(led, death)
		end

		for i = 1, #queue do
			queue[i].decided = true
		end

		return true
	end

	-- last = mission end.
	G3.enemy_update = function (last)
		local led = s3.enemy

		if not led then
			return
		end

		for i = 1, #led.deaths do
			local death = led.deaths[i]

			if not death.decided and not death.what then
				death.decided = true -- not a special or elite: only kept as evidence
			elseif not death.decided and clock - death.t > T.match_window and clock >= (death.next_t or 0) then
				local fit = { n = 0 }
				local owner, shared = nil, false
				local melee_n, ranged_n = 0, 0
				local kill_t -- the kill report closest to this death

				for r = 1, #led.reports do
					local report = led.reports[r]

					if fits(death, report) then
						fit[report] = true
						fit.n = fit.n + 1
						melee_n = melee_n + (report.atype == MELEE and 1 or 0)
						ranged_n = ranged_n + (report.atype == RANGED and 1 or 0)

						if not kill_t or math.abs(report.t - death.t) < math.abs(kill_t - death.t) then
							kill_t = report.t
						end

						if owner == nil then
							owner = report.rec
						elseif owner ~= report.rec then
							shared = true
						end
					end
				end

				if shared then
					if group(led, death) then
						death.decided = true
					else
						death.next_t = clock + 0.25
					end
				else
					local mine, exact

					if owner then
						mine, exact = single(led, death, fit)
					end

					if owner and mine == nil then
						death.next_t = clock + 0.1
					else
						death.decided = true

						if mine then
							death.by = owner

							count(owner, death.kind)

							-- The attack type can be missing (attack.lua:151-153): only "all of them" proves one. Special
							-- Sniper breaks on a possible melee kill, and needs a certain ranged one.
							local atype = melee_n > 0 and MELEE or ranged_n == fit.n and RANGED or nil
							local lo, hi = span(led, death, owner, atype)

							snipe(owner, lo, hi, atype)

							if death.firing and melee_n == fit.n then
								_award(owner, "blue_42")
							end

							if exact and ranged_n == fit.n then
								G3.ow_award(owner, death.ow, math.min(kill_t, death.t), death.what)
							end
						elseif owner then
							maybe_melee(led, death)
						end
					end
				end
			end
		end

		for _, rec in pairs(recs) do
			snipe_run(led, rec, last)
		end

		-- Evidence is kept until nothing that is still undecided can need it (max wait plus a link either way).
		local keep = T.enemy_max_wait + 2 * T.match_window + 1

		if clock < (led.prune_t or 0) then
			return
		end

		led.prune_t = clock + 1

		for i = #led.deaths, 1, -1 do
			if clock - led.deaths[i].t > keep then
				table.remove(led.deaths, i)
			end
		end

		for r = #led.reports, 1, -1 do
			if clock - led.reports[r].t > keep then
				table.remove(led.reports, r)
			end
		end

		for unit, at in pairs(led.done) do
			if clock - at > T.credit_lifetime then
				led.done[unit] = nil
			end
		end
	end
end

-- Pair each no-unit kill report with the best matching death; both lists are pruned by age.
local function _match(force)
	local t = clock
	-- v1.5.7: oldest report first (reports are appended in time order), so kills that settle in the same frame are
	-- awarded in the order they happened (First Strike, Double Tap, chains). i only advances when nothing was removed.
	local i = 1

	while i <= #reports do
		local report = reports[i]
		local removed = false
		local best_index, best_score = nil, -math.huge
		local candidates = 0
		-- M21: pair only after match_settle (force = mission end, pair what is there).
		local settled = force or t - report.t >= T.match_settle

		for j = 1, #deaths do
			local death = deaths[j]

			if settled and report.profile and death.profile == report.profile and math.abs(death.t - report.t) <= T.match_window then
				local ok, dot = _direction_ok(death, report)

				if ok then
					candidates = candidates + 1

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
			-- M9: ambiguous when another death also fitted this report, or another waiting report also fits this death.
			-- M10: or when either side was left over from an earlier ambiguous pairing (amb mark).
			local chosen = deaths[best_index]
			local ambig = candidates > 1 or report.amb == true or chosen.amb == true

			if not ambig then
				for r = 1, #reports do
					local other = reports[r]

					if r ~= i and other.profile == chosen.profile and math.abs(chosen.t - other.t) <= T.match_window and _direction_ok(chosen, other) then
						ambig = true

						break
					end
				end
			end

			-- M10: carry the doubt to the rest of the group, so the next pair formed from it is ambiguous too.
			if ambig then
				for j = 1, #deaths do
					local other = deaths[j]

					if j ~= best_index and report.profile and other.profile == report.profile and math.abs(other.t - report.t) <= T.match_window and _direction_ok(other, report) then
						other.amb = true
					end
				end

				for r = 1, #reports do
					local other = reports[r]

					if r ~= i and other.profile == chosen.profile and math.abs(chosen.t - other.t) <= T.match_window and _direction_ok(chosen, other) then
						other.amb = true
					end
				end
			end

			local swap = G3.rival_swap(report, chosen)
			local rival = G3.rival_claim(report, chosen)
			local death = table.remove(deaths, best_index)

			table.remove(reports, i)

			removed = true

			if report.rec.is_local and mod:get("echo_kills") then
				mod:echo("online kill matched, gap " .. math.floor(math.abs(death.t - report.t) * 1000) .. " ms")
			end

			if not credited[death.unit] then
				credited[death.unit] = t

				_fill_kill(report, death, ambig)

				K.swap = swap
				K.rival = rival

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

			removed = true
		end

		if not removed then
			i = i + 1
		end
	end

	-- M22: kept through match_window + match_settle (+ a frame margin), so a report that arrived near the end of
	-- the window can still settle against it.
	for j = #deaths, 1, -1 do
		if t - deaths[j].t > T.match_window + T.match_settle + 0.1 then
			_release(table.remove(deaths, j))
		end
	end
end

-- A hit on a player: fails pending Return to Sender checks, and marks a ritual Daemonhost as released.
local function _on_player_hit(damage_profile, attacking_unit, attack_result, attacked_unit, damage, attack_type)
	if attack_result == DODGED then
		-- Show Stopper: a dodged Rager swing still counts as an attack (attack_report_manager.lua:147-157).
		if attacking_unit and s3.rg and not unit_to_rec[attacking_unit] then
			local breed = _breed(attacking_unit)

			if breed and T.show_stopper_breeds[breed.name] then
				s3.rg[attacking_unit] = clock
			end
		end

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

		-- v1.4 Valiant (M9): a hit report that cost the local player health or toughness ends the streak at once.
		if victim.is_local and ((damage or 0) > 0 or T.valiant_loss_results[attack_result]) then
			G3.valiant_loss()
		end

		-- v1.5 Safety's On: a minion's ranged hit on this player.
		if attack_type == RANGED and attacking_unit and not unit_to_rec[attacking_unit] then
			local aim = s3.aim[attacking_unit]

			if aim then
				aim.target, aim.t = attacked_unit, clock
			else
				s3.aim[attacking_unit] = { target = attacked_unit, t = clock }
			end

			G3.ow_shot(attacking_unit, attacked_unit)
		end

		-- v1.3 Eye for an Eye: a minion's ranged hit landed on the local player.
		if victim.is_local and attack_type == RANGED and attacking_unit and not unit_to_rec[attacking_unit] and T.eye_results[attack_result] and _is_minion(_breed(attacking_unit)) then
			s3.eye[attacking_unit] = clock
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

		-- Show Stopper: a Rager whose attack reached a player has attacked (backup for the sound check).
		if breed and T.show_stopper_breeds[breed.name] and s3.rg then
			s3.rg[attacking_unit] = clock
		end
	end
end

local function _on_attack_result(damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, hit_weakspot, damage, attack_result, attack_type, is_critical_strike)
	if not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	if attacked_unit and unit_to_rec[attacked_unit] then
		_on_player_hit(damage_profile, attacking_unit, attack_result, attacked_unit, damage, attack_type)

		return
	end

	-- v1.4 Beacon (M9): who hit a hazard prop, from any attacker (Lights Out missions only).
	if attacked_unit and G3.barrel_hook and not s3.barrel_off and G3.dark() then
		local ok_b, err_b = pcall(G3.barrel_hit, attacked_unit, attacking_unit)

		if not ok_b then
			s3.barrel_off = true
			s3.bp = {} -- M10: drop barrels waiting to be decided

			_log_error_once("beacon barrel", err_b)
		end
	end

	-- Bonk: damage from anyone.
	if attacked_unit and attack_result ~= DIED and type(damage) == "number" and damage > 0 then
		local health = G3.hp[attacked_unit]

		-- The live record can be gone while the death still waits to be paired.
		for j = 1, health and 0 or #deaths do
			if deaths[j].unit == attacked_unit then
				health = deaths[j].hp
			end
		end

		if health then
			G3.hp_hit(health, damage)
		end
	end

	local rec = attacking_unit and _rec_for_unit(attacking_unit)

	-- Enemy medals: every kill report without a unit is evidence, also when its player is unknown (left, respawned).
	if attack_result == DIED and not attacked_unit then
		local x, y, z = _direction(attack_direction)
		local hx, hy, hz = _xyz(hit_world_position)

		G3.enemy_report(rec or false, damage_profile and damage_profile.name, x, y, z, attack_type, hx, hy, hz)
	end

	if not rec then
		-- The report names the enemy but not a player we know: it is nobody's kill. Take its death out, so another
		-- player's report cannot pair with it (the death message can come before or after this).
		local breed = attack_result == DIED and attacked_unit and _breed(attacked_unit)

		if breed and _is_minion(breed) then
			G3.enemy_direct(false, attacked_unit, breed, attack_type)

			if not credited[attacked_unit] then
				credited[attacked_unit] = clock

				for j = #deaths, 1, -1 do
					if deaths[j].unit == attacked_unit then
						_release(table.remove(deaths, j))
					end
				end
			end
		end

		return
	end

	-- v1.5 Bubble Burster: last player report per living Captain (absorbed and zero-damage hits too).
	local bb_breed = attacked_unit and attack_result ~= "died" and _breed(attacked_unit)

	if bb_breed and T.captain_breeds[bb_breed.name] then
		s3.lh_rec[attacked_unit] = rec
		s3.lh_t[attacked_unit] = clock

		local wait = s3.bb_wait[attacked_unit]

		if wait then
			s3.bb_wait[attacked_unit] = nil

			if clock - wait <= T.bubble_window then
				_award(rec, "bubble_burster")
			end
		end
	end

	-- v1.1: Ledge Clear hit times and Bulldozer groups (local player's reports only).
	if rec.is_local then
		local ok3, err3 = pcall(G3.report, rec, attacked_unit, damage_profile, attack_type, attack_result)

		if not ok3 then
			_log_error_once("v1.1 report", err3)
		end
	end

	damage = damage or 0

	if attack_result == DIED then
		-- Raw kill count, online report without a unit (cannot be filtered to enemies; counted once here).
		if not attacked_unit then
			local raw_ok, raw_err = pcall(_on_raw_kill, rec, damage_profile and damage_profile.name, attack_type)

			if not raw_ok then
				_log_error_once("raw kill", raw_err)
			end
		end

		local x, y, z = _direction(attack_direction)
		local ax, ay, az = _unit_xyz(attacking_unit)
		local hx, hy, hz = _xyz(hit_world_position)

		if attacked_unit then
			-- The report carries the unit (host/solo, or an online death that plays an animation).
			local breed = _breed(attacked_unit)

			if _is_minion(breed) then
				local ok_e, err_e = pcall(G3.enemy_direct, rec, attacked_unit, breed, attack_type)

				if not ok_e then
					_log_error_once("enemy kill", err_e)
				end
			end

			if credited[attacked_unit] then
				return
			end

			if not _is_minion(breed) then
				return
			end

			credited[attacked_unit] = clock

			-- Raw kill count: a real enemy, counted once.
			local raw_ok, raw_err = pcall(_on_raw_kill, rec, damage_profile and damage_profile.name, attack_type)

			if not raw_ok then
				_log_error_once("raw kill", raw_err)
			end

			K.hp = nil

			-- Drop this unit's own death message so a later report cannot pair with it and be lost.
			for j = #deaths, 1, -1 do
				if deaths[j].unit == attacked_unit then
					K.hp = deaths[j].hp

					_release(table.remove(deaths, j))
				end
			end

			K.hp = K.hp or G3.hp_dead(attacked_unit)

			K.ambig = false
			K.swap = false
			K.rival = false
			K.seq = G3.next_seq()
			K.multi = mod:get("show_multikill") ~= false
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
		report.swap = false
		report.rival = false
		report.seq = G3.next_seq()
		report.multi = mod:get("show_multikill") ~= false
		report.amb = false -- M10: pooled tables are reused, so the mark is reset here
		reports[#reports + 1] = report

		_match()

		return
	end

	-- A hit on a living enemy.
	if not attacked_unit then
		return
	end

	local is_push = attack_type == PUSH
	-- v1.3 Layup: a teammate's push / shout / explosion (zero-damage reports too).
	local layup_mark = not rec.is_local and (is_push or attack_type == SHOUT or attack_type == EXPLOSION) and not T.layup_reject[attack_result]

	if damage <= 0 and not is_push and not layup_mark then
		return
	end

	local breed = _breed(attacked_unit)
	if not _is_minion(breed) then
		return
	end

	local tags = breed.tags

	if layup_mark then
		s3.lu[attacked_unit] = clock
	end

	-- v1.5 Cow Tipper: a player hit or push during a Crusher's wind-up.
	local cow = s3.cow[attacked_unit]

	if cow and not cow.swung and clock - cow.t <= T.cow_hit_window and (is_push or damage > 0) then
		cow.rec = rec
	end

	if is_push and breed.name == T.bomber_breed then
		push_by[attacked_unit] = rec
		push_t[attacked_unit] = clock
	end

	if damage <= 0 then
		return
	end

	if rec.is_local and damage >= T.bonk_damage then
		local ok_bo, err_bo = pcall(G3.bonk_hit, rec, attacked_unit, breed, damage, attack_type, attack_result, damage_profile and damage_profile.name)

		if not ok_bo then
			_log_error_once("bonk hit", err_bo)
		end
	end

	local first_by = first_hit_by[attacked_unit]

	if first_by == nil then
		first_hit_by[attacked_unit] = attacking_unit
		first_hit_t[attacked_unit] = clock
	elseif first_by ~= attacking_unit then
		first_hit_by[attacked_unit] = false
	end

	rec.damage = rec.damage + damage
	boss_sum[attacked_unit] = (boss_sum[attacked_unit] or 0) + damage -- every enemy (v1.5.7), cleared on death / sweep

	if not _is_boss_tags(tags) then
		rec.gen_damage = rec.gen_damage + damage

		_tier_check(rec, "dmg_i", rec.gen_damage, T.damage_tiers)
	end

	if _is_boss_tags(tags) then
		if boss_max[attacked_unit] == nil then
			boss_max[attacked_unit] = _safe_max_health(attacked_unit) or false
		end

		if breed.name ~= T.mutator_daemonhost or dh_released[attacked_unit] then
			rec.boss_damage = rec.boss_damage + damage

			_tier_check(rec, "titan_i", rec.boss_damage, T.titan)
		end
	end

	-- v1.3 Curb Stomp: damage per player on elites / specials / monsters (raw tags).
	if tags and (tags.elite or tags.special or tags.monster) then
		local ok_cs, err_cs = pcall(G3.curb_hit, rec, attacked_unit, damage)

		if not ok_cs then
			_log_error_once("curb stomp", err_cs)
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
	death.hp = G3.hp_dead(unit) -- Bonk: this very spawn

	death.ux, death.uy, death.uz = _unit_xyz(unit)
	death.amb = false -- M10: pooled tables are reused, so the mark is reset here
	death.rival = false

	deaths[#deaths + 1] = death

	G3.enemy_death(death)
	_match()
end

mod:hook_safe(CLASS.AttackReportManager, "add_attack_result", function (self, damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, hit_weakspot, damage, attack_result, attack_type, damage_efficiency, is_critical_strike)
	local ok, err = pcall(_on_attack_result, damage_profile, attacked_unit, attacking_unit, attack_direction, hit_world_position, hit_weakspot, damage, attack_result, attack_type, is_critical_strike)

	if not ok then
		_log_error_once("kill report", err)
	end
end)

mod:hook_safe(CLASS.MinionDeathManager, "set_dead", function (self, unit, attack_direction, hit_zone_name, damage_profile_name)
	-- v1.5 Demoted / Not Enough Sport: team medals need no killer, so every death message counts (host and clients).
	local ok_b, err_b = pcall(G3.boss_dead, unit)

	if not ok_b then
		_log_error_once("boss death", err_b)
	end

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

	local helper, helper_on

	for _, other in pairs(recs) do
		if other ~= victim and other.int_tpl == kind and other.int_t and clock - other.int_t <= T.assist_window then
			-- v1.5.7: a helper whose interaction target is this victim wins over a more recent helper on someone else.
			-- A helper known to be on a different target is skipped; unknown targets fall back to most recent.
			local target = other.int_target
			local on_victim = victim.unit ~= nil and target ~= nil and target == victim.unit
			local elsewhere = victim.unit ~= nil and target ~= nil and target ~= victim.unit

			if not elsewhere and (not helper or (on_victim and not helper_on) or (on_victim == helper_on and other.int_t > helper.int_t)) then
				helper, helper_on = other, on_victim
			end
		end
	end

	if not helper then
		return
	end

	-- v1.5 Devoted: this one unbroken interaction began within devoted_window s of the teammate going down / being
	-- netted / starting to hang (victim.state_t is still the time the disabled state began).
	local start = helper.int_start_tpl == kind and helper.int_start or nil

	if not start and helper.int_last_tpl == kind and helper.int_end_t and clock - helper.int_end_t <= T.assist_window then
		start = helper.int_last_start
	end

	helper.int_last_start = nil
	helper.int_last_tpl = nil

	if start and victim.state_t and start >= victim.state_t and start - victim.state_t <= T.devoted_window then
		_award(helper, "devoted")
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

	-- v1.4 Valiant (M9): a new local unit (respawn, swap) starts the streak over.
	if rec.is_local and s3.vk then
		G3.valiant_loss()
	end

	rec.unit = unit
	rec.c_inter = nil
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
	rec.state_ok = false
	rec.untouch = 0 -- M10: Untouchable starts over on a new unit (respawn, swap)
	rec.untouch_t = clock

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

		-- v1.5.7: "interaction" holds target_unit. Not synced for husks (other players on a client): nil there.
		local ok_inter, inter = pcall(unit_data_extension.read_component, unit_data_extension, "interaction")

		rec.c_inter = ok_inter and inter or nil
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
	rec.state_ok = false -- Germaphobe: true only after a complete reading of a known state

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
		-- v1.5 Devoted: when this player entered the current state (knocked down, netted, ledge hanging...).
		rec.state_t = clock
	end

	local down = PlayerUnitStatus.is_knocked_down(character_state) or PlayerUnitStatus.is_dead(character_state) or PlayerUnitStatus.is_hogtied(character_state)

	if down and not rec.was_down then
		_reset_counts(rec)

		mission.any_down = true
	end

	rec.was_down = down and true or false
	rec.state_ok = type(state) == "string" and state ~= ""

	-- v1.3 By the Book: time since the local player was last knocked down / killed.
	if rec.is_local then
		local ok_bk, err_bk = pcall(G3.book, rec, down)

		if not ok_bk then
			_log_error_once("by the book", err_bk)
		end
	end

	-- Snapshot of who is holding this player (the server clears it when the enemy dies).
	local disabled = rec.c_dis

	-- v1.5 Devoted: released, so a later grab (even by the same enemy) starts a new timer; dis_start stays for kill matching.
	if not (disabled and disabled.is_disabled) then
		rec.dis_cur = nil
	end

	if disabled and disabled.is_disabled then
		local disabling_unit = disabled.disabling_unit

		if disabling_unit then
			local disabling_type = disabled.disabling_type

			-- v1.5 Devoted: when this enemy started holding the player.
			if rec.dis_cur ~= disabling_unit then
				rec.dis_cur = disabling_unit
				rec.dis_start = clock
			end

			rec.dis_unit = disabling_unit
			rec.dis_type = disabling_type
			rec.dis_t = clock
			rec.ow_hold = G3.ow_units[disabling_unit] -- Overwatch: this very spawn, not only its unit handle
			has_disabled[disabling_unit] = clock

			if disabling_type == "netted" and #s3.mm > 0 then
				G3.net_caught(rec, disabling_unit)
			end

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

			-- Target of the interaction (host, or own unit). Unknown (nil) for other players on a client.
			local inter = rec.c_inter
			local ok_t, target = false, nil

			if inter then
				ok_t, target = pcall(function ()
					return inter.target_unit
				end)
			end

			rec.int_target = ok_t and target or nil
		end

		-- v1.5 Devoted: when the current interaction started. Letting go (template back to "none") and starting
		-- again gives a new start time, so only one unbroken interaction counts.
		if template ~= rec.int_cur then
			if rec.int_start then
				rec.int_last_start = rec.int_start
				rec.int_last_tpl = rec.int_start_tpl
				rec.int_end_t = clock
			end

			rec.int_cur = template
			rec.int_start = (template and template ~= "none") and clock or nil
			rec.int_start_tpl = rec.int_start and template or nil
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

-- Health damage only (toughness does not count) resets Untouchable. Any corruption fails Germaphobe.
local function _sample_health(rec)
	local health_extension = rec.health_ext

	if not health_extension then
		-- v1.4 Valiant (M9): no reading, no streak.
		if rec.is_local then
			G3.valiant_loss()
		end

		return
	end

	local raw_damage, raw_permanent = health_extension:damage_taken(), health_extension:permanent_damage_taken()
	local damage = raw_damage or 0
	local permanent = raw_permanent or 0
	local epsilon = T.health_epsilon
	local prev_damage = rec.prev_dmg

	-- Germaphobe (v1.8.0): any corruption, on any unit of this player, fails the whole mission (healing it does not help).
	-- While down the game reads 0, so a clean reading needs a state read in the same update. A missing one proves nothing.
	if type(raw_permanent) == "number" then
		if raw_permanent > 0 then
			rec.corrupted = true
		elseif rec.state_ok and not rec.was_down then
			rec.perm_seen = true
		end
	end

	if prev_damage ~= nil and (damage > prev_damage + epsilon or permanent > rec.prev_perm + epsilon) then
		rec.untouch = 0
		rec.untouch_t = clock
	end

	-- v1.4 Valiant (M9): any health or corruption loss (no 0.5 allowance), being down, or no earlier reading ends the
	-- streak; otherwise this is a fresh clean health reading.
	if rec.is_local then
		local va_eps = T.valiant_epsilon

		-- M10: a nil or non-number reading is no proof either.
		if rec.was_down or prev_damage == nil or type(raw_damage) ~= "number" or type(raw_permanent) ~= "number" or damage > prev_damage + va_eps or permanent > rec.prev_perm + va_eps then
			G3.valiant_loss()
		else
			s3.v_hs = clock
		end
	end

	-- v1.3 Cleansed: a one-segment corruption drop (reads prev_perm, so before it is updated).
	if rec.is_local then
		local ok_cl, err_cl = pcall(G3.cleanse, rec, health_extension, permanent)

		if not ok_cl then
			_log_error_once("cleansed", err_cl)
		end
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
		-- v1.4 Valiant (M9): no reading, no streak.
		if rec.is_local then
			G3.valiant_loss()
		end

		return
	end

	local raw_td = ext:toughness_damage()
	local td = raw_td or 0
	local prev = rec.prev_td

	rec.prev_td = td

	-- v1.4 Valiant (M9): any toughness loss (or no earlier reading) ends the streak; otherwise a fresh clean reading.
	-- M10: a nil or non-number reading is no proof either.
	if rec.is_local then
		if prev == nil or type(raw_td) ~= "number" or td > prev + T.valiant_epsilon then
			G3.valiant_loss()
		else
			s3.v_ts = clock
		end
	end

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

	-- v1.4 Doctor on Duty (M9): link this placement to the crate unit that appears (G3.doctor_update).
	if kind == "medical" and rec.is_local then
		s3.mc_place = { x = x, y = y, z = z, t = clock }
	end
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
		-- v1.4 Valiant (M10): a skipped sample is no proof of no loss.
		if rec.is_local and s3.vk then
			G3.valiant_loss()
		end

		return
	end

	local ok, err = pcall(_sample_state, rec)

	if not ok then
		rec.state_ok = false

		_log_error_once("player state", err)
	end

	ok, err = pcall(_sample_health, rec)

	if not ok then
		-- v1.4 Valiant (M10): a failed sample is no proof of no loss.
		if rec.is_local and s3.vk then
			G3.valiant_loss()
		end

		_log_error_once("player health", err)
	end

	ok, err = pcall(_sample_tough, rec)

	if not ok then
		if rec.is_local and s3.vk then
			G3.valiant_loss()
		end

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

-- Overwatch: a Plasma Gunner's laser (same start / stop as the Sniper's).
do
	local template = EffectTemplates and EffectTemplates[T.ow_laser_template]

	if template and type(template.start) == "function" and type(template.stop) == "function" then
		for name, on in pairs({ start = true, stop = false }) do
			mod:hook_safe(template, name, function (template_data)
				G3.ow_signal(template_data, "laser", on)
			end)
		end
	else
		_log_error_once("overwatch laser", "effect template missing")
	end

	-- The Gunners' firing effects: they have no shot sound (renegade_gunner_shoot_templates.lua:9, minion_attack.lua:619).
	for _, gun in ipairs(T.ow_gun_templates) do
		local gun_template = EffectTemplates and EffectTemplates[gun]

		if gun_template and type(gun_template.start) == "function" and type(gun_template.stop) == "function" then
			for name, on in pairs({ start = true, stop = false }) do
				mod:hook_safe(gun_template, name, function (template_data)
					G3.ow_signal(template_data, "gun", on)
				end)
			end
		else
			_log_error_once("overwatch gun", gun .. " missing")
		end
	end
end

local laser_template = EffectTemplates and EffectTemplates[T.sniper_laser_template]

if laser_template and type(laser_template.start) == "function" and type(laser_template.stop) == "function" then
	mod:hook_safe(laser_template, "start", function (template_data)
		local ok, err = pcall(_on_laser, template_data, true)

		if not ok then
			_log_error_once("sniper laser", err)
		end

		G3.ow_signal(template_data, "laser", true)
	end)

	mod:hook_safe(laser_template, "stop", function (template_data)
		local ok, err = pcall(_on_laser, template_data, false)

		if not ok then
			_log_error_once("sniper laser", err)
		end

		G3.ow_signal(template_data, "laser", false)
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
-- v1.1 medals: Binked, Close Call, Ledge Clear, Bulldozer, Perfect Guard, Warp Edge, Rallying Cry,
-- Bomb Squad (local player) and Trophy Hunter (team). State lives in s3, functions in G3 (keeps top-level
-- locals and upvalues low). Every entry point is pcall-guarded by its caller.
-- ---------------------------------------------------------------------------------------------------
G3.fresh = function ()
	local s = {
		hit = {}, -- enemy unit -> last time the local player's attack report hit it (Ledge Clear)
		bd = {}, -- "profile|attack_type" -> { t, n, set, done } (Bulldozer groups)
		bd_last = -math.huge,
		mine = nil, -- { t, first, n, set, done } (Bulldozer shock mine)
		gb = {}, -- Grenadier unit -> { t = effect start, stop = effect stop } (Bomb Squad)
		mm = {}, -- Swift: Trapper nets: { unit, t, stop, session, id, data, mine, x0.. (first field), fx.. (first real), near, pass_t, caught, done }
		mm_sig = {}, -- Swift: dodge sounds { t, used }
		mm_off = false,
		nf = {}, -- net-firing unit -> true while alive, then the clock when the sweep first saw it dead (Nothing New)
		lp = {}, -- hound unit -> clock of its last leap sound (Sit!)
		sit = {}, -- hound units already awarded Sit! (one award per hound)
		sit_last = -math.huge,
		trophy = {}, -- monster breed names killed this mission (Trophy Hunter)
		trophy_n = 0,
		trophy_done = false,
		cc_low = false, -- Close Call: health is low now, since cc_from; cc_to = when the last low spell ended
		pb_t = -math.huge, -- last time is_perfect_blocking was seen true
		pg_last = -math.huge,
		wc_high = false, -- Warp Edge: peril high now, since wc_from; wc_last = last time seen high
		we = nil, -- Warp Edge pending since this time
		rc_t = -math.huge,
		-- v1.2 medals.
		rg = {}, -- Rager unit -> clock of its last attack start (Show Stopper)
		rg_dead = {}, -- Rager unit -> clock it was first seen dead (keeps rg entries through late kill pairing)
		fx = {}, -- flamer tank explosions seen: { unit, x, y, z, t } (Defused)
		df = {}, -- Defused checks waiting for defused_wait: { rec, unit, x, y, z, t }
		cl = {}, -- rec -> { t, profile, n, done } (Cleaver, current swing group)
		pest = {}, -- rec -> { set of specialist types killed, n } (Pest Control)
		ugly = {}, -- rec -> list of { kind, t } recent specialist kills (Equally Ugly)
		-- v1.5 medals.
		fire = {}, -- rec -> list of recent fire kill times (My Dream on Fire)
		cow = {}, -- Crusher unit -> { t = wind-up start, rec, swung } (Cow Tipper)
		ow_next = 0,
		aim = {}, -- ranged minion unit -> { target, t } last shot at a player (Safety's On)
		boss_dead = {}, -- captain / twin unit -> true once its death was counted (Demoted, Not Enough Sport)
		twins = {}, -- twin breed name -> true once dead this mission
		twins_done = false,
		lh_rec = {}, -- enemy unit -> rec of the last player report on it (Bubble Burster)
		lh_t = {}, -- enemy unit -> clock of that report
		bb_wait = {}, -- captain unit -> clock its shield broke with no report yet
		gl_t = -math.huge, -- last Gained The Lead check
		lead_key = nil, -- key of the last sole leader at or above gained_lead_min_score
		-- v1.3 medals.
		sh_t = {}, -- ring of the last shock_count electric kill times (Shock Therapy)
		sh_n = 0,
		fg_t = nil, -- Frag Out group: local blast time, template, position, kills, awarded, ambiguous
		fg_tpl = nil,
		fg_x = nil,
		fg_y = nil,
		fg_z = nil,
		fg_n = 0,
		fg_done = false,
		fg_amb = false,
		cs = {}, -- enemy unit -> { last = clock, by = { rec -> damage } } (Curb Stomp)
		eye = {}, -- minion unit -> clock of its last ranged hit on the local player (Eye for an Eye)
		lu = {}, -- enemy unit -> clock of a teammate's last push / shout / explosion on it (Layup)
		bk_t = nil, -- By the Book: streak start (nil while down), unit and downs + deaths it was measured on
		bk_unit = nil,
		bk_downs = nil,
		bk_done = false,
		bk_seen = false, -- By the Book win path: a valid local state was sampled, and never a down / netted state
		bk_ever = false,
		cb_t = -math.huge, -- Cleansed: last time the local player was seen down
		cp = nil, -- Cleansed: award pending since this time, for this unit
		cp_unit = nil,
		st_t = -math.huge, -- last successful medicae station use by the local player
		eu = nil, -- Efficient Usage (client): { unit, ext, prev, watch } after a successful stop
		hz_poll = -math.huge, -- Hazard Pay: last buff poll; ring of in-liquid intervals [hz_from[i], hz_to[i]]
		hz_on = false,
		hz_i = 0,
		hz_from = {},
		hz_to = {},
		-- v1.4 medals (M9: mission-local failure flags; a hook error turns its medal off for this mission only).
		t0 = clock, -- when this mission state began (Denied hot-join check)
		born = {}, -- bomber unit -> clock its MinionFxExtension was built (Denied)
		thrown = {}, -- bomber unit -> clock its first grenade projectile was built (Denied, Bomb Squad)
		th_last = {}, -- bomber unit -> clock of its latest grenade projectile (Bomb Squad)
		th_anon = nil, -- clock of the latest grenade projectile whose owner was unknown
		th_dead = {}, -- bomber unit -> clock it was first seen dead (keeps marks through late kill pairing)
		dn = {}, -- Denied checks waiting for denied_settle: { rec, unit, born, t }
		bu = {}, -- M10: recent minion build times (Denied join / load burst check)
		bu_last = nil, -- M10: clock of the latest burst
		denied_off = false,
		bsq = {}, -- Bomb Squad checks waiting for bomb_squad_settle: { rec, unit, entry, t, at, dreg }
		dark = nil, -- Lights Out mission (cached once the circumstance is known, Beacon)
		bc_n = 0, -- Beacon: fires started, awarded
		bc_done = false,
		bc_list = {}, -- recent own fire grenade blasts { t, x, y, z } (replica check)
		ph = {}, -- hazard prop unit -> list of hit reports { t, mine } (Beacon)
		bp = {}, -- fire barrels that went idle -> triggered, waiting for beacon_barrel_window: { unit, t }
		bar = {}, -- fire barrels already looked at (Beacon)
		barrel_off = false,
		vk = {}, -- sorted confirmed local kill times since the last loss (Valiant)
		v_loss = -math.huge, -- clock of the last health / toughness loss
		v_hs = -math.huge, -- clock of the last clean health / toughness reading
		v_ts = -math.huge,
		v_cand = nil, -- full streak waiting for valiant_settle: { rec, t }
		j_poll = -math.huge, -- Juiced: last buff poll (and the last poll that read the buffs)
		j_read = -math.huge,
		ja = {}, -- stimm buff -> { from, last, open, n, done } (one per application)
		j_seen = {},
		jq = {}, -- special kills waiting for a poll: { rec, t }
		juiced_off = false,
		co = {}, -- Bulwark unit -> last local shove / hit that made contact (Can Opener)
		mc = {}, -- medicae crate unit -> { t, mine, base = {}, healed = {}, n, done } (Doctor on Duty)
		mc_place = nil, -- the local player's latest medicae crate placement { x, y, z, t }
		mc_hist = {}, -- M12: every crate record seen recently, kept after the crate is gone (placement link count)
		doc_off = false,
		jp = {}, -- chest unit -> { t, rec, n, done } confirmed local opens (Jackpot, host only)
		jc_opens = {}, -- Jackpot online: chests the server says were opened: { t, x, y, z, rec (ours only), n, far }
		jc_items = {}, -- Jackpot online: new pickups waiting for jackpot_settle: { unit, t, x, y, z, out }
		jp_items = {}, -- significant pickups spawned on the host: { unit, t }
		jp_used = {}, -- pickup units already counted
		jp_seen = {}, -- M10: chests ever opened by us (never counted twice, even after the record is retired)
		jp_off = false,
		hp_next = 0, -- Bonk: next health reading
		pools = {}, -- own fire grenade pools { t, n, el, done, gdone, dist, cross } (Frag Out, Grenadier, Cross Mapped)
		fire_hits = {}, -- times of direct fire grenade hits that earned Cross Mapped
		traps = {}, -- when own fire traps went off (their fire looks the same)
		gq = { {}, {}, {} }, -- Grenadier kills waiting for older reports: { rec, t, seq, ok }; 1 = grenade, 2 = Psyker blitz, 3 = throwing knives
		gg = { { t = -math.huge, n = 0, done = false }, { t = -math.huge, n = 0, done = false } }, -- open group per route
		kn = {}, -- sorted throwing knife elite / special kill times (Grenadier)
		oq = {}, -- kills waiting for older reports: { rec, t, seq, draw, dis } (Quick Draw, Disabled Disablers)
	}

	for i = 1, T.shock_count do
		s.sh_t[i] = -math.huge
	end

	for i = 1, T.hazard_intervals do
		s.hz_from[i] = math.huge
		s.hz_to[i] = -math.huge
	end

	-- A Hazard Pay poll error turns it off for one mission only.
	G3.hazard_ok = nil

	return s
end

s3 = G3.fresh()

local function _g3_dot(profile)
	if not profile then
		return false
	end

	local list = T.binked_exclude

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
		grenadier = s3.gb[unit] -- kept (the stop can still arrive); the sweep and G3.bomb_settle clear it
		net_fired = s3.nf[unit]
		s3.hit[unit] = nil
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

	-- Binked: nobody was seen hurting it before (same rule as One and Done), and it is certain which enemy it was.
	if k.atype == RANGED and k.weakspot and k.one_hit and not k.ambig and not k.swap and _counted_tags(tags) and not _g3_dot(profile) then
		_award(rec, "last_round")
	end

	-- Close Call: elite / special kill while health stayed below close_call_health for close_call_hold seconds.
	local cc_from = s3.cc_from

	if not s3.cc_done and tags and (tags.elite or tags.special) and cc_from and cc_from <= t - T.close_call_hold and (s3.cc_low or (s3.cc_to and s3.cc_to >= t)) then
		s3.cc_done = true

		_award(rec, "close_call")
	end

	-- Ledge Clear: died in a kill volume / off the navmesh, credited to us, and we hit it recently.
	-- M10: hit_t is a separate earlier hit (the killing report never stamps it, G3.report) with nonnegative age.
	if profile == T.ledge_profile and hit_t and t - hit_t >= 0 and t - hit_t <= T.ledge_window then
		_award(rec, "ledge_clear")
	end

	-- Warp Edge: peril was high around this kill; confirmed in G3.update if we do not explode.
	if not s3.we and s3.wc_last and s3.wc_from and s3.we_from ~= s3.wc_from and s3.wc_last >= t - T.warp_edge_window and s3.wc_from <= t + 0.05 then
		s3.we = clock
		s3.we_from = s3.wc_from
	end

	-- Bomb Squad: killed during the grenade windup (the throw never came). M9: decided in G3.bomb_settle once the
	-- windup's stop is known; an exact enemy is needed (no ambiguous pairing).
	if grenadier and not k.ambig and t >= grenadier.t and breed_name and T.bomb_squad_breeds[breed_name] then
		local bsq = s3.bsq

		bsq[#bsq + 1] = { rec = rec, unit = unit, entry = grenadier, t = t, at = clock, dreg = breed_name == "cultist_grenadier" }
	end

	-- Nothing New for the Collection: a Trapper killed before she ever fired a net (hit or miss; see G3.net).
	if unit and breed_name == T.net_loss_breed and not net_fired then
		_award(rec, "net_loss")
	end
end

-- Every attack report from the local player (any result).
G3.report = function (rec, attacked_unit, damage_profile, attack_type, attack_result)
	local profile = damage_profile and damage_profile.name

	if attacked_unit then
		local breed = _breed(attacked_unit)

		if not _is_minion(breed) then
			return
		end

		-- M10: the killing report is not its own earlier hit (Ledge Clear).
		if attack_result ~= DIED then
			s3.hit[attacked_unit] = clock
		end

		-- v1.4 Can Opener: our shove or direct hit made contact with a Bulwark (not the killing report itself).
		if breed.name == T.can_opener_breed and T.can_opener_results[attack_result] and T.can_opener_types[attack_type] then
			s3.co[attacked_unit] = clock
		end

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

-- ---------------------------------------------------------------------------------------------------
-- v1.2 medals: Gun to a Knife Fight, Defused, Gained The Lead, Up Close and
-- Personal, Cleaver, Pest Control, Show Stopper. Any player. State in s3; every entry point is pcall-guarded by its caller.
-- ---------------------------------------------------------------------------------------------------
-- Show Stopper: was any player within show_stopper_distance of this Rager when it died? Falls back to the
-- killer's distance when the Rager's position cannot be read.
G3.near_player = function (unit, dist)
	local limit = T.show_stopper_distance
	local x, y, z = _unit_xyz(unit)

	if not x then
		return dist ~= nil and dist <= limit
	end

	for _, r in pairs(recs) do
		local player_unit = r.unit

		if player_unit then
			local d = _distance(x, y, z, _unit_xyz(player_unit))

			if d and d <= limit then
				return true
			end
		end
	end

	return false
end

-- Overwatch: every living special and elite -> its own record. All Overwatch evidence sits in that record, and a new
-- spawn gets a new one, so nothing carries over when the game reuses a unit handle. Weak keys.
--   name    breed name
--   target, target_rec, target_t   the player it is after, and since when
--   at, why, until_t   the last danger: to whom, what, and how long it still counts
--   laser, gun, grenade, shot_at, shot_t, charge_t   what it is doing (from the game's own effects)
--   thrown_t   when its grenade flew
--   hold    who it was holding when it died (rec -> last time seen held)
G3.ow_units = setmetatable({}, { __mode = "k" })

-- v1.5 Not Today: remember each Mutant's locomotion extension (server and husk) so its speed can be sampled.
do
	local function _track_mutant(self, unit, init_data)
		local breed = init_data and init_data.breed

		if unit and breed and T.disabler_breeds[breed.name] then
			mutant_loco[unit] = self
		end

		-- Overwatch watches every special and elite.
		if unit and breed then
			local tags = breed.tags

			G3.ow_units[unit] = tags and (tags.elite or tags.special) and { name = breed.name } or nil
			G3.hp[unit] = _is_minion(breed) and {} or nil -- Bonk: small enemies are dropped at the first reading
		end
	end

	for _, class_name in ipairs({ "MinionLocomotionExtension", "MinionHuskLocomotionExtension" }) do
		local class = CLASS[class_name]

		if class then
			local ok, err = pcall(mod.hook_safe, mod, class, "init", function (self, context, unit, init_data)
				_track_mutant(self, unit, init_data)
			end)

			if not ok then
				_log_error_once("not today " .. class_name, err)
			end
		end
	end
end

local function _sample_mutants()
	local health_alive = rawget(_G, "HEALTH_ALIVE")

	for unit, ext in pairs(mutant_loco) do
		if not Unit.alive(unit) or (health_alive and not health_alive[unit]) then
			mutant_loco[unit] = nil
		else
			local ok, velocity = pcall(ext.current_velocity, ext)

			if ok and velocity then
				local x, y = Vector3.to_elements(velocity)

				if x * x + y * y >= T.not_today_speed * T.not_today_speed then
					mutant_charge_t[unit] = clock

					local spawn = G3.ow_units[unit]

					if spawn and T.disabler_breeds[spawn.name] then
						spawn.charge_t = clock
					end
				end
			end
		end
	end
end

-- v1.5 Gun to a Knife Fight: last slot each minion wielded (a drop on death does not clear it). Weak keys.
local minion_wield = setmetatable({}, { __mode = "k" })

do
	local MinionVisualLoadoutExtension = CLASS.MinionVisualLoadoutExtension

	if MinionVisualLoadoutExtension then
		local ok_w, err_w = pcall(mod.hook_safe, mod, MinionVisualLoadoutExtension, "_wield_slot", function (self, slot_name)
			local unit = rawget(self, "_unit")

			if unit then
				minion_wield[unit] = slot_name
			end
		end)

		if not ok_w then
			_log_error_once("knife fight wield hook", err_w)
		end

		local ok_u, err_u = pcall(mod.hook_safe, mod, MinionVisualLoadoutExtension, "_unwield_slot", function (self, slot_name)
			local unit = rawget(self, "_unit")

			if unit and minion_wield[unit] == slot_name then
				minion_wield[unit] = nil
			end
		end)

		if not ok_u then
			_log_error_once("knife fight unwield hook", err_u)
		end
	else
		_log_error_once("knife fight wield hook", "MinionVisualLoadoutExtension missing")
	end
end

-- A paired kill (any player). Called from _kill after G3.kill.
G3.kill4 = function (k, tags, breed_name, released)
	local rec, unit, breed = k.rec, k.unit, k.breed

	if not rec or not breed_name then
		return
	end

	local melee = k.atype == MELEE
	-- M21: these medals depend on which enemy died, so an ambiguous pairing never awards them.
	local exact = not k.ambig

	-- Gun to a Knife Fight: melee kill of a ranged elite / special (breed.ranged, as the game's own Veteran
	-- ranged-enemy penance uses it: stat_definitions.lua:99-101), flamers excluded. Pushes are not melee.
	if exact and melee and breed and breed.ranged == true and tags and (tags.elite or tags.special) and not T.knife_fight_exclude[breed_name] and minion_wield[unit] == T.knife_fight_slot then
		_award(rec, "knife_fight")
	end

	-- My Dream on Fire (v1.5): fire_kills fire kills within fire_window s (any kill of this player's; the profile
	-- comes from their own report, so an ambiguous pairing still counts).
	if G3.is_fire(k.profile) then
		local now = k.t or clock
		local list = s3.fire[rec]

		if not list then
			list = {}
			s3.fire[rec] = list
		end

		for i = #list, 1, -1 do
			if now - list[i] > T.fire_window then
				table.remove(list, i)
			end
		end

		list[#list + 1] = now

		if #list >= T.fire_kills then
			s3.fire[rec] = {}

			_award(rec, "dream_on_fire")
		end
	end

	-- Safety's On (v1.5): this ranged enemy was shooting at another player just now.
	if unit then
		local aim = s3.aim[unit]

		s3.aim[unit] = nil

		if exact and aim and clock - aim.t <= T.safety_window and aim.target ~= rec.unit and unit_to_rec[aim.target] then
			_award(rec, "safetys_on")
		end
	end

	-- Holy Rounds: a ranged killing blow on a Crusher or Mauler.
	if exact and k.atype == RANGED and T.heavy_shot_breeds[breed_name] then
		_award(rec, "heavy_shot")
	end

	-- Up Close and Personal: the killing blow on a monster (breed tag "monster", e.g. chaos_spawn_breed.lua:67-70)
	-- is a melee attack (attack_settings.lua:21). Daemonhosts are left out (Banisher covers them).
	if exact and melee and tags and tags.monster and not T.daemonhost_breeds[breed_name] then
		_award(rec, "up_close")
	end

	local pest_type = T.pest_types[breed_name]

	local ugly_type = pest_type or T.ugly_extra[breed_name]

	-- Equally Ugly (v1.5): ugly_count different specialist types (Pest Control's list + Poxburster) within ugly_window s.
	if ugly_type and exact then
		local now = k.t or clock
		local list = s3.ugly[rec]

		if not list then
			list = {}
			s3.ugly[rec] = list
		end

		for i = #list, 1, -1 do
			if now - list[i].t > T.ugly_window then
				table.remove(list, i)
			end
		end

		list[#list + 1] = { kind = ugly_type, t = now }

		local seen, kinds = {}, 0

		for i = 1, #list do
			if not seen[list[i].kind] then
				seen[list[i].kind] = true
				kinds = kinds + 1
			end
		end

		if kinds >= T.ugly_count then
			s3.ugly[rec] = {}

			_award(rec, "equally_ugly")
		end
	end

	-- Pest Control: this player killed one of each specialist type this mission (award once, on the last type).

	if pest_type and exact then
		local pest = s3.pest[rec]

		if not pest then
			pest = { set = {}, n = 0 }
			s3.pest[rec] = pest
		end

		if not pest.set[pest_type] then
			pest.set[pest_type] = true
			pest.n = pest.n + 1

			if pest.n >= T.pest_count then
				_award_once(rec, "pest_control")
			end
		end
	end

	-- Show Stopper: a Rager that never started an attack (no attack sound seen, never hit a player), killed with
	-- a player within show_stopper_distance of it.
	if unit and T.show_stopper_breeds[breed_name] then
		local attacked = s3.rg[unit]

		s3.rg[unit] = nil

		if exact and not attacked and G3.rager_hook_ok and G3.near_player(unit, k.dist) then
			_award(rec, "show_stopper")
		end
	end

	-- Defused: a tank flamer killed; decided in G3.defused once defused_wait has passed with no tank explosion.
	-- No medal at all when the explosion hook is missing: no explosion seen would wrongly mean "defused".
	if exact and unit and T.defused_breeds[breed_name] and G3.explosion_hook_ok then
		local x, y, z = _unit_xyz(unit)
		local df = s3.df

		-- t = kill report time (k.t), so the explosion window is measured from the report, not the pairing.
		-- solo (v1.4 Beacon, M9): an exact pairing and no other player damaged this flamer, so its tank hits were ours.
		local first_by = first_hit_by[unit]
		-- M10: our own earlier damaging hit is required (first_by nil = no hit seen, not proof we were alone).
		local solo = not k.ambig and k.attacker_unit ~= nil and first_by == k.attacker_unit

		df[#df + 1] = { rec = rec, unit = unit, x = x, y = y, z = z, t = k.t or clock, solo = solo }
	end
end

-- Cleaver: one more melee kill report from this player (any enemy; from _on_raw_kill).
G3.cleave = function (rec, profile)
	if not profile then
		return
	end

	local group = s3.cl[rec]

	if not group or group.profile ~= profile or clock - group.t > T.cleaver_window then
		group = { t = clock, profile = profile, n = 0, done = false }
		s3.cl[rec] = group
	end

	if group.done then
		return
	end

	group.n = group.n + 1

	if group.n >= T.cleaver_count then
		group.done = true

		_award(rec, "cleaver")
	end
end

-- Show Stopper: a minion played one of the Rager's attack sound aliases (flow_callbacks.lua:312-338, client side).
-- My Dream on Fire: is this damage profile fire? (cached per name)
local fire_cache = {}

G3.is_fire = function (name)
	if type(name) ~= "string" then
		return false
	end

	local hit = fire_cache[name]

	if hit == nil then
		hit = false

		for i = 1, #T.fire_words do
			if string.find(name, T.fire_words[i], 1, true) then
				hit = true

				break
			end
		end

		for i = 1, #T.fire_exclude do
			if hit and string.find(name, T.fire_exclude[i], 1, true) then
				hit = false
			end
		end

		fire_cache[name] = hit
	end

	return hit
end

-- Cow Tipper: a Crusher's attack voice (wind-up start) or swing sound.
G3.cow_sound = function (params, name)
	local unit = params.unit

	if not unit or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local breed = _breed(unit)

	if not breed or breed.name ~= T.cow_breed then
		return
	end

	local cow = s3.cow[unit]

	if T.cow_windup_sounds[name] then
		-- A second voice inside the same wind-up keeps the first start time.
		if not cow or cow.swung or clock - cow.t > T.cow_hit_window then
			s3.cow[unit] = { t = clock }
		end
	elseif cow then
		cow.swung = true
	end
end

-- Cow Tipper: per frame while wind-ups are open. Hit during the wind-up, no swing after, still alive = tipped.
G3.cow_update = function ()
	local health_alive = rawget(_G, "HEALTH_ALIVE")

	for unit, cow in pairs(s3.cow) do
		if clock - cow.t >= T.cow_decide then
			s3.cow[unit] = nil

			if cow.rec and not cow.swung and _alive(unit) and not (health_alive and not health_alive[unit]) then
				_award(cow.rec, "cow_tipper")
			end
		elseif cow.swung and clock - cow.t > T.cow_hit_window then
			s3.cow[unit] = nil
		end
	end
end

-- Safety's On: a minion played a ranged shot sound with a target (MinionFxExtension._trigger_inventory_wwise_event,
-- host and clients; minion_attack.lua:217-220).
G3.minion_shot = function (minion_unit, target_unit)
	if not minion_unit or not target_unit or not unit_to_rec[target_unit] or not mission.active or mission.ended then
		return
	end

	local aim = s3.aim[minion_unit]

	if aim then
		aim.target, aim.t = target_unit, clock
	else
		s3.aim[minion_unit] = { target = target_unit, t = clock }
	end

	G3.ow_shot(minion_unit, target_unit)
end

-- Overwatch: why this enemy is about to hurt or disable the player it is after, and until when that counts, or nil.
G3.ow_threat = function (unit, spawn, target, session, id)
	local x, y, z = _unit_xyz(unit)
	local dist = _distance(x, y, z, _unit_xyz(target))

	if not dist then
		return nil
	end

	local name = spawn.name
	local now = clock + T.ow_window

	if dist <= (T.ow_reach[name] or T.ow_reach_default) then
		return "in reach", now
	end

	-- The Mutant's speed is sampled every frame, so an older time means the charge is over.
	if spawn.charge_t and clock - spawn.charge_t <= T.ow_poll then
		return "charging", now
	end

	if spawn.laser then
		return "aiming", now
	end

	-- gun = the player this burst was started on.
	if spawn.gun and spawn.gun == target then
		return "shooting", now
	end

	if spawn.grenade then
		return "throwing", now
	end

	-- 1 = passive, 2 = aiming, 3 = shooting (cultist_flamer_settings.lua:3).
	if T.ow_flame[name] and dist <= T.ow_flame_range and GameSession.game_object_field(session, id, "state") > 1 then
		return "spraying", now
	end

	if spawn.shot_at == target and clock - spawn.shot_t <= T.ow_shot_window then
		return "shooting", spawn.shot_t + T.ow_shot_window
	end
end

-- Overwatch: whom one enemy is after ("target_unit_id" is synced to clients, minion_perception_extension.lua:673).
-- dying = its last look: having no target then only means that it is dead.
G3.ow_check = function (unit, spawn, session, unit_spawner, dying)
	local id = unit_spawner:game_object_id(unit)

	if not id then
		return
	end

	local target = unit_spawner:unit(GameSession.game_object_field(session, id, "target_unit_id"))

	if not target or not unit_to_rec[target] then
		if not dying then
			spawn.target, spawn.at = nil, nil
		end

		return
	end

	if spawn.target ~= target then
		spawn.target, spawn.target_rec, spawn.target_t = target, unit_to_rec[target], clock
		spawn.at = nil -- what it did before was meant for someone else
	end

	local why, until_t = G3.ow_threat(unit, spawn, target, session, id)

	if why and (spawn.at ~= target or until_t >= spawn.until_t) then
		spawn.at, spawn.why, spawn.until_t = target, why, until_t
	end
end

G3.ow_session = function ()
	local state = Managers.state
	local session_manager = state and state.game_session

	return session_manager and session_manager:game_session(), state and state.unit_spawner
end

-- One enemy, right now. A problem here never reaches the caller: other medals share these calls.
G3.ow_look = function (unit, spawn, dying)
	local ok, err = pcall(function ()
		local session, unit_spawner = G3.ow_session()

		if session and unit_spawner then
			G3.ow_check(unit, spawn, session, unit_spawner, dying)
		end
	end)

	if not ok then
		_log_error_once("overwatch " .. spawn.name, err)
	end
end

-- A laser, gun or grenade effect started or stopped. Looked at right away: a poll could miss a fast kill.
G3.ow_signal = function (template_data, kind, on)
	local unit = template_data and template_data.unit
	local spawn = unit and G3.ow_units[unit]

	if not spawn then
		return
	end

	if on then
		spawn[kind] = kind ~= "gun" or template_data.target_unit

		if kind == "grenade" then
			spawn.thrown_t = nil
		end

		G3.ow_look(unit, spawn, true)
	elseif spawn[kind] then
		-- Death stops the effect too, so it still counts up to here. A grenade that left the hand is no longer a threat to stop.
		if kind ~= "grenade" then
			G3.ow_look(unit, spawn, true)
		end

		spawn[kind] = nil
	end
end

G3.ow_shot = function (unit, target)
	local spawn = G3.ow_units[unit]

	if spawn and T.ow_single_shot[spawn.name] then
		spawn.shot_at, spawn.shot_t = target, clock

		G3.ow_look(unit, spawn, true)
	end
end

-- A Bomber's grenade flew. A dying Scab drops its grenade the same way (bt_grenadier_throw_action.lua:47-58), so for a
-- Scab this only ends the danger when it lived on after it (ow_drop_window).
G3.ow_thrown = function (unit)
	local spawn = G3.ow_units[unit]

	if spawn then
		spawn.grenade, spawn.thrown_t = nil, clock
	end
end

G3.ow_sample = function ()
	local session, unit_spawner = G3.ow_session()

	if not session or not unit_spawner then
		return
	end

	local health_alive = rawget(_G, "HEALTH_ALIVE")

	for unit, spawn in pairs(G3.ow_units) do
		if not Unit.alive(unit) then
			G3.ow_units[unit] = nil
		elseif not health_alive or health_alive[unit] then
			local ok, err = pcall(G3.ow_check, unit, spawn, session, unit_spawner)

			if not ok then
				G3.ow_units[unit] = nil

				_log_error_once("overwatch " .. spawn.name, err)
			end
		end
	end
end

-- The enemy died: one last look, note whom it was holding, and hand its record to the kill. Nothing changes it after this.
G3.ow_close = function (unit)
	local spawn = G3.ow_units[unit]

	if not spawn then
		return nil
	end

	G3.ow_units[unit] = nil

	G3.ow_look(unit, spawn, true)

	for _, rec in pairs(recs) do
		if rec.dis_unit == unit and rec.dis_t and rec.ow_hold == spawn and clock - rec.dis_t <= T.disabler_window and (T.savior_types[rec.dis_type] or T.guardian_types[rec.dis_type]) then
			spawn.hold = spawn.hold or {}
			spawn.hold[rec] = rec.dis_t
		end
	end

	return spawn
end

-- A ranged kill that is certainly this player's (G3.enemy_direct, or rule 1 of the enemy ledger), at time t.
G3.ow_award = function (rec, spawn, t, breed_name)
	if not rec or not spawn then
		return
	end

	local why

	if spawn.at and spawn.at == spawn.target and spawn.target_rec ~= rec and t <= spawn.until_t then
		why = spawn.why

		if why == "throwing" and spawn.thrown_t then
			local grace = T.ow_drop_window[spawn.name]
			local lived_on = t - spawn.thrown_t

			if grace and lived_on > grace or not grace and lived_on >= 0 then
				why = nil
			end
		end
	end

	-- Held a teammate, unless it let go and turned on the shooter since.
	for other, held_t in pairs(spawn.hold or {}) do
		if other ~= rec and not (spawn.target and spawn.target_rec == rec and spawn.target_t >= held_t) then
			why = "holding a teammate"
		end
	end

	if why then
		_award(rec, "overwatch")

		if rec.is_local then
			mod:info("overwatch: %s, %s", breed_name or "?", why)
		end
	end
end

-- Demoted / Not Enough Sport: a captain or twin died (MinionDeathManager.set_dead). Team medals for everyone.
G3.boss_dead = function (unit)
	if unit then
		s3.lh_rec[unit] = nil
		s3.lh_t[unit] = nil
		s3.bb_wait[unit] = nil
	end

	if not unit or s3.boss_dead[unit] or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local breed = _breed(unit)
	local name = breed and breed.name

	if not name then
		return
	end

	if T.captain_breeds[name] then
		s3.boss_dead[unit] = true

		for _, r in pairs(recs) do
			_award(r, "demoted")
		end
	elseif T.twin_breeds[name] then
		s3.boss_dead[unit] = true
		s3.twins[name] = true

		local all = true

		for twin in pairs(T.twin_breeds) do
			if not s3.twins[twin] then
				all = false
			end
		end

		if all and not s3.twins_done then
			s3.twins_done = true

			for _, r in pairs(recs) do
				_award(r, "twins")
			end
		end
	end
end

-- Bubble Burster: a captain's void shield broke (server break_shield / client toughness state "depleted").
G3.shield_broke = function (unit, is_host)
	if not unit or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local breed = _breed(unit)

	if not breed or not T.captain_breeds[breed.name] then
		return
	end

	-- Host / solo: break_shield runs inside the breaking hit's damage step, before that hit's attack report
	-- (attack.lua: _handle_attack -> deal_damage, then add_attack_result), so the next report is the breaker.
	if is_host then
		s3.bb_wait[unit] = clock

		return
	end

	local rec = s3.lh_rec[unit]

	if rec and clock - (s3.lh_t[unit] or -math.huge) <= T.bubble_window then
		_award(rec, "bubble_burster")
	else
		s3.bb_wait[unit] = clock
	end
end

-- Looter: someone picked up Plasteel or Diamantine (PickupSystem._show_collected_materials_notification, once per
-- pickup: the RPC on clients, a direct call on a host / solo; pickup_system.lua:1114-1140).
G3.materials = function (peer_id, material_type, material_size)
	if not peer_id or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local player_manager = Managers.player
	local player = player_manager and player_manager:player(peer_id, 1)
	local rec = player and _rec_for_player(player)

	if rec then
		_award(rec, "looter")

		local ok, err = pcall(G3.pockets, rec, material_type, material_size)

		if not ok then
			_log_error_once("deep pockets", err)
		end
	end
end

-- Deep Pockets (v1.8.0): the pickup message has a type and a size, no amount. The amount is the game's own session value
-- (pickup_system.lua:1101, hud_element_tactical_overlay.lua:2043). No usable value: that pile is not counted.
G3.pockets = function (rec, material_type, material_size)
	if material_size ~= "small" and material_size ~= "large" then
		return
	end

	local value = Managers.backend:session_setting("craftingMaterials", material_type, material_size, "value")

	if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then
		return
	end

	rec.materials = (rec.materials or 0) + value

	if rec.materials >= T.pockets_amount then
		_award_once(rec, "deep_pockets")
	end
end

-- Oops! Sorry!: someone destroyed a heretic idol (CollectiblesManager._show_destructible_notification, once per idol:
-- the RPC on clients, a direct call on a host / solo; collectibles_manager.lua:163-200). Destructible collectibles are
-- always heretic idols (components/destructible.lua collectible_type).
G3.idol = function (peer_id, local_player_id)
	if not peer_id or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local player_manager = Managers.player
	local player = player_manager and player_manager:player(peer_id, local_player_id or 1)
	local rec = player and _rec_for_player(player)

	if rec then
		_award(rec, "oops_sorry")
	end
end

G3.rager = function (params)
	local unit = params.unit

	if not unit or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local breed = _breed(unit)

	if breed and T.show_stopper_breeds[breed.name] then
		s3.rg[unit] = clock
	end
end

-- Defused: Explosion.create_husk_explosion ran (explosion.lua:321). Clients get it by RPC (weapon_system.lua:491-497),
-- a host / solo calls it directly (explosion.lua:68-72). attacking_owner_unit_or_nil = the flamer itself.
G3.explosion = function (owner_unit, explosion_template, position)
	local name = type(explosion_template) == "table" and explosion_template.name

	if not name or not T.defused_templates[name] then
		return
	end

	if not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local x, y, z = _xyz(position)
	local fx = s3.fx

	fx[#fx + 1] = { unit = owner_unit, x = x, y = y, z = z, t = clock }
end

-- Defused: per frame while checks are waiting. The tank blew if an explosion of a flamer template came from the same
-- unit (or, with no unit, within defused_radius) from defused_before seconds before the kill report until now.
G3.defused = function ()
	local df, fx = s3.df, s3.fx

	for i = #df, 1, -1 do
		local pending = df[i]

		if clock - pending.t >= T.defused_wait then
			table.remove(df, i)

			local blown = false
			local linked = false -- v1.4 Beacon: a tank blast that names this exact flamer (no position fallback)

			for j = 1, #fx do
				local e = fx[j]

				if e.t >= pending.t - T.defused_before then
					if e.unit ~= nil then
						if e.unit == pending.unit then
							blown = true
							linked = true
						end
					elseif pending.x == nil then
						blown = true -- cannot tell which flamer: no medal
					else
						local d = _distance(pending.x, pending.y, pending.z, e.x, e.y, e.z)

						if d == nil or d <= T.defused_radius then
							blown = true
						end
					end
				end
			end

			if not blown then
				-- M10: only while the explosion hook is still working (a missed blast must not read as "defused").
				if G3.explosion_hook_ok then
					_award(pending.rec, "defused")
				end
			elseif linked and pending.solo and pending.rec and pending.rec.is_local then
				-- v1.4 Beacon: we killed it, only we damaged it, and its own tank blast leaves a fire pool.
				G3.beacon()
			end
		end
	end

	for j = #fx, 1, -1 do
		if clock - fx[j].t > T.defused_wait + T.defused_before + 2 then
			table.remove(fx, j)
		end
	end
end

-- Gained The Lead: every gained_lead_poll seconds. A player whose score (_score, same as the MVP) is strictly above
-- everyone else's, at least gained_lead_min_score, takes the lead from a different earlier sole leader. Ties keep
-- the old leader on record. Once per player per mission; bots count like they do for the MVP.
G3.lead = function ()
	local best, best_score, second = nil, -1, -1
	local n = 0

	for _, r in pairs(recs) do
		n = n + 1

		local score = _score(r)

		if score > best_score then
			second = best_score
			best, best_score = r, score
		elseif score > second then
			second = score
		end
	end

	if n < 2 or not best or best_score <= second or best_score < T.gained_lead_min_score then
		return
	end

	local prev = s3.lead_key

	s3.lead_key = best.key

	if prev ~= nil and prev ~= best.key then
		_award_once(best, "gained_lead")
	end
end

-- Per frame, local player.
G3.sample = function (rec)
	local unit = rec.unit

	if s3.unit ~= unit then
		s3.unit = unit
		s3.c_block = nil
		s3.c_warp = nil
		s3.c_heat1 = nil
		s3.c_heat2 = nil

		local unit_data_extension = unit and ScriptUnit.has_extension(unit, "unit_data_system")

		if unit_data_extension then
			local ok_block, block = pcall(unit_data_extension.read_component, unit_data_extension, "block")
			local ok_warp, warp = pcall(unit_data_extension.read_component, unit_data_extension, "warp_charge")

			s3.c_block = ok_block and block or nil
			s3.c_warp = ok_warp and warp or nil

			local ok_prim, prim = pcall(unit_data_extension.read_component, unit_data_extension, "slot_primary")
			local ok_sec, sec = pcall(unit_data_extension.read_component, unit_data_extension, "slot_secondary")

			s3.c_heat1 = ok_prim and prim or nil
			s3.c_heat2 = ok_sec and sec or nil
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

	-- v1.5: weapon heat counts like Peril (overheat_display.lua:35).
	peril = type(peril) == "number" and peril or 0

	for i = 1, 2 do
		local slot = i == 1 and s3.c_heat1 or s3.c_heat2
		local heat = slot and slot.overheat_current_percentage

		if type(heat) == "number" and heat > peril then
			peril = heat
		end
	end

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
	elseif ability_type == "combat_ability" and name and clock - s3.rc_t >= T.ability_retrigger then -- v1.5: any class's combat ability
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

	-- Warp Aegis (v1.5 universal): blocks while guarding a teammate who is close by.
	if clock - (s3.ag_last or -math.huge) >= T.aegis_block_cooldown then
		local x, y, z = _unit_xyz(unit)
		local guarding = false

		if x then
			for _, other in pairs(recs) do
				local other_unit = other.unit

				if other_unit and other_unit ~= unit and _alive(other_unit) and not other.was_down then
					local ox, oy, oz = _unit_xyz(other_unit)
					local dist = ox and _distance(x, y, z, ox, oy, oz)

					if dist and dist <= T.aegis_guard_distance then
						guarding = true

						break
					end
				end
			end
		end

		if guarding then
			s3.ag = s3.ag or {}

			local list = s3.ag

			list[#list + 1] = clock

			while #list > 0 and clock - list[1] > T.aegis_block_window do
				table.remove(list, 1)
			end

			if #list >= T.aegis_blocks then
				s3.ag_last = clock
				s3.ag = {}

				_award(rec, "warp_aegis")
			end
		end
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

-- Swift: something broke. No more Swift awards this mission.
G3.swift_stop = function (err)
	s3.mm_off = true
	s3.mm = {}
	s3.mm_sig = {}

	_log_error_once("swift", err)
end

-- Swift: where the net is and whom it is aimed at, read every frame of its flight (one early read can be a frame old).
G3.net_sample = function (net, local_unit)
	-- The shooter can be gone, and its id reused: then there is nothing to read.
	if Managers.state.unit_spawner:game_object_id(net.unit) ~= net.id then
		return
	end

	if not net.stop then
		local x, y = _unit_xyz(local_unit)

		if x then
			net.px, net.py = x, y
		end

		-- The shooter keeps its target while it shoots (bt_shoot_net_action.lua:39), so the latest read is the true one.
		net.mine = Managers.state.unit_spawner:unit(GameSession.game_object_field(net.session, net.id, "target_unit_id")) == local_unit
	end

	local nx, ny, nz = Vector3.to_elements(GameSession.game_object_field(net.session, net.id, "net_sweep_position"))

	-- The first value can still be the end of this shooter's last shot: wait until it moves.
	if not net.x0 then
		net.x0, net.y0, net.z0 = nx, ny, nz
	end

	if not net.fx then
		if nx ~= net.x0 or ny ~= net.y0 or nz ~= net.z0 then
			net.fx, net.fy = nx, ny
		end

		return
	end

	if not net.px then
		return
	end

	local tx, ty = net.px - nx, net.py - ny

	net.near = math.min(net.near or math.huge, math.sqrt(tx * tx + ty * ty))

	-- Past us, like the game's own test (bt_shoot_net_action.lua:262-266).
	if not net.pass_t and (nx - net.fx) * tx + (ny - net.fy) * ty < 0 then
		net.pass_t = clock
	end
end

-- Swift: a net left the launcher. Only a Trapper's (Captains have nets too).
G3.net_out = function (template_data, template_context)
	local unit = template_data.unit
	local session, id = template_context.game_session, template_data.game_object_id

	if not unit or not session or not id or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local breed = _breed(unit)

	if breed and breed.name == T.net_loss_breed then
		s3.mm[#s3.mm + 1] = { unit = unit, t = clock, session = session, id = id, data = template_data }
	end
end

-- Swift: the net landed, or its shooter was stopped.
G3.net_down = function (template_data)
	for i = 1, #s3.mm do
		local net = s3.mm[i]

		if net.data == template_data and not net.stop then
			local _, local_unit = _local_rec()

			if local_unit then
				pcall(G3.net_sample, net, local_unit)
			end

			net.stop = clock
		end
	end
end

-- Swift: the game says the local player dodged a special.
G3.special_dodged = function (unit)
	local _, local_unit = _local_rec()

	if local_unit and unit == local_unit then
		s3.mm_sig[#s3.mm_sig + 1] = { t = clock }
	end
end

-- Swift: this enemy is holding the local player in its net. Kept on the net at once: kill matching clears dis_unit.
G3.net_caught = function (rec, unit)
	if rec ~= _local_rec() then
		return
	end

	for i = 1, #s3.mm do
		if s3.mm[i].unit == unit then
			s3.mm[i].caught = true
		end
	end
end

-- Swift: is one of the dodge sounds this net's. The sound does not name its enemy, so a net that caught us and passed at
-- the same moment may own it: then there must be a sound left for it too.
G3.net_dodged = function (net)
	local best, sounds, rivals = nil, 0, 0

	for i = 1, #s3.mm_sig do
		local sig = s3.mm_sig[i]
		local gap = math.abs(sig.t - net.pass_t)

		if not sig.used and gap <= T.swift_match then
			sounds = sounds + 1

			if not best or gap < math.abs(best.t - net.pass_t) then
				best = sig
			end
		end
	end

	for i = 1, #s3.mm do
		local other = s3.mm[i]

		if other.caught and math.abs((other.pass_t or other.stop or other.t) - net.pass_t) <= 2 * T.swift_match then
			rivals = rivals + 1
		end
	end

	if sounds > rivals then
		best.used = true

		return true
	end

	return false
end

-- Swift: per frame while a net is followed. One medal for each net.
G3.swift = function ()
	local mm = s3.mm
	local rec, local_unit = _local_rec()

	for i = #mm, 1, -1 do
		local net = mm[i]
		-- The last position can arrive just after the landing.
		local flying = not net.stop or clock - net.stop <= T.swift_match

		if flying and local_unit and not net.done then
			pcall(G3.net_sample, net, local_unit)
		end

		local landed = net.stop or net.t + T.swift_flight

		if not net.done and clock - landed >= T.swift_settle then
			net.done = true

			if net.mine then
				local close = net.pass_t ~= nil and net.near <= T.swift_reach
				local dodged = rec and close and not net.caught and G3.net_dodged(net)

				-- For checking in a real mission.
				mod:info("net aimed at us: %s, closest %.1f m, dodge sounds %d, caught %s, swift %s", net.pass_t and "flew past" or "stopped short", net.near or -1, #s3.mm_sig, net.caught and "yes" or "no", dodged and "yes" or "no")

				if dodged then
					_award(rec, "swift")
				end
			end
		end

		if net.done and clock - landed >= T.swift_keep then
			table.remove(mm, i)
		end
	end

	if #mm == 0 then
		s3.mm_sig = {}
	end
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

-- ---------------------------------------------------------------------------------------------------
-- v1.3 medals: Shock Therapy, Curb Stomp, By the Book, Cleansed, Eye for an Eye, Frag Out, Layup, Hazard Pay,
-- Efficient Usage (local player). State in s3; every entry point is pcall-guarded by its caller.
-- ---------------------------------------------------------------------------------------------------
G3.elec = {} -- profile name -> true / false (Shock Therapy), filled once per name

G3.is_electric = function (name)
	local known = G3.elec[name]

	if known ~= nil then
		return known
	end

	local electric = false

	if T.shock_exclude[name] or string.sub(name, 1, #T.shock_exclude_prefix) == T.shock_exclude_prefix then
		electric = false
	elseif T.shock_profiles[name] then
		electric = true
	elseif string.sub(name, 1, 10) == "powermaul_" and string.sub(name, 1, 13) ~= "powermaul_2h_" and string.sub(name, 1, 19) ~= "powermaul_explosion" then
		electric = true -- human / Arbites shock mauls (the Ogryn maul's "powermaul_2h_" and slam explosions are not)
	elseif string.find(name, "chain_light", 1, true) or string.find(name, "arc_chain", 1, true) then
		electric = true
	else
		if G3.dpt == nil then
			local ok, templates = pcall(require, "scripts/settings/damage/damage_profile_templates")

			G3.dpt = ok and type(templates) == "table" and templates or false
		end

		local p = G3.dpt and G3.dpt[name]

		if type(p) == "table" and (p.stagger_category == "electrocuted" or T.shock_types[p.damage_type]) then
			electric = true
		end
	end

	G3.elec[name] = electric

	return electric
end

-- A raw kill report of the local player (_on_raw_kill): Shock Therapy and Frag Out.
G3.raw5 = function (rec, profile)
	if G3.is_electric(profile) then
		local hit

		s3.sh_n, hit = _ring_hit(s3.sh_t, s3.sh_n, T.shock_count, T.shock_window, clock)

		if hit then
			_ring_clear(s3.sh_t, T.shock_count)
			_award(rec, "shock_therapy")
		end
	end

	-- Frag Out: only the blast profiles of the open group's template, inside its window, and never an ambiguous group.
	local template = T.frag_profiles[profile]

	if template and G3.frag_hook_ok and s3.fg_t and not s3.fg_amb and template == s3.fg_tpl and clock - s3.fg_t <= T.frag_window + T.frag_lag then
		s3.fg_n = s3.fg_n + 1

		if s3.fg_n >= T.frag_count and not s3.fg_done then
			s3.fg_done = true

			_award(rec, "frag_out")
		end
	end
end

-- Frag Out: an explosion (Explosion.create_husk_explosion hook). A local grenade blast opens a new group; a replica of
-- the same blast (same template, close in time and place) is ignored; another blast while a group is still open makes
-- the new group ambiguous, so it can never award.
G3.frag_blast = function (owner_unit, explosion_template, position)
	local name = owner_unit and type(explosion_template) == "table" and explosion_template.name

	if not name or not T.frag_templates[name] or not mission.active or mission.ended then
		return
	end

	local _, local_unit = _local_rec()

	if owner_unit ~= local_unit then
		return
	end

	local x, y, z = _xyz(position)
	local last_t = s3.fg_t

	if last_t and clock - last_t <= T.frag_blast_dedupe and s3.fg_tpl == name then
		local d = _distance(x, y, z, s3.fg_x, s3.fg_y, s3.fg_z)

		if d and d <= T.frag_replica_dist then
			return
		end
	end

	s3.fg_amb = last_t ~= nil and clock - last_t <= T.frag_window + T.frag_lag
	s3.fg_t = clock
	s3.fg_tpl = name
	s3.fg_x, s3.fg_y, s3.fg_z = x, y, z
	s3.fg_n = 0
	s3.fg_done = false
end

-- Curb Stomp: a damaging hit by any player on a living elite / special / monster.
G3.curb_hit = function (rec, unit, damage)
	local entry = s3.cs[unit]

	if not entry then
		entry = { last = clock, by = {} }
		s3.cs[unit] = entry
	end

	entry.last = clock
	entry.by[rec] = (entry.by[rec] or 0) + damage

	-- M10: a local hit disqualifies for this enemy's whole life (the sweep keeps the entry while it is alive).
	if rec.is_local then
		entry.lh = true
	end
end

-- A paired kill (any player). Called from _kill after G3.kill4.
G3.kill5 = function (k, tags)
	local rec, unit, t = k.rec, k.unit, k.t

	if not unit then
		return
	end

	local cs, eye_t, lu_t = s3.cs[unit], s3.eye[unit], s3.lu[unit]

	s3.cs[unit] = nil
	s3.eye[unit] = nil
	s3.lu[unit] = nil

	if not rec or not rec.is_local then
		return
	end

	-- M21: every medal below needs this exact enemy (its marks are cleared above either way).
	if k.ambig then
		return
	end

	-- Eye for an Eye: this minion's ranged attack hurt us within eye_window seconds.
	if eye_t and t >= eye_t and t - eye_t <= T.eye_window then
		_award(rec, "eye_for_an_eye")
	end

	-- Layup: a teammate pushed / shouted at / blasted this elite or specialist within layup_window seconds.
	if _counted_tags(tags) and lu_t and t >= lu_t and t - lu_t <= T.layup_window then
		_award(rec, "layup")
	end

	if not tags then
		return
	end

	-- Curb Stomp: no earlier damage from us (the killing report itself is never added), and other players dealt at least
	-- curb_share of its max health.
	if cs and (tags.elite or tags.special or tags.monster) then
		local mine = cs.by[rec] or 0

		if mine <= 0 then
			local others = 0

			for r, d in pairs(cs.by) do
				if r ~= rec then
					others = others + d
				end
			end

			local max_health = k.max_health or boss_max[unit]

			if type(max_health) == "number" and max_health > 0 and others >= T.curb_share * max_health then
				_award(rec, "curb_stomp")
			end
		end
	end

	-- Hazard Pay: a special killed while we stood in fire / gas: the kill report time lies inside one of the kept
	-- in-liquid intervals (only the poll interval as grace at either end).
	if tags.special and G3.hazard_ok ~= false then
		local grace = T.hazard_poll

		for i = 1, T.hazard_intervals do
			if s3.hz_from[i] - grace <= t and t <= s3.hz_to[i] + grace then
				_award(rec, "hazard_pay")

				break
			end
		end
	end
end

-- By the Book: per frame from _sample_state (local player; not in shooting range / training grounds / prologue). A down /
-- dead / hogtied / netted state, a death (downs / deaths counters) or a new unit (respawn) restarts the streak; it starts
-- counting again once the player is up.
G3.book = function (rec, down)
	if T.book_exclude_modes[mission.mode] then
		return
	end

	local state = rec.c_state and rec.c_state.state_name

	if not state then
		return
	end

	s3.bk_seen = true

	down = down or T.book_down_states[state] or false

	if down then
		s3.bk_ever = true
	end

	local downs = rec.downs + rec.deaths

	if down or s3.bk_unit ~= rec.unit or s3.bk_downs ~= downs then
		s3.bk_unit = rec.unit
		s3.bk_downs = downs
		s3.bk_t = not down and clock or nil

		return
	end

	if s3.bk_t == nil then
		s3.bk_t = clock

		return
	end

	if not s3.bk_done and clock - s3.bk_t >= T.by_the_book_seconds then
		s3.bk_done = true

		_award_once(rec, "by_the_book")
	end
end

-- Cleansed: per frame from _sample_health (local player), before prev_perm is updated.
G3.cleanse = function (rec, health_extension, permanent)
	local state = rec.c_state and rec.c_state.state_name

	if rec.was_down or T.cleanse_bad_states[state] then
		s3.cb_t = clock
		s3.cp = nil

		return
	end

	local prev = rec.prev_perm

	if not prev or permanent >= prev or clock - s3.cb_t <= T.cleanse_block then
		return
	end

	-- Medicae station: only a successful use suppresses (hook time; the sampled interaction template only as a backup
	-- when the station hook is missing).
	if clock - s3.st_t <= T.cleanse_station then
		return
	end

	if not G3.station_hook_ok and rec.int_tpl == "health_station" and rec.int_t and clock - rec.int_t <= T.cleanse_station then
		return
	end

	local max_wounds = health_extension:max_wounds() or 0
	local wound_max = health_extension:wound_max_health() or 0

	if max_wounds > 0 and wound_max > 0 and prev - permanent >= wound_max / max_wounds - T.cleanse_tolerance then
		s3.cp = s3.cp or clock
		s3.cp_unit = rec.unit
	end
end

-- Cleansed confirm: cleanse_confirm seconds after the drop, same unit, no down seen since cleanse_block before it.
G3.cleanse_confirm = function ()
	local pending = s3.cp

	if not pending or clock - pending < T.cleanse_confirm then
		return
	end

	s3.cp = nil

	local rec = _local_rec()

	if rec and rec.unit == s3.cp_unit and not rec.was_down and s3.cb_t < pending - T.cleanse_block then
		_award(rec, "cleansed")
	end
end

-- Efficient Usage, before the original HealthStationInteraction.stop: the local player's health, or nil (not ours).
G3.station_pre = function (interactor_unit)
	if not mission.active or mission.ended or not mod:is_enabled() then
		return nil
	end

	local rec, local_unit = _local_rec()

	if not rec or interactor_unit ~= local_unit or not rec.health_ext then
		return nil
	end

	s3.eu = nil

	return rec.health_ext:current_health()
end

-- Efficient Usage, after the original stop. Host / solo (interactor_is_server): the heal was applied inside the call, so
-- after - before is exactly the station heal. Client: watch for the first synced health jump.
G3.station_post = function (interactor_unit, result, interactor_is_server, before)
	if result ~= "success" then
		return
	end

	local rec, local_unit = _local_rec()
	local health_extension = rec and rec.health_ext

	if not health_extension or interactor_unit ~= local_unit then
		return
	end

	s3.st_t = clock

	local after = health_extension:current_health() or 0

	if interactor_is_server then
		local max_health = health_extension:max_health() or 0

		if max_health > 0 and after - before >= T.efficient_fraction * max_health then
			_award(rec, "efficient_usage")
		end

		return
	end

	s3.eu = { unit = rec.unit, ext = health_extension, prev = after, watch = clock }
end

-- Efficient Usage watch (client): the first health rise after the stop is the station heal. Expiry is tested first.
G3.station_watch = function ()
	local eu = s3.eu

	if not eu then
		return
	end

	local rec = _local_rec()

	if not G3.station_hook_ok or not rec or rec.unit ~= eu.unit or rec.health_ext ~= eu.ext or rec.was_down or clock - eu.watch > T.efficient_watch then
		s3.eu = nil

		return
	end

	local now = eu.ext:current_health() or 0

	if now > eu.prev then
		s3.eu = nil

		local max_health = eu.ext:max_health() or 0

		if max_health > 0 and now - eu.prev >= T.efficient_fraction * max_health then
			_award(rec, "efficient_usage")
		end

		return
	end

	eu.prev = now
end

-- Hazard Pay: every hazard_poll seconds, is an in-liquid fire / gas buff on the local player?
G3.hazard = function ()
	local _, unit = _local_rec()
	local buff_extension = unit and ScriptUnit.has_extension(unit, "buff_system")
	local buffs = buff_extension and buff_extension:buffs()
	local inside = false

	if buffs then
		local list = T.hazard_buffs

		for i = 1, #buffs do
			local buff = buffs[i]

			if buff and list[buff:template_name()] then
				inside = true

				break
			end
		end
	end

	if inside then
		if not s3.hz_on then
			s3.hz_on = true
			s3.hz_i = s3.hz_i % T.hazard_intervals + 1
			s3.hz_from[s3.hz_i] = clock
		end

		s3.hz_to[s3.hz_i] = clock
	else
		s3.hz_on = false
	end
end

-- v1.4 ---------------------------------------------------------------------------------------------

-- Bonk: health of every enemy big enough for it, one record per spawn: max = full health, est = damage it certainly or
-- probably took (every seen hit is added, a synced reading can raise it, never lower it), read_t = last synced reading.
-- Every change is kept in a ring (s = order, e = est, r = read_t), so a kill paired late still sees the moment before it.
G3.hp = setmetatable({}, { __mode = "k" })

G3.hp_push = function (h)
	local i = h.n % T.bonk_ring + 1

	h.n = h.n + 1
	h.s[i], h.e[i], h.r[i] = G3.next_seq(), h.est, h.read_t

	return h.s[i]
end

-- Any damaging report the enemy survived, from anyone. One that arrives after the death shows that the health left
-- before the killing blow is not known: no Bonk for that kill (late).
G3.hp_hit = function (h, damage)
	if h.dead_seq then
		h.late = true

		return
	end

	h.est = (h.est or 0) + damage

	if h.max then
		h.hit_seq = G3.hp_push(h)
	end

	h.any_hit = h.max and h.hit_seq or G3.next_seq()
end

G3.hp_read = function (unit)
	return ScriptUnit.has_extension(unit, "health_system"):damage_taken()
end

G3.hp_poll = function ()
	for unit, h in pairs(G3.hp) do
		if not Unit.alive(unit) then
			G3.hp[unit] = nil
		elseif not h.dead_seq then
			if not h.max then
				local max = _safe_max_health(unit)

				if max and max < T.bonk_damage then
					G3.hp[unit] = nil
				elseif max then
					h.max, h.est, h.n, h.s, h.e, h.r = max, h.est or 0, 0, {}, {}, {}
				end
			end

			if h.max then
				local ok, taken = pcall(G3.hp_read, unit)

				-- A full reading is the finishing hit itself: the reading before it is the one that counts.
				if ok and type(taken) == "number" and taken >= 0 and taken < h.max then
					if h.last and taken < h.last - T.bonk_heal then
						h.healed = true
					end

					h.last = taken
					h.est = math.max(h.est, taken)
					h.read_t = clock

					G3.hp_push(h)
				end
			end
		end
	end
end

-- The enemy died: nothing after this changes its record.
G3.hp_dead = function (unit)
	local h = G3.hp[unit]

	if h and not h.dead_seq then
		h.dead_seq = G3.next_seq()
	end

	return h
end

-- Health left just before `seq` (a report from time t). nil = no proof.
G3.hp_left = function (h, seq, t)
	if not h or not h.max or h.healed then
		return nil
	end

	for back = 1, math.min(h.n, T.bonk_ring) do
		local i = (h.n - back) % T.bonk_ring + 1

		if h.s[i] < seq then
			local age = h.r[i] and t - h.r[i]

			return age and age >= 0 and age <= T.bonk_fresh and h.max - h.e[i] or nil
		end
	end

	return nil
end

-- Bonk: a melee hit of the local player the enemy survived. Its damage is exact.
G3.bonk_hit = function (rec, unit, breed, damage, atype, result, profile)
	if atype ~= MELEE or result ~= "damaged" or damage < T.bonk_damage or not profile or T.bonk_reject[profile] or credited[unit] then
		return
	end

	local health_alive = rawget(_G, "HEALTH_ALIVE")
	local max = _safe_max_health(unit)
	local h = G3.hp[unit]

	if health_alive and not health_alive[unit] or not max or max <= damage or h and (h.dead_seq or h.bonked) then
		return
	end

	-- A scripted death is reported as an ordinary hit (attack.lua:554), so it needs the same proof as a kill.
	if breed.has_scripted_death_sequence then
		local left = h and h.hit_seq and G3.hp_left(h, h.hit_seq, clock)

		if not left or left < T.bonk_damage then
			return
		end
	end

	if not h then
		h = {}
		G3.hp[unit] = h
	end

	h.bonked = true

	_award(rec, "bonk")
end

-- Bonk: a melee kill counts only the health that was left. No fresh reading from before it: no medal.
G3.bonk_kill = function (k)
	local h = k.hp

	if k.atype ~= MELEE or k.ambig or k.swap or not h or h.bonked or not k.profile or T.bonk_reject[k.profile] then
		return
	end

	-- A hit between the kill report and the death, or after the death: what was left is not known.
	if h.late or h.any_hit and h.any_hit > k.seq then
		return
	end

	local left = G3.hp_left(h, math.min(k.seq, h.dead_seq or math.huge), k.t)

	if left and k.max_health then
		left = left - math.max(h.max - k.max_health, 0)
	end

	if left and math.min(k.damage or 0, left) >= T.bonk_damage then
		h.bonked = true

		_award(k.rec, "bonk")
	end
end

-- Frag Out / Grenadier (v1.8.0): the fire an own fire grenade leaves. A kill counts only while exactly one own pool can
-- burn at the time of its report: the report does not say which fire it was.
-- dist: from the player to the blast, nil when not known.
G3.pool_open = function (dist)
	local keep = T.pool_life + T.frag_lag + T.match_window + T.match_settle + 1

	for _, list in ipairs({ s3.pools, s3.traps }) do
		for i = #list, 1, -1 do
			if clock - list[i].t > keep then
				table.remove(list, i)
			end
		end
	end

	local cross = false

	for _, hit_t in ipairs(s3.fire_hits) do
		cross = cross or G3.same_throw(hit_t, clock)
	end

	s3.pools[#s3.pools + 1] = { t = clock, n = 0, el = 0, done = false, gdone = false, dist = dist, cross = cross }
end

-- Cross Mapped: can a direct hit of a fire grenade and a blast be the same throw?
G3.same_throw = function (hit_t, blast_t)
	return hit_t >= blast_t - T.cross_fuse and hit_t <= blast_t + T.frag_lag
end

-- Cross Mapped: a direct fire grenade hit from far enough at t. True when the fire of that throw already gave the medal;
-- if not, that fire can no longer give it. The blast may still be to come (G3.pool_open looks at fire_hits).
G3.cross_fire = function (t)
	local given = false

	for _, pool in ipairs(s3.pools) do
		given = given or pool.cross and G3.same_throw(t, pool.t)
	end

	if given then
		return true
	end

	for _, pool in ipairs(s3.pools) do
		pool.cross = pool.cross or G3.same_throw(t, pool.t)
	end

	local hits = s3.fire_hits

	for i = #hits, 1, -1 do
		if clock - hits[i] > T.cross_fuse then
			table.remove(hits, i)
		end
	end

	hits[#hits + 1] = t

	return false
end

-- sure: no other player's report or death could have made this pairing.
G3.pool_kill = function (rec, t, elite, sure)
	-- Off where players can carry fire traps (Expeditions), and where the mode is not known.
	if not mission.mode or T.pool_off_modes[mission.mode] then
		return
	end

	local life = T.pool_life + T.frag_lag
	local open

	for i = 1, #s3.traps do
		if t >= s3.traps[i].t and t - s3.traps[i].t <= life then
			return
		end
	end

	for i = 1, #s3.pools do
		local pool = s3.pools[i]

		if t >= pool.t and t - pool.t <= life then
			if open then
				return
			end

			open = pool
		end
	end

	if not open then
		return
	end

	-- Cross Mapped: where the grenade went off counts, not where the player is when the enemy burns to death.
	if sure and open.dist and open.dist >= T.cross_mapped_distance and not open.cross then
		open.cross = true

		_award(rec, "cross_mapped", open.dist)
	end

	open.n = open.n + 1

	if open.n >= T.pool_count and not open.done then
		open.done = true

		_award(rec, "frag_out")
	end

	if elite then
		open.el = open.el + 1

		if open.el >= T.grenadier_kills and not open.gdone then
			open.gdone = true

			_award(rec, "grenadier")
		end
	end
end

-- Grenadier: grenade and blitz kills are grouped in the order their reports arrived. A kill waits while an older report
-- of the same kind is still being paired (force = mission end: nothing more can come).
G3.gren_settle = function (force)
	for route = 1, 3 do
		local list, group = s3.gq[route], s3.gg[route]
		local profiles = route == 1 and T.grenade_profiles or route == 2 and T.blitz_profiles or T.knife_profiles
		local window = route == 1 and T.grenade_window or T.frag_window + T.frag_lag

		while list[1] do
			local kill = list[1]
			local wait = false

			for i = 1, force and 0 or #reports do
				local report = reports[i]

				if report.rec == kill.rec and profiles[report.profile] and (report.t < kill.t or report.t == kill.t and report.seq < kill.seq) then
					wait = true

					break
				end
			end

			if wait then
				break
			end

			table.remove(list, 1)

			if group and kill.t - group.t > window then
				group.t, group.n, group.done = kill.t, 0, false
			end

			if not group then
				-- Throwing knives: any 3 within the window, each kill used once.
				if _window_add(s3.kn, T.grenadier_kills, T.knife_window, kill.t) then
					_list_clear(s3.kn)
					_award(kill.rec, "grenadier")
				end
			elseif kill.ok then
				group.n = group.n + 1

				if group.n >= T.grenadier_kills and not group.done then
					group.done = true

					_award(kill.rec, "grenadier")
				end
			end
		end
	end
end

-- Quick Draw: "ranged" or "melee" for a kill with a gun or a melee weapon, nil for everything else.
G3.draw_type = function (k)
	local profile = k.profile
	local kind = k.atype == RANGED and "ranged" or k.atype == MELEE and "melee" or nil

	if not kind or not profile then
		return nil
	end

	if T.draw_reject[profile] or T.grenade_profiles[profile] or T.blitz_profiles[profile] or T.barrel_profiles[profile] then
		return nil
	end

	if _g3_dot(profile) or string.find(profile, "companion", 1, true) then
		return nil
	end

	return kind
end

-- Quick Draw: the oldest unused kill of the other kind within draw_window; both are used up.
G3.draw_step = function (kill)
	local rec = kill.rec
	local draw = rec.draw

	if not draw then
		draw = { ranged = {}, melee = {} }
		rec.draw = draw
	end

	local other = kill.draw == "ranged" and draw.melee or draw.ranged

	for _, list in pairs(draw) do
		while list[1] and kill.t - list[1] > T.draw_window + 0.000001 do -- the clock adds up frames: exactly 5 s can read 5.00000000000007
			table.remove(list, 1)
		end
	end

	if other[1] then
		table.remove(other, 1)
		_award(rec, "quick_draw")
	else
		local list = draw[kill.draw]

		list[#list + 1] = kill.t
	end
end

-- Disabled Disablers: one of each type, then the set starts again empty. Extra kills of a type are not saved.
G3.disabler_step = function (kill)
	local rec = kill.rec
	local set = rec.dis_set

	if not set then
		set = { n = 0 }
		rec.dis_set = set
	end

	if set[kill.dis] then
		return
	end

	set[kill.dis] = true
	set.n = set.n + 1

	if set.n >= T.disabler_count then
		rec.dis_set = nil

		_award(rec, "disabled_disablers")
	end
end

-- Both medals depend on the order of the kills. A kill waits while an older report of the same player is still being
-- paired (force = mission end); other players' kills go on.
G3.order_settle = function (force)
	local list = s3.oq
	local i = 1

	while list[i] do
		local kill = list[i]
		local wait = false

		for r = 1, force and 0 or #reports do
			local report = reports[r]

			if report.rec == kill.rec and (report.t < kill.t or report.t == kill.t and report.seq < kill.seq) then
				wait = true

				break
			end
		end

		if wait then
			i = i + 1
		else
			table.remove(list, i)

			if kill.draw then
				G3.draw_step(kill)
			end

			if kill.dis then
				G3.disabler_step(kill)
			end
		end
	end
end

-- From _kill, every player. swap, rival: this enemy may be another player's kill, so it is left out.
G3.order_kill = function (k, elite, breed_name)
	if not elite or k.swap or k.rival then
		return
	end

	local draw, dis = G3.draw_type(k), T.disabler_types[breed_name]

	if not draw and not dis then
		return
	end

	local list = s3.oq
	local at = #list + 1

	while at > 1 and (list[at - 1].t > k.t or list[at - 1].t == k.t and list[at - 1].seq > k.seq) do
		at = at - 1
	end

	table.insert(list, at, { rec = k.rec, t = k.t, seq = k.seq, draw = draw, dis = dis })

	G3.order_settle()
end

-- A paired kill of the local player by a grenade, a blitz, a throwing knife or an own fire (from _kill).
G3.blitz_kill = function (k, tags)
	local rec, profile, t = k.rec, k.profile, k.t
	-- swap, rival: this enemy may be another player's kill.
	local elite = _counted_tags(tags) and not k.swap and not k.rival

	-- Any grenade kill opens a grenade group, but a blitz group opens with its first elite or specialist.
	local route = T.grenade_profiles[profile] and 1 or elite and (T.blitz_profiles[profile] and 2 or T.knife_profiles[profile] and 3)

	if route then
		local list = s3.gq[route]
		local at = #list + 1

		while at > 1 and (list[at - 1].t > t or list[at - 1].t == t and list[at - 1].seq > k.seq) do
			at = at - 1
		end

		table.insert(list, at, { rec = rec, t = t, seq = k.seq, ok = elite })

		G3.gren_settle()
	end

	if profile == T.pool_profile then
		G3.pool_kill(rec, t, elite, not k.swap and not k.rival)
	end
end

-- Valiant: a health / toughness loss (or no proof there was none). Kills up to now can never join a later streak.
G3.valiant_loss = function ()
	if clock > s3.v_loss then
		s3.v_loss = clock
	end

	if #s3.vk > 0 then
		_list_clear(s3.vk)
	end

	s3.v_cand = nil
end

-- Valiant: one confirmed local kill (report time t). A full streak waits in v_cand for G3.valiant_commit.
G3.valiant_kill = function (rec, t)
	if rec.was_down or t <= s3.v_loss then
		return
	end

	if _window_add(s3.vk, T.valiant_kills, T.valiant_window, t) and not s3.v_cand then
		s3.v_cand = { rec = rec, t = clock }
	end
end

-- Valiant: per frame after the player readings. Award once valiant_settle s passed and both readings were clean
-- after the streak was found (a loss in between cleared v_cand).
G3.valiant_commit = function ()
	local cand = s3.v_cand

	-- M10: both clean readings must come from this update (a stale reading from an earlier frame is not enough).
	if clock - cand.t >= T.valiant_settle and s3.v_hs > cand.t and s3.v_ts > cand.t and s3.v_hs == clock and s3.v_ts == clock then
		s3.v_cand = nil

		_list_clear(s3.vk)
		_award(cand.rec, "valiant")
	end
end

-- A paired kill (any player). Called from _kill after G3.kill5.
G3.kill6 = function (k, tags, breed_name)
	local rec, unit, t = k.rec, k.unit, k.t
	local co_t

	if unit then
		co_t = s3.co[unit]
		s3.co[unit] = nil
	end

	if not rec or not rec.is_local then
		return
	end

	-- The rest need this exact enemy: no kill whose pairing another death or report could have made.
	if k.ambig then
		return
	end

	-- Valiant: every confirmed local kill counts. M10: after the ambiguity check, so an ambiguous pairing never counts.
	local ok_va, err_va = pcall(G3.valiant_kill, rec, t)

	if not ok_va then
		_log_error_once("valiant", err_va)
	end

	-- Denied: a bomber we watched from its spawn (well after our unit first appeared) with no grenade so far.
	-- Decided in G3.denied_settle after denied_settle s (late grenades still veto).
	if unit and breed_name and T.denied_breeds[breed_name] and G3.denied_hook and not s3.denied_off then
		local born = s3.born[unit]

		if born and born - s3.t0 > T.denied_join_grace and not s3.thrown[unit] then
			local dn = s3.dn

			dn[#dn + 1] = { rec = rec, unit = unit, born = born, t = clock }
		end
	end

	-- Can Opener: our shove / direct hit made contact with this Bulwark within can_opener_window s before the kill.
	if unit and co_t and breed_name == T.can_opener_breed and t >= co_t and t - co_t <= T.can_opener_window then
		_award(rec, "can_opener")
	end

	G3.bonk_kill(k)

	if not tags then
		return
	end

	-- Juiced: decided against the stimm intervals once a poll at or after the kill's report time has run.
	if (tags.special or tags.elite) and not s3.juiced_off then
		local jq = s3.jq

		jq[#jq + 1] = { rec = rec, t = t }

		G3.juice_settle()
	end
end

-- Denied: a grenade projectile was built (ProjectileFxExtension.init hook). Recorded in any state: a missed throw
-- would wrongly mean "denied". An unknown owner blocks every bomber spawned before it.
G3.on_throw = function (init_data)
	local name = init_data and init_data.projectile_template_name

	if not name or not T.denied_projectiles[name] then
		return
	end

	local owner = init_data.owner_unit

	if owner then
		s3.thrown[owner] = s3.thrown[owner] or clock
		s3.th_last[owner] = clock

		G3.ow_thrown(owner)
	else
		s3.th_anon = clock
	end
end

-- Denied: a bomber was built (MinionFxExtension.init hook, host and clients; minion_unit_template.lua:112, 417).
G3.on_born = function (unit, init_data)
	local breed = init_data and init_data.breed

	-- M10: count every minion build. denied_burst_count builds within denied_burst_window s is a join / load burst (the
	-- game copying in units that already existed), so their history is unknown: born = false, never Denied.
	local bu = s3.bu

	bu[#bu + 1] = clock

	while bu[1] and clock - bu[1] > T.denied_burst_window do
		table.remove(bu, 1)
	end

	if #bu >= T.denied_burst_count then
		s3.bu_last = clock

		for u, b in pairs(s3.born) do
			if b and clock - b <= T.denied_burst_window then
				s3.born[u] = false
			end
		end
	end

	if unit and type(breed) == "table" and T.denied_breeds[breed.name] then
		local _, local_unit = _local_rec()
		local burst = s3.bu_last and clock - s3.bu_last <= T.denied_burst_window

		-- M10: also unknown when we have no unit yet (still joining / loading in).
		if burst or not local_unit then
			s3.born[unit] = false
		else
			s3.born[unit] = clock
		end
	end
end

-- Denied: per frame while checks wait. Award when still no grenade from that bomber and no unknown-owner grenade since
-- it spawned.
G3.denied_settle = function ()
	local dn = s3.dn

	for i = #dn, 1, -1 do
		local p = dn[i]

		if clock - p.t >= T.denied_settle then
			table.remove(dn, i)

			local anon = s3.th_anon

			-- M12: the birth must still be the same known one (a later join / load burst sets it to false).
			local still = type(p.born) == "number" and s3.born[p.unit] == p.born

			if still and G3.denied_hook and not s3.denied_off and not s3.thrown[p.unit] and not (anon and anon >= p.born) then
				_award(p.rec, "denied")
			end
		end
	end
end

-- Bomb Squad: per frame while checks wait. The windup must have a known stop after its start, cut short of a throw, and
-- the kill no later than bomb_squad_grace s after it. A Dreg grenade since the windup began is a throw.
G3.bomb_settle = function ()
	local bsq = s3.bsq

	for i = #bsq, 1, -1 do
		local p = bsq[i]

		if clock - p.at >= T.bomb_squad_settle then
			table.remove(bsq, i)

			local entry = p.entry
			local stop = entry.stop
			-- M10: the queued windup must still be this unit's current one, or no award.
			local current = s3.gb[p.unit] == entry

			if current then
				s3.gb[p.unit] = nil
			end

			-- M10: the stop must fall from bomb_squad_stop_lag s after the kill up to bomb_squad_grace s before it.
			local gap = stop and p.t - stop

			if current and stop and stop >= entry.t and stop - entry.t < T.bomb_squad_throw and gap >= -T.bomb_squad_stop_lag and gap <= T.bomb_squad_grace then
				-- M10: a grenade from this unit (Scab or Dreg; a Scab's death drop included) or from an unknown owner since
				-- this windup began is a throw: no award. Needs the Denied hooks working.
				local last, anon = s3.th_last[p.unit], s3.th_anon
				local ok = G3.denied_hook and not s3.denied_off and not (last and last >= entry.t) and not (anon and anon >= entry.t)

				if ok then
					_award(p.rec, "bomb_squad")
				end
			end
		end
	end
end

-- Beacon: is this a Lights Out mission. Cached only once the circumstance is known (M9).
G3.dark = function ()
	if s3.dark == nil then
		local ok, known, dark = pcall(G3.darkness_known)

		if not ok or not known then
			return false
		end

		s3.dark = dark and true or false
	end

	return s3.dark
end

-- Beacon: the local player started one more fire.
G3.beacon = function ()
	if s3.bc_done or not mission.active or mission.ended or not mod:is_enabled() or not G3.dark() then
		return
	end

	local rec = _local_rec()

	if not rec then
		return
	end

	s3.bc_n = s3.bc_n + 1

	if s3.bc_n >= T.beacon_fires then
		s3.bc_done = true

		_award(rec, "beacon")
	end
end

-- Beacon: an explosion (create_husk_explosion hook). Our own fire grenade blast; a repeat within frag_blast_dedupe s
-- and frag_replica_dist m (or with no position) of ANY recent own fire blast is the same blast (A / B / A replicas).
G3.fire_blast = function (owner_unit, explosion_template, position)
	local name = owner_unit and type(explosion_template) == "table" and explosion_template.name

	local trap = name == T.pool_trap

	if name ~= T.beacon_grenade and not trap or not mission.active or mission.ended then
		return
	end

	local _, local_unit = _local_rec()

	if owner_unit ~= local_unit then
		return
	end

	if trap then
		s3.traps[#s3.traps + 1] = { t = clock }

		return
	end

	local x, y, z = _xyz(position)
	local list = s3.bc_list

	for i = #list, 1, -1 do
		local b = list[i]

		if clock - b.t > T.frag_blast_dedupe then
			table.remove(list, i)
		else
			local d = _distance(x, y, z, b.x, b.y, b.z)

			if d == nil or d <= T.frag_replica_dist then
				return
			end
		end
	end

	list[#list + 1] = { t = clock, x = x, y = y, z = z }

	G3.pool_open(_distance(x, y, z, _unit_xyz(local_unit)))
	G3.beacon()
end

-- Beacon: a hit report on a hazard prop, from anyone (from _on_attack_result on Lights Out missions).
G3.barrel_hit = function (unit, attacking_unit)
	if not ScriptUnit.has_extension(unit, "hazard_prop_system") then
		return
	end

	local _, local_unit = _local_rec()
	local list = s3.ph[unit]

	if not list then
		list = {}
		s3.ph[unit] = list
	end

	list[#list + 1] = { t = clock, mine = attacking_unit ~= nil and attacking_unit == local_unit }
end

-- Beacon: HazardPropExtension.set_current_state (clients by rpc_hazard_prop_set_state). Only idle -> triggered lights
-- the fuse; decided in G3.barrel_settle once every hit report around it has arrived.
G3.barrel_state = function (ext, old_state, state)
	if old_state ~= "idle" or state ~= "triggered" or not mission.active or mission.ended then
		return
	end

	local unit = ext._unit

	if not unit or s3.bar[unit] or ext:content() ~= "fire" then
		return
	end

	s3.bar[unit] = true

	if not G3.dark() then
		return
	end

	-- M10: only when the server's own add_damage (hazard_prop_extension.lua:243-264) lit this fuse for the local
	-- player's unit, seen in our add_damage wrap (host / solo only; a client cannot tell who lit it, so no award).
	local _, local_unit = _local_rec()

	if not (G3.b_in and rawget(ext, "_is_server") and local_unit ~= nil and G3.b_att == local_unit) then
		return
	end

	local bp = s3.bp

	bp[#bp + 1] = { unit = unit, t = clock }
end

-- Beacon: per frame while lit barrels wait. Ours only when a local hit report and no other report on that barrel fall
-- within beacon_barrel_window s of the trigger.
G3.barrel_settle = function ()
	local bp, window = s3.bp, T.beacon_barrel_window

	-- M10: a broken barrel hook may have hidden a rival hit, so nothing waiting is decided.
	if not G3.barrel_hook or s3.barrel_off then
		s3.bp = {}

		return
	end

	for i = #bp, 1, -1 do
		local p = bp[i]

		if clock - p.t > window then
			table.remove(bp, i)

			local mine, other = false, false
			local list = s3.ph[p.unit]

			if list then
				for j = 1, #list do
					local h = list[j]

					if math.abs(h.t - p.t) <= window then
						if h.mine then
							mine = true
						else
							other = true
						end
					end
				end
			end

			if mine and not other then
				G3.beacon()
			end
		end
	end
end

-- Juiced: every hazard_poll seconds. Each stimm buff on the local player is its own interval [first seen, last seen];
-- a buff that is gone (or an unreadable poll) closes its interval for good.
G3.juice = function ()
	local _, unit = _local_rec()
	local buff_extension = unit and ScriptUnit.has_extension(unit, "buff_system")
	local buffs = buff_extension and buff_extension:buffs()
	local apps = s3.ja

	if buffs then
		local seen = s3.j_seen
		local list = T.juiced_buffs

		for i = 1, #buffs do
			local buff = buffs[i]

			if buff and list[buff:template_name()] then
				local app = apps[buff]

				if not app then
					app = { from = clock, last = clock, open = true }
					apps[buff] = app
				elseif app.open then
					app.last = clock
				end

				seen[buff] = true
			end
		end

		for buff, app in pairs(apps) do
			if not seen[buff] then
				app.open = false
			end
		end

		for buff in pairs(seen) do
			seen[buff] = nil
		end
	else
		for _, app in pairs(apps) do
			app.open = false
		end
	end

	s3.j_read = clock

	G3.juice_settle()

	for buff, app in pairs(apps) do
		if not app.open and clock - app.last > T.juiced_keep then
			apps[buff] = nil
		end
	end
end

-- Juiced: decide waiting elite / special kills whose report time a poll has covered. A kill inside any stimm interval
-- gives one medal, also when two stimms overlap.
G3.juice_settle = function ()
	local jq = s3.jq

	for i = #jq, 1, -1 do
		local q = jq[i]

		-- M10: only once a poll strictly after the kill has run; the kill must fall strictly inside an interval (a poll
		-- saw the buff before it and a later poll still saw it), so a same-tick read never decides it.
		if q.t < s3.j_read then
			table.remove(jq, i)

			local award = false

			for _, app in pairs(s3.ja) do
				if app.from < q.t and q.t < app.last then
					award = true
				end
			end

			if award then
				_award(q.rec, "juiced")
			end
		elseif clock - q.t > T.juiced_keep then
			table.remove(jq, i)
		end
	end
end

-- Doctor on Duty: a medicae crate deployable appeared (InteracteeExtension.init hook, host and clients).
G3.crate_spawned = function (unit, init_data)
	local context = init_data and init_data.override_context

	if unit and type(context) == "table" and context.description == T.doctor_crate_description then
		-- M10: where the local player stood when the crate appeared (fallback link when the placer cannot be read).
		local _, local_unit = _local_rec()
		local lx, ly, lz

		if local_unit then
			lx, ly, lz = _unit_xyz(local_unit)
		end

		local bx, by, bz = _unit_xyz(unit)
		local crate = { t = clock, mine = false, base = {}, healed = {}, n = 0, done = false, ver = nil, lx = lx, ly = ly, lz = lz, bx = bx, by = by, bz = bz }

		s3.mc[unit] = crate

		local hist = s3.mc_hist

		hist[#hist + 1] = crate
	end
end

-- Doctor on Duty (M10): the crate's placer from the server-side proximity extension
-- (medical_crate_deployable_unit_template.lua:66-72, side_relation_proximity_extension.lua:21-27). Returns the owner
-- unit, false when the server has the extension but no owner, or nil when this peer cannot tell (husk on a client).
G3.crate_owner = function (unit)
	local ext = ScriptUnit.has_extension(unit, "proximity_system")
	local context = ext and rawget(ext, "_proximity_context")

	if type(context) ~= "table" then
		return nil
	end

	return context.owner_unit_or_nil or false
end

-- Doctor on Duty: this teammate's health fraction while inside this crate's radius and no other medicae crate's
-- (nil = not counted right now).
G3.doctor_reading = function (rec, crate_unit, cx, cy, cz)
	if not _present(rec) or not rec.unit or not _alive(rec.unit) or rec.was_down or not rec.health_ext then
		return nil
	end

	local x, y, z = _unit_xyz(rec.unit)
	local d = x and _distance(x, y, z, cx, cy, cz)

	if not d or d > T.doctor_radius then
		return nil
	end

	for other in pairs(s3.mc) do
		if other ~= crate_unit then
			local ox, oy, oz = _unit_xyz(other)
			local od = ox and _distance(x, y, z, ox, oy, oz)

			if od == nil or od <= T.doctor_radius + 0.5 then
				return nil
			end
		end
	end

	return rec.health_ext:current_health_percent()
end

-- Doctor on Duty: per frame while medicae crates exist. Links our placement to its crate, then counts teammates whose
-- health rose inside its radius (baseline = lowest reading while inside; leaving resets it). One award per crate.
G3.doctor_update = function ()
	local crates = s3.mc

	for unit in pairs(crates) do
		if not Unit.alive(unit) then
			crates[unit] = nil
		end
	end

	-- M10: bind each crate by its verified placer where this peer can read it (host / solo). ver = true: decided by
	-- the placer; false: placer unknown here (client), only the strict placement link below can make it ours.
	local local_rec, local_unit = _local_rec()

	for unit, crate in pairs(crates) do
		if crate.ver == nil and local_unit then
			local ok_o, owner = pcall(G3.crate_owner, unit)

			if ok_o and owner ~= nil then
				crate.ver = true
				crate.mine = owner ~= false and owner == local_unit
			elseif ok_o then
				crate.ver = false
			else
				crate.ver = "err" -- M12: a failed read is no evidence either way: never ours
			end
		end
	end

	local place = s3.mc_place

	if place and clock - place.t > T.doctor_link_time then
		s3.mc_place = nil

		-- M10: an unverified crate is ours only if it appeared within doctor_link_fast s of our own placement and within
		-- doctor_link_dist m of where we stood, and no other unverified crate did. Otherwise it is skipped.
		-- M12: every crate that appeared in the window counts as a rival, even one already gone, unverified or with an
		-- unknown position (ver true = another player's crate on a host is not a rival for the link, it is decided).
		local found, count = nil, 0

		for _, crate in ipairs(s3.mc_hist) do
			-- M13: every unverified crate in the time window is a rival, wherever it is; distance is checked only after
			-- the uniqueness check below.
			if crate.ver ~= true and math.abs(crate.t - place.t) <= T.doctor_link_fast then
				found = crate
				count = count + 1
			end
		end

		local alive_crate = false

		if found then
			for _, crate in pairs(crates) do
				if crate == found then
					alive_crate = true
				end
			end
		end

		if count == 1 and alive_crate and found.ver == false and found.bx and found.lx then
			local d = _distance(found.bx, found.by, found.bz, found.lx, found.ly, found.lz)

			if d and d <= T.doctor_link_dist then
				found.mine = true
			end
		end
	end

	-- M12: forget crate records too old to matter for any placement link.
	local hist = s3.mc_hist

	for i = #hist, 1, -1 do
		if clock - hist[i].t > T.doctor_link_time + T.doctor_link_fast + 1 then
			table.remove(hist, i)
		end
	end

	if not local_rec then
		-- M10: no baseline survives a gap, so a rise measured across it never counts.
		for _, crate in pairs(crates) do
			if next(crate.base) then
				crate.base = {}
			end
		end

		return
	end

	for unit, crate in pairs(crates) do
		if crate.mine and not crate.done then
			local cx, cy, cz = _unit_xyz(unit)

			if not cx and next(crate.base) then
				crate.base = {} -- M10: crate position missing: start every baseline over
			end

			if cx then
				for _, rec in pairs(recs) do
					if not rec.is_local then
						local fraction = G3.doctor_reading(rec, unit, cx, cy, cz)
						local base = crate.base[rec]

						if fraction == nil then
							crate.base[rec] = nil
						elseif base == nil or fraction < base then
							crate.base[rec] = fraction
						elseif fraction - base > T.doctor_heal and not crate.healed[rec] then
							crate.healed[rec] = true
							crate.n = crate.n + 1

							if crate.n >= T.doctor_count then
								crate.done = true

								_award(local_rec, "doctor_on_duty")
							end
						end
					end
				end
			end
		end
	end
end

-- Jackpot: something broke. No more Jackpot awards this mission.
G3.jackpot_stop = function (err)
	s3.jp_off = true
	s3.jp, s3.jp_items = {}, {} -- M10: drop opens and pickups waiting to be decided
	s3.jc_opens, s3.jc_items = {}, {}

	_log_error_once("jackpot", err)
end

-- Jackpot: a pickup appeared (InteracteeExtension.init hook, host and clients). On the host its pickup_spawner_unit
-- is set right after the spawn (pickup_spawner_extension.lua:288-298), so it is read later in G3.jackpot.
G3.pickup_spawned = function (unit, is_server)
	local kind = unit and Unit.get_data(unit, "pickup_type")

	if not kind then
		return
	end

	if is_server then
		local items = s3.jp_items

		items[#items + 1] = { unit = unit, t = clock }
	elseif G3.jackpot_online and not T.jackpot_not_loot[kind] then
		local x, y, z = _unit_xyz(unit)

		if x then
			local items = s3.jc_items

			items[#items + 1] = { unit = unit, t = clock, x = x, y = y, z = z }
		end
	end
end

-- Jackpot online: a player swapped this item for another one and it was put down (PickupAnimationExtension).
G3.pickup_swapped = function (unit)
	local items = s3.jc_items

	for i = #items, 1, -1 do
		if items[i].unit == unit then
			items[i].out = true

			return
		end
	end
end

-- Jackpot online: the server says this interaction is over. Other players' chests are kept too, so their items are
-- never taken for ours.
G3.chest_confirmed = function (chest, interactor_unit, result)
	if result ~= "success" or not mission.active or mission.ended or not mod:is_enabled() or not chest or s3.jp_seen[chest] or not ScriptUnit.has_extension(chest, "chest_system") then
		return
	end

	local x, y, z = _unit_xyz(chest)

	if not x then
		return
	end

	local rec, local_unit = _local_rec()
	local opens = s3.jc_opens

	s3.jp_seen[chest] = true
	opens[#opens + 1] = { t = clock, x = x, y = y, z = z, rec = interactor_unit and interactor_unit == local_unit and rec or nil, n = 0, far = 0 }
end

-- Jackpot online: per frame while opens or pickups wait.
G3.jackpot_client = function ()
	local items, opens = s3.jc_items, s3.jc_opens

	for i = #items, 1, -1 do
		local item = items[i]

		if clock - item.t >= T.jackpot_settle then
			table.remove(items, i)

			local best, best_d, second_d

			for k = 1, #opens do
				local open = opens[k]

				if not item.out and item.t >= open.t - T.jackpot_before and item.t <= open.t + T.jackpot_after then
					local d = math.sqrt((item.x - open.x) ^ 2 + (item.y - open.y) ^ 2 + (item.z - open.z) ^ 2)

					if not best_d or d < best_d then
						best, best_d, second_d = open, d, best_d
					elseif not second_d or d < second_d then
						second_d = d
					end
				end
			end

			if best and best_d <= T.jackpot_reach and (not second_d or second_d - best_d >= T.jackpot_tie) then
				best.n = best.n + 1
				best.far = math.max(best.far, best_d)

				if best.rec and best.n == T.jackpot_need then
					_award(best.rec, "jackpot")
				end
			elseif best and best.rec then
				best.miss = math.min(best.miss or math.huge, best_d)
			end
		end
	end

	-- An open waits until the last item that could be its own has been decided.
	for i = #opens, 1, -1 do
		local open = opens[i]

		if clock - open.t > T.jackpot_after + T.jackpot_settle + 0.1 then
			table.remove(opens, i)

			if open.rec then
				mod:info("chest opened: %d items, farthest %.1f m, nearest left out %s, jackpot %s", open.n, open.far, open.miss and string.format("%.1f m", open.miss) or "none", open.n >= T.jackpot_need and "yes" or "no")
			end
		end
	end
end

-- Jackpot: ChestInteraction.stop. The server ran the open for the local player (interactor_is_server: the chest
-- spawned its pickups inside this call, chest_interaction.lua:7-14). Online this is only a prediction: not used.
G3.chest_opened = function (interactor_unit, unit_data_component, result, interactor_is_server)
	if not interactor_is_server or result ~= "success" or not mission.active or mission.ended or not mod:is_enabled() then
		return
	end

	local rec, local_unit = _local_rec()

	if not rec or interactor_unit ~= local_unit then
		return
	end

	local chest = unit_data_component and unit_data_component.target_unit

	-- M10: jp_seen remembers every chest we opened, so a retired record is never started again.
	if not chest or s3.jp[chest] or s3.jp_seen[chest] then
		return
	end

	s3.jp_seen[chest] = true
	s3.jp[chest] = { t = clock, rec = rec, n = 0, done = false }

	G3.jackpot()
end

-- Jackpot: per frame while opens or pickups wait. Each distinct pickup whose spawner is an opened chest counts once
-- for that chest; records and pickups expire after jackpot_window s.
G3.jackpot = function ()
	local items, opens, used = s3.jp_items, s3.jp, s3.jp_used

	-- M10: a broken hook means opens or pickups may be missing: nothing waiting is decided.
	if not G3.jackpot_hooks or s3.jp_off then
		s3.jp = {}
		s3.jp_items = {}

		return
	end

	for i = #items, 1, -1 do
		local item = items[i]
		local unit = item.unit
		local spawner = Unit.alive(unit) and Unit.get_data(unit, "pickup_spawner_unit")
		local record = spawner and opens[spawner]

		-- M10: both the pickup and the open must still be inside jackpot_window before the pickup counts.
		if record and (clock - item.t > T.jackpot_window or clock - record.t > T.jackpot_window) then
			record = nil
		end

		if record and not used[unit] then
			used[unit] = true

			table.remove(items, i)

			record.n = record.n + 1

			if record.n >= T.jackpot_need and not record.done then
				record.done = true

				_award(record.rec, "jackpot")
			end
		elseif clock - item.t > T.jackpot_window then
			table.remove(items, i)
		end
	end

	-- M10: retire finished and expired records (jp_seen keeps the chest from being counted again).
	for chest, record in pairs(opens) do
		if record.done or clock - record.t > T.jackpot_window then
			opens[chest] = nil
		end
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

	-- Show Stopper: kept credit_lifetime after the Rager is first seen dead, so a late-paired kill still sees the attack.
	for unit in pairs(s3.rg) do
		if not _alive(unit) then
			local dead_t = s3.rg_dead[unit]

			if not dead_t then
				s3.rg_dead[unit] = clock
			elseif clock - dead_t > T.credit_lifetime then
				s3.rg[unit] = nil
				s3.rg_dead[unit] = nil
			end
		end
	end

	local mine = s3.mine

	if mine and clock - (mine.first or mine.t) > (mine.first and T.mine_life or T.mine_armed) then
		s3.mine = nil
	end

	-- v1.3: kept long enough for late kill pairing, then dropped.
	for unit, t in pairs(s3.eye) do
		if clock - t > T.eye_window + T.match_window then
			s3.eye[unit] = nil
		end
	end

	for unit, t in pairs(s3.lu) do
		if clock - t > T.layup_window + T.match_window then
			s3.lu[unit] = nil
		end
	end

	for unit, entry in pairs(s3.cs) do
		local age = clock - entry.last

		if (age > T.curb_stale and not (entry.lh and _alive(unit))) or (age > T.credit_lifetime and not _alive(unit)) then
			s3.cs[unit] = nil
		end
	end

	-- v1.4: Denied / Bomb Squad marks kept credit_lifetime after the bomber is first seen dead.
	local th_dead = s3.th_dead

	for unit in pairs(s3.born) do
		if not th_dead[unit] and not _alive(unit) then
			th_dead[unit] = clock
		end
	end

	for unit in pairs(s3.thrown) do
		if not th_dead[unit] and not _alive(unit) then
			th_dead[unit] = clock
		end
	end

	for unit, dead_t in pairs(th_dead) do
		if clock - dead_t > T.credit_lifetime then
			s3.born[unit] = nil
			s3.thrown[unit] = nil
			s3.th_last[unit] = nil
			th_dead[unit] = nil
		end
	end

	for unit, t in pairs(s3.co) do
		if clock - t > T.can_opener_window + T.match_window then
			s3.co[unit] = nil
		end
	end

	-- Beacon: barrel hit reports older than any window still open.
	for unit, list in pairs(s3.ph) do
		for i = #list, 1, -1 do
			if clock - list[i].t > T.beacon_barrel_window * 4 then
				table.remove(list, i)
			end
		end

		if #list == 0 then
			s3.ph[unit] = nil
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

for _, template_name in ipairs(T.bomb_squad_templates) do
	-- Scab and (v1.4 fix) Dreg bomber grenade-in-hand effects (cultist_grenadier_actions.lua:307, 329).
	local grenade_template = EffectTemplates and EffectTemplates[template_name]

	if grenade_template and type(grenade_template.start) == "function" and type(grenade_template.stop) == "function" then
		local ok_start, err_start = pcall(mod.hook_safe, mod, grenade_template, "start", function (template_data)
			local ok, err = pcall(G3.grenadier, template_data, true)

			if not ok then
				_log_error_once("bomb squad", err)
			end

			G3.ow_signal(template_data, "grenade", true)
		end)

		if not ok_start then
			_log_error_once("bomb squad hook", err_start)
		end

		local ok_stop, err_stop = pcall(mod.hook_safe, mod, grenade_template, "stop", function (template_data)
			local ok, err = pcall(G3.grenadier, template_data, false)

			if not ok then
				_log_error_once("bomb squad", err)
			end

			G3.ow_signal(template_data, "grenade", false)
		end)

		if not ok_stop then
			_log_error_once("bomb squad hook", err_stop)
		end
	else
		_log_error_once("bomb squad hook", tostring(template_name) .. " template missing")
	end
end

do
	-- Blue 42: the Reaper's gun effect.
	local gun_template = EffectTemplates and EffectTemplates[T.blue_template]

	if gun_template and type(gun_template.start) == "function" and type(gun_template.stop) == "function" then
		for method, on in pairs({ start = true, stop = false }) do
			local ok_hook, err_hook = pcall(mod.hook_safe, mod, gun_template, method, function (template_data)
				local ok, err = pcall(G3.reaper_gun, template_data, on)

				if not ok then
					_log_error_once("blue 42", err)
				end

				G3.ow_signal(template_data, "gun", on)
			end)

			if not ok_hook then
				_log_error_once("blue 42 hook", err_hook)
			end
		end
	else
		_log_error_once("blue 42 hook", "Reaper gun template missing")
	end
end

do
	local net_template = EffectTemplates and EffectTemplates[T.net_loss_template]

	if net_template and type(net_template.start) == "function" then
		-- Swift shares the start hook; a problem there never touches Nothing New for the Collection.
		local function swift(f, ...)
			if not G3.swift_hooks or s3.mm_off then
				return
			end

			local ok, err = pcall(f, ...)

			if not ok then
				G3.swift_stop(err)
			end
		end

		local ok_start, err_start = pcall(mod.hook_safe, mod, net_template, "start", function (template_data, template_context)
			local ok, err = pcall(G3.net, template_data)

			if not ok then
				_log_error_once("net loss", err)
			end

			swift(G3.net_out, template_data, template_context)
		end)

		if not ok_start then
			_log_error_once("net loss hook", err_start)
		end

		local fx = CLASS.PlayerUnitFxExtension

		if fx and type(net_template.stop) == "function" then
			local ok_stop, err_stop = pcall(mod.hook_safe, mod, net_template, "stop", function (template_data)
				swift(G3.net_down, template_data)
			end)
			local ok_fx, err_fx = pcall(mod.hook_safe, mod, fx, "trigger_exclusive_wwise_event", function (self, event_name)
				if event_name == T.swift_sound and #s3.mm > 0 then
					swift(G3.special_dodged, self._unit)
				end
			end)

			G3.swift_hooks = ok_start and ok_stop and ok_fx

			if not G3.swift_hooks then
				_log_error_once("swift hook", err_stop or err_fx)
			end
		else
			_log_error_once("swift hook", "PlayerUnitFxExtension or the net's stop missing")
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
			local name = type(params) == "table" and params.name

			if name == T.sit_sound then
				local ok, err = pcall(G3.leap, params)

				if not ok then
					_log_error_once("sit", err)
				end
			end

			if name and (T.cow_windup_sounds[name] or T.cow_swing_sounds[name]) then
				-- v1.5 Cow Tipper: Crusher attack voice / swing.
				local ok, err = pcall(G3.cow_sound, params, name)

				if not ok then
					_log_error_once("cow tipper", err)
				end
			end

			if name and T.show_stopper_sounds[name] then
				-- v1.2 Show Stopper: a Rager's attack sound (other breeds' swings are dropped in G3.rager).
				local ok, err = pcall(G3.rager, params)

				if not ok then
					G3.rager_hook_ok = false -- attacks may be missed from now on: no more Show Stopper awards

					_log_error_once("show stopper", err)
				end
			end
		end)

		if not ok_hook then
			_log_error_once("sit hook", err_hook)
		else
			-- Show Stopper is only awarded while the attack-sound hook is working.
			G3.rager_hook_ok = true
		end
	else
		_log_error_once("sit hook", "FlowCallbacks.minion_fx missing")
	end
end

-- v1.5 hooks: Looter, Oops! Sorry!, Safety's On, Bubble Burster. Each is installed on its own; a missing class only
-- turns its medal off.
do
	local function hook(class_table, method, label, fn)
		-- Classes not loaded yet are DMF proxies without the method; DMF delays the hook until the class loads.
		if class_table then
			local ok, err = pcall(mod.hook_safe, mod, class_table, method, fn)

			if not ok then
				_log_error_once(label .. " hook", err)
			end
		else
			_log_error_once(label .. " hook", tostring(method) .. " missing")
		end
	end

	hook(CLASS.PickupSystem, "_show_collected_materials_notification", "looter", function (self, peer_id, material_type, material_size)
		if material_type ~= "plasteel" and material_type ~= "diamantine" then
			return
		end

		local ok, err = pcall(G3.materials, peer_id, material_type, material_size)

		if not ok then
			_log_error_once("looter", err)
		end
	end)

	hook(CLASS.CollectiblesManager, "_show_destructible_notification", "oops sorry", function (self, peer_id, local_player_id, section_id, id)
		local ok, err = pcall(G3.idol, peer_id, local_player_id)

		if not ok then
			_log_error_once("oops sorry", err)
		end
	end)

	-- Host and clients both play shot sounds through this (minion_fx_extension.lua:95-128).
	hook(CLASS.MinionFxExtension, "_trigger_inventory_wwise_event", "safetys on", function (self, event_name, inventory_slot_name, fx_source_name, optional_target_unit, is_ranged_attack)
		if is_ranged_attack and optional_target_unit then
			local ok, err = pcall(G3.minion_shot, self._unit, optional_target_unit)

			if not ok then
				_log_error_once("safetys on", err)
			end
		end
	end)

	-- Host / solo: the shield breaks in break_shield (minion_toughness_extension.lua:317-318, 400).
	hook(CLASS.MinionToughnessExtension, "break_shield", "bubble burster", function (self)
		local ok, err = pcall(G3.shield_broke, self._unit, true)

		if not ok then
			_log_error_once("bubble burster", err)
		end
	end)

	-- Clients: the synced toughness reaches 0 (minion_toughness_husk_extension.lua:40-47, 70).
	hook(CLASS.MinionToughnessHuskExtension, "_switch_state", "bubble burster husk", function (self, context, new_state)
		if new_state == "depleted" then
			local ok, err = pcall(G3.shield_broke, self._unit)

			if not ok then
				_log_error_once("bubble burster", err)
			end
		end
	end)
end

do
	-- v1.2 Defused: every flamer tank explosion, host and client (explosion.lua:68-72, 321; weapon_system.lua:491-497).
	local ok_explosion, Explosion = pcall(require, "scripts/utilities/attack/explosion")

	if ok_explosion and type(Explosion) == "table" and type(Explosion.create_husk_explosion) == "function" then
		local ok_hook, err_hook = pcall(mod.hook_safe, mod, Explosion, "create_husk_explosion", function (world, physics_world, wwise_world, attacking_owner_unit_or_nil, explosion_template, position)
			-- v1.3 Frag Out: grenade groups are opened only here; an error turns Frag Out off (no hook = no award).
			if G3.frag_hook_ok then
				local ok_fb, err_fb = pcall(G3.frag_blast, attacking_owner_unit_or_nil, explosion_template, position)

				if not ok_fb then
					G3.frag_hook_ok = false

					_log_error_once("frag out", err_fb)
				end
			end

			-- v1.4 Beacon: our own fire grenade blast.
			local ok_bc, err_bc = pcall(G3.fire_blast, attacking_owner_unit_or_nil, explosion_template, position)

			if not ok_bc then
				_log_error_once("beacon", err_bc)
			end

			local ok, err = pcall(G3.explosion, attacking_owner_unit_or_nil, explosion_template, position)

			if not ok then
				G3.explosion_hook_ok = false -- tank explosions may be missed from now on: no more Defused awards
				s3.df = {} -- M10: drop Defused checks waiting to be decided

				_log_error_once("defused", err)
			end
		end)

		if not ok_hook then
			_log_error_once("defused hook", err_hook)
		else
			-- Defused is only awarded while the explosion hook is working.
			G3.explosion_hook_ok = true
			G3.frag_hook_ok = true
		end
	else
		_log_error_once("defused hook", "Explosion.create_husk_explosion missing")
	end
end

do
	-- v1.3 Efficient Usage: medicae station use of the local player (health_station_interaction.lua:71 stop; it also runs
	-- on the interacting client, interactor_extension.lua:383). Wrapped so the host can read health before and after the
	-- heal that the original applies; the original always runs. Cleansed uses the success time to leave station heals out.
	local station = CLASS.HealthStationInteraction

	if station then
		local ok_stop, err_stop = pcall(mod.hook, mod, station, "stop", function (func, self, world, interactor_unit, unit_data_component, t, result, interactor_is_server, ...)
			local ok_pre, before = true, nil

			if G3.station_hook_ok then
				ok_pre, before = pcall(G3.station_pre, interactor_unit)
			end

			func(self, world, interactor_unit, unit_data_component, t, result, interactor_is_server, ...) -- returns nothing

			if not ok_pre then
				G3.station_hook_ok = false -- no more Efficient Usage awards
				s3.eu = nil

				_log_error_once("efficient usage", before)
			elseif before then
				local ok, err = pcall(G3.station_post, interactor_unit, result, interactor_is_server, before)

				if not ok then
					G3.station_hook_ok = false
					s3.eu = nil

					_log_error_once("efficient usage", err)
				end
			end
		end)

		if ok_stop then
			-- Efficient Usage is only awarded while the hook is in place.
			G3.station_hook_ok = true
		else
			_log_error_once("efficient usage hook", err_stop)
		end
	else
		_log_error_once("efficient usage hook", "HealthStationInteraction missing")
	end
end

do
	-- v1.4 Denied: every projectile's fx extension (host and clients) names its owner and template, and every minion's
	-- fx extension names its breed (minion_fx_extension.lua:14). Installed flag G3.denied_hook (both hooks); a runtime
	-- error stops Denied for the rest of this mission only (s3.denied_off).
	local projectile_fx = CLASS.ProjectileFxExtension
	local minion_fx = CLASS.MinionFxExtension

	if projectile_fx and minion_fx then
		local ok_a, err_a = pcall(mod.hook_safe, mod, projectile_fx, "init", function (self, extension_init_context, unit, extension_init_data)
			if not G3.denied_hook or s3.denied_off then
				return
			end

			local ok, err = pcall(G3.on_throw, extension_init_data)

			if not ok then
				s3.denied_off = true -- throws may be missed from now on: no more Denied / Bomb Squad this mission
				s3.dn = {} -- M10: drop Denied checks waiting to be decided

				_log_error_once("denied", err)
			end
		end)

		local ok_b, err_b = pcall(mod.hook_safe, mod, minion_fx, "init", function (self, extension_init_context, unit, extension_init_data)
			if not G3.denied_hook or s3.denied_off then
				return
			end

			local ok, err = pcall(G3.on_born, unit, extension_init_data)

			if not ok then
				s3.denied_off = true
				s3.dn = {} -- M10: drop Denied checks waiting to be decided

				_log_error_once("denied", err)
			end
		end)

		if not ok_a then
			_log_error_once("denied hook", err_a)
		end

		if not ok_b then
			_log_error_once("denied hook", err_b)
		end

		-- Denied is only awarded while both hooks are in place (no throw seen would wrongly mean "denied").
		G3.denied_hook = ok_a and ok_b
	else
		_log_error_once("denied hook", "ProjectileFxExtension / MinionFxExtension missing")
	end

	-- v1.4 Beacon: fire barrel state changes (clients get them by rpc_hazard_prop_set_state). A wrap hook reads the old
	-- state first (hazard_prop_extension.lua:142-146) so only idle -> triggered counts.
	local hazard_prop = CLASS.HazardPropExtension

	if hazard_prop then
		local ok_hook, err_hook = pcall(mod.hook, mod, hazard_prop, "set_current_state", function (func, self, state, ...)
			local old_state = rawget(self, "_current_state")

			func(self, state, ...)

			if G3.barrel_hook and not s3.barrel_off then
				local ok, err = pcall(G3.barrel_state, self, old_state, state)

				if not ok then
					s3.barrel_off = true
					s3.bp = {} -- M10: drop barrels waiting to be decided

					_log_error_once("beacon barrel", err)
				end
			end
		end)

		if ok_hook then
			G3.barrel_hook = true
		else
			_log_error_once("beacon barrel hook", err_hook)
		end

		-- M10: the server's add_damage names who lit the fuse (hazard_prop_extension.lua:243-264). While it runs, its
		-- attacker is kept in G3.b_att so the set_current_state wrap above can check it. Without this hook no barrel counts.
		local ok_dmg, err_dmg = pcall(mod.hook, mod, hazard_prop, "add_damage", function (func, self, damage_amount, hit_actor, attack_direction, attacking_unit, ...)
			local in0, att0 = G3.b_in, G3.b_att -- restored after, in case of a nested call

			G3.b_in, G3.b_att = true, attacking_unit

			func(self, damage_amount, hit_actor, attack_direction, attacking_unit, ...)

			G3.b_in, G3.b_att = in0, att0
		end)

		if not ok_dmg then
			_log_error_once("beacon barrel hook", err_dmg)
		end
	else
		_log_error_once("beacon barrel hook", "HazardPropExtension missing")
	end

	-- v1.4 Doctor on Duty (medicae crate deployables) and Jackpot (host: significant pickups; chests opened by the local
	-- player, confirmed by the server).
	local interactee = CLASS.InteracteeExtension
	local chest = CLASS.ChestInteraction

	if interactee then
		local ok_a, err_a = pcall(mod.hook_safe, mod, interactee, "init", function (self, extension_init_context, unit, extension_init_data)
			if G3.jackpot_hooks and not s3.jp_off then
				local is_server = type(extension_init_context) == "table" and extension_init_context.is_server
				local ok, err = pcall(G3.pickup_spawned, unit, is_server)

				if not ok then
					G3.jackpot_stop(err)
				end
			end

			if G3.doctor_hook and not s3.doc_off then
				local ok, err = pcall(G3.crate_spawned, unit, extension_init_data)

				if not ok then
					s3.doc_off = true

					_log_error_once("doctor", err)
				end
			end
		end)

		if ok_a then
			G3.doctor_hook = true
		else
			_log_error_once("interactee hook", err_a)
		end

		if chest then
			local ok_b, err_b = pcall(mod.hook_safe, mod, chest, "stop", function (self, world, interactor_unit, unit_data_component, t, result, interactor_is_server)
				if not G3.jackpot_hooks or s3.jp_off then
					return
				end

				local ok, err = pcall(G3.chest_opened, interactor_unit, unit_data_component, result, interactor_is_server)

				if not ok then
					G3.jackpot_stop(err)
				end
			end)

			if not ok_b then
				_log_error_once("jackpot hook", err_b)
			end

			-- Jackpot needs both hooks.
			G3.jackpot_hooks = ok_a and ok_b

			-- Jackpot online: who really opened a chest, and items a player swapped out.
			local animation = CLASS.PickupAnimationExtension

			if animation then
				local function guarded(f, ...)
					if not G3.jackpot_online or s3.jp_off then
						return
					end

					local ok, err = pcall(f, ...)

					if not ok then
						G3.jackpot_stop(err)
					end
				end

				local ok_c, err_c = pcall(mod.hook_safe, mod, interactee, "stopped", function (self, result, interactor_unit)
					if not self._is_server then
						guarded(G3.chest_confirmed, self._unit, interactor_unit, result)
					end
				end)
				local ok_d, err_d = pcall(mod.hook_safe, mod, animation, "start_place_animation", function (self)
					guarded(G3.pickup_swapped, self._unit)
				end)

				G3.jackpot_online = G3.jackpot_hooks and ok_c and ok_d

				if not G3.jackpot_online then
					_log_error_once("jackpot hook", err_c or err_d)
				end
			else
				_log_error_once("jackpot hook", "PickupAnimationExtension missing")
			end
		else
			_log_error_once("jackpot hook", "ChestInteraction missing")
		end
	else
		_log_error_once("interactee hook", "InteracteeExtension missing")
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
	gone_t = {}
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
	G3.b_in, G3.b_att = nil, nil -- M12: never carry a barrel add_damage scope into a new mission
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
	mod.new_records = nil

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

	-- Before the career streak and the history change: both are part of what the new values are compared with.
	local rec_ok, rec_err = pcall(G3.records_update, rec, medals)

	if not rec_ok then
		_log_error_once("personal records", rec_err)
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

-- v1.4 Beacon (M9): known, dark. Not known while the circumstance manager or its template is missing (no caching then).
G3.darkness_known = function ()
	local circumstance = Managers.state.circumstance
	local template = circumstance and circumstance:template()

	if template == nil then
		return false, false
	end

	return true, template.theme_tag == T.darkness_theme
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

	-- M10: an explicit empty slot means no book (player_unit_visual_loadout.lua:254); the last sampled slot is only a
	-- fallback when the slot cannot be read at all.
	if pocketable == "not_equipped" then
		return nil
	end

	if type(pocketable) ~= "string" then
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

	-- M21: pair the reports still settling (kills in the last moment before the end).
	if #reports > 0 then
		local ok_m, err_m = pcall(_match, true)

		if not ok_m then
			_log_error_once("match", err_m)
		end
	end

	G3.first_strike(true)

	-- Grenadier: decide the kills still waiting for an older report.
	local ok_gr, err_gr = pcall(G3.gren_settle, true)

	if not ok_gr then
		_log_error_once("grenadier", err_gr)
	end

	local ok_os, err_os = pcall(G3.order_settle, true)

	if not ok_os then
		_log_error_once("ordered kills", err_os)
	end

	-- Enemy medals and Special Sniper: count what is certain by now.
	local ok_e, err_e = pcall(G3.enemy_update, true)

	if not ok_e then
		_log_error_once("enemy ledger", err_e)
	end

	-- v1.2 Gained The Lead: one last check so a lead change in the final poll gap still counts.
	local ok_gl, err_gl = pcall(G3.lead)

	if not ok_gl then
		_log_error_once("gained lead", err_gl)
	end

	-- Juiced: one last look at the buffs, so a kill since the last poll is still decided.
	if not s3.juiced_off then
		local ok_ju, err_ju = pcall(G3.juice)

		if not ok_ju then
			_log_error_once("juiced", err_ju)
		end
	end

	mission.ended = true
	mission.end_clock = clock
	mission.outcome = outcome
	mission.duration = clock - (mission.start_clock or clock)

	local won = outcome == "won"
	local havoc_40 = won and _havoc_rank() >= 40
	local dark = won and _is_darkness()
	local best, best_score = nil, 0
	local left_best, left_score = nil, 0
	local any_current = false

	for _, rec in pairs(recs) do
		_end_chain(rec)
		G3.settle_chains(rec, true)

		local there_from_start = not mission.late_join and rec.created_t - mission.start_clock <= T.full_mission_grace
		local present = rec.unit ~= nil and rec.seen_t ~= nil and clock - rec.seen_t <= 2

		if won and there_from_start and present then
			-- v1.3 By the Book: the local player won a real mission, sampled from the start, never knocked down / killed /
			-- hogtied / netted, and is up at the end.
			local book_state = rec.c_state and rec.c_state.state_name

			if rec.is_local and not T.book_exclude_modes[mission.mode] and s3.bk_seen and not s3.bk_ever and rec.downs == 0 and rec.deaths == 0 and book_state and not T.book_down_states[book_state] then
				_award_once(rec, "by_the_book")
			end

			if rec.perm_seen and not rec.corrupted then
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

		-- v1.5.7: MVP goes to a player still in the session (sampled in the last 2 s; dead players are still sampled).
		-- A player who left is only picked when nobody current scored.
		local score = _score(rec)
		local current = rec.seen_t ~= nil and clock - rec.seen_t <= 2

		if current then
			any_current = true

			if score > best_score then
				best, best_score = rec, score
			end
		elseif score > left_score then
			left_best, left_score = rec, score
		end
	end

	-- No MVP when everyone still here scored 0; a leaver only when nobody is left at all.
	if not any_current then
		best = left_best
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

-- v1.5.7: end-of-mission medals pop when the team boards the extraction (valkyrie / elevator), not after the outro.
-- The game mode switches to "outro_cinematic" at that moment, on host and clients (game_mode_base.lua:168-191;
-- coop_complete_objective.lua:106-108 won from "running", :129-133 lost from "about_to_fail_*"). The later
-- _set_end_conditions_met hook stays as the fallback (and for modes without this state); _finish_mission runs once.
-- A hot join into a running outro replays the state from "running" (game_mode_base.lua:200-206): skipped by the age check.
local function _on_mode_state(self, new_state, old_state)
	if new_state ~= "outro_cinematic" or not mod:is_enabled() or mission.ended or not mission.active then
		return
	end

	if clock - (mission.start_clock or clock) < 5 then
		return
	end

	local ok, err = pcall(_finish_mission, old_state == "running" and "won" or "lost")

	if not ok then
		_log_error_once("mission end early", err)
	end
end

mod:hook_safe(CLASS.GameModeCoopCompleteObjective, "_game_mode_state_changed", _on_mode_state)
mod:hook_safe(CLASS.GameModeSurvival, "_game_mode_state_changed", _on_mode_state)
mod:hook_safe(CLASS.GameModeExpedition, "_game_mode_state_changed", _on_mode_state)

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

	-- v1.5.7: players still in the session come before players who left (frozen at mission end with everyone).
	local ref = mission.ended and (mission.end_clock or clock) or clock
	local here_a = a.seen_t ~= nil and ref - a.seen_t <= 2
	local here_b = b.seen_t ~= nil and ref - b.seen_t <= 2

	if here_a ~= here_b then
		return here_a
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

	panel_columns.count = T.panel_columns -- the panel draws this many columns (the career page uses more)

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

	panel_columns.count = T.panel_columns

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

-- Page 1: every medal without a page, in columns top to bottom. Page 2: enemy medals, one column per tier, so each
-- row is one enemy.
local function _career_data(page)
	local by_tier = page == 2
	local career_columns = by_tier and #T.enemy_tiers or T.career_columns
	local listed = {}

	for i = 1, #CATALOG_LIST do
		local def = CATALOG_LIST[i]

		if (def.page or 1) == page then
			listed[#listed + 1] = def
		end
	end

	local per_column = math.ceil(#listed / career_columns)
	local total = 0
	local earned = 0

	for _, count in pairs(career.medals) do
		total = total + (tonumber(count) or 0)
	end

	for i = 1, #CATALOG_LIST do
		if (tonumber(career.medals[CATALOG_LIST[i].id]) or 0) > 0 then
			earned = earned + 1
		end
	end

	local headers = {
		mod:localize("career_missions") .. " " .. career.missions,
		mod:localize("career_wins") .. " " .. career.wins,
		mod:localize("career_mvp") .. " " .. career.mvp,
		mod:localize("career_medals") .. " " .. total,
		mod:localize("career_earned") .. " " .. earned .. "/" .. #CATALOG_LIST,
	}

	panel_columns.count = career_columns

	for c = 1, career_columns do
		local column = panel_columns[c] or {}

		panel_columns[c] = column

		local n = 0

		column.rows = 0

		-- By tier: every 4th medal starting at tier c (tiers of one enemy are listed together).
		local first = by_tier and c or (c - 1) * per_column + 1
		local last = by_tier and #listed or math.min(c * per_column, #listed)

		for i = first, last, by_tier and career_columns or 1 do
			local def = listed[i]
			local count = tonumber(career.medals[def.id]) or 0

			n = n + 1

			if count > 0 then
				_panel_row(column, n, count .. "x " .. def.name, def.image)
			else
				_panel_row(column, n, GREY .. def.name .. RESET, def.image, true)
			end
		end

		column.name = by_tier and T.enemy_tiers[c] .. " " .. mod:localize("career_enemy_kills") or headers[c] or ""
		column.mvp = false
		column.sub = by_tier and mod:localize("career_one_mission") or c == 1 and (mod:localize("career_streak") .. " " .. career.best_streak) or G3.record_line(c)
		column.used = true
	end

	return panel_columns
end

-- Medal guide: every medal with what earns it, 2 columns x 18 rows a page. Earned ones show bright
-- art, the rest dimmed. Functions on mod (the main chunk is near LuaJIT's 200-local limit).
mod.guide_page = 1
mod.career_page = 1

mod.career_step = function (step)
	mod.career_page = math.max(1, math.min(T.career_pages, (mod.career_page or 1) + step))
	mod.panel_dirty = true
end

mod.guide_pages = function ()
	return math.max(1, math.ceil(#CATALOG_LIST / (T.guide_columns * T.guide_rows)))
end

mod.guide_step = function (step)
	mod.guide_page = math.max(1, math.min(mod.guide_pages(), (mod.guide_page or 1) + step))
	mod.panel_dirty = true
end

mod.guide_data = function (page)
	local columns, rows = T.guide_columns, T.guide_rows
	local first = (page - 1) * columns * rows

	panel_columns.count = columns

	for c = 1, columns do
		local column = panel_columns[c] or {}

		panel_columns[c] = column

		local n = 0
		local from = first + (c - 1) * rows + 1
		local to = math.min(from + rows - 1, #CATALOG_LIST)

		column.rows = 0

		for i = from, to do
			local def = CATALOG_LIST[i]
			local earned = (tonumber(career.medals[def.id]) or 0) > 0

			n = n + 1
			_panel_row(column, n, def.name .. GREY .. "  -  " .. (def.hint or "") .. RESET, def.image, not earned)
		end

		column.name = n > 0 and (mod:localize("guide_medals") .. " " .. from .. "-" .. to) or ""
		column.mvp = false
		column.sub = ""
		column.used = n > 0
	end

	return panel_columns
end

-- What the HUD panel shows now: columns and title.
mod.panel_view = function ()
	if mod.panel_mode == "career" then
		local page = math.max(1, math.min(T.career_pages, mod.career_page or 1))

		return _career_data(page), mod:localize("panel_title_career") .. "  (" .. page .. "/" .. T.career_pages .. ")", mod:localize("panel_guide_hint")
	end

	if mod.panel_mode == "guide" then
		local pages = mod.guide_pages()
		local page = math.max(1, math.min(pages, mod.guide_page or 1))

		return mod.guide_data(page), mod:localize("panel_title_guide") .. "  (" .. page .. "/" .. pages .. ")", mod:localize("panel_guide_hint")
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
-- scroll every column's medal list by one screen of rows (HUD panel only; career and guide turn the page).
mod.medal_scroll_step = function (step)
	if not mod.panel_visible or mod.sb_archive_visible then
		return
	end

	if mod.panel_mode == "career" then
		mod.career_step(step)

		return
	end

	-- The medal guide pages instead of scrolling.
	if mod.panel_mode == "guide" then
		mod.guide_step(step)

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
		mod.guide_page = 1
		mod.career_page = 1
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

-- Personal records (v1.8.0): the local player's best values in one mission. Everything runs once, when the mission is
-- saved (_record_mission); the end screen only shows the finished text.
G3.records = { "score", "elites", "damage", "boss_damage", "medals", "streak" }

-- A usable saved or counted value, rounded like the scoreboard archive. nil = not usable.
G3.record_num = function (value)
	if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return nil
	end

	return math.floor(value + 0.5)
end

G3.record_values = function (rec, score, medals)
	local num = G3.record_num
	local special, elite = num(rec.special_kills), num(rec.elite_only_kills)
	local sum = 0

	for _, count in pairs(type(medals) == "table" and medals or {}) do
		sum = sum + (num(count) or 0)
	end

	return {
		score = num(score),
		elites = special and elite and num(special + elite),
		damage = num(rec.damage),
		boss_damage = num(rec.boss_damage),
		medals = num(sum),
		streak = num(rec.best_streak),
	}
end

-- The best values before this mission. What was never saved is taken once from the missions that are still stored.
G3.records_old = function ()
	local saved = type(career.records) == "table" and career.records or {}
	local old, seed = {}, nil

	for _, id in ipairs(G3.records) do
		old[id] = G3.record_num(saved[id])

		if not old[id] then
			seed = seed or {}
		end
	end

	if seed then
		local function add(values, only)
			for id, value in pairs(values) do
				if value and (not only or only[id]) then
					seed[id] = math.max(seed[id] or 0, value)
				end
			end
		end

		local archive = _saved_table("sb_archive") or {}

		for i = 1, 30 do
			local players = type(archive[i]) == "table" and archive[i].players

			for c = 1, type(players) == "table" and 4 or 0 do
				local player = players[c]

				if type(player) == "table" and player.is_local == true then
					add(G3.record_values(player, player.score), { score = true, elites = true, damage = true, boss_damage = true })
				end
			end
		end

		for i = 1, HISTORY_MAX do
			local entry = history[i]

			if type(entry) == "table" then
				add(G3.record_values(entry, entry.score, entry.medals), { score = true, medals = true, streak = true })
			end
		end

		for _, id in ipairs(G3.records) do
			old[id] = old[id] or seed[id]
		end
	end

	-- The career page has always kept this one.
	old.streak = math.max(old.streak or 0, G3.record_num(career.best_streak) or 0)

	return old
end

G3.records_update = function (rec, medals)
	if mod:get("personal_records") == false then
		return
	end

	local old = G3.records_old()
	local now = G3.record_values(rec, _score(rec), medals)
	local best, parts, beaten = {}, {}, 0

	for _, id in ipairs(G3.records) do
		local before, value = old[id] or 0, now[id] or 0

		best[id] = math.max(before, value)

		if before > 0 and value > before then
			beaten = beaten + 1

			if beaten <= 3 then
				parts[beaten] = mod:localize("record_" .. id) .. " " .. _thousands(value) .. " (" .. mod:localize("record_was") .. " " .. _thousands(before) .. ")"
			end
		end
	end

	local text = nil

	if beaten > 0 then
		text = mod:localize(beaten == 1 and "record_new_one" or "record_new") .. "     " .. table.concat(parts, "     ")

		if beaten > 3 then
			text = text .. "     +" .. (beaten - 3) .. " " .. mod:localize("panel_more")
		end
	end

	career.records = best
	mod.new_records = text
end

-- Career page 1, the line under the headers of columns 2 to 5.
G3.record_line = function (column)
	local id = ({ [2] = "score", [3] = "elites", [4] = "damage", [5] = "medals" })[column]
	local saved = type(career.records) == "table" and career.records or {}
	local value = id and mod:get("personal_records") ~= false and G3.record_num(saved[id])

	return value and value > 0 and (mod:localize("record_best_" .. id) .. " " .. _thousands(value)) or ""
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

		panel.fill(end_widget, mod.panel_data(), title, mod.new_records)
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

-- Sweep helper: true once `unit` has been dead longer than a late kill report could still pair with it.
local function _gone(unit)
	if _alive(unit) then
		gone_t[unit] = nil

		return false
	end

	local t0 = gone_t[unit]

	if not t0 then
		gone_t[unit] = clock

		return false
	end

	return clock - t0 > T.match_window + T.match_settle + 1
end

-- Slow housekeeping (about once a second).
local function _sweep()
	for unit, t in pairs(credited) do
		if clock - t > T.credit_lifetime then
			credited[unit] = nil
		end
	end

	-- Kept like boss_sum: a kill still waiting to pair must see who hit this enemy before (One and Done, Executioner).
	for unit in pairs(first_hit_by) do
		if _gone(unit) then
			first_hit_by[unit] = nil
			first_hit_t[unit] = nil

			if boss_sum[unit] == nil and not dh_released[unit] then
				gone_t[unit] = nil
			end
		end
	end

	for unit in pairs(boss_sum) do
		if _gone(unit) then
			boss_sum[unit] = nil
			boss_max[unit] = nil

			if not dh_released[unit] then
				gone_t[unit] = nil
			end
		end
	end

	for unit in pairs(push_by) do
		if not _alive(unit) then
			push_by[unit] = nil
			push_t[unit] = nil
		end
	end

	for unit in pairs(dh_released) do
		if _gone(unit) then
			dh_released[unit] = nil
			gone_t[unit] = nil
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

	do
		local ok, err = pcall(_sample_mutants)

		if not ok then
			_log_error_once("not today sample", err)
		end
	end

	if clock >= s3.ow_next then
		s3.ow_next = clock + T.ow_poll

		local ok, err = pcall(G3.ow_sample)

		if not ok then
			_log_error_once("overwatch sample", err)
		end
	end

	if clock >= s3.hp_next then
		s3.hp_next = clock + T.bonk_poll

		local ok, err = pcall(G3.hp_poll)

		if not ok then
			_log_error_once("bonk health", err)
		end
	end

	-- M22: pair settled reports first, so a kill near the chain window end is counted before the chain closes.
	if #reports > 0 or #deaths > 0 then
		local ok, err = pcall(_match)

		if not ok then
			_log_error_once("match", err)
		end
	end

	if s3.gq[1][1] or s3.gq[2][1] or s3.gq[3][1] then
		local ok, err = pcall(G3.gren_settle)

		if not ok then
			s3.gq = { {}, {}, {} }

			_log_error_once("grenadier", err)
		end
	end

	if s3.oq[1] then
		local ok, err = pcall(G3.order_settle)

		if not ok then
			s3.oq = {}

			_log_error_once("ordered kills", err)
		end
	end

	if s3.enemy then
		local ok, err = pcall(G3.enemy_update)

		if not ok then
			_log_error_once("enemy ledger", err)
		end
	end

	if mission.strike_rec then
		G3.first_strike()
	end

	for _, rec in pairs(recs) do
		if rec.chain_count > 0 and clock - rec.last_kill_t > T.chain_window + T.match_settle then
			local ok, err = pcall(_end_chain, rec)

			if not ok then
				_log_error_once("end chain", err)
			end
		end

		if #rec.chain_kills > 0 then
			local ok, err = pcall(G3.settle_chains, rec)

			if not ok then
				rec.chain_kills = {}

				_log_error_once("chain totals", err)
			end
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

	-- v1.2: Defused checks (and expiry of old tank explosions) and the Gained The Lead poll.
	if next(s3.cow) then
		local ok, err = pcall(G3.cow_update)

		if not ok then
			s3.cow = {}

			_log_error_once("cow tipper update", err)
		end
	end

	if #s3.df > 0 or #s3.fx > 0 then
		local ok, err = pcall(G3.defused)

		if not ok then
			s3.df = {}

			_log_error_once("defused update", err)
		end
	end

	-- v1.3: Hazard Pay buff poll, Efficient Usage watch, Cleansed confirm (local player).
	if G3.hazard_ok ~= false and clock - s3.hz_poll >= T.hazard_poll then
		s3.hz_poll = clock

		local ok, err = pcall(G3.hazard)

		if not ok then
			G3.hazard_ok = false -- no more Hazard Pay awards this mission
			s3.hz_on = false

			_log_error_once("hazard pay", err)
		end
	end

	if not s3.juiced_off and clock - s3.j_poll >= T.hazard_poll then
		s3.j_poll = clock

		local ok, err = pcall(G3.juice)

		if not ok then
			s3.juiced_off = true -- no more Juiced awards this mission
			s3.ja = {}
			s3.jq = {}

			_log_error_once("juiced", err)
		end
	end

	if next(s3.jp) or #s3.jp_items > 0 then
		local ok, err = pcall(G3.jackpot)

		if not ok then
			G3.jackpot_stop(err)
		end
	end

	if #s3.jc_items > 0 or #s3.jc_opens > 0 then
		local ok, err = pcall(G3.jackpot_client)

		if not ok then
			G3.jackpot_stop(err)
		end
	end

	-- v1.4 (M9): decisions that wait for late events.
	if s3.v_cand then
		local ok, err = pcall(G3.valiant_commit)

		if not ok then
			s3.v_cand = nil

			_log_error_once("valiant", err)
		end
	end

	if #s3.dn > 0 then
		local ok, err = pcall(G3.denied_settle)

		if not ok then
			s3.dn = {}
			s3.denied_off = true

			_log_error_once("denied", err)
		end
	end

	if #s3.mm > 0 then
		local ok, err = pcall(G3.swift)

		if not ok then
			G3.swift_stop(err)
		end
	end

	if #s3.bsq > 0 then
		local ok, err = pcall(G3.bomb_settle)

		if not ok then
			s3.bsq = {}

			_log_error_once("bomb squad", err)
		end
	end

	if #s3.bp > 0 then
		local ok, err = pcall(G3.barrel_settle)

		if not ok then
			s3.bp = {}
			s3.barrel_off = true

			_log_error_once("beacon barrel", err)
		end
	end

	if G3.doctor_hook and not s3.doc_off and (s3.mc_place or next(s3.mc)) then
		local ok, err = pcall(G3.doctor_update)

		if not ok then
			s3.doc_off = true
			s3.mc = {}

			_log_error_once("doctor on duty", err)
		end
	end

	if s3.eu then
		local ok, err = pcall(G3.station_watch)

		if not ok then
			s3.eu = nil

			_log_error_once("efficient usage watch", err)
		end
	end

	if s3.cp then
		local ok, err = pcall(G3.cleanse_confirm)

		if not ok then
			s3.cp = nil

			_log_error_once("cleansed confirm", err)
		end
	end

	if clock - s3.gl_t >= T.gained_lead_poll then
		s3.gl_t = clock

		local ok, err = pcall(G3.lead)

		if not ok then
			_log_error_once("gained lead", err)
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

-- Personal records switched on or off: no old message stays, and an open panel is refilled.
mod.on_setting_changed = function (setting_id)
	if setting_id == "personal_records" then
		mod.new_records = nil
		mod.panel_dirty = true
	end
end

mod.on_disabled = function ()
	_reset_all()

	-- The effects' stop calls are missed while the mod is off.
	for unit, spawn in pairs(G3.ow_units) do
		G3.ow_units[unit] = { name = spawn.name }
	end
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
	elseif a == "distance" then
		-- Every Longshot distance medal once (needs Show Kill Distance).
		for distance = 35, 75, 10 do
			_show_medal(CATALOG.longshot, distance)
		end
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

	-- The medal guide and career page with the scroll keys and Left / Right; do not jump to the history from them.
	if mod.panel_visible and (mod.panel_mode == "guide" or mod.panel_mode == "career") then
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

-- Left / Right page keys: whichever paged screen is open (scoreboard archive, medal guide, career, mission history).
mod.page_step = function (step)
	if mod.sb_archive_visible then
		if step > 0 then
			mod.sb_archive_older()
		else
			mod.sb_archive_newer()
		end
	elseif mod.panel_visible and mod.panel_mode == "guide" then
		mod.guide_step(step)
	elseif mod.panel_visible and mod.panel_mode == "career" then
		mod.career_step(step)
	elseif mod.panel_visible and mod.panel_mode == "history" then
		_history_step(step)
	end
end

mod.page_right = function ()
	mod.page_step(1)
end

mod.page_left = function ()
	mod.page_step(-1)
end

mod.show_guide = function ()
	_show_mode("guide")
end

mod:command("gm_guide", mod:localize("cmd_guide"), function (a)
	local page = math.floor(tonumber(a) or 1)

	if not (mod.panel_visible and mod.panel_mode == "guide") then
		_show_mode("guide")
	elseif not tonumber(a) then
		_show_mode("guide")

		return
	end

	mod.guide_page = math.max(1, math.min(mod.guide_pages(), page))
	mod.panel_dirty = true
end)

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

mod:command("gm_career", mod:localize("cmd_career"), function (a)
	local page = tonumber(a)

	if not page or not (mod.panel_visible and mod.panel_mode == "career") then
		_show_mode("career")
	end

	if page then
		mod.career_page = math.max(1, math.min(T.career_pages, math.floor(page)))
		mod.panel_dirty = true
	end
end)
