-- Mission Music: fills silent stretches of a mission with the game's own calm music.
-- How: the game's music controller (WwiseGameSyncManager) sends Wwise states each frame.
-- When it would send music_combat = "None" (silence) during a mission with no objective
-- music, this mod sends "normal" instead (the game's own low-intensity mission music).
-- Every other state (hordes, boss, events, evac, menus, hub) passes through untouched,
-- and Wwise's own music transitions do the fades, so tracks never overlap.
local mod = get_mod("MissionMusic")

local NONE = "None"
local FILLER = "normal"
local COMBAT = "music_combat"
local WATCHED = {
	music_combat = true,
	music_game_state = true,
	music_objective = true,
	music_zone = true,
}

-- Zones with no filler: the hub (Mourningstar), places with no music zone
-- (Psykhanium, shooting range, tutorial combat) and expeditions (own music system).
local SKIP_ZONES = {
	[NONE] = true,
	hub = true,
	expeditions = true,
}

local real = {}     -- group -> state the game itself wants

local function filler_wanted()
	return mod:is_enabled()
		and real.music_game_state == "mission"
		and (real.music_objective or NONE) == NONE
		and real.music_zone ~= nil and not SKIP_ZONES[real.music_zone]
		and real.music_combat == NONE
end

local function combat_to_send()
	if filler_wanted() then return FILLER end
	return real.music_combat
end

mod:hook("WwiseGameSyncManager", "_set_state", function(func, self, group_name, new_state)
	if not WATCHED[group_name] then
		return func(self, group_name, new_state)
	end

	real[group_name] = new_state

	if group_name == COMBAT then
		return func(self, COMBAT, combat_to_send())
	end

	func(self, group_name, new_state)

	-- Game, objective or zone changed: re-check whether the filler should be on.
	if real.music_combat ~= nil then
		func(self, COMBAT, combat_to_send())
	end
end)

-- Make the game re-send its real combat state on the next frame
-- (used when the mod is turned off or unloaded, so nothing stays forced).
local function release()
	local manager = Managers and Managers.wwise_game_sync
	local states = manager and manager._wwise_state_group_states
	if type(states) == "table" and states[COMBAT] == FILLER and real.music_combat ~= FILLER then
		states[COMBAT] = nil
	end
end

mod.on_disabled = function()
	release()
end

mod.on_enabled = function()
	-- The next frame's _set_state call re-applies the filler if it is wanted.
	local manager = Managers and Managers.wwise_game_sync
	local states = manager and manager._wwise_state_group_states
	if type(states) == "table" and real.music_combat == NONE then
		states[COMBAT] = nil
	end
end

mod.on_unload = function()
	release()
end
