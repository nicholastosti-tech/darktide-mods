-- Gameplay Medals: the team medal panel (one widget). Used on the HUD (/gm_medals or the panel key) and
-- drawn inside the game's end-of-mission view. Display only: it takes no input (the HUD element polls
-- the D-pad scroll; see HudElementGameplayMedals.lua).
-- Every row that names a medal shows the medal's small icon on its left (the same art as the HUD feed,
-- from mod.medal_textures; nothing is loaded here).
local mod = get_mod("GameplayMedals")
local UIWidget = require("scripts/managers/ui/ui_widget")

local COLUMNS = 4
local PANEL_W = 1560
local PANEL_H = 600
local PANEL_X = (1920 - PANEL_W) / 2
local PANEL_Y = 130
local PAD = 24
local COLUMN_W = (PANEL_W - PAD * 2) / COLUMNS
local LAYER = 300
local NAME_COLOR = { 255, 240, 240, 240 }
local MVP_COLOR = { 255, 255, 200, 70 }

-- Body rows: one text pass and one icon pass per row. The career page lists the most (99 medals / 4
-- columns = 25 rows); the team and history pages list up to 17 medals plus a "+N more" row.
local ROWS = 30 -- 116 medals / 4 columns = 29 career rows
local BODY_Y = PANEL_Y + 136
local BODY_W = COLUMN_W - 16
local BIG_ROWS = 18 -- up to this many rows: 20 px text in 24 px rows; more: 16 px text in 18 px rows
local ICON_GAP = 6
local DIM_ALPHA = 110 -- icon alpha for unearned (grey) career medals
local ICON_MATERIAL = "content/ui/materials/base/ui_default_base"

local NAME_MAX = 18
local NAME_IDS, SUB_IDS, ROW_IDS, ICON_IDS = {}, {}, {}, {}

for c = 1, COLUMNS do
	NAME_IDS[c] = "name_" .. c
	SUB_IDS[c] = "sub_" .. c
	ROW_IDS[c] = {}
	ICON_IDS[c] = {}

	for r = 1, ROWS do
		ROW_IDS[c][r] = "row_" .. c .. "_" .. r
		ICON_IDS[c][r] = "icon_" .. c .. "_" .. r
	end
end

-- Set once an icon pass has failed to draw: icons stay off for the rest of the session, text still draws.
local icons_failed = false

local function _log(where, err)
	if mod.log_error_once then
		mod.log_error_once(where, err)
	end
end

local function _column_x(c)
	return PANEL_X + PAD + (c - 1) * COLUMN_W
end

local function _text_pass(id, font_type, font_size, color, x, y, w, h, horizontal, vertical)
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
			text_vertical_alignment = vertical or "top",
			text_color = { color[1], color[2], color[3], color[4] },
			size = { w, h },
			offset = { x, y, LAYER + 2 },
		},
	}
end

local function _icon_pass(id, x, y)
	return {
		pass_type = "texture",
		style_id = id,
		value = ICON_MATERIAL,
		style = {
			visible = false,
			color = { 255, 255, 255, 255 },
			size = { 24, 24 },
			offset = { x, y, LAYER + 3 },
			material_values = {},
		},
	}
end

local panel = {}

