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
	-- Reaper's Hour / Time Stands Still: this many kills (same raw counter) inside reaper_window seconds.
	-- After an award the window is cleared, so the next award needs that many fresh kills.
	reaper = { { 20, "reaper_20" }, { 40, "reaper_40" } },
	reaper_window = 5,
	-- Not Today: kill one of these before it has pounced, netted or charged anyone this mission.
	disabler_breeds = {
		chaos_hound = true,
		chaos_hound_mutator = true,
		chaos_armored_hound = true,
		renegade_netgunner = true,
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

	-- Once per mission.
	blessed_buffs = 15,
	blessed_poll = 0.5,
	late_join_seconds = 180, -- joined after this much mission time: no First Strike / Germaphobe / Shoulder to Shoulder
	full_mission_grace = 120, -- a teammate first seen later than this is not "there from the start"

	-- MVP score.
	score_damage_per_point = 100,
	score_kill = 1,
	score_elite_kill = 8,
	score_boss_damage_per_point = 50,
	score_assist = 20,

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
-- One reusable kill description (no table per kill).
local K = {}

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
}

local SOUNDS_MULTI_20 = { 4, 7, 5 }
local SOUNDS_MULTI_10 = { 4, 2 }
local SOUNDS_MULTI_6 = { 4 }
local SOUNDS_MULTI_4 = { 2 }
local SOUNDS_MULTI_2 = { 1 }
local SOUNDS_STREAK_100 = { 10, 7 }
local SOUNDS_STREAK_90 = { 10 }
local SOUNDS_STREAK_50 = { 9 }
local SOUNDS_STREAK_10 = { 8 }
-- The three levels for the new medals.
local SOUNDS_LEVEL = {
	normal = { 8 },
	rare = { 9 },
	super = { 10, 7 },
}

