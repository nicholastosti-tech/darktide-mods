-- Gameplay Achievements: the 20 base achievements plus the Exalted set, tiers and ranks (spec: Reference/Achievements_spec.md, CURRENT LIST).
-- Goal text is the spec wording, minus internal notes. Seals come from the tier; the 20 base ones must add up to 1,000.
-- Exalted achievements add 100 seals each on top (total = 1,000 + 100 x Exalted count).
-- Community achievements (ideas from players) carry their own seals, set by how hard they are, on top again.
-- progress_max: achievements counted across missions show "a / b" in the catalog.

local tiers = {
	bronze = { order = 1, seals = 20, color = { 255, 205, 127, 50 } },
	silver = { order = 2, seals = 30, color = { 255, 200, 205, 215 } },
	gold = { order = 3, seals = 60, color = { 255, 240, 190, 60 } },
	diamond = { order = 4, seals = 88, color = { 255, 120, 220, 255 } },
	exalted = { order = 5, seals = 100, color = { 255, 230, 60, 60 } },
	-- Community: no fixed seals; each entry sets its own `seals` by difficulty.
	community = { order = 6, color = { 255, 70, 230, 140 } },
}

local BASE_SEALS = 1000

-- Ranks by Purity Seals, lowest first.
local ranks = {
	{ seals = 0, name = "Initiate" },
	{ seals = 100, name = "Acolyte" },
	{ seals = 250, name = "Sanctioned" },
	{ seals = 500, name = "Interrogator" },
	{ seals = 750, name = "Inquisitor" },
	{ seals = BASE_SEALS, name = "Lord Inquisitor" },
}

