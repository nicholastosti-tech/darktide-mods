local mod = get_mod("BossCall")

local function text_box(id)
	return { setting_id = id, type = "text", default_value = mod:localize(id .. "_default"), max_length = 80 }
end

return {
	name = "Boss Call",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				setting_id = "fun_messages",
				type = "checkbox",
				default_value = false,
				sub_widgets = {
					text_box("fun_hexbound"),
					text_box("fun_daemonhost"),
					text_box("fun_twins"),
					text_box("fun_captain"),
					text_box("fun_weakened"),
					text_box("fun_monster"),
				},
			},
		},
	},
}
