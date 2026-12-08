/// Verifies that dynamic rulesets are setup properly without external configuration.
/datum/unit_test/dynamic_ruleset_sanity

/datum/unit_test/dynamic_ruleset_sanity/Run()
	for (var/datum/dynamic_ruleset/midround/ruleset as anything in subtypesof(/datum/dynamic_ruleset/midround))
		if(!initial(ruleset.config_tag))
			continue
		var/midround_ruleset_style = initial(ruleset.midround_type)
		if (midround_ruleset_style != HEAVY_MIDROUND && midround_ruleset_style != LIGHT_MIDROUND)
			TEST_FAIL("[ruleset] has an invalid midround_ruleset_style, it should be HEAVY_MIDROUND or LIGHT_MIDROUND")

/// Verifies that dynamic rulesets have unique antag_flag.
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

		if (antag_flag in known_antag_flags)
			if(!(initial(ruleset.ruleset_flags) & RULESET_VARIATION))
				TEST_FAIL("[ruleset] has a non-unique antag_flag [antag_flag] (used by [known_antag_flags[antag_flag]])!")
			continue

		known_antag_flags[antag_flag] = ruleset


/datum/client_interface/dynamic_budget/proc/get_remaining_days(days_needed)
	return 0

/datum/unit_test/dynamic_point_budget
	var/list/original_lobby
	var/list/original_disabled
	var/list/original_queued
	var/list/original_config
	var/list/original_budget
	var/list/original_base_budget
	var/list/original_job_restrictions
	var/datum/dynamic_tier/original_tier
	var/original_points_spent
	var/original_weighted_selection
	var/original_job_protection
	var/list/original_joinable_jobs
	var/list/original_job_positions = list()

/datum/unit_test/dynamic_point_budget/Destroy()
	QDEL_LIST(SSdynamic.queued_rulesets)
	SSdynamic.queued_rulesets = original_queued
	SSdynamic.admin_disabled_rulesets = original_disabled
	SSdynamic.dynamic_config = original_config
	SSdynamic.current_tier = original_tier
	SSdynamic.rulesets_to_spawn = original_budget
	SSdynamic.base_rulesets_to_spawn = original_base_budget
	SSdynamic.roundstart_points_spent = original_points_spent
	SSjob.prevented_occupations = original_job_restrictions
	CONFIG_SET(flag/antag_weighted_selection, original_weighted_selection)
	CONFIG_SET(flag/protect_roles_from_antagonist, original_job_protection)
	SSjob.joinable_occupations = original_joinable_jobs
	for(var/datum/job/job as anything in original_job_positions)
		job.current_positions = original_job_positions[job]
	for(var/mob/dead/new_player/lobby as anything in GLOB.new_player_list)
		var/datum/client_interface/mock = lobby.mock_client
		if(!mock)
			continue
		lobby.key = null
		lobby.mock_client = null
		mock.mob = null
		mock.prefs.parent = null
		mock.prefs = null
	. = ..()
	GLOB.new_player_list = original_lobby

/datum/unit_test/dynamic_point_budget/proc/add_volunteer(role, job_type = /datum/job/station_engineer)
	var/mob/dead/new_player/lobby = allocate(/mob/dead/new_player)
	lobby.mind_initialize()
	lobby.ready = PLAYER_READY_TO_PLAY
	lobby.mind.set_assigned_role(SSjob.get_job_type(job_type))
	var/datum/client_interface/dynamic_budget/client = allocate(/datum/client_interface/dynamic_budget)
	var/datum/preferences/preferences = allocate(/datum/preferences, client)
	client.prefs = preferences
	preferences.db_flags |= DB_FLAG_EXEMPT
	client.mob = lobby
	client.ban_cache = list()
	lobby.mock_client = client
	lobby.key = client.key
	preferences.be_special = list(role)
	preferences.value_cache[/datum/preference/toggle/antag_roll] = TRUE
	return lobby

