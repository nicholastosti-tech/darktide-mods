-- EZ Immersion (TostEZ28): two immersive HUD views, one button each. Full shows nothing. Light shows the essentials,
-- small and in the corners. Display only: tagging, dialogue, chat and every timer keep running underneath.
-- "ui_hud.lua:387" and the like point at the game's own scripts, version 1.14.
local mod = get_mod("EZImmersion")
local Hud = require("scripts/utilities/ui/hud")
local BUTTONS = mod:io_dofile("EZImmersion/scripts/mods/EZImmersion/EZImmersion_buttons")

local LIGHT, FULL = 1, 2
local view = 0 -- what the player asked for: 0 = normal HUD; back to 0 every time the game starts
local live = setmetatable({ view = 0 }, { __mode = "v" }) -- .hud = the HUD on screen, .view = what it really shows now
local session = mod:persistent_table("session") -- .failed outlives a mod reload, not a game restart

local MEDALS = "HudElementGameplayMedals"

-- Never hidden: tagging and its wheel, markers (cut down below), the overlay you hold a key for, cutscene bars and
-- fades, and the "Evacuate Immediately" danger warning
local ALWAYS = {
	HudElementSmartTagging = true,
	HudElementWorldMarkers = true,
	HudElementTacticalOverlay = true,
	HudElementCutsceneOverlay = true,
	HudElementCutsceneFading = true,
	HudElementDangerZoneOverlay = true,
}
-- Light hides these. Objectives stay just like in the normal HUD, and so does a part it doesn't know, from another mod
-- or a game update.
local LIGHT_HIDES = {
	HudElementWieldInfo = true,
	HudElementCharacterNewsFeed = true,
	HudElementPlayerCompass = true,
	HudElementMinionShieldHealth = true,
	HudElementCombatFeed = true,
	HudElementAreaNotificationPopup = true,
	HudElementMissionSpeakerPopup = true,
	HudElementPlayerBuffs = true,
	HudElementNameplates = true,
	HudElementGameplayAchievements = true,
}
-- Markers that Light still draws: objectives, button prompts, tags, pings, and a teammate who needs help
local LIGHT_MARKERS = {
	objective = true,
	interaction = true,
	unit_threat = true,
	unit_threat_veteran = true,
	unit_threat_companion = true,
	location_ping = true,
	location_threat = true,
	location_attention = true,
	player_assistance = true,
}
-- Light makes these smaller. Everything around the crosshair or out in the world keeps the game's size, because
-- tagging measures from there.
local CORNER_PARTS = {
	"HudElementTeamPanelHandler",
	"HudElementPlayerAbilityHandler",
	"HudElementPlayerWeaponHandler",
	"HudElementStamina",
	"HudElementDodgeCounter",
	"HudElementOvercharge",
	"HudElementBossHealth",
}
-- Smaller boss bars would slide up into the objective progress bar. Their middle stays where the game has it (y 101),
-- or a little lower when their name would still touch the objective's text.
local function boss_spot(home, size)
	local middle = math.max(101, 55 + 59 * size)

	return home[1], home[2] + middle / size - 101, home[4], home[5]
end

-- Teammates keep the game's distance to your own health, only smaller. 30 is how far the flash of a broken toughness bar
-- reaches below a panel: larger teammates start a little higher for it.
local function mate_spot(home, size, mate_size, homes)
	local first = -homes.player_1[2]
	local bottom = math.max(first * size, (first - 30) * size + 30 * mate_size)

	return home[1], home[2] + first - bottom / mate_size, home[4], home[5]
end

local BAR_OPACITY = 0.75 -- stamina and dodges in Light

-- Light moves these: x, y and the sides of the screen to count from. Stamina and dodges go from under the crosshair to
-- the bottom center, level with the health bar, peril and heat above the abilities.
local SPOTS = {
	HudElementStamina = { area = { 0, -69, "center", "bottom" } },
	HudElementDodgeCounter = { area = { 0, -50, "center", "bottom" } },
	HudElementOvercharge = { overheat = { -430, -190, "right", "bottom" }, warp_charge = { -430, -190, "right", "bottom" } },
	HudElementBossHealth = { background = boss_spot, extra_anchor_center = boss_spot },
	HudElementTeamPanelHandler = { player_1 = mate_spot, player_2 = mate_spot, player_3 = mate_spot },
}
-- Hiding is for normal play only. Menus, wheels, the held overlay, cutscenes and being down for good keep the game's
-- own choice. Size and corners stay while you hold a wheel or the overlay, or the HUD would jump around.
local VIEW_GROUPS = { alive = true, player_in_danger_zone = true }
local HELD_GROUPS = { alive = true, player_in_danger_zone = true, communication_wheel = true, emote_wheel = true, tactical_overlay = true }
local SWITCH_GROUPS = { alive = true, player_in_danger_zone = true, tactical_overlay = true }
local NOT_A_MISSION = { hub = true, prologue_hub = true, prologue = true, training_grounds = true }

