local mod = get_mod("EZExplanations")

-- EZ Explanations: appends one short plain-English note (with a "Note:" for
-- interactions) under the game's own blessing text. Numbers are read live from the game's
-- own trait and buff data, so they follow patches.

local Items = require("scripts/utilities/items")
local BuffTemplates = require("scripts/settings/buff/buff_templates")
local WeaponTraitTemplates = require("scripts/settings/equipment/weapon_traits/weapon_trait_templates")
local Entries = mod:io_dofile("EZExplanations/scripts/mods/EZExplanations/EZExplanations_entries")

if type(Entries) ~= "table" or type(Entries.blessings) ~= "table" then
	mod:warning("entries file failed to load; EZ Explanations is inactive")

	return
end

local COLOR_SHORT = "{#color(226,199,126)}"
local COLOR_RESET = "{#reset()}"

-- Auto-fit: when the weapon panel would run under the Equip button, the panel
-- is rebuilt with a smaller font (one step per level); past the last level it
-- is clipped above the button.
local FIT_SIZES = { [0] = 15, [1] = 14, [2] = 13 }
local MAX_FIT_LEVEL = 2
local _fit_level = 0

local _warned = {}

local function _warn_once(key, msg)
	if not _warned[key] then
		_warned[key] = true
		mod:warning(msg)
	end
end

local function _walk(t, path, first)
	local v = t

	for i = first, #path do
		if type(v) ~= "table" then
			return nil
		end

		v = v[path[i]]
	end

	return v
end

local function _fmt_number(n)
	local s = string.format("%.2f", n)

	s = s:gsub("0+$", ""):gsub("%.$", "")

	return s
end

local FORMATS = {
	pct = function(n)
		return _fmt_number(n * 100) .. "%"
	end,
	num = function(n)
		return _fmt_number(n)
	end,
	sec = function(n)
		return _fmt_number(n) .. "s"
	end,
}

