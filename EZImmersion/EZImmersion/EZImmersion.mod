return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`EZImmersion` encountered an error loading the Darktide Mod Framework.")

		new_mod("EZImmersion", {
			mod_script       = "EZImmersion/scripts/mods/EZImmersion/EZImmersion",
			mod_data         = "EZImmersion/scripts/mods/EZImmersion/EZImmersion_data",
			mod_localization = "EZImmersion/scripts/mods/EZImmersion/EZImmersion_localization",
		})
	end,
	packages = {},
}
