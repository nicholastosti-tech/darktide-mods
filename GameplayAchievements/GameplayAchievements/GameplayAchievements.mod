return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`GameplayAchievements` encountered an error loading the Darktide Mod Framework.")

		new_mod("GameplayAchievements", {
			mod_script       = "GameplayAchievements/scripts/mods/GameplayAchievements/GameplayAchievements",
			mod_data         = "GameplayAchievements/scripts/mods/GameplayAchievements/GameplayAchievements_data",
			mod_localization = "GameplayAchievements/scripts/mods/GameplayAchievements/GameplayAchievements_localization",
		})
	end,
	packages = {},
}
