/**
 * Defines a light or heavy purchase during play.
 *
 * Both categories use the same midround balance. Funding is reserved before a volunteer poll can sleep.
 */
/datum/dynamic_ruleset/midround
	repeatable = TRUE
	repeatable_weight_decrease = 2
	/// LIGHT_MIDROUND or HEAVY_MIDROUND - determines which pool it enters
	var/midround_type
	/// If the false alarm event can pick this ruleset to trigger, well, a false alarm
	var/false_alarm_able = FALSE

/datum/dynamic_ruleset/midround/can_run_midround(forced, admin_requested)
	return TRUE

/datum/dynamic_ruleset/midround/notify_midround_recipient(datum/mind/recipient, mob/admin)
	message_admins("Midround ([midround_type]): [ADMIN_LOOKUPFLW(recipient.current)] has been selected for [config_tag].")
	log_dynamic("Midround ([midround_type]): [key_name(recipient.current)] has been selected for [config_tag].")
	notify_ghosts("[recipient.name] has been picked for [config_tag]!", source = recipient.current)

/**
 * Emit the announcement associated with this event without purchasing it.
 *
 * Subtypes with a false alarm supply the actual announcement.
 */
/datum/dynamic_ruleset/midround/proc/false_alarm()
	return

/**
 * Starts a terror spider outbreak by placing founder eggs.
 *
 * The event succeeds when an egg is placed. Each purchase tracks its first hatch independently.
 */
/datum/dynamic_ruleset/midround/spiders
	name = "Пауки террора"
	config_tag = "Spiders"
	purchase_strategy = /datum/dynamic_purchase_strategy/event
	cost = 40
	repeatable = FALSE
	midround_type = HEAVY_MIDROUND
	false_alarm_able = TRUE
	ruleset_flags = RULESET_INVADER
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 0,
		DYNAMIC_TIER_MEDIUMHIGH = 1,
		DYNAMIC_TIER_HIGH = 2,
	)
	min_pop = 31
	context_type = /datum/dynamic_context/spiders

/**
 * Require enabled ghost events and a suitable dark maintenance location.
 */
/datum/dynamic_ruleset/midround/spiders/can_be_selected()
	return ..() && (GLOB.ghost_role_flags & GHOSTROLE_MIDROUND_EVENT) && !isnull(find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = TRUE))

/**
 * Place founder eggs and register their hatch listeners.
 *
 * Returns TRUE once at least one egg has been placed.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/midround/spiders/execute(datum/dynamic_purchase/purchase)
	var/datum/dynamic_context/spiders/context = purchase.context
	var/population = length(GLOB.alive_player_list)
	var/list/founders = get_founders(population)
	var/founder = pick(founders)
	var/num_egg = founders[founder]
	for(var/egg_number in 1 to num_egg)
		var/turf/spawn_loc = find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = TRUE)
		if(isnull(spawn_loc))
			break
		var/obj/effect/mob_spawn/ghost_role/spider/terror/new_eggs = new(spawn_loc, founder)
		new_eggs.amount_grown = 98
		context.watch(new_eggs, src)
		. = TRUE

/**
 * Return possible founder types mapped to the egg count for each choice.
 *
 * Arguments:
 * * population - Living player count used to determine founder types and egg counts.
 */
/datum/dynamic_ruleset/midround/spiders/proc/get_founders(population)
	if(population >= 50)
		return list(
			/mob/living/basic/spider/giant/terror/queen = 1,
			/mob/living/basic/spider/giant/terror/prince = 1,
		)
	var/count = population >= 40 ? 3 : 2
	return list(
		/mob/living/basic/spider/giant/terror/white = count,
		/mob/living/basic/spider/giant/terror/queen/princess = count,
	)

/**
 * Warn the station about a terror spider outbreak.
 */
/datum/dynamic_ruleset/midround/spiders/proc/announce_spiders()
	priority_announce("На борту [station_name()] обнаружены пауки террора. Персоналу надлежит немедленно приступить к сдерживанию угрозы.", "Биологическая угроза", 'modular_bandastation/terror_spiders/sound/outbreak_terror.ogg')

/**
 * Broadcast the spider warning without placing eggs.
 */
/datum/dynamic_ruleset/midround/spiders/false_alarm()
	announce_spiders()

/**
 * Starts a pirate encounter from the light gang pool.
 *
 * Overmap encounters recruit immediately. Other maps send a ransom demand and schedule a response.
 */
/datum/dynamic_ruleset/midround/pirates
	name = "Pirates"
	config_tag = "Light Pirates"
	purchase_strategy = /datum/dynamic_purchase_strategy/event
	cost = 20
	midround_type = LIGHT_MIDROUND
	jobban_flag = ROLE_TRAITOR
	ruleset_flags = RULESET_INVADER|RULESET_ADMIN_CONFIGURABLE
	weight = 3
	min_pop = 15

	context_type = /datum/dynamic_context/pirates

/**
 * Require a space map, enabled ghost events and an available gang.
 */
/datum/dynamic_ruleset/midround/pirates/can_be_selected()
	return ..() && !SSmapping.is_planetary() && (GLOB.ghost_role_flags & GHOSTROLE_MIDROUND_EVENT) && length(default_pirate_pool()) > 0

/**
 * Start recruitment or send a ransom demand using this purchase's gang selection.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/midround/pirates/execute(datum/dynamic_purchase/purchase)
	var/datum/dynamic_context/pirates/context = purchase.context
	return send_pirate_threat(context.pirate_pool || default_pirate_pool())

/**
 * Return the shared pool of light gangs available for this round.
 *
 * A successful draw removes the chosen gang from the supplied pool.
 */
/datum/dynamic_ruleset/midround/pirates/proc/default_pirate_pool()
	return GLOB.light_pirate_gangs

/**
 *  Draws a pirate encounter from the heavy category.
 *
 * Uses the same recruitment and ransom procedures as light pirate encounters.
 */
/datum/dynamic_ruleset/midround/pirates/heavy
	name = "Pirates"
	config_tag = "Heavy Pirates"
	purchase_strategy = /datum/dynamic_purchase_strategy/event
	cost = 30
	midround_type = HEAVY_MIDROUND
	jobban_flag = ROLE_TRAITOR
	ruleset_flags = RULESET_INVADER|RULESET_ADMIN_CONFIGURABLE
	weight = 3
	min_pop = 25

/**
 * Return the shared pool of available heavy gangs.
 */
/datum/dynamic_ruleset/midround/pirates/heavy/default_pirate_pool()
	return GLOB.heavy_pirate_gangs

/// Admin choice to draw from the normal gang pool.
#define RANDOM_PIRATE_POOL "Random"

/**
 * Offer a gang choice for this purchase.
 *
 * A specific choice creates a private gang instance. A random choice leaves the shared pool in use.
 *
 * Arguments:
 * * admin - Administrator choosing settings for this attempt.
 * * purchase - Pending purchase that owns the configuration choices.
 */
/datum/dynamic_ruleset/midround/pirates/configure_ruleset(mob/admin, datum/dynamic_purchase/purchase)
	var/list/admin_pool = list("[RULESET_CONFIG_CANCEL]" = TRUE, "[RANDOM_PIRATE_POOL]" = TRUE)
	for(var/datum/pirate_gang/gang as anything in default_pirate_pool())
		admin_pool[gang.name] = gang
	var/picked = tgui_input_list(admin, "Select a pirate gang", "Pirate Gang Selection", admin_pool)
	if(!picked || picked == RULESET_CONFIG_CANCEL)
		return RULESET_CONFIG_CANCEL
	if(picked == RANDOM_PIRATE_POOL)
		return null

	var/datum/dynamic_context/pirates/context = purchase.context
	var/datum/pirate_gang/chosen = admin_pool[picked]
	context.pirate_pool = list(new chosen.type())
	return null

#undef RANDOM_PIRATE_POOL

/// Pirate threat awaiting a reply.
#define NO_ANSWER 0
/// Response accepting the ransom demand.
#define POSITIVE_ANSWER 1
/// Response refusing payment.
#define NEGATIVE_ANSWER 2

/**
 * Draw a gang and initiate its encounter.
 *
 * Overmap recruitment returns the ship deployment result and restores the gang on failure. A dispatched ransom
 * demand counts as a started event.
 *
 * Arguments:
 * * pirate_selection - Mutable gang pool for this event.
 */
/datum/dynamic_ruleset/midround/pirates/proc/send_pirate_threat(list/pirate_selection)
	var/datum/pirate_gang/chosen_gang = pick_n_take(pirate_selection)
	///If there was nothing to pull from our requested list, stop here.
	if(!chosen_gang)
		message_admins("Error attempting to run the space pirate event, as the given pirate gangs list was empty.")
		return
	if(SSmapping.current_map?.overmap)
		if(spawn_pirates(null, chosen_gang))
			return TRUE
		pirate_selection |= chosen_gang
		return FALSE
	//set payoff
	var/payoff = 0
	var/datum/bank_account/account = SSeconomy.get_dep_account(ACCOUNT_CAR)
	if(account)
		payoff = max(PAYOFF_MIN, FLOOR(account.account_balance * 0.80, 1000))
	var/datum/comm_message/threat = chosen_gang.generate_message(payoff)
	//send message
	priority_announce("Входящий подпространственный вызов. Защищенный канал открыт на всех коммуникационных консолях.", "Входящее сообщение", SSstation.announcer.get_rand_report_sound())
	threat.answer_callback = CALLBACK(src, PROC_REF(pirates_answered), threat, chosen_gang, payoff, world.time)
	addtimer(CALLBACK(src, PROC_REF(spawn_pirates), threat, chosen_gang), RESPONSE_MAX_TIME)
	GLOB.communications_controller.send_message(threat, unique = TRUE)
	return TRUE

