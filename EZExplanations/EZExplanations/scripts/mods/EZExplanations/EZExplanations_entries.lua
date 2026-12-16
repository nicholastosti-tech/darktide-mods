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

-- Talents, keyed by talent id (all classes).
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


-- from veteran_talents.lua
add_talents((function()
local T = {}

-- game: NOT FOUND (base node, flat Melee Damage)
T.base_melee_damage_node_buff_high_2 = { text = false }

-- game: NOT FOUND (base node, flat Toughness)
T.base_toughness_node_buff_medium_2 = { text = false }

-- game: "+25% Critical Chance & +60% Sway Reduction while using your Ranged Weapon's alternate fire, but lose 0.33 Stamina per second and an additional 0.1 per shot."
T.veteran_ads_drain_stamina = {
	values = {
		s = { "buff", "veteran_ads_stamina_boost", "conditional_stat_buffs", "spread_modifier" },
		r = { "buff", "veteran_ads_stamina_boost", "conditional_stat_buffs", "recoil_modifier" },
		spr = { compute = function(r) return -r.s end, fmt = "pct" },
		rec = { compute = function(r) return -r.r end, fmt = "pct" },
	},
	text = "Also -{spr} Spread and -{rec} Recoil while aiming, not shown. Every bonus stops the moment your Stamina hits 0, and you get a sudden sway kick.",
}

-- game: "Your Kills Replenish an additional 5% Toughness."
T.veteran_all_kills_replenish_toughness = {
	values = {},
	text = "Every kill you make counts, any enemy and any weapon, with no cooldown.",
}

-- game: "Allies in Coherency Replenish 20% of any Toughness that you Replenish. +50% Coherency radius."
T.veteran_allies_in_coherency_share_toughness_gain = {
	values = {},
	text = "Works with Toughness from any source and uses the full amount, so allies still get theirs when you are already full. Shared Toughness is never shared again.",
}

-- game: "2.5% chance of +20% Base Damage, +20% Melee Impact & +20% Suppression for 8 s whenever an Ally kills an Enemy."
T.veteran_ally_kills_increase_damage = {
	values = {
		dur = { "buff", "veteran_allies_kills_damage_buff", "duration", fmt = "sec" },
	},
	text = "Rolls on every enemy death you didn't cause, anywhere on the map, even with no killer. A new proc refreshes the {dur} timer; it doesn't stack.",
}

-- game: "+25% Ammo."
T.veteran_ammo_increase = { text = false }

-- game: "+10% Melee Attack Speed."
T.veteran_attack_speed = { text = false }

-- game: "You have a 5% chance to replenish a Grenade when you or an Ally in Coherency Kills an Elite or Specialist Enemy."
T.veteran_aura_elite_kills_restore_grenade = {
	values = {},
	text = "The killer must be in your Coherency at the moment the enemy dies. Rolls once per Elite or Specialist death.",
}

-- game: "Replenish 0.5% Ammo for you and Allies in Coherency whenever any of you Kill an Elite or Specialist Enemy. This can only occur once every 5 s. This is an augmented version of Scavenger."
T.veteran_aura_gain_ammo_on_elite_kill_improved = {
	values = {
		cd = { "buff", "veteran_aura_gain_ammo_on_elite_kill_improved", "cooldown_duration", fmt = "sec" },
	},
	text = "Each player's copy pays out only for their own kill, to everyone in their Coherency. But its {cd} cooldown starts on any Elite or Specialist death, even one nobody in your group killed.",
}

-- game: "Ammo Crates also restore Grenades. Medi-Packs Heal +100% faster, cleanse Corruption & Replenish 1% Toughness per second."
T.veteran_better_deployables = { text = false }

-- game: "+20% Damage (Ogryns & Monstrosities)."
T.veteran_big_game_hunter = { text = false }

-- game: "The first 20% Ammo after a Reload has +10% Ranged Critical Hit Chance."
T.veteran_bonus_crit_chance_on_ammo = {
	values = {
		pct = { "buff", "veteran_bonus_crit_chance_on_ammo", "ammunition_percentage", fmt = "pct" },
	},
	text = "Not tied to reloading: it is on whenever your ranged weapon is out and its magazine is at least {pct} full. Topping up a part-empty magazine turns it back on.",
}

-- game: "+25% Clip Size, rounded up."
T.veteran_clip_size = { text = false }

-- game: "Executioner's Stance now outlines Elite & Specialist Enemies for Allies in Coherency for 6 s."
T.veteran_combat_ability_coherency_outlines = {
	values = {
		dur = { "buff", "veteran_combat_ability_outlines_coherency", "duration", fmt = "sec" },
	},
	text = "Allies' outlines last only {dur} and show Elites and Specialists only, never Counter-Fire or Ogryn outlines. They are sent again each time your stance refreshes.",
}

-- game: "Enter Ranged Stance for 6 s. ... Human-sized Elite Enemies and Specialist Enemies are highlighted for 6 s. Killing a highlighted Enemy refreshes the duration of its bonuses for 6 s. Base Cooldown: 30 s. This is an augmented version of Volley Fire."
T.veteran_combat_ability_elite_and_special_outlines = {
	values = {},
	text = "Outlines only enemies alive when the stance starts or refreshes: Specialists at any range, other Elites within 50 m. Your kill of any enemy type it can outline resets the stance timer, outlined or not.",
}

-- game: "Your Combat Ability gains +1 charge, but +33% Cooldown."
T.veteran_combat_ability_extra_charge = { text = false }

-- game: "Voice of Command now also provides you and Allies in Coherency with +75 Toughness for 10 s. This can exceed your maximum Toughness."
T.veteran_combat_ability_increase_and_restore_toughness_to_coherency = {
	values = {},
	text = "Only allies in your Coherency at the moment you shout get it; allies who join later don't. The bonus is added to Max Toughness.",
}

-- game: "Executioner's Stance now outlines all Ogryn, Captain, and Monstrosity Enemies and has its duration increased to 9 s."
T.veteran_combat_ability_ogryn_outlines = {
	values = {},
	text = "Without this, Ogryn-sized Elites are never outlined. Your kills of these enemies also reset the stance timer. Note: the code gives no extra Damage against them, only outlines and time.",
}

-- game: "Executioner's Stance now outlines all human-sized Ranged Enemies."
T.veteran_combat_ability_ranged_roamer_outlines = {
	values = {},
	text = "Your kills of these ranged enemies also reset the stance timer. Allies with Enhanced Target Priority don't see these outlines.",
}

-- game: "Voice of Command revives Knocked Down Allies within Radius."
T.veteran_combat_ability_revive_nearby_allies = {
	values = {},
	text = "Only Knocked Down allies; netted, hanging or held allies are not freed. Coherency isn't needed, just the shout radius.",
}

-- game: "Replenishes your Toughness & Staggers all Enemies within 9 m. Base Cooldown 40 s."
T.veteran_combat_ability_stagger_nearby_enemies = { text = false }

-- game: "Enter Ranged Stance for 6 s. When in Ranged Stance you instantly equip your ranged weapon, deal +25% Ranged Damage & +25% Ranged Weakspot Damage. Your Spread & Recoil are also greatly reduced. Base Cooldown: 30 s."
T.veteran_combat_ability_stance = {
	values = {
		d = { "buff", "veteran_combat_ability_increased_ranged_and_weakspot_damage_base", "conditional_stat_buffs", "ranged_damage", fmt = "pct" },
		imp = { "buff", "veteran_combat_ability_increased_ranged_and_weakspot_damage_base", "conditional_stat_buffs", "ranged_impact_modifier", fmt = "pct" },
	},
	text = "Alone it gives only +{d} Ranged and Ranged Weakspot Damage; Executioner's Stance raises it. Also +{imp} Ranged Impact, no Stuns, Slowdowns, Suppression or interrupts. Ends if you are Disabled.",
}

-- game: "Continuous hits to a Single Target applies 2.5% Brittleness for 5 seconds to the target. Stacks 16 times."
T.veteran_continous_hits_apply_rending = {
	values = {
		per = { "buff", "rending_debuff", "stat_buffs", "rending_multiplier" },
		n = { "buff", "rending_debuff", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Melee or ranged: the first hit of each swing or shot must land on the same enemy as the last one. Switching targets keeps Brittleness already applied. Max {total}; each stack refreshes the timer.",
}

-- game: "Melee Critical Hits increase Damage by 20% for 6 s."
T.veteran_crits_apply_rending = {
	values = {},
	text = "Triggered by melee Crits, but the bonus is to all your Damage, ranged too. Another melee Crit refreshes the timer; it doesn't stack.",
}

-- game: "+5% Critical Hit Chance for 8 s on successful Dodge. Stacks 5 times."
T.veteran_dodging_grants_crit = {
	values = {},
	text = "Each new stack refreshes the timer for all stacks.",
}

-- game: "+5% Movement Speed. +30% Stamina on avoiding Ranged Attacks by Dodging, Sprinting or Sliding."
T.veteran_dodging_grants_stamina = {
	values = {
		cd = { "buff", "veteran_stamina_on_ranged_dodges", "cooldown_duration", fmt = "sec" },
	},
	text = "The Stamina can trigger only once every {cd}. The Movement Speed is always on.",
}

-- game: "+100% Cooldown Regeneration for 3 s on Specialist Enemy Kill."
T.veteran_elite_kills_reduce_cooldown = {
	values = {},
	text = "Another Specialist kill refreshes the timer instead of stacking.",
}

-- game: "Replenish 10% Toughness on Elite or Specialist Enemy Kill, and a further 20% Toughness over 10 s."
T.veteran_elite_kills_replenish_toughness = {
	values = {},
	text = "Any kill of an Elite or Specialist counts, melee or ranged. The Toughness over time is spread evenly across the whole duration.",
}

-- game: "You can carry 1 extra Grenade(s). 20% chance to throw an additional Grenade (this still only consumes a single Grenade)."
T.veteran_extra_grenade = { text = false }

-- game: "+25% Reload Speed if your weapon contains Ammo."
T.veteran_faster_reload_on_non_empty_clips = {
	values = {},
	text = "Checked when the reload starts: a reload started on an empty magazine never gets it.",
}

-- game: "Throw a frag grenade that explodes after a short delay. Applies 6 Stacks of Bleed to all Enemies Hit, causing Damage over time. This is an augmented version of Frag Grenade."
T.veteran_grenade_apply_bleed = {
	values = {
		cap = { "buff", "bleed", "max_stacks" },
	},
	text = "Bleed goes only on enemies the blast damages but doesn't kill. Bleed caps at {cap} stacks per enemy, shared with other sources.",
}

-- game: "2 Stack(s) of Bleed to the target on Melee Hit."
T.veteran_hits_cause_bleed = {
	values = {
		cap = { "buff", "bleed", "max_stacks" },
	},
	text = "Every melee hit that deals damage counts, on each enemy a sweep hits. Killing blows don't apply it. Bleed caps at {cap} stacks per enemy.",
}

-- game: "Improve your chosen Grenade. Krak Grenade: +75% Damage. Frag Grenade: +25% Damage & Radius. Smoke Grenade: +100% Duration."
T.veteran_improved_grenades = { text = false }

-- game: "Gain Focus Target every 1.5 s (Stacks 4 times). Tagging an Enemy applies the Focus Target stacks to them, causing them to take +5% additional Damage for each stack, and resets your Focus Target stacks to 1."
T.veteran_improved_tag = {
	values = {},
	text = "The whole team's damage benefits. The mark lasts 25s; retagging restarts it and adds only new stacks, and tagging a new enemy clears the old one. After a tagged kill you keep at least 2 stacks.",
}

-- game: "If an Enemy you have Tagged dies, replenish 5% Toughness and 5% Stamina for each stack of Focus Target applied, to you and Allies in Coherency."
T.veteran_improved_tag_dead_bonus = {
	values = {},
	text = "Anyone's kill counts, not just yours. It uses the stacks the enemy was tagged with, not your current stacks.",
}

-- game: "If an Enemy you have Tagged dies, grant +2.5% Damage for each stack of Focus Target applied, to you and Allies in Coherency. Lasts 10 s."
T.veteran_improved_tag_dead_coherency_bonus = {
	values = {},
	text = "Anyone's kill counts. Another tagged kill adds its stacks and refreshes the timer, up to your Focus Target max.",
}

-- game: "Focus Target Max Stacks increased to 6."
T.veteran_improved_tag_more_damage = {
	values = {},
	text = "Stacks still grow at the same pace, so a full charge takes longer. Note: also raises Redirect Fire!'s cap to 6 stacks.",
}

-- game: "+6.25% to all Base Damage for 10 s after Sprinting or Sliding. Stacks 4 times."
T.veteran_increase_damage_after_sprinting = {
	values = {},
	text = "First stack after 0.5s of Sprinting or Sliding, then 1 more each second you keep going. Each new stack refreshes the timer.",
}

-- game: "+15% Base Damage (Elite Enemies)."
T.veteran_increase_damage_vs_elites = { text = false }

-- game: "+75% Ranged Attack Suppression."
T.veteran_increase_suppression = { text = false }

-- game: "+15% Close Damage for 10 s on Combat Ability use. When using Infiltrate, this begins on leaving Stealth."
T.veteran_increased_close_damage_after_combat_ability = {
	values = {},
	text = "With Infiltrate it is also active during Stealth. Using the ability again refreshes it.",
}

-- game: "You deal +10% Ranged Damage to targets within 12.5 m and up to +25% Ranged Damage to targets further away. Maximum bonus at 30 m."
T.veteran_increased_damage_based_on_range = { text = false }

-- game: "+7.5% Damage for you and Allies in Coherency."
T.veteran_increased_damage_coherency = { text = false }

-- game: "+30% Damage to Ranged Backstab Attacks."
T.veteran_increased_damage_when_flanking = {
	values = {},
	text = "Flanking means a ranged hit from behind the enemy. Note: also lets other Flanking bonuses work.",
}

-- game: "+10% Melee Critical Hit Chance & +25% Melee Finesse Bonus."
T.veteran_increased_melee_crit_chance_and_melee_finesse = { text = false }

-- game: "+50% Ranged Cleave."
T.veteran_increased_ranged_cleave = { text = false }

-- game: "+30% Weak Spot Damage."
T.veteran_increased_weakspot_damage = {
	values = {},
	text = "Works for melee and ranged Weakspot hits.",
}

-- game: "On Ability use, for 10 s any Weakspot hits gain +20% Strength. When using Infiltrate, this is applied after leaving Stealth."
T.veteran_increased_weakspot_power_after_combat_ability = {
	values = {},
	text = "Melee and ranged Weakspot hits both count. With Infiltrate it is also active during Stealth.",
}

-- game: "Replenish all Toughness and enter Stealth for 8 s, gaining +25% Movement Speed. Leaving Stealth Suppresses nearby Enemies. While in Stealth, and for 8 s afterwards, you have +30% Damage. Attacking makes you leave Stealth. Base Cooldown: 40 s."
T.veteran_invisibility_on_combat_ability = {
	values = {},
	text = "Shooting, damaging hits, throwing a grenade, reviving or freeing an ally end it. Damage from your Bleed, Burn or Frag Grenades doesn't. Leaving also Staggers enemies close to you.",
}

-- game: "Killing an enemy with a Melee Attack grants +25% Ranged Damage and killing an enemy with a Ranged Attack grants +25% Melee Damage. Lasts 6 s."
T.veteran_kill_grants_damage_to_other_slot = {
	values = {},
	text = "Each half has its own timer: a melee kill refreshes the Ranged bonus, a ranged kill the Melee one. Both can be up at once.",
}

-- game: "Throw a grenade that deals devastating Damage. Sticks to Flak Armoured, Carapace Armoured & Unyielding Enemies."
T.veteran_krak_grenade = { text = false }

-- game: "+7.5% Movement Speed for you and Allies in Coherency."
T.veteran_movement_speed_coherency = { text = false }

-- game: "+20% Assist Speed & Revive Speed. +20% Movement Speed and Stun Immunity when moving towards a Knocked Down or Incapacitated Ally. Whenever you Revive a Knocked Down Ally, they receive +33% Damage Reduction for 5 s."
T.veteran_movement_speed_towards_downed = {
	values = {},
	text = "Speed and Stun Immunity work while you look toward an ally who needs help, moving or not, or while you help them. The Damage Reduction is only for Revives, not freeing or pulling up.",
}

-- game: "Critical Hits with Las-weapons consume no Ammo."
T.veteran_no_ammo_consumption_on_lasweapon_crit = { text = false }

-- game: "+15% Base Ranged Damage when you have avoided Melee Attacks for 8 s."
T.veteran_ranged_power_out_of_melee = {
	values = {},
	text = "Any enemy melee hit on you turns it off until enough time passes with no melee hits. Ranged hits don't matter.",
}

-- game: "+50% Weapon Swap Speed."
T.veteran_reduce_swap_time = { text = false }

-- game: "-90% Threat for 10 s on leaving Stealth."
T.veteran_reduced_threat_after_combat_ability = {
	values = {},
	text = "Also active during Stealth. Without Infiltrate, it starts when you use your Combat Ability.",
}

-- game: "Up to +33% Toughness Damage Reduction the more Allies in Coherency."
T.veteran_reduced_toughness_damage_in_coherency = {
	values = {
		m = { "talent", "toughness" },
		per = { compute = function(r) return (1 - r.m) / 3 end, fmt = "pct" },
	},
	text = "About {per} per ally in Coherency; the full amount needs 3 allies.",
}

-- game: "+30% Reload Speed on Elite & Specialist Enemy Kill."
T.veteran_reload_speed_on_elite_kill = {
	values = {},
	text = "Any Elite or Specialist kill counts, melee too. It has no timer: it lasts until your next reload finishes.",
}

-- game: "Gives +10% Rending to all weapons."
T.veteran_rending_bonus = { text = false }

-- game: "Replenish 1 grenade(s) at set intervals. Smoke Grenade every 60 s. Shredder Frag Grenade every 60 s. Krak Grenade every 90 s."
T.veteran_replenish_grenades = {
	values = {},
	text = "The timer only runs while you are missing a Grenade.",
}

-- game: "When you kill an Enemy with a Ranged Attack, Allies within 8 metres of the target Replenish 15% Toughness & receive +15% to all Base Damage for 6 s."
T.veteran_replenish_toughness_and_boost_allies = {
	values = {},
	text = "Only one teammate in range gets it, bots included, never you; with several nearby it is not always the closest. A new proc refreshes the Damage timer.",
}

-- game: "Replenish 15% Toughness and gain +10% Toughness Damage Reduction for 8 s on Ranged Weakspot Kill. Stacks 3 times. Stacks Decay one at a time."
T.veteran_replenish_toughness_on_weakspot_kill = {
	values = {},
	text = "The killing hit must be a ranged Weakspot hit. Each new stack refreshes the timer.",
}

-- game: "When you haven't been the target of a Melee Attack for 5 s, you start to replenish 5% Toughness per second."
T.veteran_replenish_toughness_outside_melee = {
	values = {},
	text = "Only melee hits on you reset the wait; ranged hits don't.",
}

-- game: "Throw a grenade that creates a lingering smoke cloud for 15 s. The cloud blocks line of sight for most enemies and reduces the sight range of enemies inside it."
T.veteran_smoke_grenade = { text = false }

-- game: "Ranged Weakspot kills grant 3 stack(s) of Focus. Up to 10 Max Stacks. Lasts 5 s. Stacks are refreshed on Weakspot Hit and decay one at a time. Each stack of Focus grants +7.5% Ranged Finesse Strength, and +1% Reload Speed."
T.veteran_snipers_focus = {
	values = {},
	text = "Any Weakspot hit, melee too, refreshes the timer while you have stacks.",
}

-- game: "Increase Maximum stacks of Focus from 10 to 15."
T.veteran_snipers_focus_increased_stacks = {
	values = {},
	text = "Note: Chink in their Armour still turns on at 10 stacks.",
}

-- game: "+15% Rending when at, or over, 10 stacks of Focus."
T.veteran_snipers_focus_rending_bonus = { text = false }

-- game: "+4% Toughness Replenishment for each stack of Focus. In addition, weakspot kills restore 10% Stamina."
T.veteran_snipers_focus_toughness_bonus = {
	values = {
		per = { "talent", "toughness_replenish_multiplier" },
		ten = { compute = function(r) return r.per * 10 end, fmt = "pct" },
	},
	text = "The Stamina comes only from ranged Weakspot kills. The Toughness bonus boosts Toughness you regain from most sources, so 10 stacks is +{ten}.",
}

-- game: "+50% Reduced Toughness Damage if above 75% Toughness."
T.veteran_tdr_on_high_toughness = { text = false }

-- game: "Infiltrate provides +50% Toughness Damage Reduction for 10 s on leaving Stealth."
T.veteran_toughness_bonus_leaving_invisibility = {
	values = {},
	text = "Also active during Stealth, then for the full time after you leave it.",
}

-- game: "Gain Ranged Specialist on Melee Kills (Stacks 10 times). Gain Melee Specialist on Ranged Kill (Stacks 1 times.) ... +33% Ranged Critical Hit Chance on your next shot, per stack. Lasts 10 s. ..."
T.veteran_weapon_switch_passive = {
	values = {},
	text = "Any kill counts by the weapon you hold, not how it died. Swapping spends all stacks; swapping away ends the bonus early. The Crit bonus is used up by your first shot, so 3 stacks give +99%.",
}

-- game: "Activating Ranged Specialist replenishes up to 3.3% of your missing ammo in your Clip from your Reserve, rounded up, for each stack."
T.veteran_weapon_switch_replenish_ammo = { text = false }

-- game: "Activating Melee Specialist restores 20% Stamina and grants 25% Stamina Cost Reduction for 3 s."
T.veteran_weapon_switch_replenish_stamina = {
	values = {},
	text = "Needs a Melee Specialist stack, earned by a kill while holding your ranged weapon. Swapping with no stack gives nothing.",
}

-- game: "Activating Melee Specialist and Ranged Specialist replenishes 20% Toughness. 3 s Cooldown for each."
T.veteran_weapon_switch_replenish_toughness = {
	values = {},
	text = "A swap only gives Toughness if you had at least one stack of that Specialist.",
}

return T
end)())

-- from psyker_talents.lua
add_talents((function()
local T = {}

-- game: "+25 Toughness."
T.base_toughness_node_buff_medium_4 = { text = false }

-- game: "+25 Toughness."
T.base_toughness_node_buff_medium_5 = { text = false }

-- game: NOT FOUND (placeholder node, no talent definition)
T.not_selected = { text = false }

-- game: "50% Cooldown Regeneration for 3 s, when you kill an Elite or Specialist Enemy."
T.psyker_2_tier_3_name_2 = { values = { time = { "talent", "time", fmt = "sec" } }, text = "Only your own kills count, not allies'. Another Elite or Specialist kill restarts the {time} timer; it does not stack. Speeds up your Combat Ability only." }

-- game: "Using your Combat Ability makes your Brain Rupture charge +75% faster and generate 50% less Peril for 10 s."
T.psyker_ability_increase_brain_burst_speed = { text = false }

-- game: "+100% Overload Explosion Damage and +25% Overload Explosion Radius. Overloading through Perils of the Warp no longer knocks you down, but you still take the appropriate Corruption Damage. If the explosion kills an Elite enemy, you don't take any Corruption Damage."
T.psyker_alternative_peril_explosion = { values = {}, text = "The 'Corruption Damage' is losing one whole wound (health segment); on your last wound you go down instead. An Elite killed by the explosion skips this." }

-- game: "You and Allies in Coherency gain +5% Critical Hit Chance."
T.psyker_aura_crit_chance_aura = { values = {}, text = "Aura: always on in Coherency and works on all attacks (melee, ranged, Warp). A second Psyker's copy does not stack." }

-- game: "+10% Damage against Elite Enemies for you and Allies in Coherency."
T.psyker_aura_damage_vs_elites = { values = {}, text = "Aura: works on all your damage types vs Elites while in Coherency. A second Psyker's copy does not stack." }

-- game: "Whenever you or an ally in Coherency kill an Enemy, you have a 4% chance to gain a Warp Charge."
T.psyker_aura_souls_on_kill = { values = { dur = { "buff", "psyker_souls", "duration", fmt = "sec" }, n = { "buff", "psyker_souls", "max_stacks" } }, text = "Rolls on each enemy death where the killer is in your Coherency. These Warp Charges work like Warp Siphon's: {dur} each, cap {n} (6 with Warp Battery)." }

-- game: "While below critical Peril, Blocking an attack causes you to gain Peril instead of losing Stamina. Gained Peril is 25% of the blocked attacks stamina cost."
T.psyker_block_costs_warp_charge = { values = {}, text = "Critical Peril here means 97% Peril or more; from there, blocks cost Stamina as normal again." }

-- game: "Allies inside your Telekine Shield replenish 10% Toughness each second. When your Telekine Shield dissipates, all Allies inside gain +50% Toughness Damage Reduction for 5 s"
T.psyker_boost_allies_in_sphere = { text = false }

-- game: "Charge up your Psychic Power and release it to deal immense Damage to a Single Enemy. This is an augmented version of Brain Burst dealing +50% Damage."
T.psyker_brain_burst_improved = { text = false }

-- game: "Your Heavy Melee Attacks electrocute enemies hit, damaging them."
T.psyker_chain_lightning_heavy_attacks = { values = { dur = { "buff", "psyker_heavy_swings_shock", "duration", fmt = "sec" } }, text = "Every enemy your heavy hit strikes (cleave included) is Electrocuted for {dur}, taking a small hit every 0.1 to 0.3s. Note: with Enfeeble they also take more damage while shocked." }

-- game: "Enemies Electrocuted by you take +10% increased Base Damage from all sources."
T.psyker_chain_lightning_improved_target_buff = { values = {}, text = "Lasts only while the enemy stays Electrocuted by your Smite or Charged Strike. Telekine Shield's Electrocute does not apply it." }

-- game: "-10% Peril Generation. 10% chance to Quell 10% Peril on Kill."
T.psyker_chance_to_vent_on_kill = { values = {}, text = "Any kill you make can roll it: melee, ranged, Warp or blitz. The lower Peril generation is always on, not only after kills." }

-- game: "Up to +100% Cleave, based on Peril."
T.psyker_cleave_from_peril = { values = { mx = { "talent", "max_cleave" }, half = { compute = function(r) return r.mx * 0.5 end, fmt = "pct" } }, text = "Scales in a straight line with Peril: at 50% Peril you get +{half} Cleave. Higher Cleave lets attacks carry through more enemies." }

-- game: "75% Radius for your Coherency Aura."
T.psyker_coherency_aura_size_increase = { text = false }

-- game: "Spawns a psychic shield in front of you for 17.5 s. The shield blocks Enemy Ranged Attacks, while you and Allies can still shoot through. Base Cooldown: 40 s."
T.psyker_combat_ability_force_field = { text = false }

-- game: "Triggers Scrier's Gaze. When entering Scrier's Gaze you Quell 50% Peril as well as gain +10% Damage, +20% Critical Chance, +10% Weakspot Damage, +20% Toughness Damage Reduction, and Suppression Immunity. You also replenish 2.5% Toughness each second. For every second in Scrier's Gaze you gain +1% Damage up to a maximum of +30%. This effect lingers for 10 s after leaving Scrier's Gaze. While in Scrier's Gaze you build up Peril. Build-up is temporarily slowed down by enemy Kills. At 100% Peril, Scrier's Gaze ends. Base Cooldown: 25 s"
T.psyker_combat_ability_stance = { values = { per = { "talent", "damage_per_stack", fmt = "pct" }, cap = { "buff", "psyker_overcharge_stance_damage", "max_stacks" } }, text = "Each second started counts, so the linger gives +{per} Damage per second spent, rounded up (max {cap} stacks). Overload protection lasts 1.5s after it ends." }

-- game: "+10% Cooldown Reduction on Abilities for you and Allies in Coherency. This is an augmented version of The Quickening."
T.psyker_cooldown_aura_improved = { values = { raw = { "buff", "psyker_aura_ability_cooldown", "stat_buffs", "combat_ability_resource_cost_per_use_modifier" }, base = { compute = function(r) return -r.raw end, fmt = "pct" } }, text = "Aura: lowers the cooldown cost of every Combat Ability use for you and Coherency allies. Replaces The Quickening's {base}." }

-- game: "+3% Damage for 10 s on Critical Attack. Stacks 5 times."
T.psyker_crits_empower_next_attack = { values = { dur = { "buff", "psyker_crits_empower_warp_buff", "duration", fmt = "sec" } }, text = "Counts critical weapon attacks, melee or ranged: one stack per critical attack, not per enemy cleaved. New stacks restart the {dur} timer. Works on all damage." }

-- game: "Critical Hits replenish 10% Toughness over 4 s. Critical Hits also grant +5% Movement Speed for 4 s, stacking 3 times."
T.psyker_crits_regen_toughness_movement_speed = { values = { t = { "talent", "toughness", fmt = "pct" }, s = { "talent", "seconds", fmt = "sec" } }, text = "Each crit hit adds a speed stack and restarts the {s} timer. The Toughness does not stack: more crits just restart the {t} over {s}." }

-- game: "Deal up to +20% Damage (increases as your Peril increases)."
T.psyker_damage_based_on_warp_charge = { values = { mx = { "talent", "max_damage" }, half = { compute = function(r) return r.mx * 0.5 end, fmt = "pct" } }, text = "Scales in a straight line with Peril: +{half} at 50% Peril. Applies to all your damage, not only Warp attacks." }

-- game: "+10% Damage Resistance, in addition, while at Critical Peril, and for 4 s afterwards, you are Stun Immune."
T.psyker_damage_resistance_stun_immunity = { values = { dur = { "talent", "duration", fmt = "sec" } }, text = "Critical Peril means 97% Peril or more. The Damage Resistance is always on. Stun Immunity needs Critical Peril, then lasts {dur} more after you drop below it." }

-- game: "While below Critical Peril, 25% of Damage Taken is converted into Peril."
T.psyker_damage_to_peril_conversion = { values = {}, text = "Peril from this stops at 97%, so it cannot make you Overload. Health and Toughness damage both count; Peril reduction talents shrink the Peril gained. Off at 97% Peril or more." }

-- game: "+20% Damage vs Ogryns and Monstrosities."
T.psyker_damage_vs_ogryns_and_monsters = { text = false }

-- game: "Venting Shriek decreases the Damage Dealt by enemies hit by 10% and increases their Damage Taken by 10% for 8 s."
T.psyker_discharge_damage_debuff = { text = false }

-- game: "A Critical Hit makes you count as Dodging against Ranged Attacks for 1 s."
T.psyker_dodge_after_crits = { values = {}, text = "Counts critical weapon attacks, melee or ranged. Each new crit restarts the timer. Only ranged attacks are dodged: it does not help against melee." }

-- game: "Killing an Elite or a Specialist Enemy applies 2 stack(s) of Soulblaze to nearby Enemies, causing Damage over time."
T.psyker_elite_kills_add_warpfire = { values = {}, text = "Hits every enemy within 4 m of the enemy that died. Only your own kills count. Sleeping Daemonhosts are skipped." }

-- game: "Kills have a 10% chance to Empower your next Blitz. Empowered Brain Rupture: 100% Peril Cost Reduction 50% Cast time Reduction +50% Damage Empowered Smite: +200% Damage 50% faster spread between enemies Empowered Assail: 100% Peril Cost Reduction. Base Damage increase from 125 to 150. Does not consume any charges."
T.psyker_empowered_ability = { values = {}, text = "Any kill you make rolls the chance. Empowered has no time limit and holds 1 charge (3 with Charged Up). Your next Brain Rupture, Smite or Assail uses it up." }

-- game: "Guaranteed chance to gain Empowered Psionics on Elite Kills."
T.psyker_empowered_ability_on_elite_kills = { values = { c = { "buff", "psyker_empowered_grenades_passive", "base_on_kill_proc_chance", fmt = "pct" } }, text = "Elites only: Specialist kills still use the normal {c} roll." }

-- game: "Using your Blitz while Empowered Psionics is active replenishes 20% Toughness to you and Allies in Coherency."
T.psyker_empowered_chain_lightnings_replenish_toughness_to_allies = { values = {}, text = "Triggers once per Empowered cast, not per enemy hit: Smite when you start channeling, Brain Rupture when it hits, Assail when thrown." }

-- game: "You can now hold up to 3 Stacks of Empowered Psionics."
T.psyker_empowered_grenades_increased_max_stacks = { values = {}, text = "You gain one charge per qualifying kill, up to the new cap. Each Empowered cast uses one charge." }

-- game: "Increases the chance to gain Empowered Psionics on Kill from 10% to 15%."
T.psyker_empowered_grenades_passive_improved = { values = { b = { "talent", "proc_chance_before", fmt = "pct" }, a = { "talent", "proc_chance_after", fmt = "pct" } }, text = "In the current code, kills still give Empowered Psionics at {b}. The {a} is tied to hits, and hits do not grant a charge. Overpowering Souls Elite kills skip the roll entirely." }

-- game: "+20% Damage to Force Staff's Primary Attacks after Fully Charged Force Staff Secondary Attacks. Lasts 5 s. +10% Damage to Force Staff's Secondary Attacks after Force Staff Primary Attack. Lasts 5 s."
T.psyker_force_staff_bonus = { values = {}, text = "Fully charged means more than 95% charge. Neither bonus stacks; repeats restart the timer. On Purgatus, a full flame charge gives the Primary bonus and any flame spray the Secondary one." }

-- game: "6% Warp-Damage Taken by victims of your Force Staff's Primary Attack. Max Stacks 5. Lasts 10 s."
T.psyker_force_staff_quick_attack_bonus = { values = {}, text = "Every enemy a Primary Attack hits gets a stack, and each new stack restarts the timer. The debuff sits on the enemy, so allies' Warp damage benefits too." }

-- game: "Unleash a torrent of Bio-Lightning - a fast, channelled attack that Locks to and Stuns an Enemy while dealing Damage. This spreads to nearby Enemies. Charge to increase Spread rate and Damage."
T.psyker_grenade_chain_lightning = { values = {}, text = "Taking Smite also gives a hidden bonus: +1 jump between enemies and a larger jump radius." }

-- game: "Throw swift, homing projectiles formed of psychic energy. Less effective versus Carapace Armoured Enemies."
T.psyker_grenade_throwing_knives = { values = {}, text = "Shards refill one at a time, each taking a full recharge period, not all at once." }

-- game: "Landing 5 Weakspot Hits grants your next Ranged Attack a guaranteed Critical. Can only trigger once per Attack."
T.psyker_guaranteed_crit_on_multiple_weakspot_hits = { values = {}, text = "Weakspot hits that deal damage count, one per attack (extra cleave or pierce targets do not). Stacks never expire. The guaranteed crit is spent on your next ranged attack, even if it misses." }

-- game: "Increase Effective Dodges by 1 and time considered Dodging by +50%."
T.psyker_improved_dodge = { text = false }

-- game: "+20% Damage for Brain Rupture, Smite, and Assail."
T.psyker_increased_blitz_damage = { text = false }

-- game: "Can store up to 6 Warp Charges."
T.psyker_increased_max_souls = { values = { d6 = { "buff", "psyker_souls_increase_damage", "lerped_stat_buffs", "damage", "max", fmt = "pct" }, n = { "buff", "psyker_souls", "max_stacks" }, m = { "buff", "psyker_souls_increased_max_stacks", "max_stacks" }, d4 = { compute = function(r) return r.d6 * r.n / r.m end, fmt = "pct" } }, text = "Each charge keeps its value, so {m} charges give +{d6} Damage (not {d4}) and a bigger cut to your next Combat Ability cooldown." }

-- game: "Increases Quell Speed by 30%."
T.psyker_increased_vent_speed = { text = false }

-- game: "+15% Damage on Warp-Attacks."
T.psyker_increased_warp_damage = { text = false }

-- game: "Killing an Enemy with Soulblaze restores 15% Toughness over 5 s and grants 5% Critical Hit Chance for the duration."
T.psyker_killing_enemy_with_warpfire_boosts = { values = { dur = { "buff", "psyker_killing_enemy_with_warpfire_boosts_boost_buff", "duration", fmt = "sec" } }, text = "Any enemy dying while it burns with Soulblaze counts, even if an ally killed it or it was another Psyker's Soulblaze. Repeats restart the {dur}; it does not stack." }

-- game: "+5% Damage to Warp Attacks for 10 s after a non-Warp based Kill. Stacks 5 times. +5% Damage to non-Warp Attacks for 10 s after a Warp based Kill. Stacks 5 times."
T.psyker_kills_stack_other_weapon_damage = { values = { d = { "buff", "psyker_cycle_stacking_non_warp_damage", "stat_buffs", "damage", fmt = "pct" } }, text = "Only your kills count. Note: each non-Warp stack is +{d} all damage but also -{d} Warp damage, so it does not help Warp attacks." }

-- game: "Increase the duration of Disrupt Destiny from 5 s to 10 s."
T.psyker_mark_increased_duration = { text = false }

-- game: "Maximum Precision Bonus stacks are increased from 15 to 25."
T.psyker_mark_increased_max_stacks = { text = false }

-- game: "Killing Enemies Marked by Disrupt Destiny have a 100% chance to instantly Quell 5% of your Peril."
T.psyker_mark_kills_can_vent = { text = false }

-- game: "Weakspot Kills grant 2 additional Stacks of Disrupt Destiny."
T.psyker_mark_weakspot_kills = { values = {}, text = "Only Weakspot kills on your Marked enemy count, not any enemy. That kill gives 3 stacks in total (1 + 2)." }

-- game: "10% Melee Attack Speed."
T.psyker_melee_attack_speed = { text = false }

-- game: "Melee Weakspot Kills Quell 10% Peril and Reduce further Peril Generation by 20% for 4 s."
T.psyker_melee_weaving = { values = { dur = { "talent", "duration", fmt = "sec" } }, text = "Only melee Weakspot kills count. Another one during the {dur} Quells again and restarts the timer." }

-- game: "Every second, Enemies within 40 m have a chance of being Marked. Killing a Marked Enemy Replenishes 25% Toughness over 2.5 s, grants +20% Movement Speed for 2.5 s, and adds a Precision Bonus for 5 s. Each Precision Bonus grants +1% Damage, +2% Critical Damage and +2.5% Weakspot Damage. Precision Bonus Stacks 15 times and when the duration ends, one stack is removed and the duration is refreshed."
T.psyker_new_mark_passive = { values = {}, text = "Only one enemy is Marked at a time, picked from enemies ahead of you in sight. After a Marked kill, the next Mark is the valid enemy nearest that kill. Hitting it, a Monstrosity or a Captain refreshes your Precision Bonus timer." }

-- game: "Scrier's Gaze now also increases your Movement Speed by +20% while active."
T.psyker_overcharge_increased_movement_speed = { values = {}, text = "Only while Scrier's Gaze is active, not during its lingering effect." }

-- game: "Scrier's Gaze now also reduces your Peril Generated by -20% and increases Quellling by +30% while active."
T.psyker_overcharge_reduced_warp_charge = { values = {}, text = "Only while Scrier's Gaze is active, not during its lingering effect." }

-- game: "Scrier's Gaze now also prevents overloading from Perils of the Warp, during its lingering effect."
T.psyker_overcharge_stance_infinite_casting = { values = {}, text = "Base Scrier's Gaze already protects you while active and for 1.5s after. This stretches that to 11.5s after (the 10s linger plus 1.5s)." }

-- game: "Weakspot Kills count as 1 s spent in Scrier's Gaze. For each second spent in Scrier's Gaze, you now also gain +1% Finesse Damage (+30% max) which lingers for 10 s after leaving Scrier's Gaze."
T.psyker_overcharge_weakspot_kill_bonuses = { values = {}, text = "Any Weakspot kill counts, melee or ranged. The extra seconds also raise the regular Damage bonus, still capped at 30." }

-- game: "Killing an Elite or Specialist Enemy gains you a Warp Charge for 25 s, stacking 4 time(s). Each Stack increases Base Damage by +4%. Your next Combat Ability spends all available Warp Charges to reduce the Cooldown of that Combat Ability by 7.5% per Warp Charge."
T.psyker_passive_souls_from_elite_kills = { values = { dur = { "buff", "psyker_souls", "duration", fmt = "sec" } }, text = "Only your own Elite or Specialist kills count. Each new charge restarts the {dur} timer; when it runs out you lose only one charge and the timer restarts." }

-- game: "-8% Peril Generation Reduction for each Warp Charge."
T.psyker_reduced_warp_charge_cost_and_venting_speed = { values = {}, text = "Counts the Warp Charges you hold right now, so the reduction fades as they expire or are spent by your Combat Ability." }

-- game: "30% Reload Speed while below 80% Peril. On Reload generate up to 15% Peril based on the Percentage of the Clip Restored."
T.psyker_reload_speed_warp_charge = { values = {}, text = "Above 80% Peril you get neither the faster reload nor the Peril from reloading. Force Staffs do not reload, so this is for guns." }

-- game: "Telekine Shield now holds up to 2 charges."
T.psyker_shield_extra_charge = { text = false }

-- game: "Telekine Shield has a 20% chance to Electrocute enemies that pass through it. Specialist enemies have a 100% chance to get Electrocuted but also damage the Telekine Shield."
T.psyker_shield_stun_passive = { values = { dur = { "buff", "psyker_stun_effect", "duration", fmt = "sec" } }, text = "Monstrosities are also always Electrocuted, without hurting the shield; only Specialists damage it. The shock lasts {dur}." }

-- game: "Venting Shriek now decreases Peril Generation by 1% for each Enemy hit, Stacking 25 times. Lasts 5 s."
T.psyker_shout_reduces_warp_charge_generation = { text = false }

-- game: "Unleashes a wave of warp energy that Staggers Enemies in front of you. Quells 50% Peril. Base Cooldown: 30 s This is an augmented version of Psykinetic's Wrath."
T.psyker_shout_vent_warp_charge = { values = { base = { compute = function(r) return 0.1 end, fmt = "pct" } }, text = "The base Psykinetic's Wrath Quells only {base}. Shriek power rises with your Peril when cast (up to double at 100%) and is weaker at long range." }

-- game: "All Attacks against Specialists, Elites and Monstrosities, have 100% chance on Hit to Brain Rupture the target. This cannot occur while at critical Peril, and has a Cooldown of 12 s."
T.psyker_smite_on_hit = { values = {}, text = "Any damaging hit on an enemy that survives it can trigger it: melee, ranged or Warp. Poxbursters do not. The free Brain Rupture aims at the head when it can." }

-- game: "Telekine Shield now forms a spherical shield which lasts 25 s, but the Cooldown is increased to 60 s."
T.psyker_sphere_shield = { text = false }

-- game: "When an Enemy dies while affected by your Soulblaze, nearby Enemies each gain up to 4 Stacks of Soulblaze. They cannot gain more stacks than the dying Enemy had."
T.psyker_spread_warpfire_on_kill = { values = { n = { "talent", "stacks" } }, text = "Range is 5 m. The pool is up to {n} stacks (no more than the dying enemy had), handed out a stack at a time across nearby enemies, not {n} each. Sleeping Daemonhosts are skipped." }

-- game: "-80% Passive Quelling, +2 Stamina, and +25% Toughness Replenishment."
T.psyker_stat_mix = { values = {}, text = "Passive Quelling is Peril dropping on its own while you are not generating it. Holding Quell is not slowed." }

-- game: NOT FOUND
T.psyker_throwing_knives_cast_speed = { values = { p = { "buff", "psyker_reduced_throwing_knife_cooldown", "stat_buffs", "grenade_ability_resource_regen_modifier", fmt = "pct" } }, text = "Assail shards recharge {p} faster." }

-- game: "Projectiles from Assail now pierce additional targets."
T.psyker_throwing_knives_piercing = { values = { p = { "buff", "psyker_throwing_knives_piercing", "stat_buffs", "psyker_smite_max_hit_mass_attack_modifier", fmt = "pct" } }, text = "Each shard can push through {p} more enemy bulk (hit mass) before it stops." }

-- game: "Melee Weakspot Kills restore 15% Toughness over 3 s. Successful Melee Attacks restore 2.5% Toughness instantly."
T.psyker_toughness_on_melee = { values = { t = { "talent", "toughness", fmt = "pct" }, dur = { "talent", "duration", fmt = "sec" } }, text = "The instant Toughness only counts the first enemy per swing. A Weakspot kill on any enemy in the swing gives the {t} over {dur} instead; repeats restart it." }

-- game: "Replenish 30% Toughness over 5 s on gaining Warp Charge. Gaining a new Warp Charge during this time resets the timer."
T.psyker_toughness_on_soul = { values = {}, text = "Also triggers when you gain a Warp Charge while already at the cap." }

-- game: "Replenish 4% Toughness for each 10% of Peril Quelled or Generated."
T.psyker_toughness_on_vent = { values = {}, text = "Note: Peril from Peril Equilibrium and Just a Dream also counts, since both raise Peril directly." }

-- game: "Replenish 7.5% Toughness on Warp Attack Kill."
T.psyker_toughness_on_warp_kill = { text = false }

-- game: "+5% Movement Speed. Your Movement Speed is not reduced while Quelling Peril or Reloading."
T.psyker_venting_improvements = { text = false }

-- game: "Up to +20% Rending on Warp-Attacks, based on Peril."
T.psyker_warp_attacks_rending = { values = { mx = { "talent", "rending" }, half = { compute = function(r) return r.mx * 0.5 end, fmt = "pct" } }, text = "Scales in a straight line with Peril: +{half} Rending at 50% Peril." }

-- game: "Gain Toughness Damage Reduction of +10% to +33% based on your current Peril."
T.psyker_warp_charge_reduces_toughness_damage_taken = { text = false }

-- game: "-40% Peril Generation. -30% Toughness Replenished."
T.psyker_warp_glass_cannon = { text = false }

-- game: "Killing an Enemy with Soulblaze has a 10% chance to grant you a Warp Charge."
T.psyker_warpfire_generate_souls = { values = {}, text = "Any enemy dying while it burns with Soulblaze counts, even if an ally killed it or it was another Psyker's Soulblaze." }

-- game: "Venting Shriek applies 1 - 6 Stack(s) of Soulblaze to targets Hit based on your current Peril."
T.psyker_warpfire_on_shout = { values = {}, text = "Stacks = your Peril at cast x 6, rounded up (min 1). Only enemies the Shriek hits; sleeping Daemonhosts are skipped." }

-- game: "While below 75% Peril, non-warp hits Generate 2% Peril."
T.psyker_weapon_attacks_peril_equilibrium = { values = {}, text = "Each enemy hit by your own non-Warp melee or ranged damage counts separately. This Peril ignores Peril reduction talents and never pushes you past 75%." }

return T
end)())

-- from ogryn_talents.lua
add_talents((function()
local T = {}

-- game: (paraphrase) Coherency Elite kills speed ability recovery. /abilities/bruiser
T.ogryn_ally_elite_kills_grant_cooldown = {
	text = "Another qualifying kill restarts the timer. It won't give you a second cooldown bonus. A Specialist only counts if it also counts as an Elite.",
}

-- game: NOT FOUND
T.ogryn_ally_movement_boost_on_ability = {
	text = "The game checks Coherency when you use your Combat Ability. Moving into range afterward won't pick up that boost.",
}

-- game: NOT FOUND
T.ogryn_big_box_of_hurt_more_bombs = { text = false }

-- game: NOT FOUND
T.ogryn_blo_ally_ranged_buffs = {
	text = "The game checks who's in Coherency when the free shot fires. You don't have to hit anything.",
}

-- game: NOT FOUND
T.ogryn_blo_melee = {
	text = "A swing earns at most one stack, even on multiple kills. Your next shot clears the bonus, including a free Leadbelcher shot.",
}

-- game: NOT FOUND
T.ogryn_blo_wield_speed = {
	values = {
		each = { "talent", "fire_rate", fmt = "pct" },
		cap = { "buff", "ogryn_blo_stacking_buff", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} fire rate. The bonus follows your current stacks and disappears when they expire.",
}

-- game: (paraphrase) Perfect Blocks stop melee attacks and boost the next attack. /abilities/unbreakable
T.ogryn_block_all_attacks = {
	values = { dur = { "buff", "ogryn_block_all_attacks_perfect_damage_boost", "duration", fmt = "sec" } },
	text = "The bonus expires after {dur}. Another Perfect Block resets that timer without stacking. Your next swing spends it even if you miss.",
}

-- game: (paraphrase) Blocks and pushes taunt. /abilities/attention-seeker
T.ogryn_blocking_ranged_taunts = {
	text = "Monstrosities ignore this Taunt. Blocking or pushing an enemy that's already taunted won't refresh the timer.",
}

-- game: (paraphrase) Push Stagger bonus with a cooldown. /abilities/no-pushover
T.ogryn_blocking_reduces_push_cost = {
	text = "A push that hits nothing can still start the cooldown.",
}

-- game: (paraphrase) The thrown box releases grenades on impact. /abilities/bombs-away
T.ogryn_box_explodes = { text = false }

-- game: (paraphrase) Bracing or firing grants resistance. /abilities/mobile-emplacement
T.ogryn_bracing_reduces_damage_taken = {
	text = "The game still counts you as shooting for half a second after you stop firing.",
}

-- game: (paraphrase) Feel No Pain stacks grant replenishment and resistance, fall on damage and regenerate. /abilities/feel-no-pain
T.ogryn_carapace_armor = {
	text = "The damage reduction applies to Toughness. Blocked hits cost no stacks. A hit absorbed by Toughness can cost a stack, but you can lose at most one per second.",
}

-- game: NOT FOUND
T.ogryn_carapace_armor_add_stack_on_push = {
	text = "Your push has to hit. Hitting several enemies with the same push still counts once.",
}

-- game: NOT FOUND
T.ogryn_carapace_armor_more_toughness = {
	values = {
		each = { "talent", "toughness_regen", fmt = "pct" },
		cap = { "buff", "ogryn_carapace_armor_child", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "At full stacks, this adds another {total} Toughness Replenishment on top of Feel No Pain's usual bonus.",
}

-- game: (paraphrase) Low stacks trigger knockback and a Toughness refill. /abilities/pained-outburst
T.ogryn_carapace_armor_trigger_on_zero_stacks = {
	text = "The Toughness refill won't save you from a hit that knocks you down.",
}

-- game: (paraphrase) Indomitable inflicts Bleed. /abilities/pulverise
T.ogryn_charge_applies_bleed = {
	text = "Each enemy can get Bleed only once per charge, even if you catch it again.",
}

-- game: NOT FOUND
T.ogryn_charge_toughness = {
	text = "Only hits from the charge itself count. The game checks that you're still charging when the hit lands.",
}

-- game: (paraphrase) Charge hits grant stacking damage. /abilities/trample
T.ogryn_charge_trample = {
	values = {
		each = { "talent", "damage", fmt = "pct" },
		cap = { "talent", "stack", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} damage. Each new stack refreshes the timer for all of them.",
}

-- game: NOT FOUND
T.ogryn_corruption_resistance = { text = false }

-- game: NOT FOUND
T.ogryn_crit_damage_increase = { text = false }

-- game: (paraphrase) Elite or Specialist kills grant temporary resistance. /abilities/strongman
T.ogryn_damage_reduction_after_elite_kill = {
	text = "Both melee and ranged kills qualify.",
}

-- game: (paraphrase) High Stamina grants resistance. /abilities/pumped-up
T.ogryn_damage_reduction_on_high_stamina = {
	text = "Exactly at the threshold, the bonus is off. It checks your current share of Stamina, so adding more bars won't change the percentage needed.",
}

-- game: NOT FOUND
T.ogryn_damage_taken_by_all_increases_strength_tdr = {
	text = "Your own damage taken counts too. For a teammate's hit, the game checks Coherency when the damage lands.",
}

-- game: NOT FOUND
T.ogryn_damage_vs_suppressed_coherency = {
	text = "Only you get the extra Suppression. The damage bonus is shared.",
}

-- game: NOT FOUND
T.ogryn_drain_stamina_for_handling = {
	text = "Reloading pauses the drain. At zero Stamina you lose the handling bonuses even if you stay braced.",
}

-- game: NOT FOUND
T.ogryn_explosions_burn = {
	text = "At the Burn cap, another qualifying explosion refreshes Burn. The power maul blast is excluded.",
}

-- game: NOT FOUND
T.ogryn_free_reload_after_ability = {
	text = "You don't need to use your Combat Ability or score a kill.",
}

-- game: (paraphrase) Charging scales damage and Impact. /abilities/crunch
T.ogryn_fully_charged_attacks_gain_damage_and_stagger = {
	text = "Letting the swing release automatically fills any missing charge stacks. The swing spends them even on a miss.",
}

-- game: (paraphrase) Large blast with stronger central damage. /abilities/frag-bomb
T.ogryn_grenade_frag = { text = false }

-- game: (paraphrase) Rocks regenerate up to a cap. /abilities/big-friendly-rock
T.ogryn_grenade_friend_rock = {
	text = "Grenade pickups won't refill your rocks. The timer only runs while you're missing a rock.",
}

-- game: (paraphrase) Melee inflicts Bleed, more on heavies. /abilities/batter
T.ogryn_heavy_bleeds = {
	text = "Each enemy you damage and leave alive can Bleed, so one swing can affect a whole group.",
}

-- game: NOT FOUND
T.ogryn_heavy_hitter_cleave = {
	values = {
		each = { "talent", "cleave", fmt = "pct" },
		cap = { "buff", "ogryn_heavy_hitter_damage_effect", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} Cleave. It rises with your current Heavy Hitter stacks and falls with them.",
}

-- game: (paraphrase) Full Heavy Hitter stacks grant Attack Speed. /abilities/just-getting-started
T.ogryn_heavy_hitter_max_stacks_improves_attack_speed = {
	text = "The speed boost ends as soon as you drop below full Heavy Hitter stacks.",
}

-- game: (paraphrase) Heavy Hitter builds Toughness recovery on melee kills. /abilities/unstoppable
T.ogryn_heavy_hitter_max_stacks_improves_toughness = {
	values = {
		each = { "talent", "melee_toughness", fmt = "pct" },
		cap = { "buff", "ogryn_heavy_hitter_damage_effect", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "You regain up to {total} more Toughness from melee kills. Each stack helps, even before you reach the maximum.",
}

-- game: NOT FOUND
T.ogryn_heavy_hitter_stagger = {
	values = {
		each = { "talent", "impact", fmt = "pct" },
		cap = { "buff", "ogryn_heavy_hitter_damage_effect", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} Impact. It scales with your current Heavy Hitter stacks.",
}

-- game: NOT FOUND
T.ogryn_heavy_hitter_tdr = {
	values = {
		each = { "talent", "toughness_damage_reduction", fmt = "pct" },
		cap = { "buff", "ogryn_heavy_hitter_damage_effect", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max {total} Toughness Damage Reduction. The bonus grows with each Heavy Hitter stack.",
}

-- game: (paraphrase) Bigger explosion radius. /abilities/big-boom
T.ogryn_increase_explosion_radius = { text = false }

-- game: NOT FOUND
T.ogryn_increased_ammo_reserve = {
	text = "The extra capacity goes into reserve. Your magazine stays the same size.",
}

-- game: (paraphrase) Faster Coherency Toughness regeneration. /abilities/lynchpin
T.ogryn_increased_coherency_toughness = { text = false }

-- game: NOT FOUND
T.ogryn_kills_grant_crit_chance = {
	values = {
		each = { "talent", "crit_chance", fmt = "pct" },
		cap = { "talent", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} Crit Chance. Melee and ranged kills both count. Each new stack refreshes the timer.",
}

-- game: NOT FOUND
T.ogryn_knocked_allies_grant_damage_reduction = {
	text = "Each nearby teammate who needs help counts separately. The bonus drops as they recover or move out of range.",
}

-- game: NOT FOUND
T.ogryn_leadbelcher_cooldown_reduction = {
	text = "The free shot triggers this when you fire. It can miss and still count.",
}

-- game: NOT FOUND
T.ogryn_leadbelcher_crits = { text = false }

-- game: NOT FOUND
T.ogryn_leadbelcher_no_ammo_chance = {
	values = {
		each = { "talent", "ranged_damage", fmt = "pct" },
		cap = { "talent", "stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} ranged damage. A new ranged kill refreshes the stack timer. A free shot by itself doesn't earn a stack.",
}

-- game: (paraphrase) Longer Bull Rush with speed bonuses. /abilities/indomitable
T.ogryn_longer_charge = { text = false }

-- game: NOT FOUND
T.ogryn_melee_attacks_give_mtdr = {
	text = "You earn one stack per swing that connects, even if it hits a crowd. The next melee hit you take clears the stacks together.",
}

-- game: NOT FOUND
T.ogryn_melee_damage_after_heavy = {
	text = "The game checks at the end of the heavy swing. You have to hit something, so a miss won't start the bonus.",
}

-- game: NOT FOUND
T.ogryn_melee_damage_coherency_improved = { text = false }

-- game: NOT FOUND
T.ogryn_melee_improves_ranged = {
	values = {
		each = { "talent", "damage", fmt = "pct" },
		cap = { "talent", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} ranged damage. Each new melee kill refreshes the timer on the existing stacks.",
}

-- game: (paraphrase) Melee Impact and Stamina on Stagger. /abilities/slam
T.ogryn_melee_stagger = {
	text = "A push that actually Staggers an enemy can also restore Stamina.",
}

-- game: (paraphrase) Each target hit boosts the next melee attack. /abilities/furious
T.ogryn_more_hits_more_damage = {
	text = "Only the last swing counts, up to 10 enemies. A miss leaves your next swing with no bonus.",
}

-- game: NOT FOUND
T.ogryn_movement_speed_after_ranged_kills = { text = false }

-- game: (paraphrase) Multi-target swings restore Toughness, more on heavies. /abilities/the-best-defence
T.ogryn_multi_heavy_toughness = {
	text = "You get one refill when the swing ends. Hitting a third enemy won't give you another refill. Note: the same swing can't trigger Smash 'Em.",
}

-- game: NOT FOUND
T.ogryn_multi_hits_grant_reload_speed = {
	values = {
		n = { "talent", "multi_hit", fmt = "num" },
	},
	text = "Melee hits count too. Hit {n} different targets within half a second. The bonus has no timer and lasts until you finish your next reload.",
}

-- game: (paraphrase) Resistance per nearby bleeding enemy. /abilities/delight-in-destruction
T.ogryn_nearby_bleeds_reduce_damage_taken = {
	text = "The game checks melee range once a second. Each bleeding enemy counts once, regardless of who applied Bleed or how many stacks it has.",
}

-- game: (paraphrase) Offense and defense against listed Ogryn enemies. /abilities/heavyweight
T.ogryn_ogryn_killer = { text = false }

-- game: (paraphrase) Melee builds damage stacks, heavies build more. /abilities/heavy-hitter
T.ogryn_passive_heavy_hitter = {
	values = {
		each = { "talent", "damage", fmt = "pct" },
		cap = { "talent", "stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} melee damage. Only the first target of a swing counts. Pushes don't count. New stacks refresh the timer.",
}

-- game: NOT FOUND
T.ogryn_protect_allies = {
	text = "An ally's Toughness breaking at any distance triggers this. Your own break doesn't. Further breaks refresh the effect. The cooldown starts when it ends. Revive bonuses trigger separately when an ally falls.",
}

-- game: NOT FOUND
T.ogryn_pushing_applies_brittleness = {
	values = {
		each = { "buff", "rending_debuff", "stat_buffs", "rending_multiplier", fmt = "pct" },
		dur = { "buff", "rending_debuff", "duration", fmt = "sec" },
		cap = { "buff", "rending_debuff", "max_stacks", fmt = "num" },
	},
	text = "Each stack adds {each} Brittleness for {dur}. Further stacks refresh the timer. All sources share a limit of {cap} stacks per enemy.",
}

-- game: NOT FOUND
T.ogryn_ranged_damage_immunity = {
	text = "The ranged hit that triggers this still deals damage. The cooldown starts when the protection ends.",
}

-- game: NOT FOUND
T.ogryn_ranged_improves_melee = {
	text = "The shot that empties your magazine triggers the bonus even on a miss.",
}

-- game: NOT FOUND
T.ogryn_ranged_stance_toughness_regen = {
	text = "The shot can miss and still restore Toughness. Hitting several enemies with it won't give extra refills.",
}

-- game: NOT FOUND
T.ogryn_reload_speed_on_empty = {
	text = "The game checks the magazine before you start reloading. Running low isn't enough. You can still have ammo in reserve.",
}

-- game: NOT FOUND
T.ogryn_reloading_grants_damage = {
	text = "A partial reload counts too. You don't need to empty the magazine first.",
}

-- game: (paraphrase) Elite kills grant temporary Rending. /abilities/dominate
T.ogryn_rending_on_elite_kills = {
	text = "Both melee and ranged Elite kills count. A Specialist without the Elite tag won't trigger it.",
}

-- game: NOT FOUND
T.ogryn_replenish_rock_on_miss = {
	text = "The game checks when the rock finishes its flight. A Weakspot hit can return the rock too, even though it hit an enemy.",
}

-- game: (paraphrase) Dodging or taking a hit grants temporary damage. /abilities/payback-time
T.ogryn_revenge_damage = {
	text = "A melee hit absorbed by Toughness counts. Triggering this again restarts the timer without stacking damage.",
}

-- game: (paraphrase) Single-target swings restore Toughness, more on heavies. /abilities/smash-em
T.ogryn_single_heavy_toughness = {
	text = "The game waits until your swing ends. If it catches a second enemy, you lose this refill. Note: that swing can trigger The Best Defence instead.",
}

-- game: NOT FOUND
T.ogryn_special_ammo = { text = false }

-- game: (paraphrase) Barrage adds ranged damage and Rending. /abilities/hail-of-fire
T.ogryn_special_ammo_armor_pen = { text = false }

-- game: NOT FOUND
T.ogryn_special_ammo_fire_shots = {
	text = "Several pellets from one shot can apply Burn only once to the same enemy. Each different enemy can Burn. At the cap, another hit refreshes Burn.",
}

-- game: NOT FOUND
T.ogryn_stacking_attack_speed = {
	values = {
		each = { "talent", "attack_speed", fmt = "pct" },
		cap = { "talent", "stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.cap end, fmt = "pct" },
	},
	text = "Max +{total} melee Attack Speed. The second swing that connects earns the first stack. A miss resets the chain. New stacks refresh the timer.",
}

-- game: (paraphrase) Melee Stagger increases melee damage taken. /abilities/hard-knocks
T.ogryn_staggering_increases_damage = {
	text = "A push counts if it leaves the enemy Staggered. Teammates also get the melee bonus. Another application refreshes the timer without stacking.",
}

-- game: (paraphrase) Melee damage makes the target vulnerable. /abilities/soften-them-up
T.ogryn_targets_recieve_damage_taken_increase_debuff = {
	text = "Your first damaging melee hit sets up later hits from the whole team. Another qualifying hit refreshes the timer without stacking the bonus.",
}

-- game: NOT FOUND
T.ogryn_taunt_damage_taken_increase = {
	values = {
		dur = { "buff", "ogryn_taunt_increased_damage_taken_buff", "duration", fmt = "sec" },
	},
	text = "Enemies hit by the shout, including Monstrosities, take extra damage for {dur}. Another shout refreshes the timer. Taunts from blocks or pushes don't apply it.",
}

-- game: (paraphrase) Taunt pulses refill Toughness immediately and over time. /abilities/no-pain
T.ogryn_taunt_restore_toughness = {
	values = {
		dur = { "buff", "ogryn_taunt_restore_toughness_over_time", "duration", fmt = "num" },
	},
	text = "The instant refill works even if the shout hits nobody. The gradual refill lasts {dur} seconds.",
}

-- game: (paraphrase) Area Taunt with two repeats. /abilities/loyal-protector
T.ogryn_taunt_shout = { text = false }

-- game: (paraphrase) Stagger restores Loyal Protector cooldown. /abilities/go-again
T.ogryn_taunt_staggers_reduce_cooldown = {
	text = "Melee Staggers and pushes count. Ranged Staggers don't. After one trigger, further Staggers within 0.1s give no extra cooldown.",
}

-- game: NOT FOUND
T.ogryn_toughness_on_low_health = {
	text = "The bonus starts only below the Health threshold. At exactly that percentage it's off.",
}

-- game: (paraphrase) Coherency increases Toughness replenishment. /abilities/stay-close
T.ogryn_toughness_regen_aura = { text = false }

-- game: (paraphrase) Bracing or shooting restores Toughness. /abilities/steady-grip
T.ogryn_toughness_while_bracing = {
	text = "The game still counts you as shooting for half a second after you stop firing.",
}

-- game: NOT FOUND
T.ogryn_weakspot_damage = {
	text = "Only melee weakspot hits benefit."
}

-- game: NOT FOUND
T.ogryn_wield_speed_increase = { text = false }

-- game: NOT FOUND
T.ogryn_windup_is_uninterruptible = {
	text = "The protection lasts through the windup and ends when you release the swing.",
}

-- game: NOT FOUND
T.ogryn_windup_reduces_damage_taken = {
	text = "The reduction ends when the windup ends. It doesn't cover the follow-through.",
}

return T
end)())

-- from adamant_talents.lua
add_talents((function()
local T = {}

-- game: "+25% Ammo Capacity."
T.adamant_ammo_belt = {
	values = {},
	text = "Your magazine stays the same size. Only spare ammo increases.",
}

-- game: "... gain +30% Suppression Dealt, +30% Impact, -25% Recoil as well as are Immune to Stun, Slowdown, and Suppression."
T.adamant_area_buff_drone_improved = {
	values = {},
	text = "Overlapping fields give you this bonus only once.",
}

-- game: NOT FOUND
T.adamant_armor = { text = false }

-- game: "... During the Bash you count as Blocking."
T.adamant_charge = {
	values = {},
	text = "During the charge you block ranged attacks and count as dodging Hound pounces and Trapper nets. The damage and Impact bonuses start when the charge ends.",
}

-- game: NOT FOUND
T.adamant_charge_cooldown_reduction = {
	values = {},
	text = "Only direct hits from the charge reduce the cooldown.",
}

-- game: NOT FOUND
T.adamant_charge_longer_distance = { text = false }

-- game: NOT FOUND
T.adamant_charge_toughness = {
	values = {},
	text = "Each Elite, Specialist or Monstrosity counts once per charge. You get both Stamina and Toughness when the charge ends.",
}

-- game: NOT FOUND
T.adamant_cleave_after_push = {
	values = {},
	text = "The push has to hit an enemy. The Cleave bonus starts when the push ends.",
}

-- game: NOT FOUND
T.adamant_clip_size = {
	values = {},
	text = "Your magazine holds more rounds. Your ammo reserve stays the same.",
}

-- game: NOT FOUND
T.adamant_close_kills_restore_toughness = {
	values = {},
	text = "Shooting an enemy at close range counts too. You don't need a melee kill.",
}

-- game: "Your Cyber-Mastiff counts towards unit Coherency. In addition, you and Allies in Coherency gain additional +7.5% Toughness Damage Reduction."
T.adamant_companion_coherency = {
	values = {},
	text = "Note: Extra copies of the aura don't stack.",
}

-- game: NOT FOUND
T.adamant_companion_focus_elite = {
	values = {},
	text = "Your dog gets the bonus against both Elites and Specialists, even without a pin.",
}

-- game: NOT FOUND
T.adamant_companion_focus_ranged = {
	values = {},
	text = "The enemy's type determines the bonus. A ranged enemy still qualifies at point-blank range.",
}

-- game: NOT FOUND
T.adamant_crit_chance_on_kill = {
	values = {
		per = { "buff", "adamant_crit_chance_on_kill_effect", "stat_buffs", "critical_strike_chance" },
		n = { "buff", "adamant_crit_chance_on_kill_effect", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max +{total} Crit Chance. Melee and ranged kills both count. Each kill refreshes all stacks.",
}

-- game: NOT FOUND
T.adamant_crits_rend = {
	values = {},
	text = "Only ranged Crits get the extra Rending.",
}

-- game: NOT FOUND
T.adamant_damage_after_reloading = {
	values = {},
	text = "Reloading again refreshes the bonus. Switching to melee gives your swings no extra damage.",
}

-- game: NOT FOUND
T.adamant_damage_reduction_after_elite_kill = {
	values = {},
	text = "Your melee and ranged kills both count. Another qualifying kill refreshes the protection.",
}

-- game: NOT FOUND
T.adamant_damage_vs_staggered_aura = {
	values = {},
	text = "Note: Enemies marked by the melee Weakspot talent count even if they stay on their feet.",
}

-- game: NOT FOUND
T.adamant_damage_vs_suppressed = {
	values = {},
	text = "Note: You get the bonus even if a teammate caused the Suppression.",
}

-- game: "... You also replenish charges of your Blitz Ability depending on the one chosen. ..."
T.adamant_disable_companion = {
	values = {},
	text = "Grenades and mines recharge one at a time. At full stock, the timer resets.",
}

-- game: NOT FOUND
T.adamant_dodge_grants_damage = {
	values = {},
	text = "A successful dodge boosts both melee and ranged damage. Another successful dodge refreshes the bonus.",
}

-- game: NOT FOUND
T.adamant_dodge_improvement = {
	values = {},
	text = "Your dodge distance stays the same.",
}

-- game: NOT FOUND
T.adamant_dog_applies_brittleness = {
	values = {},
	text = "The initial pounce applies Brittleness. Holding the enemy down adds no further stacks.",
}

-- game: NOT FOUND
T.adamant_dog_attacks_electrocute = {
	values = {},
	text = "Another pounce refreshes the shock on that enemy. The shocks don't stack.",
}

-- game: NOT FOUND
T.adamant_dog_damage_after_ability = {
	values = {},
	text = "Using your Combat Ability triggers the bonus even if your dog has nobody pinned.",
}

-- game: NOT FOUND
T.adamant_dog_pounces_bleed_nearby = {
	values = {},
	text = "Pounces on Ogryns and Monstrosities can trigger the Bleed too.",
}

-- game: NOT FOUND
T.adamant_drone_buff_talent = {
	values = {},
	text = "The Attack Speed bonus applies to both melee and ranged attacks. Overlapping fields don't stack.",
}

-- game: NOT FOUND
T.adamant_drone_debuff_talent = {
	values = {},
	text = "The field weakens enemy melee attacks. It leaves their ranged damage unchanged.",
}

-- game: NOT FOUND
T.adamant_elite_special_kills_offensive_boost = {
	values = {},
	text = "Melee and ranged kills both work. Another qualifying kill refreshes damage and movement speed together.",
}

-- game: NOT FOUND
T.adamant_elite_special_kills_reload_speed = {
	values = {},
	text = "You can save the bonus until you finish reloading. Several kills still give you just one faster reload.",
}

-- game: NOT FOUND
T.adamant_elite_special_kills_replenish_toughness = {
	values = {},
	text = "Each Elite or Specialist kill starts a separate recovery. They can overlap.",
}

-- game: "Periodically mark Elites, Specialists and Bosses for Mercy Sanction. Killing a marked enemy replenishes 15% Toughness. ..."
T.adamant_execution_order = {
	values = {},
	text = "Look toward your target. The search checks line of sight up to 40 m ahead. Captains and Monstrosities can be marked without the usual wait.",
}

-- game: NOT FOUND
T.adamant_execution_order_cdr = {
	values = {},
	text = "The cooldown drops once per second. Another marked kill refreshes the timer without speeding up the ticks.",
}

-- game: NOT FOUND
T.adamant_execution_order_crit = {
	values = {},
	text = "Another marked kill refreshes Crit Chance and Crit Damage together. Neither bonus stacks.",
}

-- game: NOT FOUND
T.adamant_execution_order_permastack = {
	values = {
		per = { "buff", "adamant_execution_order_permastack", "stat_buffs", "damage_vs_monsters" },
		n = { "buff", "adamant_execution_order_permastack", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max +{total} damage against Monstrosities.",
}

-- game: NOT FOUND
T.adamant_execution_order_rending = {
	values = {},
	text = "The Rending works with both weapons. Another marked kill refreshes it without adding a stack.",
}

-- game: NOT FOUND
T.adamant_first_melee_hit_increased_damage = {
	values = {},
	text = "Only the first enemy you hit in each swing gets the extra damage and Impact. Missing a swing saves no extra bonus.",
}

-- game: "Staggering Hits and Blocked Attacks grant Stacks of Forceful. ... Remove stack on damage taken."
T.adamant_forceful = {
	values = {},
	text = "Only Staggering the first enemy hit grants a stack. Your dog's hits don't count. Unblocked hits can cost you at most one stack every 0.25s.",
}

-- game: NOT FOUND
T.adamant_forceful_ability_damage = {
	values = {
		per = { "buff", "adamant_forceful_strength_stacks", "stat_buffs", "power_level_modifier" },
		n = { "buff", "adamant_forceful_strength_stacks", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max +{total} Strength at {n} stacks. Using your Combat Ability again can add stacks without restarting the timer.",
}

-- game: NOT FOUND
T.adamant_forceful_offensive = { text = false }

-- game: NOT FOUND
T.adamant_forceful_stagger_on_low_high = {
	values = {},
	text = "Starting with no stacks doesn't trigger the effect.",
}

-- game: NOT FOUND
T.adamant_forceful_stun_immune_and_block_all = {
	values = {},
	text = "You need a perfect block to stop unblockable attacks. You also ignore slowdowns while the bonus lasts.",
}

-- game: NOT FOUND
T.adamant_forceful_toughness_regen_per_stack = {
	values = {
		per = { "talent", "toughness" },
		n = { "buff", "adamant_forceful_stacks", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "At full stacks you restore {total} of your maximum Toughness each second.",
}

-- game: "Throw an Arbites Grenade that explodes after a short delay. 4 Max Grenades."
T.adamant_grenade_improved = { text = false }

-- game: NOT FOUND
T.adamant_heavy_attacks_increase_damage = {
	values = {},
	text = "The heavy attack must connect. The bonus starts after the swing ends and also boosts ranged damage.",
}

-- game: NOT FOUND
T.adamant_hitting_multiple_gives_tdr = {
	values = {},
	text = "Hit enough enemies in a single attack. Separate attacks don't add up, and extra targets in that attack give no extra stacks.",
}

-- game: NOT FOUND
T.adamant_increased_damage_to_high_health = {
	values = {
		hp = { "talent", "health", fmt = "pct" },
	},
	text = "The enemy must be above {hp} Health. Exactly {hp} is already too low.",
}

-- game: NOT FOUND
T.adamant_limit_dmg_taken_from_hits = {
	values = {},
	text = "The cap doesn't limit Toughness damage.",
}

-- game: NOT FOUND
T.adamant_melee_attacks_on_staggered_rend = {
	values = {},
	text = "Note: The melee Weakspot talent lets you get this Rending even when the enemy resists Stagger.",
}

-- game: NOT FOUND
T.adamant_melee_weakspot_hits_count_as_stagger = {
	values = {},
	text = "Another melee Weakspot hit refreshes the effect. It lets Stagger bonuses apply without interrupting the enemy's attack.",
}

-- game: "+20% Damage to Ogryns and Monstrosities."
T.adamant_monster_hunter = { text = false }

-- game: NOT FOUND
T.adamant_movement_speed_on_block = {
	values = {},
	text = "Landing a ranged hit triggers the speed boost. You don't need to block.",
}

-- game: NOT FOUND
T.adamant_multiple_hits_attack_speed = {
	values = {},
	text = "You have to hit enough enemies in one melee swing. Hitting one enemy repeatedly won't build toward the bonus.",
}

-- game: NOT FOUND
T.adamant_perfect_block_damage_boost = {
	values = {},
	text = "The Block Cost reduction is always active. Another perfect block refreshes both temporary bonuses without stacking them.",
}

-- game: NOT FOUND
T.adamant_pinning_dog_bonus_moving_towards = {
	values = {},
	text = "Your dog's pounce triggers the bonus even if you're standing still or moving away.",
}

-- game: NOT FOUND
T.adamant_pinning_dog_elite_damage = {
	values = {},
	text = "Kill the Elite or Specialist while your dog still has it pinned. A kill after the dog lets go is too late.",
}

-- game: NOT FOUND
T.adamant_pinning_dog_kills_buff_allies = {
	values = {},
	text = "You need the killing blow while your dog holds the enemy. Allies in Coherency at that moment get the Toughness recovery over time.",
}

-- game: "+25 Toughness."
T.adamant_plasteel_plates = { text = false }

-- game: NOT FOUND
T.adamant_ranged_damage_on_melee_stagger = {
	values = {},
	text = "A push that Staggers an enemy counts too. Staggering an enemy with gunfire won't trigger the bonus.",
}

-- game: "+20% Corruption Resistance and +75% Reduced Damage Taken from Toxic Gas."
T.adamant_rebreather = { text = false }

-- game: NOT FOUND
T.adamant_reload_speed_aura = {
	values = {},
	text = "Note: Multiple copies of this aura give the same reload bonus as one.",
}

-- game: "On Block, replenish 15% Toughness over 3 s. On Perfect Block, instantly replenish 10% Toughness. 1 s Cooldown."
T.adamant_shield_plates = {
	values = {},
	text = "Ordinary blocks can refresh the recovery over time while the perfect block bonus is on cooldown.",
}

-- game: "Throw a Voltaic Shock Mine that activates as it lands. For 15 s it will Electrocute all enemies within 3 m."
T.adamant_shock_mine = {
	values = {},
	text = "The mine skips enemies that are already electrocuted when it checks for targets.",
}

-- game: NOT FOUND
T.adamant_sprinting_sliding = {
	values = {},
	text = "The sprint boost starts when your slide ends.",
}

-- game: NOT FOUND
T.adamant_stacking_damage = {
	values = {
		per = { "buff", "adamant_stacking_damage_buff", "stat_buffs", "damage" },
		n = { "buff", "adamant_stacking_damage_buff", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max +{total} damage. Only the first enemy hit per attack adds a stack. New stacks refresh the whole bonus.",
}

-- game: NOT FOUND
T.adamant_stacking_weakspot_strength = {
	values = {
		per = { "buff", "adamant_stacking_weakspot_strength_buff", "stat_buffs", "weakspot_power_level_modifier" },
		n = { "buff", "adamant_stacking_weakspot_strength_buff", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max +{total} Weakspot Strength. Each Weakspot hit counts, even past the first target. New stacks refresh the timer.",
}

-- game: NOT FOUND
T.adamant_staggered_enemies_deal_less_damage = {
	values = {},
	text = "Another qualifying Stagger refreshes the timer. The damage penalty doesn't stack.",
}

-- game: NOT FOUND
T.adamant_staggering_enemies_take_more_damage = {
	values = {},
	text = "A push that Staggers counts. Note: Teammates also deal more melee damage to that enemy. Ranged attacks get no bonus.",
}

-- game: NOT FOUND
T.adamant_staggers_reduce_damage_taken = {
	values = {},
	text = "Monstrosities count like Ogryns. Taking a melee hit ends the protection early. A ranged hit doesn't.",
}

-- game: "Replenish 7.5% Toughness on Staggering Melee Attack."
T.adamant_staggers_replenish_toughness = {
	values = {},
	text = "Only a Stagger on the first enemy hit by your melee swing counts. Staggering more enemies gives no extra Toughness.",
}

-- game: NOT FOUND
T.adamant_stamina_spent_replenish_toughness = {
	values = {},
	text = "Extra Stamina spent carries over toward the next trigger. A drop in maximum Stamina doesn't count as spending it.",
}

-- game: "Enter the Castigator's Stance for 10 s ... but you cannot Sprint. On activation, you replenish all Toughness."
T.adamant_stance = {
	values = {
		dur = { "buff", "adamant_hunt_stance_linger_dr", "duration", fmt = "sec" },
	},
	text = "Damage reduction lasts another {dur} after the stance ends.",
}

-- game: NOT FOUND
T.adamant_stance_dog_bloodlust = {
	values = {},
	text = "Using your Combat Ability triggers the bonus. Your dog doesn't need to pin or kill an enemy first.",
}

-- game: NOT FOUND
T.adamant_stance_elite_kills_stack_damage = {
	values = {
		per = { "buff", "adamant_hunt_stance_damage", "stat_buffs", "damage" },
		n = { "buff", "adamant_hunt_stance_damage", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Max +{total} damage. Each qualifying kill refreshes all stacks.",
}

-- game: NOT FOUND
T.adamant_stance_ranged_kills_transfer_ammo = {
	values = {},
	text = "The transfer is based on full magazine capacity and stops when the magazine fills.",
}

-- game: "Ranged Attacks grant stacks of Melee Justice for each Enemy Hit (max 20), Weakspot hits grant 3 stacks. ..."
T.adamant_terminus_warrant = {
	values = {},
	text = "A shot can earn stacks from several enemies, but hitting the same enemy several times with that shot counts once.",
}

-- game: NOT FOUND
T.adamant_terminus_warrant_cdr = {
	values = {},
	text = "Swap at full stacks in either direction. The cooldown drops once per second. Triggering it again refreshes the timer.",
}

-- game: NOT FOUND
T.adamant_terminus_warrant_improved_combined = {
	values = {},
	text = "Full stacks in either direction give the combined bonus. You can't double it by swapping back.",
}

-- game: NOT FOUND
T.adamant_terminus_warrant_support = {
	values = {
		per = { "talent", "toughness" },
		n = { "buff", "adamant_terminus_warrant_melee", "max_stacks" },
		total = { compute = function(r) return r.per * r.n end, fmt = "pct" },
	},
	text = "Swapping in either direction at full stacks restores {total} Toughness.",
}

-- game: NOT FOUND
T.adamant_toughness_regen_near_companion = {
	values = {},
	text = "Only your own dog counts. Recovery stops while you're disabled, even with your dog nearby.",
}

-- game: "Cause an Explosion at your Cyber-Mastiff's Location. Staggering and Electrocuting nearby Enemies. 2 Charges. 50 s Cooldown."
T.adamant_whistle = {
	values = {},
	text = "In first person, the ready sound plays when the last missing charge returns.",
}

-- game: NOT FOUND
T.base_cleave_node_buff_medium_1 = { text = false }

-- game: NOT FOUND
T.base_impact_node_buff_medium_1 = { text = false }

-- game: NOT FOUND
T.base_ranged_damage_node_buff_medium_1 = { text = false }

return T
end)())

-- from broker_talents.lua
add_talents((function()
local T = {}

-- game: paraphrase (Games Lantern): Crit bonus
T.base_crit_chance_node_buff_low_1 = { text = false }

-- game: paraphrase (Games Lantern): Extra Toughness
T.base_toughness_node_buff_medium_1 = { text = false }

-- game: paraphrase (community guide): More Toxin Strength
T.base_toxin_power_boost_1 = { text = false }

-- game: paraphrase (Games Lantern): Ranged stance extended by highlighted kills
T.broker_ability_focus_improved = {
	values = { step = { "talent", "duration_max", fmt = "sec" }, full = { "talent", "duration", fmt = "sec" } },
	text = "Every {step}, the time you gain per kill drops to a fifth of its previous value. The timer can refill to {full}. Activating the stance triggers reload effects.",
}

-- game: paraphrase (Games Lantern): Rending and stacking gun damage
T.broker_ability_focus_sub_2 = {
	values = { dur = { "buff", "broker_focus_sub_2_damage", "duration", fmt = "sec" } },
	text = "A qualifying kill refreshes the timer. Without another kill, you lose one damage stack every {dur}. All stacks disappear when the stance ends.",
}

-- game: paraphrase (Games Lantern): Limited cooldown refunds from highlighted kills
T.broker_ability_focus_sub_3 = { text = "All qualifying kills share one refund limit per activation. You need a ranged kill at close range." }

-- game: paraphrase (Games Lantern): Melee stance prolonged by hits
T.broker_ability_punk_rage = {
	values = { step = { "talent", "rage_duration_max", fmt = "sec" }, full = { "talent", "duration", fmt = "sec" } },
	text = "Slows don't affect you. Each melee hit can refill the timer up to {full}. Normally, the extra time per hit halves every {step} from activation.",
}

-- game: paraphrase (Games Lantern): Heavy attack Rending
T.broker_ability_punk_rage_sub_1 = { text = "Heavy attacks get Rending as soon as Rampage starts. There's no wait for the halfway point." }

-- game: paraphrase (Games Lantern): Cleave and growing melee Strength
T.broker_ability_punk_rage_sub_2 = { text = "Strength builds with time alone. Hits add no stacks. All stacks disappear when Rampage ends. Cleave helps both damage and Stagger reach more enemies." }

-- game: paraphrase (Games Lantern): Opening and closing shouts slow enemies
T.broker_ability_punk_rage_sub_3 = { text = "The shout slows melee attacks specifically." }

-- game: paraphrase (Games Lantern): Longer extensions against tougher enemies
T.broker_ability_punk_rage_sub_4 = { text = "Specialists and Captains also qualify for the longer extension." }

-- game: paraphrase (Games Lantern): Shares stimm effects and clears Corruption
T.broker_ability_stimm_field = { text = "The field consumes the stimm it uses. With no personal stimm charge, you can still deploy the field, but it skips your Stimm Lab bonuses." }

-- game: paraphrase (Games Lantern): Shorter field with lingering benefits
T.broker_ability_stimm_field_sub_1 = { text = "If you're still inside when the field shuts down, you also get the lingering effect." }

-- game: paraphrase (Games Lantern): Toxic blast when the field expires
T.broker_ability_stimm_field_sub_2 = { text = "The blast is centered on the device. Leaving early doesn't set it off." }

-- game: paraphrase (Games Lantern): Stimm availability readies the field
T.broker_ability_stimm_field_sub_3 = { text = "Swapping one syringe for another doesn't count as gaining a stimm." }

-- game: paraphrase (Games Lantern): Shares ammo pickups in Coherency
T.broker_aura_gunslinger_improved = { text = "The game calculates ammo separately for each player in Coherency. Adding teammates doesn't split a fixed amount between them." }

-- game: paraphrase (Games Lantern): Flash charges return from close kills
T.broker_blitz_flash_grenade_improved = { text = "Kills at full charges give no progress toward your next grenade. Note: Extra Pouches also raises your limit." }

-- game: paraphrase (Games Lantern): Limited missile supply
T.broker_blitz_missile_launcher = { text = "Note: Extra Pouches raises your missile limit too." }

-- game: paraphrase (Games Lantern): Poison pool builds Toxin stacks
T.broker_blitz_tox_grenade = { text = "Note: The Blitz Toxin upgrade checks the explosion hit. Standing in the gas alone doesn't trigger that extra application." }

-- game: paraphrase (Games Lantern): Shared Crit bonus
T.broker_coherency_anarchist = { text = "Note: Two copies of this aura don't double the Crit Chance bonus." }

-- game: paraphrase (Games Lantern): Shared melee bonus
T.broker_coherency_melee_damage = { text = "Note: Two copies of this aura don't double the melee damage bonus." }

-- game: paraphrase (Games Lantern): Melee hits build toward Frenzy
T.broker_keystone_adrenaline_junkie = { text = "A single melee swing can build stacks from several enemies. Gaining or losing a stack restarts the decay timer." }

-- game: paraphrase (Games Lantern): Weakspots replace ordinary hits
T.broker_keystone_adrenaline_junkie_sub_1 = { text = "The Crit bonus is separate. Even a body Crit can give stacks when an ordinary body hit gives none." }

-- game: paraphrase (Games Lantern): Killing blows replace ordinary hits
T.broker_keystone_adrenaline_junkie_sub_2 = { text = "A Crit earns extra stacks only if it kills. A nonlethal Crit earns nothing." }

-- game: paraphrase (Games Lantern): Longer Frenzy
T.broker_keystone_adrenaline_junkie_sub_3 = { text = "This doesn't give you more time to build stacks before Frenzy." }

-- game: paraphrase (Games Lantern): Longer Adrenaline
T.broker_keystone_adrenaline_junkie_sub_4 = { text = "Gaining or losing a stack restarts the longer timer." }

-- game: paraphrase (Games Lantern): Periodic Toughness during Frenzy
T.broker_keystone_adrenaline_junkie_sub_5 = { text = false }

-- game: paraphrase (Games Lantern): Stimm stacks improve ability recovery
T.broker_keystone_chemical_dependency = { text = "Gaining or losing a stack restarts the timer for the remaining stacks." }

-- game: paraphrase (Games Lantern): Crit bonus per stack
T.broker_keystone_chemical_dependency_sub_1 = { text = false }

-- game: paraphrase (Games Lantern): Stimm refill and stacking Toughness protection
T.broker_keystone_chemical_dependency_sub_2 = { text = false }

-- game: paraphrase (Games Lantern): Higher cap with faster decay
T.broker_keystone_chemical_dependency_sub_3 = { text = "Gaining or losing a stack restarts the shorter timer." }

-- game: paraphrase (Games Lantern): Priority ranged kills repel nearby enemies
T.broker_keystone_vultures_mark_aoe_stagger = { text = false }

-- game: paraphrase (Games Lantern): Ranged Crits grant dodge protection
T.broker_keystone_vultures_mark_dodge_on_ranged_crit = { text = "Another ranged Crit refreshes the timer. The protection doesn't stack." }

-- game: paraphrase (Games Lantern): Longer mark
T.broker_keystone_vultures_mark_increased_duration = { text = "The longer timer restarts when you gain a stack." }

-- game: paraphrase (Games Lantern): Priority ranged kills build stacks and restore team Toughness at cap
T.broker_keystone_vultures_mark_on_kill = { text = "Gaining a stack refreshes the timer for every stack. When it runs out, all stacks expire together." }

-- game: paraphrase (Games Lantern): Blitz-specific Toxin applications
T.broker_passive_blitz_inflicts_toxin = { text = "A direct hit only counts if it deals explosion damage." }

-- game: paraphrase (Games Lantern): Multi-target swings prime Cleave
T.broker_passive_cleave_on_cleave = { text = "One swing can trigger this only once. A miss leaves the bonus ready. The next hit can use it up." }

-- game: paraphrase (Games Lantern): Dodging grants close damage
T.broker_passive_close_range_damage_on_dodge = { text = false }

-- game: paraphrase (Games Lantern): Ranged damage scales with distance
T.broker_passive_close_ranged_damage = { text = "The bonus checks which weapon you're holding. It switches off when you put your gun away." }

-- game: paraphrase (Games Lantern): Crit Chance improves melee damage
T.broker_passive_crit_grants_damage = { text = "Uses the Crit Chance of the weapon you're holding. Only full steps count, so a small increase can leave the bonus unchanged." }

-- game: paraphrase (Games Lantern): Nearby poisoned targets boost damage
T.broker_passive_damage_after_toxined_enemies = { text = "Each nearby poisoned enemy counts once, however many Toxin stacks it has. Teammates' Toxin counts too." }

-- game: paraphrase (Games Lantern): Spending ammo after reloading increases damage
T.broker_passive_damage_on_reload = { text = "Reloading again resets the ammo count and restarts the timer." }

-- game: paraphrase (Games Lantern): Elite and Monster bonus
T.broker_passive_damage_vs_elites_monsters = { text = "Both melee and ranged damage benefit. A Specialist needs to count as an Elite or Monster too." }

-- game: paraphrase (Games Lantern): Stagger severity determines bonus
T.broker_passive_damage_vs_heavy_staggered = { text = false }

-- game: paraphrase (Games Lantern): Sliding avoids melee attacks
T.broker_passive_dodge_melee_on_slide = { text = false }

-- game: paraphrase (Games Lantern): Stamina trades damage for defense
T.broker_passive_dr_damage_tradeoff_on_stamina = { text = "Both bonuses change smoothly. At half Stamina, each is halfway to its maximum." }

-- game: paraphrase (Games Lantern): Larger magazine
T.broker_passive_extended_mag = { text = false }

-- game: paraphrase (Games Lantern): First melee target bonus
T.broker_passive_first_target_damage = { text = false }

-- game: paraphrase (Games Lantern): Faster dodges with longer protection
T.broker_passive_improved_dodges = { text = false }

-- game: paraphrase (Games Lantern): High Stamina speeds dodge recovery
T.broker_passive_improved_dodges_at_full_stamina = {
	values = { threshold = { "buff", "broker_passive_improved_dodges_at_full_stamina", "conditional_threshold", fmt = "pct" } },
	text = "Exactly {threshold} Stamina is enough to trigger the faster reset.",
}

-- game: paraphrase (Games Lantern): Extra Blitz capacity
T.broker_passive_increased_blitz_ammo = { text = "Applies to all three Blitz choices, including the missile launcher." }

-- game: paraphrase (Games Lantern): Extra dodge with gun drawn
T.broker_passive_increased_ranged_dodges = { text = "You don't need to aim or fire to get the extra dodge." }

-- game: paraphrase (Games Lantern): Weakspot damage bonus
T.broker_passive_increased_weakspot_damage = { text = false }

-- game: paraphrase (Games Lantern): Melee hits trigger knockback and speed
T.broker_passive_knockback_on_taking_melee_damage = { text = "Melee hits from enemies tagged as disablers can't trigger the knockback." }

-- game: paraphrase (Games Lantern): Longer dodge
T.broker_passive_longer_dodges = { text = false }

-- game: paraphrase (Games Lantern): Priority melee kills refill low reserves
T.broker_passive_low_ammo_regen = {
	values = { cap = { "buff", "broker_passive_low_ammo_regen", "ammo_return", fmt = "pct" } },
	text = "The refill tops your reserve up to {cap}. The game rounds that target down to whole rounds before checking whether you're low.",
}

-- game: paraphrase (Games Lantern): Melee Crits poison
T.broker_passive_melee_attacks_apply_toxin = { text = false }

-- game: paraphrase (Games Lantern): Melee kills build Cleave
T.broker_passive_melee_cleave_on_melee_kill = { text = "Another melee kill refreshes the timer for all stacks." }

-- game: paraphrase (Games Lantern): Melee Crit execution threshold
T.broker_passive_melee_crit_instakill = { text = "Captains are excluded even if human-sized. The check uses Health left after the hit." }

-- game: paraphrase (Games Lantern): Overkill damage carries forward
T.broker_passive_melee_damage_carry_over = {
	values = { dur = { "buff", "broker_passive_melee_damage_carry_over", "active_duration", fmt = "sec" } },
	text = "Ranged kills can also set up the melee bonus. Instant kills give nothing. For {dur}, only a larger carryover replaces the current one.",
}

-- game: paraphrase (Games Lantern): Perfect blocks and evasions boost Crit Chance
T.broker_passive_ninja_grants_crit_chance = { text = "The two triggers share one bonus. A perfect block and a dodge won't stack it twice." }

-- game: paraphrase (Games Lantern): Backstabs build Strength until an ordinary melee hit
T.broker_passive_ramping_backstabs = { text = "Stacks have no timer. Misses and ranged hits leave them intact." }

-- game: paraphrase (Games Lantern): Swap speed and hip or braced handling
T.broker_passive_reduce_swap_time = { text = false }

-- game: paraphrase (Games Lantern): Poison lowers enemy damage
T.broker_passive_reduced_damage_by_toxined = { text = "Captains use the Monster penalty. Note: The penalty weakens the enemy's damage against teammates too." }

-- game: paraphrase (Games Lantern): Reload protection lingers
T.broker_passive_reduced_toughness_damage_during_reload = { text = "The extra time starts when you stop reloading. The check doesn't require a full magazine." }

-- game: paraphrase (Games Lantern): Close ranged kills accelerate reloads
T.broker_passive_reload_speed_on_close_kill = { text = "Another qualifying kill restarts the timer. The reload speed bonus doesn't stack." }

-- game: paraphrase (Games Lantern): Ranged damage starts recovery until Toughness breaks
T.broker_passive_replenish_toughness_on_ranged_toughness_damage = { text = false }

-- game: paraphrase (Games Lantern): Nearby poisoned targets restore Toughness
T.broker_passive_replenish_toughness_while_toxined_enemies_in_proximity = { text = "Each nearby poisoned enemy counts once. Extra Toxin stacks on the same enemy don't increase recovery." }

-- game: paraphrase (Games Lantern): Ranged kills restore Toughness
T.broker_passive_restore_toughness_on_close_ranged_kill = { text = "The kill must also be at close range, even against Elites and Specialists." }

-- game: paraphrase (Games Lantern): Melee Toughness rewards scale with Crit and Weakspot hits
T.broker_passive_restore_toughness_on_weakspot_kill = { text = "Instant kills are excluded. Hitting several enemies in one swing doesn't pay out the same reward for each one." }

-- game: paraphrase (Games Lantern): Stamina increases attack speed
T.broker_passive_stamina_grants_atk_speed = { text = "Only whole points of current Stamina count. Spending part of a point can cost you a full step of Attack Speed." }

-- game: paraphrase (Games Lantern): Evasion restores Stamina
T.broker_passive_stamina_on_successful_dodge = { text = false }

-- game: paraphrase (Games Lantern): Kills shorten personal stimm cooldown
T.broker_passive_stimm_cd_on_kill = { text = "Kills give no refund while stimm recovery is paused." }

-- game: paraphrase (Games Lantern): Kills cleanse Corruption while stimmed
T.broker_passive_stimm_cleanse_on_kill = { text = "The cleanse limit tracks Corruption actually removed. Kills while you're clean don't use it up. Refreshing the effect resets the limit." }

-- game: paraphrase (Games Lantern): Longer stimms
T.broker_passive_stimm_increased_duration = { text = false }

-- game: paraphrase (Games Lantern): Toughness break grants refill and stun immunity
T.broker_passive_stun_immunity_on_toughness_broken = { text = false }

-- game: paraphrase (Games Lantern): Toxin increases incoming damage
T.broker_passive_toxin_infected_enemies_take_increased_damage = { text = "Adding Toxin refreshes the timer without increasing the damage bonus." }

-- game: paraphrase (Games Lantern): Melee Elite kills spread Toxin
T.broker_passive_toxin_spread_on_kills = { text = "The Elite doesn't have to be poisoned. The spread starts near the kill and refreshes Toxin on targets already at the spread limit." }

return T
end)())

-- from cryptic_talents.lua
add_talents((function()
local T = {}

-- game: "+10% Damage for 8 s when hitting an Electrocuted, Soulblazed, Burning, Bleeding, or Toxin afflicted enemy with a Melee or Ranged attack."
T.cryptic_afflicted_increased_damage = {
	values = {},
	text = "Each qualifying hit refreshes the timer; it never stacks above one copy.",
}

-- game: "When you or an Ally in Coherency take toughness damage, they restore 25% Stamina. 15 s Cooldown. When you or an Ally in Coherency take health damage, they restore 25% Toughness. 15 s Cooldown."
T.cryptic_ally_coherency_defenses = {
	values = {},
	text = "Your cooldowns cover the whole squad, not one per ally, and the two run separately. Hits that would kill the target restore nothing.",
}

-- game: "Gain +25 Toughness. You and Allies in Coherency have +15% Ammo Reserve."
T.cryptic_ammo_aura = {
	values = {},
	text = "The Ammo Reserve bonus reaches every player in the mission, even outside Coherency. The +25 Toughness is yours only.",
}

-- game: "+25% Ammo Reserve."
T.cryptic_ammo_reserve = { text = false }

-- game: "Increase the number of Arcs created by your Arc Grenades by 2. Enemies hit by the Arcs have 8 Stacks of 2.5% Brittleness applied to them."
T.cryptic_arc_grenades_brittleness = { text = false }

-- game: "Your Arc Grenades also cause Ranged Enemies affected to have their Ranged weapons Malfunction, making them unable to use them for 12 s."
T.cryptic_arc_grenades_weapon_malfunction = { text = false }

-- game: "Gain +25 Toughness. You and allies in Coherency gain +15% Cleave and +7.5% Rending."
T.cryptic_aura_weapon_improved = { text = false }

-- game: "Gain 15% Reload Speed. Additionally, after not shooting for 5 s, each second spent not shooting reloads 7.5% of your Clip from your Ammo Reserve."
T.cryptic_auto_reload = {
	values = {
		cd = { "buff", "cryptic_auto_reload", "cooldown_duration" },
		first = { fmt = "sec", compute = function(r) return r.cd + 1 end },
	},
	text = "The Reload Speed is always on. The first transfer comes {first} after your last shot, then one per second, skipped while reloading. Each moves at least one round.",
}

-- game: "Uninterruptible while charging melee attacks. Gain +15% Heavy Melee Damage."
T.cryptic_better_heavies = {
	values = {},
	text = "While charging a melee attack you are also Stun immune, not only uninterruptible.",
}

-- game: "Perform a Powerful Heavy Melee Attack using a Chordclaw. The Attack is a Guaranteed Critical Strike and has +50% Rending."
T.cryptic_chordclaw = {
	values = {},
	text = "While the Chordclaw is out you are Stun immune.",
}

-- game: "Chordclaw Kills restore 25% Capacitance over 5 s."
T.cryptic_chordclaw_capacitance_restoration = {
	values = {},
	text = "Only kills by the Chordclaw's own damage count. A new kill restarts the restore instead of adding a second one.",
}

-- game: "Using the Chordclaw Ability increases damage dealt by the Chordclaw by 20% for 5 s. Stacking 3 times."
T.cryptic_chordclaw_consecutive_bonus = {
	values = {},
	text = "Each use adds a stack and refreshes the timer for all of them.",
}

-- game: "Your Chordclaw now executes a Horizontal Sweep attack."
T.cryptic_chordclaw_horizontal_swipe = { text = false }

-- game: "Your Chordclaw now executes 3 Quick Stab attacks, that apply 6 stack(s) of Bleed. Holding the input will perform the regular attack."
T.cryptic_chordclaw_quick_stab_combo = { text = false }

-- game: "Gain +30% Melee Cleave while above 50% Toughness and +30% Melee Impact while below."
T.cryptic_cleave_and_impact = {
	values = {},
	text = "At exactly 50% Toughness you get the Impact bonus, not the Cleave.",
}

-- game: "Gain +25 Toughness. You and Allies in Coherency regenerate 50% Coherency Toughness regardless of enemy proximity."
T.cryptic_coherency_regen_aura_improved = { text = false }

-- game: "Restore 20% Toughness to you and Allies in Coherency on Ability Use."
T.cryptic_coherency_toughness_on_ability = {
	values = {},
	text = "Coherency chains: allies linked through other allies are included.",
}

-- game: "Gain +90% Corruption Resistance. Every 20 s, take 1 Corruption Damage."
T.cryptic_corruption_resistance_doom = {
	values = {},
	text = "The ticks pause while you are knocked down, netted or otherwise need help.",
}

-- game: "Gain +6% Crit Chance, increased to +10% when at 0 charges."
T.cryptic_crit_chance_based_on_charge = { text = false }

-- game: "Critical hits generate 5% Capacitance over 4 s."
T.cryptic_crits_grant_power = {
	values = {},
	text = "Melee or ranged crits both count. A new crit restarts the timer; it does not stack.",
}

-- game: "Critical hits restore 7.5% Toughness and grant +15% Toughness Damage Reduction over 3 s."
T.cryptic_crits_grant_tdr = {
	values = {},
	text = "Any Critical hit counts, melee or ranged. The Toughness comes in over 3 s; the Toughness Damage Reduction is a flat bonus for those 3 s.",
}

-- game: "Gain +15% Damage for 10 s on Ability Use."
T.cryptic_damage_on_ability = {
	values = {},
	text = "Using the Ability again refreshes the timer; it does not stack.",
}

-- game: "Gain +10% Damage vs Electrocuted, increased by +5% per current charge."
T.cryptic_damage_vs_electrocuted_scaling_on_charge = { text = false }

-- game: "When an Ally in Coherency is Incapacitated, they have +25% Damage Resistance until freed. If you free them, they gain Stun Immunity and +25% Damage Resistance for 6 s."
T.cryptic_disabled_allies_defense = { text = false }

-- game: "Unleash an Electric Discharge around you. Enemies within 12 m are Electrocuted for 2 s, Stunning them and dealing damage. ... This is an enhanced version of the Voltaic Expander ability."
T.cryptic_discharge = {
	values = {
		buff = { "talent", "buff_duration", fmt = "sec" },
	},
	text = "The 3-charge shock only comes from hits that don't kill; your melee and ranged hits both apply it for {buff}.",
}

-- game: "When using Voltaic Emitter gain +5% Attack Speed plus an additional +5% per Charge spent for 15 s."
T.cryptic_discharge_attack_speed_increase = { text = false }

-- game: "When using Voltaic Emitter, you release 1 forward-facing Arcs per Charge spent. Each deals high damage and Impact."
T.cryptic_discharge_generates_arcs = { text = false }

-- game: "Voltaic Emitter restores 25% Toughness per Charge spent, plus an additional 1% Toughness for each enemy hit by the Electric Discharge."
T.cryptic_discharge_toughness = {
	values = {},
	text = "The extra 1% counts only enemies still alive when the Electric Discharge hits them.",
}

-- game: "You have up to 6 stacks of Flensing Protocols. Each stack grants +2.5% Damage and +2.5% Toughness Damage Reduction. Taking damage removes 1 stack(s). ..."
T.cryptic_dissector = {
	values = {},
	text = "You start at full stacks. Damage on Toughness alone also removes a stack. The Toughness restore happens on every Elite or Specialist kill, even at max stacks.",
}

-- game: "Using an Ability replenishes all stacks."
T.cryptic_dissector_ability_stacks = { text = false }

-- game: "Each stack also grants +1.5% Critical Hit Chance, and +1.5% Melee Attack Speed."
T.cryptic_dissector_crit_attack_speed = { text = false }

-- game: "Increase Max Stacks to 8."
T.cryptic_dissector_max_stacks = {
	values = {},
	text = "You also start each mission at the new max.",
}

-- game: "Elite and Specialist kills restore an additional +2.5% Capacitance."
T.cryptic_dissector_power = {
	values = {},
	text = "Adds to Motive Engine's Elite and Specialist kill restore. Like that restore, it does nothing while Advanced Combat Doctrines is active.",
}

-- game: "On Toughness break gain +30% Damage Resistance for 5 s. Can only occur once every 15 s."
T.cryptic_dr_on_toughness_break = { text = false }

-- game: "Electrocuting an enemy applies 3 Stacks of 2.5% Brittleness to them."
T.cryptic_electrocution_applies_brittleness = {
	values = {},
	text = "Re-applying or refreshing Electrocution on the same enemy adds 3 more stacks each time.",
}

-- game (third-party quote): "If an Enemy hits you with a Melee Attack, they and enemies within 2.5m of them are Electrocuted. 15s Cooldown."
T.cryptic_electrocution_defense = {
	values = {},
	text = "Blocked melee hits don't trigger it, but dodged ones still do.",
}

-- game: "Staggering enemies with a Push applies Electrocution, dealing damage and stunning enemies. 12 s Cooldown."
T.cryptic_electrocution_push = { text = false }

-- game: "Replenish 12% Toughness over 4 s on Electrocuting an enemy."
T.cryptic_electrocution_toughness = {
	values = {},
	text = "A new Electrocution restarts the 4 s restore instead of adding a second one.",
}

-- game: "Ranged Elite Kills increase Damage by +5% for 15 s. Stacks 4 times. Stacks decay one at a time."
T.cryptic_elite_kills_damage = {
	values = {},
	text = "Specialist kills don't count. The bonus is to all Damage, melee included.",
}

-- game (TheGamer): "Elite Kills restore 15% Toughness over 3s."
T.cryptic_elite_kills_toughness = {
	values = {},
	text = "Any Elite kill counts, melee or ranged. Specialist kills don't.",
}

-- game: "You have an additional Servo-Skull equipped with a Flamer. ... If Purgator Servo-Skull and Medicae Servo-Skull are both selected, you gain +2 Charges."
T.cryptic_flamethrower = { text = false }

-- game: "When your Refraction Emitter ends, shoot up to 4 Arcs towards enemies in front of you, based on the number of attacks absorbed."
T.cryptic_force_field_arcs = { text = false }

-- game: "While Integrated Refraction Emitter is active, absorbed attacks generate 2.5% Capacitance, up to a maximum of 75%."
T.cryptic_force_field_capacitance_restore = { text = false }

-- game: "Increase the field duration to 12 s. In addition, you electrocute nearby enemies an additional time at the midpoint of its duration."
T.cryptic_force_field_duration_increase = { text = false }

-- game: "Throw an Arc Grenade, creating an electrical explosion that Arcs 4 times, prioritising Armoured and Specialist Enemies, dealing massive damage and Impact. ..."
T.cryptic_grenade_ability_arc_grenade = {
	values = {},
	text = "Elite and Specialist kills by the blast, the Arc jumps or the shock damage all count.",
}

-- game: "Surround yourself in a shield that absorbs all incoming Ranged Damage. Lasts 8 s. ... 3 Charges. 75 s Cooldown."
T.cryptic_grenade_ability_force_field = {
	values = {},
	text = "While it is up you are also immune to Suppression, and ranged attacks count as dodged.",
}

-- game: "Melee Kills increase Ranged Damage by +3% for 8 s. Stacks 5 times. Ranged Kills increase Melee Damage by +3% for 8 s. Stacks 5 times. Stacks decay one at a time."
T.cryptic_hybrid_damage = {
	values = {},
	text = "The two stacks are separate. Each new kill refreshes the timer, and so does each stack that decays.",
}

-- game: "Generate 1% Capacitance each second."
T.cryptic_increased_passive_cooldown_regen = {
	values = {},
	text = "Adds to Motive Engine's own regen, which still runs.",
}

-- game (TheGamer): "Successful Melee Attacks grants +2.5% Melee Attack Speed for 3s. Stacking 5 times."
T.cryptic_melee_attacks_give_melee_attack_speed = {
	values = {},
	text = "One stack per swing that hits, however many enemies it hits.",
}

-- game: "Melee Critical hits Electrocute the first target hit."
T.cryptic_melee_crits_electrocute_first = { text = false }

-- game: "25% Damage Resistance while Sprinting or Sliding."
T.cryptic_mobile_defense = {
	values = {},
	text = "Sprinting only counts while you still have Stamina left.",
}

-- game: "Hitting 3 or more enemies with an Attack restores 1% Capacitance."
T.cryptic_multi_hits_grant_power = {
	values = {},
	text = "Triggers once per attack, on the third enemy hit, then can't trigger again for 0.25 s. More targets don't add more.",
}

-- game: "Hitting 3 or more enemies with an Attack restores 10% Toughness over 3 s."
T.cryptic_multi_hits_restore_toughness = {
	values = {},
	text = "Triggers once per attack, on the third enemy hit, then can't trigger again for 0.25 s. A new trigger restarts the restore instead of adding a second one.",
}

-- game: "+15% Damage for your Next Attack on Successful Dodge."
T.cryptic_next_hit_all_damage_on_dodge = {
	values = {},
	text = "Your next shot or swing uses it up even if it misses.",
}

-- game (third-party quote): "-50% movement speed penalty while bracing or aiming down sights. Additionally, you gain -45% Spread."
T.cryptic_no_braced_movement_penalty = { text = false }

-- game: "Kills by you and allies in coherency grant 1 stacks of Power Overload. ... The overload grants you and allies in Coherency +15% Damage and +15% Toughness Damage Reduction, for 8 s."
T.cryptic_overload_keystone = {
	values = {},
	text = "Coherency chains through allies. Stacks past the max are lost when it triggers, so there is no head start. Companions such as the Arbites dog don't get the bonus.",
}

-- game: "Gain 5 stacks for each Charge spent."
T.cryptic_overload_keystone_abilities = {
	values = {},
	text = "Advanced Combat Doctrines pays out when it ends, only for whole Charges used (activation, drain and shots together), rounded down.",
}

-- game: "The Overload now also applies an Electrocution effect to enemies in melee range, causing enemies hit to also take 15% more damage for 8 s."
T.cryptic_overload_keystone_bigger_explosion = {
	values = {
		d = { "talent", "duration", fmt = "sec" },
	},
	text = "Note: enemies hit count as Electrocuted for {d}, so your bonuses against Electrocuted enemies apply to them.",
}

-- game: "Overloading 8 Times grants you +15% Damage. Overloading 16 Times grants +20% Toughness Damage Reduction. Overloading 24 Times increases Capacitance generation by +25%. Bonuses lasts until death."
T.cryptic_overload_keystone_permastack = { text = false }

-- game: "You and allies in coherency restore 20% Toughness and 20% Stamina when the overload occurrs."
T.cryptic_overload_keystone_toughness_stamina = { text = false }

-- game: "Every 15 s, replenish 1% of your Max Ammo Reserve."
T.cryptic_passive_ammo_replenishment = { text = false }

-- game: "Spend 25% Capacitance and Swap to your Secondary Weapon. ... Only usable if you have at least 1 Charge available. No Cooldown."
T.cryptic_precision_stance = {
	values = {},
	text = "Kills give no Motive Engine Capacitance while it is active. Reactor Coil Recharge still restores Capacitance on Weakspot kills.",
}

-- game: "While Advanced Combat Doctrines is active, gain 30% Ranged Cleave and 15% Ranged Critical Strike Chance, increased to 60% Ranged Cleave and 30% Ranged Critical Strike Chance after 4 s."
T.cryptic_precision_stance_crit_cleave = {
	values = {},
	text = "The boost resets whenever the stance ends; the wait starts over on the next use.",
}

-- game: "While Advanced Combat Doctrines is active, Elite Kills grant you +5% Damage for 10 s. Stacking 5 times."
T.cryptic_precision_stance_damage_on_elite_kill = {
	values = {},
	text = "Only ranged Elite kills count. The stacks keep going after the stance ends, and each new stack refreshes the timer.",
}

-- game: "While Advanced Combat Doctrines is active, gain +15% Fire Rate, increased to +30% Fire Rate after 4 s."
T.cryptic_precision_stance_fire_rate_increased = {
	values = {},
	text = "The boost resets whenever the stance ends; the wait starts over on the next use.",
}

-- game: "Advanced Combat Doctrines restores 10% Toughness per second for the duration and instantly clears all Suppression on activation."
T.cryptic_precision_stance_toughness_suppression = { text = false }

-- game: "Your Pushes have +75% Impact when at or above 50% Stamina."
T.cryptic_push_stagger_stamina = { text = false }

-- game: "Pushing an enemy grants +50% increased Melee Cleave for 8 s."
T.cryptic_pushing_grants_cleave = {
	values = {},
	text = "Another push hit refreshes the timer; it does not stack.",
}

-- game: "Ranged Kills reduce Toughness Damage Taken by +4% for 8 s. Stacks 5 times. Stacks decay one at a time."
T.cryptic_ranged_kills_tdr = {
	values = {},
	text = "Each Ranged kill refreshes the timer, and so does each stack that decays.",
}

-- game: "Ranged kills grant stacks. Each stack replenishes +1% Toughness per second. Max 5 stacks. Lasts 8 s."
T.cryptic_ranged_stacking_toughness = {
	values = {},
	text = "Each Ranged kill refreshes the timer for all stacks.",
}

-- game: "Increase Ranged Damage vs Ogryns, Monstrosities and Captains by +25%."
T.cryptic_ranged_vs_bfg = { text = false }

-- game: "Spending or gaining a Charge grants +5% Toughness Damage Reduction and +5% Capacitance generation for 12 s. Stacking 4 times. Stacks decay one at a time. Additionally, you have +1 Max Ability Charges."
T.cryptic_redline = {
	values = {},
	text = "Every new stack and every decay refreshes the timer.",
}

-- game: "+1 Max Ability Charges and +1 Redline Capacitors Max Stacks."
T.cryptic_redline_extra_max_stacks = { text = false }

-- game: "+15% Rending while at 3 Redline Capacitors stacks or above."
T.cryptic_redline_rending = { text = false }

-- game: "On Ability use, gain 5% Strength for each Charge you had on use, for 10 s."
T.cryptic_redline_strength = {
	values = {
		max = { "buff", "cryptic_redline_strength_stack", "max_stacks" },
		per = { "buff", "cryptic_redline_strength_stack", "stat_buffs", "power_level_modifier" },
		cap = { fmt = "pct", compute = function(r) return r.max * r.per end },
	},
	text = "Counts Charges held before the use. Each use adds that many stacks to any you still have and refreshes them, up to {max} stacks ({cap} Strength).",
}

-- game: "Gaining a Redline Capacitors stack replenishes 25% Toughness over 5 s."
T.cryptic_redline_toughness = {
	values = {},
	text = "Triggers on every Charge gained or spent, even at max Redline Capacitors stacks. A new trigger restarts the restore instead of adding a second one.",
}

-- game: "Gain +25% Damage Resistance while Reviving an Ally. Gain +25% Revive Speed."
T.cryptic_revive_speed_and_dr = {
	values = {},
	text = "The Damage Resistance also applies while pulling an ally up, cutting them from a net or rescuing them.",
}

-- game: "You are accompanied by a Servo-Skull ... The Activated bonuses from the Servo-Skull Blitz base ability are now permanent."
T.cryptic_servo_skull_improved = {
	values = {},
	text = "At max Burn stacks, further skull hits refresh the Burn instead of adding more. The damage-taken debuff refreshes on every hit.",
}

-- game: "Ordering your Servo-Skull to attack an Enemy will greatly increase its Fire Rate for 2 s. Costs 25% Capacitance."
T.cryptic_servo_skull_improved_tagging = { text = false }

-- game: "You have an additional Servo-Skull equipped with Adapted Medicae Syringes. ... If Purgator Servo-Skull and Medicae Servo-Skull are both selected, you gain +2 Charges."
T.cryptic_servo_skull_inject_ally = { text = false }

-- game: "When at full Toughness, 25% of excess Toughness Replenished is distributed to each Ally in Coherency."
T.cryptic_shared_toughness = {
	values = {},
	text = "Only fully wasted Toughness counts: if any part of a restore goes to you, nothing is shared. Toughness shared this way never passes on again.",
}

-- game: "Specialists that get within 12.5 m of you are Marked."
T.cryptic_specials_marking = {
	values = {},
	text = "Marked here means an outline; it places no tag for your team. Range is checked every 0.25 s.",
}

-- game: "+3% Damage on successful Melee Attack for 8 s. Stacks 5 times."
T.cryptic_stacking_melee_damage = {
	values = {},
	text = "One stack per swing that hits. The bonus is to all Damage, ranged included.",
}

-- game: "After not Shooting for 1 s, each subsequent second spent not Shooting increases Ranged Damage by +10% on your next Shot. Stacks 2 times."
T.cryptic_stacking_ranged_damage = {
	values = {},
	text = "Any shot, hit or miss, clears all stacks.",
}

-- game (TheGamer): "Hits grant +2.5% Toughness Damage Reduction for 5s. Stacks 6 times. Max one per attack."
T.cryptic_stacking_tdr = {
	values = {},
	text = "Melee and ranged hits both count.",
}

-- game: "Spending 1 Stamina grants +15% Damage for 4 s."
T.cryptic_stamina_increases_damage = {
	values = {},
	text = "Does not stack; spending more Stamina only refreshes the timer.",
}

-- game (TheGamer): "Gain +12.5% Strength on gaining a charge. Lasts 10s."
T.cryptic_strength_on_charge_gain = {
	values = {},
	text = "Does not stack; a new charge only refreshes the timer.",
}

-- game: "You are Stun Immune and have +15% Damage Resistance. Taking Melee Damage spends 7.5% Capacitance."
T.cryptic_stun_dr_power = {
	values = {},
	text = "Only melee hits on you drain Capacitance, and not while you are disabled.",
}

-- game: "Weakspot kills grant Stun and Suppression Immunity for 5 s."
T.cryptic_stun_suppression_immune = { text = false }

-- game: "Successful dodges restore 10% Stamina."
T.cryptic_successful_dodge_stamina = { text = false }

-- game: "Gain +10% Toughness Damage Reduction, increased by +2.5% per Current Charge."
T.cryptic_tdr_based_on_charge = { text = false }

-- game: "Taking damage restores 25% Toughness over 5 s. 10 s Cooldown."
T.cryptic_toughness_on_damage_taken = {
	values = {},
	text = "Only Health damage counts. The Cooldown never actually applies: every Health hit restarts the full restore.",
}

-- game (TheGamer): "Replenish +3% Toughness per second. Increased by +0.5% per Current Charge."
T.cryptic_toughness_per_charge = { text = false }

-- game: "+25% Toughness Replenishment on Melee Kill. Increased to +50% when at 0 Charges."
T.cryptic_toughness_replenishment_on_kill_bonus = { text = false }

-- game: "+25% Weakspot Damage."
T.cryptic_weakspot_damage = { text = false }

-- game: "Weakspot Kills generate 2% Capacitance."
T.cryptic_weakspot_kills_grant_power = { text = false }

-- game (TheGamer): "Weakspot Kills restore 5% Toughness."
T.cryptic_weakspot_kills_restore_toughness = { text = false }

return T
end)())

-- from dauntless_talents.lua
add_talents((function()
local T = {}

-- game: "Place an Icon of Purity where you stand. You and all allies within direct line of sight of the icon replenish 10 Toughness every 1.2 seconds. ... up to +100. After 30 seconds, the icon disappears. ... Cost: 100 Faith."
T.dauntless_ability_banner = { values = {}, text = "The bonus Toughness above max is a separate buff of 10 per stack, up to 10 stacks. Once the Icon's ticks stop reaching you, it drops 10 at a time about every 1.4s." }
-- game: "If an Operative takes Health Damage while an Icon of Purity is active, gain 50% Faith Regeneration Speed for 12s, even if the Operative is not within direct line of sight of the Icon."
T.dauntless_ability_banner_faith_return = { values = {}, text = "Any Operative's Health Damage counts, yours included. Another hit restarts the 12s timer; it doesn't stack." }
-- game: "Placing an Icon Smites nearby Enemies, Staggering and inflicting them with 5 stacks of Sanctification."
T.dauntless_ability_banner_shout = { text = false }
-- game: "Monstrosities and Captains within direct line of sight of an Icon of Purity take +15% additional Damage. The bonus is increased to +30% if they are also within 10m of the Icon."
T.dauntless_ability_banner_vs_monsters = { values = {}, text = "Only one bonus applies: within 10m the +30% replaces the +15%; they don't add up." }
-- game: "Deploy an Auto-Broadcaster where you stand. ... projects a condemning sermon every 2s, staggering targets within its reach. ... Cost: 50 Faith."
T.dauntless_ability_buff_drone = { values = {}, text = "Stagger from each projection is weakest right next to the broadcaster and strongest at the edge of its reach (25% up to 100% power)." }
-- game: "Auto-Broadcaster adds 1 stacks of Brittleness to Elite Enemies with every projection."
T.dauntless_ability_buff_drone_brittleness = { values = { s = { "talent", "stacks", fmt = "num" } }, text = "Each projection actually applies {s} Brittleness stacks." }
-- game: "Auto-Broadcaster smites Enemies with 2 stacks of Sanctification with every projection."
T.dauntless_ability_buff_drone_holy = { text = false }
-- game: "With every projection, Auto-Broadcaster suppresses all Enemies within 12.5m of it, regardless of where it is facing."
T.dauntless_ability_buff_drone_suppression = { text = false }
-- game: "Shield of Aversion staggers nearby Enemies around the Operative, granting +20% Movement Speed, Stun Immunity and Suppression Immunity for the duration, and for 5s after."
T.dauntless_ability_empowering_prayer = { values = {}, text = "The Stagger fires on every cast, including a recast that refreshes Shield of Aversion. The bonuses last 10s in total." }
-- game: "Throw a grenade of pressurised holy water ... Smite Enemies who enter with 1 stack(s) of Sanctification every 0.5s, up to a maximum of 10 stacks. ... Cost: 35 Faith."
T.dauntless_ability_holy_grenade = { values = {}, text = "Note: Sanctification counts as Burning for Divine Weapon and Sanctified Protection." }
-- game: "Allies touched by the cloud of holy vapor heal up to 25 Corruption from their current Wound over 20s. This can only trigger once for each Ally per grenade."
T.dauntless_ability_holy_grenade_cleanse = { text = false }
-- game: "Sanctification Grenade deals +100% Damage and +75% Stagger against Infested and Unyielding Enemies when exploding."
T.dauntless_ability_holy_grenade_condemning = { text = false }
-- game: "The vapor cloud now blocks line of sight for most enemies and reduces the sight range of enemies inside it."
T.dauntless_ability_holy_grenade_smoke = { text = false }
-- game: "Utter a protective prayer. You and all Allies within 12.5m of you take 75% less Damage, become Unkillable ... for 5 seconds. Praying again while it is already active will refresh the duration. Cost: 65 Faith."
T.dauntless_ability_prayer = { values = {}, text = "Allies must be within 12.5m AND roughly in front of you (about a 190 degree arc); Coherency isn't needed. You are always covered." }
-- game: "When you or an Ally is attacked while under the protection of Shield of Aversion, immediately regenerate 1% Faith. Up to 30% Faith can be regenerated per prayer."
T.dauntless_ability_prayer_bubble = { values = {}, text = "Hits that are blocked count too. Recasting Shield of Aversion resets the 30% cap." }
-- game: "While under the protection of Shield of Aversion, and for 5s after, all attacks made by the Operative smites Enemies with 2 stacks of Sanctification."
T.dauntless_ability_prayer_holy = { values = {}, text = "Only Melee or Ranged hits that don't kill apply the stacks." }
-- game: "Equip a set of Chirurgeon's Tools. Use them on an Ally to grant them 100 Gilded Health, and yourself 25. ... Cost: 75 Faith."
T.dauntless_ability_syringe = { text = false }
-- game: "Chirurgeon's Tools heals 40 Corruption from all recipients' current Wounds over 8s."
T.dauntless_ability_syringe_cleanse = { values = {}, text = "Only the Ally you use it on (and Miraculous Recovery's extra Allies) are healed; you aren't. It stops at their current Wound." }
-- game: "Using Chirurgeon's Tools on an Ally that is out of range will cause you to dash towards them instead, moving through enemies on the way."
T.dauntless_ability_syringe_dash = { text = false }
-- game: "When using Chirurgeon's Tools on an Ally, any other Allies within 5m are granted 25 Gilded Health as well."
T.dauntless_ability_syringe_group_heal = { values = {}, text = "The 5m is measured from the Ally you use it on, not from you, and you don't get the extra share. Note: with Blessed Salve, these Allies are healed of Corruption too." }
-- game: "Crack a Neural Whip in a wide arc. Enemies hit are Staggered, and become Electrocuted for 2 seconds if they are close enough. ... Cost: 20 Faith."
T.dauntless_ability_whip = { values = {}, text = "\"Close enough\" is 10m; farther Enemies in the arc are only hit and Staggered. Damage and Stagger are full in the nearest 15% of its reach and fall to a quarter at the edge." }
-- game: "Allies hit by your Neural Whip are gently encouraged, gaining +5% Attack Speed and +10% Stamina Regeneration Speed, as well as becoming Stun- and Suppression-immune for 10s. Stacks 3 times. Stacks drop off one at a time."
T.dauntless_ability_whip_allies = { values = {}, text = "Hitting an Ally again adds a stack but doesn't restart the timer." }
-- game: "Your attacks with Neural Whip are now more focused and narrow, dealing increased Damage and Stagger. Additionally, instead of being shocked, enemies hit receive 6 stacks of Bleed."
T.dauntless_ability_whip_focused_attacks = { values = {}, text = "The Bleed only applies to Enemies within 10m; farther ones are only hit." }
-- game: "Instead of being shocked, Enemies hit by the whip receive 8 stacks of Sanctification."
T.dauntless_ability_whip_holy_debuff = { values = {}, text = "The stacks only apply to Enemies within 10m; farther ones are only hit and Staggered." }
-- game: "Replenish 5% Toughness for every Target hit by Neural Whip. Up to 25% per attack."
T.dauntless_ability_whip_replenish_toughness = { values = { n = { compute = function(r) return math.floor(r.m / r.t + 0.5) end, fmt = "num" }, m = { "talent", "max_toughness", fmt = "num" }, t = { "talent", "toughness", fmt = "num" } }, text = "Paid once per crack and only Enemies count, not Allies: {n} Enemies give the full amount." }
-- game: "25% of Damage Taken is instead absorbed by Faith. Melee Kills grant +1% Melee Strength and +0.5% Movement Speed, up to 12 stacks, lasting 5s. Stacks are lost one at a time. You can no longer generate faith while wielding a ranged weapon."
T.dauntless_keystone_auto_chastise = { values = {}, text = "Each Melee Kill restarts the timer. Faith doesn't absorb damage while you are knocked down." }
-- game: "Each stack reduces Faith Costs by -1%."
T.dauntless_keystone_auto_chastise_abilities = { values = {}, text = "Cuts Act of Faith costs and every other Faith spend. Note: it can drop My Faith is Unbreakable's 10-Faith block below the 10 that Conduit of His Will and similar talents need." }
-- game: "Each stack increases the Damage Taken absorbed by Faith, by 1%."
T.dauntless_keystone_auto_chastise_damage_taken_faith = { text = false }
-- game: "+1.5% Faith Regeneration per stack."
T.dauntless_keystone_auto_chastise_faith_gen = { text = false }
-- game: "Increase Max Stacks to 20 when no more than only one Ability is selected."
T.dauntless_keystone_auto_chastise_no_abilities = { values = {}, text = "An empty Act of Faith slot counts as not selected." }
-- game: "+10% Melee Rending while at or above 8 stacks."
T.dauntless_keystone_auto_chastise_rending = { text = false }
-- game: "5% Toughness replenished on Melee and Ranged kills while at or above 8 stacks."
T.dauntless_keystone_auto_chastise_toughness = { values = {}, text = "Any kill counts here, but stacks still come only from Melee Kills." }
-- game: "+50 Faith."
T.dauntless_keystone_increased_ability_resource = { text = false }
-- game: "Gain between +25% and +75% Faith Regeneration Speed, based on Missing Health."
T.dauntless_keystone_increased_ability_resource_regen_health_scaling = { values = {}, text = "Scales evenly: +25% at full Health, rising with the share of Health missing toward +75%." }
-- game: "Performing Staggering Attacks or blocking an attack grants 1 stacks of Radiance. ... At maximum stacks, spending 15 or more Faith consumes 25 stacks and causes you to Radiate, pushing nearby enemies and granting you 50% Impact and 50% Cleave for 8s."
T.dauntless_keystone_radiance = { values = {}, text = "Staggering Melee, Ranged or Push hits and Blocks all add stacks. The 15 Faith must be actually spent in one go. Radiating also gives +50% Ranged Cleave." }
-- game: "Radiating also grants you +10% Attack Speed for 8s."
T.dauntless_keystone_radiance_attack_speed = { text = false }
-- game: "Radiating Causes Enemies in Close Range to have 2 stacks of Burn applied to them. In addition you get 100% Impact on the pushing effect of God Emperor's Beacon."
T.dauntless_keystone_radiance_burn = { values = {}, text = "Note: this is the regular Burn, so it counts for Sanctified Restoration and Revitalising Aura." }
-- game: "+10% Damage vs enemies affected by Burning or Sanctification. Increased by 0.5% per stack of Radiance."
T.dauntless_keystone_radiance_damage_vs_burn_holy = { values = {}, text = "Any burning effect counts, including other kinds like Soulblaze." }
-- game: "Radiating Causes Enemies in Close Range to be Smited with 1 stacks of Sanctification, increased by 1 per 10 Faith used."
T.dauntless_keystone_radiance_holy = { values = {}, text = "Close Range is 12.5m. Counts only full 10s of Faith actually spent: a 35-Faith spend gives 4 stacks." }
-- game: "The Damage Resistance and Faith Regeneration Speed bonuses of God Emperor's Beacon, linger for 8s after Radiating."
T.dauntless_keystone_radiance_linger = { values = {}, text = "The lingering bonus is the full-stack value: 25% Damage Resistance and +37.5% Faith Regeneration Speed." }
-- game: "Killing an enemy affected by Burning or Sanctification Replenishes 5% Toughness and 10% Stamina to you, and 2.5% Toughness and 5% Stamina to Allies in Coherency."
T.dauntless_keystone_radiance_stamina_toughness_on_kill = { values = {}, text = "Only Sanctification or regular Burn counts; other burns like Soulblaze don't. Companions don't get the Ally share." }
-- game: "Perform your primary Act of Faith to enter Attack Mode. ... +10% Strength. Perform your secondary Act of Faith to enter Defence Mode. ... +20% Stamina Regeneration Speed and +15% Toughness Damage Reduction."
T.dauntless_keystone_spell_slinger = { values = {}, text = "Using the same Act again does nothing unless you take Empowerment Through Repetition or Battlefield Meditation." }
-- game: "Performing the same Act of Faith a second time will double the effect granted for 10 seconds."
T.dauntless_keystone_spell_slinger_empowered_modes = { values = {}, text = "Each repeat restarts the 10s. Sainted Fury's bonus isn't doubled. Note: with Battlefield Meditation also taken, Tranquility Mode never starts." }
-- game: "+50 Faith."
T.dauntless_keystone_spell_slinger_extra_ability_resource = { text = false }
-- game: "While in Attack Mode, you and Allies in Coherency deal +15% Damage against Captains and Monsters. While in Defence Mode, ... take -33% Damage from Captains and Monstrosities."
T.dauntless_keystone_spell_slinger_improved_attack_mode = { values = {}, text = "Added only when you switch into a new mode; repeating the same Act doesn't refresh or double it." }
-- game: "The effects of each mode lingers for 10s after switching."
T.dauntless_keystone_spell_slinger_lingering_modes = { values = {}, text = "The old mode keeps running for 10s next to the new one, so both can be active at once. Switching back while it lingers just keeps it on; no second copy." }
-- game: "When switching mode, shout and stagger nearby Enemies."
T.dauntless_keystone_spell_slinger_shout_on_trigger = { values = {}, text = "Only on a real mode change (your first mode counts), 5m radius, at most once every 5s." }
-- game: "Performing the same Act of Faith a second time will instead enter Tranquility Mode. While in Tranquility Mode, you and Allies in Coherency gain 15% Ability Cooldown Reduction or Faith Regeneration Speed."
T.dauntless_keystone_spell_slinger_tranquility_mode = { values = {}, text = "One bonus: it speeds Faith for Sisters and ability cooldowns for other classes. Disabled if Empowerment Through Repetition is also taken." }
-- game: "You and allies in Coherency gain +20% Toughness Replenishment and +20% Corruption Resistance. The Toughness Replenishment benefit does not stack."
T.dauntless_passive_allies_get_toughness_replenishment_and_corruption_resistance = { values = {}, text = "The Corruption Resistance does stack from several Sisters with this talent, up to 4." }
-- game: "Using an Act of Faith grants +5% Movement Speed and +15% Damage to you and Allies in Coherency for 10s."
T.dauntless_passive_ally_ranged_on_ability = { values = {}, text = "The Damage bonus is all damage, not just ranged. Another Act restarts the 10s. Companions don't get it." }

-- Conduit of His Will
-- game: (paraphrase, Games Lantern) One Faith spend grants attack and movement speed.
T.dauntless_passive_aoe_push_and_attack_speed_on_resource_consumption = {
	values = {
		cost = { "talent", "target_resource_consumption", fmt = "num" },
	},
	text = "You must spend at least {cost} Faith in one go after cost reductions. A qualifying spend refreshes the speed bonuses without stacking them.",
}

-- Blessed Swiftness
-- game: (paraphrase, Games Lantern) Current Faith grants Attack Speed in steps.
T.dauntless_passive_attack_speed_based_on_faith = {
	values = {
		per = { "talent", "attack_speed", fmt = "pct" },
		max = { "talent", "max_attack_speed", fmt = "pct" },
		step = { "talent", "faith", fmt = "num" },
		cap = { compute = function(r) return r.max / r.per * r.step end, fmt = "num" },
	},
	text = "You reach full speed at {cap} Faith. Spending Faith drops the bonus as soon as you fall below a full step.",
}

-- My Faith is Unbreakable
-- game: (paraphrase, Games Lantern) Faith enables extra blocks and Health damage has a cap.
T.dauntless_passive_block_unblockables_with_ability_resource = {
	text = "The Health damage cap works per hit even when you aren't blocking. Instant kills bypass it.",
}

-- Purifying Flame
-- game: (paraphrase, Games Lantern) Melee hits apply Burn up to a cap.
T.dauntless_passive_burn_on_melee_hit = {
	text = "Only damaging hits on enemies that survive count. At the stack limit, another qualifying hit refreshes Burn.",
}

-- Relentless Barrage
-- game: (paraphrase, Games Lantern) Ranged Cleave and multi-target reload stacks.
T.dauntless_passive_cleave_ranged_reload = {
	values = {
		each = { "talent", "reload_speed", fmt = "pct" },
		count = { "talent", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.count end, fmt = "pct" },
	},
	text = "Max +{total} Reload Speed. Each ranged attack earns at most one stack. Stacks have no timer and all clear when you finish reloading.",
}

-- Beacon of Virtue
-- game: (paraphrase, Games Lantern) Revive Speed and Coherency radius.
T.dauntless_passive_coherency_radius_increase = { text = false }

-- Uncorruptable
-- game: (paraphrase, Games Lantern) Periodic Faith cost to heal Corruption.
T.dauntless_passive_corruption_heal_on_interval = {
	text = "The game counts your maximum Wounds. You keep your Faith if there's no Corruption to heal in your current Wound.",
}

-- Righteous Fury
-- game: (paraphrase, Games Lantern) Multi-target melee grants damage.
T.dauntless_passive_damage_on_melee_multi_hit = {
	text = "The bonus starts when you reach the required target. Later targets in that swing refresh the timer. They don't stack more damage.",
}

-- Lethal Proximity
-- game: (paraphrase, Games Lantern) Close targets take more melee and ranged damage.
T.dauntless_passive_damage_vs_close_targets = { text = false }

-- Unburdened
-- game: (paraphrase, Games Lantern) Extra dodge and recovery on successful dodges.
T.dauntless_passive_dodge_toughness = {
	text = "Another successful dodge restarts the refill. It won't give you two refills running at once.",
}

-- Accusing Oratory
-- game: (paraphrase, Games Lantern) Double-tag to Taunt and reduce incoming damage.
T.dauntless_passive_double_tag_taunt = {
	text = "Your first Taunt on a target replaces an existing Taunt and applies a light Stagger. The full Faith cost counts as one spend."
}

-- Apostate Execution
-- game: (paraphrase, Games Lantern) Elite or Specialist ranged kills boost Faith regeneration.
T.dauntless_passive_elite_and_special_ranged_kills_increase_ability_resource_restored = {
	text = "A second qualifying kill restarts the timer. The Faith bonus doesn't stack.",
}

-- Hammer Blows
-- game: (paraphrase, Games Lantern) Heavy attacks build Heavy Attack Strength.
T.dauntless_passive_heavy_attacks_increases_heavy_attacks_damage = {
	values = {
		each = { "talent", "melee_heavy_damage", fmt = "pct" },
		count = { "talent", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.count end, fmt = "pct" },
	},
	text = "Max +{total} Heavy Attack Strength. Each enemy hit can add a stack, even in the same swing. New stacks refresh the timer.",
}

-- Sanctified Ammunition
-- game: (paraphrase, Games Lantern) More reserve ammo.
T.dauntless_passive_increased_ammo_reserve = { text = false }

-- Punishing Strike
-- game: (paraphrase, Games Lantern) First enemy takes extra melee damage.
T.dauntless_passive_increased_melee_damage_on_first_target = { text = false }

-- Zealous Focus
-- game: (paraphrase, Games Lantern) More Weakspot damage.
T.dauntless_passive_increased_weakspot_damage = { text = false }

-- Resolute
-- game: (paraphrase, Games Lantern) Current Faith boosts damage and missing Faith boosts defense.
T.dauntless_passive_melee_faith_scaling = {
	text = "Both bonuses change gradually. At half Faith you get half of each bonus. The damage bonus also works on ranged attacks.",
}

-- Driven by Faith
-- game: (paraphrase, Games Lantern) Melee hits build damage.
T.dauntless_passive_melee_hits_dmg = {
	values = {
		each = { "talent", "damage", fmt = "pct" },
		count = { "talent", "stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.count end, fmt = "pct" },
	},
	text = "Max +{total} melee damage. Each enemy hit can add a stack, so a single swing can earn several. New stacks refresh the timer.",
}

-- Might of the Ecclesiarchy
-- game: (paraphrase, Games Lantern) Melee hits build Impact and Cleave.
T.dauntless_passive_melee_hits_give_impact = {
	values = {
		each = { "talent", "impact", fmt = "pct" },
		count = { "talent", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.count end, fmt = "pct" },
		cleave = { "talent", "cleave", fmt = "pct" },
		other = { compute = function(r) return r.cleave * r.count end, fmt = "pct" },
	},
	text = "Max +{total} Impact and +{other} Cleave. Each enemy hit can add a stack. New stacks refresh the timer for both bonuses.",
}

-- Ardent Vengeance
-- game: (paraphrase, Games Lantern) Melee kills build Faith regeneration.
T.dauntless_passive_melee_kills_increase_ability_resource_restored = {
	values = {
		each = { "talent", "combat_ability_resource_restored_modifier_per_stack", fmt = "pct" },
		count = { "talent", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.count end, fmt = "pct" },
	},
	text = "Max +{total} Faith regeneration. Several kills in one swing can earn several stacks. Each new stack refreshes the timer.",
}

-- Miraculous Replenishment
-- game: (paraphrase, Games Lantern) Melee kills transfer reserve ammo into the magazine.
T.dauntless_passive_melee_kills_reload_ammo = {
	text = "The amount comes from your full magazine size. Each kill fills only the space left, so you won't spend reserve ammo on a full magazine.",
}

-- Blessed are His Warriors
-- game: (paraphrase, Games Lantern) Hitting priority enemies increases Faith generation.
T.dauntless_passive_monster_faith = {
	text = "Both melee and ranged hits work. You don't need the killing blow.",
}

-- Protective Mantra
-- game: (paraphrase, Games Lantern) Corruption grants resistance and cleansing grants Strength.
T.dauntless_passive_power_level_and_damage_reduction_on_corruption_heal = {
	text = "The two bonuses have separate timers and can overlap. The Strength bonus needs an actual heal, so trying to heal with no Corruption won't trigger it.",
}

-- Vital Ruin
-- game: (paraphrase, Games Lantern) Current Health grants ranged damage in steps.
T.dauntless_passive_ranged_damage_for_current_health = {
	values = {
		step = { "talent", "stack_health_threshold", fmt = "num" },
		count = { "talent", "max_stacks", fmt = "num" },
		cap = { compute = function(r) return r.count * r.step end, fmt = "num" },
	},
	text = "The bonus reaches its cap at {cap} Health. It uses Health points, so raising your maximum only helps if it brings your current Health up to another step.",
}

-- Purge the Unclean
-- game: (paraphrase, Steam name and local definition) Ranged damage against Elites, Captains and Monstrosities.
T.dauntless_passive_ranged_damage_on_elites_monsters_captains = {
	text = "A Specialist only gets the extra damage if it also counts as an Elite, Captain or Monstrosity.",
}

-- Fleet of Foot
-- game: (paraphrase, Games Lantern) Sprint speed and ranged protection while sprinting.
T.dauntless_passive_ranged_defense_while_sprinting = { text = false }

-- Sanctioned Slaughter
-- game: (paraphrase, Games Lantern) Priority ranged kills temporarily increase ranged damage.
T.dauntless_passive_ranged_dmg_on_elite_kill = { text = false }

-- Beatific Ballistics
-- game: (paraphrase, Games Lantern) Spending Faith empowers close ranged hits to apply Sanctification.
T.dauntless_passive_ranged_holy_debuff = {
	text = "Repeated hits on the same enemy count once until you spend ammo again. At the stack limit, a fresh application refreshes Sanctification.",
}

-- Emboldened by Persecution
-- game: (paraphrase, Games Lantern) Ranged kills restore Toughness over time.
T.dauntless_passive_ranged_kills_restore_toughness_over_time = {
	text = "Another ranged kill restarts the refill. It won't make the refill tick faster.",
}

-- Protection Through Persecution
-- game: (paraphrase, Games Lantern) Priority ranged kills stack protection until disabled.
T.dauntless_passive_ranged_specials_and_elite_kills_give_tdr = {
	values = {
		each = { "talent", "toughness_damage_taken_multiplier_per_stack", fmt = "pct" },
		count = { "talent", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.count end, fmt = "pct" },
	},
	text = "Max {total} Toughness Damage Reduction. The stacks have no timer, so a break between fights won't cost you the bonus.",
}

-- Shield of Faith
-- game: (paraphrase, Games Lantern) Faith grants damage resistance in steps.
T.dauntless_passive_reduced_damage_taken_based_on_current_ability_resource = {
	text = "Only full steps count. Spend enough Faith to drop below a step and you lose that step's protection immediately.",
}

-- Press the Advantage
-- game: (paraphrase, Games Lantern) Melee Weakspot hits build Rending.
T.dauntless_passive_rending_on_weakspot_hit = {
	values = {
		each = { "talent", "rending_multiplier", fmt = "pct" },
		count = { "talent", "max_stacks", fmt = "num" },
		total = { compute = function(r) return r.each * r.count end, fmt = "pct" },
	},
	text = "Max +{total} melee Rending. A Weakspot hit refreshes the timer on your stacks. You don't need a kill.",
}

-- Miraculous Resilience
-- game: (paraphrase, Games Lantern) Lethal damage starts a Faith drain instead of an immediate knockdown.
T.dauntless_passive_resist_death = {
	text = "If your Faith runs out while you're on your last Wound, you die instead of going down.",
}

-- Sanctified Protection
-- game: (paraphrase, Games Lantern) Nearby affected enemies grant Toughness protection.
T.dauntless_passive_sanctification_defense = {
	text = "Each living enemy counts once, even if it has both effects. Burns from teammates count too.",
}

-- Sanctified Punishment
-- game: (paraphrase, Games Lantern) Melee applies extra Sanctification to the first target.
T.dauntless_passive_sanctification_melee_hits = {
	text = "The hit must deal damage and leave the enemy alive. Killing the first target won't pass the bigger bonus along. At 30 Sanctification stacks, hits only refresh the timer.",
}

-- Sanctified Restoration
-- game: (paraphrase, Games Lantern) Nearby affected enemies restore Toughness.
T.dauntless_passive_sanctification_toughness = {
	text = "An enemy with both effects still counts once. A teammate's Burn or Sanctification counts just like yours.",
}

-- Sanctified Retribution
-- game: (paraphrase, Games Lantern) Damage triggers recovery and Sanctification.
T.dauntless_passive_sanctification_toughness_damage_taken = {
	text = "Toughness damage alone counts. Each hit restarts the refill. The attacker must survive to receive Sanctification. At 30 stacks, further applications only refresh its timer.",
}

-- Effort Brings Reward
-- game: (paraphrase, Games Lantern) Spending Stamina restores Toughness over time.
T.dauntless_passive_spent_stamina_replenish_toughness = {
	text = "Small Stamina costs add up. Any extra carries over toward the next refill. Spending more while the refill is active refreshes it once you reach the cost again.",
}

-- Expert Duellist
-- game: (paraphrase, Games Lantern) Blocks spend cost reduction stacks that recover after a pause.
T.dauntless_passive_stacking_block_cost_reduction = {
	values = {
		toughness = { "talent", "toughness", fmt = "pct" },
	},
	text = "Each block also restores {toughness} Toughness, even after you've spent your last stack. Blocking again restarts the wait for fresh stacks.",
}

-- Bloodlust
-- game: (paraphrase, Games Lantern) Melee kills restore Stamina once per attack.
T.dauntless_passive_stamina_on_melee_kill = { text = false }

-- Empowered by the Divine
-- game: (paraphrase, Games Lantern) Acts of Faith grant temporary Strength.
T.dauntless_passive_strength_on_ability_used = {
	text = "Using another Act of Faith refreshes the timer. The Strength bonuses don't stack.",
}

-- Unshakeable Belief
-- game: (paraphrase, Games Lantern) Stun immunity and Toughness protection.
T.dauntless_passive_stun_immunity = { text = false }

-- Unstoppable Crusader
-- game: (paraphrase, Games Lantern) Suppression immunity and temporary defense after ranged damage.
T.dauntless_passive_suppression_immune = {
	text = "Suppression alone won't start the protection. A ranged hit that takes only Toughness is enough.",
}

-- Hardened Warrior
-- game: (paraphrase, Games Lantern) Faith scales protection and spending grants recovery.
T.dauntless_passive_toughness_boost = {
	text = "The more of your Faith bar you have left, the stronger the protection. A new qualifying spend restarts the refill instead of adding a second one.",
}

-- Restored by Violence
-- game: (paraphrase, Games Lantern) Less Toughness restored per additional target.
T.dauntless_passive_toughness_on_hit = {
	text = "Melee and ranged hits both count. Hitting the same enemy again in one attack gives nothing extra and doesn't reduce the refill for the next enemy.",
}

-- Strength in Congregation
-- game: (paraphrase, Games Lantern) Nearby allies scale a shared Toughness refill.
T.dauntless_passive_toughness_share = {
	text = "Each eligible ally gets the full share. It isn't split among the group. Companions don't receive the refill.",
}

-- Shared Boon
-- game: (paraphrase, Games Lantern) Bonus replenishment and Toughness sharing.
T.dauntless_passive_toughness_sharing = {
	text = "Shared Boon uses the full amount of the refill, even if your Toughness is already full. A shared refill can't trigger another Shared Boon.",
}

-- Unkillable
-- game: (paraphrase, Games Lantern) Revives grant Faith and temporary survival.
T.dauntless_passive_unkillable_revive = {
	text = "Revives, ledge rescues and freeing netted or tied allies count. Anyone can help as long as the rescued ally is in your Coherency.",
}

-- Punishing Shot
-- game: (paraphrase, Games Lantern) Weakspot kills grant Toughness and protection.
T.dauntless_passive_weakspot_toughness = {
	text = "Both melee and ranged Weakspot kills count. The killing hit itself has to land on the Weakspot.",
}

-- Inviolable Onslaught
-- game: (paraphrase, Games Lantern) Heavy windups prevent interruption and slowing.
T.dauntless_passive_windup_is_uninterruptible = {
	text = "You're also immune to Stuns during windup. This includes the start of a light swing and shield block windups. Protection ends when the windup ends.",
}

-- Blessed Constitution
-- game: (paraphrase, Games Lantern) Extra Wound and resistance per maximum Wound.
T.dauntless_passive_wound_bonus = {
	text = "Losing a Wound won't lower this bonus. It uses your maximum Wounds, including the extra one from this talent.",
}

return T
end)())

return {
	blessings = blessings,
	talents = talents,
}
