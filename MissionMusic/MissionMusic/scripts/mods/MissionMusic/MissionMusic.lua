-- Mission Music: keeps the game's own music playing through the quiet parts of a mission.
-- How: the game's music controller (WwiseGameSyncManager) sends its Wwise music states every
-- frame through _set_state. When the game wants silence in a mission (its real music_combat
-- and music_objective are both "None"), this mod sends the states of one of the game's own
-- tracks instead, and rotates through the track list (shuffled, no repeats in a row).
-- The moment the game wants its own music (any fight, boss, objective event, evac or the end),
-- every state passes through untouched, so the two never overlap. Wwise does the fades.
--
-- Credits: which state combinations play which audible track, the track names and lengths
-- come from the research in ronvoluted's Jukebox (github.com/ronvoluted/darktide-mods) and
-- MordeKaizen2137's Music Selector. The code here is Nick's own (method reference only).
local mod = get_mod("MissionMusic")

local NONE = "None"
local GAME_STATE = "music_game_state"

-- State groups this mod sets while a playlist track plays. All others always pass through.
local OWNED = {
	music_zone = true,
	music_combat = true,
	music_objective = true,
	event_intensity = true,
	music_objective_progression = true,
	minion_aggro_intensity = true,
}

-- Zones with no playlist: the hub (Mourningstar), places with no music zone
-- (Psykhanium, shooting range, tutorial combat) and expeditions (own music system).
local SKIP_ZONES = {
	[NONE] = true,
	hub = true,
	expeditions = true,
	prologue = true,
	horde_mode = true, -- Mortis Trials (survival): its own music between waves
}

