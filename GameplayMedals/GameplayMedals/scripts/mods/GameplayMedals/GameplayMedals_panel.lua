-- Gameplay Medals: the team medal panel (one widget). Used on the HUD (/gm_medals or the panel key) and
-- drawn inside the game's end-of-mission view. Display only: it takes no input (the HUD element polls
-- the D-pad scroll; see HudElementGameplayMedals.lua).
-- Every row that names a medal shows the medal's small icon on its left (the same art as the HUD feed,
-- from mod.medal_textures; nothing is loaded here).
local mod = get_mod("GameplayMedals")
local UIWidget = require("scripts/managers/ui/ui_widget")

-- Column slots: the career page draws 5 columns, the team and history pages 4 (one per player / mission). The data
-- says how many in columns.count; x and width follow that count on every fill.
local COLUMNS = 5
local DEFAULT_COLUMNS = 4
local PANEL_W = 1560
local PANEL_H = 600
local PANEL_X = (1920 - PANEL_W) / 2
local PANEL_Y = 130
local PAD = 24
local LAYER = 300
local NAME_COLOR = { 255, 240, 240, 240 }
local MVP_COLOR = { 255, 255, 200, 70 }

-- Body rows: one text pass and one icon pass per row. The career page lists the most (140 medals / 5
-- columns = 28 rows); the team and history pages list up to 17 medals plus a "+N more" row.
local ROWS = 32 -- career page 1: 156 medals / 5 columns = 32 rows x 14 px = 448 (room for 160). Before: 28 career rows x 16 px = 448; 136 + 448 = 584 <= PANEL_H 600 (30 x 15 px = 450 -> 586: room for 150 medals)
local BODY_Y = PANEL_Y + 136
local BIG_ROWS = 18 -- up to this many rows: 20 px text in 24 px rows; more: 16 px text in 18 px rows
local ICON_GAP = 6
local DIM_ALPHA = 110 -- icon alpha for unearned (grey) career medals
local ICON_MATERIAL = "content/ui/materials/base/ui_default_base"

local NAME_MAX = 18
-- Row text cap on the 5-column career page (265 px after the icon; "999x Nothing New for the Collection" is
-- 35 characters). Color tags around a grey row are not counted and never cut.
local ROW_MAX = 32
local RESET_TAG = "{#reset()}"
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

local function _column_w(n)
	return (PANEL_W - PAD * 2) / n
end

local function _column_x(c, n)
	return PANEL_X + PAD + (c - 1) * _column_w(n)
end

-- A row's text cut to max characters (nil = no cap). Runs on refill (about once a second), not per frame.
-- M9: without Utf8, cut to max - 1 characters on a UTF-8 boundary (continuation bytes 0x80-0xBF are not counted)
-- and add "."; returns text unchanged when it has max characters or fewer.
local function _cut_chars(text, max)
	local count, cut = 0, nil

	for i = 1, #text do
		local byte = string.byte(text, i)

		if byte < 0x80 or byte > 0xBF then
			count = count + 1

			if count == max then
				cut = i - 1
			end
		end
	end

	if count <= max or not cut then
		return text
	end

	return string.sub(text, 1, cut) .. "."
end

