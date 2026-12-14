return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`GameplayMedals` encountered an error loading the Darktide Mod Framework.")

		new_mod("GameplayMedals", {
			mod_script       = "GameplayMedals/scripts/mods/GameplayMedals/GameplayMedals",
			mod_data         = "GameplayMedals/scripts/mods/GameplayMedals/GameplayMedals_data",
			mod_localization = "GameplayMedals/scripts/mods/GameplayMedals/GameplayMedals_localization",
		})
	end,
	packages = {},
}