local shown = setmetatable({}, { __mode = "k" }) -- HUD -> what it was last set up for
local layout = setmetatable({}, { __mode = "k" }) -- HUD -> size of the corner parts while Light has them
local hidden = setmetatable({}, { __mode = "k" }) -- HUD part -> true while one of our views hides it
local mate_layout = setmetatable({}, { __mode = "k" }) -- HUD -> size of the teammate panels while Light has them
local moved = setmetatable({}, { __mode = "k" }) -- HUD part -> true while it still has a spot to go back to

-- Parts that save up messages while they are hidden: thrown away, or old ones would all play when the HUD comes back.
-- A popup on screen is stopped too: it would freeze, then finish later. Its next one starts from a clean state.
local QUEUES = {
	HudElementCombatFeed = "_notifications",
	HudElementMissionObjectivePopup = "_popup_queue",
	HudElementAreaNotificationPopup = "_area_notificactions_queue", -- spelled like this in the game
}

local function set_hidden(element, is_hidden)
	local queue = QUEUES[element.__class_name]

	if queue and type(element[queue]) == "table" then
		if element._popup_animation_id then
			element:_stop_animation_if_active(element._popup_animation_id)

			element._popup_animation_id = nil
			element._active_popup_widget = nil
		end

		table.clear(element[queue])
	end

	hidden[element] = is_hidden or nil
end

-- Light's corners. The five values of every spot are kept on the HUD part itself, so they go away together with it.
-- A new spot is always worked out from those, so a change of size never adds up.
local function move_spots(hud, size, mate_size)
	for name, spots in pairs(SPOTS) do
		local element = hud._elements[name]

		if element then
			element._ezi_home = element._ezi_home or {}
			moved[element] = true

			local homes = element._ezi_home

			for id in pairs(spots) do
				local node = element._ui_scenegraph[id]
				local position = node.position

				homes[id] = homes[id] or { position[1], position[2], position[3], node.horizontal_alignment, node.vertical_alignment }
			end

			for id, spot in pairs(spots) do
				local x, y, side, edge

				if type(spot) == "function" then
					x, y, side, edge = spot(homes[id], size, mate_size, homes)
				else
					x, y, side, edge = spot[1], spot[2], spot[3], spot[4]
				end

				element:set_scenegraph_position(id, x, y, nil, side, edge)
			end
		end
	end
end

local function put_back(element, id, home)
	local node = element._ui_scenegraph[id]
	local position = node.position

	position[1], position[2], position[3] = home[1], home[2], home[3]
	node.horizontal_alignment, node.vertical_alignment = home[4], home[5]
	element._update_scenegraph = true
end

-- The teammate panels keep a copy of their spot. The game's own function hands it out again. A HUD part that is already
-- thrown away has no panels anymore.
local function hand_out(element)
	if element._player_panels_array then
		element:_align_panels()
	end
end

-- Each spot on its own, so one that fails never keeps the others away. It is tried again on every update.
local function restore_spots()
	local all_back = true

	for element in pairs(moved) do
		if not layout[element._parent] then
			local homes = element._ezi_home

			for id, home in pairs(homes) do
				if pcall(put_back, element, id, home) then
					homes[id] = nil
				end
			end

			if next(homes) == nil and pcall(hand_out, element) then
				element._ezi_home = nil
				moved[element] = nil
			else
				all_back = false
			end
		end
	end

	return all_back
end

local function set_layout(hud, size, mate_size)
	if layout[hud] == size and mate_layout[hud] == mate_size then
		return
	end

	layout[hud], mate_layout[hud] = size, mate_size
	hud._hud_scale_modified = true -- the game's own way to resize a running HUD (ui_hud.lua:358, 567)

	if size then
		move_spots(hud, size, mate_size)
	elseif not restore_spots() then
		error("a HUD part could not go back to its place yet")
	end