/**
 * Handle a reply to the pirate demand before its deadline.
 *
 * Successful payment prevents the scheduled boarding attempt.
 *
 * Arguments:
 * * threat - Ransom message, absent for direct overmap recruitment.
 * * chosen_gang - Gang that issued the demand.
 * * payoff - Amount requested from the cargo account.
 * * initial_send_time - World time when the ransom message was sent.
 */
/datum/dynamic_ruleset/midround/pirates/proc/pirates_answered(
	datum/comm_message/threat,
	datum/pirate_gang/chosen_gang,
	payoff,
	initial_send_time,
)
	if(world.time > initial_send_time + RESPONSE_MAX_TIME)
		priority_announce(chosen_gang.response_too_late, sender_override = chosen_gang.ship_name, color_override = chosen_gang.announcement_color)
		return
	if(!threat?.answered)
		return
	if(threat.answered == NEGATIVE_ANSWER)
		priority_announce(chosen_gang.response_rejected, sender_override = chosen_gang.ship_name, color_override = chosen_gang.announcement_color)
		return

	var/datum/bank_account/plundered_account = SSeconomy.get_dep_account(ACCOUNT_CAR)
	if(plundered_account)
		if(plundered_account.adjust_money(-payoff))
			chosen_gang.paid_off = TRUE
			priority_announce(chosen_gang.response_received, sender_override = chosen_gang.ship_name, color_override = chosen_gang.announcement_color)
		else
			priority_announce(chosen_gang.response_not_enough, sender_override = chosen_gang.ship_name, color_override = chosen_gang.announcement_color)

/**
 * Recruit volunteers and deploy a pirate vessel unless the gang was paid.
 *
 * Overmap missions handle crew selection themselves. Other maps load a shuttle and fill its spawn points.
 *
 * Arguments:
 * * threat - Ransom message, absent for direct overmap recruitment.
 * * chosen_gang - Gang that issued the demand.
 */
/datum/dynamic_ruleset/midround/pirates/proc/spawn_pirates(datum/comm_message/threat, datum/pirate_gang/chosen_gang)
	if(chosen_gang.paid_off)
		return

	var/list/candidates = SSpolling.poll_ghost_candidates("Do you wish to be considered for a [span_notice("pirate crew of [chosen_gang.name]?")]", check_jobban = list(ROLE_TRAITOR, ROLE_SPACE_PIRATE, ROLE_SYNDICATE), alert_pic = /obj/item/claymore/cutlass, role_name_text = "pirate crew")
	shuffle_inplace(candidates)
	if(SSmapping.current_map?.overmap)
		var/datum/pirate_crew_selection/selection = new(candidates)
		. = selection.recruit_crew()
		qdel(selection)
		return

	var/template_key = "pirate_[chosen_gang.ship_template_id]"
	var/datum/map_template/shuttle/pirate/ship = SSmapping.shuttle_templates[template_key]
	var/x = rand(TRANSITIONEDGE,world.maxx - TRANSITIONEDGE - ship.width)
	var/y = rand(TRANSITIONEDGE,world.maxy - TRANSITIONEDGE - ship.height)
	var/z = SSmapping.empty_space.z_value
	var/turf/T = locate(x,y,z)
	if(!T)
		CRASH("Pirate event found no turf to load in")

	if(!ship.load(T))
		CRASH("Loading pirate ship failed!")

	//if the pirate has a "leader" type, fill that first
	var/list/spawners = list()
	for(var/turf/area_turf as anything in ship.get_affected_turfs(T))
		for(var/obj/effect/mob_spawn/ghost_role/human/pirate/spawner in area_turf)
			if(spawner.is_leader)
				spawners.Insert(1, spawner)
			else
				spawners += spawner

	for(var/obj/effect/mob_spawn/ghost_role/human/pirate/spawner as anything in spawners)
		if(candidates.len > 0)
			var/mob/our_candidate = candidates[1]
			var/mob/spawned_mob = spawner.create_from_ghost(our_candidate)
			candidates -= our_candidate
			notify_ghosts(
				"The [chosen_gang.ship_name] has an object of interest: [spawned_mob]!",
				source = spawned_mob,
				header = "Pirates!",
			)
		else
			notify_ghosts(
				"The [chosen_gang.ship_name] has an object of interest: [spawner]!",
				source = spawner,
				header = "Pirate Spawn Here!",
			)

	priority_announce(chosen_gang.arrival_announcement, sender_override = chosen_gang.ship_name)

#undef NO_ANSWER
#undef POSITIVE_ANSWER
#undef NEGATIVE_ANSWER
/**
 * Recruits volunteers to receive fresh minds and bodies.
 *
 * Polls eligible observers before assignment. Override body creation for non-human roles, or handle the transfer
 * in assignment when the body depends on a target.
 */
/datum/dynamic_ruleset/midround/from_ghosts
	///Path of an item to show up in ghost polls for applicants to sign up.
	var/signup_atom_appearance = /obj/structure/sign/poster/contraband/syndicate_recruitment
	/// Text shown in the candidate poll. Optional, if unset uses pref_flag. (Though required if pref_flag is unset)
	var/candidate_role

/**
 * Require permission to recruit ghosts for midround events.
 */
/datum/dynamic_ruleset/midround/from_ghosts/can_be_selected()
	SHOULD_CALL_PARENT(TRUE)
	return ..() && (GLOB.ghost_role_flags & GHOSTROLE_MIDROUND_EVENT)

/datum/dynamic_ruleset/midround/from_ghosts/reserve_member(datum/dynamic_purchase/purchase, datum/mind/person, mob/player)
	purchase.volunteers[person] = player

/datum/dynamic_ruleset/midround/from_ghosts/is_valid_member(datum/dynamic_purchase/purchase, datum/mind/person, mob/player)
	return player == purchase.volunteers[person] && player.stat == DEAD

/datum/dynamic_ruleset/midround/from_ghosts/prepare_delivery(datum/dynamic_purchase/purchase, datum/mind/person)
	if(!purchase.valid_member(person))
		return FALSE
	var/prepared = prepare_for_role(person)
	if(!QDELETED(person))
		purchase.prepared_bodies[person] = person.current
	return prepared

/datum/dynamic_ruleset/midround/from_ghosts/release_member(datum/dynamic_purchase/purchase, datum/mind/person)
	// Some rulesets create the body inside assign_role on the new volunteer mind.
	var/mob/body = purchase.prepared_bodies[person] || person.current
	if(QDELETED(body) || person.current != body || body.mind != person)
		return
	if((body.ckey && body.ckey != purchase.player_keys[person]) || length(person.antag_datums))
		return
	if(body.client)
		body.ghostize(FALSE)
	qdel(body)

/**
 * Allocate a fresh mind for the volunteer's account.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 */
/datum/dynamic_ruleset/midround/from_ghosts/get_candidate_mind(mob/dead/candidate)
	// Ghost roles will always get a fresh mind
	return new /datum/mind(candidate.key)

/**
 * Create the volunteer's body and transfer control to it.
 *
 * Applies character preferences to human bodies. Returns FALSE if body creation or transfer fails.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/proc/prepare_for_role(datum/mind/candidate)
	var/mob/living/body = create_ruleset_body()
	if(isnull(body))
		return
	candidate.transfer_to(body, force_key_move = TRUE) // yoinks the candidate's client
	if(ishuman(body) && apply_prefs_to_body(body))
		on_prefs_applied(body)
	return !QDELETED(body) && candidate.current == body

/**
 * Create a body for one volunteer before role assignment.
 *
 * Returning null rejects the candidate. Roles that transfer during assignment override preparation instead.
 */
/datum/dynamic_ruleset/midround/from_ghosts/proc/create_ruleset_body()
	return new /mob/living/carbon/human

/**
 * Poll eligible ghosts and return the volunteers.
 *
 * The purchase retains its reservation throughout the poll.
 *
 * Arguments:
 * * purchase - Funded attempt that holds its reservation during recruitment.
 * * poll_role - Optional description specific to this recruitment poll.
 */
/datum/dynamic_ruleset/midround/from_ghosts/collect_candidates(datum/dynamic_purchase/purchase, poll_role)
	var/readable_poll_role = poll_role || candidate_role || pref_flag
	if(isnull(readable_poll_role))
		stack_trace("[config_tag]: No candidate role or pref_flag set, give it a human readable candidate roll at the bare minimum.")
		readable_poll_role = "Some Midround Antagonist Without A Role Set (Yell At Coders)"

	return SSpolling.poll_candidates(
		group = trim_candidates(GLOB.dead_player_list | GLOB.current_observers_list),
		question = "Looking for volunteers to become [span_notice(readable_poll_role)] for [span_danger(name)]",
		// check_jobban = list(ROLE_SYNDICATE, jobban_flag || pref_flag), // Not necessary, handled in trim_candidates()
		// role = pref_flag, // Not necessary, handled in trim_candidates()
		poll_time = 30 SECONDS,
		alert_pic = signup_atom_appearance,
		role_name_text = readable_poll_role,
	)

