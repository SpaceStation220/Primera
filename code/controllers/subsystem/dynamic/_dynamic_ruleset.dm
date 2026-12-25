/**
 * Defines the eligibility, pricing and delivery hooks for one Dynamic ruleset.
 *
 * The subsystem shares one configured instance per type. Use [/datum/dynamic_purchase] for rosters, teams and
 * funding. Use [/datum/dynamic_context] for values that a specific role needs across polls or callbacks.
 */
/datum/dynamic_ruleset
	/// Human-readable name of the ruleset.
	var/name
	/// Tag the ruleset uses for configuring.
	/// Don't change this unless you know what you're doing.
	var/config_tag

	/// What flag to check for jobbans?
	/// Optional, if unset, uses pref_flag for jobbans instead
	var/jobban_flag
	/// What flag to check for prefs?
	/// Required if the antag has an associated preference, and must be unique
	/// (unless RULESET_VARIATION is set in ruleset_flags)
	var/pref_flag
	/// Points for one independent role or a complete team. Zero is Force-only. Null uses the resolved role price.
	var/cost = 0
	/// Shared identity of major roles offered in more than one category.
	var/major_group
	/// Higher priorities report first. Zero leaves the result to other rulesets.
	var/round_result_priority = 0
	/// Strategy type for purchases originating from this definition.
	var/purchase_strategy = /datum/dynamic_purchase_strategy/individual
	/// Optional, purchase-owned state for rulesets with custom setup.
	var/context_type
	/// Role used to verify delivery. Defaults to the preview type unless the ruleset supplies an override.
	var/delivery_type
	/// Flags for this ruleset
	var/ruleset_flags = NONE
	/// Points to what antag datum this ruleset will use for generating a preview icon in the prefs menu
	var/preview_antag_datum
	/// Relative selection weight, either one value or an entry per Dynamic tier.
	var/alist/weight = 0
	/// Minimum population for selection, either one value or an entry per Dynamic tier.
	var/alist/min_pop = 0
	/// List of roles that are blacklisted from this ruleset
	/// For roundstart rulesets, it will prevent players from being selected for this ruleset if they have one of these roles
	/// For latejoin or midround rulesets, it will prevent players from being assigned to this ruleset if they have one of these roles
	var/list/blacklisted_roles = list()
	/// Minimum team size, fixed or scaled by population.
	/// Scaling rounds population divided by the denominator up, adds the offset and applies any maximum.
	var/min_antag_cap = 1
	/// Upper roster limit for teams. Defaults to the minimum if unset.
	var/max_antag_cap
	/// If set to TRUE, dynamic will be able to draft this ruleset again later on
	var/repeatable = FALSE
	/// Every time this ruleset is selected, the weight will be decreased by this amount
	var/repeatable_weight_decrease = 2
	/// Players whose account is less than this many days old will be filtered out of the candidate list
	var/minimum_required_age = 0
	/// Templates necessary for this ruleset to be executed
	VAR_PROTECTED/list/ruleset_lazy_templates

/**
 * Initialize a definition using its configured section.
 *
 * Omitting configuration preserves the compiled defaults for the TOML exporter.
 *
 * Arguments:
 * * dynamic_config - Parsed Dynamic configuration keyed by config tag.
 */
/datum/dynamic_ruleset/New(list/dynamic_config)
	apply_config(dynamic_config)
	delivery_type ||= preview_antag_datum

/**
 * Apply settings from the section named by this ruleset's config tag.
 *
 * Pregame definitions receive another pass after station traits adjust the configuration.
 *
 * Arguments:
 * * dynamic_config - Parsed Dynamic configuration keyed by config tag.
 */
/datum/dynamic_ruleset/proc/apply_config(list/dynamic_config)
	for(var/new_var in dynamic_config?[config_tag])
		set_config_value(new_var, dynamic_config[config_tag][new_var])

/**
 * Validate and apply one ruleset setting.
 *
 * Rejects protected fields and invalid costs. Tier maps are converted to numeric keys.
 *
 * Arguments:
 * * new_var - Configuration field to update.
 * * new_val - Value read from the corresponding TOML section.
 */
