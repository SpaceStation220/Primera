/**
 * Credit station crew who have not funded this round and consider the arriving character.
 *
 * The contribution precedes eligibility checks, so a player can fund the pool even while another purchase is active.
 *
 * Arguments:
 * * latejoiner - Character entering the round.
 * * job - Job assigned to the character.
 */
/datum/controller/subsystem/dynamic/proc/on_latejoin(mob/living/latejoiner, datum/job/job)
	if(!current_tier)
		return

	var/player_ckey = latejoiner.ckey
	if(player_ckey && !budget_contributors[player_ckey] && !budget_disabled && is_station_crew(job))
		budget_contributors[player_ckey] = TRUE
		budget[DYNAMIC_BUDGET_LATEJOIN] += current_tier.budget_multiplier

	if(has_active_purchase(DYNAMIC_BUDGET_LATEJOIN) || !ishuman(latejoiner) || istype(job, /datum/job/away_mission))
		return

	if(!CONFIG_GET(flag/allow_latejoin_antagonists) || EMERGENCY_PAST_POINT_OF_NO_RETURN)
		return

	try_spawn_latejoin(latejoiner)

/**
 * Try queued requests before rolling an ordinary latejoin purchase.
 *
 * A failed queued attempt can be retried with another arrival. Returns TRUE once this character receives a role.
 *
 * Arguments:
 * * latejoiner - Character entering the round.
 */
/datum/controller/subsystem/dynamic/proc/try_spawn_latejoin(mob/living/carbon/human/latejoiner)

	var/player_count = get_active_player_count(afk_check = TRUE)
	var/ready = !budget_disabled && COOLDOWN_FINISHED(src, latejoin_ruleset_start) && COOLDOWN_FINISHED(src, latejoin_cooldown)
	for(var/datum/dynamic_purchase/queued as anything in queued_purchases.Copy())
		if(queued.pool != DYNAMIC_BUDGET_LATEJOIN || !(queued in queued_purchases))
			continue
		if(!queued.forced && (!ready || !get_ruleset_weight(queued.resolved_ruleset, player_count, current_tier.tier, budget[DYNAMIC_BUDGET_LATEJOIN])))
			continue
		if(run_latejoin(queued, latejoiner, player_count))
			return TRUE
		// Keep the request for another player without reusing a cancelled attempt.
		if(!budget_disabled || queued.forced)
			queue_ruleset(queued.resolved_ruleset.type, queued.forced)
	if(!ready || budget[DYNAMIC_BUDGET_LATEJOIN] <= 0 || !prob(get_latejoin_chance()))
		return FALSE
	var/datum/dynamic_ruleset/latejoin/picked = pick_weight(get_latejoin_rulesets(player_count))
	if(!picked)
		return FALSE
	var/datum/dynamic_purchase/purchase = new(picked, DYNAMIC_BUDGET_LATEJOIN)
	if(run_latejoin(purchase, latejoiner, player_count))
		return TRUE
	failed_latejoins++
	return FALSE

/**
 * Attempt one purchase for a specific arrival.
 *
 * Only a successful ordinary purchase resets failed rolls and starts the latejoin cooldown.
 *
 * Arguments:
 * * purchase - Pending attempt for this arrival.
 * * latejoiner - Character entering the round.
 * * player_count - Active player count used for population restrictions.
 */
/datum/controller/subsystem/dynamic/proc/run_latejoin(datum/dynamic_purchase/purchase, mob/living/latejoiner, player_count)
	if(!purchase.prepare(player_count, list(latejoiner)) || !purchase.execute())
		return FALSE
	if(!purchase.forced)
		failed_latejoins = 0
		admin_forcing_next_latejoin = FALSE
		COOLDOWN_START(src, latejoin_cooldown, get_ruleset_cooldown(LATEJOIN))
	message_admins("Latejoin: [ADMIN_LOOKUPFLW(latejoiner)] has been selected for [purchase.resolved_ruleset.config_tag].")
	log_dynamic("Latejoin: [key_name(latejoiner)] has been selected for [purchase.resolved_ruleset.config_tag].")
	return TRUE

/**
 * Return affordable latejoin definitions and their weights.
 *
 * Only the current latejoin balance is available to this draw.
 *
 * Arguments:
 * * player_count - Active player count used for population restrictions.
 */
/datum/controller/subsystem/dynamic/proc/get_latejoin_rulesets(player_count)
	PRIVATE_PROC(TRUE)

	var/list/weights = list()
	for(var/ruleset_type in subtypesof(/datum/dynamic_ruleset/latejoin))
		var/datum/dynamic_ruleset/latejoin/ruleset = get_ruleset(ruleset_type)
		var/weight = get_ruleset_weight(ruleset, player_count, current_tier.tier, budget[DYNAMIC_BUDGET_LATEJOIN])
		if(!weight)
			continue
		weights[ruleset] = weight

	return weights