-- Tracks that play in a mission. Each one sets its own music_zone (the music is tied to it).
-- length = seconds before the next track. Left out on purpose: tracks the references mark
-- broken or silent, intro/menu/hub/prologue tracks (need other game states), placeholders,
-- the boss tracks that need a priming trick, and all boss tracks (they would sound like a
-- real boss is coming and hide the game's real boss warning).
local TRACKS = {
	{ name = "Immortal Imperium", zone = "zone_1", objective = "demolition_event", intensity = "high", length = 234 },
	{ name = "The Will of the Imperium", zone = "zone_1", objective = "demolition_event", length = 149 },
	{ name = "Disposal Unit (Imperium Mix)", zone = "zone_1", objective = "kill_event", intensity = "high", length = 213 },
	{ name = "Broadcast Apparatus", zone = "zone_1", objective = "collect_event", intensity = "high", length = 132 },
	{ name = "Apparatus Receiving", zone = "zone_1", objective = "collect_event", length = 142 },
	{ name = "Data Interference", zone = "zone_1", objective = "hacking_event", intensity = "high", length = 134 },
	{ name = "Sublevel Data Interrogation", zone = "zone_1", objective = "hacking_event", length = 136 },
	{ name = "Waiting to Strike", zone = "zone_1", objective = "fortification_event", length = 142 },
	{ name = "Escape Initiated", zone = "zone_1", objective = "escape_event", intensity = "high", length = 78 },
	{ name = "Last Man Standing", zone = "zone_1", objective = "last_man_standing", intensity = "high", length = 130 },
	{ name = "Transmission Commences", zone = "zone_4", objective = "scanning_event", length = 219 },
	{ name = "Offworld Auspex", zone = "zone_4", objective = "scanning_event", intensity = "high", length = 154 },
	{ name = "The Transit Horde", zone = "zone_1", combat = "horde_high", length = 124 },
	{ name = "Hive City Lowest Level (Side B)", zone = "zone_2", combat = "horde_high", length = 93 },
	{ name = "Forge Manufactorum (Side B)", zone = "zone_3", combat = "horde_high", length = 89 },
	{ name = "Reality Slipping", zone = "zone_4", combat = "horde_high", length = 165 },
	{ name = "Unrest in Throneside", zone = "zone_5", combat = "horde_high", length = 122 },
	{ name = "Warp Traveller", zone = "zone_6", combat = "horde_high", length = 190 },
}

-- The state a track needs for one owned group.
local function track_state(track, group_name)
	if group_name == "music_zone" then
		return track.zone
	elseif group_name == "music_combat" then
		return track.combat or NONE
	elseif group_name == "music_objective" then
		return track.objective or NONE
	elseif group_name == "event_intensity" then
		return track.intensity or "low"
	elseif group_name == "music_objective_progression" then
		return "one"
	end
	return NONE -- minion_aggro_intensity
end

local real = {}       -- group -> state the game itself wants
local current = nil   -- index in TRACKS of the playing track (nil = playlist off)
local played = 0      -- seconds the current track has played
local bag = {}        -- shuffled order of track indexes still to play
local last = nil      -- last track played, so a new shuffle never repeats it first

local function playlist_wanted()
	return real[GAME_STATE] == "mission"
		and real.music_zone ~= nil and not SKIP_ZONES[real.music_zone]
		and real.music_combat == NONE
		and real.music_objective == NONE
end

local function refill_bag()
	bag = {}
	for i = 1, #TRACKS do
		bag[i] = i
	end
	for i = #bag, 2, -1 do
		local j = math.random(i)
		bag[i], bag[j] = bag[j], bag[i]
	end
	if #bag > 1 and bag[#bag] == last then
		bag[1], bag[#bag] = bag[#bag], bag[1]
	end
end

local function start_next_track()
	if #bag == 0 then
		refill_bag()
	end
	current = table.remove(bag)
	last = current
	played = 0
	local track = TRACKS[current]
	mod:info("playing %s (zone %s)", track.name, track.zone)
	if mod:get("show_track_name") then
		mod:echo(mod:localize("now_playing") .. " " .. track.name)
	end
end

local function stop_playlist()
	if current then
		mod:info("game music takes over (combat: %s, objective: %s, game state: %s)",
			tostring(real.music_combat), tostring(real.music_objective), tostring(real[GAME_STATE]))
	end
	current = nil
end

-- Every frame: start, rotate or stop the playlist. The states themselves are set in the
-- _set_state hook below, which the game calls every frame for every group, so they hold.
mod.update = function(dt)
	if not mod:is_enabled() or not playlist_wanted() then
		stop_playlist()
		return
	end
	if not current then
		start_next_track()
		return
	end
	played = played + (dt or 0)
	if played >= TRACKS[current].length then
		start_next_track()
	end
end

mod:hook("WwiseGameSyncManager", "_set_state", function(func, self, group_name, new_state)
	local owned = OWNED[group_name]
	if not owned and group_name ~= GAME_STATE then
		return func(self, group_name, new_state)
	end

	real[group_name] = new_state

	if current and playlist_wanted() then
		if not owned then
			return func(self, group_name, new_state)
		end
		return func(self, group_name, track_state(TRACKS[current], group_name))
	end
	if current then
		-- The game wants its own music this frame: hand back every owned group at once
		-- (some were already overridden earlier this frame), so no mixed state reaches Wwise.
		stop_playlist()
		for owned_name in pairs(OWNED) do
			if real[owned_name] ~= nil and owned_name ~= group_name then
				func(self, owned_name, real[owned_name])
			end
		end
	end
	return func(self, group_name, new_state)
end)

mod:command("mm_tracks", mod:localize("cmd_mm_tracks"), function()
	for i, track in ipairs(TRACKS) do
		local mark = (i == current) and " <" or ""
		mod:echo(string.format("%d. %s (%s, %d s)%s", i, track.name, track.zone, track.length, mark))
	end
end)

-- Make the game re-send its real states on the next frame for every group this mod set
-- (used when the mod is turned off or unloaded, so nothing stays forced).
local function release()
	local manager = Managers and Managers.wwise_game_sync
	local states = manager and manager._wwise_state_group_states
	if current and type(states) == "table" then
		for group_name in pairs(OWNED) do
			states[group_name] = nil
		end
	end
	current = nil
end

mod.on_disabled = function()
	release()
end

mod.on_unload = function()
	release()
end
