/**
 * Selects lobby players before jobs are distributed.
 *
 * Prepared purchases reserve candidates and job restrictions. The ticker delivers roles after character transfer,
 * with optional ordering.
 */
/datum/dynamic_ruleset/roundstart
	// We can pick multiple of a roundstart ruleset to "scale up" (spawn more of the same type of antag)
	// Set this to FALSE if you DON'T want this ruleset to "scale up"
	repeatable = TRUE
	/// If TRUE, the ruleset will be the only one selected for roundstart
	var/solo = FALSE
	/// Job type reserved for each selected mind during normal roundstart job distribution.
	var/forced_job_type
	/// Whether to wait until the ordinary roundstart delivery pass has finished.
	var/execute_last = FALSE

/datum/dynamic_ruleset/roundstart/can_run_midround(forced, admin_requested)
	return forced && admin_requested && (ruleset_flags & RULESET_LIVE_RECRUITMENT)

/// Collect existing crew only for an administrator forcing a roundstart role during play.
/datum/dynamic_ruleset/roundstart/collect_candidates(datum/dynamic_purchase/purchase)
	var/list/candidates = list()
	for(var/mob/living/carbon/human/crew in GLOB.alive_player_list)
		if(length(purchase.excluded_candidates) && (crew.mind in purchase.excluded_candidates))
			continue
		if(is_available_crew(crew) && can_roll_midround(crew))
			candidates += crew
	return candidates

/**
 * Check live crew eligibility before recruitment and again before delivery.
 *
 * Arguments:
 * * crew - Character considered for an in-place role grant.
 */
/datum/dynamic_ruleset/roundstart/proc/is_available_crew(mob/crew)
	if(QDELETED(crew) || !ishuman(crew) || !crew.client || !crew.mind || crew.stat == DEAD || crew.is_antag())
		return FALSE
	return is_station_level(crew.z) && SSdynamic.is_station_crew(crew.mind.assigned_role)

/**
 * Return the definition that supplies candidates, price and execution for this draw.
 *
 * Arguments:
 * * targets - Eligible weighted targets for rulesets that resolve to another role.
 */
/datum/dynamic_ruleset/roundstart/proc/resolve_ruleset(list/targets)
	return src

/**
 * Return eligible target weights for a variable-cost draw without consuming randomness.
 *
 * Arguments:
 * * weights - Affordable roundstart roles and their current selection weights.
 * * points - Remaining roundstart balance.
 * * population - Projected station crew or preview population.
 */
/datum/dynamic_ruleset/roundstart/proc/get_target_weights(list/weights, points, population)
	return null

/// Draw one eligible minor role and buy as many members as the remaining budget covers.
/datum/dynamic_ruleset/roundstart/mass
	name = "Mass Purchase"
	config_tag = "Mass Purchase"
	cost = null
	weight = 1
	min_pop = 30
	repeatable = FALSE
	purchase_strategy = /datum/dynamic_purchase_strategy/mass

/datum/dynamic_ruleset/roundstart/mass/apply_config(list/dynamic_config)
	// Older servers stored these settings under [roundstart]. The ruleset section takes precedence.
	var/old_weight = dynamic_config?["roundstart"]?["mass_purchase_weight"]
	var/old_minimum = dynamic_config?["roundstart"]?["mass_purchase_min_pop"]
	if(isnum(old_weight) && old_weight >= 0 && old_weight == round(old_weight))
		weight = old_weight
	if(isnum(old_minimum) && old_minimum >= 0)
		min_pop = old_minimum
	return ..()

/datum/dynamic_ruleset/roundstart/mass/get_target_weights(list/weights, points, population)
	var/list/eligible = list()
	var/datum/dynamic_purchase_strategy/strategy = SSdynamic.get_purchase_strategy(purchase_strategy)
	for(var/datum/dynamic_ruleset/roundstart/option as anything in weights)
		if(strategy.can_purchase(option, DYNAMIC_BUDGET_ROUNDSTART) && strategy.can_afford(option, population, points))
			eligible[option] = weights[option]
	return eligible

/datum/dynamic_ruleset/roundstart/mass/resolve_ruleset(list/targets)
	return pick_weight(targets)

/datum/dynamic_ruleset/roundstart/reserve_member(datum/dynamic_purchase/purchase, datum/mind/person, mob/player)
	if(purchase.pool == DYNAMIC_BUDGET_MIDROUND)
		purchase.prepared_bodies[person] = player
		return

	var/list/previous_restrictions = LAZYACCESS(SSjob.prevented_occupations, person)
	purchase.previous_restrictions[person] = previous_restrictions?.Copy()
	purchase.previous_jobs[person] = LAZYACCESS(SSjob.forced_occupations, person)
	if(forced_job_type)
		LAZYSET(SSjob.forced_occupations, person, forced_job_type)
	LAZYADDASSOC(SSjob.prevented_occupations, person, get_blacklisted_roles())

