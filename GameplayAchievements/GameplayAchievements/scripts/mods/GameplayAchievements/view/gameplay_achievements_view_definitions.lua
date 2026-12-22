-- Gameplay Achievements menu: layout (scenegraph), fixed widgets (background, header, filter tabs, hint),
-- the list's grid settings and the input legend. The list rows are in gameplay_achievements_view_blueprints.
-- Look: the game's terminal colors and frames (as on the Penances screen). Only materials that need no
-- extra package are always drawn; the Penances corner frames are drawn only while the game already has
-- the Penances package loaded (the view sets content.penance_art).
local mod = get_mod("GameplayAchievements")
local ButtonPassTemplates = require("scripts/ui/pass_templates/button_pass_templates")
local ColorUtilities = require("scripts/utilities/ui/colors")
local UISoundEvents = require("scripts/settings/ui/ui_sound_events")
local UIWidget = require("scripts/managers/ui/ui_widget")
local UIWorkspaceSettings = require("scripts/settings/ui/ui_workspace_settings")

local Blueprints = mod:io_dofile("GameplayAchievements/scripts/mods/GameplayAchievements/view/gameplay_achievements_view_blueprints")
local SIZES = Blueprints.sizes

-- Colors are { alpha, red, green, blue }.
local GOLD = { 255, 200, 160, 70 }
local BAR_BACK = { 255, 45, 40, 32 }

-- ---------------------------------------------------------------------------------------------------
-- Sizes (1920 x 1080 layout; the game scales it to the screen).
-- ---------------------------------------------------------------------------------------------------
local PANEL_W = SIZES.list_window_width -- header and list share one width
local BANNER_W = 920 -- banner art is 1202 x 139
local BANNER_H = 106
local BOX_Y = 112 -- header box under the banner
local BOX_H = 118
local PAD = 24
local SEAL_W = 22 -- purity seal art is 91 x 165
local SEAL_H = 40
local BAR_W = PANEL_W - PAD * 2
local TAB_COUNT = #mod.FILTER_ORDER
local TAB_W = 132 -- 9 tabs (Community added) keep the row as wide as the old 8 x 150
local TAB_H = 40
local TAB_GAP = 8
local TABS_W = TAB_COUNT * TAB_W + (TAB_COUNT - 1) * TAB_GAP
local TABS_Y = 246
local LIST_Y = 300
local LIST_H = SIZES.list_height

