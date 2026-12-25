/**
 * Determine roster size, nominal price and settlement for a Dynamic purchase.
 *
 * Only [/datum/dynamic_purchase] owns the roster and reservation. Strategies never move points.
 */
/datum/dynamic_purchase_strategy
	/// Whether this strategy accepts an antagonist token request for a single buyer.
	var/supports_antag_tokens = FALSE
	/// Each member counts as a separate unit for pricing and repeat penalties.
	var/charges_per_member = FALSE
	/// Whether the ruleset may configure minimum and maximum roster sizes.
	var/uses_configured_limits = FALSE
	/// Smallest explicit admin roster cap, or null for strategies without candidates.
	var/minimum_forced_cap = 1

/**
 * Check whether this strategy can handle a ruleset, including forced requests.
 *
 * Arguments:
 * * ruleset - Definition to purchase.
 * * pool - Budget category used for this attempt.
 */
/datum/dynamic_purchase_strategy/proc/can_purchase(datum/dynamic_ruleset/ruleset, pool)
	return src == SSdynamic.get_purchase_strategy(ruleset.purchase_strategy)

/**
 * Check the opening requirements before funds have been reserved.
 *
 * Arguments:
 * * ruleset - Definition supplying the unit or fixed price.
 * * population - Projected crew or active player count.
 * * points - Available or projected funds.
 */
/datum/dynamic_purchase_strategy/proc/can_afford(datum/dynamic_ruleset/ruleset, population, points)
	return points >= get_price(ruleset.cost, 1)

/**
 * Check whether a forced request may set the given candidate limit.
 *
 * Arguments:
 * * count - Requested number of players.
 */
/datum/dynamic_purchase_strategy/proc/valid_forced_cap(count)
	return !isnull(minimum_forced_cap) && isnum(count) && count >= minimum_forced_cap && count == round(count)

/**
 * Return the smallest roster that can proceed to execution.
 *
 * Arguments:
 * * ruleset - Definition supplying roster settings.
 * * population - Population used for team scaling.
 */
/datum/dynamic_purchase_strategy/proc/get_minimum(datum/dynamic_ruleset/ruleset, population)
	return 0

/**
 * Return the maximum number of candidates to select without rolling or claiming any candidates.
 *
 * Arguments:
 * * ruleset - Definition supplying roster settings and price.
 * * population - Population used for team scaling.
 * * available_budget - Unreserved funds for an ordinary mass purchase.
 */
/datum/dynamic_purchase_strategy/proc/get_maximum(datum/dynamic_ruleset/ruleset, population, available_budget)
	return get_minimum(ruleset, population)

/**
 * Return the nominal price before any admin funding override.
 *
 * Arguments:
 * * unit_cost - Current price for a quote, or the price locked at reservation.
 * * count - Selected members at reservation or delivered members at settlement.
 */
/datum/dynamic_purchase_strategy/proc/get_price(unit_cost, count)
	return charges_per_member ? unit_cost * count : unit_cost

/**
 * Decide whether to commit, refund or report a degraded deployment.
 *
 * Arguments:
 * * purchase - Attempt with its verified delivery roster.
 * * delivered - Result reported by the ruleset's execution hook.
 */
/datum/dynamic_purchase_strategy/proc/resolve_execution(datum/dynamic_purchase/purchase, delivered)
	CRASH("Missing settlement policy for [type]")

/**
 * Return the number of repeat penalties incurred by this purchase.
 *
 * Teams, events and forced purchases count once. Ordinary per-member draws count each selected mind.
 *
 * Arguments:
 * * purchase - Active or completed purchase contributing to selection history.
 */
/datum/dynamic_purchase_strategy/proc/get_repeat_penalty_units(datum/dynamic_purchase/purchase)
	if(purchase.forced || !charges_per_member)
		return 1
	return max(1, length(purchase.selected_minds))

