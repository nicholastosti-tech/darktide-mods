local mod = get_mod("BossTraining")

local function opt(value)
	return { text = "opt_" .. value, value = value }
end

local function mark(short)
	return { setting_id = "mark_" .. short, type = "checkbox", default_value = false }
end

return {
	name = "Boss Training",
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{
				setting_id = "psykhanium_button",
				type = "button",
				button_text = "psykhanium_button_text",
				function_name = "open_meat_grinder",
				tooltip = "psykhanium_button_tip",
			},
			{
				setting_id = "key_toggle_fight",
				type = "keybind",
				default_value = { "f6" },
				keybind_trigger = "pressed",
				keybind_type = "function_call",
				function_name = "toggle_fight",
			},
			{
				setting_id = "key_next_boss",
				type = "keybind",
				default_value = { "f7" },
				keybind_trigger = "pressed",
				keybind_type = "function_call",
				function_name = "next_boss",
			},
			{
				setting_id = "boss",
				type = "dropdown",
				default_value = "twin_sword",
				options = {
					opt("twin_sword"),
					opt("twin_pistol"),
					opt("twins_both"),
					opt("beast_of_nurgle"),
					opt("plague_ogryn"),
					opt("chaos_spawn"),
					opt("scab_captain"),
					opt("dreg_captain"),
					opt("daemonhost"),
				},
			},
			{
				setting_id = "difficulty",
				type = "dropdown",
				default_value = "psykhanium",
				options = {
					opt("psykhanium"),
					opt("sedition"),
					opt("uprising"),
					opt("malice"),
					opt("heresy"),
					opt("damnation"),
					opt("auric"),
				},
			},
			{
				setting_id = "blight_marks",
				type = "group",
				sub_widgets = {
					mark("life_steal"),
					mark("health_regeneration"),
					mark("sacrificial_link"),
					mark("stagger_immunity"),
					mark("cursed_aura"),
					mark("rotflies_aura"),
					mark("captain_stimmed"),
					mark("captain_tactical"),
					mark("upset_stomach"),
					mark("fuming"),
					mark("combustion"),
					mark("malign_influence"),
					mark("shared_flesh"),
					mark("mirror_step"),
					mark("separation_anxiety"),
				},
			},
		},
	},
}