local scenegraph_definition = {
	screen = UIWorkspaceSettings.screen,
	-- Penances corner frames (same sizes as the game's Penances screen).
	corner_top_left = {
		parent = "screen",
		horizontal_alignment = "left",
		vertical_alignment = "top",
		size = { 112, 230 },
		position = { 0, 0, 62 },
	},
	corner_top_right = {
		parent = "screen",
		horizontal_alignment = "right",
		vertical_alignment = "top",
		size = { 112, 230 },
		position = { 0, 0, 62 },
	},
	corner_bottom_left = {
		parent = "screen",
		horizontal_alignment = "left",
		vertical_alignment = "bottom",
		size = { 128, 184 },
		position = { 0, 0, 62 },
	},
	corner_bottom_right = {
		parent = "screen",
		horizontal_alignment = "right",
		vertical_alignment = "bottom",
		size = { 128, 184 },
		position = { 0, 0, 62 },
	},
	header = {
		parent = "screen",
		horizontal_alignment = "center",
		vertical_alignment = "top",
		size = { PANEL_W, BOX_Y + BOX_H },
		position = { 0, 12, 10 },
	},
	tabs = {
		parent = "screen",
		horizontal_alignment = "center",
		vertical_alignment = "top",
		size = { TABS_W, TAB_H },
		position = { 0, TABS_Y, 10 },
	},
	-- Top-left corner of the list (the grid element places itself here).
	list_pivot = {
		parent = "screen",
		horizontal_alignment = "left",
		vertical_alignment = "top",
		size = { 0, 0 },
		position = { (1920 - PANEL_W) / 2, LIST_Y, 20 },
	},
	hint = {
		parent = "screen",
		horizontal_alignment = "center",
		vertical_alignment = "top",
		size = { PANEL_W, 26 },
		position = { 0, LIST_Y + LIST_H + 8, 10 },
	},
}

-- ---------------------------------------------------------------------------------------------------
-- Pass helpers.
-- ---------------------------------------------------------------------------------------------------
local function _text_style(font_type, font_size, color, x, y, w, h, z, horizontal, vertical)
	return {
		font_type = font_type,
		font_size = font_size,
		drop_shadow = true,
		text_horizontal_alignment = horizontal or "left",
		text_vertical_alignment = vertical or "top",
		text_color = color,
		size = { w, h },
		offset = { x, y, z },
	}
end

local function _text(id, font_type, font_size, color, x, y, w, h, z, horizontal, vertical)
	return {
		pass_type = "text",
		value = "",
		value_id = id,
		style_id = id,
		style = _text_style(font_type, font_size, color, x, y, w, h, z, horizontal, vertical),
	}
end

-- A downloaded image: drawn only once its texture is set in style.material_values.texture_map.
local function _image(id, x, y, w, h, z)
	return {
		pass_type = "texture",
		style_id = id,
		value = "content/ui/materials/base/ui_default_base",
		style = {
			color = { 255, 255, 255, 255 },
			size = { w, h },
			offset = { x, y, z },
			material_values = {},
		},
		visibility_function = function (content, style)
			return style.material_values.texture_map ~= nil
		end,
	}
end

local function _penance_art_visible(content)
	return content.penance_art == true
end

-- ---------------------------------------------------------------------------------------------------
-- Filter tab: a terminal-style button (hover and selected colors as the game's terminal buttons).
-- ---------------------------------------------------------------------------------------------------
local function _tab_frame_change(content, style)
	local hotspot = content.hotspot
	local color = style.default_color

	if hotspot.is_selected or hotspot.is_focused then
		color = style.selected_color
	elseif hotspot.is_hover then
		color = style.hover_color
	end

	local progress = math.max(hotspot.anim_hover_progress or 0, hotspot.anim_select_progress or 0, hotspot.anim_focus_progress or 0)

	ColorUtilities.color_lerp(style.default_color, color, progress, style.color)
end

local function _tab_text_change(content, style)
	local hotspot = content.hotspot
	local color = style.default_color

	if hotspot.is_selected or hotspot.is_hover or hotspot.is_focused then
		color = style.selected_color
	end

	style.text_color[1], style.text_color[2], style.text_color[3], style.text_color[4] = color[1], color[2], color[3], color[4]
end

local function _tab_definition()
	return UIWidget.create_definition({
		{
			pass_type = "hotspot",
			content_id = "hotspot",
			style = {
				on_hover_sound = UISoundEvents.default_mouse_hover,
				on_pressed_sound = UISoundEvents.default_click,
			},
		},
		{
			pass_type = "texture",
			style_id = "background",
			value = "content/ui/materials/backgrounds/default_square",
			style = {
				color = Color.terminal_background(nil, true),
				default_color = Color.terminal_background(nil, true),
				selected_color = Color.terminal_background_selected(nil, true),
			},
			change_function = ButtonPassTemplates.terminal_button_change_function,
		},
		{
			pass_type = "texture",
			style_id = "background_gradient",
			value = "content/ui/materials/gradients/gradient_vertical",
			style = {
				color = Color.terminal_background_gradient(nil, true),
				default_color = Color.terminal_background_gradient(nil, true),
				selected_color = Color.terminal_frame_selected(nil, true),
				offset = { 0, 0, 1 },
			},
			change_function = function (content, style)
				ButtonPassTemplates.terminal_button_change_function(content, style)
				ButtonPassTemplates.terminal_button_hover_change_function(content, style)
			end,
		},
		{
			pass_type = "texture",
			style_id = "frame",
			value = "content/ui/materials/frames/frame_tile_2px",
			style = {
				color = Color.terminal_frame(nil, true),
				default_color = Color.terminal_frame(nil, true),
				selected_color = Color.terminal_frame_selected(nil, true),
				hover_color = Color.terminal_frame_hover(nil, true),
				offset = { 0, 0, 2 },
			},
			change_function = _tab_frame_change,
		},
		{
			pass_type = "texture",
			style_id = "corner",
			value = "content/ui/materials/frames/frame_corner_2px",
			style = {
				color = Color.terminal_corner(nil, true),
				default_color = Color.terminal_corner(nil, true),
				selected_color = Color.terminal_corner_selected(nil, true),
				hover_color = Color.terminal_corner_hover(nil, true),
				offset = { 0, 0, 3 },
			},
			change_function = _tab_frame_change,
		},
		{
			pass_type = "text",
			style_id = "text",
			value_id = "text",
			value = "",
			style = {
				font_type = "proxima_nova_bold",
				font_size = 20,
				drop_shadow = true,
				text_horizontal_alignment = "center",
				text_vertical_alignment = "center",
				text_color = Color.terminal_text_body_sub_header(255, true),
				default_color = Color.terminal_text_body_sub_header(255, true),
				selected_color = Color.terminal_text_header(255, true),
				offset = { 0, 0, 4 },
			},
			change_function = _tab_text_change,
		},
	}, "tabs", nil, { TAB_W, TAB_H })
end

-- ---------------------------------------------------------------------------------------------------
-- Widgets.
-- ---------------------------------------------------------------------------------------------------
local widget_definitions = {
	-- Dark terminal backdrop over the whole screen (the game world shows faintly through it).
	background = UIWidget.create_definition({
		{
			pass_type = "rect",
			style = {
				color = { 225, 0, 0, 0 },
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
	-- Penances corner frames, drawn only while the Penances package is already loaded.
	penance_frames = UIWidget.create_definition({
		{
			pass_type = "texture",
			scenegraph_id = "corner_top_left",
			value = "content/ui/materials/frames/screen/achievements_02_upper",
			visibility_function = _penance_art_visible,
		},
		{
			pass_type = "texture_uv",
			scenegraph_id = "corner_top_right",
			value = "content/ui/materials/frames/screen/achievements_02_upper",
			style = {
				uvs = {
					{ 1, 0 },
					{ 0, 1 },
				},
			},
			visibility_function = _penance_art_visible,
		},
		{
			pass_type = "texture",
			scenegraph_id = "corner_bottom_left",
			value = "content/ui/materials/frames/screen/achievements_02_lower",
			visibility_function = _penance_art_visible,
		},
		{
			pass_type = "texture",
			scenegraph_id = "corner_bottom_right",
			value = "content/ui/materials/frames/screen/achievements_02_lower_right",
			visibility_function = _penance_art_visible,
		},
	}, "screen"),
	header = UIWidget.create_definition({
		-- Banner art (downloaded) with the title on its center plate; the title also shows without it.
		_image("banner", (PANEL_W - BANNER_W) / 2, 0, BANNER_W, BANNER_H, 1),
		{
			pass_type = "texture",
			style_id = "top_frame",
			value = "content/ui/materials/frames/achievements/panel_main_top_frame",
			style = {
				horizontal_alignment = "center",
				vertical_alignment = "top",
				size = { 1080, 76 },
				offset = { 0, BOX_Y - 64, 3 },
				color = { 255, 255, 255, 255 },
			},
			visibility_function = function (content)
				return content.penance_art == true and content.has_banner ~= true
			end,
		},
		_text("title", "friz_quadrata", 34, Color.terminal_text_header(255, true), 0, 0, PANEL_W, BANNER_H, 2, "center", "center"),
		-- Header box.
		{
			pass_type = "texture",
			style_id = "box_background",
			value = "content/ui/materials/backgrounds/default_square",
			style = {
				color = Color.terminal_background(nil, true),
				size = { PANEL_W, BOX_H },
				offset = { 0, BOX_Y, 1 },
			},
		},
		{
			pass_type = "texture",
			style_id = "box_gradient",
			value = "content/ui/materials/gradients/gradient_vertical",
			style = {
				color = Color.terminal_background_gradient(nil, true),
				size = { PANEL_W, BOX_H },
				offset = { 0, BOX_Y, 2 },
			},
		},
		{
			pass_type = "texture",
			style_id = "box_frame",
			value = "content/ui/materials/frames/frame_tile_2px",
			style = {
				color = Color.terminal_frame(nil, true),
				size = { PANEL_W, BOX_H },
				offset = { 0, BOX_Y, 3 },
			},
		},
		{
			pass_type = "texture",
			style_id = "box_corner",
			value = "content/ui/materials/frames/frame_corner_2px",
			style = {
				color = Color.terminal_corner(nil, true),
				size = { PANEL_W, BOX_H },
				offset = { 0, BOX_Y, 4 },
			},
		},
		_text("rank", "proxima_nova_bold", 24, Color.terminal_text_header(255, true), PAD, BOX_Y + 12, 600, 32, 5, "left"),
		_text("count", "proxima_nova_bold", 24, Color.terminal_text_header(255, true), PAD, BOX_Y + 12, BAR_W, 32, 5, "center"),
		_text("seals", "proxima_nova_bold", 24, Color.terminal_text_key_value(255, true), PANEL_W - PAD - SEAL_W - 8 - 600, BOX_Y + 12, 600, 32, 5, "right"),
		_image("seal_icon", PANEL_W - PAD - SEAL_W, BOX_Y + 6, SEAL_W, SEAL_H, 5),
		{
			pass_type = "rect",
			style_id = "bar_back",
			style = {
				color = BAR_BACK,
				size = { BAR_W, 12 },
				offset = { PAD, BOX_Y + 52, 5 },
			},
		},
		{
			pass_type = "rect",
			style_id = "bar_fill",
			style = {
				color = GOLD,
				size = { 0, 12 },
				offset = { PAD, BOX_Y + 52, 6 },
			},
		},
		_text("next_rank", "proxima_nova_bold", 20, Color.terminal_text_body(255, true), PAD, BOX_Y + 70, 800, 24, 5, "left"),
		_text("filter", "proxima_nova_bold", 20, Color.terminal_text_body(255, true), PANEL_W - PAD - 600, BOX_Y + 70, 600, 24, 5, "right"),
		_text("rules", "proxima_nova_bold", 16, Color.terminal_text_body(200, true), PAD, BOX_Y + 95, BAR_W, 22, 5, "center"),
	}, "header"),
	hint = UIWidget.create_definition({
		_text("text", "proxima_nova_bold", 16, Color.terminal_text_body_sub_header(255, true), 0, 0, PANEL_W, 26, 1, "center", "center"),
	}, "hint"),
}

for i = 1, TAB_COUNT do
	widget_definitions["tab_" .. i] = _tab_definition()
end

-- ---------------------------------------------------------------------------------------------------
-- List (the game's ViewElementGrid: masked, scrollable, terminal background, as in ColorViewer).
-- ---------------------------------------------------------------------------------------------------
local list_grid_settings = {
	scrollbar_width = 7,
	use_terminal_background = true,
	title_height = 0,
	enable_gamepad_scrolling = false, -- the view scrolls with the right stick itself (see _handle_input)
	grid_spacing = { 0, SIZES.row_spacing },
	grid_size = { SIZES.list_width, LIST_H },
	mask_size = { PANEL_W, LIST_H },
	edge_padding = PANEL_W - SIZES.list_width,
}

-- Esc and Xbox B / PS Circle close the menu ("back"). The label is the game's own "Back" text.
local legend_inputs = {
	{
		input_action = "back",
		on_pressed_callback = "_on_back_pressed",
		display_name = "loc_class_selection_button_back",
		alignment = "left_alignment",
	},
}

return {
	scenegraph_definition = scenegraph_definition,
	widget_definitions = widget_definitions,
	blueprints = Blueprints.blueprints,
	row_type = Blueprints.row_type,
	list_grid_settings = list_grid_settings,
	legend_inputs = legend_inputs,
	tab_count = TAB_COUNT,
	tab_width = TAB_W,
	tab_gap = TAB_GAP,
	bar_width = BAR_W,
}
