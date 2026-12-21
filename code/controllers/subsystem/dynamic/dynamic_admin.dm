/**
 * Open the Dynamic administration panel.
 */
ADMIN_VERB(dynamic_panel, R_ADMIN, "Dynamic Panel", "Mess with dynamic.", ADMIN_CATEGORY_GAME)
	dynamic_panel(user.mob)

/**
 * Open the Dynamic controls and log the administrator's access.
 *
 * Arguments:
 * * user - Mob opening or using the panel.
 */
/proc/dynamic_panel(mob/user)
	if(!check_rights(R_ADMIN))
		return
	var/datum/dynamic_panel/tgui = new()
	tgui.ui_interact(user)

	log_admin("[key_name(user)] opened the Dynamic Panel.")
	if(!isobserver(user))
		message_admins("[key_name_admin(user)] opened the Dynamic Panel.")
	BLACKBOX_LOG_ADMIN_VERB("Dynamic Panel")

/**
 * Administrative interface for Dynamic scheduling and purchase history.
 *
 * Queue actions and reporting choices target individual purchases by reference. Catalog actions identify shared
 * definitions by type.
 */
/datum/dynamic_panel

/**
 * Require administrator access for this panel.
 *
 * Arguments:
 * * user - Mob opening or using the panel.
 */
/datum/dynamic_panel/ui_state(mob/user)
	return ADMIN_STATE(R_ADMIN)

/**
 * Dispose of the panel when its session closes.
 */
/datum/dynamic_panel/ui_close()
	qdel(src)

/**
 * Refresh the current panel or open a new TGUI session.
 *
 * Arguments:
 * * user - Mob opening or using the panel.
 * * ui - Existing TGUI session, if one is open.
 */
/datum/dynamic_panel/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "DynamicAdmin")
		ui.open()

/// Reject edits during setup, after round end or when Dynamic purchases are disabled.
/datum/dynamic_panel/proc/budget_phase()
	PRIVATE_PROC(TRUE)
	if(SSdynamic.budget_disabled)
		return null
	if(SSticker.current_state <= GAME_STATE_PREGAME)
		return "opening"
	if(SSticker.current_state == GAME_STATE_PLAYING && !isnull(SSdynamic.last_income))
		return "live"
	return null

/**
 * Report current budgets, cooldowns, available roles and purchase history.
 *
 * Queue, active and completed entries have distinct references even when they share a definition.
 *
 * Arguments:
 * * user - Mob opening or using the panel.
 */
