/// Verifies that dynamic rulesets are setup properly without external configuration.
/datum/unit_test/dynamic_ruleset_sanity

/datum/unit_test/dynamic_ruleset_sanity/Run()
	for (var/datum/dynamic_ruleset/midround/ruleset as anything in subtypesof(/datum/dynamic_ruleset/midround))
		if(!initial(ruleset.config_tag))
			continue
		var/midround_ruleset_style = initial(ruleset.midround_type)
		if (midround_ruleset_style != HEAVY_MIDROUND && midround_ruleset_style != LIGHT_MIDROUND)
			TEST_FAIL("[ruleset] has an invalid midround_ruleset_style, it should be HEAVY_MIDROUND or LIGHT_MIDROUND")

/// Only one non-variation ruleset may own each antagonist preference.
/datum/unit_test/dynamic_unique_antag_flags

/datum/unit_test/dynamic_unique_antag_flags/Run()
	var/list/known_antag_flags = list()

	for (var/datum/dynamic_ruleset/ruleset as anything in subtypesof(/datum/dynamic_ruleset))
		if(!initial(ruleset.config_tag))
			continue

		var/antag_flag = initial(ruleset.pref_flag)

		// null antag flag is valid for rulesets with no associated preferecne
		if (isnull(antag_flag))
			// however if you set preview_antag_datum, it is assumed you do have a preference, and thus should have a flag
			if (initial(ruleset.preview_antag_datum))
				TEST_FAIL("[ruleset] sets preview_antag_datum, but has no pref_flag! \
					If you want to use a preview antag datum, you must set a pref_flag.")
			continue

		if(initial(ruleset.ruleset_flags) & RULESET_VARIATION)
			continue
		if(antag_flag in known_antag_flags)
			TEST_FAIL("[ruleset] shares [antag_flag] with [known_antag_flags[antag_flag]] without RULESET_VARIATION.")
		known_antag_flags[antag_flag] = ruleset

/// The latejoin preference has its own spritesheet key but shares the Vampire preview and ban.
/datum/unit_test/dynamic_vampire_preference/Run()
	var/datum/dynamic_ruleset/roundstart/vampire/opening = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/latejoin/vampire/arrival = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT_EQUAL(serialize_antag_name(arrival.pref_flag), "vampirelatejoin", "Latejoin Vampire lost its TGUI icon key")
	TEST_ASSERT_EQUAL(arrival.preview_antag_datum, opening.preview_antag_datum, "Vampire preferences use different preview datums")
	TEST_ASSERT_EQUAL(arrival.jobban_flag, opening.pref_flag, "Latejoin Vampire bypasses the Vampire ban")

/// Keep temporary purchases and job reservations isolated from the running round.
/datum/unit_test/dynamic_fixture
	abstract_type = /datum/unit_test/dynamic_fixture
	var/original_ghost_flags
	var/list/original_forced
	var/list/original_prevented
	var/list/original
	/// Shuttle state saved by tests that require an open purchase window.
	var/original_shuttle_mode
	/// Live player registry to restore after a simulated scheduling tick.
	var/list/original_players

/datum/unit_test/dynamic_fixture/Destroy()
	if(!isnull(original_players))
		GLOB.player_list = original_players
	if(!isnull(original_shuttle_mode))
		SSshuttle.emergency.mode = original_shuttle_mode
	if(original)
		for(var/datum/dynamic_purchase/purchase as anything in SSdynamic.active_purchases.Copy() + SSdynamic.queued_purchases.Copy())
			if(!(purchase in allocated))
				allocated += purchase
		for(var/datum/dynamic_purchase/purchase in allocated)
			if(!QDELETED(purchase))
				purchase.cancel("Test cleanup.")
		GLOB.ghost_role_flags = original_ghost_flags
		SSjob.forced_occupations = original_forced
		SSjob.prevented_occupations = original_prevented
		for(var/field in original)
			SSdynamic.vars[field] = original[field]
		original = null
	return ..()

/// Isolate live subsystem accounts and queues. Constructing a second subsystem replaces the global.
/datum/unit_test/dynamic_fixture/proc/setup_budget()
	original_ghost_flags = GLOB.ghost_role_flags
	original_forced = SSjob.forced_occupations
	original_prevented = SSjob.prevented_occupations
	SSjob.forced_occupations = list()
	SSjob.prevented_occupations = list()
	original = list()
	for(var/field in list(
		"budget", "spent", "active_purchases", "budget_disabled", "current_tier", "midround_cooldown",
		"budget_contributors", "wait", "next_fire", "opening_adjustments", "admin_income_settings", "last_tick_income",
		"completed_purchases", "admin_disabled_rulesets", "queued_purchases", "roundstart_crew",
		"last_income", "antag_tokens_enabled", "latejoin_cooldown",
		"latejoin_ruleset_start", "failed_latejoins", "admin_forcing_next_latejoin", "dynamic_config",
		"min_security_multiplier", "target_security_ratio", "target_antag_ratio", "standard_antag_cost", "max_antag_loss_bonus",
		"death_penalty", "planned_midround", "awaiting_veto", "admin_forcing_next_heavy",
		"heavy_ruleset_start", "light_ruleset_start", "admin_forcing_next_light", "max_saving_minutes",
		"admin_veto_window", "rulesets", "midround_admin_cancel", "midround_admin_reroll", "midround_admin_cancel_period",
	))
		original[field] = SSdynamic.vars[field]
	SSdynamic.current_tier = allocate(/datum/dynamic_tier/lowmedium)
	SSdynamic.budget_disabled = FALSE
	SSdynamic.budget_contributors = list()
	SSdynamic.opening_adjustments = list()
	SSdynamic.admin_income_settings = list()
	SSdynamic.last_tick_income = null
	SSdynamic.antag_tokens_enabled = TRUE
	SSdynamic.completed_purchases = list()
	SSdynamic.admin_disabled_rulesets = list()
	SSdynamic.queued_purchases = list()
	SSdynamic.roundstart_crew = 30
	SSdynamic.last_income = null
	SSdynamic.planned_midround = null
	SSdynamic.awaiting_veto = null
	SSdynamic.admin_forcing_next_heavy = FALSE
	SSdynamic.admin_forcing_next_light = FALSE
	SSdynamic.spent = list(DYNAMIC_BUDGET_ROUNDSTART = 0, DYNAMIC_BUDGET_MIDROUND = 0, DYNAMIC_BUDGET_LATEJOIN = 0)
	SSdynamic.active_purchases = list()
	SSdynamic.budget = SSdynamic.spent.Copy()
	COOLDOWN_RESET(SSdynamic, midround_cooldown)
	COOLDOWN_RESET(SSdynamic, latejoin_cooldown)

/**
 * Create an attempt at the reservation stage without collecting candidates.
 *
 * Arguments:
 * * role - Definition responsible for delivering the role.
 * * pool - Budget funding the attempt.
 * * source - Optional definition that selected the role.
 */
/datum/unit_test/dynamic_fixture/proc/preparing_purchase(datum/dynamic_ruleset/role, pool, datum/dynamic_ruleset/source)
	var/datum/dynamic_purchase/purchase = allocate(/datum/dynamic_purchase, role, pool, FALSE, source)
	purchase.state = PURCHASE_PREPARING
	return purchase

/// Keep an evacuation in the test world from blocking ordinary midround and latejoin purchases.
/datum/unit_test/dynamic_fixture/proc/setup_borrowing()
	setup_budget()
	original_shuttle_mode = SSshuttle.emergency.mode
	SSshuttle.emergency.mode = SHUTTLE_IDLE

/// A latejoin contribution must never fund two purchases or be refunded to midround.
/datum/unit_test/dynamic_budget
	parent_type = /datum/unit_test/dynamic_fixture

/datum/unit_test/dynamic_budget/Run()
	setup_borrowing()
	SSdynamic.budget = list(DYNAMIC_BUDGET_MIDROUND = 6.5, DYNAMIC_BUDGET_LATEJOIN = 4)
	var/datum/dynamic_ruleset/midround/from_living/traitor/role = allocate(__IMPLIED_TYPE__)
	role.min_pop = 0
	var/datum/dynamic_purchase/first = preparing_purchase(role, DYNAMIC_BUDGET_MIDROUND)
	var/datum/dynamic_purchase/second = preparing_purchase(role, DYNAMIC_BUDGET_MIDROUND)
	TEST_ASSERT(SSdynamic.reserve_purchase(first, 1), "Combined funds should cover the purchase")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 0, "Midround funds should be spent first")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 0.5, "Only the shortfall should be borrowed")
	TEST_ASSERT(!SSdynamic.reserve_purchase(second, 1), "Reserved points were reused")
	SSdynamic.finish_purchase(first, 0)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 6.5, "Refund lost midround points")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 4, "Refund lost latejoin points")
	TEST_ASSERT(SSdynamic.reserve_purchase(second, 1), "Refund did not restore purchasing power")
	SSdynamic.finish_purchase(second, second.price(1))
	SSdynamic.finish_purchase(second, 0)
	TEST_ASSERT_EQUAL(SSdynamic.spent[DYNAMIC_BUDGET_MIDROUND], 6.5, "Incorrect midround spend")
	TEST_ASSERT_EQUAL(SSdynamic.spent[DYNAMIC_BUDGET_LATEJOIN], 3.5, "Incorrect latejoin spend")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 0.5, "Committed latejoin points were refunded")
	TEST_ASSERT_EQUAL(SSdynamic.available_points(DYNAMIC_BUDGET_MIDROUND), 0.5, "Combined balance changed after a duplicate settlement")

	// Even the highest tier cannot buy a second Wizard through a different pool.
	GLOB.ghost_role_flags |= GHOSTROLE_MIDROUND_EVENT
	var/datum/dynamic_ruleset/midround/from_ghosts/wizard/wizard = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(SSdynamic.get_ruleset_weight(wizard, 100, DYNAMIC_TIER_HIGH), "Wizard should be eligible before the first purchase")
	var/datum/dynamic_purchase/previous = preparing_purchase(allocate(/datum/dynamic_ruleset/roundstart/wizard), DYNAMIC_BUDGET_ROUNDSTART)
	previous.state = PURCHASE_COMPLETED
	SSdynamic.completed_purchases += previous
	TEST_ASSERT_EQUAL(SSdynamic.get_ruleset_weight(wizard, 100, DYNAMIC_TIER_HIGH), 0, "A roundstart Wizard allowed a second Wizard at midround")

