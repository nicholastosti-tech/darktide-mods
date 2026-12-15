local mod = get_mod("GameplayAchievements")

return {
	name = mod:localize("mod_name"),
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				-- Opens or closes the achievement menu (DMF view toggle). Unbound by default.
				setting_id = "open_view_key",
				type = "keybind",
				default_value = {},
				keybind_trigger = "pressed",
				keybind_type = "view_toggle",
				view_name = "gameplay_achievements_view",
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
				setting_id = "toast_seconds",
				type = "numeric",
				default_value = 6,
				range = { 3, 10 },
			},
			{
				setting_id = "debug_echo",
				type = "checkbox",
				default_value = false,
			},
		},
	},
}