/**
 * Apply character preferences and refresh the new body's DNA.
 *
 * Returns TRUE when the post-preference hook should run.
 *
 * Arguments:
 * * body - Newly created body for the volunteer.
 * * do_not_apply - Preference types excluded from the transfer.
 */
/datum/dynamic_ruleset/midround/from_ghosts/proc/apply_prefs_to_body(mob/living/carbon/human/body, list/do_not_apply)
	var/client/body_client = GET_CLIENT(body)
	body_client?.prefs.safe_transfer_prefs_to(body, do_not_apply = do_not_apply)
	body.dna.remove_all_mutations()
	body.dna.update_dna_identity()
	return TRUE

/**
 * Perform any role-specific setup after character preferences are applied.
 *
 * Arguments:
 * * body - Newly created body for the volunteer.
 */
/datum/dynamic_ruleset/midround/from_ghosts/proc/on_prefs_applied(mob/living/carbon/human/body)
	return

/**
 * Recruits a ghost to become a wizard.
 *
 * The wizard datum handles relocation to the lair.
 */
/datum/dynamic_ruleset/midround/from_ghosts/wizard
	name = "Wizard"
	config_tag = "Midround Wizard"
	cost = 50
	major_group = ROLE_WIZARD
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/wizard
	midround_type = HEAVY_MIDROUND
	candidate_role = "Wizard"
	pref_flag = ROLE_WIZARD_MIDROUND
	jobban_flag = ROLE_WIZARD
	ruleset_flags = RULESET_INVADER|RULESET_HIGH_IMPACT
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 0,
		DYNAMIC_TIER_MEDIUMHIGH = 1,
		DYNAMIC_TIER_HIGH = 2,
	)
	min_pop = 30
	ruleset_lazy_templates = list(LAZY_TEMPLATE_KEY_WIZARDDEN)
	signup_atom_appearance = /obj/item/clothing/head/wizard

/**
 * Grant the volunteer the wizard datum.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/wizard/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/wizard) // moves to lair for us

/**
 * Recruits a nuclear operative team from ghost volunteers.
 *
 * The fixed purchase price covers the team. Population and map capacity determine the roster.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nukies
	name = "Nuclear Operatives"
	config_tag = "Midround Nukeops"
	round_result_priority = DYNAMIC_RESULT_NUCLEAR
	purchase_strategy = /datum/dynamic_purchase_strategy/group
	cost = 60
	major_group = ROLE_OPERATIVE
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/nukeop
	midround_type = HEAVY_MIDROUND
	candidate_role = "Operative"
	pref_flag = ROLE_OPERATIVE_MIDROUND
	jobban_flag = ROLE_OPERATIVE
	ruleset_flags = RULESET_INVADER|RULESET_HIGH_IMPACT
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 3,
	)
	min_pop = 30
	min_antag_cap = list("denominator" = 18, "offset" = 1)
	ruleset_lazy_templates = list(LAZY_TEMPLATE_KEY_NUKIEBASE)
	signup_atom_appearance = /obj/machinery/nuclearbomb/syndicate

/**
 * Create the nuclear team and choose its most experienced volunteer as leader.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nukies/create_execute_args(datum/dynamic_purchase/purchase)
	purchase.team = new /datum/team/nuclear()
	return list(
		purchase.team,
		get_most_experienced(purchase.selected_minds, pref_flag),
	)

/**
 * Assign a leader or operative to the shared team and let the role handle relocation.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * nuke_team - Nuclear operative team created for this purchase.
 * * most_experienced - Member selected to lead the team.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nukies/assign_role(
	datum/mind/candidate,
	datum/team/nuclear/nuke_team,
	datum/mind/most_experienced,
)
	if(most_experienced == candidate)
		candidate.add_antag_datum(/datum/antagonist/nukeop/leader, nuke_team) // moves to nuke base for us
	else
		candidate.add_antag_datum(/datum/antagonist/nukeop, nuke_team) // moves to nuke base for us

/**
 * Translate this purchase's nuclear team outcome into the ticker result and news report.
 *
 * Arguments:
 * * purchase - Completed purchase whose outcome is being evaluated.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nukies/round_result(datum/dynamic_purchase/purchase)
	var/datum/team/nuclear/nuke_team = purchase.team
	if(QDELETED(nuke_team))
		return FALSE
	return nuke_team.set_round_result()

/**
 * Recruits the clown variant of a nuclear team.
 *
 * The leader and ordinary operative use distinct clown subtypes.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nukies/clown
	name = "Clown Operatives"
	config_tag = "Midround Clownops"
	cost = 60
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/nukeop/clownop
	delivery_type = /datum/antagonist/nukeop
	candidate_role = "Operative"
	pref_flag = ROLE_CLOWN_OPERATIVE_MIDROUND
	jobban_flag = ROLE_CLOWN_OPERATIVE
	weight = 0
	signup_atom_appearance = /obj/machinery/nuclearbomb/syndicate/bananium

/**
 * Assign the appropriate clown operative subtype to the shared team.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * nuke_team - Nuclear operative team created for this purchase.
 * * most_experienced - Member selected to lead the team.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nukies/clown/assign_role(
	datum/mind/candidate,
	datum/team/nuclear/nuke_team,
	datum/mind/most_experienced,
)
	if(most_experienced == candidate)
		candidate.add_antag_datum(/datum/antagonist/nukeop/leader/clownop, nuke_team) // moves to nuke base for us
	else
		candidate.add_antag_datum(/datum/antagonist/nukeop/clownop, nuke_team) // moves to nuke base for us

/**
 * Recruits a ghost to control a blob overmind.
 *
 * The body initializes the antagonist datum when the volunteer takes control.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blob
	name = "Blob"
	config_tag = "Blob"
	cost = 40
	major_group = ROLE_BLOB
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/blob
	midround_type = HEAVY_MIDROUND
	false_alarm_able = TRUE
	pref_flag = ROLE_BLOB
	ruleset_flags = RULESET_INVADER
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 3,
	)
	min_pop = 30
	repeatable_weight_decrease = 3
	signup_atom_appearance = /obj/structure/blob/normal
	/// How many points does the blob spawn with
	var/starting_points = OVERMIND_STARTING_POINTS

/**
 * Spawn the overmind at a blob start with the configured starting points.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blob/create_ruleset_body()
	return new /mob/eye/blob(get_blobspawn(), starting_points)

/**
 * Leave role creation to the overmind's mind initialization.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blob/assign_role(datum/mind/candidate)
	return // everything is handled by blob new()

/**
 * Pick a blob start, falling back to the observer landmark.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blob/proc/get_blobspawn()
	if(!length(GLOB.blobstart))
		var/obj/effect/landmark/observer_start/default = locate() in GLOB.landmarks_list
		return get_turf(default)

	return pick(GLOB.blobstart)

/**
 * Broadcast the outbreak warning and set biohazard status displays.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blob/false_alarm()
	priority_announce("Вспышка биологической угрозы 5-го уровня зафиксирована на борту [station_name()]. Всему персоналу надлежит сдержать её распространение любой ценой!", "Биологическая угроза", ANNOUNCER_OUTBREAK5)

	// Set status displays to biohazard alert even for false alarm
	send_status_display_biohazard_alert()

/**
 * Recruits a volunteer to enter the station as an alien larva.
 *
 * Login grants the role and assignment places the larva in a vent.
 */
/datum/dynamic_ruleset/midround/from_ghosts/xenomorph
	name = "Alien Infestation"
	config_tag = "Xenomorph"
	cost = 40
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/xeno
	midround_type = HEAVY_MIDROUND
	false_alarm_able = TRUE
	pref_flag = ROLE_ALIEN
	ruleset_flags = RULESET_INVADER
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 5,
		DYNAMIC_TIER_HIGH = 5,
	)
	min_pop = 30
	repeatable_weight_decrease = 3
	signup_atom_appearance = /mob/living/basic/alien

/**
 * Require at least one usable vent.
 */
/datum/dynamic_ruleset/midround/from_ghosts/xenomorph/can_be_selected()
	return ..() && length(find_vent_spawns()) > 0

/**
 * Schedule an alien warning after successful deployment.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/midround/from_ghosts/xenomorph/execute(datum/dynamic_purchase/purchase)
	. = ..()
	if(.)
		addtimer(CALLBACK(src, PROC_REF(announce_xenos)), rand(375, 600) SECONDS)

/**
 * Broadcast the warning about unidentified life in the vents.
 */
/datum/dynamic_ruleset/midround/from_ghosts/xenomorph/proc/announce_xenos()
	priority_announce("На борту [station_name()] обнаружены неопознанные формы жизни. Перекройте все внешние шлюзы, включая трубы и вентиляции.", "Неопознанные формы жизни", ANNOUNCER_ALIENS)

/**
 * Broadcast the alien warning without creating a larva.
 */
/datum/dynamic_ruleset/midround/from_ghosts/xenomorph/false_alarm()
	announce_xenos()