/// A fresh preview ignores live selections, repeat penalties and queued mass purchases.
/datum/unit_test/dynamic_budget/preview_history/Run()
	setup_budget()
	GLOB.ghost_role_flags |= GHOSTROLE_MIDROUND_EVENT
	SSdynamic.dynamic_config = list("High Chaos" = list(
		"budget_multiplier" = 1,
		"population_soft_cap" = 80,
		"population_soft_cap_multiplier" = 0.25,
		"roundstart_share" = 0.8,
		"midround_rate" = 0.02,
	))
	SSdynamic.set_income_setting("midround_rate", 0)
	SSdynamic.rulesets = list()
	var/datum/dynamic_ruleset/roundstart/wizard/wizard = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/midround/from_ghosts/wizard/midround_wizard = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/roundstart/traitor/traitor = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/roundstart/mass/mass = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/completed = preparing_purchase(wizard, DYNAMIC_BUDGET_ROUNDSTART)
	completed.state = PURCHASE_COMPLETED
	SSdynamic.completed_purchases += completed
	SSdynamic.active_purchases += preparing_purchase(traitor, DYNAMIC_BUDGET_ROUNDSTART)
	SSdynamic.queued_purchases += allocate(/datum/dynamic_purchase, traitor, DYNAMIC_BUDGET_ROUNDSTART, FALSE, mass)

	var/datum/dynamic_tester/preview = allocate(__IMPLIED_TYPE__)
	preview.num_players = 100
	preview.tier = DYNAMIC_TIER_HIGH
	preview.roundstart_rulesets = list(wizard, traitor, mass)
	preview.midround_rulesets = list(midround_wizard)
	preview.update_reports()
	TEST_ASSERT_EQUAL(preview.points[DYNAMIC_BUDGET_ROUNDSTART], 68, "Preview ignored the selected tier's cap, multiplier or split")
	TEST_ASSERT_EQUAL(preview.points[DYNAMIC_BUDGET_LATEJOIN], 17, "Preview lost the complementary share")
	TEST_ASSERT(abs(preview.income - 1.7) < 0.0001, "Preview ignored the selected tier's income settings")
	var/list/opening = preview.roundstart_ruleset_report
	TEST_ASSERT_EQUAL(opening[wizard]["weight"], wizard.get_weight(100, preview.tier), "A completed Wizard affected the opening preview")
	TEST_ASSERT_EQUAL(opening[traitor]["weight"], traitor.weight, "An active purchase reduced the preview weight")
	TEST_ASSERT_EQUAL(opening[mass]["weight"], mass.weight, "A queued mass purchase blocked the preview")
	TEST_ASSERT(preview.heavy_midround_ruleset_report[midround_wizard]["weight"], "A live Wizard blocked the midround preview")
	TEST_ASSERT(!SSdynamic.get_ruleset_weight(midround_wizard, 100, preview.tier), "Preview erased a live major role")
	TEST_ASSERT(!SSdynamic.source_available(mass), "Preview erased the live mass queue")
	TEST_ASSERT(SSdynamic.get_ruleset_weight(traitor, 100, preview.tier) < traitor.weight, "Preview erased the live repeat penalty")

	preview.num_players = 40
	preview.update_reports()
	TEST_ASSERT_EQUAL(preview.roundstart_ruleset_report[wizard]["weight"], 0, "An unaffordable Wizard entered the preview")

/// A disconnected buyer must release the same slot that an ordinary draw would use.
/datum/unit_test/dynamic_budget/failed_checkout/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/traitor/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/token_slot = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	var/datum/dynamic_purchase/ordinary_slot = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	// A nonempty key that normalizes to null fails validation before database access.
	token_slot.token_buyer = "!"
	SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART] = role.cost
	TEST_ASSERT(SSdynamic.reserve_purchase(token_slot, 1), "Token purchase could not reserve a funded slot")
	token_slot.state = PURCHASE_PREPARED
	TEST_ASSERT(!SSdynamic.reserve_purchase(ordinary_slot, 1), "An ordinary draw spent the buyer's reserved points")
	TEST_ASSERT(!token_slot.execute(), "Invalid token purchase succeeded")
	TEST_ASSERT_EQUAL(token_slot.state, PURCHASE_CANCELLED, "Invalid checkout did not cancel")
	TEST_ASSERT_EQUAL(SSdynamic.reserved_points(DYNAMIC_BUDGET_ROUNDSTART), 0, "Failed checkout retained a reservation")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], role.cost, "Failed checkout did not restore the purchase price")
	TEST_ASSERT(SSdynamic.reserve_purchase(ordinary_slot, 1), "Failed checkout blocked the ordinary replacement")
	ordinary_slot.cancel("Replacement released.")

/// Check the opening accounts and per-minute income for forty ready and living crew.
/datum/unit_test/dynamic_budget/distribution/proc/check_tier(tier_type, opening, latejoin, income)
	var/datum/dynamic_tier/tier = allocate(tier_type)
	var/list/points = SSdynamic.initial_budget(40, tier)
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_ROUNDSTART], opening, "Unexpected opening budget for [tier.name]")
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_LATEJOIN], latejoin, "Unexpected latejoin budget for [tier.name]")
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_MIDROUND], 0, "Midround received initial funds for [tier.name]")
	TEST_ASSERT(abs(SSdynamic.midround_income(40, tier) - income) < 0.0001, "Unexpected income for [tier.name]")

/// Each tier determines its own funding split and base income before staffing and antagonist adjustments.
/datum/unit_test/dynamic_budget/distribution/Run()
	setup_budget()
	check_tier(/datum/dynamic_tier/greenshift, 0, 0, 0)
	check_tier(/datum/dynamic_tier/low, 24, 16, 0.36)
	check_tier(/datum/dynamic_tier/lowmedium, 35, 15, 0.5)
	check_tier(/datum/dynamic_tier/mediumhigh, 48, 12, 0.66)
	check_tier(/datum/dynamic_tier/high, 70, 0, 0.84)

	var/datum/dynamic_tier/tier = SSdynamic.current_tier
	SSdynamic.min_security_multiplier = 0.7
	SSdynamic.target_security_ratio = 0.125
	SSdynamic.standard_antag_cost = 10
	SSdynamic.target_antag_ratio = 0.1
	SSdynamic.max_antag_loss_bonus = 1
	TEST_ASSERT(abs(SSdynamic.midround_income(40, tier, 40, 0) - 0.35) < 0.0001, "No Security should apply the configured floor")
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(40, tier, 40, 5), 0.5, "One Security member per eight crew should restore full income")
	TEST_ASSERT(abs(SSdynamic.midround_income(60, tier, 60, 6) - 0.705) < 0.0001, "The staffing target should retain fractional crew")
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(60, tier, 60, 8), 0.75, "Excess Security should not increase income above the base rate")
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(40, tier, 0), 1, "Losing all antagonists should apply the full bonus")

	SSdynamic.target_security_ratio = 0.2
	TEST_ASSERT(abs(SSdynamic.midround_income(40, tier, 20, 4) - 0.6375) < 0.0001, "Half staffing and half antagonist strength scaled incorrectly")
	SSdynamic.target_security_ratio = 0
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(40, tier, 40, 0), 0.5, "A zero staffing target should disable Security scaling")

/// The tier discounts only the excess population, before the budget split and income modifiers.
/datum/unit_test/dynamic_budget/population_soft_cap/Run()
	setup_budget()
	var/datum/dynamic_tier/tier = SSdynamic.current_tier
	var/list/points = SSdynamic.initial_budget(60, tier)
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_ROUNDSTART] + points[DYNAMIC_BUDGET_LATEJOIN], 75, "The last full-value player was discounted")
	points = SSdynamic.initial_budget(61, tier)
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_ROUNDSTART] + points[DYNAMIC_BUDGET_LATEJOIN], 75.625, "The first player over the cap should contribute half points")
	points = SSdynamic.initial_budget(120, tier)
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_ROUNDSTART], 78.75, "The soft cap changed the opening split")
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_LATEJOIN], 33.75, "The soft cap changed the latejoin split")
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(120, tier), 1.125, "Base income should count 90 full-value crew")
	SSdynamic.target_antag_ratio = 0.1
	SSdynamic.standard_antag_cost = 10
	SSdynamic.max_antag_loss_bonus = 1
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(120, tier, 60), 1.6875, "The antagonist target must still count all 120 crew")
	SSdynamic.min_security_multiplier = 0.7
	SSdynamic.target_security_ratio = 0.125
	TEST_ASSERT(abs(SSdynamic.midround_income(120, tier, 120, 10) - 1.0125) < 0.0001, "The Security target must still count all 120 crew")

	TEST_ASSERT(!tier.set_config_value("population_soft_cap", -1), "Accepted a negative cap")
	TEST_ASSERT(!tier.set_config_value("population_soft_cap", 1.5), "Accepted a fractional cap")
	TEST_ASSERT(!tier.set_config_value("population_soft_cap_multiplier", -0.1), "Accepted a negative contribution")
	TEST_ASSERT(!tier.set_config_value("population_soft_cap_multiplier", 1.1), "Accepted a contribution above full value")
	TEST_ASSERT(tier.set_config_value("population_soft_cap_multiplier", 1), "Rejected full credit")
	TEST_ASSERT_EQUAL(tier.budget_population(120), 120, "Full credit discounted players above the cap")
	TEST_ASSERT(tier.set_config_value("population_soft_cap_multiplier", 0), "Rejected zero credit")
	TEST_ASSERT_EQUAL(tier.budget_population(120), 60, "Players above the cap still contributed at zero credit")
	TEST_ASSERT(tier.set_config_value("population_soft_cap", 0), "Could not disable the soft cap")
	points = SSdynamic.initial_budget(120, tier)
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_ROUNDSTART] + points[DYNAMIC_BUDGET_LATEJOIN], 150, "Disabling the soft cap still discounted opening points")
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(120, tier), 1.5, "Disabling the soft cap still discounted income")

/// Only tier settings override compiled defaults. Lobby edits apply only to the live round.
/datum/unit_test/dynamic_budget/tier_config/Run()
	setup_budget()
	var/list/settings = list(
		"budget" = list("roundstart_share" = 0.3, "midround_rate" = 0.05),
		"Low Chaos" = list("budget_multiplier" = 0.75, "roundstart_share" = 0.5, "midround_rate" = 0.02),
		"High Chaos" = list("roundstart_share" = 1, "midround_rate" = 0),
	)
	var/datum/dynamic_tier/lowmedium/unconfigured = allocate(__IMPLIED_TYPE__, settings)
	TEST_ASSERT_EQUAL(unconfigured.roundstart_share, initial(unconfigured.roundstart_share), "Global share replaced the tier default")
	TEST_ASSERT_EQUAL(unconfigured.midround_rate, initial(unconfigured.midround_rate), "Global rate replaced the tier default")
	var/datum/dynamic_tier/low/low = allocate(__IMPLIED_TYPE__, settings)
	var/list/points = SSdynamic.initial_budget(33, low)
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_ROUNDSTART], 12.375, "Custom allocation rounded the roundstart balance")
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_LATEJOIN], 12.375, "Custom allocation lost the complementary share")
	TEST_ASSERT_EQUAL(low.midround_rate, 0.02, "Configured tier rate was ignored")
	var/datum/dynamic_tier/high/high = allocate(__IMPLIED_TYPE__, settings)
	TEST_ASSERT(!high.set_config_value("roundstart_share", 1.1), "Accepted a share over 100%")
	TEST_ASSERT(!high.set_config_value("roundstart_share", -0.1), "Accepted a negative share")
	TEST_ASSERT(!high.set_config_value("midround_rate", -1), "Accepted a negative rate")
	TEST_ASSERT_EQUAL(high.roundstart_share, 1, "Invalid share changed the configured split")
	TEST_ASSERT_EQUAL(high.midround_rate, 0, "Invalid rate resumed a paused tier")

	SSdynamic.current_tier = null
	TEST_ASSERT_NULL(SSdynamic.get_midround_rate(), "Lobby displayed a rate before choosing a tier")
	TEST_ASSERT(SSdynamic.set_income_setting("midround_rate", 0), "Could not pause income before tier selection")
	SSdynamic.current_tier = low
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(40, low), 0, "Picking a tier erased the lobby override")
	TEST_ASSERT_EQUAL(low.midround_rate, 0.02, "Lobby override changed the tier configuration")

