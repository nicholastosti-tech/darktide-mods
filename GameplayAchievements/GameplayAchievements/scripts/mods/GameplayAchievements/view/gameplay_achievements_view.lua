-- Gameplay Achievements menu: a real game view (registered in GameplayAchievements.lua through DMF).
-- Header (rank, Purity Seals bar, unlocked count, filter), filter tabs, and one scrollable list of all
-- matching achievements. Opens with /ach or the menu hotkey; Esc / Xbox B / PS Circle closes it.
-- Input: mouse wheel or right stick scrolls; a click on a tab, or Xbox LB / PS L1 and Xbox RB / PS R1,
-- changes the filter. Everything the view does itself is wrapped in pcall: an error is logged once and
-- never crashes the game.
-- Method references (our own code): ColorViewer (deluxghost) for the list and legend, the game's own
-- Penances screen for the look and the bumper inputs.
local mod = get_mod("GameplayAchievements")
local ViewElementGrid = require("scripts/ui/view_elements/view_element_grid/view_element_grid")
local ViewElementInputLegend = require("scripts/ui/view_elements/view_element_input_legend/view_element_input_legend")
local Definitions = mod:io_dofile("GameplayAchievements/scripts/mods/GameplayAchievements/view/gameplay_achievements_view_definitions")

local PENANCE_PACKAGE = "packages/ui/views/penance_overview_view/penance_overview_view"
local STICK_DEADZONE = 0.2
local STICK_SPEED = 1100 -- pixels per second at full right-stick tilt

GameplayAchievementsView = class("GameplayAchievementsView", "BaseView")

-- Logs the first error only (later ones would repeat every frame).
local error_logged = false

local function _log_error(err)
	if not error_logged then
		error_logged = true

		mod:error(mod:localize("echo_view_error", tostring(err)))
	end
end

local function _safe(fn, ...)
	local ok, err = pcall(fn, ...)

	if not ok then
		_log_error(err)
	end

	return ok
end

local function _texture(key)
	return mod.texture and mod.texture(key) or nil
end

GameplayAchievementsView.init = function (self, settings, context)
	local filter = context and context.filter or mod.view_filter

	self._ga_filter = mod.is_filter and mod.is_filter(filter) and filter or "all"

	GameplayAchievementsView.super.init(self, Definitions, settings, context)
end

GameplayAchievementsView.on_enter = function (self)
	GameplayAchievementsView.super.on_enter(self)

	_safe(self._setup_input_legend, self)
	_safe(self._setup_tabs, self)
	_safe(self._setup_list, self)
	self:_try_refresh(true, true)
end

-- M16: the one refresh path for opening, a filter change and progress updates. A failed refresh leaves
-- catalog_dirty set so update() tries again on the next frames, at most 3 times in a row; a fresh request
-- (open, filter, or a new change after giving up) starts the count over. A failed reset_scroll request keeps
-- reset_scroll for its retries.
GameplayAchievementsView._try_refresh = function (self, reset_scroll, fresh)
	if fresh then
		self._refresh_fails = nil
	end

	if _safe(self._refresh, self, reset_scroll) then
		self._refresh_fails = nil
		self._refresh_reset = nil
	else
		self._refresh_fails = (self._refresh_fails or 0) + 1
		self._refresh_reset = self._refresh_reset or reset_scroll
		mod.catalog_dirty = self._refresh_fails < 3
	end
end

GameplayAchievementsView._setup_input_legend = function (self)
	self._input_legend_element = self:_add_element(ViewElementInputLegend, "input_legend", 100)

	local legend_inputs = self._definitions.legend_inputs

	for i = 1, #legend_inputs do
		local legend_input = legend_inputs[i]
		local on_pressed_callback = legend_input.on_pressed_callback and callback(self, legend_input.on_pressed_callback)

		self._input_legend_element:add_entry(legend_input.display_name, legend_input.input_action, legend_input.visibility_function, on_pressed_callback, legend_input.alignment)
	end