/**
 * Create the larva that the volunteer will control.
 */
/datum/dynamic_ruleset/midround/from_ghosts/xenomorph/create_ruleset_body()
	return new /mob/living/carbon/alien/larva

/**
 * Collect the vents available to this purchase.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/midround/from_ghosts/xenomorph/create_execute_args(datum/dynamic_purchase/purchase)
	return list(find_vent_spawns())

/**
 * Move the larva into a vent, reusing the last available vent if necessary.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * vent_list - Available vents shared by the selected volunteers.
 */
/datum/dynamic_ruleset/midround/from_ghosts/xenomorph/assign_role(datum/mind/candidate, list/vent_list)
	// xeno login gives antag datums
	var/obj/vent = length(vent_list) >= 2 ? pick_n_take(vent_list) : vent_list[1]
	candidate.current.move_into_vent(vent)

/**
 * Recruits a ghost to control a blood worm hatchling.
 *
 * Assignment places the hatchling in a station vent.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blood_worms
	name = "Blood Worm Infestation"
	config_tag = "Midround Blood Worm"
	cost = 12
	preview_antag_datum = /datum/antagonist/blood_worm/infestation
	delivery_type = /datum/antagonist/blood_worm
	// Please set this to HEAVY_MIDROUND once dynamic has fine-grained handling for spawn times and doesn't restrict all heavy midrounds to spawning after 40 minutes.
	// Blood worms are intended to spawn 10-30 minutes into a round. This is a band-aid fix, and the better of two evils. (wrong threat tier vs wrong round timing)
	midround_type = LIGHT_MIDROUND
	false_alarm_able = TRUE
	pref_flag = ROLE_BLOOD_WORM_INFESTATION
	jobban_flag = ROLE_BLOOD_WORM
	candidate_role = "Blood Worm"
	ruleset_flags = RULESET_INVADER
	weight = 2 // For reference, Nightmare has a weight of 5.
	min_pop = 20 // Blood worms are limited by resources, so low pop means they have a harder time getting their tail in the door.
	signup_atom_appearance = /mob/living/basic/blood_worm/juvenile

/**
 * Require a vent for the hatchling.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blood_worms/can_be_selected()
	return ..() && length(find_vent_spawns()) > 0

/**
 * Schedule the infestation warning after a successful deployment.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blood_worms/execute(datum/dynamic_purchase/purchase)
	. = ..()
	if(.)
		addtimer(CALLBACK(src, PROC_REF(announce_worms)), rand(450, 750) SECONDS)

/**
 * Create a blood worm hatchling for the selected ghost.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blood_worms/create_ruleset_body()
	return new /mob/living/basic/blood_worm/hatchling

/**
 * Collect vents for the hatchlings in this attempt.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blood_worms/create_execute_args(datum/dynamic_purchase/purchase)
	return list(find_vent_spawns())

/**
 * Grant the worm role and place the hatchling in an available vent.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * vent_list - Available vents shared by the selected volunteers.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blood_worms/assign_role(datum/mind/candidate, list/vent_list)
	candidate.add_antag_datum(/datum/antagonist/blood_worm)
	var/obj/vent = length(vent_list) >= 2 ? pick_n_take(vent_list) : vent_list[1]
	candidate.current.move_into_vent(vent)

/**
 * Broadcast the infestation warning.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blood_worms/proc/announce_worms()
	priority_announce("На борту [station_name()] обнаружены неопознанные формы жизни. Перекройте все внешние шлюзы, включая трубы и вентиляции.", "Неопознанные формы жизни", ANNOUNCER_ALIENS)

/**
 * Broadcast the infestation warning without placing a hatchling.
 */
/datum/dynamic_ruleset/midround/from_ghosts/blood_worms/false_alarm()
	announce_worms()

/**
 * Recruits a nightmare in dark maintenance.
 *
 * The character is converted to the nightmare species during assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nightmare
	name = "Nightmare"
	config_tag = "Nightmare"
	cost = 15
	preview_antag_datum = /datum/antagonist/nightmare
	midround_type = LIGHT_MIDROUND
	pref_flag = ROLE_NIGHTMARE
	ruleset_flags = RULESET_INVADER
	weight = 5
	min_pop = 15
	signup_atom_appearance = /obj/item/light_eater

/**
 * Skip the volunteer's usual character appearance and post-preference hook.
 *
 * Arguments:
 * * body - Newly created body for the volunteer.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nightmare/apply_prefs_to_body(mob/living/carbon/human/body)
	return FALSE

/**
 * Require a dark maintenance spawn with suitable atmosphere.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nightmare/can_be_selected()
	return ..() && !isnull(find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = TRUE))

/**
 * Grant the nightmare role, change species and move the player into darkness.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/nightmare/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/nightmare)
	candidate.current.set_species(/datum/species/shadow/nightmare)
	candidate.current.forceMove(find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = TRUE))
	playsound(candidate.current, 'sound/effects/magic/ethereal_exit.ogg', 50, TRUE, -1)

/**
 * Recruits a ghost to control a space dragon.
 *
 * Successful arrival schedules a station warning.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_dragon
	name = "Space Dragon"
	config_tag = "Space Dragon"
	cost = 30
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/space_dragon
	midround_type = HEAVY_MIDROUND
	false_alarm_able = TRUE
	pref_flag = ROLE_SPACE_DRAGON
	ruleset_flags = RULESET_INVADER
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 3,
		DYNAMIC_TIER_MEDIUMHIGH = 5,
		DYNAMIC_TIER_HIGH = 5,
	)
	min_pop = 30
	repeatable_weight_decrease = 3
	signup_atom_appearance = /mob/living/basic/space_dragon

/**
 * Require a valid spawn in space.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_dragon/can_be_selected()
	return ..() && !isnull(find_space_spawn())

/**
 * Create the volunteer's dragon body.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_dragon/create_ruleset_body()
	return new /mob/living/basic/space_dragon

/**
 * Grant the dragon role and move the body to a space spawn.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_dragon/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/space_dragon)
	candidate.current.forceMove(find_space_spawn())
	playsound(candidate.current, 'sound/effects/magic/ethereal_exit.ogg', 50, TRUE, -1)

/**
 * Schedule the station alert after a dragon arrives.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_dragon/execute(datum/dynamic_purchase/purchase)
	. = ..()
	if(.)
		addtimer(CALLBACK(src, PROC_REF(announce_space_dragon)), rand(5, 10) SECONDS)

/**
 * Broadcast the space dragon warning.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_dragon/proc/announce_space_dragon()
	priority_announce("Вблизи [station_name()] зафиксирован большой поток органической энергии, ожидайте дальнейших указаний.", "Неопознанная форма жизни")

/**
 * Broadcast the dragon warning without deploying a dragon.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_dragon/false_alarm()
	announce_space_dragon()

/**
 * Recruits a scientist and agent for one abductor team.
 *
 * The default purchase needs two volunteers and an available mothership.
 */
/datum/dynamic_ruleset/midround/from_ghosts/abductors
	name = "Abductors"
	config_tag = "Abductors"
	purchase_strategy = /datum/dynamic_purchase_strategy/group
	cost = 20
	preview_antag_datum = /datum/antagonist/abductor
	midround_type = LIGHT_MIDROUND
	pref_flag = ROLE_ABDUCTOR
	ruleset_flags = RULESET_INVADER
	weight = 5
	min_pop = 20
	min_antag_cap = 2
	repeatable_weight_decrease = 3
	ruleset_lazy_templates = list(LAZY_TEMPLATE_KEY_ABDUCTOR_SHIPS)
	signup_atom_appearance = /obj/item/melee/baton/abductor

/**
 * Require ghost recruitment and fewer than four existing abductor teams.
 */
/datum/dynamic_ruleset/midround/from_ghosts/abductors/can_be_selected()
	if(!..())
		return FALSE
	var/num_abductors = 0
	for(var/datum/team/abductor_team/team in GLOB.antagonist_teams)
		num_abductors++
	return num_abductors < 4

/**
 * Create a team and designate the first selected mind as scientist.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/midround/from_ghosts/abductors/create_execute_args(datum/dynamic_purchase/purchase)
	purchase.team = new /datum/team/abductor_team()
	return list(purchase.team, purchase.selected_minds[1])

/**
 * Exclude character body modifications to preserve abductor anatomy.
 *
 * Arguments:
 * * body - Newly created body for the volunteer.
 * * do_not_apply - Preference types excluded from the transfer.
 */
/datum/dynamic_ruleset/midround/from_ghosts/abductors/apply_prefs_to_body(mob/living/carbon/human/body, list/do_not_apply)
	do_not_apply = do_not_apply ? (do_not_apply | list(/datum/preference/body_modifications)) : list(/datum/preference/body_modifications)
	return ..(body, do_not_apply)

/**
 * Assign the chosen scientist and the remaining agent to the same team.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * team - Team shared by this purchase's members.
 * * scientist - Mind chosen for the scientist position.
 */
/datum/dynamic_ruleset/midround/from_ghosts/abductors/assign_role(
	datum/mind/candidate,
	datum/team/abductor_team/team,
	datum/mind/scientist,
)
	if(candidate == scientist)
		candidate.add_antag_datum(/datum/antagonist/abductor/scientist, team) // sets species and moves to spawn point
	else
		candidate.add_antag_datum(/datum/antagonist/abductor/agent, team) // sets species and moves to spawn point

