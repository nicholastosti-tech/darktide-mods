-- Gameplay Achievements menu: the list row and the spacer used by the list (ViewElementGrid blueprints).
-- One row per achievement: medal (downloaded art, or a tier-colored square with initials until it has
-- loaded), name, tier and seals, goal text, and the unlock date or progress "a / b" with a bar.
-- Locked rows are dimmed. Rows take no input; the list only scrolls.
local mod = get_mod("GameplayAchievements")

-- Colors are { alpha, red, green, blue }.
local WHITE = { 255, 240, 240, 240 }
local LOCKED_NAME = { 255, 150, 150, 150 }
local GOAL_COLOR = { 255, 205, 205, 205 }
local LOCKED_GOAL = { 255, 135, 135, 135 }
local GOLD = { 255, 200, 160, 70 }
local GOLD_TEXT = { 255, 235, 200, 120 }
local LOCKED_ICON = { 255, 95, 95, 95 }
local BAR_BACK = { 255, 45, 40, 32 }
local ICON_INNER = { 255, 14, 13, 12 }

-- ---------------------------------------------------------------------------------------------------
-- Sizes. The list window is LIST_WINDOW_W wide; rows are LIST_W wide (the rest is the scrollbar margin).
-- ---------------------------------------------------------------------------------------------------
local LIST_WINDOW_W = 1440
local LIST_W = 1400
local LIST_H = 640
local ROW_H = 132
-- Exalted set (Dec 16): a goal longer than GOAL_LINES wrapped lines (The Canon Way) uses a taller row, so its
-- text is not cut off. Every other row keeps ROW_H.
local GOAL_LINES = 4
local GOAL_LINE_H = 22
local ROW_H_TALL = ROW_H + 5 * GOAL_LINE_H -- M20: goal box 186 px, room for 8 goal lines (The Canon Way wraps to 8)
local ROW_SPACING = 10
local ICON = 92 -- placeholder square size
local ICON_X = 20
local ICON_Y = 20
local MEDAL = 112 -- medal art size, centered on the placeholder square
local TEXT_X = 140
local STATUS_W = 340
local STATUS_X = LIST_W - 20 - STATUS_W
local GOAL_W = STATUS_X - 20 - TEXT_X
local GOAL_WRAP = 95 -- characters per goal line (goal box is 880 px wide at font 17)
local BAR_H = 10

local function _copy(color)
	return { color[1], color[2], color[3], color[4] }
end

local function _text(id, font_type, font_size, color, x, y, w, h, z, horizontal, visibility_function)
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
			text_color = _copy(color),
			size = { w, h },
			offset = { x, y, z },
		},
		visibility_function = visibility_function,
	}
end

local function _rect(id, color, x, y, w, h, z, visibility_function)
	return {
		pass_type = "rect",
		style_id = id,
		style = {
			color = _copy(color),
			size = { w, h },
			offset = { x, y, z },
		},
		visibility_function = visibility_function,
	}
end

local function _no_art(content)
	return content.has_art ~= true
end

local function _has_bar(content)
	return content.has_bar == true
end

local function _is_locked(content)
	return content.is_locked == true
end

local function _tier_color(tier)
	local def = mod.tiers and mod.tiers[tier]

	return def and def.color or GOLD
end

-- The medal art key for a row: its tier medal when unlocked, the locked medal otherwise.
local function _medal_key(content)
	return content.is_locked and "medal_locked" or "medal_" .. tostring(content.tier_key)
end

-- Sets the medal texture (it can arrive while the menu is open) and shows the placeholder until then.
local function _apply_medal(widget)
	local content = widget.content
	local style = widget.style
	local texture = mod.texture and mod.texture(_medal_key(content)) or nil

	style.medal.material_values.texture_map = texture
	content.has_art = texture ~= nil
end

