-- Gameplay Medals: the Strike Team Scoreboard (one widget), drawn inside the game's end-of-mission view.
-- Display only: it takes no input. Text uses the game's own font styles (UIFontSettings) and colors, and the
-- frame uses the game's own terminal materials; if a material fails to draw, the decor is switched off for
-- the session and the board is drawn again with plain shapes (the text stays the same).
-- Polish (Dec 15): a framed title plate, framed class-glyph emblems, per-player column cards and column
-- dividers (plain rects + the same terminal frame materials), and the game's popup edge art (gold
-- dividers with skull centerpieces). The edge art comes from the popup handler, a constant UI element
-- whose package the game loads at start-up and keeps (ui_manager.lua: _load_ui_element_packages for
-- constant_elements); it is drawn only while Managers.package reports that package loaded, so an
-- unloaded texture can never show as a white square.
local mod = get_mod("GameplayMedals")
local UIWidget = require("scripts/managers/ui/ui_widget")
local UIFontSettings = require("scripts/managers/ui/ui_font_settings")

local COLUMNS = 4
local LINES = 18 -- section bands + stat rows (3 bands + 13 stat rows at most)
local PANEL_W = 1400
local PANEL_X = (1920 - PANEL_W) / 2
local PANEL_Y = 150
local PANEL_H = 840
local PAD = 22
local LABEL_W = 300
local COLUMN_W = (PANEL_W - PAD * 2 - LABEL_W) / COLUMNS
local HEADER_H = 52
local PLAYER_Y = PANEL_Y + HEADER_H + 10
local PLAYER_H = 118
local BODY_Y = PLAYER_Y + PLAYER_H + 8
local ROW_H = 34
local BAND_H = 34
local SCORE_H = 70
local ICON = 60
local LAYER = 300
local BOX_W = 150
local BOX_H = 28

local MATERIAL_BACKGROUND = "content/ui/materials/backgrounds/terminal_basic"
local MATERIAL_FRAME = "content/ui/materials/frames/frame_tile_2px"
local MATERIAL_CORNER = "content/ui/materials/frames/frame_corner_2px"

-- Popup edge art (constant_element_popup_handler_definitions.lua edge_top / edge_bottom; the dividers are
-- drawn like news_view_definitions.lua edge_top / edge_bottom: 10 px tall, 40 px past each side).
local ART_PACKAGE = "packages/ui/constant_elements/popup_handler/popup_handler"
local MATERIAL_EDGE_TOP = "content/ui/materials/dividers/horizontal_dynamic_upper"
local MATERIAL_EDGE_BOTTOM = "content/ui/materials/dividers/horizontal_dynamic_lower"
local MATERIAL_SKULL_TOP = "content/ui/materials/dividers/skull_rendered_center_01" -- 140 x 18
local MATERIAL_SKULL_BOTTOM = "content/ui/materials/dividers/skull_rendered_center_02" -- 306 x 48

local TITLE_W = 760
local TITLE_H = 58
local EMBLEM = 68 -- framed box behind the class glyph
local CARD_GAP = 6 -- space between two player column cards
local CARD_Y = PLAYER_Y - 6 -- cards start just under the header bar's line (PANEL_Y + HEADER_H + 1, 2 px)

local function _color(name, alpha, fallback)
	local f = Color and Color[name]

	if f then
		local ok, c = pcall(f, alpha or 255, true)

		if ok and type(c) == "table" then
			return { c[1], c[2], c[3], c[4] }
		end
	end

	return { fallback[1], fallback[2], fallback[3], fallback[4] }
end

local C = {
	frame = _color("terminal_frame", 255, { 255, 107, 120, 92 }),
	corner = _color("terminal_corner", 255, { 255, 180, 166, 120 }),
	grid = _color("terminal_grid_background", 255, { 255, 22, 30, 24 }),
	gold = _color("terminal_text_header", 255, { 255, 226, 214, 170 }),
	text = _color("text_default", 255, { 255, 190, 190, 190 }),
	green = _color("ui_green_light", 255, { 255, 130, 200, 120 }),
	orange = _color("ui_orange_light", 255, { 255, 255, 190, 110 }),
}

