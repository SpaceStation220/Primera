/**
 * Schedules and funds antagonist purchases across the round.
 *
 * Dynamic shares configured [/datum/dynamic_ruleset] definitions across attempts. Each [/datum/dynamic_purchase]
 * owns its roster, reservations and outcome. The subsystem tracks queued requests, active attempts and completed
 * history.
 */
SUBSYSTEM_DEF(dynamic)
	name = "Dynamic"
	wait = 5 MINUTES

	// These vars just exist for admins interfacing with dynamic
	/// Cooldown between "we're going to spawn a midround" and "we're actually spawning a midround", to give admins a chance to cancel
	COOLDOWN_DECLARE(midround_admin_cancel_period)
	/// Set to TRUE by hrefs if admins cancel a midround
	var/tmp/midround_admin_cancel = FALSE
	/// Set to TRUE by hrefs if admins reroll a midround
	var/tmp/midround_admin_reroll = FALSE
	/// Set to TRUE by admin panels if they want to max out the chance of a light ruleset spawning
	var/tmp/admin_forcing_next_light = FALSE
	/// Set to TRUE by admin panels if they want to max out the chance of a heavy ruleset spawning
	var/tmp/admin_forcing_next_heavy = FALSE
	/// Set to TRUE by admin panels if they want to max out the chance of a latejoin ruleset spawning
	var/tmp/admin_forcing_next_latejoin = FALSE
	/// List of ruleset typepaths that admins have explicitly disabled
	var/tmp/list/admin_disabled_rulesets = list()

	// Dynamic vars
	/// Reference to a dynamic tier datum, the tier picked for this round
	var/datum/dynamic_tier/current_tier
	/// The config for dynamic loaded from the toml file
	var/list/dynamic_config = list()
	/// Balances exclude purchases currently being prepared.
	var/list/budget = list(DYNAMIC_BUDGET_ROUNDSTART = 0, DYNAMIC_BUDGET_MIDROUND = 0, DYNAMIC_BUDGET_LATEJOIN = 0)
	/// Signed lobby adjustments applied after splitting the opening budget.
	var/list/opening_adjustments = list()
	/// Round-only overrides keyed by setting, retained across tier selection and config reloads.
	var/list/admin_income_settings = list()
	/// Points committed to successful purchases by funding source.
	var/list/spent = list(DYNAMIC_BUDGET_ROUNDSTART = 0, DYNAMIC_BUDGET_MIDROUND = 0, DYNAMIC_BUDGET_LATEJOIN = 0)
	/// Configured definitions keyed by type. Never store attempt state here.
	var/list/rulesets = list()
	/// Shared stateless purchase strategies keyed by type.
	var/list/purchase_strategies = list()
	/// Requests awaiting a roundstart or latejoin opportunity.
	var/list/datum/dynamic_purchase/queued_purchases = list()
	/// Purchases holding a reservation, including zero-cost forced attempts.
	var/list/datum/dynamic_purchase/active_purchases = list()
	/// Committed purchases in delivery order for weighting and round-end reporting.
	var/list/datum/dynamic_purchase/completed_purchases = list()
	/// One active contribution per ckey, mapped to a weak reference to its current mind.
	var/list/datum/weakref/budget_contributors = list()
	/// Station crew from the preliminary job assignment.
	var/roundstart_crew = 0
	/// Fraction of midround income retained with no living Security crew.
	var/min_security_multiplier = 0.7
	/// Fraction of living station crew needed in Security for full income. Zero disables scaling.
	var/target_security_ratio = 0.125
	/// Target antagonist equivalents per living station crew member.
	var/target_antag_ratio = 0.1
	/// Price of one antagonist equivalent, also used for roles outside Dynamic.
	var/standard_antag_cost = 10
	/// Maximum fractional income bonus when no living antagonists remain.
	var/max_antag_loss_bonus = 1
	/// Maximum minutes spent saving for an single midround purchase. Zero disables saving.
	var/max_saving_minutes = 30
	/// Time allowed for administrators to veto or reroll an automatic midround event.
	var/admin_veto_window = 30 SECONDS
	/// Percentage points subtracted from the attempt chance per unit of dead player fraction.
	var/death_penalty = 200
	/// Percentage points added for each failed latejoin purchase.
	var/latejoin_failure_bonus = 15
	/// Scale latejoin attempts until light midrounds open.
	var/early_latejoin_multiplier = 0.2
	/// Percent chance to report a different random non-green tier.
	var/random_advisory_chance = 10
	/// Percent chance to shift the advisory one tier when the random roll failed.
	var/adjacent_advisory_chance = 15
	/// World time at the last crew sample.
	var/last_income
	/// Points credited by the last Dynamic tick, excluding payments triggered by admin edits.
	var/last_tick_income
	/// Extended and Nations stop income and automatic purchases.
	var/budget_disabled = FALSE
	/// Cooldown for when we are allowed to spawn light rulesets
	COOLDOWN_DECLARE(light_ruleset_start)
	/// Cooldown for when we are allowed to spawn heavy rulesets
	COOLDOWN_DECLARE(heavy_ruleset_start)
	/// Cooldown for when we are allowed to spawn latejoin rulesets
	COOLDOWN_DECLARE(latejoin_ruleset_start)
	/// Tracks how many time we fail to spawn a latejoin (to up the odds next time)
	var/failed_latejoins = 0
	/// Cooldown between midround ruleset executions
	COOLDOWN_DECLARE(midround_cooldown)
	/// Cooldown between latejoin ruleset executions
	COOLDOWN_DECLARE(latejoin_cooldown)
	/// Light or heavy purchase being saved for. No candidates are held while saving.
	var/datum/dynamic_purchase/planned_midround
	/// Only links for the current attempt may cancel or reroll it.
	var/datum/dynamic_purchase/awaiting_veto
	/// Whether random events that spawn antagonists or modify dynamic are enabled
	var/antag_events_enabled = TRUE