/datum/dynamic_ruleset/roundstart/is_valid_member(datum/dynamic_purchase/purchase, datum/mind/person, mob/player)
	if(purchase.pool == DYNAMIC_BUDGET_MIDROUND && (player != purchase.prepared_bodies[person] || !is_available_crew(player)))
		return FALSE
	return ..()

/datum/dynamic_ruleset/roundstart/release_member(datum/dynamic_purchase/purchase, datum/mind/person)
	if(purchase.pool != DYNAMIC_BUDGET_ROUNDSTART)
		return
	if((ruleset_flags & RULESET_INVADER) && forced_job_type && person.assigned_role?.type == forced_job_type)
		release_failed_invader_spawn(person, purchase.player_keys[person])

/**
 * Release job constraints after the draw or when a pending purchase is cancelled.
 *
 * Use the original reservation keys because disconnected candidates may already have left the roster.
 * Deleted minds must never be put back into the job subsystem's lists.
 *
 * Arguments:
 * * purchase - Attempt holding the previous job assignments and restrictions.
 */
/datum/dynamic_ruleset/roundstart/proc/release_job_reservations(datum/dynamic_purchase/purchase)
	var/list/blacklist = get_blacklisted_roles()
	for(var/datum/mind/person as anything in purchase.previous_restrictions)
		if(QDELETED(person))
			LAZYREMOVE(SSjob.forced_occupations, person)
			LAZYREMOVE(SSjob.prevented_occupations, person)
			continue
		if(forced_job_type && LAZYACCESS(SSjob.forced_occupations, person) == forced_job_type)
			if(purchase.previous_jobs[person])
				LAZYSET(SSjob.forced_occupations, person, purchase.previous_jobs[person])
			else
				LAZYREMOVE(SSjob.forced_occupations, person)
		var/list/restrictions = LAZYACCESS(SSjob.prevented_occupations, person) || list()
		restrictions -= blacklist
		if(purchase.previous_restrictions[person])
			restrictions |= purchase.previous_restrictions[person]
		if(length(restrictions))
			LAZYSET(SSjob.prevented_occupations, person, restrictions)
		else
			LAZYREMOVE(SSjob.prevented_occupations, person)

/**
 * Return a failed invader to the lobby when the original body is still theirs.
 *
 * Checks the mind, account, original character and antagonist state before freeing the job and removing join records.
 *
 * Arguments:
 * * player_mind - Mind selected during roundstart preparation.
 * * player_ckey - Account key recorded when the player was selected.
 */
/datum/dynamic_ruleset/roundstart/proc/release_failed_invader_spawn(datum/mind/player_mind, player_ckey)
	PRIVATE_PROC(TRUE)
	var/mob/living/carbon/human/body = player_mind.current
	if(player_mind.late_joiner || !istype(body) || QDELETED(body))
		return
	if(body.mind != player_mind || body != player_mind.original_character?.resolve())
		return
	if(body.ckey != player_ckey || length(player_mind.antag_datums))
		return

	SSjob.free_job_position(player_mind.assigned_role.title, player_mind)
	SSticker.minds -= player_mind
	GLOB.joined_player_list -= player_ckey
	var/datum/persistent_client/account = GLOB.persistent_clients_by_ckey[player_ckey]
	if(account)
		LAZYREMOVE(account.joined_as_slots, "[player_mind.original_character_slot_index]")
	var/mob/dead/new_player/lobby = new()
	lobby.ckey = player_ckey
	qdel(body)

/**
 * Check a lobby player's availability or an assigned character's job and health.
 *
 * Lobby checks honor assignment signals and existing claims. Character checks use the actual job and role
 * restrictions.
 *
 * Arguments:
 * * candidate - Lobby player or assigned character, depending on the selection stage.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/roundstart/is_valid_candidate(mob/candidate, client/candidate_client)
	if(isnull(candidate.mind) || !..())
		return FALSE

	if(!isnewplayer(candidate))
		var/datum/job/job = candidate.mind.assigned_role
		if(forced_job_type && job?.type != forced_job_type)
			return FALSE
		return ishuman(candidate) && candidate.stat != DEAD && job && !(job.title in get_blacklisted_roles())

	if(!candidate_client || candidate_client.interviewee)
		return FALSE
	if(SEND_SIGNAL(SSjob, COMSIG_CHECK_ROUNDSTART_ANTAG_CANDIDATE, src, candidate) & BLOCK_ROUNDSTART_ANTAG_CANDIDATE)
		return FALSE

	return !SSdynamic.roundstart_claimed(candidate.mind)

/**
 * Check whether a lobby player can take a required job.
 *
 * Checks preferences, eligibility, job assignment signals and competing occupation restrictions.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 * * candidate_client - Client associated with the candidate during validation.
 * * job_typepath - Job the player must qualify for before reservation.
 */