/// A lobby selection keeps its tier and admin overrides while picking up the final round configuration.
/datum/unit_test/dynamic_budget/tier_refresh/Run()
	setup_budget()
	SSdynamic.rulesets = list()
	SSdynamic.dynamic_config = list("Low-Medium Chaos" = list("budget_multiplier" = 2))
	SSdynamic.set_tier(/datum/dynamic_tier/lowmedium)
	allocated += SSdynamic.current_tier
	TEST_ASSERT(SSdynamic.set_income_setting("midround_rate", 0), "Could not pause income in the lobby")

	SSdynamic.dynamic_config = list("Low-Medium Chaos" = list(
		"population_soft_cap" = 40,
		"population_soft_cap_multiplier" = 0.25,
		"roundstart_share" = 0.8,
		"midround_rate" = 0.02,
	))
	SSdynamic.apply_roundstart_config()
	var/datum/dynamic_tier/tier = SSdynamic.current_tier
	allocated |= tier
	TEST_ASSERT(istype(tier, /datum/dynamic_tier/lowmedium), "Roundstart replaced the selected tier")
	TEST_ASSERT_EQUAL(tier.budget_multiplier, initial(tier.budget_multiplier), "Removed lobby setting survived the refresh")
	TEST_ASSERT_EQUAL(tier.midround_rate, 0.02, "Roundstart missed the updated tier rate")
	TEST_ASSERT_EQUAL(SSdynamic.get_midround_rate(), 0, "Roundstart dropped the admin override")
	var/list/points = SSdynamic.initial_budget(80, tier)
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_ROUNDSTART], 50, "Roundstart used stale population or share settings")
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_LATEJOIN], 12.5, "Latejoin did not receive the refreshed remainder")

/// Admin edits apply to one pool and cannot spend a reservation or a loan from another pool.
/datum/unit_test/dynamic_budget/admin_adjustments/Run()
	setup_borrowing()
	SSdynamic.current_tier.budget_multiplier = 1
	SSdynamic.current_tier.roundstart_share = 0.8
	TEST_ASSERT(SSdynamic.adjust_budget(DYNAMIC_BUDGET_ROUNDSTART, -5, TRUE), "Opening deduction rejected")
	TEST_ASSERT(SSdynamic.adjust_budget(DYNAMIC_BUDGET_LATEJOIN, -20, TRUE), "Latejoin deduction rejected")
	TEST_ASSERT(SSdynamic.adjust_budget(DYNAMIC_BUDGET_MIDROUND, 6.5, TRUE), "Midround seed rejected")
	TEST_ASSERT(!SSdynamic.adjust_budget(DYNAMIC_BUDGET_MIDROUND, -7, TRUE), "Midround opened in debt")
	var/list/points = SSdynamic.initial_budget(50, SSdynamic.current_tier, SSdynamic.opening_adjustments)
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_ROUNDSTART], 35, "Opening deduction changed the split")
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_LATEJOIN], 0, "Opening deduction created debt")
	TEST_ASSERT_EQUAL(points[DYNAMIC_BUDGET_MIDROUND], 6.5, "Midround seed lost at roundstart")
	SSdynamic.budget = points
	SSdynamic.finish_roundstart()
	TEST_ASSERT(!SSdynamic.adjust_budget(DYNAMIC_BUDGET_ROUNDSTART, 1, FALSE), "Closed pool accepted points")
	TEST_ASSERT(!SSdynamic.adjust_budget(DYNAMIC_BUDGET_LATEJOIN, 1, TRUE), "Stale lobby action edited live points")
	TEST_ASSERT(!SSdynamic.adjust_budget("unknown", 1, FALSE), "An unknown pool was created")
	TEST_ASSERT(!SSdynamic.adjust_budget(DYNAMIC_BUDGET_MIDROUND, "5", FALSE), "Non-numeric adjustment accepted")
	TEST_ASSERT(!SSdynamic.adjust_budget(DYNAMIC_BUDGET_MIDROUND, -7, FALSE), "Deduction borrowed latejoin funds")
	var/datum/dynamic_ruleset/midround/from_living/traitor/role = allocate(__IMPLIED_TYPE__)
	role.min_pop = 0
	role.cost = 10
	var/datum/dynamic_purchase/purchase = preparing_purchase(role, DYNAMIC_BUDGET_MIDROUND)
	TEST_ASSERT(SSdynamic.reserve_purchase(purchase, 1), "Unable to reserve split purchase")
	TEST_ASSERT(!SSdynamic.adjust_budget(DYNAMIC_BUDGET_LATEJOIN, -32, FALSE), "Deduction spent reserved funds")
	TEST_ASSERT(SSdynamic.adjust_budget(DYNAMIC_BUDGET_LATEJOIN, -1.5, FALSE), "Fractional deduction rejected")
	TEST_ASSERT(SSdynamic.adjust_budget(DYNAMIC_BUDGET_MIDROUND, 2, FALSE), "Live addition rejected")
	SSdynamic.finish_purchase(purchase, 0)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 33.5, "Refund lost the latejoin adjustment")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 8.5, "Refund lost the midround adjustment")

/// Rate edits credit elapsed time under the previous settings, even when the new rate is zero.
/datum/unit_test/dynamic_budget/admin_income/Run()
	setup_budget()
	var/mob/living/carbon/human/crew = allocate(/mob/living/carbon/human/consistent)
	crew.mind_initialize()
	crew.mind.set_assigned_role(SSjob.get_job_type(/datum/job/doctor))
	original_players = GLOB.player_list
	GLOB.player_list = list(crew)
	SSdynamic.current_tier.midround_rate = 0.2
	SSdynamic.min_security_multiplier = 1
	SSdynamic.target_antag_ratio = 0.1
	SSdynamic.max_antag_loss_bonus = 1
	SSdynamic.last_income = world.time - 2 MINUTES
	TEST_ASSERT(!SSdynamic.set_income_setting("target_antag_ratio", 1.1), "Invalid ratio accepted")
	TEST_ASSERT(!SSdynamic.set_income_setting("midround_rate", -1), "Negative income accepted")
	TEST_ASSERT(!SSdynamic.set_income_setting("roundstart_share", 1), "Unrelated setting was editable")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 0, "Rejected edits paid income")
	TEST_ASSERT(SSdynamic.set_income_setting("target_antag_ratio", 0), "Could not disable the deficit bonus")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 1, "Target change repriced elapsed time")
	TEST_ASSERT_NULL(SSdynamic.last_tick_income, "An admin edit counted as a Dynamic tick")
	COOLDOWN_START(SSdynamic, midround_cooldown, 1 MINUTES)
	SSdynamic.last_income = world.time - 5 MINUTES
	SSdynamic.fire(FALSE)
	TEST_ASSERT_EQUAL(SSdynamic.last_tick_income, 1.25, "The panel should report the entire five-minute payment")
	SSdynamic.last_income = world.time - 1 MINUTES
	TEST_ASSERT(SSdynamic.set_income_setting("midround_rate", 0), "Could not pause income")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 2.5, "Rate change lost earned income")
	TEST_ASSERT_EQUAL(SSdynamic.last_tick_income, 1.25, "A rate change overwrote the last tick's payment")
	TEST_ASSERT_EQUAL(SSdynamic.last_income, world.time, "Income clock was not advanced")
	TEST_ASSERT_EQUAL(SSdynamic.midround_income(40, SSdynamic.current_tier, 0), 0, "Income continued at a zero rate")

/// A stale cancellation must never discard a newer savings target or its funding.
/datum/unit_test/dynamic_budget/admin_cancel_saving/Run()
	setup_budget()
	var/datum/dynamic_ruleset/midround/test_saving/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/plan = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_MIDROUND)
	SSdynamic.planned_midround = plan
	SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND] = 5
	var/plan_ref = REF(plan)
	TEST_ASSERT(!SSdynamic.cancel_saving(REF(role)), "A stale request cancelled a different plan")
	TEST_ASSERT_EQUAL(SSdynamic.planned_midround, plan, "A stale request displaced the plan")
	TEST_ASSERT(SSdynamic.cancel_saving(plan_ref), "Could not cancel the displayed plan")
	TEST_ASSERT_NULL(SSdynamic.planned_midround, "Cancelled plan still blocks selection")
	TEST_ASSERT(QDELETED(plan), "Cancelled purchase was not released")
	TEST_ASSERT(!SSdynamic.cancel_saving(plan_ref), "Plan was cancelled twice")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 5, "Cancelling a plan changed the balance")

/// Only unreserved points roll over. A later cancellation credits latejoin exactly once.
/datum/unit_test/dynamic_budget/rollover/Run()
	setup_budget()
	SSdynamic.current_tier.budget_multiplier = 1
	SSdynamic.current_tier.roundstart_share = 0.8
	SSdynamic.budget = SSdynamic.initial_budget(30, SSdynamic.current_tier)
	var/datum/dynamic_ruleset/roundstart/traitor/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/delivered = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	var/datum/dynamic_purchase/pending = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	TEST_ASSERT(SSdynamic.reserve_purchase(delivered, 1), "First purchase failed")
	TEST_ASSERT(SSdynamic.reserve_purchase(pending, 1), "Second purchase failed")
	SSdynamic.finish_purchase(delivered, delivered.price(1))
	SSdynamic.finish_roundstart()
	TEST_ASSERT_EQUAL(SSdynamic.spent[DYNAMIC_BUDGET_ROUNDSTART], 10, "Delivered role was not settled once")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], 0, "Roundstart stayed funded")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 10, "Rollover included a pending reservation or lost the remainder")
	SSdynamic.finish_purchase(pending, 0)
	SSdynamic.finish_purchase(pending, 0)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 20, "Late refund was lost or duplicated")
	TEST_ASSERT_EQUAL(SSdynamic.reserved_points(DYNAMIC_BUDGET_ROUNDSTART), 0, "Cancelled purchase stayed reserved")

/// Token buyers take priority over paid plans and cannot reclaim forced candidates.
/datum/unit_test/dynamic_budget/token_priority
	var/list/original_requests
	var/list/players = list()

/datum/unit_test/dynamic_budget/token_priority/Destroy()
	if(original_requests)
		SScentral.antag_token_requests = original_requests
		original_requests = null
	for(var/mob/dead/new_player/player as anything in players)
		player.mock_client = null
	players = null
	return ..()