/**
 * Recruits a ghost as a midround Space Ninja.
 *
 * The volunteer receives a fresh body at a ninja arrival location.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_ninja
	name = "Space Ninja"
	config_tag = "Space Ninja"
	cost = 35
	major_group = ROLE_NINJA
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/ninja
	midround_type = HEAVY_MIDROUND
	pref_flag = ROLE_NINJA
	ruleset_flags = RULESET_INVADER
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 0,
		DYNAMIC_TIER_MEDIUMHIGH = 1,
		DYNAMIC_TIER_HIGH = 2,
	)
	min_pop = 30
	signup_atom_appearance = /obj/item/energy_katana
	ruleset_lazy_templates = list(LAZY_TEMPLATE_KEY_NINJA_DOJO)

/**
 * Require a valid ninja arrival location.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_ninja/can_be_selected()
	return ..() && !isnull(get_ninja_spawn())

/**
 * Create a human body and arrival effect at the ninja spawn.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_ninja/create_ruleset_body()
	var/turf/destination = get_ninja_spawn()
	if(destination)
		new /obj/effect/temp_visual/dir_setting/ninja/phase(destination, SOUTH)
		return new /mob/living/carbon/human(destination)

/**
 * Randomize the new human's appearance and grant the ninja role.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_ninja/assign_role(datum/mind/candidate)
	var/mob/living/carbon/human/new_ninja = candidate.current
	if(!istype(new_ninja))
		return
	randomize_human_normie(new_ninja)
	candidate.add_antag_datum(/datum/antagonist/ninja)

/**
 * Recruits a revenant when enough bodies are present on station.
 *
 * Spawn selection favors the locations of the dead.
 */
/datum/dynamic_ruleset/midround/from_ghosts/revenant
	name = "Revenant"
	config_tag = "Revenant"
	cost = 8
	preview_antag_datum = /datum/antagonist/revenant
	midround_type = LIGHT_MIDROUND
	pref_flag = ROLE_REVENANT
	ruleset_flags = RULESET_INVADER
	weight = 5
	min_pop = 10
	signup_atom_appearance = /mob/living/basic/revenant
	/// There must be this many dead mobs on the station for a revenant to spawn (of all mob types, not just humans)
	/// Remember there's usually 2-3 that spawn in the Morgue roundstart, so adjust this accordingly
	var/required_station_corpses = 10

/**
 * Require the station corpse count to exceed the configured threshold.
 */
/datum/dynamic_ruleset/midround/from_ghosts/revenant/can_be_selected()
	if(!..())
		return FALSE
	var/num_station_corpses = 0
	for(var/mob/deceased as anything in GLOB.dead_mob_list)
		var/turf/deceased_turf = get_turf(deceased)
		if(is_station_level(deceased_turf?.z))
			num_station_corpses++

	return num_station_corpses > required_station_corpses

/**
 * Create a revenant at a randomly selected spawn location.
 */
/datum/dynamic_ruleset/midround/from_ghosts/revenant/create_ruleset_body()
	return new /mob/living/basic/revenant(pick(get_revenant_spawns()))

/**
 * Leave role initialization to the revenant body.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/revenant/assign_role(datum/mind/candidate)
	return // revenant new() handles everything

/**
 * Gather corpse locations, adding body containers and carp landmarks when needed.
 */
/datum/dynamic_ruleset/midround/from_ghosts/revenant/proc/get_revenant_spawns()
	var/list/spawn_locs = list()
	for(var/mob/deceased in GLOB.dead_mob_list)
		var/turf/deceased_turf = get_turf(deceased)
		if(is_station_level(deceased_turf?.z))
			spawn_locs += deceased_turf
	if(!length(spawn_locs) || length(spawn_locs) < 12) // get a comfortably large pool of spawnpoints
		for(var/obj/structure/bodycontainer/corpse_container in GLOB.bodycontainers)
			var/turf/container_turf = get_turf(corpse_container)
			if(is_station_level(container_turf?.z))
				spawn_locs += container_turf
	if(!length(spawn_locs) || length(spawn_locs) < 4) // get a comfortably large pool of spawnpoints
		for(var/obj/effect/landmark/carpspawn/carpspawn in GLOB.landmarks_list)
			spawn_locs += carpspawn.loc

	return spawn_locs

/**
 * Recruits a changeling arriving inside a meteor.
 *
 * The meteor creation routine supplies the character and transfers the mind.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_changeling
	name = "Space Changeling"
	config_tag = "Midround Changeling"
	cost = 15
	preview_antag_datum = /datum/antagonist/changeling/space
	midround_type = LIGHT_MIDROUND
	candidate_role = "Changeling"
	pref_flag = ROLE_CHANGELING_MIDROUND
	jobban_flag = ROLE_CHANGELING
	ruleset_flags = RULESET_INVADER
	weight = 5
	min_pop = 15
	signup_atom_appearance = /obj/effect/meteor/meaty/changeling

/**
 * Defer body creation until the meteor is generated.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_changeling/prepare_for_role(datum/mind/candidate)
	return TRUE // assign_role creates the body.

/**
 * Create the meteor and its changeling passenger for the volunteer.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/space_changeling/assign_role(datum/mind/candidate)
	generate_changeling_meteor(candidate)

/**
 * Recruits a ghost to play a copy of a living crew member.
 *
 * The purchase keeps a weak reference to the original so the poll and final assignment refer to the same character.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone
	name = "Paradox Clone"
	config_tag = "Paradox Clone"
	cost = 5
	preview_antag_datum = /datum/antagonist/paradox_clone
	midround_type = LIGHT_MIDROUND
	pref_flag = ROLE_PARADOX_CLONE
	ruleset_flags = RULESET_INVADER|RULESET_ADMIN_CONFIGURABLE
	weight = 5
	min_pop = 10
	signup_atom_appearance = /obj/effect/bluespace_stream
	context_type = /datum/dynamic_context/paradox_clone

/**
 * Require an eligible original and a suitable maintenance spawn.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/can_be_selected()
	return ..() && !isnull(find_clone()) && !isnull(find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = FALSE))

/// Admin choice to let the ruleset select the original character.
#define RANDOM_CLONE_TARGET "Рандом"

/**
 * Let an admin select an original or leave the choice random.
 *
 * Rechecks the chosen character after the selection dialog closes.
 *
 * Arguments:
 * * admin - Administrator choosing settings for this attempt.
 * * purchase - Pending purchase that owns the configuration choices.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/configure_ruleset(mob/admin, datum/dynamic_purchase/purchase)
	var/list/admin_pool = list("[RULESET_CONFIG_CANCEL]" = TRUE, "[RANDOM_CLONE_TARGET]" = TRUE)
	for(var/mob/living/carbon/human/target as anything in find_clone_candidates())
		admin_pool["[target.real_name], the [target.mind.assigned_role.title]"] = target
	var/picked = tgui_input_list(admin, "Выберите члена экипажа для клонирования", "Clone Target", admin_pool)
	if(!picked || picked == RULESET_CONFIG_CANCEL)
		return RULESET_CONFIG_CANCEL
	if(picked != RANDOM_CLONE_TARGET)
		if(!(admin_pool[picked] in find_clone_candidates()))
			return RULESET_CONFIG_CANCEL
		var/datum/dynamic_context/paradox_clone/context = purchase.context
		context.target = WEAKREF(admin_pool[picked])
		message_admins("[key_name_admin(admin)] picked [picked] to be cloned as Paradox Clone.") // BANDASTATION EDIT: Admin notify

	return null

#undef RANDOM_CLONE_TARGET

/**
 * Choose an original and name them in the volunteer poll.
 *
 * Arguments:
 * * purchase - Funded attempt that holds its reservation during recruitment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/collect_candidates(datum/dynamic_purchase/purchase)
	var/datum/dynamic_context/paradox_clone/context = purchase.context
	var/mob/living/carbon/human/original = context.target ? context.target.resolve() : find_clone()
	if(!original || !(original in find_clone_candidates()))
		return list()
	context.target = WEAKREF(original)
	return ..(purchase, "clone of [original.real_name] ([original.mind.assigned_role.title])")

/**
 * Confirm that the original still qualifies after the poll and before delivery.
 *
 * Arguments:
 * * purchase - Attempt whose conditions must still hold at the current lifecycle stage.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/validate_purchase(datum/dynamic_purchase/purchase)
	var/datum/dynamic_context/paradox_clone/context = purchase.context
	return (context.target?.resolve() in find_clone_candidates())

/**
 * Resolve the stored reference for the clone assignment.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/create_execute_args(datum/dynamic_purchase/purchase)
	var/datum/dynamic_context/paradox_clone/context = purchase.context
	return list(context.target.resolve())

/**
 * Defer body creation until the original is available to the assignment hook.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/prepare_for_role(datum/mind/candidate)
	return TRUE // assign_role creates the body.

/**
 * Copy the original, transfer the volunteer and link the clone to its counterpart.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * good_version - Original character selected before the poll.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/assign_role(datum/mind/candidate, mob/living/carbon/human/good_version)
	var/mob/living/carbon/human/bad_version = good_version.make_full_human_copy(find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = FALSE))
	candidate.transfer_to(bad_version, force_key_move = TRUE)

	var/datum/antagonist/paradox_clone/antag = candidate.add_antag_datum(/datum/antagonist/paradox_clone)
	antag?.setup_clone(good_version.mind)

	playsound(bad_version, 'sound/items/weapons/zapbang.ogg', 30, TRUE)
	bad_version.put_in_hands(new /obj/item/storage/toolbox/mechanical()) //so they dont get stuck in maints

/**
 * Pick an eligible original, returning null when the candidate pool is empty.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/proc/find_clone()
	var/list/possible_targets = find_clone_candidates()
	if(length(possible_targets))
		return pick(possible_targets)
	return null

/**
 * Find connected human crew with minds who are neither unconscious nor critical.
 */
