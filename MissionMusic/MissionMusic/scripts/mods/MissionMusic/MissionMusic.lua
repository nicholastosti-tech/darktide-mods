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
local sent = nil    -- last music_combat state this mod sent

-- The game only plays "normal" while the player's attack intensity is above 0,
-- and the music in that state follows the "player_attack_intensity" parameter.
-- With the filler on and intensity at 0, that music can fade to silence, so
-- while the filler is on the parameter is held at a floor (Mod Options).
local INTENSITY_PARAM = "player_attack_intensity"

local function filler_wanted()
	return mod:is_enabled()
		and real.music_game_state == "mission"
		and (real.music_objective or NONE) == NONE
		and real.music_zone ~= nil and not SKIP_ZONES[real.music_zone]
		and real.music_combat == NONE
end

local function combat_to_send()
	local state = filler_wanted() and FILLER or real.music_combat
	if state ~= sent then
		sent = state
		mod:info("music_combat -> %s (game: %s, objective: %s, zone: %s, game state: %s)",
			tostring(state), tostring(real.music_combat), tostring(real.music_objective),
			tostring(real.music_zone), tostring(real.music_game_state))
	end
	return state
end

-- Runs right after the game sets the parameter from the real intensity (every 0.25 s),
-- so when the filler stops the game's own value is back within a quarter second.
mod:hook_safe("WwiseStateGroupCombat", "_update_intensity", function(self)
	-- Also while the game's own light-fight music ("normal") plays, so the music
	-- does not dip when a small fight starts after a filled quiet stretch.
	if not (mod:is_enabled() and sent == FILLER and real.music_game_state == "mission") then return end
	local floor = tonumber(mod:get("filler_strength")) or 50
	local ext = self._music_parameter_extension
	local real_value = ext and (ext:intensity_percent() or 0) * 100 or 0
	if real_value < floor and self._wwise_world then
		WwiseWorld.set_global_parameter(self._wwise_world, INTENSITY_PARAM, floor)
	end
end)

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
