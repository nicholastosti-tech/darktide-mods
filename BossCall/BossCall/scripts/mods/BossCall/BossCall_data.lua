local mod = get_mod("BossCall")

local function announce(id)
	return { setting_id = id, type = "checkbox", default_value = true }
end

local COLOR_IDS = { "default", "red", "orange", "yellow", "lime", "green", "light_green", "cyan", "blue", "purple", "violet", "pink", "white" }

local function color_pick(id)
	local options = {}
	for _, c in ipairs(COLOR_IDS) do
		options[#options + 1] = { text = "color_opt_" .. c, value = c }
	end
	return { setting_id = id, type = "dropdown", default_value = "default", options = options }
end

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
				setting_id = "team_chat",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "call_mode",
				type = "dropdown",
				default_value = "team",
				options = {
					{ text = "call_mode_team", value = "team" },
					{ text = "call_mode_private", value = "private" },
				},
			},
			{
				setting_id = "call_where",
				type = "dropdown",
				default_value = "all",
				options = {
					{ text = "call_where_all", value = "all" },
					{ text = "call_where_havoc", value = "havoc" },
				},
			},
			{
				setting_id = "skip_repeats",
				type = "checkbox",
				default_value = true,
			},
			{
				setting_id = "key_toggle_team_chat",
				type = "keybind",
				default_value = {},
				keybind_trigger = "pressed",
				keybind_type = "function_call",
				function_name = "toggle_team_chat",
			},
			{
				setting_id = "announce_group",
				type = "group",
				sub_widgets = {
					announce("announce_beast_of_nurgle"),
					announce("announce_plague_ogryn"),
					announce("announce_chaos_spawn"),
					announce("announce_houndmaster"),
					announce("announce_scab_captain"),
					announce("announce_dreg_captain"),
					announce("announce_twins"),
					announce("announce_daemonhost"),
					announce("announce_hexbound"),
					announce("announce_other"),
				},
			},
			{
				setting_id = "color_group",
				type = "group",
				sub_widgets = {
					color_pick("color_monster"),
					color_pick("color_weakened"),
					color_pick("color_captain"),
					color_pick("color_twins"),
					color_pick("color_daemonhost"),
					color_pick("color_hexbound"),
				},
			},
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