end

-- Filter tabs: place them side by side, label them, and make a click select the filter.
GameplayAchievementsView._setup_tabs = function (self)
	local order = mod.FILTER_ORDER
	local step = self._definitions.tab_width + self._definitions.tab_gap

	for i = 1, self._definitions.tab_count do
		local widget = self._widgets_by_name["tab_" .. i]
		local filter = order[i]

		if widget and filter then
			widget.offset[1] = (i - 1) * step
			widget.content.text = mod.filter_name(filter)
			widget.content.hotspot.pressed_callback = callback(self, "_select_filter", filter)
		end
	end
end

GameplayAchievementsView._setup_list = function (self)
	local list = self:_add_element(ViewElementGrid, "achievement_list", 20, self._definitions.list_grid_settings, "list_pivot")

	self._list = list

	list:set_visibility(true)
	list:set_empty_message(mod:localize("catalog_empty"))
	list:present_grid_layout({}, {})
end

-- Selects a filter (tab click, bumpers, or /ach <filter> while open). The list starts at the top.
GameplayAchievementsView._select_filter = function (self, filter)
	if not mod.is_filter(filter) or filter == self._ga_filter then
		return
	end

	self._ga_filter = filter
	mod.view_filter = filter

	self:_try_refresh(true, true)
end

GameplayAchievementsView.set_filter = function (self, filter)
	self:_select_filter(filter)
end

GameplayAchievementsView._cycle_filter = function (self, direction)
	local order = mod.FILTER_ORDER
	local index = 1

	for i = 1, #order do
		if order[i] == self._ga_filter then
			index = i

			break
		end
	end

	index = (index - 1 + direction) % #order + 1

	self:_select_filter(order[index])
end

-- Header texts, tab highlight and the list. reset_scroll: start at the top (new filter); otherwise keep
-- the scroll position (an unlock or progress changed while the menu is open).
GameplayAchievementsView._refresh = function (self, reset_scroll)
	mod.catalog_dirty = false
	self._stick_failed = nil -- give stick scrolling another try after each list rebuild

	local filter = self._ga_filter
	local data = mod.catalog_header()
	local header = self._widgets_by_name.header

	if header then
		local content = header.content
		local style = header.style

		content.title = mod:localize("catalog_title")
		content.rules = mod:localize("catalog_rules")
		content.rank = mod:localize("catalog_rank", data.rank and data.rank.name or "")
		content.count = mod:localize("catalog_unlocked", tostring(data.unlocked), tostring(data.total))
		content.seals = mod:localize("catalog_seals", mod.seals_text(data.seals), mod.seals_text(mod.TOTAL_SEALS or 1000))
		content.next_rank = data.next_rank and mod:localize("catalog_next_rank", data.next_rank.name, tostring(data.next_rank.seals)) or mod:localize("catalog_top_rank")
		content.filter = mod:localize("catalog_filter", mod.filter_name(filter))
		style.bar_fill.size[1] = math.floor(self._definitions.bar_width * math.min(data.seals / math.max(mod.TOTAL_SEALS or 1000, 1), 1))
	end

	local hint = self._widgets_by_name.hint

	if hint then
		hint.content.text = mod:localize("catalog_hint")
	end

	local order = mod.FILTER_ORDER

	for i = 1, self._definitions.tab_count do
		local widget = self._widgets_by_name["tab_" .. i]

		if widget then
			widget.content.hotspot.is_selected = order[i] == filter
		end
	end

	local list = self._list

	if not list then
		return
	end

	local rows = mod.catalog_rows(filter)
	local layout = {}

	if #rows > 0 then
		layout[1] = {
			widget_type = "achievement_spacer",
		}

		local row_type = self._definitions.row_type

		for i = 1, #rows do
			-- Exalted set: a very long goal gets the taller row (falls back to the normal row on any error).
			local type_ok, widget_type = false, nil

			if row_type then
				type_ok, widget_type = pcall(row_type, rows[i].def)
			end

			layout[#layout + 1] = {
				widget_type = type_ok and widget_type or "achievement_row",
				row = rows[i],
			}
		end

		layout[#layout + 1] = {
			widget_type = "achievement_spacer",
		}
	end

	local progress = not reset_scroll and list:scrollbar_progress() or 0

	list:present_grid_layout(layout, self._definitions.blueprints, nil, nil, nil, nil, function ()
		_safe(list.set_scrollbar_progress, list, progress, true)
	end)
