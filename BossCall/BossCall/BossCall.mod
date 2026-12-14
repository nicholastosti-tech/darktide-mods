return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`BossCall` encountered an error loading the Darktide Mod Framework.")

		new_mod("BossCall", {
			mod_script       = "BossCall/scripts/mods/BossCall/BossCall",
			mod_data         = "BossCall/scripts/mods/BossCall/BossCall_data",
			mod_localization = "BossCall/scripts/mods/BossCall/BossCall_localization",
		})
	end,
	packages = {},
}