panel.passes = function ()
	local passes = {
		{
			pass_type = "rect",
			style_id = "background",
			style = {
				color = { 240, 8, 8, 12 },
				size = { PANEL_W, PANEL_H },
				offset = { PANEL_X, PANEL_Y, LAYER },
			},
		},
		{
			pass_type = "rect",
			style_id = "top_line",
			style = {
				color = { 255, 200, 160, 70 },
				size = { PANEL_W, 3 },
				offset = { PANEL_X, PANEL_Y, LAYER + 1 },
			},
		},
		_text_pass("title", "machine_medium", 34, { 255, 235, 215, 160 }, PANEL_X + PAD, PANEL_Y + 14, PANEL_W - PAD * 2, 44, "center"),
		-- Scroll hint (HUD panel only, when medals are hidden): bottom right, under the last row (17 medals +
		-- "+N more" = 18 rows x 24 px end at PANEL_Y + 568).
		_text_pass("hint", "proxima_nova_bold", 16, { 255, 200, 180, 130 }, PANEL_X + PAD, PANEL_Y + PANEL_H - 28, PANEL_W - PAD * 2, 24, "right", "center"),
	}

	for c = 1, COLUMNS do
		local x = _column_x(c)

		passes[#passes + 1] = _text_pass(NAME_IDS[c], "machine_medium", 22, NAME_COLOR, x, PANEL_Y + 70, COLUMN_W - 16, 34)
		passes[#passes + 1] = _text_pass(SUB_IDS[c], "proxima_nova_bold", 16, { 255, 170, 170, 170 }, x, PANEL_Y + 104, COLUMN_W - 16, 24)

		for r = 1, ROWS do
			local y = BODY_Y + (r - 1) * 24
			local row = _text_pass(ROW_IDS[c][r], "proxima_nova_bold", 20, { 255, 225, 225, 225 }, x, y, BODY_W, 24, "left", "center")

			row.style.visible = false
			passes[#passes + 1] = row
			passes[#passes + 1] = _icon_pass(ICON_IDS[c][r], x, y)
		end
	end

	return passes
end

panel.definition = function (scenegraph_id)
	return UIWidget.create_definition(panel.passes(), scenegraph_id or "screen")
end

panel.create_widget = function (name)
	return UIWidget.init(name, panel.definition("screen"))
end

local function _hide_icons(style, c)
	local ids = ICON_IDS[c]

	for r = 1, ROWS do
		local icon_style = style[ids[r]]

		if icon_style then
			icon_style.visible = false
			icon_style.material_values.texture_map = nil
		end
	end
end

-- One column's icons. Textures are looked up here (once per refill, about once a second), not per frame.
-- A medal whose art has not loaded (or has none) gets no icon; its text keeps its place either way.
local function _fill_icons(style, column, c, rows, row_h)
	local ids = ICON_IDS[c]
	local textures = mod.medal_textures
	local row_image = column and column.row_image
	local row_dim = column and column.row_dim
	local x = _column_x(c)

	for r = 1, ROWS do
		local icon_style = style[ids[r]]

		if icon_style then
			local image = r <= rows and row_image and row_image[r]
			local texture = image and textures and textures[image]

			if texture then
				local size = icon_style.size
				local offset = icon_style.offset
				local color = icon_style.color

				icon_style.material_values.texture_map = texture
				size[1], size[2] = row_h, row_h
				offset[1], offset[2] = x, BODY_Y + (r - 1) * row_h
				color[1] = row_dim and row_dim[r] and DIM_ALPHA or 255
				icon_style.visible = true
			else
				icon_style.visible = false
				icon_style.material_values.texture_map = nil
			end
		end
	end
end

-- columns: the list from mod.panel_view() / mod.panel_data(): { name, sub, rows, row_text, row_image,
-- row_dim, mvp, used } per column. row_image[r] is the medal art key, or false for a row that is not a
-- medal ("+N more", "None"). hint: optional small text at the bottom right (the HUD scroll hint).
panel.fill = function (widget, columns, title, hint)
	local content = widget.content
	local style = widget.style
	local use_icons = mod:get("use_images") ~= false and not icons_failed

	content.title = title or ""
	content.hint = hint or ""

	for c = 1, COLUMNS do
		local column = columns and columns[c]
		local used = column and column.used
		local name = used and column.name or ""

		if Utf8 and Utf8.string_length and Utf8.sub_string and Utf8.string_length(name) > NAME_MAX then
			name = Utf8.sub_string(name, 1, NAME_MAX - 1) .. "."
		elseif not Utf8 and #name > NAME_MAX then
			name = string.sub(name, 1, NAME_MAX - 1) .. "."
		end

		if used and column.mvp then
			name = name .. "  [" .. mod:localize("panel_mvp") .. "]"
		end

		content[NAME_IDS[c]] = name
		content[SUB_IDS[c]] = used and column.sub or ""

		-- Rows: long lists (the career page: every medal) use a smaller font and row so all of them fit.
		local rows = used and tonumber(column.rows) or 0
		local row_text = used and column.row_text
		local row_image = used and column.row_image

		if not row_text then
			rows = 0
		elseif rows > ROWS then
			rows = ROWS
		end

		local big = rows <= BIG_ROWS
		local huge = rows > 26 -- the career page: 30 rows x 15 px still fits the panel
		local font_size = big and 20 or huge and 14 or 16
		local row_h = big and 24 or huge and 15 or 18
		local x = _column_x(c)
		local row_ids = ROW_IDS[c]

		for r = 1, ROWS do
			local id = row_ids[r]
			local row_style = style[id]

			if r <= rows then
				-- A medal row keeps its text right of the icon slot even before the art loads, so nothing jumps.
				local shift = use_icons and row_image and row_image[r] and (row_h + ICON_GAP) or 0
				local offset = row_style.offset
				local size = row_style.size

				content[id] = row_text[r] or ""
				row_style.font_size = font_size
				offset[1], offset[2] = x + shift, BODY_Y + (r - 1) * row_h
				size[1], size[2] = BODY_W - shift, row_h
				row_style.visible = true
			else
				content[id] = ""
				row_style.visible = false
			end
		end

		if use_icons then
			local ok, err = pcall(_fill_icons, style, used and column or nil, c, rows, row_h)

			if not ok then
				_log("panel icons", err)
				pcall(_hide_icons, style, c)
			end
		else
			pcall(_hide_icons, style, c)
		end

		local color = used and column.mvp and MVP_COLOR or NAME_COLOR
		local target = style[NAME_IDS[c]].text_color

		target[1], target[2], target[3], target[4] = color[1], color[2], color[3], color[4]
	end
end

-- Used by the end-of-mission view. If an icon fails to draw, icons are switched off and the text drawn
-- again without them (the HUD panel is drawn by the HUD element itself).
panel.draw = function (widget, ui_renderer)
	if icons_failed then
		UIWidget.draw(widget, ui_renderer)

		return
	end

	local ok, err = pcall(UIWidget.draw, widget, ui_renderer)

	if not ok then
		icons_failed = true
		_log("panel icons draw", err)

		for c = 1, COLUMNS do
			pcall(_hide_icons, widget.style, c)
		end

		UIWidget.draw(widget, ui_renderer)
	end
end

return panel