-- A copy of one of the game's font styles, with our size, alignment and box.
local function _font(name, size, horizontal, vertical, color)
	local base = UIFontSettings and UIFontSettings[name] or {}
	local style = {}

	for k, v in pairs(base) do
		style[k] = v
	end

	local c = color or base.text_color or C.text

	style.font_type = base.font_type or "proxima_nova_bold"
	style.font_size = size or base.font_size or 22
	style.text_horizontal_alignment = horizontal or "left"
	style.text_vertical_alignment = vertical or "center"
	style.text_color = { c[1], c[2], c[3], c[4] }
	style.drop_shadow = true

	return style
end

local function _text(id, font_name, size, x, y, w, h, horizontal, color)
	local style = _font(font_name, size, horizontal, "center", color)

	style.size = { w, h }
	style.offset = { x, y, LAYER + 6 }

	return {
		pass_type = "text",
		value = "",
		value_id = id,
		style_id = id,
	}, style
end

local function _add_text(passes, id, font_name, size, x, y, w, h, horizontal, color)
	local pass, style = _text(id, font_name, size, x, y, w, h, horizontal, color)

	pass.style = style
	passes[#passes + 1] = pass

	return pass
end

local function _add_rect(passes, id, color, x, y, w, h, z)
	passes[#passes + 1] = {
		pass_type = "rect",
		style_id = id,
		style = {
			color = { color[1], color[2], color[3], color[4] },
			size = { w, h },
			offset = { x, y, LAYER + (z or 1) },
		},
	}
end

-- Decor = the game's materials. Each has a plain fallback pass drawn underneath, so a failed material only
-- loses its texture.
local function _add_decor(passes, id, material, color, x, y, w, h, z)
	passes[#passes + 1] = {
		pass_type = "texture",
		style_id = id,
		value = material,
		style = {
			decor = true,
			color = { color[1], color[2], color[3], color[4] },
			size = { w, h },
			offset = { x, y, LAYER + (z or 2) },
		},
	}
end

-- Edge art: like decor (switched off if any material fails), and also hidden while its package is not
-- loaded (board.fill checks).
local function _add_art(passes, id, material, color, x, y, w, h, z, scale_to_material)
	_add_decor(passes, id, material, color, x, y, w, h, z)

	local style = passes[#passes].style

	style.art = true
	style.visible = false
	style.scale_to_material = scale_to_material or nil
end

local function _column_x(c)
	return PANEL_X + PAD + LABEL_W + (c - 1) * COLUMN_W
end

local LINE_IDS = {}

for l = 1, LINES do
	local ids = { stripe = "l" .. l .. "_stripe", label = "l" .. l .. "_label", band = "l" .. l .. "_band", band_line = "l" .. l .. "_bline", value = {}, box = {}, box_frame = {} }

	for c = 1, COLUMNS do
		ids.value[c] = "l" .. l .. "_v" .. c
		ids.box[c] = "l" .. l .. "_b" .. c
		ids.box_frame[c] = "l" .. l .. "_f" .. c
	end

	LINE_IDS[l] = ids
end

local PLAYER_IDS = {}

for c = 1, COLUMNS do
	PLAYER_IDS[c] = { icon = "p" .. c .. "_icon", class = "p" .. c .. "_class", name = "p" .. c .. "_name", score = "p" .. c .. "_score", mvp = "p" .. c .. "_mvp", score_box = "p" .. c .. "_sbox", score_frame = "p" .. c .. "_sframe" }
	PLAYER_IDS[c].card = "p" .. c .. "_card"
	PLAYER_IDS[c].card_top = "p" .. c .. "_ctop"
	PLAYER_IDS[c].emblem_bg = "p" .. c .. "_ebg"
	PLAYER_IDS[c].emblem_frame = "p" .. c .. "_eframe"
	PLAYER_IDS[c].emblem_corner = "p" .. c .. "_ecorner"
end

local decor_failed = false

-- True while the edge-art package is loaded (checked on each fill, not per frame).
local function _art_loaded()
	local package_manager = Managers and Managers.package

	if not package_manager or not package_manager.has_loaded then
		return false
	end

	local ok, loaded = pcall(package_manager.has_loaded, package_manager, ART_PACKAGE)

	return ok and loaded and true or false
end

-- Class symbol glyph from the class icon path saved with each player (".../icons/classes/zealot").
-- Live and archived boards both store that path, so older archive entries get the symbol too.
local function _class_symbol(icon_path)
	if type(icon_path) ~= "string" then
		return ""
	end

	local ok, symbol = pcall(function ()
		local UISettings = require("scripts/settings/ui/ui_settings")

		return UISettings.archetype_font_icon[icon_path:match("([%w_]+)$")]
	end)

	return ok and type(symbol) == "string" and symbol or ""
end

local board = {}

board.passes = function ()
	local passes = {}
	local x, y, w = PANEL_X, PANEL_Y, PANEL_W

	-- Panel: dark fallback, the game's terminal background, frame and corners.
	_add_rect(passes, "bg_plain", { 235, 12, 17, 14 }, x, y, w, PANEL_H, 0)
	_add_decor(passes, "bg", MATERIAL_BACKGROUND, C.grid, x, y, w, PANEL_H, 1)
	_add_decor(passes, "frame", MATERIAL_FRAME, C.frame, x, y, w, PANEL_H, 8)
	_add_decor(passes, "corner", MATERIAL_CORNER, C.corner, x, y, w, PANEL_H, 9)

	-- Title above the panel (the game's gold header style) on a framed terminal plate.
	local plate_x = x + (w - TITLE_W) / 2
	local plate_y = y - TITLE_H - 16

	_add_rect(passes, "title_plate", { 235, 20, 24, 18 }, plate_x, plate_y, TITLE_W, TITLE_H, 0)
	_add_rect(passes, "title_shade", { 70, 120, 100, 50 }, plate_x + 2, plate_y + 2, TITLE_W - 4, TITLE_H / 2 - 2, 1)
	_add_decor(passes, "title_frame", MATERIAL_FRAME, C.frame, plate_x, plate_y, TITLE_W, TITLE_H, 8)
	_add_decor(passes, "title_corner", MATERIAL_CORNER, C.corner, plate_x, plate_y, TITLE_W, TITLE_H, 9)
	_add_text(passes, "title", "header_1", 40, x, plate_y, w, TITLE_H, "center")

	-- Popup edge art: gold divider along the top and bottom edges, skull centerpieces (bottom: set in fill).
	_add_art(passes, "edge_top", MATERIAL_EDGE_TOP, C.gold, x - 40, y - 4, w + 80, 10, 10)
	_add_art(passes, "edge_top_skull", MATERIAL_SKULL_TOP, { 255, 255, 255, 255 }, x + (w - 140) / 2, y - 8, 140, 18, 11)
	_add_art(passes, "edge_bottom", MATERIAL_EDGE_BOTTOM, C.gold, x - 40, 0, w + 80, 10, 10)
	_add_art(passes, "edge_bottom_skull", MATERIAL_SKULL_BOTTOM, { 255, 255, 255, 255 }, x + (w - 306) / 2, 0, 306, 48, 11)

	-- Column dividers: one left of each player column (the first one separates the row labels).
	for c = 1, COLUMNS do
		_add_rect(passes, "divider_" .. c, { 0, 0, 0, 0 }, _column_x(c) - 1, PLAYER_Y, 2, 0, 3)
	end

	-- Header bar: mission | result | time.
	_add_rect(passes, "header_bg", { 200, 30, 40, 32 }, x + 2, y + 2, w - 4, HEADER_H, 3)
	_add_rect(passes, "header_line", { C.frame[1], C.frame[2], C.frame[3], C.frame[4] }, x + 2, y + HEADER_H + 1, w - 4, 2, 4)
	_add_text(passes, "mission", "mission_board_header", 24, x + PAD, y + 2, w * 0.45, HEADER_H, "left")
	_add_text(passes, "outcome", "mission_board_header", 24, x + w * 0.3, y + 2, w * 0.4, HEADER_H, "center")
	_add_text(passes, "time", "mission_board_header", 24, x + w * 0.55, y + 2, w * 0.45 - PAD, HEADER_H, "right")

	-- Player columns: class icon, class, name; and the score row at the bottom.
	for c = 1, COLUMNS do
		local cx = _column_x(c)
		local ids = PLAYER_IDS[c]
		local ex = cx + (COLUMN_W - EMBLEM) / 2
		local ey = PLAYER_Y + (ICON - EMBLEM) / 2

		-- Player column card (height set in fill) and a framed emblem box behind the class glyph.
		_add_rect(passes, ids.card, { 0, 0, 0, 0 }, cx + CARD_GAP / 2, CARD_Y, COLUMN_W - CARD_GAP, 0, 2)
		_add_rect(passes, ids.card_top, { 0, 0, 0, 0 }, cx + CARD_GAP / 2, CARD_Y, COLUMN_W - CARD_GAP, 2, 3)
		_add_rect(passes, ids.emblem_bg, { 0, 0, 0, 0 }, ex, ey, EMBLEM, EMBLEM, 3)
		_add_decor(passes, ids.emblem_frame, MATERIAL_FRAME, C.frame, ex, ey, EMBLEM, EMBLEM, 4)
		_add_decor(passes, ids.emblem_corner, MATERIAL_CORNER, C.corner, ex, ey, EMBLEM, EMBLEM, 5)

		-- Class symbol: the game's own font glyph (the one on nameplates), so no texture can fail to load.
		_add_text(passes, ids.icon, "header_1", ICON, cx, PLAYER_Y, COLUMN_W, ICON, "center", C.gold)

		_add_text(passes, ids.class, "header_3", 24, cx, PLAYER_Y + ICON + 2, COLUMN_W, 30, "center")
		_add_text(passes, ids.name, "body_small", 18, cx, PLAYER_Y + ICON + 30, COLUMN_W, 24, "center")
		_add_rect(passes, ids.score_box, { 0, 0, 0, 0 }, cx + (COLUMN_W - BOX_W - 20) / 2, 0, BOX_W + 20, 46, 4)
		_add_decor(passes, ids.score_frame, MATERIAL_FRAME, C.orange, cx + (COLUMN_W - BOX_W - 20) / 2, 0, BOX_W + 20, 46, 5)
		_add_text(passes, ids.score, "terminal_header_1", 34, cx, 0, COLUMN_W, 46, "center")
		_add_text(passes, ids.mvp, "header_5", 16, cx, 0, COLUMN_W, 20, "center", C.orange)
	end

	_add_rect(passes, "score_bg", { 210, 34, 30, 20 }, x + 2, 0, w - 4, SCORE_H, 2)
	_add_rect(passes, "score_line", { C.frame[1], C.frame[2], C.frame[3], C.frame[4] }, x + 2, 0, w - 4, 2, 4)
	_add_text(passes, "score_label", "mission_detail_header_1", 24, x + PAD, 0, LABEL_W, SCORE_H, "left", C.gold)

	-- Lines: each is either a section band or a stat row.
	for l = 1, LINES do
		local ids = LINE_IDS[l]

		_add_rect(passes, ids.stripe, { 0, 0, 0, 0 }, x + 2, 0, w - 4, ROW_H, 2)
		_add_rect(passes, ids.band_line, { 0, 0, 0, 0 }, x + 2, 0, w - 4, 1, 4)
		_add_text(passes, ids.band, "mission_detail_header_1", 22, x + PAD, 0, w - PAD * 2, BAND_H, "left")
		_add_text(passes, ids.label, "body_medium", 20, x + PAD + 8, 0, LABEL_W - 8, ROW_H, "left")

		for c = 1, COLUMNS do
			local cx = _column_x(c)

			_add_rect(passes, ids.box[c], { 0, 0, 0, 0 }, cx + (COLUMN_W - BOX_W) / 2, 0, BOX_W, BOX_H, 3)
			_add_decor(passes, ids.box_frame[c], MATERIAL_FRAME, C.gold, cx + (COLUMN_W - BOX_W) / 2, 0, BOX_W, BOX_H, 4)
			_add_text(passes, ids.value[c], "body", 22, cx, 0, COLUMN_W, ROW_H, "center")
		end
	end

	-- Footer below the bottom skull (y set in fill).
	_add_text(passes, "footer", "button_legend_description", 20, x, y + PANEL_H + 38, w, 30, "center")

	return passes
end

local function _hide_decor(widget)
	for _, s in pairs(widget.style) do
		if type(s) == "table" and s.decor then
			s.visible = false
		end
	end
end

board.create_widget = function (name)
	local widget = UIWidget.init(name, UIWidget.create_definition(board.passes(), "screen"))

	-- A material already failed this session: the new board starts plain.
	if decor_failed then
		_hide_decor(widget)
	end

	return widget
end

local function _set_color(target, color, alpha)
	target[1], target[2], target[3], target[4] = alpha or color[1], color[2], color[3], color[4]
end

local function _show(style, visible)
	if style then
		style.visible = visible and true or false
	end
end

-- The box behind a value: "best" (gold), "good" (green, e.g. least damage taken) or nil.
local BOX_FILL = {
	best = { 55, 200, 160, 70 },
	good = { 50, 70, 190, 100 },
}

-- data = {
--   title, mission, outcome, time, footer, score_label,
--   players = { { class, name, icon, score, mvp } x up to 4 },
--   lines = { { band = "TEXT" } or { label = "Text", values = { "1", ... }, marks = { "best"/"good"/false, ... } } },
-- }
board.fill = function (widget, data)
	local content = widget.content
	local style = widget.style
	local players = data.players or {}
	local lines = data.lines or {}

	content.title = data.title or ""
	content.mission = data.mission or ""
	content.outcome = data.outcome or ""
	content.time = data.time or ""
	content.footer = data.footer or ""
	content.score_label = data.score_label or ""

	-- Lines, top to bottom.
	local y = BODY_Y
	local stripe_n = 0

	for l = 1, LINES do
		local ids = LINE_IDS[l]
		local line = lines[l]
		local stripe = style[ids.stripe]
		local band_line = style[ids.band_line]

		if line and line.band then
			content[ids.band] = line.band
			content[ids.label] = ""
			style[ids.band].offset[2] = y
			stripe.offset[2] = y
			stripe.size[2] = BAND_H
			_set_color(stripe.color, { 0, 58, 66, 46 }, 215)
			band_line.offset[2] = y + BAND_H - 1
			_set_color(band_line.color, C.frame, 200)
			_show(style[ids.band], true)
			_show(style[ids.label], false)

			for c = 1, COLUMNS do
				content[ids.value[c]] = ""
				_show(style[ids.value[c]], false)
				_show(style[ids.box[c]], false)
				_show(style[ids.box_frame[c]], false)
			end

			stripe_n = 0
			y = y + BAND_H
		elseif line then
			stripe_n = stripe_n + 1
			content[ids.label] = line.label or ""
			content[ids.band] = ""
			style[ids.label].offset[2] = y
			stripe.offset[2] = y
			stripe.size[2] = ROW_H
			_set_color(stripe.color, { 0, 255, 255, 255 }, stripe_n % 2 == 0 and 10 or 0)
			band_line.color[1] = 0
			_show(style[ids.label], true)
			_show(style[ids.band], false)

			for c = 1, COLUMNS do
				local used = players[c] ~= nil
				local value_style = style[ids.value[c]]
				local mark = used and line.marks and line.marks[c] or nil
				local box = style[ids.box[c]]
				local frame = style[ids.box_frame[c]]

				content[ids.value[c]] = used and line.values and line.values[c] or ""
				value_style.offset[2] = y
				_show(value_style, used)

				local text_color = mark == "best" and C.gold or mark == "good" and C.green or C.text

				_set_color(value_style.text_color, text_color)

				if mark and BOX_FILL[mark] then
					box.offset[2] = y + (ROW_H - BOX_H) / 2
					frame.offset[2] = box.offset[2]
					_set_color(box.color, BOX_FILL[mark])
					_set_color(frame.color, mark == "good" and C.green or C.gold, 200)
					_show(box, true)
					_show(frame, not decor_failed)
				else
					_show(box, false)
					_show(frame, false)
				end
			end

			y = y + ROW_H
		else
			content[ids.label] = ""
			content[ids.band] = ""
			_show(style[ids.label], false)
			_show(style[ids.band], false)
			stripe.color[1] = 0
			band_line.color[1] = 0

			for c = 1, COLUMNS do
				content[ids.value[c]] = ""
				_show(style[ids.value[c]], false)
				_show(style[ids.box[c]], false)
				_show(style[ids.box_frame[c]], false)
			end
		end
	end

	-- Score row (hidden when turned off).
	local score_on = data.score_label and data.score_label ~= ""
	local score_y = y + 6

	style.score_bg.offset[2] = score_y
	style.score_line.offset[2] = score_y
	style.score_label.offset[2] = score_y
	_show(style.score_bg, score_on)
	_show(style.score_line, score_on)
	_show(style.score_label, score_on)

	-- The panel ends just below the last row (the MVP label sits under the score boxes).
	local panel_h = (score_on and score_y + SCORE_H + 24 or y + 16) - PANEL_Y

	style.bg_plain.size[2] = panel_h
	style.bg.size[2] = panel_h
	style.frame.size[2] = panel_h
	style.corner.size[2] = panel_h
	style.footer.offset[2] = PANEL_Y + panel_h + 38

	-- Edge art: bottom divider on the bottom edge, its skull centered 10 px below it (as on game popups).
	local bottom = PANEL_Y + panel_h
	local art_on = not decor_failed and _art_loaded()

	style.edge_bottom.offset[2] = bottom - 6
	style.edge_bottom_skull.offset[2] = bottom - 14
	_show(style.edge_top, art_on)
	_show(style.edge_top_skull, art_on)
	_show(style.edge_bottom, art_on)
	_show(style.edge_bottom_skull, art_on)

	-- Column cards and dividers run from the player headers to the end of the stat rows.
	local card_h = y - CARD_Y

	for c = 1, COLUMNS do
		local divider = style["divider_" .. c]

		divider.size[2] = y - PLAYER_Y
		_set_color(divider.color, C.frame, 80)
	end

	-- Players: header and score.
	for c = 1, COLUMNS do
		local ids = PLAYER_IDS[c]
		local player = players[c]
		content[ids.class] = player and player.class or ""
		content[ids.name] = player and player.name or ""
		content[ids.icon] = _class_symbol(player and player.icon)

		-- Card: a faint warm tint (gold for the MVP); emblem: dark plate in a terminal frame.
		local card = style[ids.card]
		local card_top = style[ids.card_top]
		local is_mvp = player and player.mvp and score_on

		card.size[2] = card_h
		_set_color(card.color, is_mvp and { 0, 200, 160, 70 } or { 0, 150, 160, 120 }, is_mvp and 22 or 14)
		_set_color(card_top.color, is_mvp and C.orange or C.frame, 200)
		_set_color(style[ids.emblem_bg].color, { 230, 26, 30, 22 })
		_show(card, player ~= nil)
		_show(card_top, player ~= nil)
		_show(style[ids.emblem_bg], player ~= nil)
		_show(style[ids.emblem_frame], player ~= nil and not decor_failed)
		_show(style[ids.emblem_corner], player ~= nil and not decor_failed)

		local mvp = player and player.mvp and score_on
		local score_style = style[ids.score]
		local box = style[ids.score_box]
		local frame = style[ids.score_frame]
		local mvp_style = style[ids.mvp]

		content[ids.score] = score_on and player and player.score or ""
		content[ids.mvp] = mvp and (data.mvp_label or "MVP") or ""
		score_style.offset[2] = score_y + (mvp and 2 or 12)
		mvp_style.offset[2] = score_y + 46
		box.offset[2] = score_y + (mvp and 2 or 12)
		frame.offset[2] = box.offset[2]

		-- MVP: the game's gold gradient text inside a gold box.
		score_style.material = mvp and "content/ui/materials/font_gradients/slug_font_gradient_gold" or nil
		_set_color(score_style.text_color, mvp and { 255, 255, 255, 255 } or C.text)
		_set_color(box.color, { 70, 220, 170, 70 })
		_set_color(frame.color, C.orange)
		_show(score_style, score_on and player ~= nil)
		_show(mvp_style, mvp)
		_show(box, mvp)
		_show(frame, mvp and not decor_failed)
	end
end

-- If a material fails to draw, all decor is switched off for the session and the board drawn again plain.
board.draw = function (widget, ui_renderer)
	if decor_failed then
		UIWidget.draw(widget, ui_renderer)

		return
	end

	local ok, err = pcall(UIWidget.draw, widget, ui_renderer)

	if not ok then
		decor_failed = true

		if mod.log_error_once then
			mod.log_error_once("scoreboard decor", err)
		end

		_hide_decor(widget)
		UIWidget.draw(widget, ui_renderer)
	end
end

return board
