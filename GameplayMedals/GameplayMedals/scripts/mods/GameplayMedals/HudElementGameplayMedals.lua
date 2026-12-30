-- Medal feed: up to five medals side by side. Each shows its downloaded emblem art when it has loaded,
-- else a colored frame with skull pips (multi-kills), a number (streaks) or a short label (new medals).
-- Also holds the team medal panel (toggled with /gm_medals or the panel key).
local mod = get_mod("GameplayMedals")
local UIWorkspaceSettings = require("scripts/settings/ui/ui_workspace_settings")
local UIWidget = require("scripts/managers/ui/ui_widget")

local BOX = 110
local EMBLEM = 116
-- Kill distance pictures are 256 x 400: a round medal like the others, its middle at 272, with a ribbon and a bar on top.
local TALL = EMBLEM * 400 / 256
local TALL_Y = BOX / 2 - TALL * 272 / 400
local PIP = 14
local PIP_GAP = 6
local SLOTS = 5
local SPACING = 176
local NAME_W = 168
local NAME_H = 96
local FADE_IN = 0.15
local FADE_OUT = 0.5
local NAME_COLOR = { 255, 240, 240, 240 }
local HINT_COLOR = { 255, 190, 190, 190 }
local HINT_SIZE = 16
local HINT_H = 48

-- Color climbs with the medal: blue, green, gold, red; Cleanser gets violet.
local MULTI_COLORS = {
	{ 3, { 255, 70, 150, 255 } },
	{ 5, { 255, 80, 220, 110 } },
	{ 8, { 255, 240, 190, 60 } },
	{ 19, { 255, 230, 60, 50 } },
	{ 20, { 255, 200, 120, 255 } },
}
local STREAK_COLORS = {
	{ 20, { 255, 70, 150, 255 } },
	{ 40, { 255, 80, 220, 110 } },
	{ 70, { 255, 240, 190, 60 } },
	{ 100, { 255, 230, 60, 50 } },
}
-- New medals: color by sound level.
local LEVEL_COLORS = {
	normal = { 255, 120, 180, 235 },
	rare = { 255, 240, 190, 60 },
	super = { 255, 200, 120, 255 },
}
local SLOT_NAMES = {}
local PIP_IDS = {}

for i = 1, SLOTS do
	SLOT_NAMES[i] = "feed_" .. i
end

for i = 1, 10 do
	PIP_IDS[i] = "pip_" .. i
end

-- Names longer than one line are split by us at the space nearest the middle (the text pass does not
-- wrap reliably), then the font shrinks until the longest line fits the slot width.
local ONE_LINE_MAX = 13

