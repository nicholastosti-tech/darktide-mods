-- EZ Explanations entries, one per blessing type (shared by every weapon that has it).
-- Text is written from the game's own code (1.14.3). See the "values" specs: "@" = the full trait id.

local blessings = {}

local function add(t)
	for k, v in pairs(t) do
		assert(not blessings[k], "duplicate entry " .. k)
		blessings[k] = v
	end
end

-- from chunk1.lua
add((function()
local E = {}

local bleed_vals = {
	cap = { "buff", "bleed", "max_stacks_cap" },
	dur = { "buff", "bleed", "duration", fmt = "sec" },
	tick = { "buff", "bleed", "interval", fmt = "sec" },
}
local bleed_melee_nospecial = "Each enemy a melee crit damages gets stacks; special attacks don't count. Max {cap} Bleed per enemy; new stacks refresh it, then {dur} after the last it drops 1 stack every {tick}. Note: the cap counts teammates' and talents' Bleed too."

E.bleed_on_crit = {
	values = bleed_vals,
	text = "Once per enemy per crit shot, however many pellets hit it. Max {cap} Bleed per enemy; new stacks refresh it, then {dur} after the last it drops 1 stack every {tick}. Note: the cap counts teammates' and talents' Bleed too.",
	families = {
		combatknife_p1 = { text = bleed_melee_nospecial },
		dual_shivs_p1 = { text = bleed_melee_nospecial },
		saw_p1 = { text = "Each enemy a melee crit damages gets stacks. Max {cap} Bleed per enemy; new stacks refresh it, then {dur} after the last it drops 1 stack every {tick}. Note: the cap counts teammates' and talents' Bleed too." },
	},
}

E.burned_targets_receive_rending_debuff = {
	values = {
		rend = { "buff", "rending_burn_debuff", "stat_buffs", "rending_multiplier" },
		stacks = { "buff", "rending_burn_debuff", "max_stacks" },
		dur = { "buff", "rending_burn_debuff", "duration", fmt = "sec" },
		total = { compute = function(r) return r.rend * r.stacks end, fmt = "pct" },
	},
	text = "Max {total} per enemy. Each damage tick of your direct flame adds stacks; Burn left behind adds none. New stacks reset the {dur} timer. No effect on Unarmored or Infested. Note: shared with teammates' copies; Rending + Brittleness cap at 100%.",
}

E.burninating_on_crit = {
	values = {
		dur = { "buff", "flamer_assault", "duration", fmt = "sec" },
		tick = { "buff", "flamer_assault", "interval", fmt = "sec" },
	},
	text = "Each enemy a crit shot damages gets stacks. The max counts all Burn on the enemy, teammates' fire too; at it, crits only refresh Burn, above it they do nothing. {dur} after the last new stack, Burn drops 1 stack every {tick}.",
}

E.count_as_dodge_vs_ranged_on_close_kill = {
	text = "Kill must be within 12.5m. Each close kill restarts the timer. While active, dodgeable enemy shots pass through you; undodgeable attacks still hit. Stays on if you swap weapons.",
}

E.dodge_grants_critical_strike_chance = {
	text = "Only a dodge that makes an enemy attack miss counts, not just dodging. Each one restarts the timer; it doesn't stack. The bonus only works while this weapon is out.",
}

E.enemy_melee_attack_speed_debuff_on_block = {
	values = {
		s = { "buff", "combatsword_shield_p1_melee_attack_speed_and_damage_debuff", "stat_buffs", "melee_attack_speed" },
		d = { "buff", "combatsword_shield_p1_melee_attack_speed_and_damage_debuff", "stat_buffs", "melee_damage" },
		cap = { "buff", "combatsword_shield_p1_melee_attack_speed_and_damage_debuff", "max_stacks_cap" },
		dur = { "buff", "combatsword_shield_p1_melee_attack_speed_and_damage_debuff", "duration", fmt = "sec" },
		spd = { compute = function(r) return -r.s * r.cap end, fmt = "pct" },
		dmg = { compute = function(r) return -r.d * r.cap end, fmt = "pct" },
	},
	text = "Only enemy melee attacks you block count; only the attacker is debuffed. Max {spd} slower and {dmg} less damage per enemy; each block resets the {dur} timer. Note: teammates' copies share that cap.",
}

E.faster_charge_on_chained_secondary_attacks = {
	values = {
		c = { "trait", "@_parent", "stat_buffs", "charge_up_time" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return -r.c * r.stacks end, fmt = "pct" },
	},
	text = "+1 stack each time you fire a charged attack, hit or miss. Max {total}. All stacks drop {dur} after your last one.",
	families = {
		lasgun_p2 = {
			values = {
				c = { "trait", "@", "stat_buffs", "charge_up_time" },
				stacks = { compute = function(r) return 5 end },
				dur = { compute = function(r) return 0 end }, -- unused here; base key must resolve
				p = { compute = function(r) return -r.c end, fmt = "pct" },
				total = { compute = function(r) return -r.c * 5 end, fmt = "pct" },
			},
			text = "+{p} per shot fired in an unbroken chain, up to {stacks}, so max {total}. Stopping fire, aiming in or out, reloading or a bayonet attack resets it.",
		},
	},
}

E.hitting_electrocuted_spreads = {
	values = {
		special = { "trait", "@", "special_proc" },
		stun = { "buff", "power_maul_stun", "duration", fmt = "sec" },
	},
	text = "Only your special attack counts; the light and heavy numbers never trigger. The enemy it hits must already be electrocuted; then up to {special} others within 3m are shocked for {stun}. Once per swing.",
}

E.increased_melee_damage_on_multiple_hits = {
	text = "Triggers when one swing hits its 3rd enemy. Doesn't stack; each such swing restarts the timer. Pushes don't count.",
}

E.increased_weakspot_damage_against_bleeding = {
	text = "Melee weakspot hits only, on any bleeding enemy, whoever applied the Bleed. Adds to your other weakspot damage bonuses.",
}

E.increased_weakspot_damage_against_toxin_status = {
	text = "Melee weakspot hits only, on any enemy with Toxin, whoever applied it. Adds to your other weakspot damage bonuses.",
}

E.infinite_melee_cleave_on_weakspot_kill = {
	text = "Damage bonus is always on. The cleave part works on a swing's first 3 kills only, never on Ogryn-sized enemies. Note: a weakspot kill never stops the swing, even on Carapace.",
}

E.power_bonus_after_weapon_special_multiple = {
	text = "Only the blast of your special punch counts; enemies just need to be inside it, not damaged. Doesn't stack; each such blast restarts the timer. Boosts melee and ranged while this weapon is out.",
}

E.slower_heat_buildup_on_perfect_block = {
	text = "Any block counts, not just Perfect Blocks, even one that breaks your guard. Each block restarts the timer; no cooldown. Only slows the heat that builds while powered, not the heat each swing adds.",
}

E.stagger_count_bonus_damage = {
	values = {
		p = { "trait", "@", "stat_buffs", "stagger_count_damage", fmt = "pct" },
		total = { compute = function(r) return r.p * 7 end, fmt = "pct" },
	},
	text = "+{p} for each staggering hit the enemy already took, up to 7, so max {total}. Teammates' staggers count too. Resets when the enemy recovers from stagger.",
}

E.staggered_targets_receive_increased_stagger_debuff = {
	values = {
		imp = { "buff", "increase_impact_received_while_staggered", "stat_buffs", "impact_modifier" },
		cap = { "buff", "increase_impact_received_while_staggered", "max_stacks" },
		dur = { "buff", "increase_impact_received_while_staggered", "duration", fmt = "sec" },
		total = { compute = function(r) return r.imp * r.cap end, fmt = "pct" },
	},
	text = "Hits on a staggered enemy add stacks, including the hit that staggers it. Effect caps at {cap} stacks, so max {total} Stagger. All drop at once {dur} after the last. Note: boosts everyone's Stagger on it; teammates' copies share the stacks.",
}

local rend_vals = {
	rend = { "buff", "rending_debuff", "stat_buffs", "rending_multiplier" },
	cap = { "buff", "rending_debuff", "max_stacks_cap" },
	total = { compute = function(r) return r.rend * r.cap end, fmt = "pct" },
}

E.targets_receive_rending_debuff_on_weapon_special = {
	values = rend_vals,
	text = "Max {total} per enemy. Only melee hits while your special is on count, not push follow-ups. New stacks reset the timer; all drop at once. No effect on Unarmored or Infested. Note: cap shared with teammates' copies; Rending + Brittleness cap at 100%.",
	families = {
		ogryn_rippergun_p1 = {
			text = "Max {total} per enemy. Every bash hit counts: 10-16 stacks per enemy by tier, so one hit does most or all of it. New stacks reset the timer. No effect on Unarmored or Infested. Note: cap shared with teammates' copies; Rending + Brittleness cap at 100%.",
		},
	},
}

E.targets_receive_rending_debuff_on_weapon_special_attacks = {
	values = rend_vals,
	text = "Only hits made while your weapon is powered count; each enemy hit gets stacks. Max {total} per enemy. New stacks reset the timer. No effect on Unarmored or Infested. Note: cap shared with teammates' copies; Rending + Brittleness cap at 100%.",
}

E.toughness_on_crit_kills = {
	text = "Each crit kill with this weapon, melee included, restores it; no cooldown. Toughness regen bonuses don't boost it.",
	families = {
		needlepistol_p1 = {
			text = false,
		},
	},
}

E.toughness_recovery_on_chained_attacks = {
	text = "Each swing that hits restores it, except an attack started from idle (the first of a chain). A miss only skips that swing. Toughness regen bonuses don't boost it.",
}

E.toughness_recovery_on_multiple_hits = {
	values = {
		cd = { "buff", "@", "cooldown_duration", fmt = "sec" },
	},
	text = "Melee only: triggers on each enemy past the 2nd that one swing hits, with a hidden {cd} cooldown between triggers. Your Toughness regen bonuses boost it.",
}

E.uninterruptable_while_charging = {
	text = "Only while charging your secondary attack; it ends as soon as you fire.",
	families = {
		forcestaff_p4 = { text = "Only while charging your secondary attack and during the charged shot itself." },
	},
}

E.warp_charge_power_bonus = {
	values = {
		p = { "trait", "@", "stat_buffs", "power_level_modifier", fmt = "pct" },
		total = { compute = function(r) return r.p * 4 end, fmt = "pct" },
	},
	text = "+{p} per full 20% Peril, so 4 steps, not smooth. The full {total} from 80% Peril up; nothing below 20%. Boosts all your attacks while this weapon is out.",
}

E.weakspot_hit_resets_dodge_count = {
	text = "Damage bonus is always on. Every melee weakspot hit resets your dodge chain to zero, no cooldown, so your next dodges are full distance again.",
}

E.weakspot_projectile_hit_increases_reload_speed = {
	text = "Any weakspot hit you land counts, even with your melee weapon. No cooldown; each one restarts the timer.",
}

E.weapon_special_power_bonus_after_one_shots = {
	text = "Doesn't stack; each qualifying shot restarts the timer. Boosts all your melee, even your melee weapon after a swap.",
}

E.wind_slash_crits = {
	text = "Ready at mission start. Only the wind slash itself crits, not the swing. Every wind slash starts the cooldown, even one that would have crit anyway.",
}

E.windup_increases_power = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "+{p} per stack, max {total}. Stacks start when the heavy is ready, then +1 every 0.25s; that heavy uses them. Note: block, push, weapon swap or a new charge clears them.",
	families = {
		combatsword_p2 = {
			values = {
				p = { "trait", "@_parent", "conditional_stat_buffs", "melee_power_level_modifier", fmt = "pct" },
			},
		},
		ogryn_gauntlet_p1 = {
			values = {
				p = { "trait", "@", "stat_buffs", "power_level_modifier", fmt = "pct" },
				step = { "trait", "@", "duration_per_stack", fmt = "sec" },
				stacks = { compute = function(r) return 5 end },
				total = { compute = function(r) return r.p * 5 end, fmt = "pct" },
			},
			text = "Not a windup here: +{p} per {step} spent aiming, up to {stacks}, so max {total}. Lost when you stop aiming. Each shot restarts the count once 0.8s have passed.",
		},
		shotpistol_shield_p1 = {
			values = {
				mx = { "trait", "weapon_trait_bespoke_shotpistol_shield_p1_increases_power_while_aiming", "lerped_stat_buffs", "power_level_modifier", "max" },
				stacks = { "trait", "weapon_trait_bespoke_shotpistol_shield_p1_increases_power_while_aiming", "num_steps_for_max_stat" },
				step = { "trait", "weapon_trait_bespoke_shotpistol_shield_p1_increases_power_while_aiming", "duration_per_step", fmt = "sec" },
				p = { compute = function(r) return r.mx / r.stacks end, fmt = "pct" },
				total = { compute = function(r) return r.mx end, fmt = "pct" },
			},
			text = "Not a windup here: +{p} per {step} with the shield raised, up to {stacks}, so max {total}. Your next shot uses it, then it restarts from 0. Lowering the shield clears it.",
		},
	},
}

return E

end)())

