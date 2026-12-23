return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`EZSocial` encountered an error loading the Darktide Mod Framework.")

		new_mod("EZSocial", {
			mod_script       = "EZSocial/scripts/mods/EZSocial/EZSocial",
			mod_data         = "EZSocial/scripts/mods/EZSocial/EZSocial_data",
			mod_localization = "EZSocial/scripts/mods/EZSocial/EZSocial_localization",
		})
	end,
	packages = {},
}