/// Track actual character entries and permanent departures independently of client connections.
/datum/controller/subsystem/dynamic/Initialize()
	RegisterSignal(SSdcs, COMSIG_GLOB_CREWMEMBER_JOINED, PROC_REF(on_character_entered))
	RegisterSignals(SSdcs, list(COMSIG_GLOB_MIND_DNR, COMSIG_GLOB_MIND_ENTERED_CRYO), PROC_REF(on_character_departed))
	return SS_INIT_SUCCESS

/**
 * Return the shared ruleset definition for a type.
 *
 * The first lookup constructs the definition from the current configuration. Keep attempt state on
 * [/datum/dynamic_purchase] and leave the definition alive for other callers.
 *
 * Arguments:
 * * path - Ruleset typepath to look up.
 */
/datum/controller/subsystem/dynamic/proc/get_ruleset(path)
	if(!rulesets[path])
		rulesets[path] = new path(get_config())
	return rulesets[path]

/**
 * Return the shared purchase strategy, creating it on first use.
 *
 * Arguments:
 * * strategy_type - Concrete subtype of [/datum/dynamic_purchase_strategy].
 */
/datum/controller/subsystem/dynamic/proc/get_purchase_strategy(strategy_type)
	RETURN_TYPE(/datum/dynamic_purchase_strategy)
	if(!purchase_strategies[strategy_type])
		purchase_strategies[strategy_type] = new strategy_type()
	return purchase_strategies[strategy_type]

/**
 * Enforce the source ruleset's reuse policy when one definition selects another.
 *
 * Arguments:
 * * source - Definition selected before resolving the delivered role.
 * * current - Attempt to ignore when rechecking its own eligibility.
 * * purchase_history - Optional preview history replacing the live queue and purchases.
 */
/datum/controller/subsystem/dynamic/proc/source_available(
	datum/dynamic_ruleset/source,
	datum/dynamic_purchase/current,
	list/purchase_history = null,
)
	if(source.repeatable)
		return TRUE
	if(isnull(purchase_history))
		purchase_history = queued_purchases + active_purchases + completed_purchases
	for(var/datum/dynamic_purchase/previous as anything in purchase_history)
		if(previous != current && previous.selected_ruleset == source)
			return FALSE
	return TRUE