-- from chunk2.lua
add((function()
local E = {}

E.chained_hits_increases_melee_cleave = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "max_hit_mass_attack_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per swing that hits an enemy; each stack helps your next swing. A miss or {dur} without a hit resets it. Note: pushes and blocks don't break it.",
}

E.chained_hits_increases_power = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per swing that hits an enemy, from your 1st swing; each stack helps your next swing. A miss or {dur} without a hit resets it. Note: pushes and blocks don't break it.",
}

E.chained_melee_hits_increases_power = {
	values = {
		p = { "buff", "@_child", "conditional_stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Every tier really gives +{p} melee Strength per stack (the % shown only matches at Tier 4), max {total}. +1 stack per melee swing that hits; each one refreshes the timer, then stacks drop one at a time every {dur}.",
}

E.chained_weakspot_hits_increase_finesse_and_reduce_overheat = {
	values = {
		f = { "trait", "@_parent", "stat_buffs", "finesse_modifier_bonus", fmt = "pct" },
		h = { "trait", "@_parent", "stat_buffs", "overheat_amount" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		fin = { compute = function(r) return r.f * r.stacks end, fmt = "pct" },
		heat = { compute = function(r) return 1 - r.h ^ r.stacks end, fmt = "pct" },
	},
	text = "Max {fin} Finesse and {heat} less heat (heat cuts multiply, not add). +1 stack per swing whose first enemy hit is a Weakspot; other hits don't reset it. All stacks drop {dur} after your last such hit.",
}

E.crit_chance_based_on_ammo_left = {
	text = "Peaks on your last round. Drops to 0 while reloading and when the magazine is empty. Counts for all attacks with this weapon, melee included.",
}

E.crit_chance_on_hitting_multiple_with_one_shot = {
	values = {
		p = { "trait", "@_parent", "conditional_stat_buffs", "ranged_critical_strike_chance", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per enemy hit, but only by shots that hit 2+ enemies. No timer: stacks stay until you fire again, then reset.",
}

E.crit_chance_on_reload = {
	values = {
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "Triggers when the reload loads the shells, not when you start it; canceling earlier gives nothing. Each reload refreshes the {dur} timer; no stacking. Only works while this weapon is out.",
}

E.crit_weakspot_finesse = {
	text = "Only hits that are both a Crit and a Weakspot. Adds to other Crit and Weakspot damage bonuses rather than multiplying them. Always on while this weapon is out, melee hits included.",
}

E.double_shot_on_crit = {
	text = "Only the quick (uncharged) shot can double; the charged attack can't. The extra projectile is also a Crit and fires 0.1s after the first.",
	families = {
		forcestaff_p4 = {
			text = "Works on both the quick and the charged shot. The extra projectile is also a Crit and fires 0.1s after the first.",
		},
	},
}

E.elite_kills_grants_stackable_melee_power = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Specialist kills count too. Max {total}. Each such kill refreshes the {dur} timer; when it runs out, stacks drop one at a time, {dur} apart.",
}

E.enhanced_arc_jumps_angle = {
	text = "Works on both hip-fire and braced shots, only while this weapon is out. The angle and range bonuses apply to each jump's target search.",
	families = {
		powermaul_p3 = {
			text = "Arcs only fire on attacks while the weapon special is active, so this does nothing otherwise. The angle and range bonuses apply to each jump's target search.",
		},
	},
}

E.hipfire_while_sprinting = {
	text = "The spread cut is always on, not just while sprinting. The damage bonus needs you sprinting and fades with distance: full up to 12.5m, none past 30m.",
	families = {
		shotgun_p3 = {
			text = "This weapon's shots aren't set up for sprint-firing, so firing still ends your sprint and the sprint damage bonus can't apply. Only the spread cut works, and it's always on.",
		},
		shotgun_p4 = {
			text = "This weapon's shots aren't set up for sprint-firing, so firing still ends your sprint and the sprint damage bonus can't apply. Only the spread cut works, and it's always on.",
		},
		ogryn_thumper_p1 = {
			text = "The spread cut is always on. The sprint damage bonus is full up to 12.5m, none past 30m. One of the 3 marks can't fire while sprinting, so there only the spread cut works.",
		},
	},
}

E.increase_power_on_weapon_special_hit = {
	values = {
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
	},
	text = "Only hits from the special attack trigger it; the boost then helps all your melee attacks. No stacking: each special hit refreshes the {dur} timer.",
}

E.increased_attack_cleave_on_multiple_hits = {
	values = {
		n = { "buff", "@", "buff_data", "required_num_hits" },
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "Triggers when one swing hits {n}+ enemies. Each such swing refreshes the {dur} timer; no stacking.",
}

E.increased_max_jumps = {
	text = "Currently has no effect: the game's chain-lightning code ignores jump bonuses on staffs, so the charged attack keeps its normal jumps.",
}

E.melee_power_bonus_on_shield_attack = {
	values = {
		p = { "trait", "@", "conditional_stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		m = { "buff", "@", "special_melee_attack_power_multiplier" },
		dbl = { compute = function(r) return r.p * (1 + r.m) end, fmt = "pct" },
	},
	text = "Shield attacks are the shield-bash swings, not blade swings; the bonus lasts only during that swing. While your weapon special's buff is active, it becomes {dbl}.",
}

E.movement_speed_on_activated_hit = {
	values = {
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "Only melee hits made while revved count. Each one refreshes the {dur} timer; no stacking. The speed only applies while this weapon is out.",
}

E.movement_speed_on_activation = {
	values = {
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "Triggers when you start revving. Revving again refreshes the {dur} timer; no stacking. The speed only applies while this weapon is out.",
}

E.recoil_reduction_and_suppression_increase_on_close_kills = {
	values = {
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "Only ranged kills within 12.5m count; melee kills don't. Each one refreshes the {dur} timer; no stacking. Bonuses only apply while this weapon is out.",
}

E.rend_armor_on_aoe_charge = {
	values = {
		p = { "buff", "rending_debuff", "stat_buffs", "rending_multiplier", fmt = "pct" },
		cap = { "buff", "rending_debuff", "max_stacks" },
		dur = { "buff", "rending_debuff", "duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.cap end, fmt = "pct" },
	},
	text = "Partial charges give fewer stacks (rounded). Max {cap} stacks ({total}) per enemy; new stacks reset the {dur} timer. Note: shared with other Brittleness sources; Rending + Brittleness cap at 100%.",
}

E.rending_on_multiple_hits = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_rending_multiplier", fmt = "pct" },
		n = { "trait", "@_parent", "buff_data", "required_num_hits" },
		stacks = { "buff", "@_child", "max_stacks" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per swing that hits {n}+ enemies, never more per swing. Each such swing refreshes the timer; when it runs out, all stacks drop at once.",
}

E.stacking_power_bonus_on_staggering_enemies = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "power_level_modifier", fmt = "pct" },
		stacks = { "trait", "@_parent", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per hit that staggers an enemy. Each one refreshes the timer; all stacks drop {dur} after your last staggering hit.",
}

E.targets_receive_increased_damage_debuff_on_weapon_special = {
	values = {
		p = { "buff", "increase_damage_taken", "stat_buffs", "damage_taken_modifier", fmt = "pct" },
		cap = { "buff", "increase_damage_taken", "max_stacks" },
		dur = { "buff", "increase_damage_taken", "duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.cap end, fmt = "pct" },
	},
	text = "Max {total} per enemy; every enemy the special attack hits gets stacks. New stacks (or hits at max) reset the {dur} timer. Note: boosts all damage the enemy takes, teammates' too.",
}

E.targets_receive_rending_debuff_on_charged_shots = {
	values = {
		t1 = { "trait", "@", "target_buff_data", "threshold_num_stacks_on_proc", 1, "threshold", fmt = "pct" },
		t2 = { "trait", "@", "target_buff_data", "threshold_num_stacks_on_proc", 2, "threshold", fmt = "pct" },
		p = { "buff", "rending_debuff", "stat_buffs", "rending_multiplier", fmt = "pct" },
		cap = { "buff", "rending_debuff", "max_stacks" },
		total = { compute = function(r) return r.p * r.cap end, fmt = "pct" },
	},
	text = "Fewest stacks at up to {t1} charge, ramping to the most at {t2}+. Max {cap} stacks ({total}) per enemy. Note: shares stacks with other Brittleness sources; Rending + Brittleness cap at 100%.",
}

E.toughness_on_elite_kills = {
	text = "Only Elite kills; Specialists, Monsters and Captains don't count. It's a % of your max Toughness and isn't raised by Toughness regen bonuses.",
}

E.toughness_on_hit_based_on_charge_time = {
	values = {
		p = { "trait", "@", "toughness_fixed_percentage", fmt = "pct" },
		max = { compute = function(r) return r.p * 3 end, fmt = "pct" },
	},
	text = "Needs a charged heavy: x1 once it's ready, +1 per 0.25s held, max x3 ({max}). Only the first enemy hit of the swing gives it; not raised by Toughness regen bonuses.",
	families = {
		ogryn_pickaxe_2h_p1 = {
			text = "Needs a charged heavy: x1 once it's ready, +1 per 0.2s held, max x3 ({max}). Only the first enemy hit of the swing gives it; not raised by Toughness regen bonuses.",
		},
	},
}

E.toughness_regen_on_weapon_special_elites = {
	text = "Each such hit also removes the usual delay before regen starts and refreshes the timer. Like normal regen, it pauses while enemies are engaging you in melee.",
}

E.warp_burninating_on_crit = {
	values = {
		max = { "trait", "@", "target_buff_data", "max_stacks" },
	},
	text = "Only crits that deal damage. Burn damage grows with stacks. Won't push an enemy past {max} Soulblaze stacks. Note: that cap counts stacks from any source, talents and teammates included.",
}

return E

end)())

-- from chunk3.lua
add((function()
local E = {}

E.attack_speed_on_perfect_block = {
	values = {
		dur = { "trait", "@", "active_duration", fmt = "sec" },
	},
	text = "Works on any block, not just perfect blocks, even one that breaks your guard. Each block restarts the {dur} timer. Only while this weapon is out.",
}

E.bleed_on_activated_hit = {
	values = {
		cap = { "buff", "bleed", "max_stacks" },
	},
	text = "Every damaging revved hit counts, including each sawing tick while stuck in an enemy and every enemy cleaved. Note: Bleed caps at {cap} stacks per enemy, shared with teammates' Bleed.",
}

E.bleed_on_ranged = {
	values = {
		cap = { "buff", "bleed", "max_stacks" },
	},
	text = "Only the shot's direct hits count, on every enemy it hits; any explosion it sets off doesn't. Note: Bleed caps at {cap} stacks per enemy, shared with teammates' Bleed.",
}

E.can_block_ranged = {
	text = "Blocks gunfire only while your block is up with this weapon. The block cost cut works on every block, melee included, while this weapon is out.",
}

E.close_explosion_applies_bleed = {
	values = {
		cap = { "buff", "bleed", "max_stacks" },
	},
	text = "Only enemies in the blast's close zone (about 2-3m, set by the blast size stat) get Bleed; the outer blast doesn't. Note: Bleed caps at {cap} stacks per enemy, shared with teammates' Bleed.",
}

E.consecutive_hits_increases_ranged_power = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "ranged_power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. Only repeat hits on the same enemy count; your 1st hit on it gives nothing. Hitting any other enemy, even one pierced by the same shot, resets to 0. All stacks drop {dur} after your last hit.",
}

E.consecutive_hits_increases_stagger = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_impact_modifier", fmt = "pct" },
		m = { "trait", "@_parent", "stat_buffs", "stagger_duration_multiplier" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		imp = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
		sdt = { compute = function(r) return r.m ^ r.stacks - 1 end, fmt = "pct" },
	},
	text = "Max {imp} Impact and {sdt} Stagger time. Stacks start from about your 2nd hit; pushes build stacks but get no Impact. Only an attack's first enemy counts. All stacks drop {dur} after your last hit.",
}

E.consecutive_melee_hits_same_target_increases_melee_power = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per repeat hit on the same enemy (the 1st hit gives none); pushes count. Hitting any other enemy, even by cleave, resets it. All stacks drop {dur} after your last hit.",
}

E.count_as_dodge_vs_ranged_on_weakspot = {
	values = {
		dur = { "trait", "@", "active_duration", fmt = "sec" },
	},
	text = "Each weakspot hit, melee bashes included, restarts the {dur} timer. While active, dodgeable enemy gunfire passes through you. Only while this weapon is out.",
}

E.crit_chance_scaled_on_heat = {
	values = {
		cc = { "trait", "@", "stat_buffs", "critical_strike_chance", fmt = "pct" },
		cd = { "trait", "@", "stat_buffs", "ranged_critical_strike_damage", fmt = "pct" },
		cct = { compute = function(r) return r.cc * 5 end, fmt = "pct" },
		cdt = { compute = function(r) return r.cd * 5 end, fmt = "pct" },
	},
	text = "Heat above 10% is split into 5 steps (1st at 19% heat, last at 91%); each adds {cc} Crit Chance and {cd} Crit Damage, so max {cct} and {cdt}. Venting or reloading drops it to 0.",
}

E.first_shot_ammo_cost_reduction = {
	values = {
		cd = { "trait", "@", "cooldown_duration", fmt = "sec" },
	},
	text = "Not a cooldown: ready after {cd} without firing, and at mission start. Every shot restarts the wait. Cost is cut to a third, rounded: 3 ammo becomes 1, but 2 also becomes 1 (only 50% saved).",
}

E.followup_shots_ranged_damage = {
	text = "Only your 2nd, 3rd and 4th shots in a string get it; the 1st and 5th+ don't. Stop firing briefly and the count restarts.",
	families = {
		shotgun_p3 = { text = "Only your 2nd, 3rd and 4th shots fired back to back get it; the 1st and 5th+ don't. A break in the firing chain restarts the count." },
		shotgun_p4 = { text = "Only your 2nd, 3rd and 4th shots fired back to back get it; the 1st and 5th+ don't. A break in the firing chain restarts the count." },
	},
}

E.guaranteed_melee_crit_after_crit_weakspot_kill = {
	values = {
		dur = { "buff", "@_effect_percentage", "duration", fmt = "sec" },
	},
	text = "Only melee crits that kill on a weakspot count; several in one swing add up. It lasts {dur} and your next swing uses it up, hit or miss.",
}

E.hit_mass_reduction_in_special_smoke = {
	values = {
		m = { "buff", "stackable_hit_mass_reduction_debuff", "stat_buffs", "hit_mass_multiplier" },
		mx = { "buff", "stackable_hit_mass_reduction_debuff", "max_stacks" },
		tot = { compute = function(r) return 1 - r.m ^ r.mx end, fmt = "pct" },
	},
	text = "An enemy gets stacks each time it enters your smoke, your smoke grenades included, even with the maul put away. Stacks multiply, so max stacks cut Hit Mass by {tot}. New stacks reset the timer.",
}

E.increase_damage_on_close_kill = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "damage", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total} at {stacks} stacks. Close means within 12.5m of you. Each such kill, even at max, restarts the {dur} timer; when it runs out all stacks drop at once. Only while this weapon is out.",
}

E.increased_crit_chance_on_staggered_weapon_special_hit = {
	values = {
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
	},
	text = "A special hit that staggers the enemy itself counts too. Doesn't stack; each such hit restarts the {dur} timer. Only while this weapon is out.",
}

E.increased_weakspot_damage_on_push = {
	values = {
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "The push must hit at least one enemy; the follow-up push attack doesn't trigger it. Each push that hits restarts the {dur} timer. Only while this weapon is out.",
}

E.negate_stagger_reduction_on_weakspot = {
	values = {
		ri = { "buff", "@", "conditional_stat_buffs", "ranged_impact_modifier", fmt = "pct" },
	},
	text = "Cuts how much of a weakspot hit's Stagger the enemy shrugs off. The {ri} ranged Impact works on every shot, weakspot or not. Only while this weapon is out; no effect on a Beast of Nurgle's weakspot.",
	families = {
		powermaul_p1 = { text = "Cuts how much of a weakspot hit's Stagger the enemy shrugs off. The {ri} ranged Impact part does nothing here: it only affects gunfire. Only while this weapon is out; no effect on a Beast of Nurgle's weakspot." },
		powermaul_p2 = { text = "Cuts how much of a weakspot hit's Stagger the enemy shrugs off. The {ri} ranged Impact part does nothing here: it only affects gunfire. Only while this weapon is out; no effect on a Beast of Nurgle's weakspot." },
	},
}

E.pass_past_armor_on_weapon_special = {
	text = "Only while the special is on. Then every enemy counts as a quarter of its Hit Mass, not just armored ones, and armor never stops your swing.",
	families = {
		ogryn_thumper_p1 = { text = "Not tied to the special: works on every melee attack while this weapon is out. Enemies count as a quarter of their Hit Mass, and armor never stops your swing." },
		ogryn_thumper_p2 = { text = "Not tied to the special: works on every melee attack while this weapon is out. Enemies count as a quarter of their Hit Mass, and armor never stops your swing." },
		ogryn_thumper_p3 = { text = "Not tied to the special: works on every melee attack while this weapon is out. Enemies count as a quarter of their Hit Mass, and armor never stops your swing." },
	},
}

local COMBO_FIRE_TEXT = "Counts shots chained back to back, not ammo: your 1st shot gives none, each chained shot after it adds 1. Stopping between shots resets it. Only while this weapon is out."

E.power_bonus_on_continuous_fire = {
	text = "Counts shots in your current string: a short pause in firing resets it, and it is 0 while reloading. Step size is 10% of your full magazine, rounded down (min 1 shot). Only while this weapon is out.",
	families = {
		ogryn_rippergun_p1 = { text = "Steps are 8% of your full magazine, not 10%, rounded down (min 1 shot). Counts shots in your current string: a short pause in firing resets it, and it is 0 while reloading." },
		forcestaff_p2 = { text = "The staff has no magazine, so each flame shot is a step and it maxes almost at once. A short pause in firing resets it. Only while this weapon is out." },
		crossbow_p1 = { text = COMBO_FIRE_TEXT },
		ogryn_gauntlet_p1 = { text = COMBO_FIRE_TEXT },
		ogryn_thumper_p1 = { text = COMBO_FIRE_TEXT },
		ogryn_thumper_p2 = { text = COMBO_FIRE_TEXT },
		ogryn_thumper_p3 = { text = COMBO_FIRE_TEXT },
		plasmagun_p1 = { text = COMBO_FIRE_TEXT },
	},
}

E.power_bonus_on_first_attack = {
	values = {
		d = { "trait", "@", "no_power_duration", fmt = "sec" },
	},
	text = "Not a cooldown: ready after {d} without landing a melee hit with this weapon, and at mission start. Note: misses and pushes don't reset the wait.",
}

E.power_bonus_on_first_shot = {
	text = "Only the 1st shot after a short pause in firing gets it; later shots in the string don't. Only while this weapon is out.",
}

E.power_bonus_scaled_on_heat = {
	values = {
		p = { "trait", "@", "stat_buffs", "power_level_modifier", fmt = "pct" },
	},
	text = "+{p} per step: heat above 10% is split into 5 steps, so the 1st step comes at 19% heat and the max at 91%. Only while this weapon is out.",
	families = {
		plasmagun_p1 = { text = "+{p} per step: heat above 10% is split into 5 steps, so the 1st step comes at 19% heat and the max at 91%. Venting or reloading drops it to 0." },
	},
}

E.refund_charge_on_weapon_special_weakspot_kill = {
	values = {
		cd = { "trait", "@", "cooldown_duration", fmt = "sec" },
	},
	text = "The kill must be a weakspot hit with the special on. +1 charge, never above max. The {cd} cooldown starts when it triggers, even if your charges were already full.",
}

E.reload_speed_on_slide = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "reload_speed", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. Close means within 12.5m of you. Each such kill, even at max, restarts the {dur} timer; when it runs out all stacks drop at once. Only while this weapon is out.",
	families = {
		needlepistol_p1 = { text = "Max {total}. Close means within 12.5m of you. Enemies you hit that die to toxin within 12.5m count too. Each kill restarts the {dur} timer; when it runs out all stacks drop at once." },
	},
}

E.stacking_rending_on_weakspot = {
	values = {
		r = { "buff", "rending_debuff", "stat_buffs", "rending_multiplier" },
		mx = { "buff", "rending_debuff", "max_stacks" },
		tot = { compute = function(r) return r.r * r.mx end, fmt = "pct" },
	},
	text = "Max {tot} Brittleness per enemy. Each weakspot hit restarts the timer for all stacks. Note: the cap is shared with every other source of this Brittleness, including teammates' talents and blessings.",
}

E.suppression_negation_on_weakspot = {
	values = {
		dur = { "trait", "@", "active_duration", fmt = "sec" },
	},
	text = "Each weakspot hit, melee bashes included, also clears suppression you already have and restarts the {dur} timer. Only while this weapon is out.",
}

E.vent_warp_charge_on_multiple_hits = {
	values = {
		n = { "buff", "@", "buff_data", "required_num_hits" },
	},
	text = "Vents again for every enemy you hit in one swing from enemy #{n} on, so bigger crowds vent more (hits in the same instant count once). Pushes don't count.",
}

return E

end)())

-- from chunk4.lua
add((function()
local E = {}

E.ammo_from_reserve_on_crit = {
	text = "Triggers on any shot that rolls a Crit, even one that misses. It only fills empty clip space and needs reserve ammo, so it does nothing with a full clip.",
}

E.arc_has_killing_blow_chance = {
	text = "Rolls on each enemy the arc lightning jumps to, not on the maul hit itself; arcs only come from powered attacks. Never works on Ogryns, monsters or captains.",
}

E.block_grants_power_bonus = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
	},
	text = "Max {total}. Your first block gives 1 stack, then +1 per full point of stamina your blocks cost in total. Each swing, hit or miss, uses 1 stack. All stacks drop {dur} after your last block or swing.",
}

E.block_has_chance_to_stun = {
	values = {
		dur = { "buff", "@", "child_duration", fmt = "sec" },
	},
	text = "Only blocks of melee attacks count. Any such block starts a {dur} window with the power bonus; only a perfect block outside that window stuns. Blocks during it don't refresh it.",
}

E.burned_melee_targets_receive_rending_debuff = {
	values = {
		max = { "buff", "rending_burn_debuff", "max_stacks" },
		r = { "buff", "rending_burn_debuff", "stat_buffs", "rending_multiplier" },
		total = { compute = function(r) return r.max * r.r end, fmt = "pct" },
	},
	text = "Max {total} per enemy. Only melee hits on a burning enemy count; fire from any source works. Each hit resets the timer. No effect on Unarmored or Infested. Note: shared with teammates' copies of this blessing; Rending + Brittleness cap at 100%.",
}

E.chained_weakspot_hits_increases_crit_chance = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "critical_strike_chance", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per shot that hits a weakspot; stacks help your next shots. Any shot without a weakspot hit, misses included, clears them all. No timer.",
}

E.cleave_on_crit = {
	text = "The Stagger bonus is always on, not just on Crits. On a Crit, bullets and pellets pass through any number of enemies, but Carapace still stops them.",
}

E.consecutive_hits_increases_close_damage = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "damage_near", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
	},
	text = "Max {total}. Only the first enemy each shot hits counts. The first hit of a chain gives no stack, then +1 per hit. Misses don't break it; {dur} without a hit drops all. Full bonus within 12.5m, none past 30m.",
}

E.damage_bonus_vs_electrocuted = {
	text = "Works on any electrocuted enemy, whatever shocked it: your weapon, teammates, Arc weapons or shock mines.",
}

E.explosion_on_overheat_lockout = {
	values = {
		r = { "trait", "@", "proc_data", "explosion_template", "radius", fmt = "num" },
	},
	text = "Blast radius {r}m around you. The heat drop shortens the lockout but doesn't end it.",
	families = {
		powersword_2h_p1 = {
			text = "Blast radius {r}m around you. The heat drop shortens the lockout but doesn't end it. Note: never fires if this weapon also has the blessing that keeps the special on at full heat.",
		},
	},
}

E.extended_activation_duration_on_chained_attacks = {
	values = {
		n = { "trait", "@", "buff_data", "extra_hits_max" },
		s = { "trait", "@", "stat_buffs", "melee_impact_modifier", fmt = "pct" },
		total = { compute = function(r) return r.s * r.n end, fmt = "pct" },
	},
	text = "Bonus is per step: +1 step per swing in an unbroken attack chain, from your 1st swing, max {n}, so up to {total} Stagger. Only while the special is active. Stopping the chain, blocking or pushing resets it.",
}

E.grenades_stick_to_monsters = {
	text = "Your grenades stick only to Ogryns and monsters, not other enemies; the fuse is unchanged. The damage bonus covers all this weapon's damage to them, stuck or not.",
}

E.guaranteed_melee_crit_on_activated_kill = {
	values = {
		dur = { "buff", "@_effect", "duration", fmt = "sec" },
	},
	text = "The listed % is wrong: every tier gives a guaranteed Crit on your next melee attack within {dur}. Only kills by attacks with the special active count.",
	families = {
		chainaxe_p1 = {
			values = {
				per = { "buff", "@_effect", "stat_buffs", "melee_critical_strike_chance" },
				maxs = { "buff", "@_effect", "max_stacks" },
				cap = { compute = function(r) return r.per * r.maxs end, fmt = "pct" },
			},
			text = "Used up when your next swing starts, hit or miss, or after {dur}. Several kills add up, max {cap}, but don't reset the timer. Only kills by attacks with the special active count.",
		},
		powersword_p3 = {
			values = {
				dur = { "buff", "@_effect_percentage_capped", "duration", fmt = "sec" },
				per = { "buff", "@_effect_percentage_capped", "stat_buffs", "melee_critical_strike_chance" },
				maxs = { "buff", "@_effect_percentage_capped", "max_stacks" },
				cap = { compute = function(r) return r.per * r.maxs end, fmt = "pct" },
			},
			text = "Used up when your next swing starts, hit or miss, or after {dur}. Several kills add up, max {cap}, but don't reset the timer. Only kills by attacks with the special active count.",
		},
	},
}

E.increase_power_on_close_kill = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
		dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
	},
	text = "Max {total}. Close = ranged kill within 12.5m. Each kill adds a stack, so one shot that kills several adds several. {dur} without a close kill drops all stacks.",
}

