-- Every literal percent sign must be written as two (DMF runs string.format on these strings).
return {
	mod_name = {
		en = "Gameplay Medals",
	},
	mod_description = {
		en = "Medal pop-ups for what you do in a mission: chained elite and special kills (Double Kill up to Decakill, 20 = Cleanser of Heresy), kill streaks every 10 kills up to 100, and many more medals for headshots, saves, revives, boss damage, total damage dealt and more. Everything is counted per mission. A team medal panel with the MVP shows on the end-of-mission screen (or any time with /gm_medals). Client-side and cosmetic only.\n\nChat commands:\n/gm_medals - team medal panel\n/gm_history - your last 10 missions\n/gm_career - all-time medal totals\n/gm_guide - every medal and how to earn it",
	},
	show_multikill = {
		en = "Multi-kill medals",
	},
	show_multikill_description = {
		en = "Show Double Kill, Triple Kill and so on when each kill comes within 4 seconds of the last.",
	},
	show_streak = {
		en = "Kill streak medals",
	},
	show_streak_description = {
		en = "Show a medal every 10 kills (up to 100) without being downed or dying.",
	},
	use_images = {
		en = "Medal art",
	},
	show_hints = {
		en = "Medal hints",
	},
	show_hints_description = {
		en = "Shows a few words under each medal on the HUD saying what earned it.",
	},
	show_kill_distance = {
		en = "Show Kill Distance",
	},
	show_kill_distance_description = {
		en = "Shows how far away the kill was on the Longshot and Cross Mapped pop-ups, in steps of 10 meters (52 m shows 50 m). Longshot also gets its own chest medal for each step: bronze 30, silver 40, gold 50, blue diamond 60, rainbow crystal 70 and up.",
	},
	use_images_description = {
		en = "Shows the medal artwork. The images are downloaded once per game session from the mod's public GitHub page. Turn off to use the plain medals and download nothing.",
	},
	play_sounds = {
		en = "Medal sounds",
	},
	play_sounds_description = {
		en = "Plays the game's own sounds with each medal, bigger as the medals climb. Pick each sound below; /gm_sound lists and plays them.",
	},
	sound_small = {
		en = "Small medal sound",
	},
	sound_small_description = {
		en = "Plays with normal medals, 2-5 kill multi-kills and 10-49 kill streaks.",
	},
	sound_medium = {
		en = "Medium medal sound",
	},
	sound_medium_description = {
		en = "Plays with rare medals, 6-9 kill multi-kills and 50-89 kill streaks.",
	},
	sound_big = {
		en = "Big medal sound",
	},
	sound_big_description = {
		en = "Plays with super medals, 10+ kill multi-kills and 90+ kill streaks.",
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
	cmd_sound = {
		en = "Sound test. /gm_sound lists the sounds, /gm_sound <number> plays one.",
	},
	medal_seconds = {
		en = "Medal time (seconds)",
	},
	medal_seconds_description = {
		en = "How long each medal stays on screen.",
	},
	medal_y = {
		en = "Medal height",
	},
	medal_y_description = {
		en = "Moves the medals up (negative) or down (positive) from the screen center.",
	},
	echo_kills = {
		en = "Log counted kills in chat",
	},
	echo_kills_description = {
		en = "Prints each counted kill in chat. For testing.",
	},
	cmd_test = {
		en = "Preview medals. /gm_test <2-20> for a multi-kill, /gm_test streak <10-100> for a streak medal, /gm_test medal <id> for a new medal (for example headhunter), /gm_test feed for several at once.",
	},
	cmd_test_unknown = {
		en = "Unknown medal id. Examples: headhunter, lifeline_3, titan_1000k, cold_steel.",
	},
	cmd_medals = {
		en = "Shows or hides the team medal panel.",
	},
	show_new_medals = {
		en = "New medal pop-ups",
	},
	show_new_medals_description = {
		en = "Show the pop-up for the newer medals (Headhunter, Savior, Lifeline and so on). They are still counted for the team panel when this is off.",
	},
	feed_slots = {
		en = "Medals shown at once",
	},
	feed_slots_description = {
		en = "How many medals can be on screen side by side. Extra medals wait their turn.",
	},
	end_screen = {
		en = "Team medals on the end screen",
	},
	end_screen_description = {
		en = "Shows every player's medals and the MVP on the end-of-mission screen. Medals the game only reports for you show only in your column.",
	},
	personal_records = {
		en = "Personal records",
	},
	personal_records_description = {
		en = "When you beat your best score, elite kills, damage, boss damage, medals or elite streak in one mission, the end screen's medal view says so. Selected bests appear on the career page. Starts from the missions still saved.",
	},
	record_new = {
		en = "NEW RECORDS",
	},
	record_new_one = {
		en = "NEW RECORD",
	},
	record_was = {
		en = "was",
	},
	record_score = {
		en = "Score",
	},
	record_elites = {
		en = "Elites",
	},
	record_damage = {
		en = "Damage",
	},
	record_boss_damage = {
		en = "Boss damage",
	},
	record_medals = {
		en = "Medals",
	},
	record_streak = {
		en = "Elite streak",
	},
	record_best_score = {
		en = "Best score",
	},
	record_best_elites = {
		en = "Most elites",
	},
	record_best_damage = {
		en = "Most damage",
	},
	record_best_medals = {
		en = "Most medals",
	},
	panel_key = {
		en = "Team medal panel key",
	},
	panel_key_description = {
		en = "Shows or hides the team medal panel, in a mission and on the end screen. Same as /gm_medals.",
	},
	panel_title = {
		en = "GAMEPLAY MEDALS - THIS MISSION",
	},
	panel_title_history = {
		en = "GAMEPLAY MEDALS - LAST MISSIONS",
	},
	panel_title_career = {
		en = "GAMEPLAY MEDALS - ALL TIME",
	},
	history_none = {
		en = "No missions recorded yet.",
	},
	history_won = {
		en = "Won",
	},
	history_lost = {
		en = "Lost",
	},
	career_missions = {
		en = "Missions",
	},
	career_wins = {
		en = "Wins",
	},
	career_mvp = {
		en = "MVP",
	},
	career_medals = {
		en = "Medals",
	},
	career_earned = {
		en = "Earned",
	},
	career_enemy_kills = {
		en = "kills",
	},
	career_one_mission = {
		en = "of one enemy in a mission",
	},
	career_streak = {
		en = "Best elite streak",
	},
	history_streak = {
		en = "Streak",
	},
	medal_commands = {
		en = "Medal Commands (hover for the list)",
	},
	medal_commands_description = {
		en = "Type these in chat:\n/gm_medals - team medal panel (this mission)\n/gm_history - your last 10 missions (/gm_history 2 or 3 for older)\n/gm_career - every medal you have earned, all time\n/gm_guide - every medal and how to earn it (Left / Right keys turn the page)\n\nOr bind keys below.",
	},
	guide_key = {
		en = "Medal guide key",
	},
	guide_key_description = {
		en = "Shows or hides the medal guide: every medal and how to earn it. Left / Right keys (or Up / Down, Xbox D-pad / PS D-pad) turn the page. Same as /gm_guide.",
	},
	cmd_guide = {
		en = "Shows every medal and how to earn it. Left / Right keys turn the page (/gm_guide 2 jumps to page 2).",
	},
	panel_title_guide = {
		en = "GAMEPLAY MEDALS - MEDAL GUIDE",
	},
	panel_guide_hint = {
		en = "(Left / Right keys or Xbox D-pad / PS D-pad Up / Down: turn the page)",
	},
	guide_medals = {
		en = "Medals",
	},
	history_key = {
		en = "Mission history key",
	},
	history_key_description = {
		en = "Shows or hides your last 10 missions and their medals. Same as /gm_history.",
	},
	history_next_key = {
		en = "Mission history: next page key",
	},
	history_next_key_description = {
		en = "Next page of the mission history. If the history is not showing, opens page 1. Same as /gm_history 2.",
	},
	history_prev_key = {
		en = "Mission history: previous page key",
	},
	history_prev_key_description = {
		en = "Previous page of the mission history. If the history is not showing, opens page 1.",
	},
	medals_scroll_down_key = {
		en = "Medal panel: show more medals key",
	},
	medals_scroll_down_key_description = {
		en = "While the medal panel or mission history is open, scrolls every column down to the medals hidden under \"+N more\". On controller, D-pad Down does the same (Xbox D-pad / PS D-pad; while the medal panel is open, the D-pad only scrolls: Blitz and slot 4 are paused until you close it).",
	},
	medals_scroll_up_key = {
		en = "Medal panel: scroll back up key",
	},
	medals_scroll_up_key_description = {
		en = "While the medal panel or mission history is open, scrolls every column back up. On controller, D-pad Up does the same (Xbox D-pad / PS D-pad; while the medal panel is open, the D-pad only scrolls: Blitz and slot 4 are paused until you close it).",
	},
	end_switch_hint = {
		en = "(V / Xbox RS / PS R3: switch view)",
	},
	panel_scroll_hint = {
		en = "(Up / Down keys or Xbox D-pad / PS D-pad Up / Down: more medals)",
	},
	panel_no_more = {
		en = "No more medals",
	},
	panel_medals_from = {
		en = "MEDALS",
	},
	career_key = {
		en = "Career (all-time medals) key",
	},
	career_key_description = {
		en = "Shows or hides every medal you have earned, all time. Page 2 is the enemy medals. Left / Right keys (or Up / Down, Xbox D-pad / PS D-pad) turn the page. Same as /gm_career.",
	},
	cmd_history = {
		en = "Shows your last 10 missions and their medals. /gm_history 2 or 3 for older missions.",
	},
	cmd_career = {
		en = "Shows every medal and how many times you have earned it, all time. Left / Right keys turn the page (/gm_career 2 jumps to the enemy medals).",
	},
	panel_title_end = {
		en = "GAMEPLAY MEDALS - TEAM RESULTS",
	},
	panel_mvp = {
		en = "MVP",
	},
	panel_score = {
		en = "Score",
	},
	panel_kills = {
		en = "Kills",
	},
	panel_elites = {
		en = "Elites",
	},
	panel_none = {
		en = "No medals yet",
	},
	panel_more = {
		en = "more",
	},
	mk_2 = { en = "Double Kill" },
	mk_3 = { en = "Triple Kill" },
	mk_4 = { en = "Quad Kill" },
	mk_5 = { en = "Penta Kill" },
	mk_6 = { en = "Hexa Kill" },
	mk_7 = { en = "Hepta Kill" },
	mk_8 = { en = "Octa Kill" },
	mk_9 = { en = "Nona Kill" },
	mk_10 = { en = "Decakill" },
	mk_11 = { en = "Purgakill" },
	mk_20 = { en = "Cleanser of Heresy" },
	ks_10 = { en = "Purging Spree" },
	ks_20 = { en = "Purging Frenzy" },
	ks_30 = { en = "Loose Cannon" },
	ks_40 = { en = "Cleansing Fire" },
	ks_50 = { en = "Zealous Fury" },
	ks_60 = { en = "Righteous Wrath" },
	ks_70 = { en = "Unstoppable Faith" },
	ks_80 = { en = "Hand of the Emperor" },
	ks_90 = { en = "Living Saint" },
	ks_100 = { en = "Emperor's Chosen" },
	md_headhunter = { en = "Headhunter" },
	md_critical_judgment = { en = "Critical Judgment" },
	md_one_and_done = { en = "One and Done" },
	md_executioner = { en = "Executioner" },
	md_longshot = { en = "Longshot" },
	md_double_tap = { en = "Double Tap" },
	md_quick_draw = { en = "Dexterous" },
	md_untouchable_25 = { en = "Untouchable 25" },
	md_untouchable_50 = { en = "Untouchable 50" },
	md_gunslinger_10 = { en = "Gunslinger 10" },
	md_gunslinger_25 = { en = "Gunslinger 25" },
	md_back_from_brink = { en = "Back from the Brink" },
	md_sharpshooter = { en = "Sharpshooter" },
	md_special_sniper = { en = "Special Sniper" },
	md_collateral = { en = "Collateral" },
	md_dead_eye = { en = "Dead Eye" },
	md_exterminatus = { en = "Exterminatus" },
	md_revved_up = { en = "Revved Up" },
	md_savior = { en = "Savior" },
	md_guardian_angel = { en = "Guardian Angel" },
	md_overwatch = { en = "Overwatch" },
	md_lifeline_1 = { en = "Lifeline I" },
	md_lifeline_3 = { en = "Lifeline II" },
	md_lifeline_5 = { en = "Lifeline III" },
	md_lifeline_7 = { en = "Lifeline IV" },
	md_lifeline_10 = { en = "Lifeline V" },
	md_lifted_up = { en = "On Your Feet" },
	md_hold_still = { en = "Hold Still" },
	md_field_assistant = { en = "Field Assistant" },
	md_first_strike = { en = "First Strike" },
	md_beep_booper = { en = "Beep Booper" },
	md_titan_10k = { en = "Titan Breaker 10k" },
	md_titan_20k = { en = "Titan Breaker 20k" },
	md_titan_50k = { en = "Titan Breaker 50k" },
	md_titan_100k = { en = "Titan Breaker 100k" },
	md_titan_250k = { en = "Titan Breaker 250k" },
	md_titan_500k = { en = "Titan Breaker 500k" },
	md_titan_1000k = { en = "Purifier of Evil" },
	md_dmg_100k = { en = "Just Warming Up" },
	md_dmg_250k = { en = "Loyalist Wrath" },
	md_dmg_400k = { en = "Spill Thy Blood" },
	md_dmg_600k = { en = "Heretic Nightmare" },
	md_dmg_800k = { en = "Holy Eviscerator" },
	md_dmg_1000k = { en = "By The Undying Throne" },
	md_kills_100 = { en = "Bloodied Hands" },
	md_kills_200 = { en = "Cull the Weak" },
	md_kills_300 = { en = "Grim Harvest" },
	md_kills_500 = { en = "Butcher of the Hive" },
	md_kills_750 = { en = "Mere Dominance" },
	md_kills_1000 = { en = "Thousand Fallen" },
	md_kills_1500 = { en = "The Red Tide" },
	md_kills_2000 = { en = "Emperor's Executioner" },
	md_reaper_20 = { en = "Reaper's Hour" },
	md_reaper_40 = { en = "Time Stands Still" },
	md_martyr_skull = { en = "Relic Bearer" },
	md_scripture = { en = "Keeper of the Word" },
	md_grimoire = { en = "Forbidden Knowledge" },
	md_power_cell = { en = "Power Restored" },
	md_not_today = { en = "Not Today" },
	md_warp_aegis = { en = "Meat Shield" },
	md_lights_out = { en = "Lights Out" },
	-- Goals: Grenadier "Kill 3 elites or specialists with one grenade." / Barrel Boom "Kill an enemy with an exploding barrel." /
	-- Unstoppable "Kill 10 enemies during one use of your combat ability." / Counter Snipe "Kill a sniper while its
	-- laser is on you, before it fires." / Speed Run "Win a mission in under 15 minutes." / Field Supplier "A teammate
	-- heals or restocks from a crate you placed." / Back in the Game "Revive or rescue a teammate while you are the only
	-- one still up." / Last Reject Standing "Be the last one alive after the rest of your team dies."
	md_grenadier = { en = "Grenadier" },
	md_barrel_boom = { en = "Barrel Boom" },
	md_unstoppable = { en = "Unstoppable" },
	md_counter_snipe = { en = "Counter Snipe" },
	md_speed_run = { en = "Speed Run" },
	md_field_supplier = { en = "Field Supplier" },
	md_last_standing = { en = "Back in the Game" },
	md_last_reject = { en = "Last Reject Standing" },
	md_tank_1 = { en = "Hold the Line" },
	md_tank_2 = { en = "Iron Bulwark" },
	md_tank_3 = { en = "Unbreakable" },
	md_tank_4 = { en = "Living Fortress" },
	md_tag_1 = { en = "Spotter" },
	md_tag_2 = { en = "Keen Eye" },
	md_tag_3 = { en = "Marked for Death" },
	md_tag_4 = { en = "All-Seeing" },
	md_last_round = { en = "Binked" },
	md_close_call = { en = "Close Call" },
	md_ledge_clear = { en = "See Ya Later" },
	md_bulldozer = { en = "Steamroller" },
	md_perfect_guard = { en = "En Garde" },
	md_warp_edge = { en = "Last Nerve" },
	md_rallying_cry = { en = "Spirits Lifted" },
	md_bomb_squad = { en = "Bomb Squad" },
	md_trophy_hunter = { en = "Bounty Hunter" },
	md_net_loss = { en = "Nothing New for the Collection" },
	md_swift = { en = "Swift" },
	md_sit = { en = "Sit!" },
	md_knife_fight = { en = "Gun to a Knife Fight" },
	md_blue_42 = { en = "Blue 42" },
	md_heavy_shot = { en = "Holy Rounds" },
	md_looter = { en = "Looter" },
	md_deep_pockets = { en = "Deep Pockets" },
	md_dream_on_fire = { en = "My Dream on Fire" },
	md_cross_mapped = { en = "Cross Mapped" },
	md_cow_tipper = { en = "Cow Tipper" },
	md_safetys_on = { en = "Safety's On" },
	md_devoted = { en = "Devoted" },
	md_demoted = { en = "Demoted" },
	md_equally_ugly = { en = "Equally Ugly" },
	md_bubble_burster = { en = "Bubble Burster" },
	md_twins = { en = "Not Enough Sport" },
	md_oops_sorry = { en = "Oops! Sorry!" },
	md_defused = { en = "Safety Check" },
	md_gained_lead = { en = "Gained The Lead" },
	md_up_close = { en = "Up Close and Personal" },
	md_cleaver = { en = "Cleaver" },
	md_pest_control = { en = "Pest Control" },
	md_disabled_disablers = { en = "Disabled Disablers" },
	md_show_stopper = { en = "Show Stopper" },
	md_shock_therapy = { en = "Shock Therapy" },
	md_curb_stomp = { en = "Curb Stomp" },
	md_by_the_book = { en = "By the Book" },
	md_cleansed = { en = "Cleansed" },
	md_eye_for_an_eye = { en = "Eye for an Eye" },
	md_frag_out = { en = "Frag Out" },
	md_layup = { en = "Layup" },
	md_hazard_pay = { en = "Hazard Pay" },
	md_efficient_usage = { en = "Efficient Usage" },
	md_denied = { en = "Denied" },
	md_beacon = { en = "Beacon" },
	md_valiant = { en = "Valiant" },
	md_juiced = { en = "Juiced" },
	md_doctor_on_duty = { en = "Doctor on Duty" },
	md_can_opener = { en = "Can Opener" },
	md_jackpot = { en = "Jackpot" },
	md_bonk = { en = "Bonk" },
	md_banisher = { en = "Banisher" },
	md_interdimensional_hero = { en = "Interdimensional Hero" },
	md_monster_hunter_5 = { en = "Monster Hunter 5" },
	md_monster_hunter_10 = { en = "Monster Hunter 10" },
	md_return_to_sender = { en = "Return to Sender" },
	md_cold_steel = { en = "Cold Steel" },
	md_blessed = { en = "Blessed Beyond Measure" },
	md_germaphobe = { en = "Germaphobe" },
	md_shoulder_to_shoulder = { en = "Fist Bump Yall" },
	md_havoc_forged = { en = "Peaked at 40" },
	md_mvp = { en = "MVP" },
	md_enemy_hound_1 = { en = "Bad Dog I" },
	md_enemy_hound_2 = { en = "Bad Dog II" },
	md_enemy_hound_3 = { en = "Bad Dog III" },
	md_enemy_hound_4 = { en = "Bad Dog IV" },
	md_enemy_trapper_1 = { en = "No Strings Attached I" },
	md_enemy_trapper_2 = { en = "No Strings Attached II" },
	md_enemy_trapper_3 = { en = "No Strings Attached III" },
	md_enemy_trapper_4 = { en = "No Strings Attached IV" },
	md_enemy_mutant_1 = { en = "Grab the Horns I" },
	md_enemy_mutant_2 = { en = "Grab the Horns II" },
	md_enemy_mutant_3 = { en = "Grab the Horns III" },
	md_enemy_mutant_4 = { en = "Grab the Horns IV" },
	md_enemy_sniper_1 = { en = "Laser Pointer I" },
	md_enemy_sniper_2 = { en = "Laser Pointer II" },
	md_enemy_sniper_3 = { en = "Laser Pointer III" },
	md_enemy_sniper_4 = { en = "Laser Pointer IV" },
	md_enemy_flamer_1 = { en = "Fire Drill I" },
	md_enemy_flamer_2 = { en = "Fire Drill II" },
	md_enemy_flamer_3 = { en = "Fire Drill III" },
	md_enemy_flamer_4 = { en = "Fire Drill IV" },
	md_enemy_bomber_1 = { en = "Short Fuse I" },
	md_enemy_bomber_2 = { en = "Short Fuse II" },
	md_enemy_bomber_3 = { en = "Short Fuse III" },
	md_enemy_bomber_4 = { en = "Short Fuse IV" },
	md_enemy_poxburster_1 = { en = "Tick Tock I" },
	md_enemy_poxburster_2 = { en = "Tick Tock II" },
	md_enemy_poxburster_3 = { en = "Tick Tock III" },
	md_enemy_poxburster_4 = { en = "Tick Tock IV" },
	md_enemy_crusher_1 = { en = "Krusty Krusherz I" },
	md_enemy_crusher_2 = { en = "Krusty Krusherz II" },
	md_enemy_crusher_3 = { en = "Krusty Krusherz III" },
	md_enemy_crusher_4 = { en = "Krusty Krusherz IV" },
	md_enemy_mauler_1 = { en = "Axe to Grind I" },
	md_enemy_mauler_2 = { en = "Axe to Grind II" },
	md_enemy_mauler_3 = { en = "Axe to Grind III" },
	md_enemy_mauler_4 = { en = "Axe to Grind IV" },
	md_enemy_bulwark_1 = { en = "Knock Knock I" },
	md_enemy_bulwark_2 = { en = "Knock Knock II" },
	md_enemy_bulwark_3 = { en = "Knock Knock III" },
	md_enemy_bulwark_4 = { en = "Knock Knock IV" },
	md_enemy_reaper_1 = { en = "Reap What You Sow I" },
	md_enemy_reaper_2 = { en = "Reap What You Sow II" },
	md_enemy_reaper_3 = { en = "Reap What You Sow III" },
	md_enemy_reaper_4 = { en = "Reap What You Sow IV" },
	md_enemy_rager_1 = { en = "Anger Management I" },
	md_enemy_rager_2 = { en = "Anger Management II" },
	md_enemy_rager_3 = { en = "Anger Management III" },
	md_enemy_rager_4 = { en = "Anger Management IV" },
	md_enemy_gunner_1 = { en = "Hands Where I Can See Them I" },
	md_enemy_gunner_2 = { en = "Hands Where I Can See Them II" },
	md_enemy_gunner_3 = { en = "Hands Where I Can See Them III" },
	md_enemy_gunner_4 = { en = "Hands Where I Can See Them IV" },
	md_enemy_shotgunner_1 = { en = "Shell Shocked I" },
	md_enemy_shotgunner_2 = { en = "Shell Shocked II" },
	md_enemy_shotgunner_3 = { en = "Shell Shocked III" },
	md_enemy_shotgunner_4 = { en = "Shell Shocked IV" },
	md_enemy_plasma_1 = { en = "Overheated I" },
	md_enemy_plasma_2 = { en = "Overheated II" },
	md_enemy_plasma_3 = { en = "Overheated III" },
	md_enemy_plasma_4 = { en = "Overheated IV" },
	scoreboard = {
		en = "Strike Team Scoreboard",
	},
	scoreboard_description = {
		en = "A full team scoreboard on the end-of-mission screen, with a Total Score and the MVP. Every row can be turned on or off below. Online, special, elite and horde kill counts are close estimates.",
	},
	sb_enabled = {
		en = "Show the scoreboard",
	},
	sb_enabled_description = {
		en = "Adds the Strike Team Scoreboard to the end-of-mission screen.",
	},
	sb_auto_switch = {
		en = "End screen: show scoreboard after (seconds)",
	},
	sb_auto_switch_description = {
		en = "The end screen opens on the medals, then switches to the scoreboard after this many seconds, so you see both without pressing anything. 0 = stay on the medals.",
	},
	sb_view_key = {
		en = "Switch view key",
	},
	sb_view_key_description = {
		en = "Switches the end screen between the scoreboard and the team medals.",
	},
	sb_only_me = {
		en = "Only my column",
	},
	sb_only_me_description = {
		en = "Shows only your own stats on the scoreboard.",
	},
	sb_specials = {
		en = "Specialists Killed",
	},
	sb_elites = {
		en = "Elites Killed",
	},
	sb_boss = {
		en = "Boss Damage",
	},
	sb_boss_description = {
		en = "Damage to Monstrosities and Captains.",
	},
	sb_damage = {
		en = "Damage Dealt",
	},
	sb_damage_description = {
		en = "All damage dealt to enemies.",
	},
	sb_taken = {
		en = "Damage Taken",
	},
	sb_taken_description = {
		en = "Health lost to hits (damage that toughness absorbs is not counted).",
	},
	sb_downs = {
		en = "Downs / Deaths",
	},
	sb_assists = {
		en = "Revives & Rescues",
	},
	sb_assists_description = {
		en = "Revives, rescues, ledge pull-ups and nets removed.",
	},
	sb_score = {
		en = "Total Score",
	},
	sb_score_description = {
		en = "Specialist kill 10, elite kill 15, +1 per 1,000 damage, +1 per 100 boss damage, revive or rescue 25; down -25, death -50, -1 per 20 health lost. The top score is the MVP.",
	},
	sb_horde = {
		en = "Horde Kills",
	},
	sb_melee = {
		en = "Melee Kills",
	},
	sb_ranged = {
		en = "Ranged Kills",
	},
	sb_ammo = {
		en = "Ammo Pickups",
	},
	sb_ammo_description = {
		en = "Counted when a pickup starts.",
	},
	sb_heals = {
		en = "Health Station Uses",
	},
	sb_heals_description = {
		en = "Counted when a station use starts.",
	},
	sb_title = {
		en = "STRIKE TEAM SCOREBOARD",
	},
	sb_section_threat = {
		en = "THREAT REMOVAL",
	},
	sb_section_combat = {
		en = "COMBAT OUTPUT",
	},
	sb_section_survival = {
		en = "SURVIVAL & SUPPORT",
	},
	sb_mission = {
		en = "MISSION",
	},
	sb_won = {
		en = "MISSION SUCCESS",
	},
	sb_lost = {
		en = "MISSION FAILED",
	},
	sb_time = {
		en = "TIME",
	},
	sb_footer = {
		en = "Xbox RS / PS R3 / V: Switch to medals",
	},
	sb_archive_key = {
		en = "Scoreboard archive key",
	},
	sb_archive_key_description = {
		en = "Shows your saved scoreboards (the last 30 missions, newest first) in the hub or a mission. Press again to close. Also: /gm_scoreboard [page]. Other scoreboard mods also use F5; change this key if you run one.",
	},
	page_right_key = {
		en = "Next page key",
	},
	page_right_key_description = {
		en = "Turns the page on whichever screen is open: the next older scoreboard in the archive, or the next page of the medal guide, career or mission history.",
	},
	page_left_key = {
		en = "Previous page key",
	},
	page_left_key_description = {
		en = "Turns the page back on whichever screen is open: the scoreboard archive, the medal guide, the career or the mission history.",
	},
	sb_archive_title = {
		en = "SCOREBOARD ARCHIVE",
	},
	sb_archive_none = {
		en = "NO SAVED SCOREBOARDS YET",
	},
	sb_archive_footer = {
		en = "F5: Close     Right arrow: Older     Left arrow: Newer",
	},
	cmd_sb_archive = {
		en = "Show saved scoreboards (optional page: 1 = newest)",
	},
}
