-- Gameplay Achievements: the 20 achievements, tiers and ranks (spec: Reference/Achievements_spec.md, CURRENT LIST).
-- Goal text is the spec wording, minus internal notes. Seals come from the tier; they must add up to 1,000.
-- progress_max: achievements counted across missions show "a / b" in the catalog.

local tiers = {
	bronze = { order = 1, seals = 20, color = { 255, 205, 127, 50 } },
	silver = { order = 2, seals = 30, color = { 255, 200, 205, 215 } },
	gold = { order = 3, seals = 60, color = { 255, 240, 190, 60 } },
	diamond = { order = 4, seals = 88, color = { 255, 120, 220, 255 } },
}

-- Ranks by Purity Seals, lowest first.
local ranks = {
	{ seals = 0, name = "Initiate" },
	{ seals = 100, name = "Acolyte" },
	{ seals = 250, name = "Sanctioned" },
	{ seals = 500, name = "Interrogator" },
	{ seals = 750, name = "Inquisitor" },
	{ seals = 1000, name = "Lord Inquisitor" },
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
		goal = "On Malice threat or higher, kill one of every special type in one mission.",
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
}

return {
	tiers = tiers,
	ranks = ranks,
	list = list,
	total_seals = 1000,
}
