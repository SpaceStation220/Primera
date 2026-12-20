/**
 * Sample living crew, Security staffing and antagonists to calculate current points per minute.
 *
 * Both live accrual and midround purchase forecasts use this calculation.
 */
/datum/controller/subsystem/dynamic/proc/current_midround_income()
	PRIVATE_PROC(TRUE)
	var/datum/job_department/security/department = SSjob.get_department_type(/datum/job_department/security)
	var/list/security_jobs = department?.department_jobs
	var/security_slots = 0
	for(var/datum/job/security_job as anything in security_jobs)
		if(security_job.total_positions > 0 && is_station_crew(security_job))
			security_slots += security_job.total_positions

	var/crew = 0
	var/living_security = 0
	for(var/mob/living/player in GLOB.player_list)
		var/datum/job/job = player.mind?.assigned_role
		if(player.stat == DEAD || !is_station_crew(job))
			continue
		crew++
		if(job.total_positions > 0 && (job in security_jobs))
			living_security++
	var/security_ratio = security_slots ? min(living_security / security_slots, 1) : 1
	return midround_income(crew, current_tier.budget_multiplier, living_antag_points(), security_ratio)

/**
 * Sum the purchase value of living antagonists, counting each mind's most expensive active role once.
 *
 * Divide each charge by the original delivered roster size so a team loses value as members die.
 * Forced purchases use the configured price. Some purchased roles opt out of the global list,
 * and some transfer into non-living mob types such as Blob overminds.
 */
/datum/controller/subsystem/dynamic/proc/living_antag_points()
	var/list/points_by_mind = list()
	for(var/datum/dynamic_purchase/purchase as anything in completed_purchases)
		var/count = length(purchase.successful_minds)
		if(!count)
			continue
		var/datum/dynamic_ruleset/ruleset = purchase.resolved_ruleset
		var/member_cost = purchase.charged / count
		if(purchase.forced)
			member_cost = purchase.strategy.get_price(purchase.unit_cost, count) / count
		for(var/datum/mind/person as anything in purchase.successful_minds)
			if(QDELETED(person))
				continue
			var/mob/body = person.current
			if(QDELETED(body) || body.mind != person || body.stat == DEAD || !GET_CLIENT(body))
				continue
			if(person.has_antag_datum(ruleset.delivery_type))
				points_by_mind[person] = max(points_by_mind[person] || 0, member_cost)

	// Include other active antagonists without replacing the purchase price of a cheaper role.
	for(var/mob/antag as anything in GLOB.current_living_antags)
		if(QDELETED(antag) || antag.stat == DEAD || !GET_CLIENT(antag) || QDELETED(antag.mind))
			continue

		if(antag.mind.current == antag && isnull(points_by_mind[antag.mind]))
			points_by_mind[antag.mind] = standard_antag_cost

	var/points = 0
	for(var/datum/mind/person as anything in points_by_mind)
		points += points_by_mind[person]
	return points

/**
 * Calculate points per minute at a fixed station population.
 *
 * Security staffing scales the base rate before applying the bonus for missing antagonist points.
 * Previews without a roster use the base rate.
 *
 * Arguments:
 * * crew - Station crew count.
 * * multiplier - Budget multiplier of the selected tier.
 * * antag_points - Combined value of living antagonists, or null for a base rate preview.
 * * security_ratio - Fraction of finite Security slots filled by living crew. Defaults to full staffing.
 */
/datum/controller/subsystem/dynamic/proc/midround_income(crew, multiplier, antag_points = null, security_ratio = 1)
	var/security_multiplier = min_security_multiplier + (1 - min_security_multiplier) * security_ratio
	var/base_income = crew * multiplier * midround_rate * security_multiplier
	var/target_points = crew * target_antag_ratio * standard_antag_cost
	if(isnull(antag_points) || target_points <= 0 || antag_points >= target_points)
		return base_income
	var/deficit = 1 - antag_points / target_points
	return base_income * (1 + deficit * max_antag_loss_bonus)

/**
 * Split the opening budget between roundstart and latejoin.
 *
 * Assigning the remainder to latejoin preserves fractional points. Lobby adjustments affect only the
 * named pool and cannot put it into debt.
 *
 * Arguments:
 * * ready_players - Number of ready players before the preliminary job draw.
 * * multiplier - Budget multiplier of the selected tier.
 * * adjustments - Optional signed adjustments for this round, omitted for simulations.
 */
/datum/controller/subsystem/dynamic/proc/initial_budget(ready_players, multiplier, list/adjustments)
	var/total = ready_players * multiplier
	var/start = total * roundstart_share
	var/list/points = list(DYNAMIC_BUDGET_ROUNDSTART = start, DYNAMIC_BUDGET_LATEJOIN = total - start, DYNAMIC_BUDGET_MIDROUND = 0)
	for(var/pool in adjustments)
		points[pool] = max(0, points[pool] + adjustments[pool])
	return points