/// Purchase one role for a single candidate.
/datum/dynamic_purchase_strategy/individual
	supports_antag_tokens = TRUE
	charges_per_member = TRUE

/datum/dynamic_purchase_strategy/individual/get_minimum(datum/dynamic_ruleset/ruleset, population)
	return 1

/datum/dynamic_purchase_strategy/individual/resolve_execution(datum/dynamic_purchase/purchase, delivered)
	return length(purchase.successful_minds) ? DYNAMIC_COMMIT : DYNAMIC_REFUND

/// Select as many members of one eligible roundstart role as the remaining balance covers.
/datum/dynamic_purchase_strategy/mass
	charges_per_member = TRUE
	minimum_forced_cap = 2

/datum/dynamic_purchase_strategy/mass/can_purchase(datum/dynamic_ruleset/ruleset, pool)
	if(pool != DYNAMIC_BUDGET_ROUNDSTART || !istype(ruleset, /datum/dynamic_ruleset/roundstart))
		return FALSE

	if(!(ruleset.ruleset_flags & RULESET_MASS_PURCHASABLE))
		return FALSE

	var/datum/dynamic_purchase_strategy/standard = SSdynamic.get_purchase_strategy(ruleset.purchase_strategy)
	return standard.charges_per_member

/datum/dynamic_purchase_strategy/mass/can_afford(datum/dynamic_ruleset/ruleset, population, points)
	// The draw must fund two roles even though one successful delivery can settle.
	return points >= get_price(ruleset.cost, 2)

/datum/dynamic_purchase_strategy/mass/get_minimum(datum/dynamic_ruleset/ruleset, population)
	return 1

/datum/dynamic_purchase_strategy/mass/get_maximum(datum/dynamic_ruleset/ruleset, population, available_budget)
	return ruleset.cost > 0 ? floor(available_budget / ruleset.cost) : 0

/datum/dynamic_purchase_strategy/mass/resolve_execution(datum/dynamic_purchase/purchase, delivered)
	return length(purchase.successful_minds) ? DYNAMIC_COMMIT : DYNAMIC_REFUND

/// Charge a fixed price for a team with a population-dependent roster.
/datum/dynamic_purchase_strategy/group
	uses_configured_limits = TRUE

/datum/dynamic_purchase_strategy/group/get_minimum(datum/dynamic_ruleset/ruleset, population)
	return resolve_limit(population, ruleset.min_antag_cap)

/datum/dynamic_purchase_strategy/group/get_maximum(datum/dynamic_ruleset/ruleset, population, available_budget)
	return resolve_limit(population, ruleset.max_antag_cap || ruleset.min_antag_cap)

/datum/dynamic_purchase_strategy/group/resolve_execution(datum/dynamic_purchase/purchase, delivered)
	if(length(purchase.successful_minds) >= purchase.minimum)
		return DYNAMIC_COMMIT
	return purchase.resolved_ruleset.rollback_group(purchase) ? DYNAMIC_REFUND : DYNAMIC_COMMIT_DEGRADED

/**
 * Resolve a fixed or scaled team size with an optional upper bound.
 *
 * Arguments:
 * * population - Crew or active player count.
 * * limit - Fixed size or configured scaling parameters.
 */
/datum/dynamic_purchase_strategy/group/proc/resolve_limit(population, limit)
	PRIVATE_PROC(TRUE)
	if(isnum(limit))
		return limit

	var/scaled = ceil(population / limit["denominator"]) + limit["offset"]
	var/maximum = limit["maximum"]

	return isnum(maximum) ? min(scaled, maximum) : scaled

/// Events have no candidate roster and commit only when the event starts.
/datum/dynamic_purchase_strategy/event
	minimum_forced_cap = null

/datum/dynamic_purchase_strategy/event/resolve_execution(datum/dynamic_purchase/purchase, delivered)
	return delivered ? DYNAMIC_COMMIT : DYNAMIC_REFUND