/datum/dynamic_ruleset/proc/set_config_value(new_var, new_val)
	if(!(new_var in vars))
		log_dynamic("Erroneous config edit rejected: [new_var]")
		return FALSE
	var/static/list/locked_config_values = list(
		NAMEOF_STATIC(src, purchase_strategy),
		NAMEOF_STATIC(src, context_type),
		NAMEOF_STATIC(src, delivery_type),
		nameof(/datum/dynamic_ruleset/roundstart::execute_last),
		nameof(/datum/dynamic_ruleset/roundstart::forced_job_type),
		NAMEOF_STATIC(src, major_group),
		NAMEOF_STATIC(src, round_result_priority),
		NAMEOF_STATIC(src, config_tag),
		NAMEOF_STATIC(src, jobban_flag),
		NAMEOF_STATIC(src, pref_flag),
		NAMEOF_STATIC(src, preview_antag_datum),
		NAMEOF_STATIC(src, ruleset_flags),
		NAMEOF_STATIC(src, ruleset_lazy_templates),
		NAMEOF_STATIC(src, vars),
	)

	if(new_var in locked_config_values)
		log_dynamic("Bad config edit rejected: [new_var]")
		return FALSE

	if(new_var == NAMEOF(src, min_antag_cap) || new_var == NAMEOF(src, max_antag_cap))
		var/datum/dynamic_purchase_strategy/strategy = SSdynamic.get_purchase_strategy(purchase_strategy)
		if(!strategy.uses_configured_limits)
			return FALSE
	if(new_var == NAMEOF(src, repeatable) && (cost || isnull(cost)))
		return FALSE
	if(new_var == NAMEOF(src, cost) && (!isnum(new_val) || new_val <= 0 || !initial(cost)))
		return FALSE
	if(islist(new_val) && (new_var == NAMEOF(src, weight) || new_var == NAMEOF(src, min_pop)))
		new_val = load_tier_list(new_val)

	vars[new_var] = new_val
	return TRUE

/**
 * Protect the identity and purchase model of a shared definition.
 *
 * Other variable edits follow the parent implementation.
 *
 * Arguments:
 * * var_name - Name of the field being inspected.
 * * var_value - Proposed value from View Variables.
 */
/datum/dynamic_ruleset/vv_edit_var(var_name, var_value)
	if(var_name == NAMEOF(src, config_tag) || var_name == NAMEOF(src, purchase_strategy) || var_name == NAMEOF(src, context_type))
		return FALSE
	return ..()

/**
 * Convert TOML tier keys to numeric indices.
 *
 * Out-of-range indices are reported and clamped to the supported tier range.
 *
 * Arguments:
 * * incoming_list - Tier settings with text keys as read from TOML.
 */
/datum/dynamic_ruleset/proc/load_tier_list(list/incoming_list)
	PRIVATE_PROC(TRUE)

	var/alist/tier_list = alist()
	// loads a list of list("2" = 1, "3" = 3) into an alist(2 = 1, 3 = 3)
	for(var/tier in incoming_list)
		var/tier_value = text2num(tier)
		if (tier_value > DYNAMIC_TIER_HIGH)
			stack_trace("Dynamic config for [name] encountered a tier value exceeding DYNAMIC_TIER_HIGH!")
			message_admins(span_boldannounce("Dynamic config for [name] encountered a tier value exceeding DYNAMIC_TIER_HIGH!"))
			tier_value = DYNAMIC_TIER_HIGH
		else if (tier_value < DYNAMIC_TIER_GREEN)
			stack_trace("Dynamic config for [name] encountered a negative tier value, below DYNAMIC_TIER_GREEN!")
			message_admins(span_boldannounce("Dynamic config for [name] encountered a negative tier value, below DYNAMIC_TIER_GREEN!"))
			tier_value = DYNAMIC_TIER_GREEN
		tier_list[tier_value] = incoming_list[tier]

	return tier_list

/**
 * Check ruleset-wide prerequisites before choosing candidates.
 *
 * Overrides can require a valid spawn location or an available team slot. Checks can run repeatedly during one
 * purchase.
 */
/datum/dynamic_ruleset/proc/can_be_selected()
	return TRUE

/**
 * Resolve a value from a sparse tier map.
 *
 * Searches higher tiers first, then lower tiers, and returns zero if no numeric entry exists.
 *
 * Arguments:
 * * values - Numeric values indexed by tier.
 * * tier - Numeric Dynamic tier used to look up the configured value.
 */
/datum/dynamic_ruleset/proc/get_tier_specific_value(alist/values, tier)
	PRIVATE_PROC(TRUE)
	if(isnum(values[tier]))
		return values[tier]

	// search higher tiers
	for(var/i in tier to 4)
		if(isnum(values[i]))
			return values[i]

	// no dice, lower tiers?
	for(var/i in tier to 1 step -1)
		if(isnum(values[i]))
			return values[i]

	return 0