-- Raw value for a spec ("@" in the template name = the full trait id):
--   { "trait", "@_parent", key1, key2, ... } -> trait definition buffs[name][tier][key...]
--   { "buff",  "@_child",  key1, key2, ... } -> BuffTemplates[name][key...]
local function _raw_value(trait_name, trait_definition, spec, tier)
	local source = spec[1]
	local name = type(spec[2]) == "string" and spec[2]:gsub("@", function()
		return trait_name
	end) or spec[2]

	if source == "trait" then
		local buffs = trait_definition and trait_definition.buffs
		local tiers = buffs and buffs[name]
		local per_tier = tiers and (tiers[tier] or tiers[#tiers])

		return per_tier and _walk(per_tier, spec, 3)
	elseif source == "buff" then
		local template = BuffTemplates[name]

		return template and _walk(template, spec, 3)
	end

	return nil
end

-- Returns the formatted values, or nil if any value is missing (then no note
-- is shown rather than a wrong one). get_raw(spec) reads one raw value.
local function _build_values(label, values, get_raw)
	local raw = {}

	for key, spec in pairs(values) do
		if not spec.compute then
			raw[key] = get_raw(spec)
		end
	end

	-- Computed values use the raw numbers read above.
	for key, spec in pairs(values) do
		if spec.compute then
			local ok, result = pcall(spec.compute, raw)

			raw[key] = ok and result or nil
		end
	end

	local out = {}

	for key, spec in pairs(values) do
		local v = raw[key]

		if type(v) == "number" then
			out[key] = (FORMATS[spec.fmt] or FORMATS.num)(v)
		elseif type(v) == "string" then
			out[key] = v
		else
			_warn_once(label .. key, string.format("missing value '%s' for %s (game data changed?)", key, label))

			return nil
		end
	end

	return out
end

-- Blessing types, longest first, so "x_parent_y" wins over "y".
local _types = {}

for type_name in pairs(Entries.blessings) do
	_types[#_types + 1] = type_name
end

table.sort(_types, function(a, b)
	return #a > #b
end)

local TRAIT_PREFIX = "weapon_trait_bespoke_"
local _resolved = {}

-- trait id -> { text, values } for that weapon family (false if none).
local function _resolve(trait_name)
	local cached = _resolved[trait_name]

	if cached ~= nil then
		return cached
	end

	local result = false

	if trait_name:sub(1, #TRAIT_PREFIX) == TRAIT_PREFIX then
		local rest = trait_name:sub(#TRAIT_PREFIX + 1)

		for _, type_name in ipairs(_types) do
			local tail = "_" .. type_name

			if #rest > #tail and rest:sub(-#tail) == tail then
				local family = rest:sub(1, #rest - #tail)
				local entry = Entries.blessings[type_name]
				local override = entry.families and entry.families[family]
				local values = {}

				for key, spec in pairs(entry.values or {}) do
					values[key] = spec
				end

				if override and override.values then
					for key, spec in pairs(override.values) do
						values[key] = spec
					end
				end

				local text

				if override and override.text ~= nil then
					text = override.text
				else
					text = entry.text
				end

				result = text and { text = text, values = values } or false

				break
			end
		end
	end

	_resolved[trait_name] = result

	return result
end

local function _fill(text, values)
	return (text:gsub("{([%w_]+)}", function(key)
		return values[key] or "?"
	end))
end

local function _extra_text(trait_name, tier)
	local entry = _resolve(trait_name)

	if not entry then
		return nil
	end

	local trait_definition = WeaponTraitTemplates[trait_name]
	local values = _build_values(trait_name, entry.values, function(spec)
		return _raw_value(trait_name, trait_definition, spec, tier)
	end)

	if not values then
		return nil
	end

	local size = FIT_SIZES[_fit_level] or FIT_SIZES[0]

	return COLOR_SHORT .. "{#size(" .. size .. ")}" .. _fill(entry.text, values) .. COLOR_RESET
end

mod:hook(Items, "trait_description", function(func, item, rarity, lerp_value)
	local description = func(item, rarity, lerp_value)
	local trait_name = item and item.trait

	if type(description) ~= "string" or not trait_name then
		return description
	end

	local tier = math.clamp(tonumber(rarity) or 4, 1, 4)
	local ok, extra = pcall(_extra_text, trait_name, tier)

	if not ok then
		_warn_once("err" .. trait_name, "error building text for " .. tostring(trait_name) .. ": " .. tostring(extra))

		return description
	end

	if extra then
		return description .. "\n" .. extra
	end

	return description
end)

-- Height the weapon panel can use before it reaches the Equip button
-- (inventory weapon screen only). nil = no limit needed here.
local FIT_MARGIN = 12

local function _available_height(element)
	local parent = element._parent
	local equip_button = parent and parent._widgets_by_name and parent._widgets_by_name.equip_button

	-- Inventory weapon screen only (other screens put the button elsewhere).
	if not parent or parent.__class_name ~= "InventoryWeaponsView" then
		return nil
	end

	if not equip_button or parent._weapon_stats ~= element or not parent._scenegraph_world_position then
		return nil
	end

	local button_position = parent:_scenegraph_world_position("equip_button")
	local grid_position = element:scenegraph_world_position("grid_background")

	if not button_position or not grid_position then
		return nil
	end

	local height = button_position[2] - grid_position[2] - FIT_MARGIN

	return height > 100 and height or nil
end

local function _clip_to(element, height)
	local menu_settings = element._menu_settings
	local grid_size = menu_settings and menu_settings.grid_size
	local mask_size = menu_settings and menu_settings.mask_size

	if not grid_size or not mask_size or grid_size[2] <= height then
		return
	end

	grid_size[2] = height
	mask_size[2] = height

	local shine_overlay_widget = element._widgets_by_name and element._widgets_by_name.shine_overlay

	if shine_overlay_widget then
		shine_overlay_widget.style.texture.size[2] = height - 25
	end

	element:force_update_list_size()
end

-- The game can require this file more than once; hook each class table once.
local _hooked_classes = setmetatable({}, { __mode = "k" })

mod:hook_require("scripts/ui/view_elements/view_element_weapon_stats/view_element_weapon_stats", function(ViewElementWeaponStats)
	if _hooked_classes[ViewElementWeaponStats] then
		return
	end

	_hooked_classes[ViewElementWeaponStats] = true

	mod:hook(ViewElementWeaponStats, "_on_present_grid_layout_changed", function(func, self, ...)
		local level = self.__ez_fit_level or 0

		_fit_level = level

		local call_ok, call_err = pcall(func, self, ...)

		_fit_level = 0

		-- Each new presentation starts back at level 0.
		self.__ez_fit_level = nil

		if not call_ok then
			error(call_err, 0)
		end

		local ok, height = pcall(_available_height, self)

		if not ok or not height then
			return
		end

		local needed = self:grid_length() + 35

		if needed <= height then
			return
		end

		if level < MAX_FIT_LEVEL then
			self.__ez_fit_level = level + 1
			-- Forget the current layout so the game rebuilds the text widgets
			-- (otherwise it only reorders the existing ones).
			self._grid_layout = nil
			self:_on_present_grid_layout_changed(...)
			self.__ez_fit_level = nil
		else
			pcall(_clip_to, self, height)
		end
	end)
end)

-- ---------------------------------------------------------------------------
-- Talents: one note under the talent text in the talent tree tooltip only
-- (not the "next level" part, the mission overlay or other screens).
-- ---------------------------------------------------------------------------

local Talents = type(Entries.talents) == "table" and Entries.talents or {}

-- Raw value for a talent spec:
--   { "talent", format_key }   -> the value the game's own talent text uses
--   { "buff", name, key1, ... } -> BuffTemplates[name][key...]
local function _talent_raw(talent, spec, points_spent)
	local source = spec[1]

	if source == "buff" then
		local template = BuffTemplates[spec[2]]

		return template and _walk(template, spec, 3)
	elseif source ~= "talent" then
		return nil
	end

	local config = talent.format_values and talent.format_values[spec[2]]

	if type(config) ~= "table" then
		return nil
	end

	local find = config.find_value

	if not find then
		return config.value
	end

	if find.find_value_type ~= "buff_template" or type(find.path) ~= "table" then
		return nil
	end

	local template = BuffTemplates[find.buff_template_name]
	local base = template

	if template and find.tier then
		local overrides = template.talent_overrides

		if type(overrides) ~= "table" or #overrides == 0 then
			return nil
		end

		base = overrides[math.clamp(points_spent or 1, 1, #overrides)]
	end

	return base and _walk(base, find.path, 1)
end

local function _talent_extra(talent_id, talent, points_spent)
	local entry = Talents[talent_id]

	if type(entry) ~= "table" or not entry.text then
		return nil
	end

	local values = _build_values(talent_id, entry.values or {}, function(spec)
		return _talent_raw(talent, spec, points_spent)
	end)

	if not values then
		return nil
	end

	return COLOR_SHORT .. _fill(entry.text, values) .. COLOR_RESET
end

-- Talent id of the tooltip being built; cleared after the first description
-- call so the "next level" text gets no second copy.
local _pending_talent_id = nil

mod:hook_require("scripts/ui/views/talent_builder_view/utilities/talent_layout_parser", function(TalentLayoutParser)
	if _hooked_classes[TalentLayoutParser] then
		return
	end

	_hooked_classes[TalentLayoutParser] = true

	mod:hook(TalentLayoutParser, "talent_description", function(func, talent_definition, points_spent, value_color)
		local description = func(talent_definition, points_spent, value_color)
		local talent_id = _pending_talent_id

		if not talent_id then
			return description
		end

		_pending_talent_id = nil

		if type(description) ~= "string" or type(talent_definition) ~= "table" then
			return description
		end

		local ok, extra = pcall(_talent_extra, talent_id, talent_definition, points_spent)

		if not ok then
			_warn_once("err" .. talent_id, "error building text for " .. talent_id .. ": " .. tostring(extra))

			return description
		end

		if extra then
			return description .. "\n" .. extra
		end

		return description
	end)
end)

mod:hook_require("scripts/ui/views/talent_builder_view/talent_builder_view", function(TalentBuilderView)
	if _hooked_classes[TalentBuilderView] then
		return
	end

	_hooked_classes[TalentBuilderView] = true

	mod:hook(TalentBuilderView, "_setup_tooltip_info", function(func, self, node, ...)
		local talent_id = node and node.talent

		_pending_talent_id = type(talent_id) == "string" and talent_id or nil

		local ok, err = pcall(func, self, node, ...)

		_pending_talent_id = nil

		if not ok then
			error(err, 0)
		end
	end)
end)
