/// Token cancellation must restore prior occupation restrictions and release forced jobs.
/datum/unit_test/antag_token_reservation_cancellation
	parent_type = /datum/unit_test/dynamic_fixture

/datum/unit_test/antag_token_reservation_cancellation/Run()
	setup_budget()
	var/datum/dynamic_ruleset/roundstart/traitor/traitor = allocate(__IMPLIED_TYPE__)
	var/datum/dynamic_ruleset/roundstart/space_ninja/ninja = allocate(__IMPLIED_TYPE__)
	var/datum/mind/player = allocate(/datum/mind)
	var/datum/mind/ninja_player = allocate(/datum/mind)
	SSjob.prevented_occupations[player] = list(JOB_MEDICAL_DOCTOR)
	SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART] = traitor.cost
	var/datum/dynamic_purchase/ordinary = preparing_purchase(traitor, DYNAMIC_BUDGET_ROUNDSTART)
	TEST_ASSERT(SSdynamic.reserve_purchase(ordinary, 1), "Could not reserve the token budget")
	ordinary.token_buyer = "buyer"
	ordinary.selected_minds += player
	traitor.reserve_member(ordinary, player)
	ordinary.state = PURCHASE_PREPARED
	TEST_ASSERT(JOB_AI in SSjob.prevented_occupations[player], "The reserved role did not add job restrictions")

	// Start at the prepared stage so cancellation does not depend on station landing tiles.
	var/datum/dynamic_purchase/invader = preparing_purchase(ninja, DYNAMIC_BUDGET_ROUNDSTART)
	invader.token_buyer = "ninjabuyer"
	invader.selected_minds += ninja_player
	ninja.reserve_member(invader, ninja_player)
	invader.state = PURCHASE_PREPARED
	SSdynamic.active_purchases += invader
	TEST_ASSERT_EQUAL(SSjob.forced_occupations[ninja_player], /datum/job/space_ninja, "Token Ninja did not reserve its job")
	SSdynamic.antag_tokens_enabled = FALSE
	SSdynamic.cancel_antag_token_rulesets(jobs_in_progress = TRUE)
	TEST_ASSERT(ordinary.token_cancelled && invader.token_cancelled, "Job distribution did not mark token purchases for rejection")
	TEST_ASSERT_EQUAL(SSjob.forced_occupations[ninja_player], /datum/job/space_ninja, "Cancellation changed jobs during distribution")
	TEST_ASSERT_EQUAL(SSdynamic.reserved_points(DYNAMIC_BUDGET_ROUNDSTART), traitor.cost, "Deferred cancellation prematurely refunded the purchase")

	SSdynamic.cancel_antag_token_rulesets()
	TEST_ASSERT_EQUAL(length(SSdynamic.active_purchases), 0, "Cancelled token purchases remained active")
	TEST_ASSERT_EQUAL(SSdynamic.budget[DYNAMIC_BUDGET_ROUNDSTART], traitor.cost, "Cancellation lost reserved points")
	TEST_ASSERT(!SSdynamic.roundstart_claimed(player) && !SSdynamic.roundstart_claimed(ninja_player), "Cancellation retained a candidate")
	TEST_ASSERT_NULL(LAZYACCESS(SSjob.forced_occupations, ninja_player), "Cancelled Ninja retained a forced job")
	var/list/restrictions = SSjob.prevented_occupations[player]
	TEST_ASSERT_EQUAL(length(restrictions), 1, "Token-only job restrictions remained after cancellation")
	TEST_ASSERT(JOB_MEDICAL_DOCTOR in restrictions, "Cancellation removed a pre-existing restriction")