local function _name_layout(name, one_line_max)
	local text = name
	local longest = #name
	local line_break = string.find(name, "\n", 1, true)

	if line_break then
		-- Already split (name, then the kill distance).
		longest = math.max(line_break - 1, #name - line_break)
	elseif #name > (one_line_max or ONE_LINE_MAX) then
		local middle = #name / 2
		local best

		for i = 1, #name do
			if string.sub(name, i, i) == " " and (not best or math.abs(i - middle) < math.abs(best - middle)) then
				best = i
			end
		end

		if best then
			local first, second = string.sub(name, 1, best - 1), string.sub(name, best + 1)

			text = first .. "\n" .. second
			longest = math.max(#first, #second)
		end
	end

	local size = longest <= 18 and 24 or longest <= 21 and 21 or 18

	return text, size
end

local function _tier_color(list, value)
	for i = 1, #list do
		if value <= list[i][1] then
			return list[i][2]
		end
	end

	return list[#list][2]
end

local function _slot_definition(area)
	local passes = {
		{
			pass_type = "rect",
			style_id = "frame",
			style = {
				color = { 255, 255, 255, 255 },
				size = { BOX, BOX },
				offset = { 0, 0, 1 },
			},
		},
		{
			pass_type = "rect",
			style_id = "inner",
			style = {
				color = { 230, 12, 12, 16 },
				size = { BOX - 8, BOX - 8 },
				offset = { 4, 4, 2 },
			},
		},
		{
			pass_type = "text",
			value = "",
			value_id = "number",
			style_id = "number",
			style = {
				font_type = "machine_medium",
				font_size = 44,
				drop_shadow = true,
				text_horizontal_alignment = "center",
				text_vertical_alignment = "center",
				text_color = { 255, 255, 255, 255 },
				size = { BOX, BOX },
				offset = { 0, 0, 4 },
			},
		},
		{
			pass_type = "text",
			value = "",
			value_id = "name",
			style_id = "name",
			style = {
				font_type = "machine_medium",
				font_size = 24,
				drop_shadow = true,
				text_horizontal_alignment = "center",
				text_vertical_alignment = "top",
				text_color = { 255, 255, 255, 255 },
				size = { NAME_W, NAME_H },
				offset = { (BOX - NAME_W) / 2, (BOX + EMBLEM) / 2 + 4, 4 },
			},
		},
		{
			-- v1.5: what earned the medal, under its name (y set per medal from the name's line count).
			pass_type = "text",
			value = "",
			value_id = "hint",
			style_id = "hint",
			style = {
				font_type = "proxima_nova_bold",
				font_size = HINT_SIZE,
				drop_shadow = true,
				text_horizontal_alignment = "center",
				text_vertical_alignment = "top",
				text_color = { 255, 190, 190, 190 },
				size = { NAME_W, HINT_H },
				offset = { (BOX - NAME_W) / 2, (BOX + EMBLEM) / 2 + 34, 4 },
			},
		},
	}

	passes[#passes + 1] = {
		pass_type = "texture",
		style_id = "emblem",
		value = "content/ui/materials/base/ui_default_base",
		style = {
			color = { 0, 255, 255, 255 },
			size = { EMBLEM, EMBLEM },
			offset = { (BOX - EMBLEM) / 2, (BOX - EMBLEM) / 2, 5 },
			material_values = {},
		},
		visibility_function = function (content, style)
			return style.material_values.texture_map ~= nil and style.color[1] > 0
		end,
	}

	for i = 1, 10 do
		passes[#passes + 1] = {
			pass_type = "rect",
			style_id = PIP_IDS[i],
			style = {
				color = { 255, 255, 255, 255 },
				size = { PIP, PIP },
				offset = { 0, 0, 3 },
			},
		}
	end

	return UIWidget.create_definition(passes, area)
end

local function _definitions()
	local y = mod:get("medal_y") or -360
	local widget_definitions = {}

	for i = 1, SLOTS do
		widget_definitions[SLOT_NAMES[i]] = _slot_definition("medal_area")
	end

	if mod.panel then
		widget_definitions.panel = mod.panel.definition("screen")
	end

	return {
		scenegraph_definition = {
			screen = UIWorkspaceSettings.screen,
			medal_area = {
				parent = "screen",
				size = { BOX, BOX },
				vertical_alignment = "center",
				horizontal_alignment = "center",
				position = { 0, y, 20 },
			},
		},
		widget_definitions = widget_definitions,
	}
end

-- Skull pips: one row up to 5, two rows above that.
local ROW_Y_ONE = { (BOX - PIP) / 2 }
local ROW_Y_TWO = { BOX / 2 - PIP - 4, BOX / 2 + 4 }

local function _layout_pips(style, count)
	local first = math.min(count, 5)
	local second = count - first
	local row_y = second > 0 and ROW_Y_TWO or ROW_Y_ONE
	local index = 1

	for r = 1, second > 0 and 2 or 1 do
		local n = r == 1 and first or second
		local width = n * PIP + (n - 1) * PIP_GAP
		local x0 = (BOX - width) / 2

		for k = 1, n do
			local pip = style[PIP_IDS[index]]

			pip.offset[1] = x0 + (k - 1) * (PIP + PIP_GAP)
			pip.offset[2] = row_y[r]
			index = index + 1
		end
	end

	return index - 1
end

local function _set_color(target, color, alpha)
	target[1] = math.floor(color[1] * alpha)
	target[2] = color[2]
	target[3] = color[3]
	target[4] = color[4]
end

HudElementGameplayMedals = class("HudElementGameplayMedals", "HudElementBase")

HudElementGameplayMedals.init = function (self, parent, draw_layer, start_scale)
	HudElementGameplayMedals.super.init(self, parent, draw_layer, start_scale, _definitions())

	self._sm_panel_t = -math.huge
end

HudElementGameplayMedals.destroy = function (self, ui_renderer)
	pcall(self._set_dpad_lock, self, false)
	HudElementGameplayMedals.super.destroy(self, ui_renderer)
end

HudElementGameplayMedals._draw_slot = function (self, widget, medal, t, duration)
	local age = t - medal.t_start
	local alpha = 1

	if age < FADE_IN then
		alpha = age / FADE_IN
	elseif age > duration - FADE_OUT then
		alpha = (duration - age) / FADE_OUT
	end

	alpha = math.max(math.min(alpha, 1), 0)

	local style = widget.style
	local content = widget.content
	local kind = medal.kind
	local value = medal.value or 0
	local color

	if kind == "multi" then
		color = _tier_color(MULTI_COLORS, value)
	elseif kind == "streak" then
		color = _tier_color(STREAK_COLORS, value)
	else
		color = LEVEL_COLORS[medal.level] or LEVEL_COLORS.normal
	end

	widget.visible = true

	local name = medal.name or ""

	if content._sm_source ~= name then
		local text, size = _name_layout(name)

		content._sm_source = name
		content.name = text
		style.name.font_size = size
		content._sm_name_lines = string.find(text, "\n", 1, true) and 2 or 1
		content._sm_name_size = size
	end

	-- v1.5 hint: split near the middle like the name, placed just under the name's last line.
	local hint = mod:get("show_hints") ~= false and medal.hint or ""

	if content._sm_hint_source ~= hint or content._sm_hint_name ~= name then
		content._sm_hint_source = hint
		content._sm_hint_name = name
		content.hint = _name_layout(hint, 17)
		style.hint.offset[2] = (BOX + EMBLEM) / 2 + 4 + (content._sm_name_lines or 1) * math.ceil((content._sm_name_size or 24) * 1.15) + 2
	end

	_set_color(style.hint.text_color, HINT_COLOR, alpha)

	_set_color(style.frame.color, color, alpha)
	style.inner.color[1] = math.floor(230 * alpha)
	_set_color(style.name.text_color, NAME_COLOR, alpha)
	_set_color(style.number.text_color, color, alpha)

	-- Medal art when it has loaded; the plain frame otherwise.
	local textures = mod.medal_textures
	local images = textures and mod:get("use_images") ~= false and textures or nil
	local tall = images and medal.distance_image and images[medal.distance_image]
	local texture = tall or images and medal.image and images[medal.image]
	local emblem = style.emblem

	-- Set on every draw: the next medal in this place may be a normal one.
	emblem.size[2] = tall and TALL or EMBLEM
	emblem.offset[2] = tall and TALL_Y or (BOX - EMBLEM) / 2

	emblem.material_values.texture_map = texture or nil

	if texture then
		emblem.color[1] = math.floor(255 * alpha)
		style.frame.color[1] = 0
		style.inner.color[1] = 0
		content.number = ""

		for i = 1, 10 do
			style[PIP_IDS[i]].color[1] = 0
		end

		return
	end

	emblem.color[1] = 0

	local pips = 0
	local number_style = style.number

	if kind == "multi" and value < 20 then
		content.number = ""
		pips = _layout_pips(style, math.min(value, 10))
	elseif kind == "multi" or kind == "streak" then
		number_style.font_size = 44
		if medal.number_text == nil then
			medal.number_text = tostring(value)
		end

		content.number = medal.number_text
	else
		-- New medal without art yet: a short label (tier number or initials) in the box.
		local label = medal.label or ""
		local length = #label

		number_style.font_size = length <= 2 and 44 or length == 3 and 36 or 28
		content.number = label
	end

	for i = 1, 10 do
		local pip = style[PIP_IDS[i]]

		if i <= pips then
			_set_color(pip.color, color, alpha)
		else
			pip.color[1] = 0
		end
	end
end

HudElementGameplayMedals._update_panel = function (self, now)
	local widget = self._widgets_by_name.panel

	if not widget then
		return
	end

	local visible = mod.panel_visible and mod:is_enabled() and mod.panel ~= nil and mod.panel_view ~= nil

	-- v1.5.7: the element now also draws in the "cutscene" group (for medal pops); keep the panel out of cutscenes.
	if visible and Managers.state and Managers.state.cinematic and Managers.state.cinematic:is_playing() then
		visible = false
	end

	widget.visible = visible and true or false

	if not visible then
		return
	end

	if mod.panel_dirty or now - self._sm_panel_t > 1 then
		mod.panel_dirty = false
		self._sm_panel_t = now

		local columns, title, hint = mod.panel_view()

		mod.panel.fill(widget, columns, title, hint)
	end
end

-- Controller scroll: D-pad Down / D-pad Up page the HUD medal panel like the Up/Down keybinds (DMF
-- keybinds cannot take controller buttons). The HUD's own input_service is the "View" service, whose
-- D-pad actions (navigate_up/down) also fire on the keyboard arrows and would double-step with the
-- keybinds. So, like the game's tactical overlay (hud_element_tactical_overlay.lua), this reads the
-- "Ingame" service's gamepad-only, non-rebindable D-pad actions (default_ingame_input_settings.lua:
-- tactical_overlay_controller_scroll_down/up, type "held"), only while the HUD input is live (not a
-- null service: no menu, chat or cursor) and the panel can scroll (same rule as mod.medal_scroll_step).
-- Read only, never consumed. "held" is true every frame, so one step fires per press (edge detection).
local DPAD_DOWN = "tactical_overlay_controller_scroll_down"
local DPAD_UP = "tactical_overlay_controller_scroll_up"

-- The game's tactical overlay locks and frees the same D-pad keys while its buff list is up, and the game keeps no
-- count of who locked them (ui_manager.lua:851-876, hud_element_tactical_overlay.lua:652-696). Returns its buff grid
-- (nil = none up) and whether that grid scrolls (= it holds the keys).
local function _overlay_grid()
	local hud = Managers.ui and Managers.ui:get_hud()
	local overlay = hud and hud:element("HudElementTacticalOverlay")
	local grid = overlay and overlay._buff_panel_grid

	return grid, grid and grid:can_scroll() and true or false
end

-- Lock or unlock the two D-pad actions from gameplay.
HudElementGameplayMedals._set_dpad_lock = function (self, lock)
	if (self._sm_dpad_locked and true or false) == lock or not Managers.ui then
		return
	end

	self._sm_dpad_locked = lock

	local ui = Managers.ui
	local change = lock and ui.add_inputs_in_use_by_ui or ui.remove_inputs_in_use_by_ui

	change(ui, DPAD_DOWN, "Ingame")
	change(ui, DPAD_UP, "Ingame")
end

HudElementGameplayMedals._poll_dpad_scroll = function (self, input_service)
	local active = mod.panel_visible and not mod.sb_archive_visible and mod.medal_scroll_step ~= nil
	local ingame = active and input_service and not input_service:is_null_service() and Managers.input and Managers.input:get_input_service("Ingame")

	local grid, overlay_holds = _overlay_grid()

	if overlay_holds then
		-- The overlay scrolls with the D-pad now and frees the keys itself when it closes: hand them over, no paging.
		self._sm_dpad_down, self._sm_dpad_up = true, true
		self._sm_dpad_locked = false
		self._sm_overlay_grid = grid

		return
	end

	if grid ~= self._sm_overlay_grid then
		-- An overlay buff list went away: that frees the keys even if we had locked them, so lock again below.
		if self._sm_overlay_grid then
			self._sm_dpad_locked = false
		end

		self._sm_overlay_grid = grid
	end

	if not ingame then
		-- Treat both as held while inactive: a press already down when the panel opens needs a release first.
		self._sm_dpad_down, self._sm_dpad_up = true, true
		self:_set_dpad_lock(false)

		return
	end

	-- While the panel is open (archive closed), the D-pad scrolls only: lock it from gameplay (D-pad Down is Blitz,
	-- D-pad Up is slot 4), like the game's tactical overlay. Locks block the player input handler only.
	self:_set_dpad_lock(true)

	local down = ingame:get(DPAD_DOWN) and true or false
	local up = ingame:get(DPAD_UP) and true or false

	if down and not self._sm_dpad_down then
		mod.medal_scroll_step(1)
	elseif up and not self._sm_dpad_up then
		mod.medal_scroll_step(-1)
	end

	self._sm_dpad_down, self._sm_dpad_up = down, up
end

HudElementGameplayMedals.update = function (self, dt, t, ui_renderer, render_settings, input_service)
	local y = mod:get("medal_y") or -360

	if y ~= self._sm_y then
		self._sm_y = y
		pcall(self.set_scenegraph_position, self, "medal_area", 0, y)
	end

	HudElementGameplayMedals.super.update(self, dt, t, ui_renderer, render_settings, input_service)

	local widgets_by_name = self._widgets_by_name
	local now = mod.medal_time and mod.medal_time() or 0
	local duration = math.max(mod:get("medal_seconds") or 3, 1)
	local feed = mod.feed
	local count = feed and mod:is_enabled() and math.min(#feed, SLOTS) or 0

	-- A centered row: one medal sits in the middle, more spread out to both sides.
	for i = 1, SLOTS do
		local widget = widgets_by_name[SLOT_NAMES[i]]

		if widget then
			if i <= count then
				widget.offset[1] = (i - (count + 1) / 2) * SPACING

				local ok = pcall(self._draw_slot, self, widget, feed[i], now, duration)

				if not ok then
					widget.visible = false
				end
			else
				widget.visible = false
			end
		end
	end

	-- Before the panel refresh, so a D-pad step shows the same frame. A failure only turns the D-pad off.
	if not self._sm_dpad_failed then
		local ok_dpad = pcall(self._poll_dpad_scroll, self, input_service)

		if not ok_dpad then
			self._sm_dpad_failed = true
			pcall(self._set_dpad_lock, self, false)
		end
	end

	local ok = pcall(self._update_panel, self, now)

	if not ok and widgets_by_name.panel then
		widgets_by_name.panel.visible = false
	end
end

-- The scoreboard archive (F5) is drawn after the HUD's own widgets; an error closes it.
HudElementGameplayMedals._draw_widgets = function (self, dt, t, input_service, ui_renderer, render_settings)
	HudElementGameplayMedals.super._draw_widgets(self, dt, t, input_service, ui_renderer, render_settings)

	if mod.sb_archive_visible and mod.draw_sb_archive then
		local ok = pcall(mod.draw_sb_archive, ui_renderer)

		if not ok then
			mod.sb_archive_visible = false
		end
	end
end

return HudElementGameplayMedals
