local mod = get_mod("MissionMusic")

return {
	name = "Mission Music",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				setting_id = "filler_strength",
				type = "numeric",
				default_value = 50,
				range = { 10, 100 },
			},
		},
	},
}