/datum/dynamic_ruleset/roundstart/proc/ruleset_forced_job_check(mob/candidate, client/candidate_client, datum/job/job_typepath)
	if(SEND_SIGNAL(SSjob, COMSIG_CHECK_JOB_ASSIGNMENT, candidate, SSjob.get_job_type(job_typepath), FALSE) & BLOCK_JOB_ASSIGNMENT)
		return FALSE
	// Malf AI can only go to people who want to be AI
	if(!candidate_client.prefs.job_preferences[job_typepath::title])
		return FALSE
	// And only to people who can actually be AI this round
	if(SSjob.check_job_eligibility(candidate, SSjob.get_job_type(job_typepath), "[name] Candidacy") != JOB_AVAILABLE)
		return FALSE
	// (Something else forced us to play a job that isn't AI)
	var/forced_job = LAZYACCESS(SSjob.forced_occupations, candidate.mind)
	if(forced_job && forced_job != job_typepath)
		return FALSE
	// (Something else forced us NOT to play AI)
	if(job_typepath::title in LAZYACCESS(SSjob.prevented_occupations, candidate.mind))
		return FALSE
	return TRUE

/**
 * Selects individual traitors from the lobby.
 *
 * A mass draw may purchase multiple eligible traitors at the full price per player.
 */
/datum/dynamic_ruleset/roundstart/traitor
	name = "Traitors"
	config_tag = "Roundstart Traitor"
	cost = 10
	ruleset_flags = RULESET_MASS_PURCHASABLE|RULESET_LIVE_RECRUITMENT
	preview_antag_datum = /datum/antagonist/traitor
	pref_flag = ROLE_TRAITOR
	weight = 10
	min_pop = 3

/**
 * Give the selected mind the traitor datum.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/traitor/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/traitor)

/**
 * Reserves a Space Ninja job before job distribution.
 *
 * Delivery runs in the last pass so mission selection can see other antagonists.
 */
/datum/dynamic_ruleset/roundstart/space_ninja
	execute_last = TRUE
	name = "Space Ninja"
	forced_job_type = /datum/job/space_ninja
	config_tag = "Roundstart Space Ninja"
	cost = 35
	major_group = ROLE_NINJA
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/ninja
	pref_flag = ROLE_NINJA
	ruleset_flags = RULESET_INVADER|RULESET_VARIATION
	weight = alist(DYNAMIC_TIER_LOW = 0, DYNAMIC_TIER_LOWMEDIUM = 0, DYNAMIC_TIER_MEDIUMHIGH = 1, DYNAMIC_TIER_HIGH = 2)
	min_pop = 25
	ruleset_lazy_templates = list(LAZY_TEMPLATE_KEY_NINJA_DOJO)

/**
 * Require a valid ninja arrival location.
 */
/datum/dynamic_ruleset/roundstart/space_ninja/can_be_selected()
	return ..() && !isnull(get_ninja_spawn())

/**
 * Reject conflicting forced occupations in the lobby.
 *
 * After spawning, the parent verifies the assigned ninja job.
 *
 * Arguments:
 * * candidate - Lobby player or assigned character, depending on the selection stage.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/roundstart/space_ninja/is_valid_candidate(mob/candidate, client/candidate_client)
	if(!..())
		return FALSE
	if(isnewplayer(candidate))
		return !LAZYACCESS(SSjob.forced_occupations, candidate.mind)
	return TRUE

/**
 * Grant the ninja role and show the arrival effect on success.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/space_ninja/assign_role(datum/mind/candidate)
	if(candidate.add_antag_datum(/datum/antagonist/ninja))
		new /obj/effect/temp_visual/dir_setting/ninja/phase(get_turf(candidate.current), candidate.current.dir)

/**
 * Reserves an AI position for a malfunctioning AI.
 *
 * The player must qualify for the job and start in a living AI body.
 */