/**
 * Exclude Greenshift and zero-cost rulesets before applying budget, admin and purchase history restrictions.
 *
 * Arguments:
 * * ruleset - Definition being considered for selection.
 * * population_size - Projected station crew at roundstart or active players during play.
 * * tier - Numeric Dynamic tier used for selection or preview.
 * * available_budget - Current or projected funds for one purchase. Omit for reserved purchases or unrestricted previews.
 * * current - Purchase to skip when revalidating its own reservation.
 * * purchase_history - Optional purchases to consider instead of the live round. An empty list models a fresh draw.
 */
/datum/controller/subsystem/dynamic/proc/get_ruleset_weight(
	datum/dynamic_ruleset/ruleset,
	population_size,
	tier,
	available_budget = null,
	datum/dynamic_purchase/current,
	list/purchase_history = null,
)
	if(tier == DYNAMIC_TIER_GREEN)
		return 0
	if(isnull(ruleset.cost))
		// Variable-cost sources are affordable only when the draw contains a funded target.
		if(!source_available(ruleset, current, purchase_history))
			return 0
	else
		if(!ruleset.cost)
			return 0
		var/datum/dynamic_purchase_strategy/strategy = current?.strategy || get_purchase_strategy(ruleset.purchase_strategy)
		if(!isnull(available_budget) && !strategy.can_afford(ruleset, population_size, available_budget))
			return 0

	if(ruleset.type in admin_disabled_rulesets)
		return 0

	var/final_weight = ruleset.get_weight(population_size, tier)
	if(!final_weight)
		return 0

	if(isnull(purchase_history))
		purchase_history = completed_purchases + active_purchases
	for(var/datum/dynamic_purchase/previous as anything in purchase_history)
		if(previous == current)
			continue

		var/datum/dynamic_ruleset/other_ruleset = previous.resolved_ruleset
		if(tier != DYNAMIC_TIER_HIGH && (ruleset.ruleset_flags & RULESET_HIGH_IMPACT) && (other_ruleset.ruleset_flags & RULESET_HIGH_IMPACT))
			return 0

		if(ruleset.major_group && ruleset.major_group == other_ruleset.major_group)
			return 0

		if(other_ruleset.type != ruleset.type)
			continue

		if(!ruleset.repeatable)
			return 0

		var/units = previous.strategy.get_repeat_penalty_units(previous)
		final_weight -= ruleset.repeatable_weight_decrease * units

	return max(final_weight, 1)

/**
 * Check whether a pool has an outstanding purchase.
 *
 * Includes forced purchases that hold no points.
 *
 * Arguments:
 * * pool - One of [DYNAMIC_BUDGET_ROUNDSTART], [DYNAMIC_BUDGET_MIDROUND] or [DYNAMIC_BUDGET_LATEJOIN].
 */
/datum/controller/subsystem/dynamic/proc/has_active_purchase(pool)
	for(var/datum/dynamic_purchase/purchase as anything in active_purchases)
		if(purchase.pool == pool)
			return TRUE
	return FALSE

/**
 * Return the cached Dynamic configuration.
 *
 * Loads the TOML file when the cache is empty.
 */
/datum/controller/subsystem/dynamic/proc/get_config()
	if(!length(dynamic_config))
		load_config()
	return dynamic_config

/**
 * Read one setting for a ruleset or tier type.
 *
 * Uses the type's config tag and falls back to the supplied default when the setting is absent.
 *
 * Arguments:
 * * some_typepath - Ruleset or tier typepath whose config tag identifies the section.
 * * var_name - Name of the field being inspected.
 * * default_value - Value returned when no setting is available.
 */
