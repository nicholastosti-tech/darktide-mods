local mod = get_mod("MasteryForge")

return {
	name = "Mastery Forge",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				setting_id = "level_key",
				type = "keybind",
				default_value = { "f" },
				keybind_trigger = "pressed",
				keybind_type = "function_call",
				function_name = "on_level_key",
			},
			{
				setting_id = "credit_reserve",
				type = "numeric",
				default_value = 0,
				range = { 0, 1000000 },
				step_size_value = 10000,
			},
			{
				setting_id = "plasteel_reserve",
				type = "numeric",
				default_value = 0,
				range = { 0, 50000 },
				step_size_value = 500,
			},
			{
				setting_id = "notify_level_ups",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "god_roll_keep",
				type = "checkbox",
				default_value = false,
				sub_widgets = {
					{
						setting_id = "god_roll_total",
						type = "numeric",
						default_value = 380,
						range = { 300, 400 },
					},
				},
			},
		},
	},
}