/datum/dynamic_ruleset/midround/from_ghosts/paradox_clone/proc/find_clone_candidates()
	var/list/possible_targets = list()

	for(var/mob/living/carbon/human/player in GLOB.player_list)
		if(!player.client || !player.mind || IS_UNCONSCIOUS_OR_CRIT(player))
			continue
		if(!(player.mind.assigned_role.job_flags & JOB_CREW_MEMBER))
			continue
		possible_targets += player

	return possible_targets

/**
 * Recruits a voidwalker for a space map.
 *
 * The role needs a space spawn and the void template.
 */
/datum/dynamic_ruleset/midround/from_ghosts/voidwalker
	name = "Voidwalker"
	config_tag = "Voidwalker"
	cost = 15
	preview_antag_datum = /datum/antagonist/voidwalker

	midround_type = LIGHT_MIDROUND
	pref_flag = ROLE_VOIDWALKER
	ruleset_flags = RULESET_INVADER

	weight = 5
	min_pop = 40 // Ensures there's a lot of people near windows
	ruleset_lazy_templates = list(LAZY_TEMPLATE_KEY_VOIDWALKER_VOID)
	signup_atom_appearance = /obj/item/clothing/head/helmet/skull/cosmic

/**
 * Require a nonplanetary map with a valid space spawn.
 */
/datum/dynamic_ruleset/midround/from_ghosts/voidwalker/can_be_selected()
	return ..() && !SSmapping.is_planetary() && !isnull(find_space_spawn())

/**
 * Create the volunteer's voidwalker body.
 */
/datum/dynamic_ruleset/midround/from_ghosts/voidwalker/create_ruleset_body()
	return new /mob/living/basic/voidwalker

/**
 * Grant the voidwalker role and move the player to a space spawn.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/voidwalker/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/voidwalker)
	candidate.current.forceMove(find_space_spawn())
	playsound(candidate.current, 'sound/effects/magic/ethereal_exit.ogg', 50, TRUE, -1)

/**
 * Recruits fugitives and schedules their pursuers.
 *
 * Roster limits and story choices belong to the individual escape attempt.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives
	name = "Fugitive"
	config_tag = "Fugitives"
	// Hunters and their round-end scoring still share a single pursuit across the round.
	repeatable = FALSE
	purchase_strategy = /datum/dynamic_purchase_strategy/group
	cost = 20
	preview_antag_datum = /datum/antagonist/fugitive
	midround_type = LIGHT_MIDROUND
	pref_flag = ROLE_FUGITIVE
	ruleset_flags = RULESET_INVADER|RULESET_ADMIN_CONFIGURABLE
	weight = 3
	min_pop = 20
	max_antag_cap = 4
	min_antag_cap = 3
	signup_atom_appearance = /obj/item/card/id/advanced/prisoner
	context_type = /datum/dynamic_context/fugitives

/**
 * Require a nonplanetary map and a suitable maintenance spawn.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/can_be_selected()
	return ..() && !SSmapping.is_planetary() && !isnull(find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = FALSE))

/**
 * Poll ghosts and optionally select the solo fugitive scenario.
 *
 * An explicit roster override takes precedence over the solo roll.
 *
 * Arguments:
 * * purchase - Funded attempt that holds its reservation during recruitment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/collect_candidates(datum/dynamic_purchase/purchase)
	. = ..()
	if(!purchase.cap_override && (length(.) <= 1 || prob(30 - (length(.) * 2))))
		purchase.cap_override = 1

/**
 * Create the team and supply its leader, story context and shared arrival turf.
 *
 * Arguments:
 * * purchase - Purchase supplying the roster and any shared execution state.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/create_execute_args(datum/dynamic_purchase/purchase)
	purchase.team = new /datum/team/fugitive()
	return list(
		purchase.team,
		purchase.selected_minds[1],
		purchase.context,
		find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = FALSE),
	)

/// Admin choice to draw a story during fugitive deployment.
#define RANDOM_BACKSTORY "Random"

/**
 * Collect optional fugitive and hunter stories for one admin request.
 *
 * Arguments:
 * * admin - Administrator choosing settings for this attempt.
 * * purchase - Pending purchase that owns the configuration choices.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/configure_ruleset(mob/admin, datum/dynamic_purchase/purchase)
	var/datum/dynamic_context/fugitives/context = purchase.context
	var/list/fugitive_backstories = list(
		FUGITIVE_BACKSTORY_CULTIST,
		FUGITIVE_BACKSTORY_INVISIBLE,
		FUGITIVE_BACKSTORY_PRISONER,
		FUGITIVE_BACKSTORY_SYNTH,
		FUGITIVE_BACKSTORY_WALDO,
		RANDOM_BACKSTORY,
		RULESET_CONFIG_CANCEL,
	)
	var/list/hunter_backstories = list(
		HUNTER_PACK_BOUNTY,
		HUNTER_PACK_COPS,
		HUNTER_PACK_MI13,
		HUNTER_PACK_PSYKER,
		HUNTER_PACK_RUSSIAN,
		RANDOM_BACKSTORY,
		RULESET_CONFIG_CANCEL,
	)

	var/picked_fugitive_backstory = tgui_input_list(admin, "Select a fugitive backstory", "Fugitive Backstory", fugitive_backstories)
	if(!picked_fugitive_backstory || picked_fugitive_backstory == RULESET_CONFIG_CANCEL)
		return RULESET_CONFIG_CANCEL
	if(picked_fugitive_backstory != RANDOM_BACKSTORY)
		context.fugitive_backstory = picked_fugitive_backstory

	var/picked_hunter_backstory = tgui_input_list(admin, "Select a hunter backstory", "Hunter Backstory", hunter_backstories)
	if(!picked_hunter_backstory || picked_hunter_backstory == RULESET_CONFIG_CANCEL)
		return RULESET_CONFIG_CANCEL
	if(picked_hunter_backstory != RANDOM_BACKSTORY)
		context.hunter_backstory = picked_hunter_backstory

	return null

#undef RANDOM_BACKSTORY

/**
 * Choose unset stories for the final roster and schedule pursuit after deployment.
 *
 * Arguments:
 * * purchase - Prepared purchase that records successful assignments.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/execute(datum/dynamic_purchase/purchase)
	var/datum/dynamic_context/fugitives/context = purchase.context
	if(length(purchase.selected_minds) == 1)
		context.fugitive_backstory ||= pick(
			FUGITIVE_BACKSTORY_INVISIBLE,
			FUGITIVE_BACKSTORY_WALDO,
		)
	else
		context.fugitive_backstory ||= pick(
			FUGITIVE_BACKSTORY_CULTIST,
			FUGITIVE_BACKSTORY_PRISONER,
			FUGITIVE_BACKSTORY_SYNTH,
		)

	context.hunter_backstory ||= pick(
		HUNTER_PACK_COPS,
		HUNTER_PACK_RUSSIAN,
		HUNTER_PACK_BOUNTY,
		HUNTER_PACK_PSYKER,
		HUNTER_PACK_MI13,
	)
	. = ..()
	if(.)
		addtimer(CALLBACK(src, PROC_REF(check_spawn_hunters), context.hunter_backstory, 10 MINUTES), 1 MINUTES)

/**
 * Move a volunteer to the team spawn and equip them for the selected story.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 * * team - Team shared by this purchase's members.
 * * leader - Mind chosen to lead this fugitive group.
 * * context - Story choices for this group.
 * * team_spawn - Common arrival turf for the fugitives.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/assign_role(
	datum/mind/candidate,
	datum/team/fugitive/team,
	datum/mind/leader,
	datum/dynamic_context/fugitives/context,
	turf/team_spawn,
)
	candidate.current.forceMove(team_spawn)
	if(!equip_fugitive(candidate.current, team, context.fugitive_backstory))
		return
	if(candidate == leader)
		equip_fugitive_leader(candidate.current, context.fugitive_backstory)
	playsound(candidate.current, 'sound/items/weapons/emitter.ogg', 50, TRUE)

/**
 * Grant the fugitive role and outfit the character for the escape scenario.
 *
 * Returns FALSE if the team assignment fails.
 *
 * Arguments:
 * * fugitive - Character receiving the equipment.
 * * team - Team shared by this purchase's members.
 * * fugitive_backstory - Story used to choose the outfit and supplies.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/proc/equip_fugitive(
	mob/living/carbon/human/fugitive,
	datum/team/fugitive/team,
	fugitive_backstory,
)
	fugitive.set_species(/datum/species/human)
	randomize_human_normie(fugitive)

	var/datum/antagonist/fugitive/antag = new()
	antag.backstory = fugitive_backstory
	if(!fugitive.mind.add_antag_datum(antag, team))
		return FALSE
	// Should really datumize this at some point
	switch(fugitive_backstory)
		if(FUGITIVE_BACKSTORY_PRISONER)
			fugitive.equipOutfit(/datum/outfit/prisoner)
		if(FUGITIVE_BACKSTORY_CULTIST)
			fugitive.equipOutfit(/datum/outfit/yalp_cultist)
		if(FUGITIVE_BACKSTORY_WALDO)
			fugitive.equipOutfit(/datum/outfit/waldo)
		if(FUGITIVE_BACKSTORY_SYNTH)
			fugitive.equipOutfit(/datum/outfit/synthetic)
		if(FUGITIVE_BACKSTORY_INVISIBLE)
			fugitive.equipOutfit(/datum/outfit/invisible_man)
	return TRUE

/**
 * Give the leader tools and any supplies specific to the story.
 *
 * Arguments:
 * * fugitive - Character receiving the equipment.
 * * fugitive_backstory - Story used to choose the outfit and supplies.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/proc/equip_fugitive_leader(mob/living/carbon/human/fugitive, fugitive_backstory)
	var/turf/leader_turf = get_turf(fugitive)
	var/obj/item/storage/toolbox/mechanical/toolbox = new(leader_turf)
	fugitive.put_in_hands(toolbox)

	switch(fugitive_backstory)
		if(FUGITIVE_BACKSTORY_SYNTH)
			new /obj/item/choice_beacon/augments(leader_turf)
			new /obj/item/autosurgeon(leader_turf)

/**
 * Check the pursuit countdown and shuttle state.
 *
 * Schedules another check or starts recruitment early when evacuation begins.
 *
 * Arguments:
 * * hunter_backstory - Hunter group chosen when the fugitives arrived.
 * * remaining_time - Time left before recruitment in deciseconds.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/proc/check_spawn_hunters(hunter_backstory, remaining_time)
	//if the emergency shuttle has been called, spawn hunters now to give them a chance
	if(remaining_time == 0 || !EMERGENCY_IDLE_OR_RECALLED)
		spawn_hunters(hunter_backstory)
		return
	addtimer(CALLBACK(src, PROC_REF(check_spawn_hunters), hunter_backstory, remaining_time - 1 MINUTES), 1 MINUTES)

/**
 * Poll hunters and load the ship for the chosen pursuit story.
 *
 * Unfilled crew positions remain available through ghost spawners.
 *
 * Arguments:
 * * hunter_backstory - Hunter group chosen when the fugitives arrived.
 */
