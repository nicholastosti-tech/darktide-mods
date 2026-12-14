return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`MissionMusic` encountered an error loading the Darktide Mod Framework.")

		new_mod("MissionMusic", {
			mod_script       = "MissionMusic/scripts/mods/MissionMusic/MissionMusic",
			mod_data         = "MissionMusic/scripts/mods/MissionMusic/MissionMusic_data",
			mod_localization = "MissionMusic/scripts/mods/MissionMusic/MissionMusic_localization",
		})
	end,
	packages = {},
}
