return {
	run = function()
		fassert(rawget(_G, "new_mod"), "`MasteryForge` encountered an error loading the Darktide Mod Framework.")

		new_mod("MasteryForge", {
			mod_script       = "MasteryForge/scripts/mods/MasteryForge/MasteryForge",
			mod_data         = "MasteryForge/scripts/mods/MasteryForge/MasteryForge_data",
			mod_localization = "MasteryForge/scripts/mods/MasteryForge/MasteryForge_localization",
		})
	end,
	packages = {},
}