/datum/dynamic_ruleset/roundstart/malf_ai
	name = "Malfunctioning AI"
	forced_job_type = /datum/job/ai
	config_tag = "Roundstart Malfunctioning AI"
	cost = 30
	major_group = ROLE_MALF
	repeatable = FALSE
	pref_flag = ROLE_MALF
	preview_antag_datum = /datum/antagonist/malf_ai
	ruleset_flags = RULESET_HIGH_IMPACT
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 3,
	)
	min_pop = 30

/**
 * Allow AI candidates through the default silicon exclusion.
 */
/datum/dynamic_ruleset/roundstart/malf_ai/get_always_blacklisted_roles()
	return list()

/**
 * Check AI job eligibility in the lobby and verify the spawned AI afterwards.
 *
 * Arguments:
 * * candidate - Lobby player or assigned character, depending on the selection stage.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/roundstart/malf_ai/is_valid_candidate(mob/candidate, client/candidate_client)
	if(!isnewplayer(candidate))
		return isAI(candidate) && candidate.stat != DEAD && istype(candidate.mind?.assigned_role, /datum/job/ai)
	return ..() && ruleset_forced_job_check(candidate, candidate_client, /datum/job/ai)

/**
 * Grant the malfunctioning AI role to the selected mind.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/malf_ai/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/malf_ai)

/**
 * Exclude stations with the human AI trait.
 */
/datum/dynamic_ruleset/roundstart/malf_ai/can_be_selected()
	return ..() && !HAS_TRAIT(SSstation, STATION_TRAIT_HUMAN_AI)

/**
 * Selects an individual Blood Brother.
 *
 * The purchase pays per selected role and leaves team handling to the antagonist datum.
 */
/datum/dynamic_ruleset/roundstart/blood_brother
	name = "Blood Brothers"
	config_tag = "Roundstart Blood Brothers"
	cost = 20
	preview_antag_datum = /datum/antagonist/brother
	pref_flag = ROLE_BROTHER
	weight = 5
	min_pop = 10

/**
 * Grant the Blood Brother role to the selected mind.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/blood_brother/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/brother)

/**
 * Selects roundstart changelings.
 *
 * Ordinary draws can expand the roster at full price per delivered changeling.
 */
/datum/dynamic_ruleset/roundstart/changeling
	name = "Changelings"
	config_tag = "Roundstart Changeling"
	cost = 15
	ruleset_flags = RULESET_MASS_PURCHASABLE|RULESET_LIVE_RECRUITMENT
	preview_antag_datum = /datum/antagonist/changeling
	pref_flag = ROLE_CHANGELING
	weight = 3
	min_pop = 15

/**
 * Grant the changeling role to the selected mind.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/changeling/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/changeling)

/**
 * Selects one player to start as a blood worm in their original host.
 *
 * Each additional worm requires a separate purchase.
 */
/datum/dynamic_ruleset/roundstart/blood_worm
	name = "Blood Worms"
	config_tag = "Roundstart Blood Worm"
	ruleset_flags = RULESET_LIVE_RECRUITMENT
	cost = 12
	preview_antag_datum = /datum/antagonist/blood_worm
	pref_flag = ROLE_BLOOD_WORM
	weight = 1
	min_pop = 10 // Resource limited, spawning on lowpop is fine.

/**
 * Check the preferred species in the lobby and the host's blood after spawning.
 *
 * Arguments:
 * * candidate - Lobby player or assigned character, depending on the selection stage.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/roundstart/blood_worm/is_valid_candidate(mob/candidate, client/candidate_client)
	if(!..())
		return FALSE
	if(ishuman(candidate))
		var/mob/living/carbon/human/host = candidate
		return CAN_HAVE_BLOOD(host)

	var/species_type = candidate_client.prefs.read_preference(/datum/preference/choiced/species)
	var/datum/species/species = GLOB.species_prototypes[species_type]

	return !(TRAIT_NOBLOOD in species.inherent_traits)

/**
 * Transfer the player to a hatchling and enter the original body.
 *
 * If the role grant fails, return the mind to the host and remove the hatchling.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/blood_worm/assign_role(datum/mind/candidate)
	if (!CAN_HAVE_BLOOD(candidate.current))
		CRASH("A roundstart blood worm tried to spawn into a candidate mob with no blood. This shouldn't happen, because we already checked for TRAIT_NOBLOOD in species traits.")

	var/mob/living/carbon/human/host = candidate.current
	var/mob/living/basic/blood_worm/hatchling/worm = new(get_turf(host))

	candidate.transfer_to(worm)
	if(!candidate.add_antag_datum(/datum/antagonist/blood_worm/infestation))
		candidate.transfer_to(host)
		qdel(worm)
		return

	worm.enter_host(host, silent = TRUE, gain_progress = FALSE)

/**
 * Selects roundstart heretics.
 *
 * Mass draws charge for each delivered role.
 */
