return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`EZExplanations` encountered an error loading the Darktide Mod Framework.")

		new_mod("EZExplanations", {
			mod_script       = "EZExplanations/scripts/mods/EZExplanations/EZExplanations",
			mod_data         = "EZExplanations/scripts/mods/EZExplanations/EZExplanations_data",
			mod_localization = "EZExplanations/scripts/mods/EZExplanations/EZExplanations_localization",
		})
	end,
	packages = {},
}
