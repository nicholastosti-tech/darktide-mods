-- EZ Social Status screen: a real game view (registered in EZSocial.lua). One scrolling list; the rows
-- come from EZSocial_status.lua. Method reused from our own Gameplay Achievements menu.
-- Everything the view does itself is wrapped in pcall: an error is logged once and never crashes the game.
local mod = get_mod("EZSocial")
local ViewElementGrid = require("scripts/ui/view_elements/view_element_grid/view_element_grid")
local ViewElementInputLegend = require("scripts/ui/view_elements/view_element_input_legend/view_element_input_legend")
local Definitions = mod:io_dofile("EZSocial/scripts/mods/EZSocial/view/ez_social_status_view_definitions")

local REFRESH_TIME = 1 -- seconds between looks for changed rows
local STICK_DEADZONE = 0.2
local STICK_SPEED = 1100 -- pixels per second at full right-stick tilt

EZSocialStatusView = class("EZSocialStatusView", "BaseView")

local error_logged = false

local function _safe(fn, ...)
	local ok, err = pcall(fn, ...)

	if not ok and not error_logged then
		error_logged = true

		mod:error("Status screen error: %s", tostring(err))
	end

	return ok
end

EZSocialStatusView.init = function (self, settings, context)
	EZSocialStatusView.super.init(self, Definitions, settings, context)
end

EZSocialStatusView.on_enter = function (self)
	EZSocialStatusView.super.on_enter(self)

	_safe(self._setup_input_legend, self)
	_safe(self._setup_list, self)
	_safe(self._ask_for_list, self)
	_safe(self._refresh_rows, self, true)
end

EZSocialStatusView._setup_input_legend = function (self)
	local legend = self:_add_element(ViewElementInputLegend, "input_legend", 100)
	local inputs = self._definitions.legend_inputs

	for i = 1, #inputs do
		local input = inputs[i]

		legend:add_entry(input.display_name, input.input_action, nil, callback(self, input.on_pressed_callback), input.alignment)
	end
end

EZSocialStatusView._setup_list = function (self)
	local list = self:_add_element(ViewElementGrid, "status_list", 20, self._definitions.list_grid_settings, "list_pivot")

	self._list = list

	list:set_visibility(true)
	list:present_grid_layout({}, {})
end

-- The same question the Social menu asks when it opens. The game answers from memory if nothing changed.
EZSocialStatusView._ask_for_list = function (self)
	local service = Managers.data_service and Managers.data_service.social

	if service then
		service:fetch_friends()
	end
end

EZSocialStatusView._refresh_rows = function (self, force)
	local header = self._widgets_by_name.header
	local text, is_old = mod.status.freshness()

	header.content.title = mod:localize("status_title")
	header.content.fresh = text
	header.style.fresh.text_color = is_old and { 255, 230, 110, 80 } or { 255, 170, 180, 160 }

	local rows = mod.status.rows()
	local parts = {}

	for i = 1, #rows do
		local row = rows[i]

		parts[i] = table.concat({ row.kind, row.name, row.detail, row.state }, "\1")
	end

	local signature = table.concat(parts, "\2")

	if not self._list or signature == self._signature and not force then
		return
	end

	local layout = { { widget_type = "spacer" } }

	for i = 1, #rows do
		layout[#layout + 1] = { widget_type = rows[i].kind, row = rows[i] }
	end

	layout[#layout + 1] = { widget_type = "spacer" }

	local list = self._list
	local progress = not force and list:scrollbar_progress() or 0

	list:present_grid_layout(layout, self._definitions.blueprints, nil, nil, nil, nil, function ()
		_safe(list.set_scrollbar_progress, list, progress, true)
	end)

	self._signature = signature
end

EZSocialStatusView.update = function (self, dt, t, input_service)
	self._refresh_wait = (self._refresh_wait or REFRESH_TIME) - dt

	if self._entered and self._refresh_wait <= 0 then
		self._refresh_wait = REFRESH_TIME

		_safe(self._refresh_rows, self)
	end

	return EZSocialStatusView.super.update(self, dt, t, input_service)
end

-- Right stick scrolls the list, so it works without selecting a row.
EZSocialStatusView._scroll_with_stick = function (self, input_service, dt)
	local list = self._list
	local grid = list and list._grid

	if not grid or not grid.scroll_length then
		return
	end

	local axis = input_service:get("navigate_controller_right")
	local value = axis and axis[2] or 0
	local length = grid:scroll_length() or 0

	if math.abs(value) < STICK_DEADZONE or length <= 0 then
		return
	end

	local progress = (list:scrollbar_progress() or 0) - value * STICK_SPEED * dt / length

	list:set_scrollbar_progress(math.max(0, math.min(1, progress)), true)
end

EZSocialStatusView._handle_input = function (self, input_service, dt, t)
	if not self._stick_failed and not _safe(self._scroll_with_stick, self, input_service, dt) then
		self._stick_failed = true
	end
end

EZSocialStatusView._on_refresh_pressed = function (self)
	mod.refresh_social()
end

EZSocialStatusView._on_back_pressed = function (self)
	local ui = Managers.ui

	if ui and not ui:is_view_closing(self.view_name) then
		ui:close_view(self.view_name)
	end
end

EZSocialStatusView.on_exit = function (self)
	self._list = nil

	EZSocialStatusView.super.on_exit(self)
end

return EZSocialStatusView