E.increased_zoom = {
	values = {
		p = { "trait", "@", "stat_buffs", "fov_multiplier", fmt = "pct" },
	},
	text = "Your view narrows to {p} of normal while aiming, so targets look bigger. The same at every tier. Note: multiplies with other zoom effects.",
}

E.lower_overheat_gives_faster_charge = {
	values = {
		p = { "trait", "@", "stat_buffs", "charge_up_time" },
		per = { compute = function(r) return -r.p end, fmt = "pct" },
		total = { compute = function(r) return -r.p * 5 end, fmt = "pct" },
	},
	text = "Max {total}, only below about 19% heat. Loses {per} per ~18% more heat, nothing above about 91%. Heat is checked live. Off while venting or reloading.",
}

E.movement_speed_on_continous_fire = {
	values = {
		v = { "trait", "@", "stat_buffs", "alternate_fire_movement_speed_reduction_modifier" },
		total = { compute = function(r) return 1 - r.v ^ 5 end, fmt = "pct" },
	},
	text = "Stacks multiply, so 5 stacks remove {total} of the slowdown, not 5x. Stacks count shots in one burst; stopping fire or reloading resets them.",
}

E.negate_stagger_reduction_with_primary_on_burning = {
	text = "Primary means the hip-fire burst, not the aimed stream. During it, the Stagger bonus works on all enemies; the resistance cut needs a burning enemy, set on fire by anyone.",
}

