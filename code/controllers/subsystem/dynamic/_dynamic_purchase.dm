/**
 * Tracks one attempt to buy and deliver a Dynamic ruleset.
 *
 * A purchase owns its roster, funding and optional [/datum/dynamic_context]. Several purchases can share the same
 * [/datum/dynamic_ruleset].
 *
 * Preparation can span a poll or job assignment. Execution settles the reservation once, and only completed
 * purchases enter round history.
 */
/datum/dynamic_purchase
	/// Definition chosen before resolution, used for the purchase strategy and repeatability.
	var/datum/dynamic_ruleset/selected_ruleset
	/// Definition supplying the role, price and execution hooks. Usually the same as selected_ruleset.
	var/datum/dynamic_ruleset/resolved_ruleset
	/// Shared pricing and roster policy selected for this attempt.
	var/datum/dynamic_purchase_strategy/strategy
	/// Optional ruleset-specific state owned by this attempt.
	var/datum/dynamic_context/context
	/// Primary budget category, even if latejoin points cover part of a midround cost.
	var/pool
	/// Current lifecycle stage, starting at [PURCHASE_PENDING].
	var/state = PURCHASE_PENDING
	/// Whether this attempt bypasses normal funding and scheduling checks.
	var/forced = FALSE
	/// Absolute deadline retained across repeated funding checks.
	var/saving_deadline
	/// Whether immediate execution requires a fresh admin rights check after waiting.
	var/admin_requested = FALSE
	/// Whether to omit this completed purchase from the public round-end report.
	var/hidden = FALSE
	/// Whether an incomplete or interrupted delivery had irreversible effects.
	var/degraded = FALSE
	/// Optional roster limit set by Force or by the ruleset after polling.
	var/cap_override
	/// Fewest eligible members needed before deployment, zero for events.
	var/minimum
	/// Reason for cancellation, also shown when an admin request fails.
	var/log_data
	/// Points withheld from each funding pool until settlement.
	var/list/reservations = list()
	/// Nominal price locked when funds are reserved, including for free admin grants.
	var/unit_cost
	/// Total points actually spent across all funding pools.
	var/charged = 0
	/// Explicit opt-ins to validate instead of drawing from the ordinary pool.
	var/list/assigned_candidates
	/// Minds excluded from both the candidate draw and final delivery for this purchase.
	var/list/datum/mind/excluded_candidates
	/// Account key whose token may be debited after successful delivery.
	var/token_buyer
	/// Whether token use was disabled while jobs were being assigned.
	var/token_cancelled = FALSE
	/// Reserved roster during preparation and delivered roster after completion.
	var/list/datum/mind/selected_minds = list()
	/// Minds verified to have received the requested antagonist datum.
	var/list/datum/mind/successful_minds = list()
	/// Original account key by mind for identity checks after waits and transfers.
	var/list/player_keys = list()
	/// Job exclusions already present for each mind before preparation.
	var/list/previous_restrictions = list()
	/// Forced job previously recorded for each selected mind.
	var/list/previous_jobs = list()
	/// Original ghost candidate by newly created mind.
	var/list/volunteers = list()
	/// Selected crew bodies or bodies created for volunteers, indexed by mind.
	var/list/prepared_bodies = list()
	/// Team created by this purchase for assignment, cleanup and round results.
	var/datum/team/team

/**
 * Initialize a pending attempt for one budget category.
 *
 * Only definitions with a context type allocate ruleset-specific state.
 *
 * Arguments:
 * * resolved_ruleset - Definition supplying the role, price and execution hooks.
 * * pool - Primary pool that will fund this purchase.
 * * forced - Whether to bypass ordinary funding and scheduling checks.
 * * selected_ruleset - Definition selected before resolution. Defaults to the delivered role.
 */
/datum/dynamic_purchase/New(
	datum/dynamic_ruleset/resolved_ruleset,
	pool,
	forced = FALSE,
	datum/dynamic_ruleset/selected_ruleset = null,
)
	src.resolved_ruleset = resolved_ruleset
	src.pool = pool
	src.forced = forced
	src.selected_ruleset = selected_ruleset || resolved_ruleset
	strategy = SSdynamic.get_purchase_strategy(src.selected_ruleset.purchase_strategy)
	if(resolved_ruleset.context_type)
		var/context_path = resolved_ruleset.context_type
		context = new context_path()