/datum/dynamic_ruleset/roundstart/heretic
	name = "Heretics"
	config_tag = "Roundstart Heretics"
	cost = 25
	ruleset_flags = RULESET_MASS_PURCHASABLE|RULESET_LIVE_RECRUITMENT
	preview_antag_datum = /datum/antagonist/heretic
	pref_flag = ROLE_HERETIC
	weight = 3
	min_pop = 30 // Ensures good spread of sacrifice targets

/**
 * Grant the heretic role to the selected mind.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/heretic/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/heretic)

/**
 * Reserves the wizard job and lair for a roundstart wizard.
 *
 * The major role restriction also applies to later wizard draws.
 */
/datum/dynamic_ruleset/roundstart/wizard
	name = "Wizard"
	forced_job_type = /datum/job/space_wizard
	config_tag = "Roundstart Wizard"
	round_result_priority = DYNAMIC_RESULT_WIZARD
	cost = 50
	major_group = ROLE_WIZARD
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/wizard
	pref_flag = ROLE_WIZARD
	ruleset_flags = RULESET_INVADER|RULESET_HIGH_IMPACT
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 0,
		DYNAMIC_TIER_MEDIUMHIGH = 1,
		DYNAMIC_TIER_HIGH = 2,
	)
	min_pop = 30
	ruleset_lazy_templates = list(LAZY_TEMPLATE_KEY_WIZARDDEN)

/**
 * Grant the wizard role, which handles the move to the lair.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/wizard/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/wizard) // moves to lair for us

/**
 * Report the wizard's defeat if no selected wizard remains alive and free.
 *
 * Arguments:
 * * purchase - Completed purchase whose outcome is being evaluated.
 */
/datum/dynamic_ruleset/roundstart/wizard/round_result(datum/dynamic_purchase/purchase)
	for(var/datum/mind/wiz as anything in purchase.selected_minds)
		if(considered_alive(wiz) && !considered_exiled(wiz))
			return FALSE

	SSticker.news_report = WIZARD_KILLED
	return TRUE

/**
 * Purchases a founding cult for a fixed team price.
 *
 * The required roster scales with population. Each purchase creates its own cult for objective setup and reporting.
 */
/datum/dynamic_ruleset/roundstart/blood_cult
	name = "Blood Cult"
	config_tag = "Roundstart Blood Cult"
	round_result_priority = DYNAMIC_RESULT_CULT
	purchase_strategy = /datum/dynamic_purchase_strategy/group
	cost = 45
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/cult
	pref_flag = ROLE_CULTIST
	ruleset_flags = RULESET_HIGH_IMPACT
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 3,
	)
	min_pop = 30
	blacklisted_roles = list(
		JOB_HEAD_OF_PERSONNEL,
	)
	min_antag_cap = list("denominator" = 20, "offset" = 1)
	/// Ratio of cultists getting on the shuttle to be considered a minor win
	var/ratio_to_be_considered_escaped = 0.5

/**
 * Exclude the chaplain in addition to the default job restrictions.
 */
/datum/dynamic_ruleset/roundstart/blood_cult/get_always_blacklisted_roles()
	return ..() | JOB_CHAPLAIN

/**
 * Verify that the actual character can be converted before forming the cult.
 *
 * Arguments:
 * * candidate - Lobby player or assigned character, depending on the selection stage.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/roundstart/blood_cult/is_valid_candidate(mob/candidate, client/candidate_client)
	return ..() && (isnewplayer(candidate) || is_convertable_to_cult(candidate))

/**
 * Create the cult and choose its most experienced founder.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/roundstart/blood_cult/create_execute_args(datum/dynamic_purchase/purchase)
	purchase.team = new /datum/team/cult()
	return list(
		purchase.team,
		get_most_experienced(purchase.selected_minds, pref_flag),
	)

/**
 * Set up objectives on this purchase's cult after successful assignment.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/roundstart/blood_cult/execute(datum/dynamic_purchase/purchase)
	. = ..()
	if(.)
		var/datum/team/cult/main_cult = purchase.team
		main_cult.setup_objectives()
		// Founders joined before the sacrifice target could be chosen.
		for(var/datum/antagonist/cult/founder as anything in main_cult.get_team_antags(/datum/antagonist/cult))
			founder.objectives |= main_cult.objectives
			founder.owner.announce_objectives()

/**
 * Equip a founding cultist and promote the selected leader on success.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * cult - Cult created for this purchase.
 * * most_experienced - Member selected to lead the team.
 */
