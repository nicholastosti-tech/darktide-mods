-- Gameplay Medals: the team medal panel (one widget). Used on the HUD (/gm_medals or the panel key) and
-- drawn inside the game's end-of-mission view. Display only: it takes no input.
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

local NAME_MAX = 18
local NAME_IDS, SUB_IDS, BODY_IDS = {}, {}, {}

for c = 1, COLUMNS do
	NAME_IDS[c] = "name_" .. c
	SUB_IDS[c] = "sub_" .. c
	BODY_IDS[c] = "body_" .. c
end

local function _text_pass(id, font_type, font_size, color, x, y, w, h, horizontal)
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
			text_vertical_alignment = "top",
			text_color = { color[1], color[2], color[3], color[4] },
			size = { w, h },
			offset = { x, y, LAYER + 2 },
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
	}

	for c = 1, COLUMNS do
		local x = PANEL_X + PAD + (c - 1) * COLUMN_W

		passes[#passes + 1] = _text_pass(NAME_IDS[c], "machine_medium", 22, NAME_COLOR, x, PANEL_Y + 70, COLUMN_W - 16, 34)
		passes[#passes + 1] = _text_pass(SUB_IDS[c], "proxima_nova_bold", 16, { 255, 170, 170, 170 }, x, PANEL_Y + 104, COLUMN_W - 16, 24)
		passes[#passes + 1] = _text_pass(BODY_IDS[c], "proxima_nova_bold", 20, { 255, 225, 225, 225 }, x, PANEL_Y + 136, COLUMN_W - 16, PANEL_H - 150)
	end

	return passes
end

panel.definition = function (scenegraph_id)
	return UIWidget.create_definition(panel.passes(), scenegraph_id or "screen")
end

panel.create_widget = function (name)
	return UIWidget.init(name, panel.definition("screen"))
end

-- columns: the list from mod.panel_data(): { name, sub, body, mvp, used } per player.
panel.fill = function (widget, columns, title)
	local content = widget.content
	local style = widget.style

	content.title = title or ""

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
		content[BODY_IDS[c]] = used and column.body or ""

		-- Long lists (the career page: every medal) use a smaller font so all lines fit the panel.
		local body = content[BODY_IDS[c]]
		local _, breaks = string.gsub(body, "\n", "")
		local body_style = style[BODY_IDS[c]]

		if body_style then
			body_style.font_size = breaks + 1 > 18 and 16 or 20
		end

		local color = used and column.mvp and MVP_COLOR or NAME_COLOR
		local target = style[NAME_IDS[c]].text_color

		target[1], target[2], target[3], target[4] = color[1], color[2], color[3], color[4]
	end
end

panel.draw = function (widget, ui_renderer)
	UIWidget.draw(widget, ui_renderer)
end

return panel