/datum/unit_test/dynamic_budget/token_priority/Run()
	setup_budget()
	original_requests = SScentral.antag_token_requests
	SScentral.antag_token_requests = list()
	for(var/index in 1 to 3)
		var/mob/dead/new_player/player = allocate(/mob/dead/new_player)
		player.mock_client = allocate(/datum/client_interface)
		player.mind = allocate(/datum/mind)
		players += player
	var/mob/dead/new_player/first = players[1]
	var/mob/dead/new_player/second = players[2]
	SScentral.antag_token_requests[first.mock_client.ckey] = "changeling"
	SScentral.antag_token_requests[second.mock_client.ckey] = "changeling"
	var/list/requests = SSdynamic.get_token_requests(players)
	var/datum/dynamic_ruleset/roundstart/traitor/ordinary = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/roundstart/changeling/requested = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/roundstart/mass/mass = allocate(__IMPLIED_TYPE__)
	var/list/options = list(ordinary, requested, mass)
	requests[mass.type] = list(first)
	SSdynamic.budget = list(DYNAMIC_BUDGET_ROUNDSTART = 15, DYNAMIC_BUDGET_LATEJOIN = 100)
	var/list/priority = SSdynamic.get_token_priorities(options, requests, players)
	TEST_ASSERT_EQUAL(length(priority), 1, "Two requests for one role created multiple priority choices")
	TEST_ASSERT(requested in priority, "Ordinary role displaced the requested role")
	var/list/buyers = priority[requested]
	TEST_ASSERT(length(buyers) == 2 && (first in buyers) && (second in buyers), "Buyer tie excluded a requester or admitted an ordinary player")
	var/list/remaining = players - first
	priority = SSdynamic.get_token_priorities(list(requested), requests, remaining)
	buyers = priority[requested]
	TEST_ASSERT(length(buyers) == 1 && buyers[1] == second, "A matching Plan could reuse an already selected buyer")
	var/datum/dynamic_purchase/plan = allocate(/datum/dynamic_purchase, requested, DYNAMIC_BUDGET_ROUNDSTART)
	SSdynamic.queued_purchases += plan
	priority = SSdynamic.get_token_priorities(options, requests, players)
	TEST_ASSERT(requested in priority, "A queued paid plan blocked the token draw")
	var/datum/dynamic_purchase/token = preparing_purchase(requested, DYNAMIC_BUDGET_ROUNDSTART)
	token.token_buyer = first.mock_client.ckey
	token.selected_minds += first.mind
	TEST_ASSERT(SSdynamic.reserve_purchase(token, 1), "A pending plan displaced a funded token")
	TEST_ASSERT(!length(SSdynamic.get_token_priorities(options, requests, players)), "Another token borrowed from latejoin after roundstart ran out")
	SSdynamic.finish_purchase(token, 0)
	var/datum/dynamic_purchase/forced = allocate(/datum/dynamic_purchase, requested, DYNAMIC_BUDGET_ROUNDSTART, TRUE)
	forced.state = PURCHASE_PREPARING
	forced.selected_minds += first.mind
	TEST_ASSERT(SSdynamic.reserve_purchase(forced, 1), "Forced selection failed")
	priority = SSdynamic.get_token_priorities(options, requests, players)
	buyers = priority[requested]
	TEST_ASSERT(length(buyers) == 1 && buyers[1] == second, "Token selection reused a forced candidate")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], requested.cost, "Forced selection consumed the token budget")
	SSdynamic.finish_purchase(forced, 0)
	SSdynamic.roundstart_crew = 1
	TEST_ASSERT(!length(SSdynamic.get_token_priorities(options, requests, players)), "Token bypassed the minimum population")
	SSdynamic.roundstart_crew = 30
	SSdynamic.admin_disabled_rulesets += requested.type
	TEST_ASSERT(!length(SSdynamic.get_token_priorities(options, requests, players)), "Token bypassed a disabled role")
	SSdynamic.admin_disabled_rulesets.Cut()
	SSdynamic.antag_tokens_enabled = FALSE
	TEST_ASSERT(!length(SSdynamic.get_token_priorities(options, requests, players)), "Cached requests survived the admin toggle")

/// Buying one minor role leaves its type available but never grants a free second candidate.
/datum/unit_test/dynamic_budget/repeat_purchase/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/traitor/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/first = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	var/datum/dynamic_purchase/next_slot = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	SSdynamic.budget = list(DYNAMIC_BUDGET_ROUNDSTART = 19, DYNAMIC_BUDGET_LATEJOIN = 1)
	TEST_ASSERT_EQUAL(first.strategy.get_maximum(role, 100, 100), 1, "Individual purchase admitted multiple candidates")
	TEST_ASSERT(SSdynamic.reserve_purchase(first, 1), "First minor purchase failed")
	TEST_ASSERT(SSdynamic.get_ruleset_weight(role, 30, SSdynamic.current_tier.tier), "A minor role became unique after one purchase")
	TEST_ASSERT(!SSdynamic.reserve_purchase(next_slot, 1), "Roundstart borrowed a point from latejoin")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 1, "Rejected purchase touched latejoin funds")
	first.cancel("Release individual role.")

/// Losing the lobby mind after reservation must release both job maps even after roster filtering.
/datum/unit_test/dynamic_budget/disconnected_candidate/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/space_ninja/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/purchase = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	var/datum/mind/person = allocate(/datum/mind)
	SSjob.prevented_occupations[person] = list(JOB_MEDICAL_DOCTOR)
	SSjob.forced_occupations[person] = /datum/job/doctor
	purchase.selected_minds += person
	role.reserve_member(purchase, person)
	purchase.minimum = 1
	purchase.state = PURCHASE_PREPARED
	TEST_ASSERT_EQUAL(SSjob.forced_occupations[person], /datum/job/space_ninja, "Ninja job was not reserved")
	TEST_ASSERT(JOB_AI in SSjob.prevented_occupations[person], "Ninja job restrictions were not applied")

	qdel(person)
	TEST_ASSERT(!purchase.execute(), "A deleted candidate passed final validation")
	TEST_ASSERT_EQUAL(purchase.state, PURCHASE_CANCELLED, "The empty roster was not cancelled")
	TEST_ASSERT(!length(SSjob.forced_occupations), "A deleted mind retained a forced job")
	TEST_ASSERT(!length(SSjob.prevented_occupations), "A deleted mind retained job restrictions")

/// Hunters still share their targets, so an ordinary draw must never start a second pursuit.
/datum/unit_test/dynamic_budget/single_pursuit/Run()
	setup_budget()
	var/datum/dynamic_ruleset/midround/from_ghosts/fugitives/role = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(!role.repeatable, "Fugitives can repeat despite global hunter scoring")
	var/datum/dynamic_purchase/purchase = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_MIDROUND)
	purchase.state = PURCHASE_COMPLETED
	SSdynamic.completed_purchases += purchase
	TEST_ASSERT_EQUAL(SSdynamic.get_ruleset_weight(role, 100, DYNAMIC_TIER_HIGH), 0, "Another fugitive team entered the draw")

/// A mass draw resolves to one eligible definition and charges only for delivered members.
/datum/unit_test/dynamic_budget/mass_purchase/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/traitor/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/roundstart/blood_worm/worm = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/roundstart/mass/source = allocate(__IMPLIED_TYPE__)
	var/tier = SSdynamic.current_tier.tier
	var/list/options = list(role, worm, source)
	var/list/targets = list()
	var/list/weights = SSdynamic.get_roundstart_weights(options, 30, tier, 19, targets)
	TEST_ASSERT_EQUAL(SSdynamic.get_ruleset_weight(role, 30, DYNAMIC_TIER_GREEN, 100), 0, "Greenshift admitted a paid role")
	TEST_ASSERT_EQUAL(SSdynamic.get_ruleset_weight(role, 30, tier, role.cost - 1), 0, "An unaffordable role entered the draw")
	TEST_ASSERT((role in weights) && !(source in weights), "Mass requires funding for at least two members")
	SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART] = 35
	weights = SSdynamic.get_roundstart_weights(options, 30, tier, 35, targets)
	TEST_ASSERT((source in weights) && length(targets[source]) == 1, "Mass draw should have one eligible target")
	TEST_ASSERT_EQUAL(source.resolve_ruleset(targets[source]), role, "Blood Worms entered the mass draw")
	var/datum/dynamic_purchase/purchase = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART, source)
	TEST_ASSERT_EQUAL(purchase.selected_ruleset, source, "The purchase lost the mass source")
	TEST_ASSERT_EQUAL(purchase.resolved_ruleset, role, "The purchase lost the delivered role")
	TEST_ASSERT(!purchase.strategy.supports_antag_tokens, "Mass selection accepted a token")
	TEST_ASSERT(!purchase.strategy.can_purchase(worm, DYNAMIC_BUDGET_ROUNDSTART), "Blood Worms allowed mass purchases")
	TEST_ASSERT_EQUAL(purchase.strategy.get_maximum(role, 30, 35), 3, "Mass purchase failed to round down")
	TEST_ASSERT(SSdynamic.reserve_purchase(purchase, 3), "Funded mass purchase failed")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], 5, "Mass purchase reserved the wrong amount")
	TEST_ASSERT(!SSdynamic.get_ruleset_weight(source, 30, tier), "The same source could be purchased twice")
	SSdynamic.finish_purchase(purchase, purchase.price(2))
	TEST_ASSERT_EQUAL(purchase.charged, 20, "Incorrect charge for two deliveries")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], 15, "Unused mass slot was not refunded")

/// Test purchases on actual minds while keeping the round's antagonist registry intact.
/datum/unit_test/dynamic_budget/living_strength
	/// Original registry restored even when an assertion fails.
	var/list/original_antags

/datum/unit_test/dynamic_budget/living_strength/Destroy()
	if(!isnull(original_antags))
		GLOB.current_living_antags = original_antags
	for(var/mob/body in allocated)
		body.mock_client = null
	return ..()

/**
 * Attach the delivered role without running its gameplay effects or spawning a team.
 *
 * Arguments:
 * * purchase - Purchase whose roster receives this mind.
 * * body_type - Mob type currently controlled by the recipient.
 */
/datum/unit_test/dynamic_budget/living_strength/proc/add_recipient(datum/dynamic_purchase/purchase, body_type)
	var/mob/body = allocate(body_type)
	body.mind_initialize()
	body.mock_client = allocate(/datum/client_interface)
	var/datum/antagonist/role = allocate(purchase.resolved_ruleset.delivery_type)
	role.owner = body.mind
	LAZYADD(body.mind.antag_datums, role)
	purchase.successful_minds += body.mind
	return body

/datum/unit_test/dynamic_budget/living_strength/Run()
	setup_budget()
	original_antags = GLOB.current_living_antags
	GLOB.current_living_antags = list()
	SSdynamic.standard_antag_cost = 10
	var/datum/dynamic_ruleset/midround/from_living/obsesed/obsessed = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/personal = allocate(/datum/dynamic_purchase, obsessed, DYNAMIC_BUDGET_MIDROUND)
	personal.charged = 5
	var/mob/recipient = add_recipient(personal, /mob/living/carbon/human/consistent)
	SSdynamic.completed_purchases += personal
	TEST_ASSERT_EQUAL(SSdynamic.living_antag_points(), 5, "Obsessed was omitted because it skips the global list")
	GLOB.current_living_antags += recipient
	TEST_ASSERT_EQUAL(SSdynamic.living_antag_points(), 5, "A purchased mind also received the standard price")
	GLOB.current_living_antags -= recipient
	qdel(recipient.mind.has_antag_datum(obsessed.delivery_type))
	TEST_ASSERT_EQUAL(SSdynamic.living_antag_points(), 0, "A removed role retained its purchase value")

	var/datum/dynamic_ruleset/midround/from_ghosts/fugitives/fugitives = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/group = allocate(/datum/dynamic_purchase, fugitives, DYNAMIC_BUDGET_MIDROUND)
	group.charged = 20
	var/mob/first = add_recipient(group, /mob/living/carbon/human/consistent)
	var/mob/living/second = add_recipient(group, /mob/living/carbon/human/consistent)
	SSdynamic.completed_purchases += group
	TEST_ASSERT_EQUAL(SSdynamic.living_antag_points(), 20, "Fugitives lost their team price")
	first.mock_client = null
	TEST_ASSERT_EQUAL(SSdynamic.living_antag_points(), 10, "A disconnected member's share was redistributed")
	second.death()
	TEST_ASSERT_EQUAL(SSdynamic.living_antag_points(), 0, "A dead team member retained their share")

	// An eye exercises the overmind's mob type without spawning a hostile Blob core.
	var/datum/dynamic_ruleset/midround/from_living/blob/infection = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/blob = allocate(/datum/dynamic_purchase, infection, DYNAMIC_BUDGET_MIDROUND)
	blob.charged = 40
	var/mob/eye/overmind = add_recipient(blob, /mob/eye)
	SSdynamic.completed_purchases += blob
	TEST_ASSERT_EQUAL(SSdynamic.living_antag_points(), 40, "The overmind lost its infection's purchase value")
	GLOB.current_living_antags += overmind
	SSdynamic.completed_purchases -= blob
	TEST_ASSERT_EQUAL(SSdynamic.living_antag_points(), 10, "An external antagonist did not receive the standard price")