/datum/dynamic_ruleset/midround/from_ghosts/fugitives/proc/spawn_hunters(hunter_backstory)
	var/list/candidates = SSpolling.poll_ghost_candidates("Do you wish to be considered for a group of [span_notice(hunter_backstory)]?", check_jobban = list(ROLE_FUGITIVE_HUNTER, ROLE_SYNDICATE), alert_pic = /obj/machinery/sleeper, role_name_text = hunter_backstory)
	shuffle_inplace(candidates)

	var/datum/map_template/shuttle/hunter/ship
	switch(hunter_backstory)
		if(HUNTER_PACK_COPS)
			ship = new /datum/map_template/shuttle/hunter/space_cop
		if(HUNTER_PACK_RUSSIAN)
			ship = new /datum/map_template/shuttle/hunter/russian
		if(HUNTER_PACK_BOUNTY)
			ship = new /datum/map_template/shuttle/hunter/bounty
		if(HUNTER_PACK_PSYKER)
			ship = new /datum/map_template/shuttle/hunter/psyker
		if(HUNTER_PACK_MI13)
			ship = new/datum/map_template/shuttle/hunter/mi13_foodtruck

	var/x = rand(TRANSITIONEDGE, world.maxx - TRANSITIONEDGE - ship.width)
	var/y = rand(TRANSITIONEDGE, world.maxy - TRANSITIONEDGE - ship.height)
	var/z = SSmapping.empty_space.z_value
	var/turf/placement_turf = locate(x, y ,z)
	if(!placement_turf)
		CRASH("Fugitive Hunters (Created from fugitive event) found no turf to load in")
	if(!ship.load(placement_turf))
		CRASH("Loading [hunter_backstory] ship failed!")

	for(var/turf/shuttle_turf in ship.get_affected_turfs(placement_turf))
		for(var/obj/effect/mob_spawn/ghost_role/human/fugitive/spawner in shuttle_turf)
			if(length(candidates))
				var/mob/our_candidate = candidates[1]
				var/mob/spawned_mob = spawner.create_from_ghost(our_candidate)
				candidates -= our_candidate
				notify_ghosts(
					"[spawner.prompt_name] has awoken: [spawned_mob]!",
					source = spawned_mob,
					header = "Come look!",
				)
			else
				notify_ghosts(
					"[spawner.prompt_name] spawner has been created!",
					source = spawner,
					header = "Spawn Here!",
				)

	var/list/announcement_text_list = list()
	var/announcement_title = ""
	switch(hunter_backstory)
		if(HUNTER_PACK_COPS)
			announcement_text_list += "Внимание, экипаж [station_name()], это межгалактическая полиция Космопола. Сообщается, что на вашей станции нашел убежище разыскиваемый преступник."
			announcement_text_list += "У нас есть ордер от департамента защиты вашего сектора на проведение задержания. Офицеры направлены к вам."
			announcement_text_list += "Мы требуем вашего сотрудничества в привлечении этого преступника к ответственности."
			announcement_title += "Командование Космопола"
		if(HUNTER_PACK_RUSSIAN)
			announcement_text_list += "Zdraviya zhelaju, экипаж [station_name()]. Мы направляемся к вашей станции."
			announcement_text_list += "На вашем борту находится преступник. Мы его арестуем и вернём в ГУЛАГ. Хорошо, да?"
			announcement_title += "Разыскной шаттл НКВД КССП"
		if(HUNTER_PACK_BOUNTY)
			announcement_text_list += "[station_name()]. Одна из наших \"голов\" объявилась на вашей станции. Мы скоро прибудем, чтобы забрать её."
			announcement_text_list += "Быстро всё сделаем и улетим. Не хотите проблем - катитесь к чёрту с нашей дороги."
			announcement_title += "Незарегистрированный сигнал"
		if(HUNTER_PACK_PSYKER)
			announcement_text_list += "ЭЙ, ВЫ НАС СЛЫШИТЕ? Мы уже на подлёте к вашей станции! У вас там гад, настоящий отпетый негодяй! Мы его должны арестовать!"
			announcement_text_list += "Кстати, мы ещё и гадаем прямо у входа. Можете направлять к нам своих клиентов, если у них есть деньги."
			announcement_title += "Шаттл гадания и развлечений"
		if(HUNTER_PACK_MI13)
			announcement_text_list += "Обнаружено несанкционированное проникновение в сеть мониторинга экипажа. Центральное командование уведомлено."
			announcement_text_list += "Любые проявления подозрительной активности или подозрительных лиц следует немедленно сообщать в местную службу безопасности."
			announcement_title += "Нанотрейзен: контрмеры электронному вторжению"

	if(!length(announcement_text_list))
		announcement_text_list += "Обнаружен неопознанный шаттл вблизи станции."
		stack_trace("Fugitive hunter announcement was unable to generate an announcement text based on backstory: [hunter_backstory]")

	if(!length(announcement_title))
		announcement_title += "Неизвестный сигнал"
		stack_trace("Fugitive hunter announcement was unable to generate an announcement title based on backstory: [hunter_backstory]")

	priority_announce(jointext(announcement_text_list, " "), announcement_title)

/**
 * Recruits a morph in maintenance.
 *
 * The role uses a dedicated creature body.
 */
/datum/dynamic_ruleset/midround/from_ghosts/morph
	name = "Morph"
	config_tag = "Morph"
	cost = 15
	delivery_type = /datum/antagonist/morph
	midround_type = LIGHT_MIDROUND
	candidate_role = "Morphling"
	jobban_flag = ROLE_ALIEN
	ruleset_flags = RULESET_INVADER
	weight = 0
	signup_atom_appearance = /mob/living/basic/morph

/**
 * Require a suitable maintenance location.
 */
/datum/dynamic_ruleset/midround/from_ghosts/morph/can_be_selected()
	return ..() && !isnull(find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = FALSE))

/**
 * Create a morph at the chosen maintenance spawn.
 */
/datum/dynamic_ruleset/midround/from_ghosts/morph/create_ruleset_body()
	return new /mob/living/basic/morph(find_maintenance_spawn(atmos_sensitive = TRUE, require_darkness = FALSE))

/**
 * Grant the volunteer the morph antagonist datum.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/morph/assign_role(datum/mind/candidate)
	candidate.set_assigned_role(SSjob.get_job_type(/datum/job/morph))
	candidate.add_antag_datum(/datum/antagonist/morph)

/**
 * Recruits a slaughter demon that starts phased out.
 *
 * The demon body grants the role on initialization.
 */