/datum/controller/subsystem/dynamic/proc/get_config_value(datum/some_typepath, var_name, default_value)
	var/config_tag
	if(ispath(some_typepath, /datum/dynamic_ruleset))
		var/datum/dynamic_ruleset/ruleset_type = some_typepath
		config_tag = ruleset_type::config_tag
	else if(ispath(some_typepath, /datum/dynamic_tier))
		var/datum/dynamic_tier/tier_type = some_typepath
		config_tag = tier_type::config_tag
	else
		stack_trace("Dynamic get_config_value called with invalid typepath: [some_typepath]")
		return default_value

	if(isnull(config_tag)) // Technically valid
		return default_value

	if(!length(dynamic_config))
		load_config()

	var/config_value = dynamic_config?[config_tag]?[var_name]
	return isnull(config_value) ? default_value : config_value

/**
 * Read Dynamic settings from the server configuration directory.
 *
 * Valid budget and scheduling values override the defaults. Loading errors are logged without replacing the current settings.
 */
/datum/controller/subsystem/dynamic/proc/load_config()
	PRIVATE_PROC(TRUE)

	if(!CONFIG_GET(flag/dynamic_config_enabled))
		return

	var/config_file = "[global.config.directory]/dynamic.toml"
	var/list/result = rustg_raw_read_toml_file(config_file)
	if(!result["success"])
		log_dynamic("Failed to load config file! ([config_file] - [result["content"]])")
		return

	dynamic_config = json_decode(result["content"])
	var/security_floor = dynamic_config["budget"]?["min_security_multiplier"]
	var/security_target = dynamic_config["budget"]?["target_security_ratio"]
	var/target_ratio = dynamic_config["budget"]?["target_antag_ratio"]
	var/standard_cost = dynamic_config["budget"]?["standard_antag_cost"]
	var/loss_bonus = dynamic_config["budget"]?["max_antag_loss_bonus"]
	var/saving_minutes = dynamic_config["budget"]?["max_saving_time"]
	if(isnum(security_floor) && security_floor >= 0 && security_floor <= 1)
		min_security_multiplier = security_floor
	if(isnum(security_target) && security_target >= 0 && security_target <= 1)
		target_security_ratio = security_target
	if(isnum(target_ratio) && target_ratio >= 0 && !("target_antag_ratio" in admin_income_settings))
		target_antag_ratio = target_ratio
	if(isnum(standard_cost) && standard_cost > 0)
		standard_antag_cost = standard_cost
	if(isnum(loss_bonus) && loss_bonus >= 0)
		max_antag_loss_bonus = loss_bonus
	if(isnum(saving_minutes) && saving_minutes >= 0)
		max_saving_minutes = saving_minutes

	var/list/scheduling = dynamic_config["scheduling"]
	if(!islist(scheduling))
		return
	var/processing_interval_seconds = scheduling["processing_interval_seconds"]
	if(isnum(processing_interval_seconds) && processing_interval_seconds >= 1)
		wait = processing_interval_seconds SECONDS
	var/admin_veto_seconds = scheduling["admin_veto_seconds"]
	if(isnum(admin_veto_seconds) && admin_veto_seconds >= 0)
		admin_veto_window = admin_veto_seconds SECONDS
	var/death_penalty_points = scheduling["death_penalty"]
	if(isnum(death_penalty_points) && death_penalty_points >= 0)
		death_penalty = death_penalty_points
	var/failure_bonus_points = scheduling["latejoin_failure_bonus"]
	if(isnum(failure_bonus_points) && failure_bonus_points >= 0)
		latejoin_failure_bonus = failure_bonus_points
	var/early_multiplier = scheduling["early_latejoin_multiplier"]
	if(isnum(early_multiplier) && early_multiplier >= 0 && early_multiplier <= 1)
		early_latejoin_multiplier = early_multiplier
	var/random_chance = scheduling["random_advisory_chance"]
	if(isnum(random_chance) && random_chance >= 0 && random_chance <= 100)
		random_advisory_chance = random_chance
	var/adjacent_chance = scheduling["adjacent_advisory_chance"]
	if(isnum(adjacent_chance) && adjacent_chance >= 0 && adjacent_chance <= 100)
		adjacent_advisory_chance = adjacent_chance

