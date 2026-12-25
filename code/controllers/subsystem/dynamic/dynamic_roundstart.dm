/**
 * Prepare roundstart purchases before final job distribution.
 *
 * Refreshes configured definitions after station traits run. All ready players fund the budget. The preliminary
 * station roster determines tier and population checks. Selection may sleep during lookups and template loading.
 */
/datum/controller/subsystem/dynamic/proc/select_roundstart_antagonists()
	load_config()
	SEND_SIGNAL(src, COMSIG_DYNAMIC_PRE_ROUNDSTART, dynamic_config)
	apply_roundstart_config()
	prepare_roundstart_purchases(collect_roundstart_candidates())
	start_dynamic_cooldowns()
	return TRUE

/**
 * Prepare forced purchases, token requests, paid plans and finally the weighted draw.
 *
 * Arguments:
 * * antag_candidates - Ready lobby players eligible for roundstart roles.
 * * options - Optional definitions shared by the token and weighted passes. Defaults to all roundstart rulesets.
 */
/datum/controller/subsystem/dynamic/proc/prepare_roundstart_purchases(list/antag_candidates, list/options = null)
	var/exclusive = prepare_roundstart_queue(antag_candidates, forced = TRUE)
	if(!exclusive && !budget_disabled)
		if(isnull(options))
			options = list()
			for(var/ruleset_type in subtypesof(/datum/dynamic_ruleset/roundstart))
				options += get_ruleset(ruleset_type)
		prepare_roundstart_tokens(options, antag_candidates)

	exclusive = prepare_roundstart_queue(antag_candidates, forced = FALSE, exclusive = exclusive)
	if(!exclusive && !budget_disabled)
		pick_roundstart_rulesets(options, antag_candidates)

/// Rebuild the selected lobby tier and refresh cached rulesets after station traits adjust the configuration.
/datum/controller/subsystem/dynamic/proc/apply_roundstart_config()
	if(current_tier)
		set_tier(current_tier.type)

	// Pregame queue and preview consumers may have looked up definitions before station traits ran.
	for(var/path in rulesets)
		var/datum/dynamic_ruleset/definition = rulesets[path]
		definition.apply_config(dynamic_config)

/**
 * Snapshot the accounts funding this round before any jobs are assigned.
 *
 * Each ready account funds the opening once, even if character creation replaces its lobby mind.
 *
 * Arguments:
 * * lobby - Players present at the start of the job draw.
 */
/datum/controller/subsystem/dynamic/proc/record_roundstart_players(list/lobby)
	budget_contributors.Cut()
	for(var/mob/dead/new_player/player as anything in lobby)
		if(player.ready == PLAYER_READY_TO_PLAY && player.ckey && !QDELETED(player.mind))
			budget_contributors[player.ckey] = WEAKREF(player.mind)

	return length(budget_contributors)

/**
 * Return the eligible lobby pool and initialize the opening budget before resetting the preliminary jobs.
 *
 * Keep the preliminary draw and reset together so no purchase is prepared against temporary jobs.
 */
/datum/controller/subsystem/dynamic/proc/collect_roundstart_candidates()
	PRIVATE_PROC(TRUE)
	var/ready_players = record_roundstart_players(GLOB.new_player_list)
	SSjob.divide_occupations(pure = TRUE, allow_all = TRUE)

	var/list/antag_candidates = list()
	// anyone who was readied up and NOT unassigned is a potential candidate (even those who have no antag preferences)
	for(var/mob/dead/new_player/player as anything in GLOB.new_player_list - SSjob.unassigned)
		if(player.ready == PLAYER_READY_TO_PLAY && player.mind)
			if(is_unassigned_job(player.mind.assigned_role) && player.client?.prefs.has_away_job_preferences())
				continue
			antag_candidates += player

	warn_unassigned_players()
	initialize_roundstart_budget(ready_players, antag_candidates)
	SSjob.reset_occupations()
	return antag_candidates

/// Explain why players left unassigned by the preliminary job draw cannot roll for roundstart roles.
/datum/controller/subsystem/dynamic/proc/warn_unassigned_players()
	PRIVATE_PROC(TRUE)
	for(var/mob/dead/new_player/player as anything in SSjob.unassigned)
		var/list/job_data = list()
		var/job_prefs = player.client?.prefs.job_preferences
		for(var/job in job_prefs)
			var/priority = job_prefs[job]
			job_data += "[job]: [SSjob.job_priority_level_to_string(priority)]"
		var/warning = "You were unable to qualify for any roundstart antagonist role this round"
		warning += " because your job preferences presented a high chance of all of your selected jobs being unavailable,"
		warning += " along with 'return to lobby if job is unavailable' enabled."
		warning += " Increase the number of roles set to medium or low priority to reduce the chances of this happening."
		to_chat(player, span_danger(warning))

		var/reason = "[player.ckey] failed to qualify for any roundstart antagonist role"
		reason += " because their job preferences presented a high chance of all of their selected jobs being unavailable,"
		reason += " along with 'return to lobby if job is unavailable' enabled and has [length(player.client.prefs.be_special)] antag preferences enabled."
		reason += " They will be unable to qualify for any roundstart antagonist role. These are their job preferences - [job_data.Join(" | ")]"
		log_admin(reason)