end

-- Art and Penances frames can load while the menu is open, so they are checked every frame.
GameplayAchievementsView._update_art = function (self)
	local penance_art = false
	local package_manager = Managers.package

	if package_manager and package_manager.has_loaded then
		local ok, loaded = pcall(package_manager.has_loaded, package_manager, PENANCE_PACKAGE)

		penance_art = ok and loaded and true or false
	end

	local header = self._widgets_by_name.header

	if header then
		local banner = _texture("catalog_banner")

		header.style.banner.material_values.texture_map = banner
		header.style.seal_icon.material_values.texture_map = _texture("purity_seal")
		header.content.has_banner = banner ~= nil
		header.content.penance_art = penance_art
	end

	local frames = self._widgets_by_name.penance_frames

	if frames then
		frames.content.penance_art = penance_art
	end
end

GameplayAchievementsView.update = function (self, dt, t, input_service)
	if self._entered then
		_safe(self._update_art, self)

		if mod.catalog_dirty then
			-- M15/M16: retried through _try_refresh. Dirty again after giving up (3 failures) is a new change,
			-- so it is a fresh request.
			self:_try_refresh(self._refresh_reset or false, (self._refresh_fails or 0) >= 3)
		end
	end

	return GameplayAchievementsView.super.update(self, dt, t, input_service)
end

-- Right stick scrolls the list (moved by the view, so it works without selecting a row).
GameplayAchievementsView._scroll_with_stick = function (self, input_service, dt)
	local list = self._list
	local grid = list and list._grid

	if not grid or not grid.scroll_length then
		return
	end

	local axis = input_service:get("navigate_controller_right")
	local value = axis and axis[2] or 0

	if math.abs(value) < STICK_DEADZONE then
		return
	end

	local scroll_length = grid:scroll_length() or 0

	if scroll_length <= 0 then
		return
	end

	local progress = list:scrollbar_progress() or 0

	-- Stick up (positive) moves toward the top of the list.
	progress = progress - value * STICK_SPEED * dt / scroll_length
	progress = math.max(0, math.min(1, progress))

	list:set_scrollbar_progress(progress, true)
end

-- Bumpers (Xbox LB / PS L1, Xbox RB / PS R1) cycle the filter, as the Penances screen's category tabs.
GameplayAchievementsView._handle_bumpers = function (self, input_service)
	if input_service:get("navigate_secondary_left_pressed") then
		self:_cycle_filter(-1)
	elseif input_service:get("navigate_secondary_right_pressed") then
		self:_cycle_filter(1)
	end
end

GameplayAchievementsView._handle_input = function (self, input_service, dt, t)
	if not self._bumpers_failed and not _safe(self._handle_bumpers, self, input_service) then
		self._bumpers_failed = true
	end

	-- Stops trying after a failure, so a missing input can never spam errors.
	if not self._stick_failed and not _safe(self._scroll_with_stick, self, input_service, dt) then
		self._stick_failed = true
	end
end

GameplayAchievementsView._on_back_pressed = function (self)
	local ui = Managers.ui

	if ui and not ui:is_view_closing(self.view_name) then
		ui:close_view(self.view_name)
	end
end

GameplayAchievementsView.on_exit = function (self)
	self._list = nil

	GameplayAchievementsView.super.on_exit(self)
end

return GameplayAchievementsView
