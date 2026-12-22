-- Every literal percent sign must be written as two (DMF runs string.format on these strings).
-- Achievement names and goal text live in GameplayAchievements_catalog.lua.
return {
	mod_name = {
		en = "Gameplay Achievements",
	},
	mod_description = {
		en = "26 achievements: 20 base ones with Bronze, Silver, Gold and Diamond tiers worth 1,000 Purity Seals, plus 5 Exalted ones worth 100 seals each and 1 Community one (a player idea, worth seals by difficulty), for 1,575 Purity Seals in all, and ranks from Initiate to Living Saint. Open the achievement menu with /ach or a hotkey (set it below). Client-side and cosmetic only. All 26 achievements are tracked. Unlock the 20 base achievements to earn the /saint reward: a rainbow message in team chat (Exalted and Community ones are not needed).",
	},
	open_view_key = {
		en = "Achievement menu hotkey",
	},
	open_view_key_description = {
		en = "Opens or closes the achievement menu (same as /ach). Works in the Mourningstar and in missions. Unbound by default.",
	},
	use_images = {
		en = "Achievement art",
	},
	use_images_description = {
		en = "Shows the medal and frame artwork. The images are downloaded once per game session from the mod's public GitHub page. Turn off to use the plain look and download nothing.",
	},
	play_sounds = {
		en = "Unlock sound",
	},
	play_sounds_description = {
		en = "Plays one of the game's own UI sounds when an achievement unlocks. Pick the sound for each tier below.",
	},
	sound_bronze = {
		en = "Bronze sound",
	},
	sound_silver = {
		en = "Silver sound",
	},
	sound_gold = {
		en = "Gold sound",
	},
	sound_diamond = {
		en = "Diamond sound",
	},
	sound_exalted = {
		en = "Exalted sound",
	},
	sound_community = {
		en = "Community sound",
	},
	sound_upgrade_1 = {
		en = "Upgrade tier 1",
	},
	sound_upgrade_2 = {
		en = "Upgrade tier 2",
	},
	sound_upgrade_3 = {
		en = "Upgrade tier 3",
	},
	sound_rank_up_max = {
		en = "Mastery max rank-up",
	},
	sound_rank_up = {
		en = "Mastery rank-up",
	},
	sound_empower_max = {
		en = "Weapon empowered (max)",
	},
	sound_eor_level_up = {
		en = "End-of-round mastery level-up",
	},
	sound_havoc_rank_up = {
		en = "Havoc rank-up",
	},
	sound_objective_complete = {
		en = "Objective complete",
	},
	sound_off = {
		en = "No sound",
	},
	toast_seconds = {
		en = "Unlock pop-up time (seconds)",
	},
	toast_seconds_description = {
		en = "How long each unlock pop-up stays on screen. Several unlocks show one after another.",
	},
	debug_echo = {
		en = "Debug messages",
	},
	debug_echo_description = {
		en = "For testing: shows short [GA] lines in chat for the mission start (map, threat, Havoc rank, late join), each counted kill and its weapon, each failed achievement and the results at the end. Off by default.",
	},

	-- Commands.
	cmd_ach = {
		en = "Achievement menu. /ach opens or closes it. /ach <filter> opens it on a filter: all, unlocked, locked, bronze, silver, gold, diamond, exalted, community. /ach close closes it.",
	},
	cmd_saint = {
		en = "[FULL COMPLETION REWARD] /saint <message> sends your message to team chat in rainbow colors. Needs all 20 base achievements (Exalted and Community ones are not needed). 30 second cooldown.",
	},
	echo_saint_locked = {
		en = "/saint unlocks when all 20 base achievements are done (Exalted and Community ones are not needed). Base achievements left: %s.",
	},
	echo_saint_cooldown = {
		en = "/saint is on cooldown: %s seconds left.",
	},
	echo_saint_usage = {
		en = "Use /saint <message>, for example /saint The Emperor protects.",
	},
	echo_saint_trimmed = {
		en = "/saint message was cut to fit the chat limit (%s bytes; accented letters use more than one).",
	},
	echo_saint_failed = {
		en = "/saint could not send (%s). Team chat works only in a mission with other players.",
	},
	echo_ach_help = {
		en = "Use /ach, /ach close, or /ach with a filter: all, unlocked, locked, bronze, silver, gold, diamond, exalted, community.",
	},
	echo_view_unavailable = {
		en = "The achievement menu can't open right now (loading, or no character yet). Try again in a moment.",
	},
	echo_view_error = {
		en = "Achievement menu error (reported once): %s",
	},
	echo_data_error = {
		en = "Achievement data error: %s achievements and %s seals (expected %s and %s: 20 base worth 1,000 plus 100 per Exalted plus each Community achievement's own seals).",
	},

	-- Unlock pop-up.
	toast_header = {
		en = "ACHIEVEMENT UNLOCKED",
	},
	toast_seals = {
		en = "+%s Purity Seals",
	},

	-- Tiers.
	tier_bronze = {
		en = "Bronze",
	},
	tier_silver = {
		en = "Silver",
	},
	tier_gold = {
		en = "Gold",
	},
	tier_diamond = {
		en = "Diamond",
	},
	tier_exalted = {
		en = "Exalted",
	},
	tier_community = {
		en = "Community",
	},

	-- Catalog.
	catalog_title = {
		en = "GAMEPLAY ACHIEVEMENTS",
	},
	catalog_rules = {
		en = "Malice+ unless stated. Join from the start. Kill, pickup, stimm and revive goals pop at once; the rest need a win.",
	},
	catalog_rank = {
		en = "Rank: %s",
	},
	catalog_unlocked = {
		en = "%s of %s unlocked",
	},
	catalog_seals = {
		en = "%s / %s Purity Seals",
	},
	catalog_next_rank = {
		en = "Next rank: %s at %s seals",
	},
	catalog_top_rank = {
		en = "Highest rank reached",
	},
	catalog_filter = {
		en = "Filter: %s",
	},
	catalog_hint = {
		en = "Scroll: mouse wheel or right stick   |   Filter: click a tab, or Xbox LB / PS L1 and Xbox RB / PS R1   |   Close: Esc, Xbox B / PS Circle, or /ach",
	},
	catalog_empty = {
		en = "Nothing to show for this filter.",
	},
	catalog_row_tier = {
		en = "%s   |   %s Purity Seals",
	},
	catalog_status_unlocked = {
		en = "Unlocked %s",
	},
	catalog_status_progress = {
		en = "Progress %s / %s",
	},
	catalog_status_locked = {
		en = "Locked",
	},
	filter_all = {
		en = "All",
	},
	filter_unlocked = {
		en = "Unlocked",
	},
	filter_locked = {
		en = "Locked",
	},
}