/**
 * Choose the tier using projected station crew and fund the opening pools using all ready players.
 *
 * Arguments:
 * * ready_players - Lobby population before the preliminary job draw.
 * * antag_candidates - Eligible lobby players with preliminary job assignments.
 */
/datum/controller/subsystem/dynamic/proc/initialize_roundstart_budget(ready_players, list/antag_candidates)
	PRIVATE_PROC(TRUE)
	roundstart_crew = 0
	for(var/mob/dead/new_player/player as anything in antag_candidates)
		if(is_station_crew(player.mind.assigned_role))
			roundstart_crew++

	if(!current_tier)
		pick_tier(roundstart_crew)

	budget = initial_budget(ready_players, current_tier, opening_adjustments)
	var/population_summary = "[ready_players] ready players, [roundstart_crew] preliminary crew"
	var/budget_summary = "[budget[DYNAMIC_BUDGET_ROUNDSTART]] roundstart, [budget[DYNAMIC_BUDGET_LATEJOIN]] latejoin"
	log_dynamic("Tier [current_tier.name], [population_summary]: [budget_summary].")
	SSblackbox.record_feedback("associative", "dynamic_tier", 1, list(
		"server_name" = CONFIG_GET(string/serversqlname),
		"tier" = current_tier.tier,
		"player_count" = ready_players,
		"roundstart_budget" = budget[DYNAMIC_BUDGET_ROUNDSTART],
		"latejoin_budget" = budget[DYNAMIC_BUDGET_LATEJOIN],
	))

/**
 * Prepare one pass over the roundstart queue and return whether a solo role excludes further paid draws.
 *
 * Forced requests run before tokens. Paid plans use the remaining balance in queue order.
 *
 * Arguments:
 * * antag_candidates - Lobby players available for selection.
 * * forced - TRUE for forced requests, FALSE for paid plans.
 * * exclusive - Whether an earlier pass prepared a solo role.
 */
/datum/controller/subsystem/dynamic/proc/prepare_roundstart_queue(list/antag_candidates, forced, exclusive = FALSE)
	PRIVATE_PROC(TRUE)
	for(var/datum/dynamic_purchase/purchase as anything in queued_purchases.Copy())
		if(purchase.pool != DYNAMIC_BUDGET_ROUNDSTART || purchase.forced != forced)
			continue

		var/datum/dynamic_ruleset/roundstart/ruleset = purchase.resolved_ruleset
		if(!forced && (exclusive || !purchase_eligible(purchase)))
			purchase.cancel("Roundstart plan is ineligible or unaffordable.")
			continue

		if(purchase.prepare(roundstart_crew, antag_candidates))
			exclusive ||= ruleset.solo
	return exclusive

/// Start the selected tier's initial delays for light, heavy and latejoin purchases.
/datum/controller/subsystem/dynamic/proc/start_dynamic_cooldowns()
	PRIVATE_PROC(TRUE)
	COOLDOWN_START(src, light_ruleset_start, current_tier.ruleset_type_settings[LIGHT_MIDROUND][TIME_THRESHOLD])
	COOLDOWN_START(src, heavy_ruleset_start, current_tier.ruleset_type_settings[HEAVY_MIDROUND][TIME_THRESHOLD])
	COOLDOWN_START(src, latejoin_ruleset_start, current_tier.ruleset_type_settings[LATEJOIN][TIME_THRESHOLD])

/**
 * Draw a tier from the eligible population weights.
 *
 * Falls back to Greenshift if no tier has a positive eligible weight.
 *
 * Arguments:
 * * roundstart_population - Preliminary station crew count used for tier eligibility.
 */
/datum/controller/subsystem/dynamic/proc/pick_tier(roundstart_population = 0)
	PRIVATE_PROC(TRUE)

	var/list/tier_weighted = list()
	for(var/datum/dynamic_tier/tier_datum as anything in subtypesof(/datum/dynamic_tier))
		var/tier_pop = GET_DYNAMIC_CONFIG(tier_datum, min_pop)
		if(roundstart_population < tier_pop)
			continue

		var/tier_weight = GET_DYNAMIC_CONFIG(tier_datum, weight)
		if(tier_weight <= 0)
			continue

		tier_weighted[tier_datum] = tier_weight

	set_tier(pick_weight(tier_weighted) || /datum/dynamic_tier/greenshift)