/**
 * Apply an admin adjustment to one pool without touching reservations, loans or spending history.
 *
 * Arguments:
 * * pool - Funding source to adjust.
 * * delta - Signed number of points to add.
 * * pregame - Whether the request targets the opening split instead of live balances.
 */
/datum/controller/subsystem/dynamic/proc/adjust_budget(pool, delta, pregame)
	if(budget_disabled || !istext(pool) || !(pool in budget) || !IS_FINITE(delta) || !delta)
		return FALSE
	if(pregame != isnull(last_income) || (!pregame && pool == DYNAMIC_BUDGET_ROUNDSTART))
		return FALSE
	var/list/balances = pregame ? opening_adjustments : budget
	var/adjusted = balances[pool] + delta
	if(!IS_FINITE(adjusted) || abs(adjusted) >= SHORT_REAL_LIMIT || adjusted == balances[pool])
		return FALSE
	if(adjusted < 0 && (!pregame || pool == DYNAMIC_BUDGET_MIDROUND))
		return FALSE
	balances[pool] = adjusted
	return TRUE

/**
 * Credit elapsed time once and return the number of points added.
 *
 * Arguments:
 * * rate - Effective points per minute for the elapsed interval.
 */
/datum/controller/subsystem/dynamic/proc/accrue_midround_income(rate)
	PRIVATE_PROC(TRUE)
	var/earned = rate * ((world.time - last_income) / (1 MINUTES))
	budget[DYNAMIC_BUDGET_MIDROUND] += earned
	last_income = world.time
	return earned

/**
 * Change one income parameter for this round, including across the lobby configuration reload.
 *
 * Arguments:
 * * setting - Income rate or target antagonist ratio.
 * * value - Points per crew member per minute or a fraction of the crew.
 */
/datum/controller/subsystem/dynamic/proc/set_income_setting(setting, value)
	if(budget_disabled || !IS_FINITE(value) || value < 0 || value >= SHORT_REAL_LIMIT)
		return FALSE
	switch(setting)
		if("midround_rate")
			if(value == midround_rate)
				return FALSE
		if("target_antag_ratio")
			if(value > 1 || value == target_antag_ratio)
				return FALSE
		else
			return FALSE
	if(!isnull(last_income) && current_tier?.budget_multiplier && world.time > last_income)
		accrue_midround_income(current_midround_income())
	admin_income_settings |= setting
	if(setting == "midround_rate")
		midround_rate = value
	else
		target_antag_ratio = value
	return TRUE

/**
 * Move unused opening points into latejoin and start the income clock.
 *
 * Outstanding reservations remain held. Subsequent roundstart refunds go to latejoin.
 */
/datum/controller/subsystem/dynamic/proc/finish_roundstart()
	opening_adjustments.Cut()
	budget[DYNAMIC_BUDGET_LATEJOIN] += budget[DYNAMIC_BUDGET_ROUNDSTART]
	budget[DYNAMIC_BUDGET_ROUNDSTART] = 0
	last_income = world.time
	var/roundstart_spent = spent[DYNAMIC_BUDGET_ROUNDSTART]
	var/roundstart_held = reserved_points(DYNAMIC_BUDGET_ROUNDSTART)
	log_dynamic("Roundstart spent [roundstart_spent], reserved [roundstart_held], latejoin balance [budget[DYNAMIC_BUDGET_LATEJOIN]].")

/**
 * Check whether a job contributes to live crew funding.
 *
 * Requires the crew member flag and excludes away mission jobs.
 *
 * Arguments:
 * * job - Job assigned to the character.
 */
/datum/controller/subsystem/dynamic/proc/is_station_crew(datum/job/job)
	return (job?.job_flags & JOB_CREW_MEMBER) && !istype(job, /datum/job/away_mission)

/**
 * Sum outstanding reservations from one funding source.
 *
 * Counts only the portion actually withheld from this pool, including loans to midround purchases.
 *
 * Arguments:
 * * pool - One of [DYNAMIC_BUDGET_ROUNDSTART], [DYNAMIC_BUDGET_MIDROUND] or [DYNAMIC_BUDGET_LATEJOIN].
 */
/datum/controller/subsystem/dynamic/proc/reserved_points(pool)
	var/total = 0
	for(var/datum/dynamic_purchase/purchase as anything in active_purchases)
		total += purchase.reservations[pool] || 0
	return total

/**
 * Return the total currently spendable by a purchase.
 *
 * Midround purchases can draw on the unreserved latejoin balance after exhausting their primary pool.
 *
 * Arguments:
 * * pool - One of [DYNAMIC_BUDGET_ROUNDSTART], [DYNAMIC_BUDGET_MIDROUND] or [DYNAMIC_BUDGET_LATEJOIN].
 */
/datum/controller/subsystem/dynamic/proc/available_points(pool)
	return budget[pool] + (pool == DYNAMIC_BUDGET_MIDROUND ? budget[DYNAMIC_BUDGET_LATEJOIN] : 0)

/**
 * Check whether an automatic draw must wait.
 *
 * The veto window and active midround purchases both block another scheduled selection.
 */
