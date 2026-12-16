local mod = get_mod("EZExplanations")

-- Enemy categories for the mod settings: one button per category. Hover shows
-- the enemies in it; pressing prints the list to chat. Lists are built from
-- the game's own enemy data (tags and body armor), names from the game's own
-- text, so they follow patches.

-- English names used only if the game's text can't be read at load time.
local FALLBACK_NAMES = {
	chaos_armored_hound = "Armoured Pox Hound",
	chaos_beast_of_nurgle = "Beast of Nurgle",
	chaos_daemonhost = "Daemonhost",
	chaos_hound = "Pox Hound",
	chaos_lesser_mutated_poxwalker = "Mutated Poxwalker",
	chaos_mutated_poxwalker = "Tentacled Poxwalker",
	chaos_newly_infected = "Groaner",
	chaos_armored_infected = "Moebian 21st",
	chaos_ogryn_bulwark = "Bulwark",
	chaos_ogryn_executor = "Crusher",
	chaos_ogryn_gunner = "Reaper",
	chaos_ogryn_houndmaster = "Pack Master",
	chaos_plague_ogryn = "Plague Ogryn",
	chaos_poxwalker = "Poxwalker",
	chaos_poxwalker_bomber = "Poxburster",
	chaos_poxwalker_spewer = "Poxwalker Spewer",
	chaos_spawn = "Chaos Spawn",
	cultist_assault = "Dreg Stalker",
	cultist_berzerker = "Dreg Rager",
	cultist_captain = "Admonition Champion",
	cultist_flamer = "Dreg Tox Flamer",
	cultist_grenadier = "Dreg Tox Bomber",
	cultist_gunner = "Dreg Gunner",
	cultist_melee = "Dreg Bruiser",
	cultist_mutant = "Mutant",
	cultist_ritualist = "Dreg Ritualist",
	cultist_shocktrooper = "Dreg Shotgunner",
	cultist_vanguard = "Dreg Vanguard",
	renegade_assault = "Scab Stalker",
	renegade_berzerker = "Scab Rager",
	renegade_captain = "Scab Captain",
	renegade_executor = "Scab Mauler",
	renegade_flamer = "Scab Flamer",
	renegade_grenadier = "Scab Bomber",
	renegade_gunner = "Scab Gunner",
	renegade_melee = "Scab Bruiser",
	renegade_netgunner = "Scab Trapper",
	renegade_plasma_gunner = "Scab Plasma Gunner",
	renegade_radio_operator = "Scab Radio Operator",
	renegade_rifleman = "Scab Shooter",
	renegade_shocktrooper = "Scab Shotgunner",
	renegade_sniper = "Scab Sniper",
	renegade_twin_captain = "Rodin Karnak",
	renegade_twin_captain_two = "Rinda Karnak",
	renegade_vanguard = "Scab Vanguard",
	renegade_wizard = "Prophet of Decay",
}

local ARMOR_NOTE = "Main body armor; heads and limbs can differ."

-- id, title, optional short explanation, and how an enemy qualifies.
local CATEGORIES = {
	{ id = "elite", title = "Elites", tag = "elite" },
	{ id = "special", title = "Specialists", tag = "special" },
	{ id = "disabler", title = "Disablers", info = "Specialists that can pin, grab or net you.", tag = "disabler" },
	{ id = "monster", title = "Monstrosities", tag = "monster" },
	{ id = "captain", title = "Captains", tags = { "captain", "cultist_captain" } },
	{ id = "ogryn", title = "Ogryns", info = "Enemies the game tags as Ogryns.", tag = "ogryn" },
	{ id = "horde", title = "Horde (Groaners, Poxwalkers)", info = "The list the \"Groaners, Poxwalkers\" weapon perk uses. It covers every enemy listed here, not only basic Groaners and Poxwalkers.", tag = "horde" },
	{ id = "roamer", title = "Regular troops", info = "Enemies the game tags as regular troops (not Elites or Specialists).", tag = "roamer" },
	{ id = "armor_unarmored", title = "Armor: Unarmored", info = ARMOR_NOTE, armor = "unarmored" },
	{ id = "armor_flak", title = "Armor: Flak", info = ARMOR_NOTE, armor = "armored" },
	{ id = "armor_maniac", title = "Armor: Maniac", info = ARMOR_NOTE, armor = "berserker" },
	{ id = "armor_unyielding", title = "Armor: Unyielding", info = ARMOR_NOTE, armor = "resistant" },
	{ id = "armor_carapace", title = "Armor: Carapace", info = ARMOR_NOTE, armor = "super_armor" },
	{ id = "armor_infested", title = "Armor: Infested", info = ARMOR_NOTE, armor = "disgustingly_resilient" },
}

local function _name(id, breed)
	local key = breed.display_name

	if type(key) == "string" and Localize then
		local ok, text = pcall(Localize, key)

		if ok and type(text) == "string" and text ~= "" and text:sub(1, 1) ~= "<" and text ~= key then
			return text
		end
	end

	return FALLBACK_NAMES[id]
end

local function _qualifies(category, breed)
	if category.armor then
		return breed.armor_type == category.armor
	end

	local tags = breed.tags

	if type(tags) ~= "table" then
		return false
	end

	if category.tag then
		return tags[category.tag] == true
	end

	for _, tag in ipairs(category.tags) do
		if tags[tag] then
			return true
		end
	end

	return false
end

local function _build_lists()
	local Breeds = require("scripts/settings/breed/breeds")
	local lists = {}

	for _, category in ipairs(CATEGORIES) do
		local seen = {}
		local names = {}

		for id, breed in pairs(Breeds) do
			if type(breed) == "table" and breed.faction_name == "chaos" and _qualifies(category, breed) then
				local name = _name(id, breed)

				if name and not seen[name] then
					seen[name] = true
					names[#names + 1] = name
				end
			end
		end

		table.sort(names)
		lists[category.id] = names
	end

	return lists
end

local ok, lists = pcall(_build_lists)

if not ok then
	mod:warning("could not build enemy lists: " .. tostring(lists))

	lists = {}
end

local widgets = {}

for _, category in ipairs(CATEGORIES) do
	local names = lists[category.id]

	if names and #names > 0 then
		local list_text = table.concat(names, ", ")
		local tooltip = category.info and (category.info .. "\n" .. list_text) or list_text

		widgets[#widgets + 1] = {
			setting_id = "ez_enemies_" .. category.id,
			type = "button",
			title = category.title .. " (" .. #names .. ")",
			tooltip = tooltip,
			localize = false,
			button_text = "Show in chat",
			function_name = "ez_show_enemies_" .. category.id,
		}

		mod["ez_show_enemies_" .. category.id] = function()
			mod:echo("%s", category.title .. ": " .. list_text)
		end
	end
end

local options

if #widgets > 0 then
	options = {
		widgets = {
			{
				setting_id = "ez_enemy_categories",
				type = "group",
				title = "Enemy categories (hover to see who is in each)",
				localize = false,
				sub_widgets = widgets,
			},
		},
	}
end

return {
	name = "EZ Explanations",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = options,
}