/**
 * Return the base weight for the given population and tier before SSdynamic applies global restrictions.
 *
 * Arguments:
 * * population_size - Projected station crew at roundstart or active players during play.
 * * tier - Numeric Dynamic tier used to look up the configured value.
 */
/datum/dynamic_ruleset/proc/get_weight(population_size = 0, tier = DYNAMIC_TIER_LOW)
	SHOULD_NOT_OVERRIDE(TRUE)

	if(!can_be_selected())
		return 0

	var/final_minpop = islist(min_pop) ? get_tier_specific_value(min_pop, tier) : min_pop
	if(final_minpop > population_size)
		return 0

	var/base_weight = islist(weight) ? get_tier_specific_value(weight, tier) : weight
	return max(base_weight, 0)

/**
 * Recheck conditions that depend on this particular attempt.
 *
 * Called during preparation and immediately before delivery. Returning FALSE cancels the purchase.
 *
 * Arguments:
 * * purchase - Attempt whose conditions must still hold at the current lifecycle stage.
 */
/datum/dynamic_ruleset/proc/validate_purchase(datum/dynamic_purchase/purchase)
	return TRUE

/**
 * Resolve the mind to reserve for a candidate.
 *
 * Existing characters retain their minds. Ghost rulesets allocate a fresh mind for each volunteer.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 */
/datum/dynamic_ruleset/proc/get_candidate_mind(mob/candidate)
	return candidate.mind

/**
 * Return the combined set of excluded job titles.
 *
 * Combines server policy with restrictions specific to the role.
 */
/datum/dynamic_ruleset/proc/get_blacklisted_roles()
	return get_config_blacklisted_roles() | get_always_blacklisted_roles()

/**
 * Build job exclusions from configuration and job flags.
 *
 * Uses a copy so conditional restrictions never modify the shared definition.
 */
/datum/dynamic_ruleset/proc/get_config_blacklisted_roles()
	SHOULD_NOT_OVERRIDE(TRUE)
	var/list/blacklist = blacklisted_roles.Copy()
	for(var/datum/job/job as anything in SSjob.all_occupations)
		var/protected = (job.job_flags & JOB_ANTAG_PROTECTED)
		var/blacklisted = (job.job_flags & JOB_ANTAG_BLACKLISTED)
		if((CONFIG_GET(flag/protect_roles_from_antagonist) && protected) || blacklisted)
			blacklist |= job.title
	if(CONFIG_GET(flag/protect_assistant_from_antagonist))
		blacklist |= JOB_ASSISTANT
	return blacklist

/**
 * Return jobs excluded by the mechanics of the role.
 *
 * The default excludes AI and cyborg positions. Overrides may replace or extend this list.
 */
/datum/dynamic_ruleset/proc/get_always_blacklisted_roles()
	return list(
		JOB_AI,
		JOB_CYBORG,
	)

/**
 * Filter candidates by preferences, account age, bans and role requirements.
 *
 * Ban queries can sleep. Rechecks the client before delegating to role-specific validation.
 *
 * Arguments:
 * * antag_candidates - Players still eligible for consideration before role-specific filtering.
 * * explicit_opt_in - Whether the player explicitly requested the role, bypassing the general preference toggles.
 */
/datum/dynamic_ruleset/proc/trim_candidates(list/mob/antag_candidates, explicit_opt_in = FALSE)
	SHOULD_NOT_OVERRIDE(TRUE)

	var/list/valid_candidates = list()
	for(var/mob/candidate as anything in antag_candidates)
		var/client/candidate_client = GET_CLIENT(candidate)
		if(isnull(candidate_client))
			continue
		if(!explicit_opt_in && !candidate_client.prefs.read_preference(/datum/preference/toggle/antag_roll))
			continue
		if(candidate_client.get_remaining_days(minimum_required_age) > 0)
			continue
		if(!explicit_opt_in && pref_flag && !(pref_flag in candidate_client.prefs.be_special))
			continue
		if(is_banned_from(candidate.ckey, list(ROLE_SYNDICATE, jobban_flag || pref_flag)))
			continue
		if(QDELETED(candidate) || GET_CLIENT(candidate) != candidate_client)
			continue
		if(!is_valid_candidate(candidate, candidate_client))
			continue
		if(QDELETED(candidate) || GET_CLIENT(candidate) != candidate_client || !passes_candidate_roll(candidate))
			continue
		valid_candidates += candidate
	return valid_candidates

/**
 * Apply any one-time selection chance after eligibility checks. Delivery never repeats this roll.
 *
 * Arguments:
 * * candidate - Eligible player entering the draw.
 */
/datum/dynamic_ruleset/proc/passes_candidate_roll(mob/candidate)
	return TRUE