/datum/dynamic_panel/ui_data(mob/user)
	var/list/data = list()

	if(SSdynamic.current_tier)
		data["current_tier"] = list(
			"number" = SSdynamic.current_tier.tier,
			"name" = SSdynamic.current_tier.name,
		)

	data["full_config"] = SSdynamic.get_config()
	data["config_even_enabled"] = CONFIG_GET(flag/dynamic_config_enabled) && length(data["full_config"])
	data["budget_phase"] = budget_phase()
	data["midround_rate"] = SSdynamic.get_midround_rate()
	data["target_antag_ratio"] = SSdynamic.target_antag_ratio
	data["last_tick_income"] = SSdynamic.last_tick_income
	data["budgets"] = list()
	for(var/pool in SSdynamic.budget)
		data["budgets"][pool] = list(
			"adjustment" = SSdynamic.opening_adjustments[pool] || 0,
			"available" = SSdynamic.budget[pool],
			"reserved" = SSdynamic.reserved_points(pool),
			"spent" = SSdynamic.spent[pool],
		)
	if(SSdynamic.planned_midround)
		var/datum/dynamic_ruleset/target = SSdynamic.planned_midround.resolved_ruleset
		data["saving_for"] = list(
			"ref" = REF(SSdynamic.planned_midround),
			"name" = target.config_tag,
			"available" = SSdynamic.available_points(DYNAMIC_BUDGET_MIDROUND),
			"cost" = target.cost,
		)

	data["queued_purchases"] = list()
	for(var/datum/dynamic_purchase/purchase as anything in SSdynamic.queued_purchases)
		data["queued_purchases"] += list(ruleset_to_data(purchase = purchase))

	data["active_purchases"] = list()
	for(var/datum/dynamic_purchase/purchase as anything in SSdynamic.active_purchases)
		data["active_purchases"] += list(ruleset_to_data(purchase = purchase))

	data["completed_purchases"] = list()
	for(var/datum/dynamic_purchase/purchase as anything in SSdynamic.completed_purchases)
		data["completed_purchases"] += list(ruleset_to_data(purchase = purchase))

	data["all_rulesets"] = list()
	for(var/ruleset_type in subtypesof(/datum/dynamic_ruleset/roundstart))
		data["all_rulesets"][ROUNDSTART] += list(ruleset_to_data(ruleset_type))
	for(var/ruleset_type in subtypesof(/datum/dynamic_ruleset/midround))
		var/datum/dynamic_ruleset/midround/midround = ruleset_type
		switch(initial(midround.midround_type))
			if(HEAVY_MIDROUND)
				data["all_rulesets"][HEAVY_MIDROUND] += list(ruleset_to_data(ruleset_type))
			if(LIGHT_MIDROUND)
				data["all_rulesets"][LIGHT_MIDROUND] += list(ruleset_to_data(ruleset_type))
	for(var/ruleset_type in subtypesof(/datum/dynamic_ruleset/latejoin))
		data["all_rulesets"][LATEJOIN] += list(ruleset_to_data(ruleset_type))

	data["time_until_lights"] = COOLDOWN_TIMELEFT(SSdynamic, light_ruleset_start)
	data["time_until_heavies"] = COOLDOWN_TIMELEFT(SSdynamic, heavy_ruleset_start)
	data["time_until_latejoins"] = COOLDOWN_TIMELEFT(SSdynamic, latejoin_ruleset_start)

	data["time_until_next_midround"] = COOLDOWN_TIMELEFT(SSdynamic, midround_cooldown)
	data["time_until_next_latejoin"] = COOLDOWN_TIMELEFT(SSdynamic, latejoin_cooldown)
	data["failed_latejoins"] = SSdynamic.failed_latejoins

	data["light_midround_chance"] = SSdynamic.get_midround_chance(LIGHT_MIDROUND)
	data["heavy_midround_chance"] = SSdynamic.get_midround_chance(HEAVY_MIDROUND)
	data["latejoin_chance"] = SSdynamic.get_latejoin_chance()

	data["roundstarted"] = SSticker.HasRoundStarted()

	data["light_chance_maxxed"] = SSdynamic.admin_forcing_next_light
	data["heavy_chance_maxxed"] = SSdynamic.admin_forcing_next_heavy
	data["latejoin_chance_maxxed"] = SSdynamic.admin_forcing_next_latejoin

	data["next_dynamic_tick"] = SSdynamic.next_fire ? SSdynamic.next_fire - world.time : SSticker.GetTimeLeft()

	data["antag_events_enabled"] = SSdynamic.antag_events_enabled
	data["antag_tokens_enabled"] = SSdynamic.antag_tokens_enabled

	return data

/**
 * Build a catalog or purchase entry for the panel.
 *
 * Purchase entries include actual charges, selected players and visibility in the round-end report.
 *
 * Arguments:
 * * ruleset - Catalog typepath when no specific purchase is supplied.
 * * purchase - Optional queued, active or completed purchase to display.
 */
/datum/dynamic_panel/proc/ruleset_to_data(datum/dynamic_ruleset/ruleset, datum/dynamic_purchase/purchase)
	var/list/data = list()
	if(purchase)
		ruleset = purchase.resolved_ruleset
	var/datum/dynamic_ruleset/ruleset_path = purchase ? ruleset.type : ruleset
	data["name"] = initial(ruleset.name)
	data["id"] = initial(ruleset.config_tag)
	data["typepath"] = ruleset_path
	data["cost"] = GET_DYNAMIC_CONFIG(ruleset_path, cost)
	data["forced"] = purchase?.forced || FALSE
	if(purchase && purchase.selected_ruleset != ruleset)
		data["id"] = "[purchase.selected_ruleset.config_tag] / [ruleset.config_tag]"
	if(purchase?.forced && purchase.cap_override)
		data["id"] += " (up to [purchase.cap_override])"
	data["selected_players"] = list()
	data["admin_disabled"] = (ruleset_path in SSdynamic.admin_disabled_rulesets)
	if(purchase)
		data["ref"] = REF(purchase)
		data["state"] = purchase.state
		data["charged"] = purchase.charged
		data["degraded"] = purchase.degraded
		data["hidden"] = purchase.hidden
		for(var/datum/mind/player as anything in purchase.selected_minds)
			data["selected_players"] += list(list("key" = player.key))
	return data