end

-- Controller buttons. true = held, or has to be let go first.
local was_down = { [FULL] = true, [LIGHT] = true }
local last_pad

local function forget_pad()
	last_pad = nil
	was_down[FULL], was_down[LIGHT] = true, true
end

-- Back to the normal HUD, whatever we changed. The game sets every part again on the next frame.
local function release()
	view = 0
	live.view = 0

	forget_pad()

	for hud in pairs(layout) do
		layout[hud], mate_layout[hud] = nil, nil
		hud._hud_scale_modified = true
	end

	restore_spots()

	for hud in pairs(shown) do
		hud._current_group_name = nil
		shown[hud] = nil
	end

	for element in pairs(hidden) do
		if not pcall(set_hidden, element, false) then
			hidden[element] = nil
		end
	end
end

local function fail(err)
	if session.failed then
		return
	end

	session.failed = true

	release()
	mod:info("turned itself off until the game restarts: %s", tostring(err))
	mod:echo(mod:localize("failed"))
end

-- Perf Check, our private test mod, once had the same two views
local function rival()
	local other = get_mod("PerfCheck")

	return other ~= nil and other.toggle_clean_view ~= nil and other:is_enabled()
end

-- The HUD of the local player, alive in a mission or the Psykhanium: not the hub, not a tutorial, not spectating
local function is_mission_hud(hud)
	local game_mode = Managers.state and Managers.state.game_mode

	return game_mode ~= nil
		and hud._elements ~= nil
		and hud._elements.HudElementPlayerWeaponHandler ~= nil
		and not NOT_A_MISSION[game_mode:game_mode_name()]
		and hud:player() == Managers.player:local_player(1)
end

-- Our medal mod draws two screens you open with a key: the medal history and the scoreboard archive. The history holds
-- the D-pad while it is open, and lets go in its own update. So the part stays until both are closed and it has let go.
local function medals_busy(hud)
	local element = hud._elements[MEDALS]
	local medals = element and get_mod("GameplayMedals")

	return element ~= nil and (medals and (medals.panel_visible or medals.sb_archive_visible) or element._sm_dpad_locked) and true or false
end

-- The view this HUD should have, and one number for everything that decides what is shown
local function wanted(hud)
	if view == 0 or not is_mission_hud(hud) or Managers.ui:chat_using_input() then
		return 0, 0
	end

	return view, view * 4 + (medals_busy(hud) and 2 or 0) + (mod:get("light_crosshair") and 1 or 0)
end

local function stays(hud, name, current)
	if ALWAYS[name] then
		return true
	elseif name == MEDALS then
		return medals_busy(hud)
	elseif current == FULL then
		return false
	elseif name == "HudElementCrosshair" then
		return mod:get("light_crosshair")
	end

	return not LIGHT_HIDES[name]
end

local function apply(hud, want, key, before)
	local group = hud._current_group_name
	local current = VIEW_GROUPS[group] and want or 0

	if current > 0 then
		live.hud, live.view = hud, current
	elseif live.hud == hud then
		live.view = 0
	end

	if want == LIGHT and HELD_GROUPS[group] then
		set_layout(hud, mod:get("light_size") / 100, mod:get("light_mates") / 100)
	else
		set_layout(hud, nil, nil)
	end

	if group == before then
		return
	end

	shown[hud] = key

	local visible = hud._currently_visible_elements

	for _, element in ipairs(hud._elements_array) do
		local name = element.__class_name

		if visible[name] and current > 0 and not stays(hud, name, current) then
			if element.set_visible then
				element:set_visible(false, hud._ui_renderer, hud._elements_hud_retained_mode_lookup[name])
			end

			visible[name] = false

			set_hidden(element, true)
		elseif visible[name] and hidden[element] then
			set_hidden(element, false)
		end
	end
end

-- The game neither updates nor draws a part it counts as hidden (ui_hud.lua:387, 433)
mod:hook("UIHud", "_update_element_visibility", function(func, self)
	local want, key = 0, 0

	if not session.failed then
		local ok, result, result_key = pcall(wanted, self)

		if ok then
			want, key = result, result_key
		else
			fail(result)
		end
	end

	-- Makes the game set every part again, on its own terms, before we hide any
	if (shown[self] or 0) ~= key then
		self._current_group_name = nil
	end

	local before = self._current_group_name

	func(self)

	if not session.failed then
		local ok, err = pcall(apply, self, want, key, before)

		if not ok then
			fail(err)
		end
	end
end)