/**
 * Instantiate the selected tier with server settings.
 *
 * An administrative choice still uses the actual player count when calculating the opening budget.
 *
 * Arguments:
 * * picked_tier - Tier typepath to instantiate.
 */
/datum/controller/subsystem/dynamic/proc/set_tier(picked_tier)
	current_tier = new picked_tier(dynamic_config)

/**
 * Return the advisory text to publish for the round.
 *
 * The reported tier may vary from the actual tier without changing purchases or income.
 */
/datum/controller/subsystem/dynamic/proc/get_advisory_report()
	var/shown_tier = current_tier.tier
	if(prob(random_advisory_chance))
		shown_tier = pick(list(DYNAMIC_TIER_LOW, DYNAMIC_TIER_LOWMEDIUM, DYNAMIC_TIER_MEDIUMHIGH, DYNAMIC_TIER_HIGH) - current_tier.tier)

	else if(prob(adjacent_advisory_chance))
		shown_tier = clamp(current_tier.tier + pick(-1, 1), DYNAMIC_TIER_LOW, DYNAMIC_TIER_HIGH)

	for(var/datum/dynamic_tier/tier_datum as anything in subtypesof(/datum/dynamic_tier))
		if(tier_datum::tier == shown_tier)
			return GET_DYNAMIC_CONFIG(tier_datum, advisory_report)

	return null

/**
 * Queue a roundstart or latejoin request.
 *
 * A planned request competes for the normal budget when a candidate is available. Gameplay callers can explicitly
 * force a free attempt.
 *
 * Arguments:
 * * ruleset_typepath - Roundstart or latejoin definition to queue.
 * * forced - TRUE bypasses ordinary funding and scheduling checks.
 * * source - Optional source ruleset for an explicitly chosen target.
 * * forced_limit - Explicit player limit for a forced variable-cost request.
 */
/datum/controller/subsystem/dynamic/proc/queue_ruleset(
	ruleset_typepath,
	forced = TRUE,
	datum/dynamic_ruleset/roundstart/source = null,
	forced_limit = null,
)
	if(!ispath(ruleset_typepath, /datum/dynamic_ruleset/latejoin) && !ispath(ruleset_typepath, /datum/dynamic_ruleset/roundstart))
		CRASH("queue_ruleset() was called with an invalid type: [ruleset_typepath]")

	var/pool = ispath(ruleset_typepath, /datum/dynamic_ruleset/roundstart) ? DYNAMIC_BUDGET_ROUNDSTART : DYNAMIC_BUDGET_LATEJOIN
	var/datum/dynamic_ruleset/ruleset = get_ruleset(ruleset_typepath)
	if(isnull(ruleset.cost))
		return FALSE
	if(source)
		if(pool != DYNAMIC_BUDGET_ROUNDSTART || SSticker.current_state > GAME_STATE_PREGAME)
			return FALSE
		if(!isnull(source.cost) || !source_available(source))
			return FALSE
		var/datum/dynamic_purchase_strategy/strategy = get_purchase_strategy(source.purchase_strategy)
		if(!strategy.can_purchase(ruleset, pool) || (forced && !strategy.valid_forced_cap(forced_limit)))
			return FALSE

	var/datum/dynamic_purchase/purchase = new(ruleset, pool, forced = forced, selected_ruleset = source)
	if(source && forced)
		purchase.cap_override = forced_limit
	queued_purchases += purchase
	return TRUE

/**
 * Draw a cooldown from the selected tier's interval.
 *
 * Returns deciseconds for a live scheduling category.
 *
 * Arguments:
 * * range - Scheduling category for the attempt.
 */
/datum/controller/subsystem/dynamic/proc/get_ruleset_cooldown(range)
	if(range == ROUNDSTART)
		stack_trace("Attempting to get cooldown for roundstart rulesets - this is redundant and is likely an error")
		return 0

	var/low = current_tier.ruleset_type_settings[range][EXECUTION_COOLDOWN_LOW] || 0
	var/high = current_tier.ruleset_type_settings[range][EXECUTION_COOLDOWN_HIGH] || 0
	return rand(low, high)