/**
 * Handle administrative changes to Dynamic.
 *
 * Validates request modes, types and purchase references before modifying the queue or scheduling an execution.
 *
 * Arguments:
 * * action - Action sent by the panel.
 * * params - Parameters supplied with the action.
 * * ui - Existing TGUI session, if one is open.
 * * state - Access policy for this TGUI session.
 */
/datum/dynamic_panel/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	switch(action)
		if("adjust_budget", "set_income_setting", "cancel_saving")
			var/phase = budget_phase()
			if(!phase || phase != params["phase"] || !check_rights_for(ui.user?.client, R_ADMIN))
				return
			var/change
			switch(action)
				if("adjust_budget")
					var/pool = params["pool"]
					var/delta = params["delta"]
					if(!SSdynamic.adjust_budget(pool, delta, phase == "opening"))
						to_chat(ui.user, span_warning("Cannot adjust this pool. Check the amount and available points."))
						return
					change = "adjusted the [phase] [pool] budget by [delta] points"
				if("set_income_setting")
					var/setting = params["setting"]
					var/value = params["value"]
					if(!SSdynamic.set_income_setting(setting, value))
						return
					change = "set [setting] to [value] for this round"
				if("cancel_saving")
					var/target = SSdynamic.planned_midround?.resolved_ruleset.config_tag
					if(phase != "live" || !SSdynamic.cancel_saving(params["ref"]))
						return
					change = "cancelled Dynamic saving for [target]"
			message_admins("[key_name_admin(ui.user)] [change].")
			log_admin("[key_name(ui.user)] [change].")
			return TRUE
		if("toggle_antag_tokens")
			SSdynamic.antag_tokens_enabled = !SSdynamic.antag_tokens_enabled
			if(!SSdynamic.antag_tokens_enabled)
				SScentral.antag_token_requests.Cut()
				SScentral.antag_token_selecting.Cut()
				SSdynamic.cancel_antag_token_rulesets(jobs_in_progress = SSticker.current_state == GAME_STATE_SETTING_UP)
				for(var/mob/dead/new_player/player as anything in GLOB.new_player_list)
					SScentral.update_antag_token_lobby(player.ckey)
			message_admins("[key_name_admin(ui.user)] [SSdynamic.antag_tokens_enabled ? "включил" : "выключил"] антагонистов за антаг токены.")
			log_admin("[key_name(ui.user)] [SSdynamic.antag_tokens_enabled ? "enabled" : "disabled"] antag token roles.")
			SStgui.update_uis(SScentral)
			return TRUE
		if("remove_queued_ruleset")
			if(!istext(params["ref"]) || SSticker.current_state == GAME_STATE_SETTING_UP)
				return
			var/datum/dynamic_purchase/purchase = locate(params["ref"]) in SSdynamic.queued_purchases
			if(!purchase || purchase.state != PURCHASE_PENDING || (SSticker.HasRoundStarted() && purchase.pool == DYNAMIC_BUDGET_ROUNDSTART))
				return
			var/datum/dynamic_ruleset/ruleset = purchase.resolved_ruleset
			purchase.cancel("Dequeued by admin.")
			message_admins("[key_name_admin(ui.user)] removed [ruleset.config_tag] from the dynamic ruleset queue.")
			log_admin("[key_name_admin(ui.user)] removed [ruleset.config_tag] from the dynamic ruleset queue.")
			return TRUE
		if("add_queued_ruleset", "execute_ruleset")
			if(!istext(params["ruleset_type"]) || !(params["mode"] in list("Plan", "Force")))
				return
			var/datum/dynamic_ruleset/ruleset_path = text2path(params["ruleset_type"])
			if(!ispath(ruleset_path, /datum/dynamic_ruleset) || !initial(ruleset_path.config_tag))
				return
			var/forced = params["mode"] == "Force"
			var/datum/dynamic_ruleset/roundstart/source
			var/forced_limit
			if(isnull(initial(ruleset_path.cost)))
				if(action != "add_queued_ruleset" || SSticker.current_state > GAME_STATE_PREGAME)
					return
				if(!ispath(ruleset_path, /datum/dynamic_ruleset/roundstart))
					return
				var/mob/requester = ui.user
				source = SSdynamic.get_ruleset(ruleset_path)
				var/datum/dynamic_purchase_strategy/strategy = SSdynamic.get_purchase_strategy(source.purchase_strategy)
				var/list/choices = list()
				for(var/path in subtypesof(/datum/dynamic_ruleset/roundstart))
					var/datum/dynamic_ruleset/option = SSdynamic.get_ruleset(path)
					if(strategy.can_purchase(option, DYNAMIC_BUDGET_ROUNDSTART))
						choices[option.config_tag] = path
				if(!length(choices))
					return
				var/selected = tgui_input_list(requester, "Choose a role", source.name, choices, ui_state = ADMIN_STATE(R_ADMIN))
				if(isnull(selected) || !choices[selected] || SSticker.current_state > GAME_STATE_PREGAME)
					return
				if(QDELETED(src) || QDELETED(ui) || QDELETED(requester) || ui.user != requester || !check_rights_for(requester.client, R_ADMIN))
					return
				ruleset_path = choices[selected]
				if(!strategy.can_purchase(SSdynamic.get_ruleset(ruleset_path), DYNAMIC_BUDGET_ROUNDSTART))
					return
				if(forced)
					forced_limit = tgui_input_number(
						requester,
						"Maximum players for [initial(ruleset_path.config_tag)]",
						"Force [source.name]",
						default = strategy.minimum_forced_cap,
						min_value = strategy.minimum_forced_cap,
					)
					if(isnull(forced_limit) || QDELETED(src) || QDELETED(ui) || QDELETED(requester))
						return
					if(ui.user != requester || !check_rights_for(requester.client, R_ADMIN))
						return
			if(action == "add_queued_ruleset")
				var/queue_roundstart = ispath(ruleset_path, /datum/dynamic_ruleset/roundstart) && SSticker.current_state <= GAME_STATE_PREGAME
				if(!queue_roundstart && !ispath(ruleset_path, /datum/dynamic_ruleset/latejoin))
					return
				if(!SSdynamic.queue_ruleset(ruleset_path, forced = forced, source = source, forced_limit = forced_limit))
					to_chat(ui.user, span_warning("Cannot queue this purchase. Check role eligibility and existing requests."))
					return
			else
				if(!ispath(ruleset_path, /datum/dynamic_ruleset/midround) || !SSticker.HasRoundStarted())
					return
				var/mob/admin = ui.user
				ASYNC
					if(admin && check_rights_for(admin.client, R_ADMIN) && !SSdynamic.force_run_midround(
						ruleset_path,
						alert_admins_on_fail = TRUE,
						admin = admin,
						forced = forced,
					))
						to_chat(admin, span_warning("Dynamic could not run or plan this ruleset. Check cooldowns, eligibility and funds."))
			var/request = "[params["mode"]][source ? " [source.name]" : ""] for [initial(ruleset_path.config_tag)][forced_limit ? " (up to [forced_limit])" : ""]"
			message_admins("[key_name_admin(ui.user)] requested [request].")
			log_admin("[key_name(ui.user)] requested [request].")
			return TRUE
		if("dynamic_vv")
			ui.user?.client?.debug_variables(SSdynamic)
			return TRUE
		if("disable_ruleset")
			var/ruleset_path = text2path(params["ruleset_type"])
			if(!ruleset_path)
				return
			if(ruleset_path in SSdynamic.admin_disabled_rulesets)
				SSdynamic.admin_disabled_rulesets -= ruleset_path
				message_admins("[key_name_admin(ui.user)] enabled [ruleset_path] to be selected.")
				log_admin("[key_name_admin(ui.user)] enabled [ruleset_path] to be selected.")
			else
				SSdynamic.admin_disabled_rulesets += ruleset_path
				message_admins("[key_name_admin(ui.user)] disabled [ruleset_path] from being selected.")
				log_admin("[key_name_admin(ui.user)] disabled [ruleset_path] from being selected.")
			return TRUE
		if("disable_all")
			SSdynamic.admin_disabled_rulesets |= subtypesof(/datum/dynamic_ruleset)
			message_admins("[key_name_admin(ui.user)] disabled all rulesets from being selected.")
			log_admin("[key_name_admin(ui.user)] disabled all rulesets from being selected.")
		if("enable_all")
			SSdynamic.admin_disabled_rulesets.Cut()
			message_admins("[key_name_admin(ui.user)] re-enabled all rulesets.")
			log_admin("[key_name_admin(ui.user)] re_enabled all rulesets.")
		if("set_tier")
			if(SSdynamic.current_tier && SSticker.HasRoundStarted())
				return TRUE
			var/list/tiers = list()
			for(var/datum/dynamic_tier/tier as anything in subtypesof(/datum/dynamic_tier))
				tiers[tier::config_tag] = tier
			var/picked = tgui_input_list(ui.user, "Pick a dynamic tier before the game starts", "Pick tier", tiers, ui_state = ADMIN_STATE(R_ADMIN))
			if(picked && SSticker.current_state <= GAME_STATE_PREGAME && check_rights_for(ui.user?.client, R_ADMIN))
				SSdynamic.set_tier(tiers[picked])
				message_admins("[key_name_admin(ui.user)] set the dynamic tier to [picked].")
				log_admin("[key_name_admin(ui.user)] set the dynamic tier to [picked].")
			return TRUE
		if("max_light_chance")
			SSdynamic.admin_forcing_next_light = !SSdynamic.admin_forcing_next_light
			message_admins("[key_name_admin(ui.user)] [SSdynamic.admin_forcing_next_light ? "forced" : "reset"] the next light ruleset chance.")
			log_admin("[key_name_admin(ui.user)] [SSdynamic.admin_forcing_next_light ? "forced" : "reset"] the next light ruleset chance.")
			return TRUE
		if("max_heavy_chance")
			SSdynamic.admin_forcing_next_heavy = !SSdynamic.admin_forcing_next_heavy
			message_admins("[key_name_admin(ui.user)] [SSdynamic.admin_forcing_next_heavy ? "forced" : "reset"] the next heavy ruleset chance.")
			log_admin("[key_name_admin(ui.user)] [SSdynamic.admin_forcing_next_heavy ? "forced" : "reset"] the next heavy ruleset chance.")
			return TRUE
		if("max_latejoin_chance")
			SSdynamic.admin_forcing_next_latejoin = !SSdynamic.admin_forcing_next_latejoin
			message_admins("[key_name_admin(ui.user)] [SSdynamic.admin_forcing_next_latejoin ? "forced" : "reset"] the next latejoin ruleset chance.")
			log_admin("[key_name_admin(ui.user)] [SSdynamic.admin_forcing_next_latejoin ? "forced" : "reset"] the next latejoin ruleset chance.")
			return TRUE
		if("light_start_now")
			COOLDOWN_RESET(SSdynamic, light_ruleset_start)
			message_admins("[key_name_admin(ui.user)] reset the light ruleset start cooldown.")
			log_admin("[key_name_admin(ui.user)] reset the light ruleset start cooldown.")
			return TRUE
		if("heavy_start_now")
			COOLDOWN_RESET(SSdynamic, heavy_ruleset_start)
			message_admins("[key_name_admin(ui.user)] reset the heavy ruleset start cooldown.")
			log_admin("[key_name_admin(ui.user)] reset the heavy ruleset start cooldown.")
			return TRUE
		if("latejoin_start_now")
			COOLDOWN_RESET(SSdynamic, latejoin_ruleset_start)
			message_admins("[key_name_admin(ui.user)] reset the latejoin ruleset start cooldown.")
			log_admin("[key_name_admin(ui.user)] reset the latejoin ruleset start cooldown.")
			return TRUE
		if("reset_midround_cooldown")
			COOLDOWN_RESET(SSdynamic, midround_cooldown)
			message_admins("[key_name_admin(ui.user)] reset the midround cooldown.")
			log_admin("[key_name_admin(ui.user)] reset the midround cooldown.")
			return TRUE
		if("reset_latejoin_cooldown")
			COOLDOWN_RESET(SSdynamic, latejoin_cooldown)
			message_admins("[key_name_admin(ui.user)] reset the latejoin cooldown.")
			log_admin("[key_name_admin(ui.user)] reset the latejoin cooldown.")
			return TRUE
		if("hide_ruleset")
			if(!istext(params["ref"]))
				return
			var/datum/dynamic_purchase/purchase = locate(params["ref"]) in SSdynamic.completed_purchases
			if(!purchase)
				return
			purchase.hidden = !purchase.hidden
			var/action_text = purchase.hidden ? "hid" : "unhid"
			message_admins("[key_name_admin(ui.user)] [action_text] [purchase.resolved_ruleset.config_tag] in the roundend report.")
			log_admin("[key_name_admin(ui.user)] [action_text] [purchase.resolved_ruleset.config_tag] in the roundend report.")
			return TRUE
		if("toggle_antag_events")
			SSdynamic.antag_events_enabled = !SSdynamic.antag_events_enabled
			message_admins("[key_name_admin(ui.user)] [SSdynamic.antag_events_enabled ? "enabled" : "disabled"] antag events.")
			log_admin("[key_name_admin(ui.user)] [SSdynamic.antag_events_enabled ? "enabled" : "disabled"] antag events.")
			return TRUE
