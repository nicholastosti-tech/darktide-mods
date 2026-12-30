-- Gameplay Medals v1.5: a few words under each medal on the HUD saying what earned it (en only).
-- Keep each under about 34 characters (two short lines). "Elites" = elites and specialists.
local hints = {}

for n = 2, 11 do
	hints["multi_" .. n] = n .. " elite kills in a quick chain"
end

hints.multi_11 = "11+ elite kills in a quick chain"
hints.multi_20 = "20+ elite kills in a quick chain"

for n = 10, 100, 10 do
	hints["streak_" .. n] = n .. " elite kills without going down"
end

local function tiers(prefix, values, text)
	for _, v in ipairs(values) do
		hints[prefix .. v[1]] = string.format(text, v[2])
	end
end

tiers("titan_", { { "10k", "10k" }, { "20k", "20k" }, { "50k", "50k" }, { "100k", "100k" }, { "250k", "250k" }, { "500k", "500k" }, { "1000k", "750k" } }, "%s boss damage this mission")
tiers("dmg_", { { "100k", "100k" }, { "250k", "250k" }, { "400k", "400k" }, { "600k", "600k" }, { "800k", "800k" }, { "1000k", "1M" } }, "%s non-boss damage this mission")
tiers("kills_", { { 100, 100 }, { 200, 200 }, { 300, 300 }, { 500, 500 }, { 750, 750 }, { 1000, 1000 }, { 1500, 1250 }, { 2000, 1500 } }, "%s kills this mission")
tiers("tank_", { { 1, "500" }, { 2, "1k" }, { 3, "1.5k" }, { 4, "2k" } }, "Soaked %s toughness dmg in one life")
tiers("tag_", { { 1, 20 }, { 2, 50 }, { 3, 100 }, { 4, 150 } }, "Tagged %s enemies in one life")
tiers("lifeline_", { { 1, "1 revive" }, { 3, "2 revives" }, { 5, "3 revives" }, { 7, "4 revives" }, { 10, "5 revives" } }, "%s this mission")
tiers("untouchable_", { { 25, 25 }, { 50, 50 } }, "%s kills without losing health")
tiers("gunslinger_", { { 10, 10 }, { 25, 25 } }, "%s ranged kills in a row")
hints.reaper_20 = "20 ranged kills in 5 seconds (gun or staff shots)"
hints.reaper_40 = "40 kills in 5 seconds"
tiers("monster_hunter_", { { 5, 5 }, { 10, 10 } }, "Team killed %s monsters")