/**
 * Draw up to the requested number of eligible candidates.
 *
 * Explicit assignments bypass the random draw. Ordinary candidates are sampled without replacement, using account
 * weights when enabled.
 *
 * Arguments:
 * * antag_candidates - Players still eligible for consideration before role-specific filtering.
 * * num_candidates - Maximum number of players to select.
 * * assigned - Explicitly requested players who must still pass mandatory checks.
 */
/datum/dynamic_ruleset/proc/select_candidates(list/mob/antag_candidates, num_candidates, list/assigned)
	SHOULD_NOT_OVERRIDE(TRUE)

	if(num_candidates <= 0)
		return list()

	if(assigned)
		if(length(assigned) > num_candidates)
			return list()
		return trim_candidates(assigned, explicit_opt_in = TRUE)

	// BANDASTATION EDIT START - Weighted candidate selection
	var/list/mob/valid_candidates = trim_candidates(antag_candidates)
	if(!length(valid_candidates))
		return list()

	if(!CONFIG_GET(flag/antag_weighted_selection))
		// Fallback to old random selection
		var/list/resulting_candidates = shuffle(valid_candidates)
		if(length(resulting_candidates) <= num_candidates)
			return resulting_candidates
		resulting_candidates.Cut(num_candidates + 1)
		return resulting_candidates

	// Build weighted list of candidates
	var/list/mob/weighted_candidates = list()
	for(var/mob/candidate as anything in valid_candidates)
		var/client/candidate_client = GET_CLIENT(candidate)
		if(!candidate_client)
			continue
		var/weight = get_candidate_weight(candidate_client.ckey)
		weighted_candidates[candidate] = weight

	if(!length(weighted_candidates))
		return list()

	// Select candidates using weighted random selection
	var/list/mob/resulting_candidates = list()
	for(var/i in 1 to min(num_candidates, length(weighted_candidates)))
		if(!length(weighted_candidates))
			break
		var/mob/picked = pick_weight(weighted_candidates)
		resulting_candidates += picked
		weighted_candidates -= picked

	return resulting_candidates
	// BANDASTATION EDIT END

/**
 * Load any map templates required by this definition.
 *
 * Lazy loading can sleep, so the purchase rechecks availability afterwards.
 */
/datum/dynamic_ruleset/proc/load_templates()
	SHOULD_NOT_OVERRIDE(TRUE)

	for(var/template in ruleset_lazy_templates)
		SSmapping.lazy_load_template(template)

/**
 * Check role-specific eligibility for a candidate.
 *
 * Roundstart overrides handle both lobby selection and the actual character after job assignment. Call the parent
 * to retain shared restrictions.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/proc/is_valid_candidate(mob/candidate, client/candidate_client)
	SHOULD_CALL_PARENT(TRUE)
	return TRUE

/**
 * Return the pool of potential players for this purchase.
 *
 * The default empty list supports events that manage their own recruitment.
 *
 * Arguments:
 * * purchase - Funded attempt that holds its reservation during recruitment.
 */
/datum/dynamic_ruleset/proc/collect_candidates(datum/dynamic_purchase/purchase)
	return list()

/**
 * Let temporary bodies and character-specific restrictions veto a live crew roll.
 *
 * Arguments:
 * * candidate - Character being considered during play.
 */
/datum/dynamic_ruleset/proc/can_roll_midround(mob/candidate)
	if(HAS_TRAIT(candidate, TRAIT_MIND_TEMPORARILY_GONE) || HAS_TRAIT(candidate, TRAIT_TEMPORARY_BODY))
		return FALSE

	return !(SEND_SIGNAL(candidate, COMSIG_MOB_MIND_BEFORE_MIDROUND_ROLL, src, pref_flag) & CANCEL_ROLL)

/**
 * Decide whether this definition supports a purchase during play.
 *
 * Arguments:
 * * forced - Whether this attempt bypasses ordinary scheduling and funding.
 * * admin_requested - Whether an administrator requested the purchase.
 */
/datum/dynamic_ruleset/proc/can_run_midround(forced, admin_requested)
	return FALSE

/**
 * Record role-specific preparation on the purchase before jobs or bodies change.
 *
 * Arguments:
 * * purchase - Attempt holding the temporary state.
 * * person - Mind selected for delivery.
 * * player - Character or volunteer selected in the draw.
 */
/datum/dynamic_ruleset/proc/reserve_member(datum/dynamic_purchase/purchase, datum/mind/person, mob/player)
	return