-- Sounds per multi-kill / streak medal (indexes into SOUNDS), rising with the medal.
local function _medal_sounds(slot, value)
	if slot == "multi" then
		if value >= 20 then
			return SOUNDS_MULTI_20
		elseif value >= 10 then
			return SOUNDS_MULTI_10
		elseif value >= 6 then
			return SOUNDS_MULTI_6
		elseif value >= 4 then
			return SOUNDS_MULTI_4
		end

		return SOUNDS_MULTI_2
	end

	if value >= 100 then
		return SOUNDS_STREAK_100
	elseif value >= 90 then
		return SOUNDS_STREAK_90
	elseif value >= 50 then
		return SOUNDS_STREAK_50
	end

	return SOUNDS_STREAK_10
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

	_play_sound_list(SOUNDS_LEVEL[def.level] or SOUNDS_LEVEL.normal)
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
	}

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
	local regular_kills = math.max(rec.kills - rec.elite_kills, 0)

	return math.floor(rec.damage / T.score_damage_per_point) + regular_kills * T.score_kill + rec.elite_kills * T.score_elite_kill + math.floor(rec.boss_damage / T.score_boss_damage_per_point) + rec.assists * T.score_assist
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

	-- Not Today: a hound, Trapper or Mutant killed before it ever disabled anyone (seen in _sample_state).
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

	-- Return to Sender: this Pox Burster died from the stagger of this player's push. Now watch for anyone hit.
	if breed_name == T.bomber_breed and k.profile == T.bomber_instakill_profile and push_by[unit] == rec and t - (push_t[unit] or -math.huge) <= T.rts_push_window then
		rts_pending[#rts_pending + 1] = { rec = rec, t = clock, failed = false }
	end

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
local function _on_player_hit(damage_profile, attacking_unit, attack_result)
	if attack_result == DODGED then
		return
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
		_on_player_hit(damage_profile, attacking_unit, attack_result)

		return
	end

	local rec = attacking_unit and _rec_for_unit(attacking_unit)

	if not rec then
		return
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
	rec.prev_state = nil
	rec.prev_dmg = nil
	rec.prev_perm = nil
	rec.prev_clip = nil
	rec.prev_action = nil
	rec.prev_action_t = nil
	rec.prev_pocket = nil
	rec.prev_primary = nil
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
	end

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

	ok, err = pcall(_sample_weapon, rec)

	if not ok then
		_log_error_once("player weapon", err)
	end

	ok, err = pcall(_sample_luggable, rec)

	if not ok then
		_log_error_once("player luggable", err)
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
	mission = {
		active = nil,
		ended = false,
		start_clock = clock,
	}
	mod.panel_visible = false
	mod.panel_mode = "team"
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
local panel_lines = {}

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

-- One player's medals as panel lines (tier families show only the highest tier earned).
local function _medal_lines(medals)
	local n = 0
	local total = 0

	for i = #panel_lines, 1, -1 do
		panel_lines[i] = nil
	end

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

				if n < T.panel_max_lines then
					n = n + 1
					panel_lines[n] = earned > 1 and (earned .. "x " .. def.name) or def.name
				end
			end
		end
	end

	if total > n then
		panel_lines[n + 1] = "+" .. (total - n) .. " " .. mod:localize("panel_more")
	elseif total == 0 then
		panel_lines[1] = mod:localize("panel_none")
	end

	return table.concat(panel_lines, "\n")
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
			column.body = _medal_lines(rec.medals)
			column.used = true
		else
			column.name = ""
			column.sub = ""
			column.body = ""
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
			column.body = _medal_lines(type(entry.medals) == "table" and entry.medals or {})
			column.used = true
		elseif c == 1 and first == 0 then
			column.name = ""
			column.mvp = false
			column.sub = ""
			column.body = mod:localize("history_none")
			column.used = true
		else
			column.name = ""
			column.sub = ""
			column.body = ""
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

		for i = #panel_lines, 1, -1 do
			panel_lines[i] = nil
		end

		local n = 0

		for i = (c - 1) * per_column + 1, math.min(c * per_column, #CATALOG_LIST) do
			local def = CATALOG_LIST[i]
			local count = tonumber(career.medals[def.id]) or 0

			n = n + 1
			panel_lines[n] = count > 0 and (count .. "x " .. def.name) or (GREY .. def.name .. RESET)
		end

		column.name = headers[c] or ""
		column.mvp = false
		column.sub = c == 1 and (mod:localize("career_streak") .. " " .. career.best_streak) or ""
		column.body = table.concat(panel_lines, "\n")
		column.used = true
	end

	return panel_columns
end

-- What the HUD panel shows now: columns and title.
mod.panel_view = function ()
	if mod.panel_mode == "history" then
		local pages = _history_pages()
		local page = math.max(1, math.min(pages, mod.history_page or 1))

		return _history_data(page), mod:localize("panel_title_history") .. "  (" .. page .. "/" .. pages .. ")"
	elseif mod.panel_mode == "career" then
		return _career_data(), mod:localize("panel_title_career")
	end

	return mod.panel_data(), mod:localize("panel_title")
end

local function _show_mode(mode, page)
	if mod.panel_visible and mod.panel_mode == mode and (mode ~= "history" or mod.history_page == page) then
		mod.panel_visible = false
	else
		mod.panel_mode = mode
		mod.history_page = page or 1
		mod.panel_visible = true
	end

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

-- End-of-mission screen: our panel is drawn inside the game's end view (no input is taken from it).
local end_widget = nil
local end_fill_t = -math.huge

local function _draw_end_panel(view, ui_renderer)
	local panel = mod.panel

	if not panel or not ui_renderer or not mod.end_panel_on or not next(recs) then
		return
	end

	if not end_widget then
		end_widget = panel.create_widget("streak_medals_end_panel")
		mod.panel_dirty = true
	end

	if mod.panel_dirty or clock - end_fill_t > 1 then
		mod.panel_dirty = false
		end_fill_t = clock

		panel.fill(end_widget, mod.panel_data(), mod:localize("panel_title_end"))
	end

	-- Follow the end view's own fade: hidden while its rewards summary is open.
	local alpha = view._widget_alpha or 1

	if alpha <= 0 then
		return
	end

	end_widget.alpha_multiplier = alpha

	panel.draw(end_widget, ui_renderer)
end

mod:hook_safe(CLASS.EndView, "on_enter", function (self)
	mod.end_view_active = true
	mod.end_panel_on = mod:get("end_screen") ~= false and mod:is_enabled()
	mod.panel_dirty = true
	end_widget = nil
end)

mod:hook_safe(CLASS.EndView, "on_exit", function (self)
	mod.end_view_active = false
	end_widget = nil
end)

mod:hook_safe(CLASS.EndView, "_draw_widgets", function (self, dt, t, input_service, ui_renderer, render_settings)
	if not mod.end_view_active then
		return
	end

	local ok, err = pcall(_draw_end_panel, self, ui_renderer)

	if not ok then
		_log_error_once("end screen", err)

		mod.end_panel_on = false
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

	-- Luggables are not minions: drop a carrier record once it is too old to be credited.
	for unit, t in pairs(lug_t) do
		if clock - t > T.power_cell_window then
			lug_by[unit] = nil
			lug_t[unit] = nil
		end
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

mod:command("gm_medals", mod:localize("cmd_medals"), function ()
	mod.toggle_panel()
end)

mod:command("gm_history", mod:localize("cmd_history"), function (a)
	local page = math.floor(tonumber(a) or 1)

	_show_mode("history", math.max(1, math.min(_history_pages(), page)))
end)

mod:command("gm_career", mod:localize("cmd_career"), function ()
	_show_mode("career")
end)
