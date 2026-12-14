-- Gameplay Medals: the medal list. Order here = order on the team medal panel.
-- id      : key used everywhere in the code and in each player's medal counts.
-- loc     : localization key for the name.
-- kind    : "multi" / "streak" (the two original medal types, drawn with pips / a number) or "medal".
-- level   : sound level, "normal" / "rare" / "super".
-- image   : art key. New medals use "m_<id>"; they show a text placeholder until the art exists.
-- label   : short text for the placeholder box (tier medals); others use the name's initials.
-- family  : tier group. With collapse = true the panel shows only the highest tier earned.
local list = {}

local function add(def)
	def.kind = def.kind or "medal"
	def.level = def.level or "normal"
	def.image = def.image or ("m_" .. def.id)
	list[#list + 1] = def
end

-- Existing 21: multi-kills 2-10, Purgakill (11-19), Cleanser of Heresy (20), kill streaks 10-100.
for n = 2, 11 do
	add({ id = "multi_" .. n, loc = "mk_" .. n, kind = "multi", value = n, image = "multi_" .. n })
end

add({ id = "multi_20", loc = "mk_20", kind = "multi", value = 20, image = "multi_20", level = "super" })

for n = 10, 100, 10 do
	add({ id = "streak_" .. n, loc = "ks_" .. n, kind = "streak", value = n, image = "streak_" .. n, level = n >= 100 and "super" or "normal" })
end

-- New 33.
add({ id = "headhunter", loc = "md_headhunter" })
add({ id = "critical_judgment", loc = "md_critical_judgment" })
add({ id = "one_and_done", loc = "md_one_and_done" })
add({ id = "executioner", loc = "md_executioner" })
add({ id = "longshot", loc = "md_longshot" })
add({ id = "double_tap", loc = "md_double_tap" })
add({ id = "untouchable_25", loc = "md_untouchable_25", label = "25", family = "untouchable" })
add({ id = "untouchable_50", loc = "md_untouchable_50", label = "50", family = "untouchable", level = "rare" })
add({ id = "gunslinger_10", loc = "md_gunslinger_10", label = "10", family = "gunslinger" })
add({ id = "gunslinger_25", loc = "md_gunslinger_25", label = "25", family = "gunslinger" })
add({ id = "back_from_brink", loc = "md_back_from_brink" })
add({ id = "sharpshooter", loc = "md_sharpshooter" })
add({ id = "collateral", loc = "md_collateral" })
add({ id = "dead_eye", loc = "md_dead_eye" })
add({ id = "exterminatus", loc = "md_exterminatus", level = "rare" })
add({ id = "revved_up", loc = "md_revved_up" })
add({ id = "savior", loc = "md_savior" })
add({ id = "guardian_angel", loc = "md_guardian_angel" })
add({ id = "overwatch", loc = "md_overwatch" })
add({ id = "lifeline_1", loc = "md_lifeline_1", label = "1", family = "lifeline", collapse = true })
add({ id = "lifeline_3", loc = "md_lifeline_3", label = "3", family = "lifeline", collapse = true })
add({ id = "lifeline_5", loc = "md_lifeline_5", label = "5", family = "lifeline", collapse = true, level = "rare" })
add({ id = "lifted_up", loc = "md_lifted_up" })
add({ id = "hold_still", loc = "md_hold_still" })
add({ id = "field_assistant", loc = "md_field_assistant" })
add({ id = "first_strike", loc = "md_first_strike" })
add({ id = "beep_booper", loc = "md_beep_booper" })
add({ id = "titan_10k", loc = "md_titan_10k", label = "10k", family = "titan", collapse = true })
add({ id = "titan_20k", loc = "md_titan_20k", label = "20k", family = "titan", collapse = true })
add({ id = "titan_50k", loc = "md_titan_50k", label = "50k", family = "titan", collapse = true })
add({ id = "titan_100k", loc = "md_titan_100k", label = "100k", family = "titan", collapse = true })
add({ id = "titan_250k", loc = "md_titan_250k", label = "250k", family = "titan", collapse = true, level = "rare" })
add({ id = "titan_500k", loc = "md_titan_500k", label = "500k", family = "titan", collapse = true, level = "rare" })
add({ id = "titan_1000k", loc = "md_titan_1000k", label = "1M", family = "titan", collapse = true, level = "super" })
add({ id = "banisher", loc = "md_banisher" })
add({ id = "interdimensional_hero", loc = "md_interdimensional_hero", level = "super" })
add({ id = "monster_hunter_5", loc = "md_monster_hunter_5", label = "5", family = "monster_hunter", collapse = true })
add({ id = "monster_hunter_10", loc = "md_monster_hunter_10", label = "10", family = "monster_hunter", collapse = true, level = "rare" })
add({ id = "return_to_sender", loc = "md_return_to_sender" })
add({ id = "cold_steel", loc = "md_cold_steel", level = "rare" })
add({ id = "blessed", loc = "md_blessed" })
add({ id = "germaphobe", loc = "md_germaphobe", level = "rare" })
add({ id = "shoulder_to_shoulder", loc = "md_shoulder_to_shoulder", level = "rare" })
add({ id = "havoc_forged", loc = "md_havoc_forged", level = "super" })
add({ id = "mvp", loc = "md_mvp", level = "rare" })

return list
