local mod = get_mod("EZSocial")

return {
	name = "EZ Social",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				setting_id = "key_refresh",
				type = "keybind",
				default_value = {},
				keybind_trigger = "pressed",
				keybind_type = "function_call",
				function_name = "refresh_social",
			},
			{
				setting_id = "key_status",
				type = "keybind",
				default_value = {},
				keybind_trigger = "pressed",
				keybind_type = "function_call",
				function_name = "toggle_status",
			},
			{ setting_id = "notify_invites", type = "checkbox", default_value = true },
			{ setting_id = "notify_requests", type = "checkbox", default_value = true },
			{ setting_id = "notify_failures", type = "checkbox", default_value = true },
			{ setting_id = "notify_success", type = "checkbox", default_value = true },
			{ setting_id = "keep_last_list", type = "checkbox", default_value = true },
			{ setting_id = "profile_cache", type = "checkbox", default_value = true },
		},
	},
}
