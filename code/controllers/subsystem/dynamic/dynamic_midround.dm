/**
 * Accrue midround income and consider scheduled purchases.
 *
 * Rechecks the deadline and affordability of a saved plan before drawing fresh roles. An expired plan gives light
 * rulesets a chance on the same tick.
 *
 * Arguments:
 * * resumed - Whether the subsystem scheduler resumed a previous tick.
 */
/datum/controller/subsystem/dynamic/fire(resumed)
	if(!current_tier || budget_disabled || isnull(last_income) || !current_tier.budget_multiplier)
		return

	var/income = current_midround_income()
	last_tick_income = accrue_midround_income(income)
	if(midround_selection_in_progress())
		return

	var/cancelled_plan = FALSE
	if(planned_midround)
		var/expired = world.time > planned_midround.saving_deadline
		if(expired || !get_ruleset_weight(
			planned_midround.resolved_ruleset,
			get_active_player_count(afk_check = TRUE),
			current_tier.tier,
			available_budget = projected_midround_budget(income, planned_midround.saving_deadline),
		))
			log_dynamic("Cancelled expired, unaffordable or ineligible plan: [planned_midround.resolved_ruleset.config_tag].")
			QDEL_NULL(planned_midround)
			cancelled_plan = TRUE
		else if(planned_midround.resolved_ruleset.cost > available_points(DYNAMIC_BUDGET_MIDROUND))
			return

	if(!COOLDOWN_FINISHED(src, midround_cooldown) || !EMERGENCY_IDLE_OR_RECALLED)
		return

	// After cancellation, offer an affordable light event before starting another saving window.
	if(!cancelled_plan && COOLDOWN_FINISHED(src, heavy_ruleset_start))
		try_spawn_midround(HEAVY_MIDROUND, income)

	if(COOLDOWN_FINISHED(src, midround_cooldown) && COOLDOWN_FINISHED(src, light_ruleset_start))
		try_spawn_midround(LIGHT_MIDROUND, cancelled_plan ? 0 : income)

/**
 * Forecast spendable points at the last scheduled tick on or before a saving deadline.
 *
 * During fire() the scheduler still points at the current tick. Between ticks an admin request can
 * use the pending tick, including income accrued since the previous payment.
 *
 * Arguments:
 * * income - Current points per minute.
 * * deadline - Last world time at which the purchase may be attempted.
 */
/datum/controller/subsystem/dynamic/proc/projected_midround_budget(income, deadline)
	var/available = available_points(DYNAMIC_BUDGET_MIDROUND)
	if(!income || isnull(last_income) || deadline <= world.time)
		return available

	var/first_tick = next_fire > world.time ? next_fire : last_income + wait
	if(first_tick <= world.time)
		first_tick = world.time + wait

	if(first_tick > deadline)
		return available

	var/last_tick = first_tick + floor((deadline - first_tick) / wait) * wait
	return available + income * ((last_tick - last_income) / (1 MINUTES))

/**
 * Save an eligible midround purchase for a later tick.
 *
 * Returns TRUE if projected income and available points can cover it by the deadline. Rechecking a plan preserves
 * the original deadline and reserves no candidates.
 *
 * Arguments:
 * * purchase - Midround purchase to retain until affordable or expired.
 */
/datum/controller/subsystem/dynamic/proc/plan_midround(datum/dynamic_purchase/purchase)
	PRIVATE_PROC(TRUE)
	var/datum/dynamic_ruleset/midround/ruleset = purchase.resolved_ruleset
	if(planned_midround || budget_disabled || !current_tier || !istype(ruleset) || !ruleset.midround_type)
		return FALSE

	var/deadline = purchase.saving_deadline
	if(isnull(deadline))
		deadline = world.time + max_saving_minutes MINUTES

	if(deadline <= world.time)
		return FALSE

	var/remaining_minutes = (deadline - world.time) / (1 MINUTES)
	var/projected_budget = projected_midround_budget(current_midround_income(), deadline)
	if(!get_ruleset_weight(ruleset, get_active_player_count(afk_check = TRUE), current_tier.tier, projected_budget))
		return FALSE

	planned_midround = purchase
	planned_midround.saving_deadline = deadline
	log_dynamic("Saving [ruleset.cost] points for [ruleset.config_tag] for up to [remaining_minutes] minutes.")
	return TRUE

/**
 * Stop saving without affecting a replacement plan, a pending veto or an active purchase.
 *
 * Arguments:
 * * plan_ref - Reference shown to the administrator when they requested cancellation.
 */
/datum/controller/subsystem/dynamic/proc/cancel_saving(plan_ref)
	if(!planned_midround || plan_ref != REF(planned_midround))
		return FALSE
	QDEL_NULL(planned_midround)
	return TRUE

/**
 * Draw a midround purchase or resume a funded plan.
 *
 * Admins may veto or reroll during the review window. Returns TRUE only for a delivered purchase. An affordable
 * forecast can leave a purchase waiting for funds.
 *
 * Arguments:
 * * range - Scheduling category for the attempt.
 * * income - Points per minute for the forecast. Zero restricts the draw to available funds.
 */