/**
 * Calculate the chance of attempting a midround purchase.
 *
 * An admin override guarantees the roll for its category. Funding and eligibility still apply.
 *
 * Arguments:
 * * range - Scheduling category for the attempt.
 */
/datum/controller/subsystem/dynamic/proc/get_midround_chance(range)
	if(admin_forcing_next_light && range == LIGHT_MIDROUND)
		return 100
	if(admin_forcing_next_heavy && range == HEAVY_MIDROUND)
		return 100

	return get_attempt_chance()

/**
 * Apply population pressure before any latejoin modifiers, then bound the final probability.
 *
 * Arguments:
 * * bonus - Percentage points added after applying the death penalty.
 * * multiplier - Scale applied to the adjusted chance.
 */
/datum/controller/subsystem/dynamic/proc/get_attempt_chance(bonus = 0, multiplier = 1)
	PRIVATE_PROC(TRUE)
	return calculate_attempt_chance(get_active_player_list(afk_check = TRUE), bonus, multiplier)

/**
 * Count each participating player once, including dead players in the denominator.
 *
 * Arguments:
 * * players - Active participants, excluding lobby players and observers who never joined.
 * * bonus - Percentage points added after the death penalty.
 * * multiplier - Scale applied before clamping the final probability.
 */
/datum/controller/subsystem/dynamic/proc/calculate_attempt_chance(list/players, bonus = 0, multiplier = 1)
	var/dead = 0
	for(var/mob/player as anything in players)
		if(player.stat == DEAD)
			dead++
	var/total = length(players)
	if(!total)
		return 0

	return clamp((100 - death_penalty * (dead / total) + bonus) * multiplier, 0, 100)

/**
 * Calculate the chance of attempting a latejoin purchase.
 *
 * Previous failed attempts raise the chance. Early arrivals receive a reduced chance until light midrounds open.
 */
/datum/controller/subsystem/dynamic/proc/get_latejoin_chance()
	if(admin_forcing_next_latejoin)
		return 100

	var/multiplier = COOLDOWN_FINISHED(src, light_ruleset_start) ? 1 : early_latejoin_multiplier
	return get_attempt_chance(failed_latejoins * latejoin_failure_bonus, multiplier)

/**
 * Set the ticker result and news report from completed purchases.
 *
 * Consult higher-priority outcomes first, preserving delivery order for ties. A missing team or
 * unresolved outcome leaves the next purchase eligible to report.
 */
/datum/controller/subsystem/dynamic/proc/set_round_result()
	var/list/reporting_purchases = list()
	for(var/datum/dynamic_purchase/purchase as anything in completed_purchases)
		if(purchase.resolved_ruleset.round_result_priority)
			reporting_purchases[purchase] = purchase.resolved_ruleset.round_result_priority

	sortTim(reporting_purchases, GLOBAL_PROC_REF(cmp_numeric_dsc), associative = TRUE)
	for(var/datum/dynamic_purchase/purchase as anything in reporting_purchases)
		if(purchase.resolved_ruleset.round_result(purchase))
			return

	SSticker.mode_result = "undefined"

	switch(GLOB.revolution_handler?.result)
		if(STATION_VICTORY)
			SSticker.mode_result = "loss - rev heads killed"
			SSticker.news_report = REVS_LOSE
		if(REVOLUTION_VICTORY)
			SSticker.mode_result = "win - heads killed"
			SSticker.news_report = REVS_WIN

	// Something nuked the station - it wasn't nuke ops (they set their own via their rulset)
	if(GLOB.station_was_nuked)
		SSticker.news_report = STATION_NUKED

	if(SSsupermatter_cascade.cascade_initiated)
		SSticker.news_report = SUPERMATTER_CASCADE

	// Only show this one if we have nothing better to show
	if(EMERGENCY_ESCAPED_OR_ENDGAMED && !SSticker.news_report)
		SSticker.news_report = SSshuttle.emergency?.is_hijacked() ? SHUTTLE_HIJACK : STATION_EVACUATED