local rest = {
	headhunter = "Elite killed with a weakspot hit",
	critical_judgment = "Elite killed with a crit",
	one_and_done = "Elite killed in one hit",
	executioner = "Crusher, Mauler or Bulwark one-shot",
	longshot = "Ranged kill from 35+ meters",
	double_tap = "2 elite kills within 1 second",
	quick_draw = "Ranged + melee elite kill within 5 seconds",
	back_from_brink = "Elite kill within 5 s of being revived",
	sharpshooter = "5 ranged weakspot kills in a row",
	special_sniper = "10 ranged elite/specialist kills, none by melee",
	collateral = "One shot killed 2+ enemies",
	dead_eye = "3 ranged elite kills in 10 s",
	exterminatus = "10 elite kills in 3 seconds",
	revved_up = "15 melee kills in 5 seconds",
	savior = "Killed a Hound or Trapper holding a teammate",
	guardian_angel = "Killed a Mutant holding a teammate",
	overwatch = "Shot a special or elite attacking a teammate",
	lifted_up = "Pulled up or freed a teammate",
	hold_still = "Stimmed a teammate",
	field_assistant = "Gave or placed a supply crate",
	first_strike = "First elite kill of the mission",
	beep_booper = "Finished a device minigame",
	martyr_skull = "Picked up the Martyr's Skull",
	scripture = "Carried a Scripture to the end",
	grimoire = "Carried a Grimoire to the end",
	power_cell = "Delivered a power cell",
	not_today = "Killed a Mutant mid-charge",
	warp_aegis = "5 blocks in 5 s (or 10 shield hits) beside a teammate",
	lights_out = "Won a Lights Out mission",
	grenadier = "3 elites via one grenade/blitz, or knives in 3 s",
	barrel_boom = "Killed with an exploding barrel",
	unstoppable = "10 kills in one ability use",
	counter_snipe = "Killed the Sniper aiming at you",
	speed_run = "Won in under 15 minutes",
	field_supplier = "A teammate used your crate",
	last_standing = "Revived a teammate as the last one up",
	last_reject = "Last one alive",
	last_round = "Unhurt elite killed by one ranged weakspot hit",
	close_call = "Elite kill under 10% health",
	ledge_clear = "Knocked an enemy off a ledge",
	bulldozer = "Hit 10 enemies at once",
	perfect_guard = "Perfect block",
	warp_edge = "Kill at 95% Peril or heat",
	rallying_cry = "Ability used with 2+ allies near",
	bomb_squad = "Killed a Bomber mid-throw",
	trophy_hunter = "Team killed 3 kinds of monster",
	net_loss = "Killed a Trapper before it fired",
	swift = "Dodged a Trapper's net",
	sit = "Pushed a Pox Hound mid-leap",
	knife_fight = "Melee kill on an elite with its gun out",
	blue_42 = "Melee kill on a Reaper while it was firing",
	heavy_shot = "Ranged kill on a Crusher or Mauler",
	looter = "Picked up Plasteel or Diamantine",
	deep_pockets = "Picked up 100 Plasteel + Diamantine in total",
	dream_on_fire = "10 fire kills in 3 seconds",
	cross_mapped = "Grenade/blitz kill from 30+ m, fire included",
	cow_tipper = "Staggered a Crusher mid-slam",
	safetys_on = "Killed a shooter firing at a teammate",
	devoted = "Saved a teammate within 3 seconds",
	demoted = "Team killed a Captain",
	equally_ugly = "3 specialist types in 5 seconds",
	bubble_burster = "Broke a Captain's void shield",
	twins = "Team killed both Twins",
	oops_sorry = "Destroyed a heretic idol",
	defused = "Killed a Flamer, tank intact",
	gained_lead = "Took the top score",
	up_close = "Melee kill on a monster",
	cleaver = "4 kills with one melee swing",
	pest_control = "Killed every specialist type",
	disabled_disablers = "Killed a Pox Hound, Trapper and Mutant",
	show_stopper = "Killed a Rager before it attacked",
	shock_therapy = "5 electric kills in 10 seconds",
	curb_stomp = "Killing blow on an elite you never hit",
	by_the_book = "15 min, or a full win, never downed",
	cleansed = "Cleansed a full wound of corruption",
	eye_for_an_eye = "Killed the shooter who just hit you",
	frag_out = "10 kills from one grenade/blitz, or 20 in its fire",
	layup = "Killed an elite a teammate pushed or blasted",
	hazard_pay = "Specialist kill while in fire or gas",
	efficient_usage = "50% heal from one Medicae use",
	denied = "Killed a Bomber before it threw",
	beacon = "Lit 5 fires in the dark",
	valiant = "50 kills in 15 s, no damage taken",
	juiced = "An elite or special kill while on a stimm",
	doctor_on_duty = "3 teammates healed at your crate",
	can_opener = "Hit or shoved a Bulwark, killed in 2.5 s",
	jackpot = "A chest gave 3+ items",
	bonk = "3,000 damage with one melee hit, no overkill",
	banisher = "Killed a Daemonhost",
	interdimensional_hero = "Killed a Daemonhost holding a teammate",
	return_to_sender = "Pushed a Poxburster, nobody hurt",
	cold_steel = "250 kills without firing a shot",
	blessed = "15 buffs active at once",
	germaphobe = "Won without taking corruption",
	shoulder_to_shoulder = "Won with nobody going down",
	havoc_forged = "Won a Havoc 40 mission",
	mvp = "Top score of the mission",
}

for id, text in pairs(rest) do
	hints[id] = text
end

-- Enemy medals: 5 / 10 / 15 / 20 kills of one enemy type (T.enemy_types in GameplayMedals.lua).
for enemy, name in pairs({
	hound = "Pox Hound",
	trapper = "Trapper",
	mutant = "Mutant",
	sniper = "Sniper",
	flamer = "Flamer",
	bomber = "Bomber",
	poxburster = "Poxburster",
	crusher = "Crusher",
	mauler = "Mauler",
	bulwark = "Bulwark",
	reaper = "Reaper",
	rager = "Rager",
	gunner = "Gunner",
	shotgunner = "Shotgunner",
	plasma = "Plasma Gunner",
}) do
	for tier = 1, 4 do
		hints["enemy_" .. enemy .. "_" .. tier] = tier * 5 .. " " .. name .. " kills this mission"
	end
end

return hints
