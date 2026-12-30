/**
 * Manages token priority within the normal roundstart draw.
 *
 * Each buyer must qualify for the requested role and fit the current budget. The account is debited only after the
 * purchase commits.
 */
/datum/controller/subsystem/dynamic
	/// Whether token requests can receive priority and proceed to checkout.
	var/antag_tokens_enabled = TRUE

/**
 * Cancel prepared token purchases when token use is disabled.
 *
 * During job distribution, marks requests for rejection at execution to avoid altering forced jobs mid-assignment.
 *
 * Arguments:
 * * jobs_in_progress - Whether the job subsystem may be reading occupation restrictions.
 */
/datum/controller/subsystem/dynamic/proc/cancel_antag_token_rulesets(jobs_in_progress = FALSE)
	for(var/datum/dynamic_purchase/purchase as anything in active_purchases.Copy())
		if(!purchase.token_buyer || purchase.state != PURCHASE_PREPARED)
			continue
		// Never change forced occupations halfway through job distribution.
		if(jobs_in_progress)
			purchase.token_cancelled = TRUE
		else
			purchase.cancel("Tokens disabled.")

/**
 * Group lobby token requests by ruleset type.
 *
 * Returns an empty list when tokens are disabled and ignores unknown roles.
 *
 * Arguments:
 * * antag_candidates - Players still eligible for consideration before role-specific filtering.
 */
/datum/controller/subsystem/dynamic/proc/get_token_requests(list/antag_candidates)
	var/list/requests = list()
	if(antag_tokens_enabled)
		for(var/mob/dead/new_player/player as anything in antag_candidates)
			var/client/buyer = GET_CLIENT(player)
			if(!buyer)
				continue
			var/role_id = SScentral.antag_token_requests[buyer.ckey]
			if(!role_id)
				continue
			var/role_type = SScentral.antag_token_roles[role_id]
			if(role_type)
				LAZYINITLIST(requests[role_type])
				requests[role_type] += player
	return requests

/**
 * Resolve affordable token requests after forced purchases and before paid plans.
 *
 * Arguments:
 * * options - Roundstart definitions available for selection.
 * * antag_candidates - Lobby players to check against existing purchase claims.
 */
/datum/controller/subsystem/dynamic/proc/prepare_roundstart_tokens(list/options, list/antag_candidates)
	PRIVATE_PROC(TRUE)
	var/list/requests = get_token_requests(antag_candidates)
	while(length(requests) && budget[DYNAMIC_BUDGET_ROUNDSTART] > 0)
		var/list/priority = get_token_priorities(options, requests, antag_candidates)
		if(!length(priority))
			break
		var/datum/dynamic_ruleset/roundstart/preferred = pick(priority)
		if(!prepare_token_purchase(preferred, priority[preferred], antag_candidates))
			requests -= preferred.type

/**
 * Match affordable individual rulesets with unclaimed buyers.
 *
 * Returns a map from shared definition to eligible lobby requests.
 *
 * Arguments:
 * * options - Definitions available for this draw.
 * * requests - Token buyers grouped by requested ruleset type.
 * * antag_candidates - Players still eligible for consideration before role-specific filtering.
 */
/datum/controller/subsystem/dynamic/proc/get_token_priorities(list/options, list/requests, list/antag_candidates)
	var/list/priority = list()
	if(!antag_tokens_enabled || budget_disabled || !length(requests))
		return priority
	var/list/claimed = roundstart_minds()
	for(var/datum/dynamic_ruleset/roundstart/option as anything in options)
		if(!length(requests[option.type]))
			continue

		var/datum/dynamic_purchase_strategy/strategy = get_purchase_strategy(option.purchase_strategy)
		if(!strategy.supports_antag_tokens)
			continue

		var/list/buyers = requests[option.type] & antag_candidates
		for(var/mob/dead/new_player/player as anything in buyers.Copy())
			if(player.mind in claimed)
				buyers -= player
		if(length(buyers) && get_ruleset_weight(option, roundstart_crew, current_tier.tier, budget[DYNAMIC_BUDGET_ROUNDSTART]))
			priority[option] = buyers
	return priority

/**
 * Try buyers for one requested role until one purchase is prepared.
 *
 * Checks balance and request identity across waits. Reserves the regular price without spending a token. Failed
 * requests leave the ordinary candidate pool available.
 *
 * Arguments:
 * * definition - Shared ruleset definition for the requested role.
 * * buyers - Eligible lobby requests consumed in random order during this attempt.
 * * antag_candidates - Players still eligible for consideration before role-specific filtering.
 */