/datum/controller/subsystem/dynamic/proc/try_spawn_midround(range, income = 0)
	// Only the original category may resume a saved event, even after both draws have opened.
	var/datum/dynamic_ruleset/midround/saved = planned_midround?.resolved_ruleset
	if(saved && saved.midround_type != range)
		return FALSE

	// A failed roll leaves the existing plan and its original deadline intact.
	if(!prob(get_midround_chance(range)))
		return FALSE

	var/player_count = get_active_player_count(afk_check = TRUE)
	var/limit = projected_midround_budget(income, world.time + max_saving_minutes MINUTES)

	var/list/rulesets_weighted = get_midround_rulesets(player_count, range, limit)
	var/datum/dynamic_purchase/purchase = planned_midround
	var/datum/dynamic_ruleset/midround/picked_ruleset = saved || pick_weight(rulesets_weighted)
	if(planned_midround)
		rulesets_weighted[picked_ruleset] = 1
		planned_midround = null

	if(isnull(picked_ruleset))
		log_dynamic("Midround ([range]): No rulesets to pick from!")
		return FALSE

	if(!purchase)
		purchase = new(picked_ruleset, DYNAMIC_BUDGET_MIDROUND)

	var/announcement = "Midround ([range]): Selected [picked_ruleset.config_tag] ([picked_ruleset.cost] points)"
	message_admins("[announcement] [MIDROUND_CANCEL_HREF(purchase)] [MIDROUND_REROLL_HREF(purchase, rulesets_weighted)]")

	if(admin_veto_window && length(get_holders_with_rights(R_ADMIN)))
		purchase = review_midround_purchase(purchase, rulesets_weighted)
		if(!purchase)
			COOLDOWN_START(src, midround_cooldown, get_ruleset_cooldown(range))
			return FALSE
		picked_ruleset = purchase.resolved_ruleset

	if(picked_ruleset.cost > available_points(DYNAMIC_BUDGET_MIDROUND))
		if(!plan_midround(purchase))
			purchase.cancel("Cannot fund midround plan.")
		return FALSE
	if(!run_midround(purchase))
		return FALSE
	if(range == LIGHT_MIDROUND)
		admin_forcing_next_light = FALSE
	if(range == HEAVY_MIDROUND)
		admin_forcing_next_heavy = FALSE
	return TRUE

/**
 * Wait for admin review and return the surviving purchase, or null after a veto.
 *
 * Topic checks the deadline when it accepts a click. Process those decisions before checking
 * the clock again, since the final sleep may have crossed the deadline.
 *
 * Arguments:
 * * purchase - Announced purchase awaiting review.
 * * rulesets_weighted - Candidates for this draw, including the announced ruleset.
 */
/datum/controller/subsystem/dynamic/proc/review_midround_purchase(datum/dynamic_purchase/purchase, list/rulesets_weighted)
	RETURN_TYPE(/datum/dynamic_purchase)
	awaiting_veto = purchase
	COOLDOWN_START(src, midround_admin_cancel_period, admin_veto_window)
	while(TRUE)
		if(midround_admin_cancel)
			purchase.cancel("Admin veto.")
			purchase = null
			break

		if(midround_admin_reroll && length(rulesets_weighted) >= 2)
			midround_admin_reroll = FALSE
			rulesets_weighted -= purchase.resolved_ruleset
			purchase.cancel("Admin reroll.")
			var/datum/dynamic_ruleset/midround/replacement = pick_weight(rulesets_weighted)
			if(!replacement)
				log_dynamic("Midround: No rulesets left for an admin reroll.")
				message_admins("Midround: Failed to pick a new ruleset, cancelling instead!")
				purchase = null
				break
			purchase = new(replacement, DYNAMIC_BUDGET_MIDROUND)
			awaiting_veto = purchase
			COOLDOWN_START(src, midround_admin_cancel_period, admin_veto_window)
			var/announcement = "Rerolling Midround ([replacement.midround_type]): Selected [replacement.config_tag] ([replacement.cost] points)"
			announcement += " - [length(rulesets_weighted) - 1] remaining rulesets in pool."
			message_admins("[announcement] [MIDROUND_CANCEL_HREF(purchase)] [MIDROUND_REROLL_HREF(purchase, rulesets_weighted)]")

		if(COOLDOWN_FINISHED(src, midround_admin_cancel_period))
			break
		stoplag()

	awaiting_veto = null
	midround_admin_cancel = FALSE
	midround_admin_reroll = FALSE
	COOLDOWN_RESET(src, midround_admin_cancel_period)
	return purchase

/**
 * Build a weighted pool of eligible midround definitions.
 *
 * Excludes the saved definition and choices above the current spending or forecast limit.
 *
 * Arguments:
 * * player_count - Active player count used for population restrictions.
 * * midround_type - Light or heavy scheduling category.
 * * limit - Maximum cost to include in the draw.
 */