/**
 * Build a weighted draw of ruleset definitions for live selection and deterministic previews.
 *
 * Resolve variable costs against the same ordinary options, excluding failed and unaffordable choices.
 *
 * Arguments:
 * * options - Definitions still available for this draw.
 * * population - Projected station crew or preview population.
 * * tier - Tier used for selection weights.
 * * points - Remaining opening balance.
 * * targets - Output map of variable-cost sources to their eligible weighted targets.
 * * purchase_history - Optional preview history shared by ordinary and variable-cost selections.
 */
/datum/controller/subsystem/dynamic/proc/get_roundstart_weights(
	list/options,
	population,
	tier,
	points,
	list/targets,
	list/purchase_history = null,
)
	var/list/weights = list()
	var/list/sources = list()
	for(var/datum/dynamic_ruleset/roundstart/option as anything in options)
		var/weight = get_ruleset_weight(option, population, tier, points, purchase_history = purchase_history)
		if(!weight)
			continue
		if(isnull(option.cost))
			sources[option] = weight
		else
			weights[option] = weight

	for(var/datum/dynamic_ruleset/roundstart/source as anything in sources)
		var/list/eligible = source.get_target_weights(weights, points, population)
		if(length(eligible))
			targets[source] = eligible
	for(var/datum/dynamic_ruleset/roundstart/source as anything in targets)
		weights[source] = sources[source]
	return weights

/**
 * Spend the roundstart balance on affordable choices.
 *
 * Failed choices leave the draw so other rulesets can use the points remaining after tokens and plans.
 *
 * Arguments:
 * * options - Shared roundstart definitions available for the weighted draw.
 * * antag_candidates - Players still eligible for consideration before role-specific filtering.
 */
/datum/controller/subsystem/dynamic/proc/pick_roundstart_rulesets(list/options, list/antag_candidates)
	PRIVATE_PROC(TRUE)
	while(length(antag_candidates) && budget[DYNAMIC_BUDGET_ROUNDSTART] > 0)
		var/list/targets = list()
		var/list/weights = get_roundstart_weights(options, roundstart_crew, current_tier.tier, budget[DYNAMIC_BUDGET_ROUNDSTART], targets)
		if(!length(weights))
			break

		var/datum/dynamic_ruleset/roundstart/source = pick_weight(weights)
		var/datum/dynamic_ruleset/roundstart/chosen = source.resolve_ruleset(targets[source])
		if(!chosen)
			options -= source
			continue

		var/datum/dynamic_purchase/purchase = new(chosen, DYNAMIC_BUDGET_ROUNDSTART, selected_ruleset = source)
		if(!purchase.prepare(roundstart_crew, antag_candidates) || !chosen.repeatable)
			options -= chosen

/**
 * Check whether an active roundstart purchase has claimed a mind.
 *
 * Job assignment and subsequent draws use this to protect reserved candidates.
 *
 * Arguments:
 * * person - Mind reserved for this attempt.
 */
/datum/controller/subsystem/dynamic/proc/roundstart_claimed(datum/mind/person)
	for(var/datum/dynamic_purchase/purchase as anything in active_purchases)
		if(purchase.pool == DYNAMIC_BUDGET_ROUNDSTART && (person in purchase.selected_minds))
			return TRUE
	return FALSE

/**
 * Return a snapshot of all minds held for roundstart.
 *
 * Away mission assignment uses this roster to exclude players already selected by Dynamic.
 */
/datum/controller/subsystem/dynamic/proc/roundstart_minds()
	var/list/minds = list()
	for(var/datum/dynamic_purchase/purchase as anything in active_purchases)
		if(purchase.pool == DYNAMIC_BUDGET_ROUNDSTART)
			minds |= purchase.selected_minds
	return minds

/**
 * Release pending and prepared roundstart attempts after setup fails.
 *
 * Leaves queued latejoin requests intact.
 */
/datum/controller/subsystem/dynamic/proc/cancel_roundstart()
	for(var/datum/dynamic_purchase/purchase as anything in active_purchases + queued_purchases)
		if(purchase.pool == DYNAMIC_BUDGET_ROUNDSTART)
			purchase.cancel("Round setup failed.")

/**
 * Deliver prepared roles after characters have been transferred.
 *
 * Runs roles that depend on other antagonists last.
 * Clears token requests once both passes finish.
 */
/datum/controller/subsystem/dynamic/proc/execute_roundstart()
	for(var/last in list(FALSE, TRUE))
		for(var/datum/dynamic_purchase/purchase as anything in active_purchases.Copy())
			if(purchase.pool != DYNAMIC_BUDGET_ROUNDSTART || purchase.state != PURCHASE_PREPARED)
				continue
			var/datum/dynamic_ruleset/roundstart/definition = purchase.resolved_ruleset
			if(definition.execute_last != last)
				continue
			purchase.execute()
	finish_roundstart()
	SScentral.antag_token_requests.Cut()