/// Give a newly entered character its own mind, even when the same account played another character.
/datum/unit_test/dynamic_budget/latejoin/proc/enter_character(player_ckey, datum/job/job, datum/client_interface/account)
	var/mob/living/carbon/human/character = allocate(/mob/living/carbon/human/consistent)
	character.mind = allocate(/datum/mind, player_ckey)
	character.mind.set_current(character)
	character.mind.set_assigned_role(job)
	if(account)
		account.mob = character
		character.mock_client = account
		character.key = account.key
	SEND_GLOBAL_SIGNAL(COMSIG_GLOB_CREWMEMBER_JOINED, character, job.title)
	return character

/// Each account funds one entry at a time, independently of a concurrent antagonist roll.
/datum/unit_test/dynamic_budget/latejoin/Run()
	setup_budget()
	SSdynamic.current_tier.population_soft_cap = 3
	SSdynamic.current_tier.population_soft_cap_multiplier = 0.25
	var/datum/dynamic_ruleset/latejoin/traitor/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/active = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_LATEJOIN, TRUE)
	active.state = PURCHASE_PREPARING
	TEST_ASSERT(SSdynamic.reserve_purchase(active, 1), "Could not start concurrent selection")
	var/datum/job/assistant/station_job = SSjob.get_job_type(/datum/job/assistant)
	var/mob/dead/new_player/lobby = allocate(/mob/dead/new_player)
	lobby.key = "dynamicready"
	lobby.mind = allocate(/datum/mind, lobby.key)
	lobby.ready = PLAYER_READY_TO_PLAY
	TEST_ASSERT_EQUAL(SSdynamic.record_roundstart_players(list(lobby)), 1, "A ready player did not fund the opening pools")
	TEST_ASSERT_EQUAL(SSdynamic.budget_contributors["dynamicready"], WEAKREF(lobby.mind), "Opening funding did not record the lobby mind")
	lobby.key = null
	var/mob/living/opening = enter_character("dynamicready", station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 0, "A ready player funded the budget twice")
	TEST_ASSERT_EQUAL(SSdynamic.budget_contributors["dynamicready"], WEAKREF(opening.mind), "Entry did not replace the lobby mind")
	QDEL_NULL(opening.mind)
	opening = enter_character("dynamicready", station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 0, "Retrying a failed spawn created points")

	var/mob/living/arrival = enter_character("dynamicarrival", station_job)
	SSdynamic.on_latejoin(arrival, station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 1.25, "Busy antagonist selection lost a station entry")
	TEST_ASSERT(SSdynamic.has_active_purchase(DYNAMIC_BUDGET_LATEJOIN), "A concurrent join cleared the active selection lock")
	SEND_GLOBAL_SIGNAL(COMSIG_GLOB_CREWMEMBER_JOINED, arrival, station_job.title)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 1.25, "The same character funded latejoin twice")

	var/datum/job/away_mission/away_job = SSjob.get_job_type(/datum/job/away_mission/nt_patrol_medic)
	TEST_ASSERT(away_job, "Missing away mission job")
	var/mob/living/away = enter_character("dynamicaway", away_job)
	SSdynamic.on_character_departed(SSdcs, away.mind)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 1.25, "Away personnel changed station funding")
	enter_character("dynamicaway", station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 2.5, "An earlier away mission prevented a station contribution")

	var/mob/living/replacement = enter_character("dynamicarrival", station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 2.5, "Replacing a funded mind created a second contribution")
	TEST_ASSERT_EQUAL(SSdynamic.budget_contributors["dynamicarrival"], WEAKREF(replacement.mind), "The replacement mind did not take over the contribution")
	SSdynamic.on_character_departed(SSdcs, arrival.mind)
	TEST_ASSERT_EQUAL(length(SSdynamic.budget_contributors), 3, "A stale departure removed the replacement's contribution")
	enter_character("dynamicovercap", station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 2.8125, "The fourth account missed the reduced contribution")
	SEND_GLOBAL_SIGNAL(COMSIG_GLOB_MIND_DNR, opening.mind)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 2.5, "Departure did not reverse the marginal contribution")
	SSdynamic.on_character_departed(SSdcs, opening.mind)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 2.5, "A second departure charged the same character twice")
	enter_character("dynamicready", station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 2.8125, "An account could not contribute again after DNR")
	SSdynamic.budget_disabled = TRUE
	enter_character("dynamicdisabled", station_job)
	SSdynamic.on_character_departed(SSdcs, replacement.mind)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 2.8125, "A disabled budget changed on entry or departure")

/// Direct control changes the mind's key without transferring either account's contribution.
/datum/unit_test/dynamic_budget/latejoin/control_transfer/Run()
	setup_budget()
	var/datum/job/station_job = SSjob.get_job_type(/datum/job/assistant)
	var/mob/living/transferred = enter_character("dynamicoriginal", station_job)
	var/mob/living/other = enter_character("dynamiccontroller", station_job)
	transferred.mind.key = other.mind.key
	SEND_GLOBAL_SIGNAL(COMSIG_GLOB_MIND_ENTERED_CRYO, transferred.mind)
	TEST_ASSERT_NULL(SSdynamic.budget_contributors["dynamicoriginal"], "Cryo left the original account funded")
	TEST_ASSERT_EQUAL(SSdynamic.budget_contributors["dynamiccontroller"], WEAKREF(other.mind), "Cryo removed the controller's own contribution")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 1.25, "Cryo did not reverse exactly one contribution")
	SEND_GLOBAL_SIGNAL(COMSIG_GLOB_MIND_DNR, transferred.mind)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 1.25, "A repeated departure charged the controller")
	enter_character("dynamicoriginal", station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 2.5, "The original account could not contribute again")

/// Departures exhaust latejoin first, leave reservations intact and allow a negative midround balance.
/datum/unit_test/dynamic_budget/latejoin/departure/Run()
	setup_borrowing()
	SSdynamic.last_income = world.time
	var/datum/job/assistant/station_job = SSjob.get_job_type(/datum/job/assistant)
	var/mob/living/first = enter_character("dynamicreturn", station_job)
	SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN] = 0.5
	SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND] = 0.25
	SEND_GLOBAL_SIGNAL(COMSIG_GLOB_MIND_ENTERED_CRYO, first.mind)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 0, "Cryo did not exhaust latejoin first")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], -0.5, "Cryo lost the unfunded remainder")
	SEND_GLOBAL_SIGNAL(COMSIG_GLOB_MIND_DNR, first.mind)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], -0.5, "DNR after cryo charged the same mind twice")
	var/datum/dynamic_ruleset/midround/from_living/traitor/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/forced = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_MIDROUND, TRUE)
	forced.state = PURCHASE_PREPARING
	TEST_ASSERT(SSdynamic.reserve_purchase(forced, 1), "Debt blocked a forced purchase")
	TEST_ASSERT_EQUAL(length(forced.reservations), 0, "A forced purchase borrowed the outstanding debt")
	SSdynamic.finish_purchase(forced, 0)

	var/mob/living/second = enter_character("dynamicreturn", station_job)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 0, "New entry did not repay the shortfall")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 0.75, "New entry created points while in debt")
	SSdynamic.on_character_departed(SSdcs, first.mind)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 0.75, "An old character removed its replacement's contribution")

	SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN] = role.cost
	role.min_pop = 0
	var/datum/dynamic_purchase/held = preparing_purchase(role, DYNAMIC_BUDGET_MIDROUND)
	TEST_ASSERT(SSdynamic.reserve_purchase(held, 1), "Could not reserve borrowed points")
	SSdynamic.on_character_departed(SSdcs, second.mind)
	TEST_ASSERT_EQUAL(SSdynamic.reserved_points(DYNAMIC_BUDGET_LATEJOIN), role.cost, "Departure took reserved points")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], -1.25, "Departure erased the shortfall")
	TEST_ASSERT(SSdynamic.adjust_budget(DYNAMIC_BUDGET_MIDROUND, 0.25, FALSE), "Could not partially repay a negative balance")
	SSdynamic.finish_purchase(held, 0)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 0, "Refund bypassed the outstanding debt")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], role.cost - 1, "Refund created extra latejoin points")

/// Refunding a fully borrowed purchase leaves other purchases in both pools intact.
/datum/unit_test/dynamic_budget/fully_borrowed/Run()
	setup_borrowing()
	SSdynamic.budget = list(DYNAMIC_BUDGET_MIDROUND = 0, DYNAMIC_BUDGET_LATEJOIN = 30)
	var/datum/dynamic_ruleset/midround/from_living/traitor/role = allocate(__IMPLIED_TYPE__)
	role.min_pop = 0
	var/datum/dynamic_purchase/first = preparing_purchase(role, DYNAMIC_BUDGET_MIDROUND)
	var/datum/dynamic_purchase/second = preparing_purchase(role, DYNAMIC_BUDGET_MIDROUND)
	var/datum/dynamic_ruleset/latejoin/traitor/late_role = allocate(__IMPLIED_TYPE__)
	late_role.min_pop = 0
	var/datum/dynamic_purchase/arrival = preparing_purchase(late_role, DYNAMIC_BUDGET_LATEJOIN)
	TEST_ASSERT(SSdynamic.reserve_purchase(first, 1), "Latejoin could not cover the entire purchase")
	TEST_ASSERT(!SSdynamic.reserve_purchase(first, 1), "The same purchase was reserved twice")
	SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND] += 6.5
	TEST_ASSERT(SSdynamic.reserve_purchase(second, 1), "A pending purchase blocked a separate funded purchase")
	TEST_ASSERT(SSdynamic.reserve_purchase(arrival, 1), "The midround reservations blocked an independent latejoin")
	TEST_ASSERT_EQUAL(SSdynamic.reserved_points(DYNAMIC_BUDGET_LATEJOIN), 23.5, "Incorrect total held in latejoin")
	SSdynamic.finish_purchase(first, 0)
	TEST_ASSERT_EQUAL(SSdynamic.reserved_points(DYNAMIC_BUDGET_LATEJOIN), 13.5, "Refund changed another latejoin reservation")
	TEST_ASSERT_EQUAL(SSdynamic.reserved_points(DYNAMIC_BUDGET_MIDROUND), 6.5, "Refund changed another midround reservation")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 16.5, "Refund returned the wrong amount to latejoin")
	SSdynamic.finish_purchase(arrival, arrival.price(1))
	SSdynamic.finish_purchase(second, second.price(1))
	TEST_ASSERT_EQUAL(SSdynamic.spent[DYNAMIC_BUDGET_LATEJOIN], 13.5, "Incorrect latejoin spend")
	TEST_ASSERT_EQUAL(SSdynamic.spent[DYNAMIC_BUDGET_MIDROUND], 6.5, "Incorrect midround spend")
	TEST_ASSERT_EQUAL(length(SSdynamic.active_purchases), 0, "Settled purchases retained reservations")