/datum/dynamic_ruleset/roundstart/blood_cult/assign_role(datum/mind/candidate, datum/team/cult/cult, datum/mind/most_experienced)
	var/datum/antagonist/cult/cultist = new()
	cultist.give_equipment = TRUE
	if(candidate.add_antag_datum(cultist, cult) && most_experienced == candidate)
		cultist.make_cult_leader()

/**
 * Report the outcome of the purchased cult using victory and escape counts.
 *
 * Arguments:
 * * purchase - Completed purchase whose outcome is being evaluated.
 */
/datum/dynamic_ruleset/roundstart/blood_cult/round_result(datum/dynamic_purchase/purchase)
	var/datum/team/cult/main_cult = purchase.team
	if(QDELETED(main_cult))
		return FALSE
	if(main_cult.check_cult_victory())
		SSticker.mode_result = "win - cult win"
		SSticker.news_report = CULT_SUMMON
		return TRUE

	var/num_cultists = main_cult.size_at_maximum || 100
	var/escaped_cultists = 0
	for(var/datum/mind/escapee as anything in main_cult.members)
		if(considered_escaped(escapee))
			escaped_cultists++

	SSticker.mode_result = "loss - staff stopped the cult"
	SSticker.news_report = (escaped_cultists / num_cultists) >= ratio_to_be_considered_escaped ? CULT_ESCAPE : CULT_FAILURE
	return TRUE

/**
 * Reserves a team of nuclear operatives for one fixed price.
 *
 * The roster shares a team and a leader. Base preparation follows successful deployment.
 */
/datum/dynamic_ruleset/roundstart/nukies
	name = "Nuclear Operatives"
	// The leader starts in the same elevator and receives the leader job during role assignment.
	forced_job_type = /datum/job/nuclear_operative
	config_tag = "Roundstart Nukeops"
	round_result_priority = DYNAMIC_RESULT_NUCLEAR
	purchase_strategy = /datum/dynamic_purchase_strategy/group
	cost = 60
	major_group = ROLE_OPERATIVE
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/nukeop
	pref_flag = ROLE_OPERATIVE
	ruleset_flags = RULESET_INVADER|RULESET_HIGH_IMPACT
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 3,
	)
	min_pop = 30
	min_antag_cap = list("denominator" = 18, "offset" = 1)
	ruleset_lazy_templates = list(LAZY_TEMPLATE_KEY_NUKIEELEVATOR)

/**
 * Schedule base loading once the operative roster has been assigned.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/roundstart/nukies/execute(datum/dynamic_purchase/purchase)
	. = ..()
	if(.)
		addtimer(CALLBACK(src, PROC_REF(load_nukie_base), purchase), 3 SECONDS)

/// Width in tiles of the nuclear operative staging elevator.
#define ELEVATOR_WIDTH 6
/// Height in tiles of the nuclear operative staging elevator.
#define ELEVATOR_HEIGHT 5

/**
 * Load the base and schedule the elevator transfer and ship arrival.
 *
 * Arguments:
 * * purchase - Deployed team whose leader will call the infiltrator.
 */
/datum/dynamic_ruleset/roundstart/nukies/proc/load_nukie_base(datum/dynamic_purchase/purchase)
	SSmapping.lazy_load_template(LAZY_TEMPLATE_KEY_NUKIEBASE)
	addtimer(CALLBACK(src, PROC_REF(teleport_elevator_contents)), 2 SECONDS)
	addtimer(CALLBACK(src, PROC_REF(open_nukie_elevator)), 3 SECONDS)
	addtimer(CALLBACK(src, PROC_REF(call_infiltrator), purchase), 5 SECONDS)

/**
 * Move the contents of the staging elevator to matching base turfs.
 */
