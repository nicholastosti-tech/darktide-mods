-- Shared lists for ControllerPlus (data + script).
local Shared = {}

-- Button choices: setting value -> { xbox key, playstation key }
Shared.BUTTONS = {
	{ id = "default", xbox = nil,                              ps = nil },
	{ id = "a",       xbox = "xbox_controller_a",              ps = "ps4_controller_cross" },
	{ id = "b",       xbox = "xbox_controller_b",              ps = "ps4_controller_circle" },
	{ id = "x",       xbox = "xbox_controller_x",              ps = "ps4_controller_square" },
	{ id = "y",       xbox = "xbox_controller_y",              ps = "ps4_controller_triangle" },
	{ id = "lb",      xbox = "xbox_controller_left_shoulder",  ps = "ps4_controller_l1" },
	{ id = "rb",      xbox = "xbox_controller_right_shoulder", ps = "ps4_controller_r1" },
	{ id = "lt",      xbox = "xbox_controller_left_trigger",   ps = "ps4_controller_l2" },
	{ id = "rt",      xbox = "xbox_controller_right_trigger",  ps = "ps4_controller_r2" },
	{ id = "ls",      xbox = "xbox_controller_left_thumb",     ps = "ps4_controller_l3" },
	{ id = "rs",      xbox = "xbox_controller_right_thumb",    ps = "ps4_controller_r3" },
	{ id = "d_up",    xbox = "xbox_controller_d_up",           ps = "ps4_controller_d_up" },
	{ id = "d_down",  xbox = "xbox_controller_d_down",         ps = "ps4_controller_d_down" },
	{ id = "d_left",  xbox = "xbox_controller_d_left",         ps = "ps4_controller_d_left" },
	{ id = "d_right", xbox = "xbox_controller_d_right",        ps = "ps4_controller_d_right" },
	-- Combos: hold the first button, press the second. Game format "hold+press".
	{ id = "c_ls_rs", xbox = "xbox_controller_left_thumb+xbox_controller_right_thumb", ps = "ps4_controller_l3+ps4_controller_r3" },
	{ id = "c_lb_rb", xbox = "xbox_controller_left_shoulder+xbox_controller_right_shoulder", ps = "ps4_controller_l1+ps4_controller_r1" },
	{ id = "c_lb_du", xbox = "xbox_controller_left_shoulder+xbox_controller_d_up", ps = "ps4_controller_l1+ps4_controller_d_up" },
	{ id = "c_lb_dd", xbox = "xbox_controller_left_shoulder+xbox_controller_d_down", ps = "ps4_controller_l1+ps4_controller_d_down" },
	{ id = "c_lb_dl", xbox = "xbox_controller_left_shoulder+xbox_controller_d_left", ps = "ps4_controller_l1+ps4_controller_d_left" },
	{ id = "c_lb_dr", xbox = "xbox_controller_left_shoulder+xbox_controller_d_right", ps = "ps4_controller_l1+ps4_controller_d_right" },
	{ id = "c_rb_du", xbox = "xbox_controller_right_shoulder+xbox_controller_d_up", ps = "ps4_controller_r1+ps4_controller_d_up" },
	{ id = "c_rb_dd", xbox = "xbox_controller_right_shoulder+xbox_controller_d_down", ps = "ps4_controller_r1+ps4_controller_d_down" },
	{ id = "c_rb_dl", xbox = "xbox_controller_right_shoulder+xbox_controller_d_left", ps = "ps4_controller_r1+ps4_controller_d_left" },
	{ id = "c_rb_dr", xbox = "xbox_controller_right_shoulder+xbox_controller_d_right", ps = "ps4_controller_r1+ps4_controller_d_right" },
	{ id = "c_lb_a", xbox = "xbox_controller_left_shoulder+xbox_controller_a", ps = "ps4_controller_l1+ps4_controller_cross" },
	{ id = "c_lb_b", xbox = "xbox_controller_left_shoulder+xbox_controller_b", ps = "ps4_controller_l1+ps4_controller_circle" },
	{ id = "c_lb_x", xbox = "xbox_controller_left_shoulder+xbox_controller_x", ps = "ps4_controller_l1+ps4_controller_square" },
	{ id = "c_lb_y", xbox = "xbox_controller_left_shoulder+xbox_controller_y", ps = "ps4_controller_l1+ps4_controller_triangle" },
}

-- Actions we let players move. id = setting name; aliases = the game's input names it moves.
-- Some game inputs must move together (the game treats them as one button).
Shared.GROUPS = {
	{ id = "group_movement", actions = {
		{ id = "jump",   aliases = { "jump" } },
		{ id = "dodge",  aliases = { "dodge" } },
		{ id = "crouch", aliases = { "crouch" } },
		{ id = "sprint", aliases = { "sprint" } },
	} },
	{ id = "group_combat", actions = {
		{ id = "action_one",      aliases = { "action_one" } },
		{ id = "action_two",      aliases = { "action_two" } },
		{ id = "weapon_extra",    aliases = { "weapon_extra" } },
		{ id = "weapon_reload",   aliases = { "weapon_reload" } },
		{ id = "interact",        aliases = { "interact" } },
		{ id = "quick_wield",     aliases = { "quick_wield", "interact_inspect" } },
		{ id = "grenade_ability", aliases = { "grenade_ability" } },
		{ id = "combat_ability",  aliases = { "combat_ability" } },
	} },
	{ id = "group_team", actions = {
		-- On controller the game needs Tag and Comms Wheel on one button (tap = tag, hold = wheel).
		{ id = "smart_tag", aliases = { "smart_tag", "com_wheel" } },
		-- The game only gives this a keyboard key, so its default here is no controller button.
		{ id = "push_to_talk", aliases = { "voip_push_to_talk" }, default_text = "btn_none" },
	} },
}

return Shared
