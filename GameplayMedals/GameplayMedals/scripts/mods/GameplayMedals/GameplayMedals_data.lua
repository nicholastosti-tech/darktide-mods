local mod = get_mod("GameplayMedals")

return {
	name = mod:localize("mod_name"),
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				setting_id = "count_elites",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "count_specials",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "show_multikill",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "show_streak",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "show_new_medals",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "feed_slots",
				type = "numeric",
				default_value = 4,
				range = { 1, 5 },
			},
			{
				setting_id = "end_screen",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "panel_key",
				type = "keybind",
				default_value = {},
				keybind_trigger = "pressed",
				keybind_type = "function_call",
				function_name = "toggle_panel",
			},
			{
				setting_id = "medal_commands",
				type = "group",
				sub_widgets = {
					{
						setting_id = "history_key",
						type = "keybind",
						default_value = {},
						keybind_trigger = "pressed",
						keybind_type = "function_call",
						function_name = "show_history",
					},
					{
						setting_id = "career_key",
						type = "keybind",
						default_value = {},
						keybind_trigger = "pressed",
						keybind_type = "function_call",
						function_name = "show_career",
					},
					{
						setting_id = "history_next_key",
						type = "keybind",
						default_value = {},
						keybind_trigger = "pressed",
						keybind_type = "function_call",
						function_name = "history_next",
					},
					{
						setting_id = "history_prev_key",
						type = "keybind",
						default_value = {},
						keybind_trigger = "pressed",
						keybind_type = "function_call",
						function_name = "history_prev",
					},
				},
			},
			{
				setting_id = "use_images",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "play_sounds",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "medal_seconds",
				type = "numeric",
				default_value = 3,
				range = { 1, 8 },
			},
			{
				setting_id = "medal_y",
				type = "numeric",
				default_value = -360,
				range = { -500, 500 },
			},
			{
				setting_id = "echo_kills",
				type = "checkbox",
				default_value = false,
			},
		},
	},
}