/**
 * Release an unfinished attempt and its context.
 *
 * Completed purchases retain their settled cost.
 */
/datum/dynamic_purchase/Destroy()
	if(state != PURCHASE_COMPLETED && state != PURCHASE_CANCELLED)
		cancel("Purchase deleted.")
	QDEL_NULL(context)
	return ..()

/**
 * Calculate the price for a given roster size.
 *
 * Individual roles cost one unit per member. Teams and events have a fixed cost. Forced purchases cost zero.
 *
 * Arguments:
 * * count - Number of individual roles selected or delivered.
 */
/datum/dynamic_purchase/proc/price(count)
	if(forced)
		return 0
	return strategy.get_price(isnull(unit_cost) ? resolved_ruleset.cost : unit_cost, count)

/**
 * Start selection for a pending purchase.
 *
 * Returns TRUE once the roster is prepared. Preparation errors cancel the attempt and release its reservation.
 *
 * Arguments:
 * * population - Population used to scale the roster.
 * * candidates - Lobby players or a latejoin character. Midround purchases collect candidates through the ruleset.
 * * admin - Administrator requesting immediate execution, if any.
 */
/datum/dynamic_purchase/proc/prepare(population, list/candidates, mob/admin)
	if(state != PURCHASE_PENDING)
		return FALSE
	state = PURCHASE_PREPARING
	try
		return prepare_candidates(population, candidates, admin)
	catch(var/exception/failure)
		cancel("Preparation failed: [failure]")
		stack_trace("Dynamic [resolved_ruleset.config_tag] preparation failed: [failure] at [failure.file]:[failure.line]")
		return FALSE

/**
 * Reserve funds and prepare the selected roster.
 *
 * Live purchases reserve before polling. Roundstart purchases reserve the exact selected price before applying job
 * restrictions. Returns FALSE if the minimum cannot be met.
 *
 * Arguments:
 * * population - Population used to scale the roster.
 * * candidates - Lobby players or a latejoin character. Midround purchases collect candidates through the ruleset.
 * * admin - Administrator requesting immediate execution, if any.
 */
/datum/dynamic_purchase/proc/prepare_candidates(population, list/candidates, mob/admin)
	PRIVATE_PROC(TRUE)
	SSdynamic.queued_purchases -= src
	admin_requested = !isnull(admin)
	if(pool != DYNAMIC_BUDGET_ROUNDSTART && !SSdynamic.reserve_purchase(src, 1, admin))
		return cancel("Ineligible or unaffordable.")

	if(pool == DYNAMIC_BUDGET_MIDROUND)
		candidates = resolved_ruleset.collect_candidates(src)

	resolved_ruleset.load_templates()
	if(state != PURCHASE_PREPARING || !resolved_ruleset.can_be_selected() || !resolved_ruleset.validate_purchase(src))
		return cancel("No longer available.")

	var/list/selected = select_roster(population, candidates)
	if(length(selected) < minimum)
		return cancel("Found [length(selected)] of [minimum] required candidates.")

	if(pool == DYNAMIC_BUDGET_ROUNDSTART)
		if(!SSdynamic.reserve_purchase(src, length(selected), admin))
			return cancel("Ineligible or unaffordable.")

	else if(!SSdynamic.purchase_eligible(src, admin))
		return cancel("No longer eligible after selection.")

	prepare_members(selected)
	if(length(selected_minds) < minimum)
		return cancel("Candidates disconnected during preparation.")

	state = PURCHASE_PREPARED
	return TRUE

/**
 * Set the minimum roster size and select candidates within the strategy or override limit.
 *
 * Arguments:
 * * population - Population used to scale the roster.
 * * candidates - Players available after any midround poll.
 */