/// Group price is fixed. A partial delivery that cannot be rolled back still costs the full price.
/datum/unit_test/dynamic_budget/group_purchase/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/nukies/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/purchase = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	purchase.minimum = purchase.strategy.get_minimum(role, 30)
	TEST_ASSERT(purchase.minimum > 1, "Nuclear Operatives should require a team")
	TEST_ASSERT(!purchase.strategy.supports_antag_tokens, "A token could buy a team")
	SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART] = role.cost
	TEST_ASSERT(SSdynamic.reserve_purchase(purchase, purchase.minimum), "A team could not be purchased at its fixed price")
	TEST_ASSERT_EQUAL(purchase.strategy.resolve_execution(purchase, FALSE), DYNAMIC_REFUND, "Empty team was charged")
	purchase.cancel("No team members delivered.")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], role.cost, "Empty team retained its reservation")

	var/datum/dynamic_purchase/partial = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	partial.minimum = purchase.minimum
	TEST_ASSERT(SSdynamic.reserve_purchase(partial, partial.minimum), "Refund did not fund the next team")
	partial.successful_minds += allocate(/datum/mind)
	TEST_ASSERT_EQUAL(partial.strategy.resolve_execution(partial, TRUE), DYNAMIC_COMMIT_DEGRADED, "An irreversible partial team was refunded")
	TEST_ASSERT_EQUAL(partial.price(1), role.cost, "Partial delivery discounted the team")
	while(length(partial.successful_minds) < partial.minimum)
		partial.successful_minds += allocate(/datum/mind)
	TEST_ASSERT_EQUAL(partial.strategy.resolve_execution(partial, TRUE), DYNAMIC_COMMIT, "A full team failed to commit")
	SSdynamic.finish_purchase(partial, partial.price(partial.minimum))
	TEST_ASSERT_EQUAL(partial.charged, role.cost, "A team was charged per member")

/// Pirates and Clown Operatives require an explicit Force request, even with a funded budget.
/datum/unit_test/dynamic_budget/force_only/Run()
	setup_borrowing()
	var/list/roles = list(
		/datum/dynamic_ruleset/midround/pirates = DYNAMIC_BUDGET_MIDROUND,
		/datum/dynamic_ruleset/midround/pirates/heavy = DYNAMIC_BUDGET_MIDROUND,
		/datum/dynamic_ruleset/roundstart/nukies/clown = DYNAMIC_BUDGET_ROUNDSTART,
		/datum/dynamic_ruleset/midround/from_ghosts/nukies/clown = DYNAMIC_BUDGET_MIDROUND,
	)
	for(var/role_type in roles)
		var/datum/dynamic_ruleset/role = allocate(role_type)
		var/pool = roles[role_type]
		SSdynamic.budget[pool] = 100
		TEST_ASSERT_EQUAL(role.cost, 0, "[role_type] must be Force-only in the admin panel")
		var/datum/dynamic_purchase/plan = preparing_purchase(role, pool)
		TEST_ASSERT(!SSdynamic.purchase_eligible(plan), "[role_type] accepted a planned purchase")
		var/datum/dynamic_purchase/forced = allocate(/datum/dynamic_purchase, role, pool, TRUE)
		TEST_ASSERT(SSdynamic.purchase_eligible(forced), "[role_type] rejected an explicit Force request")

/// Event configuration is local to each attempt, even when both use the same definition.
/datum/unit_test/dynamic_budget/event_context/Run()
	setup_budget()
	var/datum/dynamic_ruleset/midround/pirates/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/first = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_MIDROUND)
	var/datum/dynamic_purchase/second = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_MIDROUND)
	TEST_ASSERT(first.context && second.context && first.context != second.context, "Pirate attempts shared mutable configuration")
	var/datum/dynamic_context/pirates/first_context = first.context
	var/datum/dynamic_context/pirates/second_context = second.context
	first_context.pirate_pool = list("test gang")
	TEST_ASSERT(!length(second_context.pirate_pool), "The second event inherited the first gang selection")
	TEST_ASSERT_EQUAL(first.strategy.get_minimum(role, 30), 0, "An event required a candidate roster")
	TEST_ASSERT_EQUAL(first.strategy.resolve_execution(first, FALSE), DYNAMIC_REFUND, "An event that failed to start was charged")
	TEST_ASSERT_EQUAL(second.strategy.resolve_execution(second, TRUE), DYNAMIC_COMMIT, "A successful event required an antagonist delivery")

/// Differentiate the total active population from the number still alive.
/datum/unit_test/dynamic_budget/death_penalty/Run()
	setup_budget()
	SSdynamic.death_penalty = 200
	var/list/participants = list()
	TEST_ASSERT_EQUAL(SSdynamic.calculate_attempt_chance(participants), 0, "Empty rounds should not attempt purchases")
	for(var/index in 1 to 2)
		participants += allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT_EQUAL(SSdynamic.calculate_attempt_chance(participants), 100, "A living crew was penalized")
	participants += allocate(/mob/dead/observer)
	participants += allocate(/mob/dead/observer)
	TEST_ASSERT_EQUAL(SSdynamic.calculate_attempt_chance(participants), 0, "Dead participants were counted twice")
	TEST_ASSERT_EQUAL(SSdynamic.calculate_attempt_chance(participants, 20, 0.5), 10, "Latejoin modifiers were applied out of order")

/// Income is credited only on scheduled ticks, including when the request arrives between ticks.
/datum/unit_test/dynamic_budget/saving_cadence/Run()
	setup_budget()
	SSdynamic.wait = 5 MINUTES
	SSdynamic.next_fire = 0
	SSdynamic.last_income = world.time
	SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND] = 10
	SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN] = 4
	TEST_ASSERT_EQUAL(SSdynamic.projected_midround_budget(1, world.time + 4 MINUTES), 14, "Counted income before the first tick")
	TEST_ASSERT_EQUAL(SSdynamic.projected_midround_budget(1, world.time + 7 MINUTES), 19, "Counted an unreachable partial tick")
	TEST_ASSERT_EQUAL(SSdynamic.projected_midround_budget(1, world.time + 10 MINUTES), 24, "Lost a tick exactly on the deadline")
	SSdynamic.last_income = world.time - 3 MINUTES
	SSdynamic.next_fire = world.time + 2 MINUTES
	TEST_ASSERT_EQUAL(SSdynamic.projected_midround_budget(1, world.time + 7 MINUTES), 24, "An admin plan lost pending income")
	SSdynamic.next_fire += 1 SECONDS
	TEST_ASSERT(SSdynamic.projected_midround_budget(1, world.time + 7 MINUTES) < 20, "A delayed tick was counted past the deadline")

/// An event with no map or recruitment requirements. Only the test's local definition has a price.
/datum/dynamic_ruleset/midround/test_saving
	midround_type = LIGHT_MIDROUND
	purchase_strategy = /datum/dynamic_purchase_strategy/event

/datum/dynamic_ruleset/midround/test_saving/execute(datum/dynamic_purchase/purchase)
	return TRUE

/// Simulate waking past the deadline with a click already accepted by Topic.
/datum/unit_test/dynamic_budget/final_veto/Run()
	setup_budget()
	SSdynamic.admin_veto_window = 0
	var/datum/dynamic_ruleset/midround/from_living/traitor/first = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/midround/from_living/obsesed/other = allocate(__IMPLIED_TYPE__)
	var/list/weights = list()
	weights[first] = 1
	weights[other] = 1
	var/datum/dynamic_purchase/vetoed = allocate(/datum/dynamic_purchase, first, DYNAMIC_BUDGET_MIDROUND)
	SSdynamic.midround_admin_cancel = TRUE
	SSdynamic.midround_admin_reroll = TRUE
	var/datum/dynamic_purchase/result = SSdynamic.review_midround_purchase(vetoed, weights)
	TEST_ASSERT_NULL(result, "An accepted veto lost priority on the last tick")
	TEST_ASSERT_EQUAL(vetoed.state, PURCHASE_CANCELLED, "Veto left the purchase pending")
	TEST_ASSERT_NULL(SSdynamic.awaiting_veto, "Veto left the draw locked")
	TEST_ASSERT(!SSdynamic.midround_admin_cancel && !SSdynamic.midround_admin_reroll, "A decision leaked into the next review")

	SSdynamic.midround_admin_reroll = TRUE
	var/datum/dynamic_purchase/rerolled = allocate(/datum/dynamic_purchase, first, DYNAMIC_BUDGET_MIDROUND)
	var/datum/dynamic_purchase/replacement = SSdynamic.review_midround_purchase(rerolled, weights)
	TEST_ASSERT_NOTNULL(replacement, "An accepted reroll cancelled the whole draw")
	allocated |= replacement
	TEST_ASSERT_EQUAL(rerolled.state, PURCHASE_CANCELLED, "A reroll left the original purchase pending")
	TEST_ASSERT_EQUAL(replacement.resolved_ruleset, other, "An accepted reroll did not change the selection")
	TEST_ASSERT_NULL(SSdynamic.awaiting_veto, "Reroll left the draw locked")
	TEST_ASSERT(!COOLDOWN_STARTED(SSdynamic, midround_admin_cancel_period), "The review window remained open")

/// A projected light purchase must keep its category when heavy events open and settle only when funded.
/datum/unit_test/dynamic_budget/saved_light/Run()
	setup_borrowing()
	SSdynamic.wait = 5 MINUTES
	SSdynamic.next_fire = 0
	var/mob/living/carbon/human/crew = allocate(/mob/living/carbon/human/consistent)
	crew.mind_initialize()
	crew.mind.set_assigned_role(SSjob.get_job_type(/datum/job/doctor))
	original_players = GLOB.player_list
	GLOB.player_list = list(crew)
	var/datum/dynamic_ruleset/midround/test_saving/role = allocate(__IMPLIED_TYPE__)
	role.cost = 10
	role.weight = 1
	SSdynamic.rulesets = SSdynamic.rulesets.Copy()
	SSdynamic.rulesets[role.type] = role
	SSdynamic.admin_disabled_rulesets = subtypesof(/datum/dynamic_ruleset/midround) - role.type
	SSdynamic.admin_veto_window = 0
	SSdynamic.admin_forcing_next_light = TRUE
	SSdynamic.last_income = world.time
	SSdynamic.current_tier.midround_rate = 0.2
	SSdynamic.min_security_multiplier = 1
	SSdynamic.max_antag_loss_bonus = 0
	SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND] = 5
	COOLDOWN_RESET(SSdynamic, light_ruleset_start)
	COOLDOWN_START(SSdynamic, heavy_ruleset_start, 1 MINUTES)

	SSdynamic.max_saving_minutes = 0
	SSdynamic.fire(FALSE)
	TEST_ASSERT_NULL(SSdynamic.planned_midround, "A zero saving window allowed an unfunded draw")
	// At 0.25 points per minute, the 10.5-point role needs 22 minutes and cannot fire until minute 25.
	role.cost = 10.5
	SSdynamic.max_saving_minutes = 23
	SSdynamic.fire(FALSE)
	TEST_ASSERT_NULL(SSdynamic.planned_midround, "The light draw saved for a role affordable only between ticks")
	role.cost = 10
	SSdynamic.max_saving_minutes = 30
	SSdynamic.fire(FALSE)
	var/datum/dynamic_purchase/plan = SSdynamic.planned_midround
	TEST_ASSERT_NOTNULL(plan, "The light draw ignored projected income")
	allocated |= plan
	TEST_ASSERT_EQUAL(plan.resolved_ruleset, role, "The wrong light ruleset was saved")
	TEST_ASSERT_EQUAL(plan.saving_deadline, world.time + 30 MINUTES, "Incorrect saving deadline")
	TEST_ASSERT_EQUAL(length(SSdynamic.active_purchases), 0, "Saving reserved a purchase prematurely")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND], 5, "Saving spent available points")

	plan.saving_deadline = world.time - 1
	SSdynamic.fire(FALSE)
	TEST_ASSERT_NULL(SSdynamic.planned_midround, "An expired light plan immediately restarted its saving window")
	SSdynamic.fire(FALSE)
	plan = SSdynamic.planned_midround
	TEST_ASSERT_NOTNULL(plan, "Saving did not resume on the next tick")
	allocated |= plan

	COOLDOWN_RESET(SSdynamic, heavy_ruleset_start)
	SSdynamic.admin_forcing_next_heavy = TRUE
	SSdynamic.fire(FALSE)
	TEST_ASSERT_EQUAL(SSdynamic.planned_midround, plan, "Heavy selection displaced an unfunded light plan")
	SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN] = 5
	SSdynamic.fire(FALSE)
	TEST_ASSERT_NULL(SSdynamic.planned_midround, "A funded light plan did not resume")
	TEST_ASSERT_EQUAL(plan.state, PURCHASE_COMPLETED, "The original light purchase was not delivered")
	TEST_ASSERT(SSdynamic.admin_forcing_next_heavy && !SSdynamic.admin_forcing_next_light, "Saved light event used the heavy roll")
	TEST_ASSERT_EQUAL(SSdynamic.spent[DYNAMIC_BUDGET_MIDROUND], 5, "Light plan lost its midround contribution")
	TEST_ASSERT_EQUAL(SSdynamic.spent[DYNAMIC_BUDGET_LATEJOIN], 5, "Light plan failed to borrow its shortfall")