/datum/dynamic_ruleset/roundstart/nukies/proc/teleport_elevator_contents()
	var/obj/effect/landmark/nukeop_elevator/interior/interior = locate() in GLOB.landmarks_list
	var/obj/effect/landmark/nukeop_elevator/exterior/exterior = locate() in GLOB.landmarks_list
	if(isnull(interior) || isnull(exterior))
		stack_trace("Failed to find nukie elevator landmarks during load!")
		message_admins("Failed to find nukie elevator landmarks during load, you might have some stuck nukies that need help.")
		return

	var/turf/top_right_interior = get_turf(interior)
	var/turf/top_right_exterior = get_turf(exterior)

	var/list/turf/elevator_turfs = block(
		top_right_interior.x,
		top_right_interior.y,
		top_right_interior.z,
		top_right_interior.x - ELEVATOR_WIDTH + 1,
		top_right_interior.y - ELEVATOR_HEIGHT + 1,
		top_right_interior.z,
	)

	for(var/turf/elevator_turf as anything in elevator_turfs)
		var/turf/destination_turf = locate(
			top_right_exterior.x - (top_right_interior.x - elevator_turf.x),
			top_right_exterior.y - (top_right_interior.y - elevator_turf.y),
			top_right_exterior.z,
		)
		if(isnull(destination_turf))
			stack_trace("Failed to find destination turf for nukie elevator!")
			message_admins("Failed to find corresponding elevator turf for nuke ops, you might have some stuck nukies that need help.")
			continue

		for(var/atom/movable/thing in elevator_turf)
			if(thing.anchored || thing.orbit_target)
				continue
			thing.forceMove(destination_turf)

/**
 * Open the elevator shutters after the transfer.
 */
/datum/dynamic_ruleset/roundstart/nukies/proc/open_nukie_elevator()
	for(var/obj/machinery/door/poddoor/shutter in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/door/poddoor))
		if(shutter.id_tag == "nukiespawnlift")
			shutter.open()

/**
 * Ask the deployed leader of this purchase to spawn the infiltrator.
 *
 * Arguments:
 * * purchase - Purchase containing the operative roster to search for a leader.
 */
/datum/dynamic_ruleset/roundstart/nukies/proc/call_infiltrator(datum/dynamic_purchase/purchase)
	for(var/datum/mind/leader_mind as anything in purchase.selected_minds)
		var/datum/antagonist/nukeop/leader/nuke_leader = leader_mind.has_antag_datum(/datum/antagonist/nukeop/leader)
		nuke_leader?.spawn_infiltrator()

#undef ELEVATOR_WIDTH
#undef ELEVATOR_HEIGHT

/**
 * Create the nuclear team and choose its most experienced member to lead.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/roundstart/nukies/create_execute_args(datum/dynamic_purchase/purchase)
	purchase.team = new /datum/team/nuclear()
	return list(
		purchase.team,
		get_most_experienced(purchase.selected_minds, pref_flag),
	)

/**
 * Grant the operative or leader role while retaining the elevator spawn.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * nuke_team - Nuclear operative team created for this purchase.
 * * most_experienced - Member selected to lead the team.
 */
/datum/dynamic_ruleset/roundstart/nukies/assign_role(datum/mind/candidate, datum/team/nuke_team, datum/mind/most_experienced)
	if(most_experienced == candidate)
		var/datum/antagonist/nukeop/leader/nuke_leader = new()
		nuke_leader.send_to_spawnpoint = FALSE // because they get spawned in the elevator
		nuke_leader.spawn_ship = FALSE // spawned manually later
		candidate.add_antag_datum(nuke_leader, nuke_team)
	else
		var/datum/antagonist/nukeop/nukie = new()
		nukie.send_to_spawnpoint = FALSE // ditto
		candidate.add_antag_datum(nukie, nuke_team)

/**
 * Translate this nuclear team's result into the ticker outcome and news report.
 *
 * Arguments:
 * * purchase - Completed purchase whose outcome is being evaluated.
 */
/datum/dynamic_ruleset/roundstart/nukies/round_result(datum/dynamic_purchase/purchase)
	var/datum/team/nuclear/nuke_team = purchase.team
	if(QDELETED(nuke_team))
		return FALSE
	return nuke_team.set_round_result()

/**
 * Reserves the clown operative variant of the nuclear team.
 *
 * The leader and other operatives share the team created for the purchase.
 */
/datum/dynamic_ruleset/roundstart/nukies/clown
	name = "Clown Operatives"
	forced_job_type = /datum/job/nuclear_operative/clown_operative
	config_tag = "Roundstart Clownops"
	cost = 60
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/nukeop/clownop
	delivery_type = /datum/antagonist/nukeop
	pref_flag = ROLE_CLOWN_OPERATIVE
	weight = 0

/**
 * Grant the clown leader or operative role on the supplied team.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * nuke_team - Nuclear operative team created for this purchase.
 * * most_experienced - Member selected to lead the team.
 */