/datum/dynamic_ruleset/midround/from_ghosts/slaughter_demon
	name = "Slaughter Demon"
	config_tag = "Slaughter Demon"
	cost = 25
	repeatable = FALSE
	candidate_role = "Slaughter Demon"
	delivery_type = /datum/antagonist/slaughter
	midround_type = HEAVY_MIDROUND
	jobban_flag = ROLE_SENTIENCE
	ruleset_flags = RULESET_INVADER
	weight = 0
	min_pop = 20
	signup_atom_appearance = /mob/living/basic/demon/slaughter

/**
 * Require a suitable space spawn for the phased demon.
 */
/datum/dynamic_ruleset/midround/from_ghosts/slaughter_demon/can_be_selected()
	return ..() && !isnull(find_space_spawn())

/**
 * Create the demon and its phased container at the same location.
 */
/datum/dynamic_ruleset/midround/from_ghosts/slaughter_demon/create_ruleset_body()
	var/turf/spawnloc = find_space_spawn()
	. = new /mob/living/basic/demon/slaughter(spawnloc)
	new /obj/effect/dummy/phased_mob/blood(spawnloc, .)

/**
 * Leave role initialization to the demon body.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/slaughter_demon/assign_role(datum/mind/candidate)
	return // handled by new() entirely

/**
 * Selects existing living characters for midround roles.
 *
 * Job restrictions, current antagonist status and character signals can veto selection.
 */
/datum/dynamic_ruleset/midround/from_living
	repeatable = TRUE

/**
 * Return a snapshot of living players for filtering.
 *
 * Arguments:
 * * purchase - Funded attempt that holds its reservation during recruitment.
 */
/datum/dynamic_ruleset/midround/from_living/collect_candidates(datum/dynamic_purchase/purchase)
	return GLOB.alive_player_list.Copy()

/**
 * Check the character's mind, job, existing roles and temporary body restrictions.
 *
 * A character signal can block the roll after the standard checks pass.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/midround/from_living/is_valid_candidate(mob/candidate, client/candidate_client)
	if(candidate.stat == DEAD || isnull(candidate.mind))
		return FALSE

	// only pick members of the crew
	if(!job_check(candidate))
		return FALSE

	if(!antag_check(candidate))
		return FALSE

	return can_roll_midround(candidate) && ..()

/**
 * Require an eligible crew job outside the ruleset blacklist.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 */
/datum/dynamic_ruleset/midround/from_living/proc/job_check(mob/candidate)
	if(!(candidate.mind.assigned_role?.job_flags & JOB_CREW_MEMBER))
		return FALSE
	if(candidate.mind.assigned_role.title in get_blacklisted_roles())
		return FALSE
	return TRUE

/**
 * Exclude characters who are already antagonists.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 */
/datum/dynamic_ruleset/midround/from_living/proc/antag_check(mob/candidate)
	return !candidate.is_antag()

/**
 * Recruits a traitor from living crew.
 *
 * The selected player retains their current body and job.
 */
/datum/dynamic_ruleset/midround/from_living/traitor
	name = "Traitor"
	config_tag = "Midround Traitor"
	cost = 10
	preview_antag_datum = /datum/antagonist/traitor
	midround_type = LIGHT_MIDROUND
	false_alarm_able = TRUE
	pref_flag = ROLE_SLEEPER_AGENT
	jobban_flag = ROLE_TRAITOR
	weight = 10
	min_pop = 3
	blacklisted_roles = list(
		JOB_HEAD_OF_PERSONNEL,
	)

/**
 * Add the traitor role to the selected crew member.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_living/traitor/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/traitor)

/**
 * Announce a communications intrusion without assigning a traitor.
 */
/datum/dynamic_ruleset/midround/from_living/traitor/false_alarm()
	priority_announce(
		"Внимание, экипаж! Похоже, кто‑то на вашей станции захватил системы связи и транслирует неизвестный сигнал.",
		"[command_name()] Высокоприоритетное обновление",
	)

/**
 * Selects a station AI for malfunction.
 *
 * The AI job check replaces the usual crew restrictions.
 */
/datum/dynamic_ruleset/midround/from_living/malf_ai
	name = "Malfunctioning AI"
	config_tag = "Midround Malfunctioning AI"
	cost = 30
	major_group = ROLE_MALF
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/malf_ai
	midround_type = HEAVY_MIDROUND
	pref_flag = ROLE_MALF_MIDROUND
	jobban_flag = ROLE_MALF
	ruleset_flags = RULESET_HIGH_IMPACT
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 3,
	)
	min_pop = 30

/**
 * Allow the AI position through the default silicon exclusions.
 */
/datum/dynamic_ruleset/midround/from_living/malf_ai/get_always_blacklisted_roles()
	return list()

/**
 * Require the candidate to hold an AI job.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 */
/datum/dynamic_ruleset/midround/from_living/malf_ai/job_check(mob/candidate)
	return istype(candidate.mind.assigned_role, /datum/job/ai)

/**
 * Grant malfunction and occasionally trigger an ion law scramble.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_living/malf_ai/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/malf_ai)
	if(!prob(33) || !isAI(candidate.current))
		return
	priority_announce("Вблизи станции обнаружена ионная буря. Пожалуйста, проверьте всё оборудование, управляемое ИИ, на наличие ошибок.", "Обнаружена аномалия", ANNOUNCER_IONSTORM)
	var/mob/living/silicon/new_malf_ai = candidate.current
	var/obj/machinery/ai_law_rack/base/rack = new_malf_ai.get_law_rack()
	rack?.scramble_ai_rack(
		base_ion_prob = 100,
		sub_ion_prob = 10,
		ion_limit = 1,
	)

/**
 * Exclude stations with the human AI trait.
 */
/datum/dynamic_ruleset/midround/from_living/malf_ai/can_be_selected()
	return ..() && !HAS_TRAIT(SSstation, STATION_TRAIT_HUMAN_AI)

/**
 * Selects a living crew member as a blob host.
 *
 * The purchase delivers an infection to the existing character.
 */
/datum/dynamic_ruleset/midround/from_living/blob
	name = "Blob Infection"
	config_tag = "Blob Infection"
	cost = 40
	major_group = ROLE_BLOB
	repeatable = FALSE
	preview_antag_datum = /datum/antagonist/blob/infection
	midround_type = HEAVY_MIDROUND
	pref_flag = ROLE_BLOB_INFECTION
	jobban_flag = ROLE_BLOB
	weight = alist(
		DYNAMIC_TIER_LOW = 0,
		DYNAMIC_TIER_LOWMEDIUM = 1,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 3,
	)
	min_pop = 30
	repeatable_weight_decrease = 3

/**
 * Grant the blob infection and notify observers.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_living/blob/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/blob/infection)
	notify_ghosts(
		"[candidate.current.real_name] has become a blob host!",
		source = candidate.current,
		header = "So Bulbous...",
	)

/**
 * Gives a living player an obsession through a brain trauma.
 *
 * Existing antagonists can qualify if they do not already have this role.
 */
/datum/dynamic_ruleset/midround/from_living/obsesed
	name = "Obsession"
	config_tag = "Midround Obsessed"
	cost = 5
	preview_antag_datum = /datum/antagonist/obsessed
	midround_type = LIGHT_MIDROUND
	pref_flag = ROLE_OBSESSED
	blacklisted_roles = list()
	weight = alist(
		DYNAMIC_TIER_LOW = 5,
		DYNAMIC_TIER_LOWMEDIUM = 5,
		DYNAMIC_TIER_MEDIUMHIGH = 3,
		DYNAMIC_TIER_HIGH = 1,
	)
	min_pop = 5

/**
 * Require a brain in addition to the living candidate checks.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 * * candidate_client - Client associated with the candidate during validation.
 */
/datum/dynamic_ruleset/midround/from_living/obsesed/is_valid_candidate(mob/candidate, client/candidate_client)
	return ..() && !!candidate.get_organ_by_type(/obj/item/organ/brain)

/**
 * Exclude only candidates who already have the obsession datum.
 *
 * Arguments:
 * * candidate - Player being evaluated for the role.
 */
/datum/dynamic_ruleset/midround/from_living/obsesed/antag_check(mob/candidate)
	// Obsessed is a special case, it can select other antag players
	return !candidate.mind.has_antag_datum(/datum/antagonist/obsessed)

/**
 * Grant Obsessed through the same role lifecycle used by admin assignments.
 *
 * Arguments:
 * * candidate - Selected mind for this assignment.
 */
/datum/dynamic_ruleset/midround/from_living/obsesed/assign_role(datum/mind/candidate)
	candidate.add_antag_datum(/datum/antagonist/obsessed)

/datum/dynamic_ruleset/midround/from_living/obsesed/notify_midround_recipient(datum/mind/recipient, mob/admin)
	notify_ghosts(
		"[recipient.current.real_name] has developed an obsession with someone!",
		source = recipient.current,
		header = "Love Can Bloom",
	)
	return ..()

/**
 * Prices the Shadow Demon ghost role in the core midround pool.
 *
 * The Shadow Demon module supplies its candidate checks, body creation and role assignment.
 */
/datum/dynamic_ruleset/midround/from_ghosts/shadow_demon
	cost = 25