/**
 * Disable automatic purchases and income.
 *
 * Cancels queued requests and discards the outstanding midround plan.
 */
/datum/controller/subsystem/dynamic/proc/force_extended()
	budget_disabled = TRUE
	QDEL_NULL(planned_midround)
	for(var/datum/dynamic_purchase/purchase as anything in queued_purchases.Copy())
		purchase.cancel("Extended mode.")

/**
 * Handle administrator links for queued and pending purchases.
 *
 * Checks admin rights and matches midround links against the current veto window and purchase reference.
 *
 * Arguments:
 * * href - Original BYOND link.
 * * href_list - Parsed administration action and target reference.
 */
/datum/controller/subsystem/dynamic/Topic(href, list/href_list)
	. = ..()
	if(href_list["admin_dequeue"])
		if(!check_rights(R_ADMIN))
			return
		var/datum/dynamic_purchase/to_remove = locate(href_list["admin_dequeue"]) in queued_purchases
		if(!istype(to_remove) || to_remove.pool != DYNAMIC_BUDGET_LATEJOIN)
			return
		to_remove.cancel("Dequeued by admin.")
		message_admins(span_adminnotice("[key_name_admin(usr)] [to_remove.resolved_ruleset.config_tag] from the latejoin queue."))
		log_admin("[key_name(usr)] removed [to_remove.resolved_ruleset.config_tag] from the latejoin queue.")
		return

	if(href_list["admin_reroll"])
		if(!check_rights(R_ADMIN) || midround_admin_reroll)
			return
		if(!awaiting_veto || href_list["admin_reroll"] != REF(awaiting_veto) || COOLDOWN_FINISHED(src, midround_admin_cancel_period))
			to_chat(usr, span_alert("Too late!"))
			return
		midround_admin_reroll = TRUE
		message_admins(span_adminnotice("[key_name_admin(usr)] rerolled the queued midround ruleset."))
		log_admin("[key_name(usr)] rerolled the queued midround ruleset.")
		return

	if(href_list["admin_cancel_midround"])
		if(!check_rights(R_ADMIN) || midround_admin_cancel)
			return
		if(!awaiting_veto || href_list["admin_cancel_midround"] != REF(awaiting_veto) || COOLDOWN_FINISHED(src, midround_admin_cancel_period))
			to_chat(usr, span_alert("Too late!"))
			return
		midround_admin_cancel = TRUE
		message_admins(span_adminnotice("[key_name_admin(usr)] cancelled the queued midround ruleset."))
		log_admin("[key_name(usr)] cancelled the queued midround ruleset.")
		return

#ifdef TESTING

/**
 * Export the compiled tier and ruleset defaults.
 *
 * Creates temporary definitions and overwrites the Dynamic TOML file in the configured directory.
 */