/datum/dynamic_ruleset/roundstart/nukies/clown/assign_role(datum/mind/candidate, datum/team/nuke_team, datum/mind/most_experienced)
	if(most_experienced == candidate)
		candidate.add_antag_datum(/datum/antagonist/nukeop/leader/clownop, nuke_team)
	else
		candidate.add_antag_datum(/datum/antagonist/nukeop/clownop, nuke_team)

/**
 * Selects spies from the roundstart roster.
 *
 * An ordinary mass draw pays the individual price for every successful assignment.
 */
/datum/dynamic_ruleset/roundstart/spies
	name = "Spies"
	config_tag = "Roundstart Spies"
	cost = 8
	ruleset_flags = RULESET_MASS_PURCHASABLE|RULESET_LIVE_RECRUITMENT
	preview_antag_datum = /datum/antagonist/spy
	pref_flag = ROLE_SPY
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 3,
	)
	min_pop = 10

/**
 * Grant the spy role to the selected mind.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/spies/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/spy)

/**
 * Requests an exclusive Extended round.
 *
 * This event requires no candidate roster.
 */
/datum/dynamic_ruleset/roundstart/extended
	name = "Extended"
	config_tag = "Extended"
	weight = 0
	purchase_strategy = /datum/dynamic_purchase_strategy/event
	repeatable = FALSE
	solo = TRUE

/**
 * Stop automatic midround and latejoin spending.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/roundstart/extended/execute(datum/dynamic_purchase/purchase)
	// No midrounds no latejoins
	SSdynamic.budget_disabled = TRUE
	return TRUE

/**
 * Starts the meteor event at roundstart.
 *
 * The event runs without selecting individual antagonists.
 */
/datum/dynamic_ruleset/roundstart/meteor
	name = "Meteor"
	config_tag = "Meteor"
	weight = 0
	purchase_strategy = /datum/dynamic_purchase_strategy/event
	repeatable = FALSE

/**
 * Initialize and start the meteor mode.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/roundstart/meteor/execute(datum/dynamic_purchase/purchase)
	GLOB.meteor_mode ||= new()
	GLOB.meteor_mode.start_meteor()
	return TRUE

/**
 * Starts an exclusive Nations round.
 *
 * The event creates departmental nations without a candidate draw.
 */
/datum/dynamic_ruleset/roundstart/nations
	name = "Nations"
	config_tag = "Nations"
	weight = 0
	purchase_strategy = /datum/dynamic_purchase_strategy/event
	repeatable = FALSE
	solo = TRUE

/**
 * Create the participating nations, set the default lawset and disable further spending.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/roundstart/nations/execute(datum/dynamic_purchase/purchase)
	// No midrounds no latejoins
	SSdynamic.budget_disabled = TRUE

	//notably assistant is not in this list to prevent the round turning into BARBARISM instantly, and silicon is in this list for UN
	var/list/department_types = list(
		/datum/job_department/silicon, //united nations
		/datum/job_department/cargo,
		/datum/job_department/engineering,
		/datum/job_department/medical,
		/datum/job_department/science,
		/datum/job_department/security,
		/datum/job_department/service,
	)

	for(var/department_type in department_types)
		create_separatist_nation(department_type, announcement = FALSE, dangerous = FALSE, message_admins = FALSE)

	GLOB.round_default_lawset = /datum/ai_laws/united_nations
	return TRUE

/**
 * Selects compatible vampires from the roundstart roster.
 *
 * A mass draw can buy multiple roles at the individual price.
 */
/datum/dynamic_ruleset/roundstart/vampire
	name = "Vampires"
	config_tag = "Roundstart Vampire"
	cost = 15
	ruleset_flags = RULESET_MASS_PURCHASABLE|RULESET_LIVE_RECRUITMENT
	preview_antag_datum = /datum/antagonist/vampire
	pref_flag = ROLE_VAMPIRE
	weight = 10
	min_pop = 3
	blacklisted_roles = list(JOB_CHAPLAIN, JOB_HEAD_OF_PERSONNEL)

/**
 * Check vampire compatibility against the preferred species or the actual body.
 *
 * Arguments:
 * * candidate - Lobby player or assigned character, depending on the selection stage.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/roundstart/vampire/is_valid_candidate(mob/candidate, client/candidate_client)
	if(!..())
		return FALSE
	if(ishuman(candidate))
		var/mob/living/carbon/human/player = candidate
		return player.dna?.species?.is_vampire_compatible()

	var/species_type = candidate_client.prefs.read_preference(/datum/preference/choiced/species)
	var/datum/species/species = GLOB.species_prototypes[species_type]
	return species?.is_vampire_compatible()

/**
 * Grant the vampire role to the selected mind.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/roundstart/vampire/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/vampire)