E.power_bonus_on_hitting_single_enemy_with_all = {
	text = "Every pellet of one shot must hit the same enemy, so it works best up close or on big targets. Each such shot restarts the timer. Works only while this weapon is out.",
}

E.power_scales_with_clip_percentage = {
	values = {
		p = { "trait", "@", "stat_buffs", "power_level_modifier", fmt = "pct" },
		total = { compute = function(r) return r.p * 5 end, fmt = "pct" },
	},
	text = "Max {total}, only at 10% clip or less. +{p} steps start at 82%, 64%, 46%, 28% and 10% clip left; a full clip gives nothing. Applies to all this weapon's attacks.",
}

E.reduced_overheat_on_continuous_fire = {
	values = {
		v = { "trait", "@", "stat_buffs", "overheat_amount" },
		total = { compute = function(r) return 1 - r.v ^ 5 end, fmt = "pct" },
	},
	text = "Stacks multiply, so max is {total} less heat, not 5x. +1 stack per shot fired in a chain, charged or not. A pause over 0.5s, venting or reloading resets it.",
}

E.rending_on_crit = {
	text = "Works on every Crit with this weapon. No effect on Unarmored or Infested. Note: adds to your other Rending and the enemy's Brittleness; the total caps at 100%.",
}

E.stacking_rending_on_one_hit_kill = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_finesse_modifier_bonus", fmt = "pct" },
		stacks = { "trait", "@_parent", "max_stacks" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
	},
	text = "Max {total}. One-shot = enemy at 80%+ health and your hit does at least its max health. Stacks drop 1 every {dur}. Note: several one-shots in one swing give several stacks.",
}

E.stagger_bonus_damage = {
	text = "The enemy must already be staggered when your hit lands; the hit that staggers it gets no bonus. Stagger from anyone counts. Works on all this weapon's attacks.",
}

E.suppression_on_close_kill = {
	values = {
		r = { "trait", "@", "suppression_settings", "distance", fmt = "num" },
		cd = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "The listed range is misleading: every tier suppresses enemies within {r}m of you; higher tiers only suppress harder. The kill must be within 12.5m. At most once per {cd}.",
}

E.toughness_on_continuous_fire = {
	values = {
		p = { "trait", "@", "toughness_fixed_percentage", fmt = "pct" },
		max = { compute = function(r) return r.p * 5 end, fmt = "pct" },
	},
	text = "Each new step restores {p} x its number: {p}, 2x, 3x, up to {max} per step from step 5 on, while you keep firing. Stopping or reloading starts over. Note: Toughness regen bonuses don't boost it.",
	families = {
		ogryn_heavystubber_p2 = {
			text = "Steps come every 5% of the clip here, not 10%. Each new step restores {p} x its number, up to {max} per step from step 5 on. Stopping or reloading starts over. Note: Toughness regen bonuses don't boost it.",
		},
		ogryn_rippergun_p1 = {
			text = "Steps come every 8% of the clip here, not 10%. Each new step restores {p} x its number, up to {max} per step from step 5 on. Stopping or reloading starts over. Note: Toughness regen bonuses don't boost it.",
		},
		ogryn_thumper_p1 = {
			text = "Here steps count shots fired in an unbroken chain, not ammo; any pause or reload resets it. Each new step restores {p} x its number, up to {max}. Note: Toughness regen bonuses don't boost it.",
		},
		ogryn_thumper_p3 = {
			text = "Here steps count shots fired in an unbroken chain, not ammo; any pause or reload resets it. Each new step restores {p} x its number, up to {max}. Note: Toughness regen bonuses don't boost it.",
		},
	},
}

E.trade_overheat_lockout_for_damage = {
	values = {
		i = { "trait", "@", "interval", fmt = "sec" },
	},
	text = "At full heat the special stays on instead of locking out, but you take damage every {i}, growing up to 3x the longer it runs. Turning it off then locks out as usual. Note: stops this weapon's lockout blast blessing from firing.",
}

E.vents_warpcharge_on_weakspot_hits = {
	text = "Vents a flat share of max Peril, not of current Peril. Several weakspot hits in the same instant vent only once. Melee weakspot hits with the staff count too.",
}

return E

end)())

-- from chunk5.lua
add((function()
-- chunk5: blessing explanations (game code 1.14.3)
local E = {}

E.allow_flanking_and_increased_damage_when_flanking = {
	values = {},
	text = "Ranged only, while this weapon is wielded. Flanking = shooting an enemy anywhere in its rear half, not only dead behind. Note: adds to flanking bonuses from talents.",
	families = {
		-- no buff template exists for this family in 1.14.3; hide rather than guess
		needlepistol_p1 = { text = false },
	},
}

E.bleed_on_non_weakspot_hit = {
	values = {
		cap = { "buff", "bleed", "max_stacks", fmt = "num" },
	},
	text = "Melee hits that deal damage only; pushes don't count. Bleed caps at {cap} stacks per enemy, shared with every bleed source; more stacks = harder ticks.",
}

E.chained_weakspot_hits_increases_power = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks", fmt = "num" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per enemy you hit on a weakspot in melee. A swing whose first hit isn't a weakspot clears all stacks, as does {dur} without a new stack. Note: misses and pushes don't break it.",
	families = {
		galvanic_rifle_p1 = {
			text = "Max {total}. +1 stack per shot that hits a weakspot, one per shot even if it hits several. Other shots don't reset it; all stacks drop {dur} after your last weakspot shot.",
			values = {
				p = { "trait", "@_parent", "stat_buffs", "ranged_power_level_modifier", fmt = "pct" },
				stacks = { "trait", "@_parent", "max_stacks", fmt = "num" },
				dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
			},
		},
		shotpistol_shield_p1 = {
			text = "Max {total}. +1 stack per shot that hits a weakspot, one per shot even if it hits several. Other shots don't reset it; all stacks drop {dur} after your last weakspot shot.",
			values = {
				p = { "trait", "@_parent", "stat_buffs", "ranged_power_level_modifier", fmt = "pct" },
				stacks = { "trait", "@_parent", "max_stacks", fmt = "num" },
				dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
			},
		},
		stubrevolver_p1 = {
			text = "Max {total}. +1 stack per shot that hits a weakspot, one per shot even if it hits several. Other shots don't reset it; all stacks drop {dur} after your last weakspot shot.",
			values = {
				p = { "trait", "@_parent", "stat_buffs", "ranged_power_level_modifier", fmt = "pct" },
				stacks = { "trait", "@_parent", "max_stacks", fmt = "num" },
				dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
			},
		},
	},
}

E.chance_to_explode_elites_on_kill = {
	values = {},
	text = "Elite and Specialist kills with this weapon only; the enemy must be on fire (from anyone) or killed by fire damage. Rolled on every such kill, no cooldown.",
	families = {
		forcestaff_p2 = {
			text = "Elite and Specialist kills with this staff only; the enemy must have Soulblaze on it (from anyone) or be killed by fire damage. Rolled on every such kill, no cooldown.",
		},
		meltagun_p1 = {
			text = "Elite and Specialist kills with this weapon only. Any melta shot kill qualifies; the enemy doesn't need to be burning. Rolled on every such kill, no cooldown.",
		},
	},
}

E.close_explosion = {
	values = {},
	text = "Bolts normally need some distance before exploding; this lets them explode point-blank while wielded. Note: the radius bonus can also grow your other explosions, such as grenades.",
}

E.crit_chance_bonus_on_melee_kills = {
	values = {},
	text = "Melee kills with any weapon count, so swapping works. Each kill restarts the timer; it doesn't stack.",
	families = {
		ogryn_gauntlet_p1 = {
			text = "Only melee kills with this weapon count. Each kill restarts the timer; no stacking. The crit bonus covers its shots and melee while wielded.",
		},
	},
}

E.crit_chance_on_push = {
	values = {},
	text = "Needs a push that hits at least one enemy; push attacks don't count. Each push restarts the timer; no stacking.",
}

E.elite_kills_grants_stackable_power = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks", fmt = "num" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. Elites and Specialists only; any kill of one while this weapon is out counts, even from bleed or burn. Each kill resets the {dur} timer, then stacks drop 1 every {dur}.",
}