/**
 * Recheck eligibility after the purchase verifies the account and exclusions.
 *
 * Live characters have already passed their weighted roll. Never reroll it at delivery.
 *
 * Arguments:
 * * purchase - Attempt that reserved this member.
 * * person - Mind selected for delivery.
 * * player - Current character or original volunteer.
 */
/datum/dynamic_ruleset/proc/is_valid_member(datum/dynamic_purchase/purchase, datum/mind/person, mob/player)
	if(player.mind != person || player.stat == DEAD || person.has_antag_datum(delivery_type))
		return FALSE
	return is_valid_candidate(player, GET_CLIENT(player))

/**
 * Finish preparing a member once the roster meets its minimum.
 *
 * Arguments:
 * * purchase - Attempt holding the verified roster.
 * * person - Mind about to receive the role.
 */
/datum/dynamic_ruleset/proc/prepare_delivery(datum/dynamic_purchase/purchase, datum/mind/person)
	return TRUE

/**
 * Undo preparation for a member who did not receive the role.
 *
 * Arguments:
 * * purchase - Attempt holding the original state.
 * * person - Mind being released.
 */
/datum/dynamic_ruleset/proc/release_member(datum/dynamic_purchase/purchase, datum/mind/person)
	return

/**
 * Report a successful role grant during play.
 *
 * Arguments:
 * * recipient - Mind that received this role.
 * * admin - Administrator who requested the grant, if any.
 */
/datum/dynamic_ruleset/proc/notify_midround_recipient(datum/mind/recipient, mob/admin)
	message_admins("[key_name_admin(admin)] recruited [key_name_admin(recipient)] as [config_tag] through Dynamic.")
	log_admin("[key_name(admin)] recruited [key_name(recipient)] as [config_tag] through Dynamic.")

/**
 * Assign the roster and record verified deliveries.
 *
 * Creates shared assignment arguments once. Each member counts only after receiving the expected antagonist datum.
 * Event overrides return whether the event started.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/proc/execute(datum/dynamic_purchase/purchase)
	var/list/execute_args = create_execute_args(purchase)
	for(var/datum/mind/mind as anything in purchase.selected_minds)
		if(QDELETED(mind))
			continue
		try
			assign_role(arglist(list(mind) + execute_args))
		catch(var/exception/failure)
			stack_trace("Dynamic [config_tag] assignment failed: [failure] at [failure.file]:[failure.line]")
		if(!QDELETED(mind) && mind.has_antag_datum(delivery_type))
			purchase.successful_minds += mind
	return length(purchase.successful_minds) > 0

/**
 * Decide whether a team below its minimum can be fully undone.
 *
 * The default allows a refund only when no grants or team members remain. An override must undo its own effects
 * before returning TRUE.
 *
 * Arguments:
 * * purchase - Undersized deployment whose effects must be checked before refunding.
 */
/datum/dynamic_ruleset/proc/rollback_group(datum/dynamic_purchase/purchase)
	return !length(purchase.successful_minds) && !length(purchase.team?.members)

/**
 * Build extra arguments shared by all assignments in one purchase.
 *
 * The list is appended after each candidate mind. Store teams needed for round results on the purchase.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/proc/create_execute_args(datum/dynamic_purchase/purchase)
	return list()

/**
 * Deliver the antagonist role to one selected mind.
 *
 * Subtypes may receive extra arguments from [/datum/dynamic_ruleset/proc/create_execute_args]. The caller checks
 * the resulting antagonist datum.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 */
/datum/dynamic_ruleset/proc/assign_role(datum/mind/candidate)
	PROTECTED_PROC(TRUE)
	stack_trace("Ruleset [src] does not implement assign_role()")
	return

/**
 * Apply this purchase's outcome to the ticker and news report.
 *
 * Return TRUE to stop the subsystem from consulting later purchases.
 *
 * Arguments:
 * * purchase - Completed purchase whose outcome is being evaluated.
 */
/datum/dynamic_ruleset/proc/round_result(datum/dynamic_purchase/purchase)
	return FALSE

/**
 * Collect admin choices for a configurable midround purchase.
 *
 * Store choices on the purchase context. Return [RULESET_CONFIG_CANCEL] to abandon the attempt.
 *
 * Arguments:
 * * admin - Administrator requesting immediate execution, if any.
 * * purchase - Pending purchase that owns the configuration choices.
 */
/datum/dynamic_ruleset/proc/configure_ruleset(mob/admin, datum/dynamic_purchase/purchase)
	stack_trace("Ruleset [type] sets flag RULESET_ADMIN_CONFIGURABLE but does not implement configure_ruleset!")