-- Numbered as in the spec.
local list = {
	{
		id = "hellspawns_talon",
		name = "Hellspawn's Talon",
		tier = "diamond",
		goal = "On any Auric mission, use the Devil's Claw sword as your melee weapon from start to finish.",
	},
	{
		id = "weight_of_faith",
		name = "Weight of Faith",
		tier = "silver",
		goal = "On Malice threat or higher, get 50 elite kills with a Heavy Sword in one mission.",
	},
	{
		id = "shovel_knight",
		name = "Shovel Knight",
		tier = "bronze",
		goal = "On Malice threat or higher, get 30 elite kills with the Ogryn shovel in one mission.",
	},
	{
		id = "double_trouble",
		name = "Double Trouble",
		tier = "silver",
		goal = "On Malice threat or higher, get 10 special kills with the double-barrel shotgun in one mission.",
	},
	{
		id = "old_reliable",
		name = "Old Reliable",
		tier = "silver",
		goal = "On Malice threat or higher, get 100 kills with an Infantry Lasgun in one mission.",
	},
	{
		id = "chain_butcher",
		name = "Chain Butcher",
		tier = "bronze",
		goal = "On Malice threat or higher, get 10 elite kills with an Assault Chainaxe or Assault Chainsword in one mission (both count toward one total).",
	},
	{
		id = "voice_of_faith",
		name = "Voice of Faith",
		tier = "diamond",
		goal = "On Havoc 20 or higher, complete a mission as a Zealot with Chorus of Spiritual Fortitude equipped as your ability.",
	},
	{
		id = "spray_and_pray",
		name = "Spray and Pray",
		tier = "gold",
		goal = "On Malice threat or higher, get 10 kills with the Shredder Autopistol from one magazine, without reloading.",
	},
	{
		id = "scavenger",
		name = "Scavenger",
		tier = "silver",
		goal = "On Malice threat or higher, pick up 500 plasteel or diamantine piles yourself, in total across missions. Every pile counts as 1, whatever its size.",
		progress_max = 500,
	},
	{
		id = "every_word",
		name = "Every Word",
		tier = "gold",
		goal = "On Damnation threat or higher, extract carrying a scripture you picked up yourself, on 5 different maps.",
		progress_max = 5,
	},
	{
		id = "combat_medic",
		name = "Combat Medic",
		tier = "bronze",
		goal = "On any threat, use a stimm on 3 different teammates in one mission.",
	},
	{
		id = "collector",
		name = "Collector",
		tier = "gold",
		goal = "On Damnation threat or higher, extract carrying a grimoire you picked up yourself, on 5 different maps.",
		progress_max = 5,
	},
	{
		id = "kats_humble_challenge",
		name = "Kat's Humble Challenge",
		tier = "diamond",
		goal = "Help a teammate earn the penance \"The Bell Tolls for Thee\" (The Orthus Offensive, secret hard mode, Damnation or Auric) in a mission you complete with them.",
	},
	{
		id = "melee_only",
		name = "Melee Only",
		tier = "silver",
		goal = "On Malice threat or higher, complete a mission without firing your ranged weapon.",
	},
	{
		id = "guns_only",
		name = "Guns Only",
		tier = "gold",
		goal = "On Malice threat or higher, complete a mission without a melee kill.",
	},
	{
		id = "unbroken",
		name = "Unbroken",
		tier = "diamond",
		goal = "On Damnation threat or higher, complete a mission without your toughness ever breaking.",
	},
	{
		id = "lone_survivor",
		name = "I Can Do This All Day",
		tier = "gold",
		goal = "On Malice threat or higher, revive teammates 3 times in one mission. The same teammate can count more than once. Only randomly matched human players who are not in your party count; bots do not count.",
	},
	{
		id = "specialist",
		name = "Specialist",
		tier = "silver",
		goal = "On Malice threat or higher, kill one of each of these 7 special enemy types in one mission: Pox Burster, Pox Hound, Mutant, Trapper, Sniper, Flamer and Bomber.",
	},
	{
		id = "off_class",
		name = "Off-Class",
		tier = "bronze",
		goal = "On Malice threat or higher, complete a mission with each of the 4 original classes: Psyker, Ogryn, Veteran and Zealot (other classes do not count).",
		progress_max = 4,
	},
	{
		id = "iron_will",
		name = "Iron Will",
		tier = "diamond",
		goal = "On any Auric mission, finish without picking up any ammo, ammo crates, stimms, medical crates or grenades, and without using a medicae station. Healing from a teammate's medical crate is allowed. Scriptures, grimoires, plasteel, diamantine and mission items are allowed. Grenades and stimms you start the mission with may be used. Hive Scum may use their stimm ability.",
	},
	-- Exalted set (100 seals each; not needed for /saint).
	{
		id = "this_is_atoma",
		name = "THIS, IS, ATOMA!",
		tier = "exalted",
		goal = "Push a Daemonhost off the map so it falls to its death. Any way you knock it off counts. The whole team unlocks it.",
	},
	{
		id = "trials_of_yivar",
		name = "Trials of Yivar",
		tier = "exalted",
		goal = "Win a Havoc mission at rank 30 or higher with exactly 2 human players, the same two from start to finish. Bots are fine. A third player joining, or either of you leaving, fails it.",
	},
	{
		id = "cleanser_of_chaos",
		name = "Cleanser of Chaos",
		tier = "exalted",
		goal = "Deal 1,000,000 damage to bosses yourself in one mission. Only your own boss damage counts, and overkill does not (a 60,000 hit on a boss with 50,000 health left counts 50,000).",
	},
	{
		id = "the_canon_way",
		name = "The Canon Way",
		tier = "exalted",
		goal = "Win a full Auric Maelstrom in a private match with the same 4 human players from start to finish (anyone leaving, even if they rejoin, fails it). The team must be exactly one Psyker, one Zealot, one Veteran and one Ogryn. Zealot blitz: throwing knives only; Ogryn blitz: rock only. Nobody goes down or dies. Only the Veteran may fire a gun or pick up ammo (Psyker staffs are allowed, grenade pickups are fine), and nobody picks up medkits, medicae crates, ammo crates or stimms; heal only at the level's medicae stations (healing from talents is fine, but anyone's health going up while they stand at a medicae crate fails it).",
	},
	{
		id = "thy_jacks",
		name = "Thy Jacks of All Tradiths",
		tier = "exalted",
		goal = "Win a Havoc mission at rank 40 with 4 human players who are all Zealots, the same 4 from start to finish (anyone leaving, even if they rejoin, fails it). No bots.",
	},
	-- Community set (ideas from players; seals set per achievement by difficulty; not needed for /saint).
	{
		id = "ez_does_it",
		name = "EZ Does It",
		tier = "community",
		seals = 75,
		goal = "On Damnation threat or higher, win a mission without ever sprinting and without ever aiming down the sights of your ranged weapon. Everything else is allowed, including bracing a weapon that has no sights. Dying does not reset it: one sprint or one sight aim fails the whole mission. Idea by TostEZ28.",
	},
}

-- Total seals: 1,000 for the base 20 plus 100 per Exalted achievement plus each Community achievement's
-- own seals (computed, not hard-coded).
local exalted_count = 0
local community_seals = 0

for i = 1, #list do
	if list[i].tier == "exalted" then
		exalted_count = exalted_count + 1
	elseif list[i].tier == "community" then
		community_seals = community_seals + (list[i].seals or 0)
	end
end

local total_seals = BASE_SEALS + tiers.exalted.seals * exalted_count + community_seals

-- Top rank sits at the full total.
ranks[#ranks + 1] = { seals = total_seals, name = "Living Saint" }

return {
	tiers = tiers,
	ranks = ranks,
	list = list,
	total_seals = total_seals,
	base_seals = BASE_SEALS,
}