local function view_now()
	local ui = Managers.ui

	return live.view > 0 and live.hud ~= nil and ui and ui:get_hud() == live.hud and live.view or 0
end

local function view_of(element)
	return element._parent == live.hud and view_now() or 0
end

-- Smaller corner parts. The game sets the size right before it runs or draws a part and takes it back right after
-- (ui_hud.lua:375, 440), so this only ever reaches that one part.
local function set_scale(render_settings, scale)
	render_settings.scale = scale
	render_settings.inverse_scale = 1 / scale
end

for _, name in ipairs(CORNER_PARTS) do
	for _, method in ipairs({ "begin_update", "draw" }) do
		mod:hook(name, method, function(func, self, dt, t, ui_renderer, render_settings, ...)
			local size = layout[self._parent]

			if size then
				set_scale(render_settings, Hud.hud_scale() * size)
			end

			return func(self, dt, t, ui_renderer, render_settings, ...)
		end)
	end
end

-- Things inside a corner part with a size of their own. The part goes on with its size right after.
local function run_at(scale, func, self, dt, t, ui_renderer, render_settings, ...)
	local before, inverse_before = render_settings.scale, render_settings.inverse_scale

	set_scale(render_settings, scale)

	local ok, err = pcall(func, self, dt, t, ui_renderer, render_settings, ...)

	render_settings.scale, render_settings.inverse_scale = before, inverse_before

	if not ok then
		error(err, 0)
	end
end

for _, method in ipairs({ "update", "draw" }) do
	-- One ability bar can sit at the crosshair (a game option). It belongs to the abilities, but keeps its size.
	mod:hook("HudElementPlayerAbilityResourceCrosshairBar", method, function(func, self, ...)
		if not layout[self._parent] then
			return func(self, ...)
		end

		return run_at(Hud.hud_scale(), func, self, ...)
	end)

	-- Teammate panels live in the same part as your own health, and are even smaller. The second kind is for people who
	-- are in the Psykhanium with you, but not in your session.
	for _, name in ipairs({ "HudElementTeamPlayerPanel", "HudElementTeamPlayerPanelHub" }) do
		mod:hook(name, method, function(func, self, ...)
			local mate_size = mate_layout[self._parent]

			if not mate_size then
				return func(self, ...)
			end

			return run_at(Hud.hud_scale() * mate_size, func, self, ...)
		end)
	end
end

-- Stamina and dodges are a little see-through in Light. Both set the opacity themselves, from their own fade value, right
-- before they draw. That value and the shared one always go back, also after an error, so no other part gets dim.
for _, name in ipairs({ "HudElementStamina", "HudElementDodgeCounter" }) do
	mod:hook(name, "_draw_widgets", function(func, self, dt, t, input_service, ui_renderer, render_settings, ...)
		local fade = self._alpha_multiplier

		if not layout[self._parent] or type(fade) ~= "number" then
			return func(self, dt, t, input_service, ui_renderer, render_settings, ...)
		end

		local shared = render_settings.alpha_multiplier

		self._alpha_multiplier = fade * BAR_OPACITY

		local ok, err = pcall(func, self, dt, t, input_service, ui_renderer, render_settings, ...)

		self._alpha_multiplier = fade
		render_settings.alpha_multiplier = shared

		if not ok then
			error(err, 0)
		end
	end)
end

mod:hook("HudElementCombatFeed", "_add_combat_feed_message", function(func, self, ...)
	if not hidden[self] then
		return func(self, ...)
	end
end)

-- Runs the game's drawing with some widgets unseen, and gives them their look back
local function draw_without(widgets, func, self, ...)
	local was = {}

	for i, widget in ipairs(widgets) do
		was[i] = widget.visible
		widget.visible = false
	end

	local ok, err = pcall(func, self, ...)

	for i, widget in ipairs(widgets) do
		widget.visible = was[i]
	end

	if not ok then
		error(err, 0)
	end
end

