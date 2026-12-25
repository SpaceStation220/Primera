/**
 * Offers an individual role to a character entering the round.
 *
 * Each attempt checks the arriving player's assigned job before delivery.
 */
/datum/dynamic_ruleset/latejoin
	repeatable = TRUE

/**
 * Require a mind and an assigned job outside the role blacklist.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/latejoin/is_valid_candidate(mob/candidate, client/candidate_client)
	if(!candidate.mind?.assigned_role)
		return FALSE
	if(candidate.mind.assigned_role.title in get_blacklisted_roles())
		return FALSE
	return ..()

/datum/dynamic_ruleset/latejoin/passes_candidate_roll(mob/candidate)
	if(!CONFIG_GET(flag/antag_weighted_selection))
		return TRUE

	var/base_weight = CONFIG_GET(number/antag_base_weight)
	var/candidate_key = candidate.ckey
	var/current_weight = get_candidate_weight(candidate_key)
	var/selection_chance = 100 * current_weight / base_weight

	if(prob(selection_chance))
		return TRUE

	if(CONFIG_GET(flag/log_antag_candidate_weight))
		log_dynamic("[config_tag]: Candidate [candidate_key] failed latejoin weight check ([selection_chance]%)")

	return FALSE

/**
 * Offers the traitor role to an eligible arrival.
 *
 * Uses the infiltrator preference and the traitor job ban.
 */
/datum/dynamic_ruleset/latejoin/traitor
	name = "Traitor"
	config_tag = "Latejoin Traitor"
	cost = 10
	preview_antag_datum = /datum/antagonist/traitor
	pref_flag = ROLE_SYNDICATE_INFILTRATOR
	jobban_flag = ROLE_TRAITOR
	weight = 10
	min_pop = 3
	blacklisted_roles = list(
		JOB_HEAD_OF_PERSONNEL,
	)

/**
 * Grant the arriving player the traitor role.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/latejoin/traitor/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/traitor)

/**
 * Offers an eligible arrival the changeling role.
 *
 * The purchase uses the latejoin pool.
 */
/datum/dynamic_ruleset/latejoin/changeling
	name = "Changeling"
	config_tag = "Latejoin Changeling"
	cost = 15
	preview_antag_datum = /datum/antagonist/changeling
	pref_flag = ROLE_STOWAWAY_CHANGELING
	jobban_flag = ROLE_CHANGELING
	weight = 3
	min_pop = 15
	blacklisted_roles = list(
		JOB_HEAD_OF_PERSONNEL,
	)

/**
 * Grant the arriving player the changeling role.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/latejoin/changeling/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/changeling)

/**
 * Offers an eligible arrival the vampire role.
 *
 * The character's actual species determines compatibility.
 */
/datum/dynamic_ruleset/latejoin/vampire
	name = "Vampire"
	config_tag = "Latejoin Vampire"
	cost = 15
	preview_antag_datum = /datum/antagonist/vampire
	pref_flag = ROLE_VAMPIRE_LATEJOIN
	jobban_flag = ROLE_VAMPIRE
	weight = 3
	min_pop = 3
	blacklisted_roles = list(JOB_CHAPLAIN, JOB_HEAD_OF_PERSONNEL)

/**
 * Require a compatible human body as well as normal latejoin eligibility.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/latejoin/vampire/is_valid_candidate(mob/living/carbon/human/candidate, client/candidate_client)
	return istype(candidate) && candidate.dna?.species?.is_vampire_compatible() && ..()

/**
 * Grant the arriving player the vampire role.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/latejoin/vampire/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/vampire)