/datum/controller/subsystem/dynamic/proc/build_dynamic_toml()
	var/data = "\[budget\]\n"
	data += "min_security_multiplier = [initial(min_security_multiplier)]\n"
	data += "target_security_ratio = [initial(target_security_ratio)]\n"
	data += "target_antag_ratio = [initial(target_antag_ratio)]\n"
	data += "standard_antag_cost = [initial(standard_antag_cost)]\n"
	data += "max_antag_loss_bonus = [initial(max_antag_loss_bonus)]\n"
	data += "max_saving_time = [initial(max_saving_minutes)]\n\n"
	data += "\[scheduling\]\n"
	data += "processing_interval_seconds = [initial(wait) / (1 SECONDS)]\n"
	data += "admin_veto_seconds = [initial(admin_veto_window) / (1 SECONDS)]\n"
	data += "death_penalty = [initial(death_penalty)]\n"
	data += "latejoin_failure_bonus = [initial(latejoin_failure_bonus)]\n"
	data += "early_latejoin_multiplier = [initial(early_latejoin_multiplier)]\n"
	data += "random_advisory_chance = [initial(random_advisory_chance)]\n"
	data += "adjacent_advisory_chance = [initial(adjacent_advisory_chance)]\n\n"
	for(var/tier_type in subtypesof(/datum/dynamic_tier))
		var/datum/dynamic_tier/tier = new tier_type()
		if(!tier.config_tag)
			qdel(tier)
			continue

		data += "\[\"[tier.config_tag]\"\]\n"
		data += "name = \"[tier.name]\"\n"
		data += "min_pop = [tier.min_pop]\n"
		data += "weight = [tier.weight]\n"
		data += "advisory_report = \"[tier.advisory_report]\"\n"
		data += "budget_multiplier = [tier.budget_multiplier]\n"
		data += "population_soft_cap = [tier.population_soft_cap]\n"
		data += "population_soft_cap_multiplier = [tier.population_soft_cap_multiplier]\n"
		data += "roundstart_share = [tier.roundstart_share]\n"
		data += "midround_rate = [tier.midround_rate]\n"
		for(var/range in tier.ruleset_type_settings)
			for(var/setting in list(TIME_THRESHOLD, EXECUTION_COOLDOWN_LOW, EXECUTION_COOLDOWN_HIGH))
				var/duration = tier.ruleset_type_settings[range]?[setting] || 0
				data += "ruleset_type_settings.[range].[setting] = [duration / (1 MINUTES)]\n"

		data += "\n"
		qdel(tier)

	for(var/ruleset_type in subtypesof(/datum/dynamic_ruleset))
		var/datum/dynamic_ruleset/ruleset = new ruleset_type()
		if(!ruleset.config_tag)
			qdel(ruleset)
			continue

		data += "\[\"[ruleset.config_tag]\"\]\n"
		if(ruleset.cost)
			data += "cost = [ruleset.cost]\n"
		if(islist(ruleset.weight))
			for(var/i in 1 to length(ruleset.weight))
				data += "weight.[i] = [ruleset.weight[i]]\n"
		else
			data += "weight = [ruleset.weight || 0]\n"
		if(islist(ruleset.min_pop))
			for(var/i in 1 to length(ruleset.min_pop))
				data += "min_pop.[i] = [ruleset.min_pop[i]]\n"
		else
			data += "min_pop = [ruleset.min_pop || 0]\n"
		if(length(ruleset.blacklisted_roles))
			data += "blacklisted_roles = \[\n"
			for(var/i in ruleset.blacklisted_roles)
				data += "\t\"[i]\",\n"
			data += "\]\n"
		else
			data += "blacklisted_roles = \[\]\n"
		var/datum/dynamic_purchase_strategy/strategy = get_purchase_strategy(ruleset.purchase_strategy)
		if(strategy.uses_configured_limits)
			if(islist(ruleset.min_antag_cap))
				for(var/ruleset_min_antag_cap in ruleset.min_antag_cap)
					data += "min_antag_cap.[ruleset_min_antag_cap] = [ruleset.min_antag_cap[ruleset_min_antag_cap]]\n"
			else
				data += "min_antag_cap = [ruleset.min_antag_cap || 0]\n"
			if(islist(ruleset.max_antag_cap))
				for(var/ruleset_max_antag_cap in ruleset.max_antag_cap)
					data += "max_antag_cap.[ruleset_max_antag_cap] = [ruleset.max_antag_cap[ruleset_max_antag_cap]]\n"
			else if(!isnull(ruleset.max_antag_cap))
				data += "max_antag_cap = [ruleset.max_antag_cap]\n"
			else
				data += "# max_antag_cap = min_antag_cap\n"
		data += "repeatable_weight_decrease = [ruleset.repeatable_weight_decrease]\n"
		data += "minimum_required_age = [ruleset.minimum_required_age]\n"
		data += "\n"
		qdel(ruleset)

	var/filepath = "[global.config.directory]/dynamic.toml"
	fdel(file(filepath))
	text2file(data, filepath)
	return TRUE
#endif