/// Isolate the active population during a deterministic zero-chance scheduling tick.
/datum/unit_test/dynamic_budget/saved_heavy/Run()
	setup_budget()
	var/datum/dynamic_ruleset/midround/from_living/blob/role = allocate(__IMPLIED_TYPE__)
	role.min_pop = 0
	role.weight = 1
	var/datum/dynamic_purchase/plan = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_MIDROUND)
	var/deadline = world.time + 5 MINUTES
	plan.saving_deadline = deadline
	SSdynamic.planned_midround = plan
	SSdynamic.budget[DYNAMIC_BUDGET_MIDROUND] = role.cost - 5
	SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN] = 5
	var/datum/dynamic_panel/panel = allocate(/datum/dynamic_panel)
	var/list/data = panel.ui_data()
	var/list/account = data["budgets"][DYNAMIC_BUDGET_MIDROUND]
	TEST_ASSERT_EQUAL(account["reserved"], 0, "Unreserved savings appeared as a purchase")
	TEST_ASSERT_EQUAL(account["available"], role.cost - 5, "Savings hid available funds")
	TEST_ASSERT_EQUAL(data["saving_for"]["available"], role.cost, "Forecast excluded available latejoin points")

	original_players = GLOB.player_list
	GLOB.player_list = list()
	SSdynamic.last_income = world.time
	COOLDOWN_RESET(SSdynamic, heavy_ruleset_start)
	COOLDOWN_START(SSdynamic, light_ruleset_start, 1 MINUTES)
	TEST_ASSERT(!SSdynamic.try_spawn_midround(HEAVY_MIDROUND), "A funded plan ignored a zero attempt chance")
	TEST_ASSERT_EQUAL(SSdynamic.planned_midround, plan, "Failed probability roll consumed the plan")
	TEST_ASSERT_EQUAL(plan.saving_deadline, deadline, "Failed roll renewed the saving window")
	plan.saving_deadline = world.time - 1
	SSdynamic.fire(FALSE)
	GLOB.player_list = original_players
	original_players = null
	TEST_ASSERT_NULL(SSdynamic.planned_midround, "An expired plan survived the scheduling tick")
	TEST_ASSERT_EQUAL(SSdynamic.available_points(DYNAMIC_BUDGET_MIDROUND), role.cost, "A skipped event consumed funds")

/// Pay the reserved unit price even if a shared definition changes during preparation.
/datum/unit_test/dynamic_budget/price_snapshot/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/traitor/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/roundstart/mass/source = allocate(__IMPLIED_TYPE__)
	SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART] = 30
	var/datum/dynamic_purchase/purchase = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART, source)
	TEST_ASSERT(SSdynamic.reserve_purchase(purchase, 3), "Could not reserve three roles")
	role.cost = 15
	TEST_ASSERT_EQUAL(purchase.price(2), 20, "Price increase affected a pending purchase")
	role.cost = 5
	SSdynamic.finish_purchase(purchase, purchase.price(2))
	TEST_ASSERT_EQUAL(purchase.charged, 20, "Price decrease affected settlement")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], 10, "Refund used the edited price")
	var/datum/dynamic_purchase/next_purchase = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	TEST_ASSERT_EQUAL(next_purchase.price(1), 5, "A new purchase inherited the previous quote")

/// Count the one-time latejoin draw separately from deterministic member validation.
/datum/dynamic_ruleset/latejoin/test_arrival
	/// Number of weighted selection attempts made for this arrival.
	var/rolls = 0

/datum/dynamic_ruleset/latejoin/test_arrival/passes_candidate_roll(mob/candidate)
	rolls++
	return TRUE

/datum/dynamic_ruleset/latejoin/test_arrival/count_player_antag_episodes(ckey)
	return 0

/datum/dynamic_ruleset/latejoin/test_arrival/assign_role(datum/mind/candidate)
	// Exercise role delivery without creating an unrelated objective that owns the test mind.
	var/datum/antagonist/role = new delivery_type()
	role.give_objectives = FALSE
	candidate.add_antag_datum(role)

/// The arriving character can fund the last points of their own queued, paid role.
/datum/unit_test/dynamic_budget/latejoin/entry_purchase
	/// Restore the server's latejoin policy even if the purchase fails.
	var/original_latejoin_enabled
	/// Detach the mock client before the test releases the character.
	var/mob/living/carbon/human/arrival

/datum/unit_test/dynamic_budget/latejoin/entry_purchase/Destroy()
	if(!isnull(original_latejoin_enabled))
		CONFIG_SET(flag/allow_latejoin_antagonists, original_latejoin_enabled)
	if(arrival)
		if(arrival.mock_client)
			arrival.mock_client.mob = null
		arrival.mock_client = null
		arrival.key = null
		// Keep the role attached for mind destruction, then release the body's reference.
		QDEL_NULL(arrival.mind)
		arrival = null
	return ..()

/datum/unit_test/dynamic_budget/latejoin/entry_purchase/Run()
	setup_borrowing()
	original_latejoin_enabled = CONFIG_GET(flag/allow_latejoin_antagonists)
	CONFIG_SET(flag/allow_latejoin_antagonists, TRUE)
	COOLDOWN_RESET(SSdynamic, latejoin_ruleset_start)
	var/datum/dynamic_ruleset/latejoin/test_arrival/role = allocate(__IMPLIED_TYPE__)
	role.delivery_type = /datum/antagonist/imp
	role.pref_flag = ROLE_SYNDICATE_INFILTRATOR
	role.cost = 10
	role.weight = 1
	SSdynamic.rulesets = SSdynamic.rulesets.Copy()
	SSdynamic.rulesets[role.type] = role
	TEST_ASSERT(SSdynamic.queue_ruleset(role.type, forced = FALSE), "Could not queue a paid latejoin role")
	var/datum/dynamic_purchase/plan = SSdynamic.queued_purchases[1]
	allocated += plan
	SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN] = role.cost - SSdynamic.current_tier.contribution_points(1)
	TEST_ASSERT(!SSdynamic.purchase_eligible(plan), "The plan was affordable before the character entered")

	var/datum/client_interface/account = allocate(__IMPLIED_TYPE__)
	var/datum/preferences/preferences = allocate(/datum/preferences, account)
	account.prefs = preferences
	account.ban_cache = list()
	preferences.be_special = list(role.pref_flag)
	preferences.value_cache[/datum/preference/toggle/antag_roll] = TRUE
	var/datum/job/job = SSjob.get_job_type(/datum/job/doctor)
	arrival = enter_character(account.ckey, job, account)
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], role.cost, "The entry signal did not fund the plan before the roll")
	SSdynamic.on_latejoin(arrival, job)
	TEST_ASSERT_EQUAL(plan.state, PURCHASE_COMPLETED, "The arrival could not spend its own contribution")
	TEST_ASSERT_EQUAL(role.rolls, 1, "The arrival did not receive exactly one candidate roll")
	TEST_ASSERT(arrival.mind.has_antag_datum(role.delivery_type), "The queued role was not delivered to the arrival")
	TEST_ASSERT_EQUAL(plan.charged, role.cost, "The queued role did not pay its full price")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_LATEJOIN], 0, "The paid role left unspent or duplicate credit")

/datum/unit_test/dynamic_budget/live_eligibility/Run()
	setup_budget()
	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human/consistent)
	player.mind_initialize()
	player.mind.set_assigned_role(SSjob.get_job_type(/datum/job/doctor))
	var/datum/dynamic_ruleset/latejoin/test_arrival/arrival = allocate(__IMPLIED_TYPE__)
	arrival.delivery_type = /datum/antagonist/traitor
	var/datum/dynamic_purchase/late = allocate(/datum/dynamic_purchase, arrival, DYNAMIC_BUDGET_LATEJOIN)
	var/datum/dynamic_ruleset/midround/from_living/traitor/sleeper = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/mid = allocate(/datum/dynamic_purchase, sleeper, DYNAMIC_BUDGET_MIDROUND)
	TEST_ASSERT(arrival.passes_candidate_roll(player), "Initial arrival roll failed")
	TEST_ASSERT(arrival.is_valid_member(late, player.mind, player), "Eligible arrival was rejected")
	TEST_ASSERT_EQUAL(arrival.rolls, 1, "Execution rolled the latejoin chance twice")
	TEST_ASSERT(sleeper.is_valid_member(mid, player.mind, player), "Eligible crew member was rejected")
	ADD_TRAIT(player, TRAIT_TEMPORARY_BODY, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!sleeper.is_valid_member(mid, player.mind, player), "Temporary body received a midround role")
	REMOVE_TRAIT(player, TRAIT_TEMPORARY_BODY, TRAIT_SOURCE_UNIT_TESTS)
	player.mind.set_assigned_role(SSjob.get_job_type(/datum/job/ai))
	TEST_ASSERT(!arrival.is_valid_member(late, player.mind, player), "Reassigned arrival bypassed the job blacklist")

/// Supply a deterministic operation outcome without creating a bomb or scheduling ship setup.
/datum/team/nuclear/test_result
	/// Outcome returned to the shared nuclear reporting code.
	var/outcome = NUKE_RESULT_NUKE_WIN

/datum/team/nuclear/test_result/New()
	return

/datum/team/nuclear/test_result/get_result()
	return outcome