E.explosion_radius_bonus_on_continuous_fire = {
	values = {
		r = { "trait", "@", "stat_buffs", "explosion_radius_modifier", fmt = "pct" },
		total = { compute = function(r) return r.r * 5 end, fmt = "pct" },
	},
	text = "+{r} per chained shot, max {total}. Shots fired back to back build it and aiming keeps it; a short pause, a reload or a bash resets it.",
}

E.followup_shots_ranged_weakspot_damage = {
	values = {},
	text = "Only the first 3 shots of each string get it, the 1st shot included. Stop firing briefly and it starts over.",
	families = {
		shotgun_p3 = {
			text = "Only your 2nd to 4th shots fired back to back get it; the first shot from rest doesn't. A short pause or a reload starts it over.",
		},
		shotgun_p4 = {
			text = "Only your 2nd to 4th shots fired back to back get it; the first shot from rest doesn't. A short pause or a reload starts it over.",
		},
	},
}

E.hit_mass_consumption_reduction_on_kill = {
	values = {
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "Kills with this weapon only. It never stacks: one kill gives the full effect; more kills just restart the {dur} timer.",
}

E.increase_close_damage_on_close_kill = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "damage_near", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks", fmt = "num" },
		dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. Close = kill within 12.5m; the bonus is full on hits within 12.5m and fades to none by 30m. One shot can give several stacks. All drop {dur} after your last close kill.",
}

E.increase_stagger_per_hit_in_sweep = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_impact_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "+{p} per enemy already hit in the same swing, max {total}. Resets every swing, so the first enemy hit gets no bonus.",
}

E.increased_crit_chance_on_weapon_special_hit = {
	values = {},
	text = "Any hit from this weapon's special attack counts, even one that deals no damage. Each hit restarts the timer; no stacking.",
}

E.infinite_melee_cleave_on_crit = {
	values = {
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "Melee crits with this weapon that deal damage. Each one restarts the {dur} timer; it doesn't stack.",
}

E.pass_past_armor_on_crit = {
	values = {},
	text = "Crit swings only: enemies count as 1/4 their Hit Mass, so the crit cleaves much further, and Carapace won't stop it.",
}

E.power_bonus_scaled_on_stamina = {
	values = {
		p = { "trait", "@", "conditional_stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		total = { compute = function(r) return r.p * 5 end, fmt = "pct" },
	},
	text = "+{p} per full 20% of stamina missing, so 5 steps, not smooth. The full {total} only at 0 stamina.",
	families = {
		maul_2h_p1 = {
			text = "+{p} per full 12.5% of stamina missing, max 5 steps; the full {total} once stamina is at 37.5% or less.",
		},
		ogryn_hammer_2h_p1 = {
			text = "+{p} per full 12.5% of stamina missing, max 5 steps; the full {total} once stamina is at 37.5% or less.",
		},
	},
}

E.reduced_overheat_on_critical_strike = {
	values = {},
	text = "Only cuts the heat from the crit shot itself, not the heat built while charging. Works only while this weapon is wielded.",
}

E.rending_on_backstab = {
	values = {},
	text = "Melee only, while wielded. Backstab = hitting an enemy within about 60 degrees of straight behind it. No effect on Unarmored or Infested. Note: Rending + Brittleness cap at 100%.",
}

E.rending_vs_staggered = {
	values = {},
	text = "Melee only, vs enemies already staggered when the hit lands; the stagger from that same hit doesn't count. No effect on Unarmored or Infested. Note: Rending + Brittleness cap at 100%.",
}

E.shot_power_bonus_after_weapon_special_cleave = {
	values = {
		dur = { "buff", "@", "active_duration", fmt = "sec" },
	},
	text = "Triggers when one bash hits a 3rd enemy; each further enemy it hits restarts the {dur} timer too. No stacking.",
}

E.stacking_crit_bonus_on_continuous_fire = {
	values = {
		p = { "trait", "@", "stat_buffs", "critical_strike_chance", fmt = "pct" },
		total = { compute = function(r) return r.p * 5 end, fmt = "pct" },
	},
	text = "+{p} per 10% of a full mag fired in one unbroken string (rounded down, min 1 shot), max {total} at 50%. A short pause in firing or a reload resets it to 0.",
	families = {
		ogryn_rippergun_p1 = {
			text = "+{p} per 8% of a full mag fired in one unbroken string (rounded down, min 1 shot), max {total} at 40%. A short pause in firing or a reload resets it to 0.",
		},
	},
}

E.stacking_finesse_on_one_hit_kill = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_finesse_modifier_bonus", fmt = "pct" },
		stacks = { "trait", "@_parent", "max_stacks", fmt = "num" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per one-hit kill with this weapon; a cleave can give several. One-hit = the kill hit alone does the enemy's full health. Each kill resets the {dur} timer, then stacks drop 1 every {dur}.",
}

E.stacking_increase_impact_on_hit = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_impact_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks", fmt = "num" },
		dur = { "trait", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per enemy hit with this weapon, pushes included, so one swing can max it. All stacks drop {dur} after your last hit.",
}

E.staggered_targets_receive_increased_damage_debuff = {
	values = {
		d = { "buff", "increase_damage_received_while_staggered", "conditional_stat_buffs", "damage_vs_staggered", fmt = "pct" },
		cap = { "buff", "increase_damage_received_while_staggered", "max_stacks", fmt = "num" },
		dur = { "buff", "increase_damage_received_while_staggered", "duration", fmt = "sec" },
		total = { compute = function(r) return r.d * r.cap end, fmt = "pct" },
	},
	text = "Max {total} per enemy, shared with teammates' copies. Any hit with this weapon on a staggered enemy adds stacks, pushes and the staggering hit included. Helps all damage, only while it's staggered; each hit resets the {dur} timer.",
}

E.target_hit_mass_reduction_on_weakspot_hits = {
	values = {
		m = { "trait", "@", "stat_buffs", "consumed_hit_mass_modifier_on_weakspot_hit", fmt = "pct" },
		red = { compute = function(r) return 1 - r.m end, fmt = "pct" },
	},
	text = "Weakspot hits only: that enemy's Hit Mass counts {red} lower, so the shot keeps more Cleave for enemies behind it. Body hits are unchanged.",
}

E.targets_receive_holy_dot_and_rending_debuff_on_weakspot_hit = {
	values = {
		bd = { "buff", "melee_power_bonus_on_bless", "duration", fmt = "sec" },
		hcap = { "buff", "holy", "max_stacks", fmt = "num" },
		r = { "buff", "rending_debuff", "stat_buffs", "rending_multiplier", fmt = "pct" },
		rcap = { "buff", "rending_debuff", "max_stacks", fmt = "num" },
		rtotal = { compute = function(r) return r.r * r.rcap end, fmt = "pct" },
	},
	text = "Needs the blade blessed (special action, lasts {bd}). Melee weakspot hits only. Per-enemy caps, shared with other sources: Holy fire {hcap} stacks, Brittleness {rtotal}, which skips Unarmored and Infested.",
}

E.warp_burninating_on_crits = {
	values = {
		cap = { "buff", "@", "target_buff_data", "max_stacks", fmt = "num" },
	},
	text = "Crit hits with this staff only, direct or blast; each enemy hit gets stacks. It never pushes an enemy past {cap} Soulblaze stacks, counting stacks from all sources.",
}

return E

end)())