/datum/controller/subsystem/dynamic/proc/get_midround_rulesets(player_count, midround_type, limit)
	PRIVATE_PROC(TRUE)

	var/list/weights = list()
	for(var/datum/dynamic_ruleset/midround/ruleset_type as anything in subtypesof(/datum/dynamic_ruleset/midround))
		if(initial(ruleset_type.midround_type) != midround_type)
			continue
		var/datum/dynamic_ruleset/midround/ruleset = get_ruleset(ruleset_type)
		var/weight = get_ruleset_weight(ruleset, player_count, current_tier.tier, limit)
		if(!weight || ruleset == planned_midround?.resolved_ruleset)
			continue
		weights[ruleset] = weight

	return weights

/**
 * Request a ruleset during play immediately or as a plan.
 *
 * Force can override the roster limit and configure supported roles. Plan respects normal scheduling and may save
 * for a midround purchase. Returns the completed or planned purchase on success, otherwise null.
 *
 * Arguments:
 * * ruleset_type - Midround ruleset or an individual roundstart role forced by an administrator.
 * * forced_max_cap - Optional positive candidate limit for a forced role purchase.
 * * alert_admins_on_fail - Whether to report preparation or execution failures to admins.
 * * admin - Administrator requesting immediate execution, if any.
 * * forced - TRUE bypasses ordinary funding and scheduling checks.
 * * excluded_candidates - Minds that must not receive this purchase.
 */
/datum/controller/subsystem/dynamic/proc/force_run_midround(
	ruleset_type,
	forced_max_cap,
	alert_admins_on_fail = FALSE,
	mob/admin,
	forced = TRUE,
	list/excluded_candidates,
)
	RETURN_TYPE(/datum/dynamic_purchase)
	if(admin && !check_rights_for(admin.client, R_ADMIN))
		return null

	if(!ispath(ruleset_type, /datum/dynamic_ruleset))
		return null

	var/datum/dynamic_ruleset/ruleset = get_ruleset(ruleset_type)
	if(!ruleset.can_run_midround(forced, admin_requested = !isnull(admin)))
		return null

	var/datum/dynamic_purchase/purchase = new(ruleset, DYNAMIC_BUDGET_MIDROUND, forced = forced)
	purchase.excluded_candidates = excluded_candidates?.Copy()
	if(!forced)
		var/datum/dynamic_ruleset/midround/running = ruleset
		if(!current_tier || !SSticker.HasRoundStarted() || budget_disabled)
			return null
		if(midround_selection_in_progress() || planned_midround || !EMERGENCY_IDLE_OR_RECALLED)
			return null
		if(!COOLDOWN_FINISHED(src, midround_cooldown))
			return null

		if(running.midround_type == HEAVY_MIDROUND)
			if(!COOLDOWN_FINISHED(src, heavy_ruleset_start))
				return null
		else if(!COOLDOWN_FINISHED(src, light_ruleset_start))
			return null

		var/player_count = get_active_player_count(afk_check = TRUE)
		if(!get_ruleset_weight(running, player_count, current_tier.tier))
			return null

		if(running.cost > available_points(DYNAMIC_BUDGET_MIDROUND))
			return plan_midround(purchase) ? purchase : null

	if(forced && purchase.strategy.valid_forced_cap(forced_max_cap))
		purchase.cap_override = forced_max_cap
	if(forced && admin && (ruleset.ruleset_flags & RULESET_ADMIN_CONFIGURABLE))
		if(ruleset.configure_ruleset(admin, purchase) == RULESET_CONFIG_CANCEL)
			purchase.cancel("Admin cancelled configuration.")
			return null
		if(!admin || !check_rights_for(admin.client, R_ADMIN))
			purchase.cancel("Admin no longer authorized.")
			return null
	if(run_midround(purchase, admin))
		return purchase
	if(alert_admins_on_fail)
		message_admins("Midround: [ruleset.config_tag] failed. [purchase.log_data]")
	return null

/**
 * Prepare and execute one midround attempt.
 *
 * Successful ordinary purchases start the category cooldown. Notifications identify only players who received a role.
 *
 * Arguments:
 * * purchase - Pending midround attempt to prepare and deliver.
 * * admin - Administrator requesting immediate execution, if any.
 */
/datum/controller/subsystem/dynamic/proc/run_midround(datum/dynamic_purchase/purchase, mob/admin)
	if(!purchase.prepare(get_active_player_count(afk_check = TRUE), admin = admin) || !purchase.execute(admin))
		return FALSE

	if(!purchase.forced)
		var/datum/dynamic_ruleset/midround/running = purchase.resolved_ruleset
		COOLDOWN_START(src, midround_cooldown, get_ruleset_cooldown(running.midround_type))
	for(var/datum/mind/selected as anything in purchase.successful_minds)
		purchase.resolved_ruleset.notify_midround_recipient(selected, admin)
	return TRUE