/datum/dynamic_purchase/proc/select_roster(population, list/candidates)
	PRIVATE_PROC(TRUE)
	minimum = strategy.get_minimum(resolved_ruleset, population)
	var/limit = cap_override || strategy.get_maximum(resolved_ruleset, population, SSdynamic.available_points(pool))
	if(cap_override)
		minimum = min(minimum, cap_override)

	if(length(excluded_candidates))
		for(var/mob/assigned as anything in assigned_candidates)
			if(QDELETED(assigned) || (assigned.mind in excluded_candidates))
				return list()
		var/list/eligible = list()
		for(var/mob/candidate as anything in candidates)
			if(!QDELETED(candidate) && !(candidate.mind in excluded_candidates))
				eligible += candidate
		candidates = eligible

	var/list/selected = resolved_ruleset.select_candidates(candidates, limit, assigned_candidates)
	if(pool == DYNAMIC_BUDGET_ROUNDSTART)
		for(var/mob/dead/new_player/lobby as anything in selected.Copy())
			if(QDELETED(lobby) || !GET_CLIENT(lobby) || lobby.ready != PLAYER_READY_TO_PLAY || !lobby.mind || SSdynamic.roundstart_claimed(lobby.mind))
				selected -= lobby
	return selected

/**
 * Record connected players and their minds before applying job restrictions or retaining volunteers.
 *
 * Arguments:
 * * selected - Candidates covered by the reservation.
 */
/datum/dynamic_purchase/proc/prepare_members(list/selected)
	PRIVATE_PROC(TRUE)
	for(var/mob/player as anything in selected)
		if(QDELETED(player) || !GET_CLIENT(player))
			continue
		var/datum/mind/person = resolved_ruleset.get_candidate_mind(player)
		if(QDELETED(person))
			continue
		player_keys[person] = player.ckey
		selected_minds += person
		resolved_ruleset.reserve_member(src, person, player)

/**
 * Check that a reserved mind still belongs to the selected player.
 *
 * Ghost volunteers must still be dead. Roundstart rulesets validate the assigned character, including the
 * original body for a forced crew grant. Other live selections already passed their weighted roll.
 *
 * Arguments:
 * * person - Mind reserved for this attempt.
 */
/datum/dynamic_purchase/proc/valid_member(datum/mind/person)
	if(QDELETED(person))
		return FALSE
	var/mob/player = volunteers[person] || person.current
	if(QDELETED(player) || !GET_CLIENT(player) || player.ckey != player_keys[person])
		return FALSE
	if(length(excluded_candidates) && ((person in excluded_candidates) || (player.mind in excluded_candidates)))
		return FALSE
	return resolved_ruleset.is_valid_member(src, person, player)

/**
 * Deliver a prepared purchase and settle its cost.
 *
 * Revalidates the roster before creating bodies. Individual purchases pay for successful assignments. An
 * undersized team gets a refund if rollback succeeds, otherwise it commits at full price and alerts admins.
 *
 * Returns TRUE for a committed purchase. A token debit is attempted only after the requested role has been delivered.
 *
 * Arguments:
 * * admin - Administrator requesting immediate execution, if any.
 */
/datum/dynamic_purchase/proc/execute(mob/admin)
	if(state != PURCHASE_PREPARED)
		return FALSE
	state = PURCHASE_EXECUTING
	var/delivered = FALSE
	var/outcome
	try
		if(!prepare_delivery(admin))
			return FALSE
		delivered = resolved_ruleset.execute(src)
		outcome = strategy.resolve_execution(src, delivered)
	catch(var/exception/failure)
		report_failure("execution", failure)
		if(state != PURCHASE_EXECUTING)
			return state == PURCHASE_COMPLETED
		// Never refund an irreversible grant, even if the settlement hook itself failed.
		if(!delivered && !length(successful_minds) && !length(team?.members))
			return cancel("Execution failed before delivery.")
		outcome = DYNAMIC_COMMIT_DEGRADED

	if(outcome == DYNAMIC_REFUND)
		return cancel("Delivery failed to meet the purchase requirements.")
	return commit(outcome)

/**
 * Recheck eligibility and prepare bodies while the purchase owns its reservation.
 *
 * Arguments:
 * * admin - Administrator requesting immediate execution, if any.
 */
/datum/dynamic_purchase/proc/prepare_delivery(mob/admin)
	PRIVATE_PROC(TRUE)
	if(token_buyer && !SSdynamic.validate_token(src))
		return cancel("Token request or balance no longer valid.")
	if(pool != DYNAMIC_BUDGET_ROUNDSTART && !SSdynamic.purchase_eligible(src, admin))
		return cancel("Eligibility changed before execution.")
	if(!resolved_ruleset.validate_purchase(src))
		return cancel("Execution requirements no longer met.")
	for(var/datum/mind/person as anything in selected_minds.Copy())
		if(!valid_member(person))
			release_member(person)
			selected_minds -= person
	if(length(selected_minds) < minimum)
		return cancel("Insufficient eligible players before execution.")
	for(var/datum/mind/person as anything in selected_minds.Copy())
		if(!resolved_ruleset.prepare_delivery(src, person))
			release_member(person)
			selected_minds -= person
	if(length(selected_minds) < minimum)
		return cancel("Insufficient bodies for the team.")

	return TRUE

