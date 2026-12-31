local mod = get_mod("EZImmersion")
local BUTTONS = mod:io_dofile("EZImmersion/scripts/mods/EZImmersion/EZImmersion_buttons")

local function key(id, function_name)
	return {
		setting_id = id,
		type = "keybind",
		default_value = {},
		keybind_trigger = "pressed",
		keybind_type = "function_call",
		function_name = function_name,
		tooltip = id .. "_tip",
	}
end

local function pad(id)
	local options = {}

	for i, button in ipairs(BUTTONS) do
		options[i] = { text = "pad_" .. button.id, value = button.id }
	end

	return { setting_id = id, type = "dropdown", default_value = "off", options = options, tooltip = "pad_tip" }
end

return {
	name = mod:localize("mod_name"),
	description = mod:localize("mod_description"),
	is_togglable = true,
	options = {
		widgets = {
			{ setting_id = "group_full", type = "group", sub_widgets = { key("full_key", "toggle_full"), pad("full_pad") } },
			{
				setting_id = "group_light",
				type = "group",
				sub_widgets = {
					key("light_key", "toggle_light"),
					pad("light_pad"),
					{ setting_id = "light_size", type = "numeric", default_value = 50, range = { 30, 100 }, tooltip = "light_size_tip" },
					{ setting_id = "light_mates", type = "numeric", default_value = 40, range = { 20, 100 }, tooltip = "light_mates_tip" },
					{ setting_id = "light_crosshair", type = "checkbox", default_value = true, tooltip = "light_crosshair_tip" },
				},
			},
		},
	},
}
