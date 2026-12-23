-- Mastery Forge: levels a weapon family's mastery to max with one confirmed click in Brunt's Armoury.
-- How: with a weapon offer selected in Brunt's Armoury (CreditsGoodsVendorView, the credits_goods
-- store that sells every unlocked weapon of the class on demand), the "Level mastery" button opens
-- a confirm box with the cost estimate. On confirm it runs a loop, one weapon at a time:
--   buy one weapon -> upgrade it to the sacrifice minimum rarity if needed -> sacrifice it to its
--   own family (extract_weapon_mastery, one gear id per request, result checked) -> claim levels.
-- To save time, levels are claimed while the next weapon is bought and upgraded, and the wallets are
-- read during the sacrifice. Buy, upgrade and sacrifice never overlap each other, and a sacrifice
-- never overlaps a claim (both write the same mastery track).
-- It stops at max level, at the credit/plasteel reserve, on any failed request, when the player
-- leaves the shop, or when Stop is pressed. Only weapons bought in the current run are sacrificed,
-- never an equipped or favorited item.
--
-- Credits (method reference only, no code copied; the code here is Nick's own):
--   azmidiVRC - Quick Level Mastery (buy, upgrade, sacrifice and claim flow in the vendor views)
--   EduardoKenji - BetterInventory (auto-crafter safety rules: one request in flight, verify
--     returned gear ids, invalidate the wallet cache, never touch equipped/favorite items)
--   Zombine - buy_until_rating (sequential store purchases using the wallet's transaction id)
local mod = get_mod("MasteryForge")

local ButtonPassTemplates = require("scripts/ui/pass_templates/button_pass_templates")
local CraftingMechanicusSettings = require("scripts/settings/item/crafting_mechanicus_settings")
local Items = require("scripts/utilities/items")
local MasterItems = require("scripts/backend/master_items")
local Mastery = require("scripts/utilities/mastery")
local Promise = require("scripts/foundation/utilities/promise")
local UIFontSettings = require("scripts/managers/ui/ui_font_settings")
local UISoundEvents = require("scripts/settings/ui/ui_sound_events")
local UIWidget = require("scripts/managers/ui/ui_widget")
local WeaponTemplates = require("scripts/settings/equipment/weapon_templates/weapon_templates")

local VIEW_NAME = "credits_goods_vendor_view"
local VIEW_CLASS = "CreditsGoodsVendorView"
local DEFINITIONS_PATH = "scripts/ui/views/credits_goods_vendor_view/credits_goods_vendor_view_definitions"
local BUTTON = "masteryforge_button"
local STATUS = "masteryforge_status"
-- Xbox Y / PS Triangle (keyboard Q). Not used by Brunt's Armoury; see default_view_input_settings.
local GAMEPAD_ACTION = "hotkey_menu_special_2"
-- Seconds between steps. 0 = the next frame; the server's own answers set the speed.
local PACE = 0
-- Safety cap on rarity upgrades for one weapon.
local MAX_UPGRADE_STEPS = 4
-- Brunt's Armoury sells the lowest rarity; used only for the estimate (the run reads real rarity).
local ASSUMED_STORE_RARITY = 1
-- A request with no answer after this many seconds ends the run.
local REQUEST_TIMEOUT = 30
-- Extra tries when the server did not confirm the claimed levels.
local CLAIM_RETRIES = 2
-- Extra weapons allowed past the confirm box's estimate before the run stops anyway.
local CAP_MARGIN = 2
-- The run never buys more than this many times the confirm box's weapon count (plus CAP_MARGIN).
local CAP_FACTOR = 2
-- Typical mastery XP from one Brunt's weapon sacrificed to its own family, measured in real runs
-- (melee 7687, ranged 7705). Used only until the first run has saved the player's own average.
local TYPICAL_XP_PER_WEAPON = 7700

local run = nil -- the active run, or nil
local prep = nil -- set while the confirm data is being fetched
local popup_id = nil -- id of our open confirm popup

-- Purchases, upgrades, sacrifices and claims (of this run or an ended one) not answered yet. A new run
-- and the blessing unlock wait for them, so old and new work never mix.
local unanswered = 0

local finish -- forward declaration

-- ---------------------------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------------------------

-- 84000 -> "84,000"
local function fmt(n)
	if type(n) ~= "number" then
		return mod:localize("unknown")
	end

	local s = tostring(math.floor(n + 0.5))
	local sign = ""

	if s:sub(1, 1) == "-" then
		sign = "-"
		s = s:sub(2)
	end

	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()

	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end

	return sign .. out
end

local function log_error(where, err)
	mod:info("%s: %s", where, tostring(err))

	if type(err) == "table" then
		pcall(mod.dump, mod, err, where, 2)
	end
end

local function reserve(setting_id)
	local value = tonumber(mod:get(setting_id)) or 0

	return math.max(0, value)
end

local function balance(wallets, wallet_type)
	local wallet = wallets and wallets.by_type and wallets:by_type(wallet_type)
	local wallet_balance = wallet and wallet.balance

	return wallet_balance and wallet_balance.amount or 0
end

-- Credits and plasteel in a crafting cost list ({ { type = "credits", amount = n }, ... }).
local function sum_costs(costs)
	local credits, plasteel = 0, 0

	if type(costs) == "table" then
		for i = 1, #costs do
			local cost = costs[i]

			if cost.type == "credits" then
				credits = credits + (cost.amount or 0)
			elseif cost.type == "plasteel" then
				plasteel = plasteel + (cost.amount or 0)
			end
		end
	end

	return credits, plasteel
end

local function list_contains(list, value)
	if type(list) ~= "table" then
		return false
	end

	for i = 1, #list do
		if list[i] == value then
			return true
		end
	end

	return false
end

local function active_view()
	local ui = Managers.ui

	if not ui or not ui:view_active(VIEW_NAME) then
		return nil
	end

	local view = ui:view_instance(VIEW_NAME)

	if view and not rawget(view, "_destroyed") then
		return view
	end

	return nil
end

local function view_alive(view)
	return view ~= nil and active_view() == view and not Managers.ui:is_view_closing(VIEW_NAME)
end

-- Refreshes the Ordo Dockets / plasteel shown in the corner of Brunt's Armoury. That display is
-- owned by the background view; with wallets it redraws from them, without it re-fetches.
local function corner_wallets(wallets)
	local background = Managers.ui:view_instance("credits_vendor_background_view")

	if not background or not background._wallet_type then
		return
	end

	if wallets then
		background:_update_wallets_presentation(wallets)
	else
		background:_update_wallets()
	end
end

-- ---------------------------------------------------------------------------------------------
-- God roll: keep a bought weapon instead of sacrificing it when its base stats match the options
-- ---------------------------------------------------------------------------------------------

local function stat_display_name(item, stat_name)
	local template = item.weapon_template and WeaponTemplates[item.weapon_template]
	local definition = template and template.base_stats and template.base_stats[stat_name]

	return definition and definition.display_name
end

-- Keeps one god roll per dump stat (the lowest stat) in each run, so the player can pick later.
-- Returns the dump stat's display name, total and dump value when the weapon should be kept, else nil.
local function god_roll_match(r, item)
	if not mod:get("god_roll_keep") then
		return nil
	end

	local stats = item.base_stats

	if type(stats) ~= "table" or #stats == 0 then
		return nil
	end

	local total, lowest = 0, math.huge

	for i = 1, #stats do
		local value = tonumber(stats[i].value) or 0

		total = total + value
		lowest = math.min(lowest, value)
	end

	local total_points = math.floor(total * 100 + 0.5)

	if total_points < (tonumber(mod:get("god_roll_total")) or 380) then
		return nil
	end

	-- The dump stat is the lowest one; on a tie, take the first one not kept yet this run.
	for i = 1, #stats do
		local value = tonumber(stats[i].value) or 0
		local display_name = stats[i].name and stat_display_name(item, stats[i].name)
		-- Marks name some stats differently, so key by what the player sees.
		local key = display_name or stats[i].name

		if value <= lowest + 0.0001 and key and not r.god_dumps[key] then
			r.god_dumps[key] = true

			return display_name or "", total_points, math.floor(value * 100 + 0.5)
		end
	end

	return nil
end

local function close_popup()
	if popup_id then
		Managers.event:trigger("event_remove_ui_popup", popup_id)

		popup_id = nil
	end
end

-- Equipped in any loadout slot of the current character, or favorited.
local function is_protected(gear_id)
	if Items.is_item_id_favorited(gear_id) then
		return true
	end

	local player = Managers.player and Managers.player:local_player(1)
	local profile = player and player:profile()
	local loadout = profile and profile.loadout

	if loadout then
		for _, slot_item in pairs(loadout) do
			if type(slot_item) == "table" and slot_item.gear_id == gear_id then
				return true
			end
		end
	end

	return false
end

-- ---------------------------------------------------------------------------------------------
-- Game data: offer, sacrifice rules, costs, mastery
-- ---------------------------------------------------------------------------------------------

-- The selected Brunt's offer, if it is a buyable weapon with a mastery family.
local function offer_info(view)
	local offer = view and view._previewed_offer

	if not offer then
		return nil, "msg_select_weapon"
	end

	local sku = offer.sku
	local description = offer.description
	local loot_choices = description and description.lootChoices
	local master_id = loot_choices and loot_choices[1]
	local master_item = master_id and MasterItems.get_item(master_id)

	if not sku or sku.category ~= "item_instance" or not master_item or not master_item.parent_pattern or not Items.is_weapon(master_item.item_type) then
		return nil, "msg_not_weapon"
	end

	local price_data = offer.price and offer.price.amount
	local price = price_data and (price_data.discounted_price or price_data.amount)
	local widgets = view._widgets_by_name
	local purchase_button = widgets and widgets.purchase_button
	local purchase_disabled = not purchase_button or purchase_button.content.hotspot.disabled

	if offer.state ~= "active" or not price_data or price_data.type ~= "credits" or type(price) ~= "number" or purchase_disabled then
		return nil, "msg_cannot_buy"
	end

	return {
		offer = offer,
		master_item = master_item,
		pattern = master_item.parent_pattern,
		price = price,
		family = Items.weapon_card_display_name(master_item),
	}
end

-- Sacrifice rules from the backend (/data/crafting/settings/mastery), same reading as the game's
-- sacrifice view: minimum rarity is minimumRarity + 1.
local function sacrifice_settings()
	local settings = Managers.data_service.crafting:get_sacrifice_mastery_costs()

	if type(settings) ~= "table" or next(settings) == nil then
		return nil
	end

	return {
		min_rarity = settings.minimumRarity and settings.minimumRarity + 1 or 1,
		min_expertise = settings.minimumExpertiseLevel or 0,
		base_reward = settings.baseReward or 25,
		xp_per_expertise = settings.masteryXpPerExpertiseLevel or 30,
		same_family_multiplier = settings.sacrifice_muiltiplier or 6,
	}
end

-- Crafting costs and sacrifice rules are normally loaded at login; fetch them if missing.
local function ensure_backend_settings()
	local crafting_interface = Managers.backend.interfaces.crafting
	local promise = Promise.resolved()

	if not crafting_interface:crafting_costs() then
		promise = promise:next(function ()
			return crafting_interface:refresh_crafting_costs()
		end)
	end

	local settings = crafting_interface:sacrifice_mastery_costs()

	if type(settings) ~= "table" or next(settings) == nil then
		promise = promise:next(function ()
			return crafting_interface:refresh_sacrifice_mastery_costs()
		end)
	end

	return promise
end

-- Rarity upgrade cost for an item, from the game's own recipe.
local function upgrade_cost(item)
	local ok, costs = pcall(CraftingMechanicusSettings.recipes.upgrade_item.get_costs, {
		item = item,
	})

	if ok and type(costs) == "table" then
		return costs
	end

	return nil
end

-- Upper estimate of upgrade costs from store rarity to the sacrifice minimum. The recipe scales
-- cost by base item level and uses level 380 when it is unknown, so this is the high end.
local function estimate_upgrades(item_type, min_rarity)
	local credits, plasteel = 0, 0

	for rarity = ASSUMED_STORE_RARITY, min_rarity - 1 do
		local costs = upgrade_cost({
			item_type = item_type,
			rarity = rarity,
		})

		if not costs then
			return nil, nil
		end

		local c, p = sum_costs(costs)

		credits = credits + c
		plasteel = plasteel + p
	end

	return credits, plasteel
end

-- Lowest mastery XP one same-family weapon gives, using the game's sacrifice formula:
-- (baseReward + ((expertise - minimumExpertiseLevel) / expertise_multiplier + 1) * masteryXpPerExpertiseLevel) * multiplier
-- with expertise = minimumExpertiseLevel (worst case), so the weapon count is an upper estimate.
local function min_xp_per_weapon(sac)
	return (sac.base_reward + sac.xp_per_expertise) * sac.same_family_multiplier
end

local function xp_to_max(mastery_data)
	local milestones = mastery_data and mastery_data.milestones

	if not milestones or #milestones == 0 then
		return nil
	end

	return Mastery.get_xp_for_max_level(mastery_data)
end

-- ---------------------------------------------------------------------------------------------
-- Widgets
-- ---------------------------------------------------------------------------------------------

local function status_text(r)
	return mod:localize("progress", r.level, r.max_level, r.sacrificed, fmt(r.credits_spent), fmt(r.plasteel_spent))
end

local function refresh_widgets(view)
	local widgets = view and view._widgets_by_name
	local button = widgets and widgets[BUTTON]

	if not button then
		return
	end

	local purchase_button = widgets.purchase_button
	local running = run ~= nil and run.view == view
	local purchase_visible = purchase_button and purchase_button.content.visible
	local purchase_disabled = not purchase_button or purchase_button.content.hotspot.disabled

	button.content.visible = running or purchase_visible == true
	button.content.original_text = Utf8.upper(mod:localize(running and "button_stop" or "button_level"))

	if running then
		button.content.hotspot.disabled = false

		if purchase_button then
			purchase_button.content.hotspot.disabled = true
		end
	else
		button.content.hotspot.disabled = purchase_disabled or prep ~= nil or popup_id ~= nil or run ~= nil
	end

	local status = widgets[STATUS]

	if status then
		status.content.visible = running
		status.content.text = running and status_text(run) or ""
	end
end

mod:hook_require(DEFINITIONS_PATH, function (definitions)
	local widget_definitions = definitions and definitions.widget_definitions
	local scenegraph_definition = definitions and definitions.scenegraph_definition

	if not widget_definitions or not scenegraph_definition or widget_definitions[BUTTON] then
		return
	end

	-- Right of the purchase button, same height.
	scenegraph_definition[BUTTON] = {
		horizontal_alignment = "left",
		parent = "purchase_button",
		vertical_alignment = "top",
		size = {
			280,
			46,
		},
		position = {
			320,
			0,
			1,
		},
	}
	scenegraph_definition[STATUS] = {
		horizontal_alignment = "left",
		parent = BUTTON,
		vertical_alignment = "top",
		size = {
			460,
			60,
		},
		position = {
			0,
			54,
			1,
		},
	}

	local status_style = table.clone(UIFontSettings.body_small)

	status_style.text_horizontal_alignment = "left"
	status_style.text_vertical_alignment = "top"

	widget_definitions[BUTTON] = UIWidget.create_definition(table.clone(ButtonPassTemplates.terminal_button), BUTTON, {
		gamepad_action = GAMEPAD_ACTION,
		original_text = Utf8.upper(mod:localize("button_level")),
		visible = false,
		hotspot = {
			on_pressed_sound = UISoundEvents.default_click,
		},
	})
	widget_definitions[STATUS] = UIWidget.create_definition({
		{
			pass_type = "text",
			style_id = "text",
			value = "",
			value_id = "text",
			style = status_style,
		},
	}, STATUS, {
		visible = false,
	})
end)

-- ---------------------------------------------------------------------------------------------
-- The run: one weapon at a time; only the level claim and the wallet read run beside it
-- ---------------------------------------------------------------------------------------------

local function schedule(step)
	if run then
		run.next_step = step
		run.delay = PACE
	end
end

-- Called right before something that changes the account is sent. step: "buy", "upgrade", "sacrifice".
local function mark_sent(r, step)
	r.sent = step
	unanswered = unanswered + 1
end

local function mark_answered(r)
	if r.sent then
		unanswered = unanswered - 1
	end
end

-- The run ended (timeout or mod turned off) before the server answered a purchase, upgrade or
-- sacrifice. The summary said so; this tells how that last step really ended.
local function late_answer(r, ok, err)
	if not r.sent then
		return
	end

	mod:info("late answer after the run ended (%s): %s", r.sent, ok and "done" or "failed")

	if not ok then
		log_error("late answer", err)
	end

	mod:notify(mod:localize(ok and "late_" .. r.sent or "late_failed"))
end

-- Runs one server request for the current run. on_ok gets the result; any failure ends the run.
-- r.sent names the step ("buy", "upgrade", "sacrifice") once something that changes the account has
-- really been sent.
local function request(make_promise, on_ok, fail_key)
	local r = run

	if not r then
		return
	end

	r.busy = true
	r.busy_t = 0
	r.sent = nil

	local ok, promise = pcall(make_promise)

	if not ok or type(promise) ~= "table" or not promise.next then
		mark_answered(r)

		r.busy = false

		finish(fail_key, promise)

		return
	end

	local function settled()
		mark_answered(r)
	end

	promise:next(settled, settled)
	promise:next(function (result)
		if run ~= r then
			late_answer(r, true)

			return
		end

		r.busy = false

		local ok_cb, err = pcall(on_ok, result)

		if not ok_cb then
			finish("fail_error", err)
		end
	end):catch(function (err)
		if run ~= r then
			late_answer(r, false, err)

			return
		end

		r.busy = false

		finish(r.fail_override or fail_key, err)
	end)
end

local step_check, step_buy, step_upgrade, step_sacrifice
local NOT_SENT = {} -- answer of a purchase or upgrade that was called off before it was sent

-- A side request (level claim or wallet read) that runs beside the main steps. It never ends the
-- run by itself: a purchase may be in flight, and its weapon must still be counted. The main steps
-- look at the result when they need it. Fields: busy, t (seconds waited), result, failed, err.
local function side_request(make_promise, is_claim)
	local side = { busy = true, t = 0 }
	local ok, promise = pcall(make_promise)

	if not ok or type(promise) ~= "table" or not promise.next then
		side.busy = false
		side.failed = true
		side.err = promise

		return side
	end

	if is_claim then
		unanswered = unanswered + 1
	end

	promise:next(function (result)
		if is_claim then
			unanswered = unanswered - 1
		end

		if side.busy then
			side.busy = false
			side.result = result
		end
	end, function (err)
		if is_claim then
			unanswered = unanswered - 1
		end

		if side.busy then
			side.busy = false
			side.failed = true
			side.err = err
		end
	end)

	return side
end

local function update_side(side, dt)
	if side and side.busy then
		side.t = side.t + dt

		if side.t > REQUEST_TIMEOUT then
			side.busy = false
			side.failed = true
			side.timed_out = true
		end
	end
end

local function fetch_wallets()
	local store = Managers.data_service.store

	store:invalidate_wallets_cache()

	return store:combined_wallets()
end

-- Starts claiming the levels the XP in md reached (the game's own claim chain).
local function start_claim(xp_before, tries, make_promise)
	local r = run
	local md = r.md
	local first, last = Mastery.get_levels_to_claim(md, md.current_xp)
	local claim = side_request(make_promise or function ()
		return Managers.data_service.mastery:claim_levels_by_new_exp(md)
	end, true)

	claim.xp_before = xp_before
	claim.tries = tries
	-- The level that must be claimed when this is done, or nil when no new level was reached.
	claim.need = first <= last and last or nil
	r.claim = claim
end

-- Reads the mastery from the server again and claims whatever is still missing.
local function claim_again()
	local r = run
	local mastery = Managers.data_service.mastery

	return mastery:get_mastery_by_pattern(r.info.pattern):next(function (md)
		if type(md) ~= "table" or not md.milestones or not md.claimed_level and (md.current_xp or 0) <= 0 then
			return nil
		end

		local first, last = Mastery.get_levels_to_claim(md, md.current_xp)

		-- The run ended meanwhile, or everything is claimed already.
		if run ~= r or first > last then
			return md
		end

		return mastery:claim_levels_by_new_exp(md)
	end)
end

-- Takes in a finished level claim. Returns true when the calling step may go on; false when it must
-- not (still waiting, or the run just ended).
local function claim_settled(step)
	local r = run
	local claim = r.claim

	if not claim then
		return true
	end

	if claim.busy then
		schedule(step)

		return false
	end

	r.claim = nil

	if claim.failed then
		finish(claim.timed_out and "fail_timeout" or "fail_claim", claim.err)

		return false
	end

	local data = claim.result
	local valid = type(data) == "table" and data.mastery_id == r.info.pattern and data.milestones

	-- The game hides a failed claim, so check that the server really has the levels claimed.
	if claim.need and (not valid or (data.claimed_level or -1) < claim.need) then
		if claim.tries < CLAIM_RETRIES then
			start_claim(claim.xp_before, claim.tries + 1, claim_again)
			r.claim.bought = claim.bought
			schedule(step)
		elseif valid and (data.current_xp or 0) <= claim.xp_before then
			finish("fail_no_progress")
		else
			finish("fail_claim", "levels not confirmed")
		end

		return false
	end

	if valid then
		r.md = data
	end

	-- The server's XP must have gone up, or buying more would only spend money.
	if (r.md.current_xp or 0) <= claim.xp_before then
		finish("fail_no_progress")

		return false
	end

	local level_before = r.level

	r.level = r.md.mastery_level or r.level

	if r.level > level_before and mod:get("notify_level_ups") then
		mod:notify(mod:localize("level_up", r.info.family, r.level))
	end

	if view_alive(r.view) then
		refresh_widgets(r.view)
	end

	return true
end

-- Why the run should end now, or nil to go on with another weapon.
local function end_reason(r)
	if r.stop_reason then
		return r.stop_reason
	end

	if not view_alive(r.view) then
		return "done_left"
	end

	local xp_left = xp_to_max(r.md)

	if not xp_left then
		return "fail_error", "no mastery data"
	end

	if xp_left <= 0 then
		return "done_max"
	end

	if r.info.offer.state ~= "active" then
		return "done_offer"
	end

	-- Never buy more than the confirm box promised (plus a small margin).
	if r.bought >= r.max_weapons then
		return "done_cap"
	end

	return nil
end

-- Stop was pressed or the shop was left: nothing new may be sent. A weapon in hand stays in the inventory.
local function halted(r)
	return r.stop_reason ~= nil or not view_alive(r.view)
end

-- True when buying and upgrading one more weapon would go below a reserve.
local function below_reserve(r, wallets)
	local need_credits = r.info.price + (r.upgrade_credits or 0)
	local need_plasteel = r.upgrade_plasteel or 0

	return balance(wallets, "credits") - need_credits < reserve("credit_reserve") or balance(wallets, "plasteel") - need_plasteel < reserve("plasteel_reserve")
end

-- Reserve check with fresh wallets, then buy.
local function check_wallets(wallets)
	local r = run

	-- Live Ordo Dockets / plasteel in the corner, from the wallets just fetched (no extra request).
	-- The corner amounts belong to Brunt's background view; the shop view keeps its own copy.
	if view_alive(r.view) then
		pcall(r.view._update_wallets_presentation, r.view, wallets)
		pcall(corner_wallets, wallets)
	end

	if below_reserve(r, wallets) then
		r.stop_reason = r.stop_reason or "done_reserve"

		return schedule(step_check)
	end

	schedule(step_buy)
end

-- Start of each cycle: stop conditions, then the reserve check.
step_check = function ()
	local r = run

	-- A claim that already answered is taken in first, so a problem stops the run before it buys.
	if r.claim and not r.claim.busy and not claim_settled(step_check) then
		return
	end

	local reason, err = end_reason(r)

	if reason then
		-- Let the last levels be claimed first. The server's answer can also change the reason.
		if r.claim then
			return schedule(step_check)
		end

		return finish(reason, err)
	end

	local side = r.wallets

	if side and side.busy then
		return schedule(step_check)
	end

	r.wallets = nil

	if side and not side.failed and side.result then
		return check_wallets(side.result)
	end

	-- First weapon, a kept god roll, or the early read failed: read the wallets now.
	request(fetch_wallets, check_wallets, "fail_error")
end

step_buy = function ()
	local r = run

	-- Stop, leaving the shop or a claim answer can arrive while the wallets were read.
	if r.claim and not r.claim.busy and not claim_settled(step_buy) then
		return
	end

	if end_reason(r) then
		return schedule(step_check)
	end

	-- At most one purchase per open claim (a kept god roll skips the sacrifice that waits for it).
	if r.claim and r.claim.bought then
		return schedule(step_buy)
	end

	local store = Managers.data_service.store

	request(function ()
		return store:combined_wallets():next(function (wallets)
			if run ~= r then
				return Promise.rejected("run ended")
			end

			if halted(r) or r.claim and r.claim.failed then
				return NOT_SENT
			end

			-- Checked again with exactly the wallets that pay: they or the reserve may have changed.
			if below_reserve(r, wallets) then
				r.stop_reason = "done_reserve"

				return NOT_SENT
			end

			mark_sent(r, "buy")

			if r.claim then
				r.claim.bought = true
			end

			return store:purchase_item_with_wallet(r.info.offer, wallets:by_type("credits"))
		end)
	end, function (result)
		if result == NOT_SENT then
			return schedule(step_check)
		end

		if type(result) ~= "table" then
			return finish("fail_purchase")
		end

		if result.offer and result.offer.state then
			r.info.offer.state = result.offer.state
		end

		local items = result.items
		local count = type(items) == "table" and #items or 0
		local paid = result.amount and result.amount.amount or r.info.price

		r.credits_spent = r.credits_spent + paid
		r.purchase_spent = r.purchase_spent + paid

		if count ~= 1 then
			r.kept = r.kept + count

			return finish("fail_item")
		end

		local item_data = items[1]
		local gear_id = item_data.uuid or item_data.gear_id
		local item = gear_id and MasterItems.get_item_instance(item_data, gear_id)

		r.kept = r.kept + 1

		if not item or item.parent_pattern ~= r.info.pattern then
			return finish("fail_item")
		end

		r.bought = r.bought + 1
		r.item = item
		r.gear_id = item.gear_id or gear_id
		r.bought_this_run[r.gear_id] = true
		r.upgrade_steps = 0

		-- A god roll is kept (not upgraded, not sacrificed) and the run goes on to the next weapon.
		local ok_match, dump_name, total, dump_value = pcall(god_roll_match, r, item)

		if ok_match and dump_name then
			local stat_text = dump_name ~= "" and Localize(dump_name) or "?"

			r.god_kept = r.god_kept + 1
			r.max_weapons = r.max_weapons + 1
			r.bought_this_run[r.gear_id] = nil
			r.item = nil
			r.gear_id = nil

			mod:notify(mod:localize("god_roll_kept", r.info.family, total, stat_text, dump_value))

			return schedule(step_check)
		end

		-- Expertise comes from base stats, so check it before paying for any upgrade.
		local expertise_text, has_expertise = Items.expertise_level(item, true)

		if not has_expertise or (tonumber(expertise_text) or 0) < r.sac.min_expertise then
			return finish("fail_expertise")
		end

		schedule(step_upgrade)
	end, "fail_purchase")
end

-- Upgrades the bought weapon one rarity step per request until it meets the sacrifice minimum.
step_upgrade = function ()
	local r = run

	if halted(r) then
		return schedule(step_check)
	end

	-- If the last claim already failed, stop before paying for this weapon's upgrade.
	if r.claim and not r.claim.busy and not claim_settled(step_upgrade) then
		return
	end

	local item = r.item

	if (item.rarity or 0) >= r.sac.min_rarity then
		return step_sacrifice()
	end

	local recipe = CraftingMechanicusSettings.recipes.upgrade_item

	if r.upgrade_steps >= MAX_UPGRADE_STEPS or not recipe.is_valid_item(item) then
		return finish("fail_upgrade")
	end

	local costs = upgrade_cost(item)

	if not costs then
		return finish("fail_upgrade")
	end

	local cost_credits, cost_plasteel = sum_costs(costs)
	local store = Managers.data_service.store

	r.fail_override = nil

	request(function ()
		return store:combined_wallets():next(function (wallets)
			-- Never spend for a run that ended while the wallets were read.
			if run ~= r then
				return Promise.rejected("run ended")
			end

			if halted(r) or r.claim and r.claim.failed then
				return NOT_SENT
			end

			if balance(wallets, "credits") - cost_credits < reserve("credit_reserve") or balance(wallets, "plasteel") - cost_plasteel < reserve("plasteel_reserve") then
				r.fail_override = "fail_upgrade_cost"

				return Promise.rejected("reserve")
			end

			mark_sent(r, "upgrade")

			return Managers.data_service.crafting:upgrade_weapon_rarity(r.gear_id, costs)
		end)
	end, function (results)
		-- The step itself sorts out why (stopped, or the level claim failed).
		if results == NOT_SENT then
			return schedule(step_upgrade)
		end

		local entry = type(results) == "table" and results.items and results.items[1]
		local gear = entry and entry.gear
		local new_item = gear and MasterItems.get_item_instance(gear, r.gear_id)

		r.credits_spent = r.credits_spent + cost_credits
		r.plasteel_spent = r.plasteel_spent + cost_plasteel
		r.cur_up_credits = (r.cur_up_credits or 0) + cost_credits
		r.cur_up_plasteel = (r.cur_up_plasteel or 0) + cost_plasteel

		if not new_item or (new_item.rarity or 0) <= (item.rarity or 0) then
			return finish("fail_upgrade")
		end

		r.item = new_item
		r.upgrade_steps = r.upgrade_steps + 1

		schedule(step_upgrade)
	end, "fail_upgrade")
end

-- Sacrifices exactly the weapon bought in this cycle to its own family, and checks the result:
-- the game resolves a failed batch with amount 0 and without the gear id.
step_sacrifice = function ()
	local r = run

	if halted(r) then
		return schedule(step_check)
	end

	-- Nothing spends money until the next purchase, so its wallet check can start now.
	if not r.wallets then
		r.wallets = side_request(fetch_wallets)
	end

	if not claim_settled(step_sacrifice) then
		return
	end

	local gear_id = r.gear_id
	local expertise_text, has_expertise = Items.expertise_level(r.item, true)
	local expertise = tonumber(expertise_text) or 0

	if not has_expertise or expertise < r.sac.min_expertise then
		return finish("fail_expertise")
	end

	if not r.bought_this_run[gear_id] or is_protected(gear_id) then
		return finish("fail_protected")
	end

	request(function ()
		mark_sent(r, "sacrifice")

		return Managers.data_service.crafting:extract_weapon_mastery(r.info.pattern, {
			gear_id,
		})
	end, function (data)
		local amount = type(data) == "table" and tonumber(data.amount) or 0

		local consumed = type(data) == "table" and list_contains(data.gear_ids, gear_id)

		if amount <= 0 or not consumed then
			if consumed then
				-- The weapon is gone even though no XP came back: don't report it as kept.
				r.bought_this_run[gear_id] = nil
				r.kept = r.kept - 1
			end

			return finish("fail_sacrifice")
		end

		local xp_before = r.md.current_xp or 0

		r.bought_this_run[gear_id] = nil
		r.kept = r.kept - 1
		r.sacrificed = r.sacrificed + 1
		r.xp_gained = r.xp_gained + amount
		r.sac_up_credits = r.sac_up_credits + (r.cur_up_credits or 0)
		r.sac_up_plasteel = r.sac_up_plasteel + (r.cur_up_plasteel or 0)
		r.cur_up_credits = 0
		r.cur_up_plasteel = 0
		r.item = nil
		r.gear_id = nil
		r.md.current_xp = (r.md.current_xp or 0) + amount
		r.md.mastery_level = Mastery.get_level_by_xp(r.md, r.md.current_xp)

		-- Claims any levels the new XP reached while the next weapon is bought. The next sacrifice
		-- waits for it, so a claim problem costs one weapon at most, and that weapon stays in the
		-- inventory.
		start_claim(xp_before, 0)

		schedule(step_check)
	end, "fail_sacrifice")
end

finish = function (reason, err)
	local r = run

	if not r then
		return
	end

	run = nil

	-- A claim can still be on its way when something else ends the run; the XP itself is already in.
	r.level = r.md.mastery_level or r.level

	if err ~= nil then
		log_error("run ended (" .. tostring(reason) .. ")", err)
	end

	local message = mod:localize("summary", mod:localize(reason), r.start_level, r.level, r.sacrificed, fmt(r.credits_spent), fmt(r.plasteel_spent))

	if r.god_kept > 0 then
		message = message .. mod:localize("summary_god", r.god_kept)
	end

	-- Ended with the last step still unanswered: say so instead of guessing how it went.
	local unsettled = r.busy and r.sent
	local kept = r.kept - r.god_kept - (unsettled == "sacrifice" and 1 or 0)

	if kept > 0 then
		message = message .. mod:localize("summary_kept", kept)
	end

	if unsettled then
		message = message .. mod:localize("summary_unsettled", mod:localize("step_" .. unsettled))
	end

	mod:notify(message)

	-- Remember real per-weapon numbers so the next confirm box shows a close estimate.
	-- Kept per weapon type (melee and ranged upgrades cost differently); only sacrificed weapons count.
	if r.sacrificed > 0 then
		local n = r.sacrificed
		local key = tostring(r.info.master_item.item_type)

		pcall(mod.set, mod, "learned_xp_" .. key, math.floor(r.xp_gained / n + 0.5))
		pcall(mod.set, mod, "learned_upgrade_credits_" .. key, math.floor(r.sac_up_credits / n + 0.5))
		pcall(mod.set, mod, "learned_upgrade_plasteel_" .. key, math.floor(r.sac_up_plasteel / n + 0.5))
	end

	if view_alive(r.view) then
		pcall(r.view._update_wallets, r.view)
		pcall(corner_wallets, nil)
		refresh_widgets(r.view)
	end
end

local function start_run(view, info, md, sac, estimate)
	if run or not view_alive(view) or info.offer.state ~= "active" then
		return
	end

	if unanswered > 0 then
		mod:notify(mod:localize("msg_unanswered"))

		return
	end

	Managers.data_service.store:invalidate_wallets_cache()

	run = {
		view = view,
		info = info,
		md = md,
		sac = sac,
		start_level = md.mastery_level or 0,
		level = md.mastery_level or 0,
		max_level = Mastery.get_mastery_max_level(md),
		upgrade_credits = estimate.upgrade_credits,
		upgrade_plasteel = estimate.upgrade_plasteel,
		max_weapons = (estimate.weapons or 0) + CAP_MARGIN,
		bought = 0,
		sacrificed = 0,
		kept = 0,
		credits_spent = 0,
		purchase_spent = 0,
		plasteel_spent = 0,
		xp_gained = 0,
		god_kept = 0,
		god_dumps = {},
		sac_up_credits = 0,
		sac_up_plasteel = 0,
		cur_up_credits = 0,
		cur_up_plasteel = 0,
		bought_this_run = {},
		busy = false,
		delay = 0,
		next_step = step_check,
	}

	refresh_widgets(view)
end

local function request_stop()
	if run and not run.stop_reason then
		run.stop_reason = "done_user"

		mod:notify(mod:localize("msg_stop_requested"))
	end
end

-- Called every frame by DMF, so a request that is already sent is still counted after the shop closes.
mod.update = function (dt)
	local r = run

	if not r then
		return
	end

	update_side(r.claim, dt)
	update_side(r.wallets, dt)

	-- A request that never answers would lock the run forever: end it (late answers are ignored).
	if r.busy then
		r.busy_t = (r.busy_t or 0) + dt

		if r.busy_t > REQUEST_TIMEOUT then
			finish("fail_timeout")
		end

		return
	end

	if not r.next_step then
		return
	end

	r.delay = r.delay - dt

	if r.delay > 0 then
		return
	end

	local step = r.next_step

	r.next_step = nil

	local ok, err = pcall(step)

	if not ok then
		finish("fail_error", err)
	end
end

-- ---------------------------------------------------------------------------------------------
-- Confirm popup
-- ---------------------------------------------------------------------------------------------

local function show_confirm(view, info, wallets, md)
	local xp_left = xp_to_max(md)

	if not xp_left then
		mod:notify(mod:localize("msg_server"))

		return
	end

	if xp_left <= 0 then
		mod:notify(mod:localize("msg_already_max", info.family))

		return
	end

	local sac = sacrifice_settings()

	if not sac then
		mod:notify(mod:localize("msg_server"))

		return
	end

	local upgrade_credits, upgrade_plasteel = estimate_upgrades(info.master_item.item_type, sac.min_rarity)
	local worst_weapons = math.ceil(xp_left / min_xp_per_weapon(sac))
	-- After one run, use the real averages from that run; before that, a typical weapon's XP.
	local key = tostring(info.master_item.item_type)
	local learned_xp = tonumber(mod:get("learned_xp_" .. key))
	local learned = learned_xp and learned_xp > 0
	local est_up_credits = learned and tonumber(mod:get("learned_upgrade_credits_" .. key)) or upgrade_credits or 0
	local est_up_plasteel = learned and tonumber(mod:get("learned_upgrade_plasteel_" .. key)) or upgrade_plasteel or 0
	local weapons = math.min(worst_weapons, math.ceil(xp_left / (learned and learned_xp or TYPICAL_XP_PER_WEAPON)))
	-- Affordability uses the same high-end costs as the run's reserve check, so it never overpromises.
	local per_weapon_credits = info.price + (upgrade_credits or 0)
	local per_weapon_plasteel = upgrade_plasteel or 0
	local credits = balance(wallets, "credits")
	local plasteel = balance(wallets, "plasteel")
	local credit_reserve = reserve("credit_reserve")
	local plasteel_reserve = reserve("plasteel_reserve")
	local affordable = math.floor((credits - credit_reserve) / per_weapon_credits)

	if per_weapon_plasteel > 0 then
		affordable = math.min(affordable, math.floor((plasteel - plasteel_reserve) / per_weapon_plasteel))
	end

	if affordable < 1 then
		mod:notify(mod:localize("msg_cannot_afford"))

		return
	end

	local lines = {
		mod:localize("popup_levels", md.mastery_level or 0, Mastery.get_mastery_max_level(md)),
		mod:localize(learned and "popup_cost" or "popup_cost_first", fmt(weapons * (info.price + est_up_credits)), fmt(weapons * est_up_plasteel), weapons),
		mod:localize("popup_wallet", fmt(credits), fmt(plasteel)),
	}

	if credit_reserve > 0 or plasteel_reserve > 0 then
		lines[#lines + 1] = mod:localize("popup_reserve", fmt(credit_reserve), fmt(plasteel_reserve))
	end

	if affordable < weapons then
		lines[#lines + 1] = mod:localize("popup_short", affordable)
	end

	local estimate = {
		-- Safety cap: room for weak rolls, but never far past the cost shown in the box.
		weapons = math.min(worst_weapons, weapons * CAP_FACTOR),
		upgrade_credits = upgrade_credits,
		upgrade_plasteel = upgrade_plasteel,
	}
	local context = {
		title_text_unlocalized = mod:localize("popup_title", info.family),
		description_text_unlocalized = table.concat(lines, "\n"),
		options = {
			-- Cancel first, so a stray gamepad confirm press cancels instead of spending.
			{
				close_on_pressed = true,
				hotkey = "back",
				no_localization = true,
				text = mod:localize("popup_cancel"),
				callback = function ()
					popup_id = nil
				end,
			},
			{
				close_on_pressed = true,
				no_localization = true,
				text = mod:localize("popup_confirm"),
				callback = function ()
					popup_id = nil

					local ok, err = pcall(start_run, view, info, md, sac, estimate)

					if not ok then
						log_error("start_run", err)
						mod:notify(mod:localize("msg_server"))
					end
				end,
			},
		},
	}

	Managers.event:trigger("event_show_ui_popup", context, function (id)
		popup_id = id
	end)
end

-- Fetches what the confirm box needs, one request at a time.
local function prepare(view, info)
	local store = Managers.data_service.store
	local wallets
	local token = {}

	prep = token

	local function fail(err)
		log_error("prepare", err)

		-- Left the shop meanwhile: nothing to tell the player.
		if prep ~= token then
			return
		end

		prep = nil

		mod:notify(mod:localize("msg_server"))
	end

	local ok, promise = pcall(function ()
		return ensure_backend_settings():next(function ()
			store:invalidate_wallets_cache()

			return store:combined_wallets()
		end):next(function (result)
			wallets = result

			return Managers.data_service.mastery:get_mastery_by_pattern(info.pattern)
		end):next(function (md)
			if prep ~= token then
				return
			end

			prep = nil

			if not view_alive(view) or run then
				return
			end

			local ok_show, err = pcall(show_confirm, view, info, wallets, md)

			if not ok_show then
				log_error("show_confirm", err)
				mod:notify(mod:localize("msg_server"))
			end
		end)
	end)

	if not ok or type(promise) ~= "table" or not promise.catch then
		fail(promise)

		return
	end

	promise:catch(fail)
end

-- Button, keyboard key and Xbox Y / PS Triangle all come here.
local function activate(view)
	if not view then
		return
	end

	if run then
		if run.view == view then
			request_stop()
		end

		return
	end

	if popup_id then
		return
	end

	if prep then
		mod:notify(mod:localize("msg_busy"))

		return
	end

	if unanswered > 0 then
		mod:notify(mod:localize("msg_unanswered"))

		return
	end

	local info, err_key = offer_info(view)

	if not info then
		mod:notify(mod:localize(err_key))

		return
	end

	prepare(view, info)
end

mod.activate = activate

-- DMF keybind (function_call).
-- ---------------------------------------------------------------------------------------------
-- Blessings: spend all blessing points on the weapon's blessing screen (mastery_view), cheapest
-- tier first, through the game's own unlock path. The game sends the purchases when you leave.
-- ---------------------------------------------------------------------------------------------

local MASTERY_VIEW = "mastery_view"

local function mastery_view()
	local ui = Managers.ui

	if not ui or not ui:view_active(MASTERY_VIEW) or ui:is_view_closing(MASTERY_VIEW) then
		return nil
	end

	return ui:view_instance(MASTERY_VIEW)
end

local last_fill_time = -math.huge

mod.fill_blessings = function (view)
	mod:info("blessing fill pressed (view %s, widgets %s, mastery %s)", tostring(view ~= nil), tostring(view and view._trait_widgets ~= nil), tostring(view and view._mastery ~= nil))

	-- The legend button and the input hook can both see one press: act once.
	local now = os.clock()

	if now - last_fill_time < 0.5 then
		return
	end

	last_fill_time = now

	if not view or not view._trait_widgets or not view._mastery or view._purchasing_trait then
		return
	end

	if view._wintracks_focused then
		mod:notify(mod:localize("bless_focus"))

		return
	end

	-- Levels still being claimed (by a run or the game) change the points: wait for them.
	if unanswered > 0 or Managers.data_service.mastery:is_mastery_claim_in_progress(view._mastery.mastery_id) then
		mod:notify(mod:localize("msg_unanswered"))

		return
	end

	local events = Managers.event
	local old_trigger = rawget(events, "trigger")
	local trigger = events.trigger
	local count, spent = 0, 0

	-- One summary instead of a "blessing granted" toast per tier.
	rawset(events, "trigger", function (self, event_name, kind, ...)
		if event_name == "event_add_notification_message" and kind == "item_granted" then
			return
		end

		return trigger(self, event_name, kind, ...)
	end)

	local ok, err = pcall(function ()
		for _ = 1, 200 do
			local best_widget, best

			for i = 1, #view._trait_widgets do
				local widget = view._trait_widgets[i]
				local config = widget.content and widget.content.element

				-- The game leaves the old tier's price on a blessing after an unlock: use the next tier's.
				if config and config.traits and config.next_rarity and config.rarity ~= config.next_rarity then
					config.cost = Mastery.get_trait_cost(config.next_rarity) or config.cost
				end

				if config and config.traits and config.cost and view:_can_trait_be_acquired(config) then
					if not best or config.cost < best.cost or (config.cost == best.cost and config.next_rarity < best.next_rarity) then
						best_widget, best = widget, config
					end
				end
			end

			if not best then
				break
			end

			local points_before = view._mastery.points_available
			local cost = best.cost

			view:_cb_trait_left_pressed(best_widget, best)

			if view._mastery.points_available >= points_before then
				break
			end

			count = count + 1
			spent = spent + cost
		end
	end)

	rawset(events, "trigger", old_trigger)

	if not ok then
		log_error("blessing fill", err)
	end

	if count > 0 then
		mod:notify(mod:localize("bless_done", count, spent, view._mastery.points_available or 0))
	else
		mod:notify(mod:localize("bless_none"))
	end
end

local mastery_input_hooked = nil

mod:hook_require("scripts/ui/views/mastery_view/mastery_view", function (MasteryView)
	MasteryView.cb_masteryforge_fill = function (self)
		if mod:is_enabled() then
			mod.fill_blessings(self)
		end
	end

	-- Backup for the legend button: Q / Xbox Y / PS Triangle on the blessing grid.
	-- hook_require runs again each time the view file is required; hook once per class table
	-- (a second hook_safe logs "Attempting to rehook active hook [_handle_input]").
	if mastery_input_hooked == MasteryView then
		return
	end

	mastery_input_hooked = MasteryView

	mod:hook_safe(MasteryView, "_handle_input", function (self, input_service)
		if mod:is_enabled() and input_service and not self._wintracks_focused and not (self._tutorial_overlay and self._tutorial_overlay:is_active()) and input_service:get(GAMEPAD_ACTION) then
			mod.fill_blessings(self)
		end
	end)
end)

mod:hook_require("scripts/ui/views/mastery_view/mastery_view_definitions", function (definitions)
	local legend = definitions.legend_inputs

	if not legend then
		return
	end

	for i = 1, #legend do
		if legend[i].on_pressed_callback == "cb_masteryforge_fill" then
			return
		end
	end

	legend[#legend + 1] = {
		alignment = "right_alignment",
		display_name = "loc_masteryforge_fill_blessings",
		input_action = GAMEPAD_ACTION,
		on_pressed_callback = "cb_masteryforge_fill",
		visibility_function = function (parent)
			local mastery = parent._mastery

			return mod:is_enabled() and mastery ~= nil and (mastery.points_available or 0) > 0 and not parent._wintracks_focused
		end,
	}
end)

mod:add_global_localize_strings({
	loc_masteryforge_fill_blessings = {
		en = "Unlock all blessings",
	},
})

mod.on_level_key = function ()
	if not mod:is_enabled() then
		return
	end

	local blessing_view = mastery_view()

	mod:info("level key pressed (blessing screen %s)", tostring(blessing_view ~= nil))

	if blessing_view then
		return mod.fill_blessings(blessing_view)
	end

	local view = active_view()

	if view then
		activate(view)
	end
end

mod.on_disabled = function ()
	close_popup()

	prep = nil

	local view = run and run.view

	finish("done_disabled")

	view = view or active_view()

	local widgets = view and not rawget(view, "_destroyed") and view._widgets_by_name

	if widgets then
		if widgets[BUTTON] then
			widgets[BUTTON].content.visible = false
		end

		if widgets[STATUS] then
			widgets[STATUS].content.visible = false
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Hooks on Brunt's Armoury (CreditsGoodsVendorView)
-- ---------------------------------------------------------------------------------------------

mod:hook_safe(VIEW_CLASS, "_register_button_callbacks", function (self)
	local button = self._widgets_by_name and self._widgets_by_name[BUTTON]

	if button then
		-- Looked up on mod when pressed, so a mod reload never leaves the old file's function here.
		button.content.hotspot.pressed_callback = function ()
			if mod.activate then
				mod.activate(self)
			end
		end
	end
end)

-- Runs after the game sets the purchase button state each frame; locks it during a run.
mod:hook_safe(VIEW_CLASS, "_update_button_disable_state", function (self)
	refresh_widgets(self)
end)

-- Block the normal purchase while a run or its confirm box is active.
mod:hook(VIEW_CLASS, "_cb_on_purchase_pressed", function (func, self, ...)
	if (run and run.view == self) or popup_id or prep then
		return
	end

	return func(self, ...)
end)

-- Xbox Y / PS Triangle. Keyboard uses the DMF keybind, so only react on gamepad here.
mod:hook_safe(VIEW_CLASS, "_handle_input", function (self, input_service)
	if popup_id or Managers.ui:using_cursor_navigation() then
		return
	end

	if input_service and input_service:get(GAMEPAD_ACTION) then
		activate(self)
	end
end)

mod:hook_safe(VIEW_CLASS, "on_exit", function (self)
	close_popup()

	prep = nil

	if run and run.view == self and not run.stop_reason then
		run.stop_reason = "done_left"
	end
end)
