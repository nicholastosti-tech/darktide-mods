-- EZ Social Status screen: layout, header, list rows and buttons. Only materials that need no extra
-- package are used. Look and method reused from our own Gameplay Achievements menu.
local UIWidget = require("scripts/managers/ui/ui_widget")
local UIWorkspaceSettings = require("scripts/settings/ui/ui_workspace_settings")

local PANEL_W = 1440
local LIST_W = 1400
local LIST_Y = 150
local LIST_H = 780
local ROW_H = 50
local HEADER_H = 54
local NOTE_H = 36
local PAD = 20
local NAME_W = 420
local STATE_W = 400
local DETAIL_X = PAD + NAME_W + 10
local DETAIL_W = LIST_W - DETAIL_X - STATE_W - PAD - 10

-- Colors are { alpha, red, green, blue }.
local COLORS = {
	good = { 255, 130, 210, 110 },
	wait = { 255, 235, 200, 120 },
	bad = { 255, 230, 110, 80 },
	dim = { 255, 150, 150, 150 },
}

local scenegraph_definition = {
	screen = UIWorkspaceSettings.screen,
	header = {
		parent = "screen",
		horizontal_alignment = "center",
		vertical_alignment = "top",
		size = { PANEL_W, 110 },
		position = { 0, 30, 10 },
	},
	-- Top-left corner of the list (the grid element places itself here).
	list_pivot = {
		parent = "screen",
		horizontal_alignment = "left",
		vertical_alignment = "top",
		size = { 0, 0 },
		position = { (1920 - PANEL_W) / 2, LIST_Y, 20 },
	},
}

local function _text(id, font_type, font_size, color, x, y, w, h, z, horizontal)
	return {
		pass_type = "text",
		value = "",
		value_id = id,
		style_id = id,
		style = {
			font_type = font_type,
			font_size = font_size,
			drop_shadow = true,
			text_horizontal_alignment = horizontal or "left",
			text_vertical_alignment = "center",
			text_color = color,
			size = { w, h },
			offset = { x, y, z },
		},
	}
end

local widget_definitions = {
	-- Nearly solid, so the Social menu behind it does not show through the text.
	background = UIWidget.create_definition({
		{
			pass_type = "rect",
			style = {
				color = { 250, 0, 0, 0 },
				offset = { 0, 0, 0 },
			},
		},
		{
			pass_type = "texture",
			value = "content/ui/materials/backgrounds/terminal_basic",
			style = {
				scale_to_material = true,
				color = Color.terminal_grid_background_gradient(255, true),
				size_addition = { 40, 40 },
				offset = { -20, -20, 1 },
			},
		},
	}, "screen"),
	header = UIWidget.create_definition({
		_text("title", "friz_quadrata", 40, Color.terminal_text_header(255, true), 0, 0, PANEL_W, 60, 2, "center"),
		_text("fresh", "proxima_nova_bold", 20, Color.terminal_text_body(255, true), 0, 64, PANEL_W, 30, 2, "center"),
	}, "header"),
}

local blueprints = {
	spacer = {
		size = { LIST_W, 10 },
	},
	header = {
		size = { LIST_W, HEADER_H },
		pass_template = {
			_text("name", "itc_novarese_bold", 26, Color.terminal_text_header(255, true), PAD, 8, LIST_W - PAD * 2, HEADER_H - 12, 3),
			{
				pass_type = "rect",
				style_id = "line",
				style = {
					color = Color.terminal_frame(255, true),
					size = { LIST_W - PAD * 2, 2 },
					offset = { PAD, HEADER_H - 4, 2 },
				},
			},
		},
		init = function (parent, widget, element)
			widget.content.name = element.row.name
		end,
	},
	note = {
		size = { LIST_W, NOTE_H },
		pass_template = {
			_text("name", "proxima_nova_bold", 20, { 255, 150, 150, 150 }, PAD, 0, LIST_W - PAD * 2, NOTE_H, 3),
		},
		init = function (parent, widget, element)
			widget.content.name = element.row.name
		end,
	},
	row = {
		size = { LIST_W, ROW_H },
		pass_template = {
			{
				pass_type = "texture",
				style_id = "background",
				value = "content/ui/materials/backgrounds/default_square",
				style = {
					color = Color.terminal_background(nil, true),
					offset = { 0, 0, 0 },
				},
			},
			{
				pass_type = "texture",
				style_id = "frame",
				value = "content/ui/materials/frames/frame_tile_2px",
				style = {
					color = Color.terminal_frame(nil, true),
					offset = { 0, 0, 1 },
				},
			},
			_text("name", "proxima_nova_bold", 22, { 255, 240, 240, 240 }, PAD, 0, NAME_W, ROW_H, 3),
			_text("detail", "proxima_nova_bold", 18, { 255, 180, 180, 180 }, DETAIL_X, 0, DETAIL_W, ROW_H, 3),
			_text("state", "proxima_nova_bold", 20, { 255, 240, 240, 240 }, LIST_W - PAD - STATE_W, 0, STATE_W, ROW_H, 3, "right"),
		},
		init = function (parent, widget, element)
			local row = element.row
			local color = COLORS[row.color] or COLORS.dim

			widget.content.name = row.name
			widget.content.detail = row.detail
			widget.content.state = row.state
			widget.style.state.text_color = { color[1], color[2], color[3], color[4] }
		end,
	},
}

return {
	scenegraph_definition = scenegraph_definition,
	widget_definitions = widget_definitions,
	blueprints = blueprints,
	list_grid_settings = {
		scrollbar_width = 7,
		use_terminal_background = true,
		title_height = 0,
		enable_gamepad_scrolling = false, -- the view scrolls with the right stick itself
		grid_spacing = { 0, 6 },
		grid_size = { LIST_W, LIST_H },
		mask_size = { PANEL_W, LIST_H },
		edge_padding = PANEL_W - LIST_W,
	},
	legend_inputs = {
		{
			input_action = "back",
			on_pressed_callback = "_on_back_pressed",
			display_name = "loc_class_selection_button_back",
			alignment = "left_alignment",
		},
		{
			input_action = "hotkey_item_inspect",
			on_pressed_callback = "_on_refresh_pressed",
			display_name = "loc_ez_social_refresh",
			alignment = "right_alignment",
		},
	},
}