/// Both purchase paths must retain the team's outcome through the full Dynamic round-end pass.
/datum/unit_test/dynamic_budget/nuclear_results/Run()
	setup_budget()
	var/datum/team/nuclear/test_result/team = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/wizard = preparing_purchase(allocate(/datum/dynamic_ruleset/roundstart/wizard), DYNAMIC_BUDGET_ROUNDSTART)
	wizard.state = PURCHASE_COMPLETED
	var/datum/dynamic_purchase/cult = preparing_purchase(allocate(/datum/dynamic_ruleset/roundstart/blood_cult), DYNAMIC_BUDGET_ROUNDSTART)
	cult.state = PURCHASE_COMPLETED
	cult.team = allocate(/datum/team/cult)
	var/list/roles = list(
		/datum/dynamic_ruleset/roundstart/nukies = DYNAMIC_BUDGET_ROUNDSTART,
		/datum/dynamic_ruleset/roundstart/nukies/clown = DYNAMIC_BUDGET_ROUNDSTART,
		/datum/dynamic_ruleset/midround/from_ghosts/nukies = DYNAMIC_BUDGET_MIDROUND,
		/datum/dynamic_ruleset/midround/from_ghosts/nukies/clown = DYNAMIC_BUDGET_MIDROUND,
	)
	for(var/role_type in roles)
		var/datum/dynamic_ruleset/role = allocate(role_type)
		var/datum/dynamic_purchase/purchase = allocate(/datum/dynamic_purchase, role, roles[role_type])
		purchase.team = team
		purchase.state = PURCHASE_COMPLETED
		SSdynamic.completed_purchases = list(wizard, cult, purchase)
		var/original_mode = SSticker.mode_result
		var/original_news = SSticker.news_report
		team.outcome = NUKE_RESULT_NUKE_WIN
		SSdynamic.set_round_result()
		var/win_result = SSticker.mode_result
		var/win_news = SSticker.news_report
		var/first_purchase = SSdynamic.completed_purchases[1]
		team.outcome = NUKE_RESULT_HIJACK_DISK
		SSdynamic.completed_purchases = list(purchase, cult, wizard)
		SSdynamic.set_round_result()
		var/hijack_result = SSticker.mode_result
		var/hijack_news = SSticker.news_report
		purchase.team = null
		SSdynamic.completed_purchases = list(wizard, purchase, cult)
		SSdynamic.set_round_result()
		var/fallback_news = SSticker.news_report
		SSticker.mode_result = original_mode
		SSticker.news_report = original_news
		TEST_ASSERT_EQUAL(first_purchase, wizard, "Reporting reordered the purchase history")
		TEST_ASSERT_EQUAL(fallback_news, CULT_SUMMON, "A missing nuclear team blocked the cult result or let the defeated Wizard override it")
		TEST_ASSERT_EQUAL(win_result, "win - syndicate nuke", "[role_type] lost its victory result")
		TEST_ASSERT_EQUAL(win_news, STATION_DESTROYED_NUKE, "[role_type] lost its news report")
		TEST_ASSERT_EQUAL(hijack_result, "halfwin - shuttle hijacked with disk", "[role_type] lost its hijack result")
		TEST_ASSERT_EQUAL(hijack_news, SHUTTLE_HIJACK, "[role_type] lost its hijack report")

/// Remove the founders' roles before the fixture deletes their shared team.
/datum/unit_test/dynamic_budget/cult_founders/Destroy()
	for(var/mob/living/carbon/human/founder in allocated)
		founder.mind?.remove_antag_datum(/datum/antagonist/cult)
		founder.mock_client = null
	return ..()

/// Exercise the real founding order, including the leader and the delayed sacrifice target.
/datum/unit_test/dynamic_budget/cult_founders/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/blood_cult/role = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_purchase/purchase = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_ROUNDSTART)
	for(var/index in 1 to 2)
		var/mob/living/carbon/human/founder = allocate(/mob/living/carbon/human/consistent)
		founder.mind_initialize()
		founder.mock_client = allocate(/datum/client_interface)
		purchase.selected_minds += founder.mind
	var/delivered = role.execute(purchase)
	if(purchase.team)
		allocated += purchase.team
	TEST_ASSERT(delivered, "Cult setup failed")
	TEST_ASSERT_EQUAL(length(purchase.successful_minds), 2, "Missing founding cultist")
	TEST_ASSERT_EQUAL(length(purchase.team.objectives), 2, "Missing cult objectives")
	for(var/datum/mind/person as anything in purchase.successful_minds)
		var/datum/antagonist/cult/cultist = person.has_antag_datum(/datum/antagonist/cult)
		TEST_ASSERT_EQUAL(length(cultist.objectives), 2, "Founder received missing or duplicate goals")
		TEST_ASSERT(!length(purchase.team.objectives - cultist.objectives), "Founder did not receive shared objective references")
	var/datum/team/cult/cult = purchase.team
	var/datum/mind/leader = cult.cult_leader_datum?.owner
	TEST_ASSERT_NOTNULL(leader, "No founder became the cult leader")
	leader.remove_antag_datum(/datum/antagonist/cult)
	TEST_ASSERT_NULL(cult.cult_leader_datum, "Ordinary role removal retained the deleted leader")
	var/datum/mind/successor = cult.members[1]
	var/datum/antagonist/cult/new_leader = successor.has_antag_datum(/datum/antagonist/cult)
	TEST_ASSERT(new_leader.make_cult_leader(), "The surviving founder could not assume leadership")
	purchase.selected_minds.Cut()

/// A deleted mind can drop its antagonist datum without going through role removal.
/datum/unit_test/dynamic_budget/cult_leader_deletion/Run()
	var/datum/team/cult/cult = allocate(__IMPLIED_TYPE__)
	var/datum/antagonist/cult/leader = allocate(__IMPLIED_TYPE__)
	leader.cult_team = cult
	cult.cult_leader_datum = leader
	qdel(leader)
	TEST_ASSERT_NULL(cult.cult_leader_datum, "Direct deletion retained the Cult leader")

/// A test-only role with no automatic weight or database lookup.
/datum/dynamic_ruleset/roundstart/test_delivery
	delivery_type = /datum/antagonist/imp
	/// Interrupt final validation after the purchase is funded.
	var/fail_before_delivery = FALSE
	/// Interrupt execution after a verified grant.
	var/fail_after_delivery = FALSE
	/// Simulate a second exception while releasing a member.
	var/fail_cleanup = FALSE

/datum/dynamic_ruleset/roundstart/test_delivery/count_player_antag_episodes(ckey)
	return 0

/datum/dynamic_ruleset/roundstart/test_delivery/validate_purchase(datum/dynamic_purchase/purchase)
	if(fail_before_delivery)
		throw EXCEPTION("Interrupted delivery validation")
	return ..()

/datum/dynamic_ruleset/roundstart/test_delivery/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(delivery_type)

/datum/dynamic_ruleset/roundstart/test_delivery/execute(datum/dynamic_purchase/purchase)
	. = ..()
	if(fail_after_delivery)
		throw EXCEPTION("Interrupted post-delivery setup")

/datum/dynamic_ruleset/roundstart/test_delivery/release_member(datum/dynamic_purchase/purchase, datum/mind/person)
	. = ..()
	if(fail_cleanup)
		throw EXCEPTION("Interrupted cleanup")

/// Forced and planned purchases claim their players before the weighted draw.
/datum/unit_test/dynamic_budget/selection_order
	/// Lobby fixtures holding temporary client references.
	var/list/players = list()

/datum/unit_test/dynamic_budget/selection_order/Destroy()
	for(var/mob/player as anything in players)
		player.mock_client = null
		player.key = null
	return ..()

/datum/unit_test/dynamic_budget/selection_order/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/test_delivery/role = allocate(__IMPLIED_TYPE__)
	role.cost = 10
	role.weight = 1
	role.pref_flag = ROLE_TRAITOR
	SSdynamic.antag_tokens_enabled = FALSE
	SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART] = role.cost * 2
	for(var/index in 1 to 3)
		var/mob/dead/new_player/lobby = allocate(/mob/dead/new_player)
		players += lobby
		lobby.mind_initialize()
		lobby.ready = PLAYER_READY_TO_PLAY
		var/datum/client_interface/account = allocate(__IMPLIED_TYPE__)
		var/datum/preferences/preferences = allocate(/datum/preferences, account)
		account.prefs = preferences
		account.ban_cache = list()
		account.mob = lobby
		lobby.mock_client = account
		lobby.key = account.key
		preferences.be_special = list(role.pref_flag)
		preferences.value_cache[/datum/preference/toggle/antag_roll] = TRUE

	var/datum/dynamic_purchase/plan = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_ROUNDSTART)
	var/datum/dynamic_purchase/forced = allocate(/datum/dynamic_purchase, role, DYNAMIC_BUDGET_ROUNDSTART, TRUE)
	plan.assigned_candidates = list(players[2])
	forced.assigned_candidates = list(players[1])
	SSdynamic.queued_purchases += list(plan, forced)
	SSdynamic.prepare_roundstart_purchases(players, list(role))
	TEST_ASSERT_EQUAL(length(SSdynamic.active_purchases), 3, "The three selection phases did not all prepare")
	var/datum/dynamic_purchase/weighted = SSdynamic.active_purchases[3]
	allocated |= weighted
	TEST_ASSERT_EQUAL(SSdynamic.active_purchases[1], forced, "Forced order lost priority")
	TEST_ASSERT_EQUAL(SSdynamic.active_purchases[2], plan, "The weighted draw displaced a paid plan")
	var/mob/dead/new_player/remaining = players[3]
	TEST_ASSERT_EQUAL(weighted.selected_minds[1], remaining.mind, "Weighted selection reused a claimed player")
	TEST_ASSERT_EQUAL(SSdynamic.reserved_points(DYNAMIC_BUDGET_ROUNDSTART), role.cost * 2, "Only planned and weighted purchases should reserve points")

/// Failed validation and cleanup must not strand a reservation or block another attempt.
/datum/unit_test/dynamic_budget/interruption/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/test_delivery/role = allocate(__IMPLIED_TYPE__)
	role.cost = 10
	role.weight = 1
	SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART] = role.cost
	var/datum/dynamic_purchase/failed = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	TEST_ASSERT(SSdynamic.reserve_purchase(failed, 1), "Unable to fund interrupted purchase")
	failed.state = PURCHASE_PREPARED
	failed.selected_minds += allocate(/datum/mind)
	role.fail_before_delivery = TRUE
	role.fail_cleanup = TRUE
	TEST_ASSERT(!failed.execute(), "Failed validation committed a purchase")
	TEST_ASSERT_EQUAL(failed.state, PURCHASE_CANCELLED, "Interrupted purchase was not cancelled")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], role.cost, "Interrupted cleanup lost the refund")
	TEST_ASSERT_EQUAL(length(SSdynamic.active_purchases), 0, "Interrupted cleanup blocked further purchases")

	role.fail_before_delivery = FALSE
	role.fail_cleanup = FALSE
	role.fail_after_delivery = TRUE
	var/datum/dynamic_purchase/delivered = preparing_purchase(role, DYNAMIC_BUDGET_ROUNDSTART)
	TEST_ASSERT(SSdynamic.reserve_purchase(delivered, 1), "Refund could not fund another purchase")
	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human/consistent)
	player.mind_initialize()
	player.mind.set_assigned_role(SSjob.get_job_type(/datum/job/doctor))
	player.mock_client = allocate(/datum/client_interface)
	delivered.selected_minds += player.mind
	delivered.player_keys[player.mind] = player.ckey
	delivered.minimum = 1
	delivered.state = PURCHASE_PREPARED
	var/committed = delivered.execute()
	player.mock_client = null
	TEST_ASSERT(committed && delivered.degraded, "Interrupted delivery was not recorded")
	TEST_ASSERT(player.mind.has_antag_datum(role.delivery_type), "The fixture never delivered its role")
	TEST_ASSERT_EQUAL(delivered.charged, role.cost, "Irreversible role was refunded")
	TEST_ASSERT_EQUAL(length(SSdynamic.active_purchases), 0, "Degraded commitment left the pool busy")
	TEST_ASSERT(!delivered.execute(), "Repeated execution duplicated delivery")
	TEST_ASSERT_EQUAL(length(SSdynamic.completed_purchases), 1, "The same delivery was recorded twice")