/**
 * Settle verified deliveries before releasing unsuccessful candidates or debiting a token.
 *
 * Arguments:
 * * outcome - Normal or degraded commitment returned by the purchase strategy.
 */
/datum/dynamic_purchase/proc/commit(outcome)
	PRIVATE_PROC(TRUE)
	var/list/unsuccessful = selected_minds - successful_minds
	degraded = outcome == DYNAMIC_COMMIT_DEGRADED
	SSdynamic.finish_purchase(src, price(length(successful_minds)))
	selected_minds = successful_minds
	state = PURCHASE_COMPLETED
	SSdynamic.completed_purchases += src
	for(var/datum/mind/person as anything in unsuccessful)
		release_member(person)
	clear_preparation()
	if(degraded)
		var/warning = "[resolved_ruleset.config_tag] committed with [length(successful_minds)] deliveries (minimum [minimum]). Charged [charged] points."
		message_admins(warning)
		log_admin(warning)
		log_dynamic(warning)
	if(token_buyer && strategy.supports_antag_tokens && length(successful_minds) == 1)
		try
			SSdynamic.debit_token(src)
		catch(var/exception/failure)
			report_failure("token debit for [token_buyer]", failure)
	return TRUE

/**
 * Record an exception without interrupting recovery or retrying irreversible effects.
 *
 * Arguments:
 * * stage - Operation that failed.
 * * failure - Exception raised by the operation.
 */
/datum/dynamic_purchase/proc/report_failure(stage, exception/failure)
	PRIVATE_PROC(TRUE)
	var/warning = "Dynamic [resolved_ruleset.config_tag] [stage] failed: [failure] at [failure.file]:[failure.line]"
	log_dynamic(warning)
	log_admin(warning)
	message_admins(warning)

/**
 * Undo preparation for one unsuccessful candidate.
 *
 * Only touch a live mind's character. Job reservations are released separately at settlement.
 *
 * Arguments:
 * * person - Mind reserved for this attempt.
 */
/datum/dynamic_purchase/proc/release_member(datum/mind/person)
	if(QDELETED(person))
		return
	try
		if(token_buyer)
			to_chat(person, span_warning("Антаг токен не использован: роль или баланс недоступны."))
		resolved_ruleset.release_member(src, person)
	catch(var/exception/failure)
		report_failure("member cleanup", failure)

/**
 * Drop temporary references after settlement.
 *
 * The delivered roster and paid amount remain available for reporting.
 */
/datum/dynamic_purchase/proc/clear_preparation()
	if(pool == DYNAMIC_BUDGET_ROUNDSTART && length(previous_restrictions))
		var/datum/dynamic_ruleset/roundstart/definition = resolved_ruleset
		definition.release_job_reservations(src)
	assigned_candidates = null
	excluded_candidates = null
	volunteers.Cut()
	prepared_bodies.Cut()
	player_keys.Cut()
	previous_restrictions.Cut()
	previous_jobs.Cut()

/**
 * Cancel an unfinished purchase and return FALSE.
 *
 * Releases candidates, empty teams and reserved points. Repeated calls leave a terminal purchase unchanged.
 *
 * Arguments:
 * * reason - Explanation recorded in Dynamic logs and exposed to the caller.
 */
/datum/dynamic_purchase/proc/cancel(reason)
	if(state == PURCHASE_CANCELLED || state == PURCHASE_COMPLETED)
		return FALSE
	state = PURCHASE_CANCELLED
	log_data = reason
	SSdynamic.queued_purchases -= src
	SSdynamic.finish_purchase(src, 0)
	for(var/datum/mind/person as anything in selected_minds)
		release_member(person)
	if(!QDELETED(team) && !length(team.members))
		QDEL_NULL(team)
	clear_preparation()
	selected_minds.Cut()
	QDEL_NULL(context)
	log_dynamic("Cancelled [resolved_ruleset.config_tag]: [reason]")
	return FALSE
