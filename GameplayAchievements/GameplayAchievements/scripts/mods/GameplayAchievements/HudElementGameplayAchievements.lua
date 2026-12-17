-- Gameplay Achievements HUD: the unlock pop-up (top center) only. Display only: it reads the mod's
-- state and takes no input. The achievement list is a real menu now (view/gameplay_achievements_view).
-- Art (medals, pop-up frame) is downloaded at runtime (see GameplayAchievements.lua). Until an image has
-- loaded, or if it never does, the plain placeholder shows instead: a tier-colored square with the
-- achievement's initials and a dark panel with a gold frame.
local mod = get_mod("GameplayAchievements")
local UIWorkspaceSettings = require("scripts/settings/ui/ui_workspace_settings")
local UIWidget = require("scripts/managers/ui/ui_widget")

-- Colors are { alpha, red, green, blue }.
local GOLD = { 255, 200, 160, 70 }
local WHITE = { 255, 240, 240, 240 }
local DARK = { 240, 10, 9, 8 }
local ENGRAVED = { 255, 222, 184, 110 } -- aged gold, matches the frame and banner metal

local LAYER = 300

-- ---------------------------------------------------------------------------------------------------
-- Pass helpers. visible_key: shown only while content[visible_key] == true.
-- hide_key: hidden while content[hide_key] == true (used to hide a placeholder once its art is in).
-- ---------------------------------------------------------------------------------------------------
local function _copy(color)
	return { color[1], color[2], color[3], color[4] }
end

local function _set_color(target, color)
	target[1], target[2], target[3], target[4] = color[1], color[2], color[3], color[4]
end

local function _visibility(visible_key, hide_key)
	if not visible_key and not hide_key then
		return nil
	end

	return function (content)
		return (not visible_key or content[visible_key] == true) and (not hide_key or content[hide_key] ~= true)
	end
end

local function _rect(id, color, x, y, w, h, z, visible_key, hide_key)
	return {
		pass_type = "rect",
		style_id = id,
		style = {
			color = _copy(color),
			size = { w, h },
			offset = { x, y, z },
		},
		visibility_function = _visibility(visible_key, hide_key),
	}
end

local function _text(id, font_type, font_size, color, x, y, w, h, z, horizontal, vertical, visible_key, hide_key)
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
			text_color = _copy(color),
			size = { w, h },
			offset = { x, y, z },
		},
		visibility_function = _visibility(visible_key, hide_key),
	}
end

-- A downloaded image (same pass as Gameplay Medals' emblem). Drawn only once a texture is set in
-- style.material_values.texture_map, and only while content[visible_key] == true if a key is given.
local function _image(id, x, y, w, h, z, visible_key)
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
			return style.material_values.texture_map ~= nil and (not visible_key or content[visible_key] == true)
		end,
	}
end

-- ---------------------------------------------------------------------------------------------------
-- Unlock pop-up: the frame art (967 x 247) at 700 px wide, medal in the round socket on the left,
-- text in the dark bar, clear of the wax seal on the right. Slides down from the top, fades out.
-- Positions below were measured on the frame image and scaled by 700 / 967.
-- ---------------------------------------------------------------------------------------------------
local TOAST_W = 700
local TOAST_H = 179 -- 700 * 247 / 967
local TOAST_TOP = 40
local SOCKET_X = 89 -- center of the round socket (measured: 123, 123 on the 967 x 247 frame, x 700/967)
local SOCKET_Y = 90 -- 89 + 1: the medal disc sits ~1.5 px high in its own image
local MEDAL = 124 -- medal art size; the disc sits in the socket opening, the spikes over its rim
local ICON = 96 -- placeholder square size
local TEXT_X = 190 -- dark bar starts at ~181
local TEXT_W = 432 -- dark bar ends at ~622; the wax seal starts at ~630
local SLIDE_IN = 0.35
local FADE_OUT = 0.5

local function _toast_definition()
	local icon_x = SOCKET_X - ICON / 2
	local icon_y = SOCKET_Y - ICON / 2

	return UIWidget.create_definition({
		-- Placeholder panel, hidden once the frame art has loaded.
		_rect("background", DARK, 0, 0, TOAST_W, TOAST_H, 0, nil, "has_frame"),
		_rect("frame_top", GOLD, 0, 0, TOAST_W, 3, 1, nil, "has_frame"),
		_rect("frame_bottom", GOLD, 0, TOAST_H - 3, TOAST_W, 3, 1, nil, "has_frame"),
		_rect("frame_left", GOLD, 0, 0, 2, TOAST_H, 1, nil, "has_frame"),
		_rect("frame_right", GOLD, TOAST_W - 2, 0, 2, TOAST_H, 1, nil, "has_frame"),
		_image("frame_art", 0, 0, TOAST_W, TOAST_H, 1),
		-- Placeholder icon, hidden once the medal art has loaded.
		_rect("icon_frame", GOLD, icon_x, icon_y, ICON, ICON, 2, nil, "has_medal"),
		_rect("icon_inner", { 255, 14, 13, 12 }, icon_x + 4, icon_y + 4, ICON - 8, ICON - 8, 3, nil, "has_medal"),
		_text("icon_text", "machine_medium", 34, GOLD, icon_x, icon_y, ICON, ICON, 4, "center", "center", nil, "has_medal"),
		_image("medal_art", SOCKET_X - MEDAL / 2, SOCKET_Y - MEDAL / 2, MEDAL, MEDAL, 3),
		-- All text centered in the dark bar, in the game's own title fonts (Nick, Dec 15).
		_text("header", "itc_novarese_bold", 20, ENGRAVED, TEXT_X, 40, TEXT_W, 26, 4, "center"),
		_rect("divider", { 150, 222, 184, 110 }, TEXT_X + (TEXT_W - 260) / 2, 68, 260, 2, 4),
		_text("name", "itc_novarese_bold", 32, WHITE, TEXT_X, 72, TEXT_W, 40, 4, "center"),
		_text("sub", "proxima_nova_bold", 20, GOLD, TEXT_X, 112, TEXT_W, 26, 4, "center"),
	}, "toast_area")
