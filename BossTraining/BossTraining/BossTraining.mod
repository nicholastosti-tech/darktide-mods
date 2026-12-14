return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`BossTraining` encountered an error loading the Darktide Mod Framework.")

		new_mod("BossTraining", {
			mod_script       = "BossTraining/scripts/mods/BossTraining/BossTraining",
			mod_data         = "BossTraining/scripts/mods/BossTraining/BossTraining_data",
			mod_localization = "BossTraining/scripts/mods/BossTraining/BossTraining_localization",
		})
	end,
	packages = {},
}