-- Floating markers: all of them still move, age and get their size, as tagging aims with that size, and the game works
-- it out while it draws (hud_element_world_markers.lua:554). Only the picture is left out.
mod:hook("HudElementWorldMarkers", "_draw_markers", function(func, self, ...)
	local current = view_of(self)

	if current == 0 then
		return func(self, ...)
	end

	local unseen = {}

	for marker_type, markers in pairs(self._markers_by_type) do
		if current == FULL or not LIGHT_MARKERS[marker_type] then
			for _, marker in ipairs(markers) do
				if marker.draw and marker.widget then
					unseen[#unseen + 1] = marker.widget
				end
			end
		end
	end

	draw_without(unseen, func, self, ...)
end)

-- The line to the thing you could tag. The part that finds it runs in the same function, so only the line goes.
mod:hook("HudElementSmartTagging", "_draw_active_interaction_line", function(func, self, ...)
	if view_of(self) ~= FULL then
		return func(self, ...)
	end
end)

-- The ping sound of your own tags, also for a tag from the wheel, which gives the normal HUD while you hold it. Your
-- character's voice line is played elsewhere (hud_element_smart_tagging.lua:1168), and teammates' tags keep their sound.
mod:hook("HudElementSmartTagging", "_play_tag_sound", function(func, self, tag_instance, ...)
	local hud = self._parent

	if math.floor((shown[hud] or 0) / 4) == FULL then
		local tagger = tag_instance:tagger_player()

		if tagger and tagger:unique_id() == hud:player():unique_id() then
			return
		end
	end

	return func(self, tag_instance, ...)
end)

-- Outlines: the game already hides them all during cutscenes and keeps them up to date meanwhile
-- (outline_system.lua:317). Only this system on this PC gets that answer. No tag or outline is removed.
mod:hook("OutlineSystem", "_cinematic_active", function(func, self)
	return func(self) or view_now() == FULL
end)

-- Subtitles: the lines keep playing, only the text is not drawn
mod:hook("ConstantElementSubtitles", "_draw_widgets", function(func, self, ...)
	if view_now() == 0 then
		return func(self, ...)
	end
end)

-- Chat: messages still arrive. It comes back while you type, as that brings the normal HUD back (see wanted).
mod:hook("ConstantElementChat", "_draw_widgets", function(func, self, ...)
	if view_now() ~= FULL then
		return func(self, ...)
	end
end)

-- Messages on the right. They grow old while they are drawn, so the game still draws them, but unseen.
-- Warnings, votes, invites, plain messages ("default" also says when a vote or a search failed) and anything new stay.
local QUIET_MESSAGES = {
	mission = true,
	item_granted = true,
	currency = true,
	achievement = true,
	contract = true,
	penance_item_can_be_claimed = true,
	player_assist = true,
	player_assist_assisting_and_assisted = true,
	collectible = true,
	helped_collect_collectible = true,
	destructible = true,
	minion_loot_steal = true,
	minion_loot_drop = true,
	player_loot_drop = true,
	mutator = true,
	havoc_status = true,
}

mod:hook("ConstantElementNotificationFeed", "_draw_widgets", function(func, self, ...)
	if view_now() ~= FULL then
		return func(self, ...)
	end

	local unseen = {}

	for _, notification in ipairs(self._notifications) do
		if notification.widget and notification.data and QUIET_MESSAGES[notification.data.type] then
			unseen[#unseen + 1] = notification.widget
		end
	end

	draw_without(unseen, func, self, ...)
end)

-- Game feedback that is a sound and nothing else: headshot, crit and kill sounds, coherency chimes, the chimes of the
-- messages Full hides, and our medals. Each hit cue plays on top of the real hit sound, which stays. Only this PC.
-- Kept: backstab warnings, no-damage armor hits and breaking shields (often the only sound there), healing, timers.
local MUTED_SOUNDS = {}

for folder, names in pairs({
	player = { "play_elite_killed", "play_special_killed", "play_monster_killed" },
	weapon = {
		"play_indicator_weakspot",
		"play_indicator_weakspot_armored",
		"play_hit_indicator_weakspot_melee_blunt",
		"play_hit_indicator_weakspot_melee_sharp",
		"play_indicator_crit",
		"play_indicator_crit_weak",
		"play_indicator_crit_psyker",
		"play_indicator_crit_melee_hit",
		"play_indicator_crit_melee_hit_slashing",
		"play_indicator_crit_melee_swing",
		"play_indicator_perfect_block",
		"play_indicator_death_psyker",
		"play_indicator_force_kill_2d",
		"play_hit_indicator_death_knife",
	},
	ui = {
		"play_hud_coherency_on",
		"play_hud_coherency_off",
		"play_hud_notifications_collectible_pickup",
		"play_hud_notifications_collectible_pickup_helped",
		"play_hud_notifications_credits_received",
		"play_hud_notifications_diamantine_received",
		"play_hud_notifications_plasteel_received",
		"play_hud_notifications_expeditions_loot_received",
		"play_hud_notifications_expeditions_salvage_received",
		"play_hud_notifications_item_tier_1",
		"play_hud_notifications_item_tier_2",
		"play_hud_notifications_item_tier_3",
		"play_hud_objective_complete",
		"play_ui_item_result_ovelay_tier_1", -- spelled like this in the game
		"play_ui_item_result_ovelay_tier_2",
		"play_ui_item_result_ovelay_tier_3",
		"play_ui_mastery_traits_rank_up_max",
		"play_ui_mastery_traits_rank_up",
		"play_ui_empower_weapon_max",
		"play_ui_eor_mastery_xp_level_up",
		"play_ui_havoc_eor_card_rank_up",
	},
}) do
	for _, name in ipairs(names) do
		MUTED_SOUNDS["wwise/events/" .. folder .. "/" .. name] = true
		MUTED_SOUNDS["wwise/events/" .. folder .. "/" .. name .. "_husk"] = true
	end
end

-- Every message without a sound of its own shares these two, so they are only muted for a message Full hides
local MESSAGE_SOUNDS = {
	["wwise/events/ui/play_hud_notifications_default_enter"] = true,
	["wwise/events/ui/play_hud_notifications_default_exit"] = true,
}
local quiet_message = false -- true while the feed starts or ends a message Full hides

mod:hook("ConstantElementNotificationFeed", "_add_notification_message", function(func, self, message_type, ...)
	local before = quiet_message

	quiet_message = QUIET_MESSAGES[message_type] or false

	local ok, err = pcall(func, self, message_type, ...)

	quiet_message = before

	if not ok then
		error(err, 0)
	end
end)

mod:hook("ConstantElementNotificationFeed", "_evaluate_notification_removal", function(func, self, notification, ...)
	local before = quiet_message

	quiet_message = notification.data and QUIET_MESSAGES[notification.data.type] or false

	local ok, err = pcall(func, self, notification, ...)

	quiet_message = before

	if not ok then
		error(err, 0)
	end
end)

mod:hook(WwiseWorld, "trigger_resource_event", function(func, wwise_world, event_name, ...)
	if MUTED_SOUNDS[event_name] or quiet_message and MESSAGE_SOUNDS[event_name] then
		local ui = Managers.ui
		local hud = ui and ui:get_hud()

		if hud and math.floor((shown[hud] or 0) / 4) == FULL and HELD_GROUPS[hud._current_group_name] then
			return
		end
	end

	return func(wwise_world, event_name, ...)
end)

-- The buttons
local SAME_PRESS = 0.15 -- seconds; two buttons at once count as one press
local switched_at = -1
local told_rival = false

local function can_switch()
	local ui = Managers.ui
	local hud = ui and ui:get_hud()

	return hud ~= nil and not session.failed and mod:is_enabled() and is_mission_hud(hud) and SWITCH_GROUPS[hud._current_group_name] and not ui:chat_using_input()
end

local function switch_to(new_view)
	local now = Application.time_since_launch()

	if now - switched_at < SAME_PRESS or not can_switch() then
		return
	end

	switched_at = now

	if rival() then
		if not told_rival then
			told_rival = true

			mod:echo(mod:localize("rival"))
		end

		return
	end

	view = view == new_view and 0 or new_view
end

mod.toggle_full = function()
	switch_to(FULL)
end

-- One key for both views: Full gets it
local function same_keys()
	local full_keys, light_keys = mod:get("full_key"), mod:get("light_key")

	return type(full_keys) == "table" and type(light_keys) == "table" and #full_keys > 0 and table.concat(full_keys, "+") == table.concat(light_keys, "+")
end

mod.toggle_light = function()
	if not same_keys() then
		switch_to(LIGHT)
	end
end

-- Controller: the framework only knows keyboard and mouse, so the pad is read here. Only read: the button keeps its
-- own job in the game.
local BUTTON_BY_ID = {}

for _, button in ipairs(BUTTONS) do
	BUTTON_BY_ID[button.id] = button
end

local PAD_VIEWS = { { FULL, "full_pad" }, { LIGHT, "light_pad" } }

local function find_pad()
	local devices = CLASS.InputDevice and CLASS.InputDevice.last_pressed_of_type
	local best

	for _, device_type in ipairs({ "xbox_controller", "ps4_controller" }) do
		local device = devices and devices[device_type]

		if device and device:active() and (not best or (device._last_press_event or 0) > (best._last_press_event or 0)) then
			best = device
		end
	end

	return best
end

local function is_down(pad, names)
	local device_type = pad.device_type
	local index = names[device_type] and pad:button_index(device_type .. "_" .. names[device_type])

	return index ~= nil and pad:held(index)
end

-- D-pad Up and Down turn pages while a medal screen or a long buff list in the overlay is open. Then they are not ours.
local PAGE_BUTTONS = { d_up = true, d_down = true }

local function pages_open()
	local ui = Managers.ui
	local hud = ui and ui:get_hud()

	if not hud or not hud._elements then
		return false
	end

	local overlay = hud._elements.HudElementTacticalOverlay
	local buffs = overlay and overlay._buff_panel_grid

	return medals_busy(hud) or buffs ~= nil and buffs:can_scroll()
end

local function read_pad()
	local pad = find_pad()
	local ready = pad ~= nil and pad == last_pad and can_switch()
	local paging = ready and pages_open()
	local pressed

	last_pad = pad

	for _, entry in ipairs(PAD_VIEWS) do
		local which = entry[1]
		local button = BUTTON_BY_ID[mod:get(entry[2])]
		local down = true

		if ready and button and button.press and not (paging and PAGE_BUTTONS[button.press.xbox_controller]) then
			down = is_down(pad, button.press)

			if down and not was_down[which] and (not button.hold or is_down(pad, button.hold)) then
				-- "View + D-pad Up" wins over a plain "D-pad Up"
				if not pressed or button.hold and not pressed.hold then
					pressed = { view = which, hold = button.hold }
				end
			end
		end

		was_down[which] = down
	end

	if pressed then
		switch_to(pressed.view)
	end
end

local function same_pads()
	return mod:get("full_pad") ~= "off" and mod:get("full_pad") == mod:get("light_pad")
end

-- Never leave someone in a view without a button to get out: its own key, or its own button on a pad that is there
local function has_way_out()
	local keys = mod:get(view == FULL and "full_key" or "light_key")

	if type(keys) == "table" and #keys > 0 and (view == FULL or not same_keys()) then
		return true
	end

	local button = BUTTON_BY_ID[mod:get(view == FULL and "full_pad" or "light_pad")]

	return button ~= nil and button.press ~= nil and (view == FULL or not same_pads()) and find_pad() ~= nil
end

local function run()
	read_pad()

	if view > 0 and not has_way_out() then
		view = 0
	end
end

-- After a mod reload the same HUD is still up. If a spot could not go back before that, this copy takes it over.
local function adopt_spots()
	local ui = Managers.ui
	local hud = ui and ui:get_hud()

	if not hud or hud == live.seen or not hud._elements then
		return
	end

	live.seen = hud

	for name in pairs(SPOTS) do
		local element = hud._elements[name]

		if element and element._ezi_home then
			moved[element] = true
		end
	end
end

local waiting = false -- Perf Check is on

mod.update = function()
	-- Also while the mod is off
	adopt_spots()

	if next(moved) then
		restore_spots()
	end

	if session.failed or not mod:is_enabled() then
		return
	end

	local is_rival = rival()

	if is_rival ~= waiting then
		waiting = is_rival

		release()
		mod:info(is_rival and "waiting: Perf Check has its own HUD views" or "Perf Check is out of the way")
	end

	local ok, err = pcall(run)

	if not ok then
		fail(err)
	end
end

local BUTTON_SETTINGS = { full_key = true, full_pad = true, light_key = true, light_pad = true }

mod.on_setting_changed = function(setting_id)
	if not BUTTON_SETTINGS[setting_id] then
		return
	end

	forget_pad()

	if same_keys() or same_pads() then
		mod:echo(mod:localize("same_button"))
	end
end

mod.on_enabled = forget_pad
mod.on_disabled = release
mod.on_unload = release