end

local function _definitions()
	return {
		scenegraph_definition = {
			screen = UIWorkspaceSettings.screen,
			toast_area = {
				parent = "screen",
				size = { TOAST_W, TOAST_H },
				vertical_alignment = "top",
				horizontal_alignment = "center",
				position = { 0, TOAST_TOP, LAYER + 100 },
			},
		},
		widget_definitions = {
			toast = _toast_definition(),
		},
	}
end

-- ---------------------------------------------------------------------------------------------------
-- Element.
-- ---------------------------------------------------------------------------------------------------
HudElementGameplayAchievements = class("HudElementGameplayAchievements", "HudElementBase")

HudElementGameplayAchievements.init = function (self, parent, draw_layer, start_scale)
	HudElementGameplayAchievements.super.init(self, parent, draw_layer, start_scale, _definitions())
end

local function _tier_color(tier)
	local def = mod.tiers and mod.tiers[tier]

	return def and def.color or GOLD
end

-- The loaded texture for an image key, or nil (then the placeholder shows).
local function _texture(key)
	return mod.texture and mod.texture(key) or nil
end

-- Pop-up: fills from the first queued unlock, starts it on first draw, slides in and fades out.
HudElementGameplayAchievements._update_toast = function (self)
	local widget = self._widgets_by_name.toast

	if not widget then
		return
	end

	local entry = mod:is_enabled() and mod.toasts and mod.toasts[1]

	if not entry then
		widget.visible = false

		return
	end

	local content = widget.content
	local style = widget.style
	local def = entry.def

	if content._ga_id ~= def.id then
		local color = _tier_color(def.tier)

		content.icon_text = def.initials or ""
		content.header = mod:localize("toast_header")
		content.name = def.name or ""
		content.sub = def.tier_name .. "   |   " .. mod:localize("toast_seals", tostring(def.seals))
		_set_color(style.icon_frame.color, color)
		_set_color(style.icon_text.text_color, color)
		_set_color(style.sub.text_color, color)
		-- M16: marked filled only after every field is set, so a failed fill is redone on the next frame.
		content._ga_id = def.id
	end

	-- Art when it has loaded (it can arrive while a pop-up is showing); placeholder otherwise.
	local frame = _texture("toast_frame")
	local medal = _texture("medal_" .. tostring(def.tier))

	style.frame_art.material_values.texture_map = frame
	style.medal_art.material_values.texture_map = medal
	content.has_frame = frame ~= nil
	content.has_medal = medal ~= nil

	-- M15: the timer (and the sound) start only after the pop-up is filled, so a failed first fill no longer
	-- uses up the toast's time.
	if not entry.t_start then
		mod.toast_started(entry)
	end

	local age = mod.toast_time() - entry.t_start
	local duration = mod.toast_duration()
	local slide = math.min(math.max(age / SLIDE_IN, 0), 1)
	local alpha = 1

	if age > duration - FADE_OUT then
		alpha = math.max((duration - age) / FADE_OUT, 0)
	end

	-- Ease out: fast at first, settles at the top.
	slide = 1 - (1 - slide) * (1 - slide)
	widget.offset[2] = -(1 - slide) * (TOAST_H + TOAST_TOP)
	widget.alpha_multiplier = alpha
	-- Also fade the art by color (Gameplay Medals' proven way), in case alpha_multiplier skips textures.
	style.frame_art.color[1] = math.floor(255 * alpha)
	style.medal_art.color[1] = math.floor(255 * alpha)
	widget.visible = true
end

HudElementGameplayAchievements.draw = function (self, dt, t, ui_renderer, render_settings, input_service)
	local widgets_by_name = self._widgets_by_name

	local ok, err = pcall(self._update_toast, self)

	if not ok then
		if widgets_by_name.toast then
			widgets_by_name.toast.visible = false
		end

		-- M15: log the first failure (it would repeat every frame) instead of hiding it silently.
		if not self._ga_error_logged then
			self._ga_error_logged = true

			mod:error("pop-up: %s", tostring(err))
		end

		-- M15: a pop-up that keeps failing before its timer starts would block the queue for good, so after
		-- about a second of failures its timer starts anyway (silently) and it times out as before.
		local entry = mod.toasts and mod.toasts[1]

		if entry and not entry.t_start then
			entry.ga_fails = (entry.ga_fails or 0) + 1

			if entry.ga_fails >= 60 and mod.toast_time then
				entry.t_start = mod.toast_time()
			end
		end
	end

	HudElementGameplayAchievements.super.draw(self, dt, t, ui_renderer, render_settings, input_service)
end

return HudElementGameplayAchievements