/datum/controller/subsystem/dynamic/proc/midround_selection_in_progress()
	return !isnull(awaiting_veto) || has_active_purchase(DYNAMIC_BUDGET_MIDROUND)

/**
 * Check whether a purchase may proceed under current conditions.
 *
 * Rechecks immediate admin rights, cooldowns, shuttle state and tier restrictions after waits. A forced attempt
 * still requires the requesting admin to retain access.
 *
 * Arguments:
 * * purchase - Attempt to check, excluded from its own selection history.
 * * admin - Administrator requesting immediate execution, if any.
 */
/datum/controller/subsystem/dynamic/proc/purchase_eligible(datum/dynamic_purchase/purchase, mob/admin)
	if(QDELETED(purchase) || (purchase.admin_requested && (!admin || !check_rights_for(admin.client, R_ADMIN))))
		return FALSE

	var/pool = purchase.pool
	if(pool == DYNAMIC_BUDGET_MIDROUND && !purchase.resolved_ruleset.can_run_midround(purchase.forced, purchase.admin_requested))
		return FALSE

	if(!purchase.strategy.can_purchase(purchase.resolved_ruleset, pool))
		return FALSE

	if(purchase.forced)
		return purchase.selected_ruleset == purchase.resolved_ruleset || source_available(purchase.selected_ruleset, purchase)

	if(!current_tier || budget_disabled)
		return FALSE

	if(pool == DYNAMIC_BUDGET_MIDROUND && (!EMERGENCY_IDLE_OR_RECALLED || !COOLDOWN_FINISHED(src, midround_cooldown)))
		return FALSE

	if(pool == DYNAMIC_BUDGET_LATEJOIN && (EMERGENCY_PAST_POINT_OF_NO_RETURN || !COOLDOWN_FINISHED(src, latejoin_cooldown)))
		return FALSE

	var/population = pool == DYNAMIC_BUDGET_ROUNDSTART ? roundstart_crew : get_active_player_count(afk_check = TRUE)
	var/points = (purchase in active_purchases) ? null : available_points(pool)
	if(purchase.selected_ruleset != purchase.resolved_ruleset)
		if(!get_ruleset_weight(purchase.selected_ruleset, population, current_tier.tier, points, purchase))
			return FALSE
			
	return get_ruleset_weight(purchase.resolved_ruleset, population, current_tier.tier, points, purchase) > 0

/**
 * Withhold points and register a preparing purchase.
 *
 * Returns FALSE if the attempt is ineligible, already registered or unaffordable. Midround shortfalls draw from
 * latejoin. Forced attempts register without taking funds.
 *
 * Arguments:
 * * purchase - Preparing attempt that will own the withheld points.
 * * count - Number of individual roles to fund, or one for a live reservation.
 * * admin - Administrator requesting immediate execution, if any.
 */
/datum/controller/subsystem/dynamic/proc/reserve_purchase(datum/dynamic_purchase/purchase, count, mob/admin)
	if(purchase.state != PURCHASE_PREPARING || (purchase in active_purchases) || !purchase_eligible(purchase, admin))
		return FALSE

	var/pool = purchase.pool
	var/price = purchase.price(count)
	if(!purchase.forced && (price <= 0 || price > available_points(pool)))
		return FALSE

	purchase.unit_cost = purchase.resolved_ruleset.cost
	active_purchases += purchase
	var/primary = min(budget[pool], price)
	if(primary > 0)
		purchase.reservations[pool] = primary
		budget[pool] -= primary

	if(price > primary)
		purchase.reservations[DYNAMIC_BUDGET_LATEJOIN] = price - primary
		budget[DYNAMIC_BUDGET_LATEJOIN] -= price - primary

	log_dynamic("Reserved [price] points for [purchase.resolved_ruleset.config_tag] from [pool] including [price - primary] borrowed.")
	return TRUE

/**
 * Settle an active reservation once in funding order.
 *
 * Charges each source up to its held amount and returns the remainder. After rollover, unused roundstart points go
 * to latejoin.
 *
 * Arguments:
 * * purchase - Active attempt whose held points will be settled.
 * * charge - Final cost of verified deliveries, zero for a cancellation.
 */
/datum/controller/subsystem/dynamic/proc/finish_purchase(datum/dynamic_purchase/purchase, charge)
	if(!(purchase in active_purchases))
		return
	active_purchases -= purchase
	for(var/pool in purchase.reservations)
		var/held = purchase.reservations[pool]
		var/paid = min(held, charge)
		spent[pool] += paid
		purchase.charged += paid
		charge -= paid
		var/destination = pool == DYNAMIC_BUDGET_ROUNDSTART && !isnull(last_income) ? DYNAMIC_BUDGET_LATEJOIN : pool
		budget[destination] += held - paid
		log_dynamic("[purchase.resolved_ruleset.config_tag] spent [paid] from [pool], returned [held - paid] to [destination].")
	purchase.reservations.Cut()
