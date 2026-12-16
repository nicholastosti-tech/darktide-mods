local mod = get_mod("MissionMusic")

return {
	name = "Mission Music",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				setting_id = "show_track_name",
				type = "checkbox",
				default_value = false,
			},
		},
	},
}
