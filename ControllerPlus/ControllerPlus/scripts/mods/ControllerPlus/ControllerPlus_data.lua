local mod = get_mod("ControllerPlus")
local Shared = mod:io_dofile("ControllerPlus/scripts/mods/ControllerPlus/ControllerPlus_shared")

local options = {}
for _, b in ipairs(Shared.BUTTONS) do
	options[#options + 1] = { text = "btn_" .. b.id, value = b.id }
end

local widgets = {}

-- How-to rows at the top. Each row's button prints the full guide to chat.
local help_rows = {}
for i = 1, 4 do
	help_rows[i] = { setting_id = "help_line_" .. i, type = "button", button_text = "help_button", function_name = "show_help_" .. i }
end
widgets[1] = { setting_id = "group_help", type = "group", sub_widgets = help_rows }
for _, group in ipairs(Shared.GROUPS) do
	local subs = {}
	for _, action in ipairs(group.actions) do
		local choices = table.clone(options)
		if action.default_text then choices[1].text = action.default_text end
		subs[#subs + 1] = {
			setting_id = action.id,
			type = "dropdown",
			default_value = "default",
			options = choices,
		}
		if action.id == "push_to_talk" then
			subs[#subs + 1] = { setting_id = "talk_in_menus", type = "checkbox", default_value = false }
		end
	end
	widgets[#widgets + 1] = { setting_id = group.id, type = "group", sub_widgets = subs }
end

widgets[#widgets + 1] = {
	setting_id = "group_special",
	type = "group",
	sub_widgets = {
		{ setting_id = "remember_special", type = "checkbox", default_value = false },
	},
}

widgets[#widgets + 1] = {
	setting_id = "group_vibration",
	type = "group",
	sub_widgets = {
		{
			setting_id = "extra_vibration",
			type = "dropdown",
			default_value = "off",
			options = {
				{ text = "vibration_off", value = "off" },
				{ text = "vibration_enhanced", value = "enhanced" },
				{ text = "vibration_intense", value = "intense" },
			},
		},
		{ setting_id = "test_vibration_row", type = "button", button_text = "test_vibration_button", function_name = "test_vibration" },
	},
}

widgets[#widgets + 1] = {
	setting_id = "group_reset",
	type = "group",
	sub_widgets = {
		{ setting_id = "reset_all", type = "checkbox", default_value = false },
	},
}

return {
	name = mod:localize("mod_name"),
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = { widgets = widgets },
}