local function _row_pass_template(row_h)
	return {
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
			style_id = "background_gradient",
			value = "content/ui/materials/gradients/gradient_vertical",
			style = {
				color = Color.terminal_background_gradient(nil, true),
				offset = { 0, 0, 1 },
			},
		},
		-- Dims the whole row background when locked.
		_rect("locked_shade", { 110, 0, 0, 0 }, 0, 0, LIST_W, row_h, 2, _is_locked),
		{
			pass_type = "texture",
			style_id = "frame",
			value = "content/ui/materials/frames/frame_tile_2px",
			style = {
				color = Color.terminal_frame(nil, true),
				offset = { 0, 0, 3 },
			},
		},
		{
			pass_type = "texture",
			style_id = "corner",
			value = "content/ui/materials/frames/frame_corner_2px",
			style = {
				color = Color.terminal_corner(nil, true),
				offset = { 0, 0, 4 },
			},
		},
		-- Placeholder medal: tier-colored square with the initials (gray when locked).
		_rect("icon_frame", GOLD, ICON_X, ICON_Y - 12, ICON, ICON, 5, _no_art),
		_rect("icon_inner", ICON_INNER, ICON_X + 4, ICON_Y - 8, ICON - 8, ICON - 8, 6, _no_art),
		{
			pass_type = "text",
			value = "",
			value_id = "icon_text",
			style_id = "icon_text",
			style = {
				font_type = "machine_medium",
				font_size = 32,
				drop_shadow = true,
				text_horizontal_alignment = "center",
				text_vertical_alignment = "center",
				text_color = _copy(GOLD),
				size = { ICON, ICON },
				offset = { ICON_X, ICON_Y - 12, 7 },
			},
			visibility_function = _no_art,
		},
		-- Downloaded medal art, drawn once loaded.
		{
			pass_type = "texture",
			style_id = "medal",
			value = "content/ui/materials/base/ui_default_base",
			style = {
				color = { 255, 255, 255, 255 },
				size = { MEDAL, MEDAL },
				offset = { ICON_X + (ICON - MEDAL) / 2, ICON_Y - 12 + (ICON - MEDAL) / 2, 5 },
				material_values = {},
			},
			visibility_function = function (content, style)
				return style.material_values.texture_map ~= nil
			end,
		},
		_text("name", "itc_novarese_bold", 26, WHITE, TEXT_X, 12, GOAL_W, 34, 6),
		_text("tier_text", "itc_novarese_bold", 24, GOLD, STATUS_X - 140, 13, STATUS_W + 120, 32, 6, "right"),
		_text("goal", "proxima_nova_bold", 17, GOAL_COLOR, TEXT_X, 50, GOAL_W, row_h - 56, 6),
		_text("status", "proxima_nova_bold", 18, GOLD_TEXT, STATUS_X - 20, 54, STATUS_W, 28, 6, "right"),
		_rect("bar_back", BAR_BACK, STATUS_X - 20, 90, STATUS_W, BAR_H, 6, _has_bar),
		_rect("bar_fill", GOLD, STATUS_X - 20, 90, 0, BAR_H, 7, _has_bar),
	}
end

local row_pass_template = _row_pass_template(ROW_H)
local row_pass_template_tall = _row_pass_template(ROW_H_TALL)

-- The row blueprint for an achievement: the tall one when its wrapped goal has more than GOAL_LINES lines.
local function _row_type(def)
	local text = mod.wrap_text and mod.wrap_text(def and def.goal, GOAL_WRAP) or ""
	local _, breaks = string.gsub(text, "\n", "\n")

	return breaks + 1 > GOAL_LINES and "achievement_row_tall" or "achievement_row"
end

local blueprints = {
	-- Empty space above and below the rows.
	achievement_spacer = {
		size = { LIST_W, 14 },
	},
	achievement_row = {
		size = { LIST_W, ROW_H },
		pass_template = row_pass_template,
		init = function (parent, widget, element, callback_name)
			local content = widget.content
			local style = widget.style
			local row = element.row
			local def = row.def
			local info = row.unlocked
			local tier_color = _tier_color(def.tier)
			local icon_color = info and tier_color or LOCKED_ICON

			content.tier_key = def.tier
			content.is_locked = info == nil
			content.icon_text = def.initials or ""
			content.name = tostring(def.number) .. ".  " .. tostring(def.name or "")
			content.tier_text = mod:localize("catalog_row_tier", tostring(def.tier_name), tostring(def.seals))
			content.goal = mod.wrap_text and mod.wrap_text(def.goal, GOAL_WRAP) or tostring(def.goal or "")

			style.icon_frame.color = _copy(icon_color)
			style.icon_text.text_color = _copy(icon_color)
			style.tier_text.text_color = _copy(tier_color)
			style.name.text_color = _copy(info and WHITE or LOCKED_NAME)
			style.goal.text_color = _copy(info and GOAL_COLOR or LOCKED_GOAL)
			style.medal.color = info and { 255, 255, 255, 255 } or { 200, 255, 255, 255 }

			if info then
				style.corner.color = _copy(tier_color)
				content.status = mod:localize("catalog_status_unlocked", tostring(info.date or ""))
				content.has_bar = false
				style.status.text_color = _copy(GOLD_TEXT)
			elseif def.progress_max then
				local count = math.min(row.progress or 0, def.progress_max)

				content.status = mod:localize("catalog_status_progress", tostring(count), tostring(def.progress_max))
				content.has_bar = true
				style.bar_fill.size[1] = math.floor(STATUS_W * count / math.max(def.progress_max, 1))
				style.status.text_color = _copy(WHITE)
			else
				content.status = mod:localize("catalog_status_locked")
				content.has_bar = false
				style.status.text_color = _copy(LOCKED_NAME)
			end

			_apply_medal(widget)
		end,
		update = function (parent, widget, input_service, dt, t, ui_renderer)
			_apply_medal(widget)
		end,
	},
}

-- Same row with a taller goal box (same init and update).
blueprints.achievement_row_tall = {
	size = { LIST_W, ROW_H_TALL },
	pass_template = row_pass_template_tall,
	init = blueprints.achievement_row.init,
	update = blueprints.achievement_row.update,
}

return {
	blueprints = blueprints,
	row_type = _row_type,
	sizes = {
		list_window_width = LIST_WINDOW_W,
		list_width = LIST_W,
		list_height = LIST_H,
		row_height = ROW_H,
		row_spacing = ROW_SPACING,
	},
}
