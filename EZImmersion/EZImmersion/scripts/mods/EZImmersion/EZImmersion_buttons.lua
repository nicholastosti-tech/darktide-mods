-- Controller choices: setting value -> the button to press and, for the combos, the one to hold first.
-- Names are the game's own, without the "xbox_controller_" or "ps4_controller_" in front.
local function choice(id, xbox, ps, hold_xbox, hold_ps)
	return {
		id = id,
		press = { xbox_controller = xbox, ps4_controller = ps },
		hold = hold_xbox and { xbox_controller = hold_xbox, ps4_controller = hold_ps },
	}
end

return {
	{ id = "off" },
	choice("view_up", "d_up", "d_up", "back", "touch"),
	choice("view_down", "d_down", "d_down", "back", "touch"),
	choice("view_left", "d_left", "d_left", "back", "touch"),
	choice("view_right", "d_right", "d_right", "back", "touch"),
	choice("sticks", "right_thumb", "r3", "left_thumb", "l3"),
	choice("d_up", "d_up", "d_up"),
	choice("d_down", "d_down", "d_down"),
	choice("d_left", "d_left", "d_left"),
	choice("d_right", "d_right", "d_right"),
	choice("left_stick", "left_thumb", "l3"),
	choice("right_stick", "right_thumb", "r3"),
}