local function _cap_row(text, max)
	if not max or type(text) ~= "string" or #text <= max then
		return text
	end

	local head, body, tail = "", text, ""

	if string.sub(body, 1, 2) == "{#" then
		local close = string.find(body, "}", 3, true)

		if close then
			head = string.sub(body, 1, close)
			body = string.sub(body, close + 1)
		end
	end

	if #body >= #RESET_TAG and string.sub(body, -#RESET_TAG) == RESET_TAG then
		tail = RESET_TAG
		body = string.sub(body, 1, #body - #RESET_TAG)
	end

	if Utf8 and Utf8.string_length and Utf8.sub_string then
		if Utf8.string_length(body) > max then
			body = Utf8.sub_string(body, 1, max - 1) .. "."
		end
	elseif #body > max then
		body = _cut_chars(body, max)
	end

	return head .. body .. tail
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
				size = { PANEL_W, PANEL_H }, -- the height is set on every fill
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

	-- Laid out for DEFAULT_COLUMNS; panel.fill moves and resizes every column for the page's own count.
	local column_w = _column_w(DEFAULT_COLUMNS)

	for c = 1, COLUMNS do
		local x = _column_x(c, DEFAULT_COLUMNS)

		passes[#passes + 1] = _text_pass(NAME_IDS[c], "machine_medium", 22, NAME_COLOR, x, PANEL_Y + 70, column_w - 16, 34)
		passes[#passes + 1] = _text_pass(SUB_IDS[c], "proxima_nova_bold", 16, { 255, 170, 170, 170 }, x, PANEL_Y + 104, column_w - 16, 24)

		for r = 1, ROWS do
			local y = BODY_Y + (r - 1) * 24
			local row = _text_pass(ROW_IDS[c][r], "proxima_nova_bold", 20, { 255, 225, 225, 225 }, x, y, column_w - 16, 24, "left", "center")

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
local function _fill_icons(style, column, c, rows, row_h, x)
	local ids = ICON_IDS[c]
	local textures = mod.medal_textures
	local row_image = column and column.row_image
	local row_dim = column and column.row_dim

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
-- row_dim, mvp, used } per column, plus columns.count (columns to draw; DEFAULT_COLUMNS when missing).
-- row_image[r] is the medal art key, or false for a row that is not a medal ("+N more", "None").
-- hint: optional small text at the bottom right (the HUD scroll hint).
panel.fill = function (widget, columns, title, hint)
	local content = widget.content
	local style = widget.style
	local use_icons = mod:get("use_images") ~= false and not icons_failed
	local count = math.floor(columns and tonumber(columns.count) or DEFAULT_COLUMNS)

	if count < 1 then
		count = 1
	elseif count > COLUMNS then
		count = COLUMNS
	end

	local text_w = _column_w(count) - 16
	local row_max = count > DEFAULT_COLUMNS and ROW_MAX or nil

	content.title = title or ""
	content.hint = hint or ""

	local rows_h = 0

	for c = 1, COLUMNS do
		-- Slots past this page's count stay empty (the 5th career column on the team / history pages).
		local column = c <= count and columns and columns[c] or nil
		local used = column and column.used
		local x = _column_x(c, count)
		local name_style = style[NAME_IDS[c]]
		local sub_style = style[SUB_IDS[c]]

		name_style.offset[1], name_style.size[1] = x, text_w
		sub_style.offset[1], sub_style.size[1] = x, text_w
		local name = used and column.name or ""

		if Utf8 and Utf8.string_length and Utf8.sub_string and Utf8.string_length(name) > NAME_MAX then
			name = Utf8.sub_string(name, 1, NAME_MAX - 1) .. "."
		elseif not Utf8 and #name > NAME_MAX then
			name = _cut_chars(name, NAME_MAX)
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
		local huge = rows > 26 -- the career page: 28 rows x 16 px = 448; 136 + 448 = 584 <= PANEL_H 600
		local font_size = big and 20 or huge and 14 or 16
		local row_h = big and 24 or huge and (rows <= 28 and 16 or rows <= 30 and 15 or 14) or 18 -- 30 x 15 px = 450 -> 586
		local row_ids = ROW_IDS[c]

		rows_h = math.max(rows_h, rows * row_h)

		for r = 1, ROWS do
			local id = row_ids[r]
			local row_style = style[id]

			if r <= rows then
				-- A medal row keeps its text right of the icon slot even before the art loads, so nothing jumps.
				local shift = use_icons and row_image and row_image[r] and (row_h + ICON_GAP) or 0
				local offset = row_style.offset
				local size = row_style.size

				content[id] = _cap_row(row_text[r] or "", row_max)
				row_style.font_size = font_size
				offset[1], offset[2] = x + shift, BODY_Y + (r - 1) * row_h
				size[1], size[2] = text_w - shift, row_h
				row_style.visible = true
			else
				content[id] = ""
				row_style.visible = false
			end
		end

		if use_icons then
			local ok, err = pcall(_fill_icons, style, used and column or nil, c, rows, row_h, x)

			if not ok then
				_log("panel icons", err)
				pcall(_hide_icons, style, c)
			end
		else
			pcall(_hide_icons, style, c)
		end

		local color = used and column.mvp and MVP_COLOR or NAME_COLOR
		local target = name_style.text_color

		target[1], target[2], target[3], target[4] = color[1], color[2], color[3], color[4]
	end

	-- The hint stays below the longest column.
	local height = content.hint ~= "" and math.max(PANEL_H, BODY_Y - PANEL_Y + rows_h + 32) or PANEL_H

	style.background.size[2] = height
	style.hint.offset[2] = PANEL_Y + height - 28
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
