
/**
 * Open the population and tier preview for Dynamic.
 */
ADMIN_VERB(dynamic_tester, R_DEBUG, "Dynamic Tester", "See dynamic probabilities.", ADMIN_CATEGORY_DEBUG)
	BLACKBOX_LOG_ADMIN_VERB("Dynamic Tester")
	var/datum/dynamic_tester/tgui = new()
	tgui.ui_interact(user.mob)

/**
 * Preview Dynamic weights and funding for a chosen population and tier.
 *
 * The preview reads shared definitions without preparing purchases or rolling mass selection.
 */
/datum/dynamic_tester
	/// Shared roundstart definitions used by this preview.
	var/list/roundstart_rulesets = list()
	/// Shared midround definitions used by this preview.
	var/list/midround_rulesets = list()

	/// A formatted report of the weights of each roundstart ruleset, refreshed occasionally and sent to the UI.
	var/list/roundstart_ruleset_report = list()
	/// A formatted report of the weights of each light midround ruleset, refreshed occasionally and sent to the UI.
	var/list/light_midround_ruleset_report = list()
	/// A formatted report of the weights of each heavy midround ruleset, refreshed occasionally and sent to the UI.
	var/list/heavy_midround_ruleset_report = list()
	/// Funding for the first draw at the selected tier and population.
	var/list/points

	/// What is the tier we are testing?
	var/tier = 1
	/// How many players are we testing with?
	var/num_players = 10
	/// Projected points per minute for constant crew count.
	var/income

/**
 * Collect the shared roundstart and midround definitions and prepare the first preview.
 */
/datum/dynamic_tester/New()
	for(var/datum/dynamic_ruleset/ruleset_type as anything in subtypesof(/datum/dynamic_ruleset/roundstart))
		if(!initial(ruleset_type.config_tag))
			continue
		roundstart_rulesets += SSdynamic.get_ruleset(ruleset_type)

	for(var/datum/dynamic_ruleset/ruleset_type as anything in subtypesof(/datum/dynamic_ruleset/midround))
		if(!initial(ruleset_type.config_tag))
			continue
		midround_rulesets += SSdynamic.get_ruleset(ruleset_type)

	update_reports()

/**
 * Require debug access to view the preview.
 *
 * Arguments:
 * * user - Mob opening or using the panel.
 */
/datum/dynamic_tester/ui_state(mob/user)
	return ADMIN_STATE(R_DEBUG)

/**
 * Dispose of the preview when its session closes.
 */
/datum/dynamic_tester/ui_close()
	qdel(src)

/**
 * Update the current preview or open a new one.
 *
 * Arguments:
 * * user - Mob opening or using the panel.
 * * ui - Existing TGUI session, if one is open.
 */
/datum/dynamic_tester/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "DynamicTester")
		ui.open()

/**
 * Return the latest population, budget and ruleset weight reports.
 *
 * Arguments:
 * * user - Mob opening or using the panel.
 */
/datum/dynamic_tester/ui_static_data(mob/user)
	var/list/data = list()

	data["roundstart"] = points[DYNAMIC_BUDGET_ROUNDSTART]
	data["latejoin"] = points[DYNAMIC_BUDGET_LATEJOIN]
	data["income"] = income
	data["tier"] = tier
	data["num_players"] = num_players
	data["roundstart_ruleset_report"] = assoc_to_values(roundstart_ruleset_report)
	data["light_midround_ruleset_report"] = assoc_to_values(light_midround_ruleset_report)
	data["heavy_midround_ruleset_report"] = assoc_to_values(heavy_midround_ruleset_report)

	return data

/**
 * Refresh the preview when its population or tier changes.
 *
 * Arguments:
 * * action - Action sent by the panel.
 * * params - Parameters supplied with the action.
 * * ui - Existing TGUI session, if one is open.
 * * state - Access policy for this TGUI session.
 */
/datum/dynamic_tester/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return

	switch(action)
		if("set_num_players")
			var/previous_player_count = num_players
			num_players = max(round(text2num(params["num_players"])), 1)
			if(previous_player_count != num_players)
				update_reports()
			return TRUE

		if("set_tier")
			var/old_tier = tier
			tier = clamp(round(text2num(params["tier"])), DYNAMIC_TIER_GREEN, DYNAMIC_TIER_HIGH)
			if(old_tier != tier)
				update_reports()
			return TRUE

/**
 * Recalculate the opening split, income and selection weights.
 *
 * Uses the supplied population for both the ready count and the station crew estimate.
 * Both reports describe a fresh draw with no purchases or reservations from the running round.
 */
/datum/dynamic_tester/proc/update_reports()
	for(var/datum/dynamic_tier/level as anything in subtypesof(/datum/dynamic_tier))
		if(level::tier == tier)
			var/datum/dynamic_tier/preview = new level(SSdynamic.get_config())
			points = SSdynamic.initial_budget(num_players, preview)
			income = SSdynamic.midround_income(num_players, preview)
			qdel(preview)
			break

	roundstart_ruleset_report.Cut()
	var/balance = points[DYNAMIC_BUDGET_ROUNDSTART]
	var/list/targets = list()
	var/list/empty_history = list()
	var/list/weights = SSdynamic.get_roundstart_weights(
		roundstart_rulesets,
		num_players,
		tier,
		balance,
		targets,
		purchase_history = empty_history,
	)
	for(var/datum/dynamic_ruleset/roundstart/ruleset as anything in roundstart_rulesets)
		var/datum/dynamic_purchase_strategy/strategy = SSdynamic.get_purchase_strategy(ruleset.purchase_strategy)
		var/comment = ""
		var/list/roles = targets[ruleset]
		var/maximum = 0
		var/minimum
		if(isnull(ruleset.cost))
			var/list/names = list()
			for(var/datum/dynamic_ruleset/option as anything in roles)
				maximum = max(maximum, strategy.get_maximum(option, num_players, balance))
				var/required = strategy.get_minimum(option, num_players)
				minimum = isnull(minimum) ? required : min(minimum, required)
				names += option.name
			comment = length(names) ? "Second weighted draw among [english_list(names)]. Maximum depends on the selected role." : "No eligible targets."
		else
			maximum = strategy.get_maximum(ruleset, num_players, balance)
			minimum = strategy.get_minimum(ruleset, num_players)
		roundstart_ruleset_report[ruleset] = list(
			"name" = ruleset.name,
			"cost" = ruleset.cost,
			"weight" = weights[ruleset] || 0,
			"max_candidates" = maximum,
			"min_candidates" = minimum || 0,
			"comment" = comment,
		)

	light_midround_ruleset_report.Cut()
	heavy_midround_ruleset_report.Cut()
	for(var/datum/dynamic_ruleset/midround/ruleset as anything in midround_rulesets)
		var/datum/dynamic_purchase_strategy/strategy = SSdynamic.get_purchase_strategy(ruleset.purchase_strategy)
		var/list/list_to_add = ruleset.midround_type == LIGHT_MIDROUND ? light_midround_ruleset_report : heavy_midround_ruleset_report
		list_to_add[ruleset] = list(
			"name" = ruleset.name,
			"cost" = ruleset.cost,
			"weight" = SSdynamic.get_ruleset_weight(ruleset, num_players, tier, purchase_history = empty_history),
			"max_candidates" = strategy.get_maximum(ruleset, num_players),
			"min_candidates" = strategy.get_minimum(ruleset, num_players),
		)


	update_static_data_for_all_viewers()
