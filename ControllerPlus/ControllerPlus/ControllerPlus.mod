return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`ControllerPlus` encountered an error loading the Darktide Mod Framework.")

		new_mod("ControllerPlus", {
			mod_script       = "ControllerPlus/scripts/mods/ControllerPlus/ControllerPlus",
			mod_data         = "ControllerPlus/scripts/mods/ControllerPlus/ControllerPlus_data",
			mod_localization = "ControllerPlus/scripts/mods/ControllerPlus/ControllerPlus_localization",
		})
	end,
	packages = {},
}