/datum/controller/subsystem/dynamic/proc/prepare_token_purchase(
	datum/dynamic_ruleset/roundstart/definition,
	list/buyers,
	list/antag_candidates,
)
	PRIVATE_PROC(TRUE)
	while(length(buyers) && antag_tokens_enabled)
		var/mob/dead/new_player/buyer = pick_n_take(buyers)
		if(QDELETED(buyer) || !(buyer in antag_candidates) || !GET_CLIENT(buyer) || buyer.ready != PLAYER_READY_TO_PLAY)
			continue
		var/buyer_key = buyer.ckey
		var/list/account = SScentral.load_antag_tokens(buyer_key)
		if(QDELETED(buyer) || buyer.ready != PLAYER_READY_TO_PLAY || !buyer.mind)
			continue
		var/client/buyer_client = GET_CLIENT(buyer)
		if(buyer_client?.ckey != buyer_key)
			continue
		if(!account || account["tokens"] < 1)
			to_chat(buyer, span_warning("Антаг токен не использован: баланс недоступен."))
			continue
		if(!is_token_request_current(definition, buyer_client, buyer_key))
			continue
		var/datum/mind/buyer_mind = buyer.mind
		var/datum/dynamic_purchase/purchase = new(definition, DYNAMIC_BUDGET_ROUNDSTART)
		purchase.token_buyer = buyer_key
		purchase.assigned_candidates = list(buyer)
		if(!purchase.prepare(roundstart_crew, antag_candidates))
			continue
		var/buyer_ready = !QDELETED(buyer) && buyer.ready == PLAYER_READY_TO_PLAY && buyer.mind == buyer_mind
		if(!buyer_ready || purchase.selected_minds[1] != buyer_mind || !is_token_request_current(definition, GET_CLIENT(buyer), buyer_key))
			purchase.cancel("Token request changed.")
			continue
		log_dynamic("Antag token: [buyer_key] selected for [definition.config_tag] at [definition.cost] roundstart points.")
		return TRUE
	return FALSE

/**
 * Check that the account still requests this ruleset.
 *
 * Rechecks the connected client, interview status, age threshold and administrative restrictions.
 *
 * Arguments:
 * * ruleset - Shared definition of the requested role.
 * * buyer - Client currently attached to the requesting account.
 * * buyer_key - Account key captured before the lookup.
 */
/datum/controller/subsystem/dynamic/proc/is_token_request_current(datum/dynamic_ruleset/roundstart/ruleset, client/buyer, buyer_key)
	if(!buyer || buyer.ckey != buyer_key || buyer.interviewee)
		return FALSE
	if(!antag_tokens_enabled || (ruleset.type in admin_disabled_rulesets))
		return FALSE
	var/role_id = SScentral.antag_token_requests[buyer_key]
	if(!role_id || SScentral.antag_token_roles[role_id] != ruleset.type)
		return FALSE
	return buyer.get_remaining_days(ruleset.minimum_required_age) <= 0

/**
 * Validate the buyer's actual character after job assignment.
 *
 * Rejects changed minds and existing antagonists before delegating role restrictions to the definition.
 *
 * Arguments:
 * * ruleset - Shared definition of the requested role.
 * * player_mind - Mind selected during roundstart preparation.
 * * player_ckey - Account key recorded when the player was selected.
 */
/datum/controller/subsystem/dynamic/proc/can_assign_token_role(
	datum/dynamic_ruleset/roundstart/ruleset,
	datum/mind/player_mind,
	player_ckey,
)
	if(QDELETED(player_mind) || QDELETED(player_mind.current) || !isliving(player_mind.current) || length(player_mind.antag_datums))
		return FALSE

	if(player_mind.current.mind != player_mind || !is_token_request_current(ruleset, GET_CLIENT(player_mind.current), player_ckey))
		return FALSE

	return ruleset.is_valid_candidate(player_mind.current, GET_CLIENT(player_mind.current))

/**
 * Recheck the balance, role bans and request before delivery.
 *
 * Returns TRUE only while the purchase is active and the buyer still qualifies.
 *
 * Arguments:
 * * purchase - Active purchase holding the buyer's requested role.
 */
/datum/controller/subsystem/dynamic/proc/validate_token(datum/dynamic_purchase/purchase)
	if(!purchase.strategy.supports_antag_tokens)
		return FALSE
	var/player_ckey = purchase.token_buyer
	var/datum/dynamic_ruleset/roundstart/ruleset = purchase.resolved_ruleset
	var/list/account = SScentral.load_antag_tokens(player_ckey)
	if(!account || account["tokens"] < 1)
		return FALSE
	if(is_banned_from(player_ckey, list(ROLE_SYNDICATE, ruleset.jobban_flag || ruleset.pref_flag)))
		return FALSE
	if(budget_disabled || purchase.token_cancelled || !(purchase in active_purchases))
		return FALSE
	return can_assign_token_role(ruleset, purchase.selected_minds[1], player_ckey)

/**
 * Attempt the debit after a verified individual delivery.
 *
 * An unconfirmed debit alerts administrators for reconciliation. The already delivered role remains committed.
 *
 * Arguments:
 * * purchase - Committed purchase identifying the buyer and delivered role.
 */
/datum/controller/subsystem/dynamic/proc/debit_token(datum/dynamic_purchase/purchase)
	var/player_ckey = purchase.token_buyer
	var/datum/dynamic_ruleset/ruleset = purchase.resolved_ruleset
	if(!SScentral.consume_antag_token(player_ckey))
		var/error_message = "Antag token: [player_ckey] received [ruleset.config_tag] but the debit was not confirmed. Check the balance before adjusting it."
		log_dynamic(error_message)
		log_admin(error_message)
		message_admins(error_message)
		return
	log_dynamic("Antag token: [player_ckey] spent one token on [ruleset.config_tag].")
	log_admin("[player_ckey] spent one antag token on [ruleset.config_tag].")
	to_chat(purchase.successful_minds[1], span_notice("За роль [ruleset.name] списан 1 антаг токен."))