-- from chunk6.lua
add((function()
local E = {}

E.block_break_pushes = {
	values = {
		r = { "buff", "@", "push_settings", "push_radius" },
	},
	text = "Block Break = your stamina runs out while blocking a hit. Pushes enemies within {r}m all around you, harder in front; you're still stunned. Needs this weapon out. The block cost cut is always on.",
}

E.chained_hits_increases_crit_chance = {
	values = {
		c = { "trait", "@_parent", "stat_buffs", "critical_strike_chance", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.c * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per swing that hits an enemy; each stack helps your next swing. A miss or {dur} without a hit resets it. Note: pushes and blocks don't break it.",
}

E.chained_hits_vents_warpcharge = {
	values = {
		v = { "trait", "@", "vent_percentage", fmt = "pct" },
	},
	text = "Only swings that hit a weakspot count, and the first never vents. After that, each chained weakspot swing vents a flat {v} of the Peril bar; a new combo's first swing restarts the count only if it hits a weakspot. Other swings don't break it.",
}

E.charge_level_increases_critical_strike_chance = {
	values = {
		c = { "trait", "@", "conditional_stat_buffs", "critical_strike_chance", fmt = "pct" },
		max = { compute = function(r) return r.c * 5 end, fmt = "pct" },
	},
	text = "+{c} per full 20% charge, so 5 steps, not smooth. The full {max} only at full charge; it uses your charge the moment you fire.",
}

E.crit_chance_based_on_aim_time = {
	values = {
		c = { "trait", "@", "stat_buffs", "critical_strike_chance", fmt = "pct" },
		t = { "trait", "@", "duration_per_stack" },
		total = { compute = function(r) return r.c * 10 end, fmt = "pct" },
		full = { compute = function(r) return r.t * 10 end, fmt = "sec" },
	},
	text = "Max {total} after {full} of steady aim. Builds from when you aimed or last fired, so each shot restarts it at 0; letting go of aim drops it.",
}

E.dodge_grants_finesse_bonus = {
	text = "Only a dodge that avoids an enemy melee attack (or a pounce, charge, net or grab) counts; empty dodges and gunfire don't. Another one restarts the timer; it doesn't stack.",
}

E.extra_explosion_on_activated_attacks_on_armor = {
	text = "The extra blast happens once per activation, on the first Flak or Carapace enemy the special hits, even if the hit kills it. The radius bonus only works while the special is active.",
	families = {
		powermaul_p2 = {
			text = "This weapon's special shocks instead of exploding, so the extra blast never happens here.",
		},
	},
}

E.faster_reload_on_empty_clip = {
	text = "Only reloads started with the clip at exactly 0 get it. The speed is locked in when the reload starts, so reloading with any ammo left gets nothing.",
}

E.heavy_chained_hits_increases_killing_blow_chance = {
	values = {
		c = { "trait", "@_parent", "target_buff_data", "killing_blow_chance", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.c * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per enemy hit by a heavy, so one heavy can add several. Light hits don't break it. Stacks drop 1 every {dur} without a heavy hit. Never kills Ogryn-sized enemies, monsters or captains.",
}

E.improved_sprint_dodge = {
	text = "Sprint Dodge = enemy gunfire missing you while you sprint across the shooter's line, 70°+ off it (60°+ at tiers 3-4). Not when out of stamina. A new one restarts the timer.",
}

E.increase_power_on_hit = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "melee_power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per enemy hit, so one swing can max it. All stacks drop {dur} after your last hit. Note: pushes don't count.",
}

E.increase_power_on_kill = {
	values = {
		p = { "trait", "@_parent", "stat_buffs", "power_level_modifier", fmt = "pct" },
		stacks = { "buff", "@_child", "max_stacks" },
		dur = { "buff", "@_parent", "child_duration", fmt = "sec" },
		total = { compute = function(r) return r.p * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per melee kill, so one swing can max it. Each kill restarts the {dur} timer, even at max; then all stacks drop at once. Note: push kills don't count.",
}

E.increased_crit_chance_on_weakspot_kill = {
	text = "Any weakspot kill with this weapon counts. Each one restarts the timer; it doesn't stack, so the bonus stays flat.",
}

E.increased_power_on_weapon_special_follow_up_hits = {
	text = "Turns on when a special attack hits. Lasts 4 swings counting that special, so 3 follow-ups; misses count, pushes don't. A new special hit resets it to 4.",
}

E.increased_sprint_speed = {
	text = "Works facing any direction, unlike a normal sprint dodge that needs you running across the shooter's line. Sprinting drains stamina, so it cuts out once you drop under the threshold mid-sprint.",
}

E.increased_suppression_on_continuous_fire = {
	values = {
		s = { "trait", "@", "stat_buffs", "suppression_dealt", fmt = "pct" },
		d = { "trait", "@", "stat_buffs", "damage_vs_suppressed", fmt = "pct" },
		st = { compute = function(r) return r.s * 5 end, fmt = "pct" },
		dt = { compute = function(r) return r.d * 5 end, fmt = "pct" },
	},
	text = "Max {st} Suppression and {dt} damage vs suppressed at 5 steps. A step = 2.5% of the magazine in shots, rounded down (min 1). Resets soon after you stop firing and while reloading.",
}

E.increases_power_while_aiming = {
	values = {
		max = { "trait", "@", "lerped_stat_buffs", "power_level_modifier", "max", fmt = "pct" },
		t = { "trait", "@", "duration_per_step" },
		n = { "trait", "@", "num_steps_for_max_stat" },
		full = { compute = function(r) return r.t * r.n end, fmt = "sec" },
	},
	text = "Max {max} after {full} of steady aim. Each shot spends it and it restarts at 0; letting go of aim drops it.",
}

E.melee_power_after_ranged_explosion = {
	values = {
		n = { "buff", "@", "buff_data", "required_num_hits" },
	},
	text = "Counts one blast at a time: it must catch {n}+ enemies. The special punch's blast doesn't count. A new one restarts the timer; no stacking. Note: also boosts your melee weapon if you swap in time.",
}

E.negate_stagger_reduction_on_burning = {
	text = "Lowers a burning enemy's own Stagger resistance, so it helps most on tough enemies and does nothing on ones with none. Melee only. Any fire counts, including teammates'.",
}

E.pass_past_armor_on_heavy_attack = {
	text = "Carapace normally stops a swing; during heavy swings it can't, so they keep cleaving as Hit Mass allows. Infinite Cleave and the damage bonus need a full-charge heavy (held until it swings by itself).",
}

E.reduce_fixed_overheat_amount_parent = {
	values = {
		t = { "trait", "@", "duration", fmt = "sec" },
		amt = { "trait", "@", "overheat_reduction" },
		q = { compute = function(r) return r.amt * 0.25 end, fmt = "pct" },
	},
	text = "Only a kill on the first enemy a swing hits counts. Heat drops once a second for {t}; the full amount only while overheated (locked out), otherwise just a quarter ({q}). A new kill restarts it.",
	families = {
		powersword_p2 = {
			text = "Only a weakspot or crit kill on the first enemy a swing hits counts. Heat drops once a second for {t}; the full amount only while overheated (locked out), otherwise just a quarter ({q}). A new kill restarts it.",
		},
	},
}

E.reload_speed_on_dodge = {
	text = "Any dodge counts, even with nothing to dodge. Reload speed is locked in when a reload starts, so dodge first, then reload in time; dodging mid-reload does nothing. A new dodge restarts the timer.",
}

E.reload_speed_on_ranged_weapon_special_kill = {
	text = "Only kills from a both-barrels shot count (needs 2 shells loaded). The bonus has no time limit: it waits for your next reload and is used up by it. More kills before then add nothing.",
}

E.stacking_crit_chance_on_weakspot = {
	values = {
		c = { "trait", "@_parent", "stat_buffs", "critical_strike_chance", fmt = "pct" },
		stacks = { "trait", "@_parent", "max_stacks" },
		total = { compute = function(r) return r.c * r.stacks end, fmt = "pct" },
	},
	text = "Max {total}. +1 stack per enemy hit in a weakspot; stacks never expire with time. Any crit you roll with this weapon, hit or miss, clears them all.",
}

E.staggering_hits_has_chance_to_stun = {
	values = {
		d = { "buff", "power_maul_stun", "duration", fmt = "sec" },
	},
	text = "Rolls only on hits that Stagger the enemy at full damage, so armor-reduced hits and pushes can't trigger it. The Stun lasts {d}. The cooldown starts when it triggers.",
	families = {
		powermaul_p3 = {
			text = "Elites and Specialists only. Rolls only on hits that Stagger at full damage, so armor-reduced hits and pushes can't trigger it. The Stun lasts {d}. The cooldown starts when it triggers.",
		},
	},
}

E.targets_receive_rending_debuff = {
	values = {
		r = { "buff", "rending_debuff", "stat_buffs", "rending_multiplier" },
		n = { "buff", "rending_debuff", "max_stacks" },
		cap = { compute = function(r) return r.r * r.n end, fmt = "pct" },
		dur = { "buff", "rending_debuff", "duration", fmt = "sec" },
	},
	text = "Max {cap} per enemy; every enemy in a cleave gets stacks. New stacks reset the {dur} timer. No effect on Unarmored or Infested. Note: shared with teammates' copies of this blessing; Rending + Brittleness cap at 100%.",
	families = {
		bolter_p1 = {
			text = "Max {cap} per enemy. Only this gun's shots apply it. New stacks reset the {dur} timer. No effect on Unarmored or Infested. Note: shared with teammates' copies of this blessing; Rending + Brittleness cap at 100%.",
		},
		plasmagun_p1 = {
			text = "Max {cap} per enemy. Only this gun's shots apply it. New stacks reset the {dur} timer. No effect on Unarmored or Infested. Note: shared with teammates' copies of this blessing; Rending + Brittleness cap at 100%.",
		},
		ogryn_gauntlet_p1 = {
			text = "Max {cap} per enemy. Only the enemy a shell hits directly gets stacks, not ones in the blast; punches don't count. New stacks reset the {dur} timer. No effect on Unarmored or Infested. Note: shared with teammates' copies; Rending + Brittleness cap at 100%.",
		},
		ogryn_thumper_p2 = {
			text = "Max {cap} per enemy; enemies caught in the blast get stacks too. Melee hits don't apply it. New stacks reset the {dur} timer. No effect on Unarmored or Infested. Note: shared with teammates' copies; Rending + Brittleness cap at 100%.",
		},
	},
}

E.toughness_on_close_range_kills = {
	text = "Close = within 12.5m. Each kill counts, so one shot killing several gives it several times. It's a share of your max Toughness and ignores Toughness regen bonuses. Bashes don't count.",
}

E.warp_charge_critical_strike_chance_bonus = {
	values = {
		c = { "trait", "@", "stat_buffs", "critical_strike_chance", fmt = "pct" },
	},
	text = "+{c} per full 20% Peril, so the max is reached at 80% Peril, in steps, not smooth. Uses your Peril when each attack starts; staff melee attacks get it too.",
}

return E

end)())

-- Talents, keyed by talent id (Zealot pilot).
local talents = {}

local function add_talents(t)
	for k, v in pairs(t) do
		assert(not talents[k], "duplicate talent " .. k)
		talents[k] = v
	end
end

-- from zealot_a.lua
add_talents((function()
local T = {}

-- game: "+10% Melee Damage."
T.base_melee_damage_node_buff_medium_1 = { text = false }

-- game: "+10% Melee Damage."
T.base_melee_damage_node_buff_medium_4 = { text = false }

-- game: "+10% Toughness Damage Reduction."
T.base_toughness_damage_reduction_node_buff_medium_1 = { text = false }

-- game: "Fury of the Faithful now has 2 charges."
T.zealot_additional_charge_of_ability = { text = false }

-- game: "+2 Wounds."
T.zealot_additional_wounds = {
	values = {},
	text = "Your total health stays the same; it is split into more, smaller Wounds. Note: Martyrdom and On the Brink count lost Wounds, so their stacks come faster.",
}

-- game: "When you or an Ally in Coherency takes damage, they gain +60% Damage Reduction for 4 s. Triggers every 8 s."
T.zealot_ally_damage_taken_reduced = {
	values = {},
	text = "Any teammate who takes Health damage triggers it, even outside Coherency. Hits only on Toughness don't. One cooldown for the whole team, not one per ally.",
}

-- game: "+10% Melee Attack Speed. +5% Movement Speed."
T.zealot_attack_speed = { text = false }

-- game: "Dash forward, Replenishing 50% Toughness & gaining +20% Attack Speed for 10 s. Your next Melee Hit gains +25% Damage, has +100% Rending, and is a guaranteed Critical Hit. Base Cooldown: 30 s ..."
T.zealot_attack_speed_post_ability = {
	values = {
		win = { "buff", "zealot_dash_buff", "duration", fmt = "sec" },
		as = { "buff", "zealot_combat_ability_attack_speed_increase", "duration", fmt = "sec" },
	},
	text = "The empowered hit must land within {win} after the dash or it is lost. Pushes and ranged hits don't use it up. The Attack Speed actually lasts {as}.",
}

-- game: "+25% Damage on Backstab and Flanking Hits."
T.zealot_backstab_damage = {
	values = {},
	text = "Backstab: melee hit within 60 degrees of an enemy's back. Flanking: ranged hit from anywhere behind them. Note: also lets other Backstab bonuses work, like Master-Crafted Shroudfield's.",
}

-- game: "+75% Ability Cooldown Regeneration for 2 s after a Melee Backstab or Melee Weakspot hit."
T.zealot_backstab_kills_restore_cd = {
	values = {},
	text = "A melee Backstab or Weakspot hit counts, not just kills; plain body hits don't. Hits from behind count even without a Backstab talent. Another such hit restarts the timer; it doesn't stack. Pushes and ranged hits don't count.",
}

-- game: "+50% Melee Backstab Damage. 8 s Cooldown."
T.zealot_backstab_periodic_damage = {
	values = {},
	text = "The bonus waits ready; your next damaging Backstab gets it, then the cooldown starts. This talent enables Backstabs by itself.",
}

-- game: "Bleeding enemies increase their damage taken by +15% for 5 s."
T.zealot_bled_enemies_take_more_damage = {
	values = {},
	text = "Only Bleed you apply triggers it; each new Bleed stack restarts the timer. Note: the whole team deals the extra damage, and another Zealot's copy doesn't stack with it.",
}

-- game: "Wield a holy relic that releases pulses of energy every 0.8 s, staggering and suppressing nearby enemies. While channeling, Allies in Coherency have Stun Immunity and Unkillable. Each pulse Replenishes 45% Toughness to Allies in Coherency and grants them an additional +15 Max Toughness up to a total of +75, lasting 10 s. 60 s Base Cooldown."
T.zealot_bolstering_prayer = {
	values = {
		tot = { "talent", "toughness", fmt = "pct" },
		flow = { "talent", "team_toughness", fmt = "pct" },
		pulse = { compute = function(r) return r.tot - r.flow end, fmt = "pct" },
	},
	text = "A full channel is 5 pulses, enough for the max Toughness bonus. Toughness comes as {pulse} per pulse plus {flow} per second in between. Unkillable and Stun Immunity last 1.5s after the last pulse.",
}

-- game: "Each pulse grants +6% Damage to you and Allies in Coherency. Stacking 5 times. Lasts 10 s."
T.zealot_channel_grants_damage = {
	values = {
		per = { "talent", "damage", fmt = "pct" },
		n = { "talent", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max {total} after {n} pulses, which takes a full channel; stop early and you get fewer. Each pulse refreshes the timer for everyone it reaches.",
}

-- game: "Each pulse grants +8% Toughness Damage Reduction to you and Allies in Coherency. Stacking 5 times. Lasts 10 s."
T.zealot_channel_grants_toughness_damage_reduction = {
	values = {
		per = { "talent", "toughness", fmt = "pct" },
		n = { "talent", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max {total} after {n} pulses, which takes a full channel; stop early and you get fewer. Each pulse refreshes the timer for everyone it reaches.",
}

-- game: "Heal 1.5 Corruption from the current Wound for you and Allies in Coherency every 1 s."
T.zealot_corruption_healing_coherency_improved = {
	values = {},
	text = "Replaces the base aura's healing; the two don't add up.",
}

-- game: "Martyrdom grants +10% Corruption Resistance per stack."
T.zealot_corruption_resistance_stacking = {
	values = {
		per = { "talent", "corruption_resistance", fmt = "pct" },
		m = { "buff", "zealot_corruption_resistance_stacking", "lerped_stat_buffs", "corruption_taken_multiplier", "max" },
		total = { compute = function(r) return 1 - r.m end, fmt = "pct" },
		n = { compute = function(r) return math.floor((1 - r.m) / r.per + 0.5) end, fmt = "num" },
	},
	text = "Max {total} at {n} stacks. One stack per fully lost Wound; Wounds lost to Corruption count too.",
}

-- game: "Melee Critical Hits apply Bleed, causing Damage over time. Melee Hits on Bleeding Enemies grant +10% Critical Chance for 3 s. Stacks 3 times."
T.zealot_crits_apply_bleed = {
	values = {
		crit = { "talent", "crit_chance", fmt = "pct" },
		n = { "talent", "max_stacks" },
		total = { compute = function(r) return r.crit * r.n end, fmt = "pct" },
		cap = { "buff", "bleed", "max_stacks_cap" },
	},
	text = "Max {total} crit. Each damaging melee crit adds 2 Bleed stacks, up to {cap}. Each melee hit on a bleeding enemy gives a stack, so one cleave can max it. Pushes don't count. Note: the cap counts teammates' and talents' Bleed too.",
}

-- game: "+100% Ability Cooldown Regeneration for 3 s on Melee Critical Hits."
T.zealot_crits_grant_cd = {
	values = {},
	text = "Only the first enemy you crit in each swing counts. A new trigger restarts the timer; it doesn't stack.",
}

-- game: "+40% Toughness Damage Reduction on Critical Hit for 4 s."
T.zealot_crits_reduce_toughness_damage = {
	values = {},
	text = "Any crit hit counts, melee or ranged. Each crit restarts the timer; it doesn't stack.",
}

-- game: "Enemy Melee Attacks cannot Stun you. On taking Damage, gain +15% Movement Speed for 2 s."
T.zealot_damage_boosts_movement = {
	values = {},
	text = "Stun immunity is always on and also covers ranged hits and hit slowdowns. Any damage taken, even Toughness only, restarts the speed timer.",
}

-- game: "+15% Damage vs Elites."
T.zealot_damage_vs_elites = {
	values = {},
	text = "Elites: Ragers, Maulers, Crushers, Bulwarks, Reapers, Gunners, Shotgunners, Plasma Gunners, Radio Operators. Not Specialists, Monstrosities or Captains. Works on all your damage.",
}

-- game: "+20% Damage vs Enemies not targeting you."
T.zealot_damage_vs_nonthreat = {
	values = {},
	text = "Counts any enemy whose current target is someone else, like a teammate. Works on all your damage.",
}

-- game: "Knock back the Attacker on taking a Melee Hit. 8 s Cooldown."
T.zealot_defensive_knockback = {
	values = {},
	text = "Pushes every enemy in a short cone toward the attacker, not just the attacker. Blocked hits don't trigger it; hits on Toughness do. Doesn't trigger while you're disabled.",
}

-- game: "+15% Increased damage against Burning and Electrocuted Enemies."
T.zealot_dmg_vs_burning_electrocuted = {
	values = {
		d = { "talent", "damage", fmt = "pct" },
		both = { compute = function(r) return r.d * 2 end, fmt = "pct" },
	},
	text = "An enemy that is both Burning and Electrocuted takes {both}. Works on all your damage.",
}

-- game: "+10% Damage and replenish 15% Toughness over 5 s, after Elite Kill."
T.zealot_elite_kills_empowers = {
	values = {},
	text = "Elites only, not Specialists. Only your own kills count. Another Elite kill restarts it; the bonus doesn't stack.",
}

-- game: "+15% Critical Hit Chance for 8 s when in Fury. Fury is triggered when 25 Enemies have died within 25 m. Critical Hits also count up towards triggering Fury."
T.zealot_fanatic_rage = {
	values = {
		dur = { "talent", "duration", fmt = "sec" },
	},
	text = "Any enemy death in range counts, by anyone. Each enemy you crit adds a stack, melee or ranged. During Fury, each new kill or crit restarts its {dur} timer. With no new stack for {dur}, stacks fade one at a time.",
}

-- game: "+10% Critical Hit Chance from Blazing Piety."
T.zealot_fanatic_rage_improved = {
	values = {
		base = { "buff", "zealot_fanatic_rage_buff", "stat_buffs", "critical_strike_chance", fmt = "pct" },
		add = { "talent", "crit_chance", fmt = "pct" },
		total = { compute = function(r) return r.base + r.add end, fmt = "pct" },
	},
	text = "Fury gives {total} crit in total. Note: doesn't raise the crit Fury shares with allies.",
}

-- game: "Triggering Fury Replenishes 50% Toughness. In addition, while Fury is Active, you have +25% Toughness Damage Reduction and replenish 2% Toughness each second."
T.zealot_fanatic_rage_toughness_on_max = {
	values = {},
	text = "The big Toughness refill comes only when Fury starts, not when it is refreshed. The reduction and regen last as long as Fury does.",
}

-- game: "Throw a grenade that leaves a layer of flaming liquid, Burning and Staggering enemies, and barring their path. Most effective against Unarmoured Enemies."
T.zealot_flame_grenade = { text = false }

-- game: "Killing an Elite or Specialist within 5 s of using Fury of the Faithful restores +20% Ability Cooldown. Maximum once per use."
T.zealot_fotf_refund_cooldown = {
	values = {},
	text = "Only your own kills count. It restores a share of the full cooldown, not of the time left.",
}

-- game: "On taking Damage, heal 20% of that Damage. Occurs over 4 s."
T.zealot_heal_part_of_damage_taken = {
	values = {},
	text = "Only Health damage counts, not hits on Toughness. Heals from several hits run at the same time.",
}

-- game: "+4% Melee Damage for 5 s on Hitting an Enemy with a Melee Attack. Stacks 5 times."
T.zealot_hits_grant_stacking_damage = {
	values = {
		per = { "talent", "damage", fmt = "pct" },
		n = { "talent", "amount" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max {total}. One stack per enemy hit, so one cleave can max it; each hit refreshes the timer. Pushes don't count.",
}

-- game: "Throw a grenade that stuns all Enemies within its blast radius. This is an augmented version of Stun Grenade with +50% blast radius."
T.zealot_improved_stun_grenade = { text = false }

-- game: "-75% Spread and -50% Recoil for 3 s on successful Dodge."
T.zealot_improved_weapon_handling_after_dodge = {
	values = {},
	text = "Only a dodge that makes an enemy attack miss counts, not just dodging. Each one restarts the timer.",
}

-- game: "Up to +25% Base Ranged Damage, reduced the further you are from the target."
T.zealot_increase_ranged_close_damage = {
	values = {},
	text = "Only while your ranged weapon is out. Full bonus within 12.5m, fading to nothing at 30m; it drops fastest just past 12.5m.",
}

-- game: "+50% Finesse Damage for 3 s on successful Dodge."
T.zealot_increased_crit_and_weakspot_damage_after_dodge = {
	values = {},
	text = "Only a dodge that makes an enemy attack miss counts, not just dodging. Boosts crit and Weakspot hits, melee and ranged; a hit that is both gets it once. Each dodge restarts the timer.",
}

-- game: "+20% Increased Damage against Infested & Unyielding Enemies."
T.zealot_increased_damage_vs_resilient = {
	values = {},
	text = "Uses the armor of the body part you hit, so hits on a differently armored part don't get it.",
}

-- game: "Shroudfield duration increased by 2 s. Upon leaving Stealth, gain -75% Threat and 50% Backstab Damage for 5 s."
T.zealot_increased_duration = {
	values = {},
	text = "Starts when Stealth ends for any reason. The Backstab bonus needs something else that enables Backstabs (Backstabber, Time to Kill or a knife), since Stealth's own ends with it.",
}

-- game: "Shroudfield Replenishes 50% Toughness. Gain +30% Damage Resistance for 8 s upon exiting Stealth."
T.zealot_leaving_stealth_restores_toughness = {
	values = {},
	text = "The Toughness comes all at once when you enter Stealth. The Damage Resistance starts when Stealth ends for any reason, attack or timeout.",
}

-- game: "+10% Melee Damage for each missing Wound, up to a maximum of 5 missing Wounds."
T.zealot_martyrdom = {
	values = {
		per = { "talent", "damage", fmt = "pct" },
		n = { "talent", "max_wounds" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max {total}. A Wound counts only once it is fully empty; Wounds lost to Corruption count too.",
}

return T
end)())

-- from zealot_b.lua
add_talents((function()
local T = {}

-- game: "Martyrdom grants +6% Attack Speed per stack."
T.zealot_martyrdom_grants_attack_speed = {
	values = {
		per = { "talent", "attack_speed", fmt = "pct" },
		max = { "buff", "zealot_martyrdom_attack_speed", "lerped_stat_buffs", "melee_attack_speed", "max", fmt = "pct" },
		n = { compute = function(r) return math.floor(r.max / r.per + 0.5) end, fmt = "num" },
	},
	text = "Melee Attack Speed only. Max {max} at {n} stacks. One stack per Wound lost; Wounds lost to Corruption count too.",
}

-- game: "Martyrdom grants +7.5% Toughness Damage Reduction per stack."
T.zealot_martyrdom_grants_toughness = {
	values = {
		per = { "talent", "toughness_damage_reduction", fmt = "pct" },
		max = { compute = function(r) return math.abs(r.raw) end, fmt = "pct" },
		raw = { "buff", "zealot_martyrdom_toughness", "lerped_stat_buffs", "toughness_damage_taken_modifier", "max", fmt = "pct" },
		n = { compute = function(r) return math.floor(math.abs(r.raw) / r.per + 0.5) end, fmt = "num" },
	},
	text = "Max {max} at {n} stacks. One stack per Wound lost; Wounds lost to Corruption count too.",
}

-- game: "Martyrdom grants 5% Toughness Replenishment per stack."
T.zealot_martyrdom_toughness_modifier = {
	values = {
		per = { "talent", "toughness_modifier", fmt = "pct" },
		max = { "buff", "zealot_martyrdom_toughness_modifier", "lerped_stat_buffs", "toughness_replenish_modifier", "max", fmt = "pct" },
		n = { compute = function(r) return math.floor(r.max / r.per + 0.5) end, fmt = "num" },
	},
	text = "Max {max} more Toughness at {n} stacks. Boosts Toughness from kills, talents and other refills, not natural regen. One stack per Wound lost; Corruption Wounds count.",
}

-- game: "Replenish 10% Stamina on Melee Critical Hit. 1 s Cooldown."
T.zealot_melee_crits_restore_stamina = { text = false }

-- game: "Melee Kills vs Enemies targeting an ally replenish 7.5% Toughness to the ally, and an additional 5% Toughness to you."
T.zealot_melee_kills_restore_toughness_to_target = {
	values = {},
	text = "The killed enemy's current target must be a teammate, not you. No distance limit to that teammate.",
}

-- game: "Replenish 0.5% Toughness per second per spent Stack of Momentum during its Duration."
T.zealot_momentum_toughness_replenish = {
	values = {
		per = { "talent", "toughness", fmt = "pct" },
		stacks = { "buff", "zealot_quickness_active", "max_stacks", fmt = "num" },
		max = { compute = function(r) return r.per * r.stacks end, fmt = "pct" },
	},
	text = "Spending all {stacks} stacks gives {max} Toughness per second for the whole Inexorable Judgement duration. Note: Eternal's longer duration extends it too.",
}

-- game: "Up to +20% Melee Damage based on missing Stamina."
T.zealot_more_damage_when_low_on_stamina = {
	values = {},
	text = "Scales smoothly: half your Stamina missing gives half the bonus. The full bonus needs empty Stamina.",
}

-- game: "+5% Damage on your next Melee Attack for each Enemy Hit. Stacks 5 times."
T.zealot_multi_hits_increase_damage = {
	values = {
		max = { compute = function(r) return r.d * r.s end, fmt = "pct" },
		d = { "talent", "damage", fmt = "pct" },
		s = { "talent", "max_stacks", fmt = "num" },
	},
	text = "Max {max}. Only your last swing counts: each swing sets stacks to the number of enemies it hit, so a swing that misses resets them to 0. Stacks don't add up across swings.",
}

-- game: "For every 2 enemies within 5 m, gain +2% Damage and +10% Cleave. Stacks 5 times."
T.zealot_offensive_vs_many = {
	values = {
		n = { "talent", "num_enemies", fmt = "num" },
		s = { "talent", "stacks", fmt = "num" },
		full = { compute = function(r) return r.n * r.s end, fmt = "num" },
		dmax = { compute = function(r) return r.d * r.s end, fmt = "pct" },
		cmax = { compute = function(r) return r.c * r.s end, fmt = "pct" },
		d = { "talent", "damage", fmt = "pct" },
		c = { "talent", "cleave", fmt = "pct" },
	},
	text = "Max {dmax} Damage and {cmax} Cleave at {full}+ enemies. Counts every enemy in range, even through walls, and updates constantly. Off while you're disabled.",
}

-- game: "Push followup attacks grant +10% Melee Attack Speed for 5 s."
T.zealot_push_attacks_attack_speed = {
	values = {},
	text = "Triggers when the push attack hits an enemy. A new push attack resets the timer; it doesn't stack.",
}

-- game: "Increase the duration of Inexorable Judgement to 10 s."
T.zealot_quickness_increased_duration = { text = false }

-- game: "Moving grants you Momentum (Stacks 20 times). When you Hit an Enemy, spend all Momentum, gaining +1% Melee Attack Speed, +1% Ranged Attack Speed, and +1% Damage per Stack. Lasts 6 s."
T.zealot_quickness_passive = {
	values = {
		dd = { "buff", "zealot_quickness_active", "stat_buffs", "dodge_distance_modifier", fmt = "pct" },
	},
	text = "+1 stack per 5 m moved; sprinting counts double. Any melee or ranged hit (not pushes) spends all stacks, even 1. Hits while it's active don't refresh it. Also +{dd} dodge speed and distance per stack. Getting downed spends all stacks.",
}

-- game: "Gain 3 Stacks of Momentum on a successful Dodge."
T.zealot_quickness_passive_dodge_stacks = {
	values = {},
	text = "A successful dodge means dodging an enemy melee attack, Pox Hound pounce, Mutant charge or Trapper net. Dodging gunfire doesn't count.",
}

-- game: "A successful Dodge grants +25% Damage Reduction for 2.5 s."
T.zealot_reduced_damage_after_dodge = {
	values = {},
	text = "Successful dodge = dodging an enemy melee attack, Pox Hound pounce, Mutant charge or Trapper net, not gunfire. Reduces Toughness and Health damage. Each dodge resets the timer; doesn't stack.",
}

-- game: "+20% Damage Resistance vs Ranged Enemies."
T.zealot_reduced_damage_from_ranged = {
	values = {},
	text = "Works on any ranged attack, from any enemy. Reduces Toughness and Health damage. Note: multiplies with other Damage Resistance.",
}

-- game: "Damage that would take your Health to the next Wound is reduced by 40%."
T.zealot_reduced_damage_on_wound = {
	values = {},
	text = "Checked per hit on Health damage: if the hit is bigger than what's left of your current Wound, the whole hit is reduced, not just the part past the Wound.",
}

-- game: "Melee Kills replenish 10% of your Missing Ammo from your Reserve."
T.zealot_reload_from_melee = {
	values = {},
	text = "Missing Ammo = empty space in your current clip. Partial bullets carry over to the next kill. Nothing happens with a full clip.",
}

-- game: "Fatal damage instead grants you Unkillable for 8 s. 120 s Cooldown."
T.zealot_resist_death = {
	values = {
		dur = { "talent", "active_duration", fmt = "sec" },
	},
	text = "Ready at mission start. The cooldown starts after the {dur} ends. Unkillable keeps you at 1 Health; instant-kill effects still kill.",
}

-- game: "Using your Ability grants Unkillable for 4 s. When using Shroudfield, this begins when exiting Stealth. When using Chorus of Spiritual Fortitude, this begins upon unwielding the relic. In addition, while Unkillable, you have +10% Attack Speed and +10% Damage."
T.zealot_resist_death_ability = {
	values = {},
	text = "The Attack Speed and Damage apply to melee and ranged. Note: they also apply while Unkillable from Until Death.",
}

-- game: "While Unkillable your Weapon Attacks apply Burn up to 12 Maximum Stacks."
T.zealot_resist_death_fire = {
	values = {
		max = { "talent", "max_stacks", fmt = "num" },
	},
	text = "Each melee hit adds 3 Burn, each ranged hit 1. Burn already on the enemy counts toward the {max}; at the cap, hits refresh its timer.",
}

-- game: "While Unkillable, each second gain +5 Max Toughness up to a total of +40, lasting 5 s."
T.zealot_resist_death_golden_toughness = {
	values = {
		dur = { "talent", "duration", fmt = "sec" },
	},
	text = "First stack 0.75 s after Unkillable starts, then one per second. Each new stack resets the {dur} timer for all stacks, so the bonus lasts up to {dur} after Unkillable ends.",
}

-- game: "Triggering Until Death knocks nearby enemies back. In addition, while Unkillable, you heal based on the Damage you deal up to a maximum of 25% Max Health. Melee Damage dealt heals for 3 times that amount."
T.zealot_resist_death_heal = {
	values = {
		cap = { "talent", "max_health", fmt = "pct" },
	},
	text = "Heals 0.7% of damage dealt (2.1% for melee), only while below {cap} Health. Knockback: 3.5 m, no damage. Note: the heal pool never empties, so later hits refill you to {cap} again.",
}

-- game: "Up to +50% Ability Cooldown Regeneration based on Missing Health. Max reached at 25% Current Health."
T.zealot_restore_stealth_cd_on_damage = {
	values = {},
	text = "Scales evenly from full Health down to the max point. Checked once per second.",
}

-- game: "+25% Revive Speed. In addition, Allies you Assist / Revive, get +10% Movement Speed and +15% Toughness Damage Reduction for 5 s."
T.zealot_revive_speed = {
	values = {},
	text = "Assist = reviving, rescuing a hogtied ally, pulling up from a ledge or freeing from a net. Doing it again resets the timer.",
}

-- game: "Allies in Coherency have +10% Critical Hit Chance while Blazing Piety is active."
T.zealot_shared_fanatic_rage = {
	values = {
		dur = { "buff", "zealot_fanatic_rage_shared", "duration", fmt = "sec" },
	},
	text = "Only allies in Coherency when Blazing Piety starts get it, for a fixed {dur}. Leaving Coherency doesn't remove it; joining later doesn't give it. You don't get it.",
}

-- game: "+10% Sprint Speed and -10% Sprint Cost. Sprinting for 1 s grants Slowdown Immunity."
T.zealot_sprint_improvements = {
	values = {},
	text = "Slowdown Immunity = getting hit doesn't slow you. Lasts until the sprint ends. Note: Sprint Cost multiplies with Zealous's Stamina Cost.",
}

-- game: "+5% Melee Damage after Successful Dodge. Stacking 3 times. Lasts 8 s."
T.zealot_stacking_melee_damage_after_dodge = {
	values = {
		max = { compute = function(r) return r.d * r.s end, fmt = "pct" },
		d = { "talent", "damage", fmt = "pct" },
		s = { "talent", "stacks", fmt = "num" },
	},
	text = "Max {max}. Each dodge resets the timer for all stacks. Successful dodge = dodging an enemy melee attack, Pox Hound pounce, Mutant charge or Trapper net, not gunfire.",
}

-- game: "-15% Stamina Cost and 0.15 s Stamina Regeneration Delay Reduction, for you and Allies in Coherency."
T.zealot_stamina_cost_multiplier_aura = {
	values = {},
	text = "Cuts all Stamina use: blocking, pushing, sprinting and Stamina-using attacks. Note: several Zealots' Zealous don't stack.",
}

-- game: "On Block Break, you are no longer Stunned and instead restore 50% Stamina. 12 s Cooldown."
T.zealot_stamina_on_block_break = {
	values = {},
	text = "The stun protection is also on cooldown: during the cooldown a block break stuns you as normal.",
}

-- game: "Enter Stealth for 3 s. While in Stealth gain +20% Movement Speed, +150% Backstab Damage, +150% Finesse Damage, +100% Critical Chance & +100% Melee Rending. Attacking makes you leave Stealth. Base Cooldown: 30 s"
T.zealot_stealth = {
	values = {},
	text = "Ends on any shot, a damaging melee hit or a throw. Pushes, Bleed and Burn don't end it. Ranged shots from behind also get +150% damage. Finishing a revive or rescue ends it.",
}

-- game: "Restore Ability Cooldown on Stealth Kill. Monstrosities restore 50%, Ogryns restore 30%, and others restore 15%."
T.zealot_stealth_cooldown_regeneration = {
	values = {},
	text = "Only the hit that ends Stealth counts, and only if it kills. Once per Shroudfield. Bleed or Burn kills don't count.",
}

-- game: "Heavy Melee Backstab Kills suppress enemies within 8 m. 5 s Cooldown."
T.zealot_suppress_on_backstab_kill = {
	values = {},
	text = "Suppression is stronger close to you. Enemies within 4 m are forced out of cover.",
}

-- game: "Throw a consecrated knife to deal high Damage to a Single Enemy. Very effective against most Enemies; less effective versus Carapace Armour. - Quick Throw - Killing Elite & Special Enemies in Melee replenishes 1 knife - Ammo boxes replenish knives"
T.zealot_throwing_knives = {
	values = {},
	text = "Max 12 knives. Small ammo pickups refill the same share of knives as ammo (rounded up); ammo crates refill all. Grenade pickups give none.",
}

-- game: "+15% Toughness Damage Reduction for you and Allies in Coherency. This is an augmented version of the base Aura, The Emperor's Will."
T.zealot_toughness_damage_reduction_coherency_improved = {
	values = {},
	text = "Note: doesn't stack with another Zealot's Benediction or The Emperor's Will; only one applies, and Benediction wins.",
}

-- game: "Replenish +2.5% Toughness per Second while within 5 m Range of an Enemy, increased by +1% per Enemy. Monstrosities count as 5. Max +7.5%."
T.zealot_toughness_in_melee = {
	values = {
		full = { compute = function(r) return r.extra + 1 end, fmt = "num" },
		extra = { "buff", "zealot_toughness_regen_in_melee", "max_num_extra_enemies", fmt = "num" },
	},
	text = "Max at {full} enemies. A Monstrosity or Captain alone gives max. Counts enemies through walls. Off while you're disabled.",
}

-- game: "Replenish 15% Toughness on a Successful Dodge."
T.zealot_toughness_on_dodge = {
	values = {
		cd = { "buff", "zealot_toughness_on_dodge", "cooldown_duration", fmt = "sec" },
	},
	text = "Hidden {cd} cooldown. Successful dodge = dodging an enemy melee attack, Pox Hound pounce, Mutant charge or Trapper net, not gunfire.",
}

-- game: "Replenish 10% Toughness on Heavy Attack Kill."
T.zealot_toughness_on_heavy_kills = { text = false }

-- game: "Replenish 10% Toughness per second while Shooting."
T.zealot_toughness_while_shooting = {
	values = {},
	text = "Keeps going for 0.5 s after you stop shooting.",
}

-- game: "Become Uninterruptible while charging Melee Attacks. Remove +100% of Heavy Melee Attack Movement Speed penalties."
T.zealot_uninterruptible_no_slow_heavies = {
	values = {},
	text = "Only while charging; the swing itself can still be interrupted. Also immune to stuns while charging.",
}

-- game: "+15% Damage Resistance after Weakspot Kill. Lasts 4 s."
T.zealot_weakspot_damage_reduction = {
	values = {},
	text = "Any Weakspot kill, melee or ranged. Reduces Toughness and Health damage. A new kill resets the timer; it doesn't stack.",
}

-- game: "+20% Damage on your next Melee Attack within 5 s after activating your Weapon Special."
T.zealot_weapon_special_damage = {
	values = {},
	text = "Melee Weapon Special only. Used up when your next swing ends, hit or miss. Activating again resets the timer.",
}

return T
end)())

return {
	blessings = blessings,
	talents = talents,
}