/datum/unit_test/dynamic_point_budget/Run()
	original_lobby = GLOB.new_player_list
	original_queued = SSdynamic.queued_rulesets
	original_disabled = SSdynamic.admin_disabled_rulesets
	original_config = SSdynamic.dynamic_config
	original_tier = SSdynamic.current_tier
	original_budget = SSdynamic.rulesets_to_spawn
	original_base_budget = SSdynamic.base_rulesets_to_spawn
	original_points_spent = SSdynamic.roundstart_points_spent
	original_job_restrictions = SSjob.prevented_occupations
	original_weighted_selection = CONFIG_GET(flag/antag_weighted_selection)
	original_job_protection = CONFIG_GET(flag/protect_roles_from_antagonist)
	original_joinable_jobs = SSjob.joinable_occupations

	GLOB.new_player_list = list()
	SSdynamic.queued_rulesets = list()
	SSdynamic.current_tier = allocate(/datum/dynamic_tier/lowmedium)
	SSdynamic.admin_disabled_rulesets = subtypesof(/datum/dynamic_ruleset/roundstart) - /datum/dynamic_ruleset/roundstart/traitor
	SSdynamic.dynamic_config = list("Roundstart Traitor" = list("min_pop" = 0, "roundstart_cost" = 10))
	SSdynamic.rulesets_to_spawn = original_budget.Copy()
	SSdynamic.base_rulesets_to_spawn = original_base_budget.Copy()
	SSjob.prevented_occupations = list()
	CONFIG_SET(flag/antag_weighted_selection, FALSE)

	add_volunteer(ROLE_TRAITOR)
	add_volunteer(ROLE_TRAITOR, /datum/job/away_mission/diner/waiter)
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = -1
	SSdynamic.select_roundstart_antagonists(FALSE)
	TEST_ASSERT_EQUAL(SSdynamic.base_rulesets_to_spawn[ROUNDSTART], 1, "Only the assigned station player should fund the budget, with no minimum award.")
	TEST_ASSERT_EQUAL(length(SSdynamic.queued_rulesets), 0, "One point bought a ten-point antagonist.")

	add_volunteer(ROLE_TRAITOR)
	add_volunteer(ROLE_TRAITOR)
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 25
	SSdynamic.select_roundstart_antagonists(FALSE)
	TEST_ASSERT_EQUAL(SSdynamic.roundstart_points_spent, 20, "Twenty-five points should buy only two ten-point assignments.")
	var/datum/dynamic_ruleset/roundstart/traitor/traitor = locate() in SSdynamic.queued_rulesets
	TEST_ASSERT_EQUAL(length(traitor?.selected_minds), 2, "Two purchases should reserve two different minds in a single ruleset.")

	QDEL_LIST(SSdynamic.queued_rulesets)
	SSdynamic.admin_disabled_rulesets -= /datum/dynamic_ruleset/roundstart/changeling
	SSdynamic.dynamic_config["Roundstart Traitor"]["repeatable"] = FALSE
	SSdynamic.dynamic_config["Roundstart Changeling"] = list("min_pop" = 0, "roundstart_cost" = 15, "repeatable" = FALSE)
	add_volunteer(ROLE_CHANGELING)
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 24
	SSdynamic.select_roundstart_antagonists(FALSE)
	TEST_ASSERT_EQUAL(length(SSdynamic.queued_rulesets), 1, "Twenty-four points cannot fund both the ten-point and the fifteen-point role.")

	QDEL_LIST(SSdynamic.queued_rulesets)
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 25
	SSdynamic.select_roundstart_antagonists(FALSE)
	TEST_ASSERT_EQUAL(SSdynamic.roundstart_points_spent, 25, "The two types must charge their individual prices to the same budget.")
	TEST_ASSERT_EQUAL(length(SSdynamic.queued_rulesets), 2, "The mixed draw should buy both affordable roles.")

	QDEL_LIST(SSdynamic.queued_rulesets)
	SSdynamic.admin_disabled_rulesets = subtypesof(/datum/dynamic_ruleset/roundstart) - /datum/dynamic_ruleset/roundstart/blood_cult
	SSdynamic.dynamic_config = list("Roundstart Blood Cult" = list("min_pop" = 0, "min_antag_cap" = 2, "roundstart_cost" = 12))
	add_volunteer(ROLE_CULTIST)
	add_volunteer(ROLE_CULTIST)
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 23
	SSdynamic.select_roundstart_antagonists(FALSE)
	TEST_ASSERT_EQUAL(SSdynamic.roundstart_points_spent, 0, "An unaffordable team must reserve no players and spend no points.")
	TEST_ASSERT_EQUAL(length(SSdynamic.queued_rulesets), 0, "The draw queued a partial team.")

	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 24
	SSdynamic.select_roundstart_antagonists(FALSE)
	TEST_ASSERT_EQUAL(SSdynamic.roundstart_points_spent, 24, "The full team must charge both members to the shared budget.")
	var/datum/dynamic_ruleset/roundstart/blood_cult/cult = locate() in SSdynamic.queued_rulesets
	TEST_ASSERT_EQUAL(length(cult?.selected_minds), 2, "The affordable team must meet its minimum size.")


	QDEL_LIST(SSdynamic.queued_rulesets)
	for(var/mob/dead/new_player/lobby as anything in GLOB.new_player_list)
		lobby.ready = PLAYER_NOT_READY

	CONFIG_SET(flag/protect_roles_from_antagonist, TRUE)
	var/datum/job/security = SSjob.get_job_type(/datum/job/security_officer)
	var/datum/job/engineer = SSjob.get_job_type(/datum/job/station_engineer)
	original_job_positions[security] = security.current_positions
	original_job_positions[engineer] = engineer.current_positions
	security.current_positions = 1
	engineer.current_positions = 0
	SSjob.joinable_occupations = list(security, engineer)

	var/mob/dead/new_player/volunteer = add_volunteer(ROLE_TRAITOR, /datum/job/security_officer)
	volunteer.mock_client.prefs.job_preferences[security.title] = JP_HIGH
	volunteer.mock_client.prefs.job_preferences[engineer.title] = JP_MEDIUM
	SSdynamic.admin_disabled_rulesets = subtypesof(/datum/dynamic_ruleset/roundstart) - /datum/dynamic_ruleset/roundstart/traitor
	SSdynamic.dynamic_config = list("Roundstart Traitor" = list("min_pop" = 0, "roundstart_cost" = 10, "blacklisted_roles" = list(JOB_ASSISTANT)))
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 10
	SSdynamic.select_roundstart_antagonists(FALSE)

	traitor = locate() in SSdynamic.queued_rulesets
	TEST_ASSERT(volunteer.mind in traitor?.selected_minds, "A security assignment must not exclude an eligible traitor from the draw.")
	TEST_ASSERT_EQUAL(volunteer.mind.assigned_role, engineer, "The selected traitor should receive their available compatible preferred profession.")
	TEST_ASSERT_EQUAL(security.current_positions, 0, "The reassignment should free the original security slot.")
	TEST_ASSERT_EQUAL(engineer.current_positions, 1, "The reassignment should reserve the engineer slot.")
	TEST_ASSERT_EQUAL(SSdynamic.roundstart_points_spent, 10, "Charge only after the station reassignment succeeds.")

	QDEL_LIST(SSdynamic.queued_rulesets)
	volunteer.mind.set_assigned_role(security)
	QDEL_NULL(volunteer.assigned_job_character)
	security.current_positions = 1
	engineer.current_positions = engineer.spawn_positions
	var/filled_engineer_positions = engineer.current_positions
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 10
	SSdynamic.select_roundstart_antagonists(FALSE)
	TEST_ASSERT_EQUAL(SSdynamic.roundstart_points_spent, 0, "A protected candidate without a compatible vacancy must not spend any points.")
	TEST_ASSERT_EQUAL(volunteer.mind.assigned_role, security, "A failed purchase must preserve the initial profession.")
	TEST_ASSERT_EQUAL(security.current_positions, 1, "A failed purchase must leave the original slot occupied.")
	TEST_ASSERT_EQUAL(engineer.current_positions, filled_engineer_positions, "The reassignment must not overbook a full profession.")
