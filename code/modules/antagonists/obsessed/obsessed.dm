#define OBSESSED_OBJECTIVE_SPEND_TIME "spend_time"
#define OBSESSED_OBJECTIVE_POLAROID "polaroid"
#define OBSESSED_OBJECTIVE_HUG "hug"
#define OBSESSED_OBJECTIVE_HEIRLOOM "heirloom"
#define OBSESSED_OBJECTIVE_JEALOUS "jealous"

/datum/antagonist/obsessed
	name = "Obsessed"
	show_in_antagpanel = TRUE
	antagpanel_category = ANTAG_GROUP_CREW
	pref_flag = ROLE_OBSESSED
	show_to_ghosts = TRUE
	antag_hud_name = "obsessed"
	show_name_in_check_antagonists = TRUE
	roundend_category = "Одержимые"
	antag_flags = ANTAG_SKIP_GLOBAL_LIST
	suicide_cry = "FOR MY LOVE!!"
	preview_outfit = /datum/outfit/obsessed
	hardcore_random_bonus = TRUE
	stinger_sound = 'sound/music/antag/creepalert.ogg'
	/// How many objectives should be generated
	var/objectives_to_generate = 3
	/// Character targeted by this role's objectives and psychological effects.
	var/mob/living/obsession
	/// Brain trauma tracking the effects of this obsession.
	var/datum/brain_trauma/special/obsessed/trauma

/datum/antagonist/obsessed/can_be_owned(datum/mind/new_owner)
	return ..() && new_owner.current?.get_organ_by_type(/obj/item/organ/brain) // gotta have a brain to be obsessed!

/datum/antagonist/obsessed/on_gain()
	// A mind returning to an affected body inherits its existing tasks and progress.
	if(trauma)
		for(var/datum/objective/objective as anything in objectives)
			objective.owner = owner
		return ..()

	var/mob/living/target = obsession || find_obsession()
	var/obj/item/organ/brain/brain = owner.current?.get_organ_by_type(__IMPLIED_TYPE__)
	if(QDELETED(target) || !target.mind || !brain || brain.owner != owner.current)
		qdel(src)
		return

	set_obsession(target)
	trauma = brain.brain_gain_trauma(/datum/brain_trauma/special/obsessed)
	if(QDELETED(trauma))
		qdel(src)
		return

	log_game("[key_name(owner)] has developed an obsession with [key_name(obsession)].")
	return ..()

/**
 * Bind eye contact and deletion signals to the current target.
 *
 * Arguments:
 * * target - Character selected by the administrator or the role.
 */
/datum/antagonist/obsessed/proc/set_obsession(mob/living/target)
	PRIVATE_PROC(TRUE)
	if(trauma && obsession)
		UnregisterSignal(obsession, list(COMSIG_MOB_EYECONTACT, COMSIG_QDELETING))
	obsession = target
	RegisterSignal(obsession, COMSIG_MOB_EYECONTACT, PROC_REF(stare))
	RegisterSignal(obsession, COMSIG_QDELETING, PROC_REF(on_target_deleted))

/// Stop proximity effects when the target body disappears.
/datum/antagonist/obsessed/proc/on_target_deleted(datum/source)
	SIGNAL_HANDLER
	obsession = null
	if(trauma)
		trauma.viewing = FALSE

/// Warn the target when they return the obsessed character's stare.
/datum/antagonist/obsessed/proc/stare(datum/source, mob/living/examining_mob, triggering_examiner)
	SIGNAL_HANDLER

	if(examining_mob != owner?.current || !triggering_examiner || prob(50))
		return

	addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(to_chat), obsession, span_warning("Вы замечаете, что [examining_mob] пристально смотрит на вас..."), 3))
	return COMSIG_BLOCK_EYECONTACT

/**
 * Pick a living crew member, preferring jobs associated with the owner's traits.
 *
 * Arguments:
 * * blacklist - Minds leaving the round that must not become targets.
 */
/datum/antagonist/obsessed/proc/find_obsession(list/blacklist)
	PRIVATE_PROC(TRUE)
	var/list/generic_pool = list()
	var/list/special_pool = list()

	var/static/list/trait_obsessions = list(
		JOB_MIME = TRAIT_MIME_FAN,
		JOB_CLOWN = TRAIT_CLOWN_ENJOYER,
		JOB_CHAPLAIN = TRAIT_SPIRITUAL,
	)

	for(var/datum/mind/crewmember as anything in get_crewmember_minds())
		if(crewmember in blacklist)
			continue
		if(!ishuman(crewmember.current) || crewmember.current.stat == DEAD || crewmember == owner || !GET_CLIENT(crewmember.current))
			continue

		var/job = crewmember.assigned_role?.title
		if(trait_obsessions[job] && HAS_MIND_TRAIT(owner.current, trait_obsessions[job]))
			special_pool += crewmember.current

		generic_pool += crewmember.current

	if(length(special_pool))
		return pick(special_pool)

	if(length(generic_pool))
		return pick(generic_pool)

	return null

/// Replace the departing target and all linked objectives together, or end the obsession.
/datum/antagonist/obsessed/replace_unavailable_objectives(datum/mind/old_target)
	if(QDELETED(trauma) || obsession?.mind != old_target)
		return FALSE

	var/list/blacklist = list(old_target)
	var/mob/living/new_obsession = find_obsession(blacklist)
	QDEL_LIST(objectives)
	if(!new_obsession)
		to_chat(owner, span_userdanger("Ваш объект одержимости покинул раунд. Нового найти не удалось. Задания отменены, одержимость прекращается."))
		qdel(trauma)
		return TRUE

	set_obsession(new_obsession)
	trauma.reset_progress()
	if(give_objectives)
		forge_objectives(blacklist)
	to_chat(owner, span_userdanger("Ваш объект одержимости покинул раунд. Теперь вы одержимы [obsession.declent_ru(INSTRUMENTAL)]. Все задания одержимости обновлены!"))
	log_game("[key_name(owner)] has changed their obsession from [key_name(old_target)] to [key_name(obsession)] after a cryo departure.")
	return TRUE

/// Dummy antag datum that will show the cured obsessed to admins
/datum/antagonist/former_obsessed
	name = "Former Obsessed"
	show_in_antagpanel = FALSE
	show_name_in_check_antagonists = TRUE
	antagpanel_category = ANTAG_GROUP_CREW
	show_in_roundend = FALSE
	antag_flags = ANTAG_FAKE|ANTAG_SKIP_GLOBAL_LIST
	silent = TRUE
	can_elimination_hijack = ELIMINATION_PREVENT
	ui_name = null

#define RANDOM_TARGET "Рандом" // BANDASTATION ADD

/datum/antagonist/obsessed/admin_add(datum/mind/new_owner, mob/admin)
	var/mob/living/carbon/recipient = new_owner.current
	if(!istype(recipient))
		to_chat(admin, "[roundend_category] come from a brain trauma, so they need to at least be a carbon!")
		return
	if(!recipient.get_organ_by_type(/obj/item/organ/brain)) // If only I had a brain
		to_chat(admin, "[roundend_category] come from a brain trauma, so they need to HAVE A BRAIN.")
		return

	var/list/admin_pool = list(RANDOM_TARGET)
	for(var/mob/living/carbon/human/player in GLOB.player_list)
		if(!player.client || !player.mind || player == recipient)
			continue
		admin_pool += player

	var/picked = tgui_input_list(admin, "Выберите цель одержимости", "Выбор цели одержимости", admin_pool)
	if(!picked || QDELETED(src) || QDELETED(new_owner) || QDELETED(recipient))
		return
	if(!check_rights_for(admin?.client, R_ADMIN) || new_owner.current != recipient || !can_be_owned(new_owner))
		return
	if(picked != RANDOM_TARGET)
		var/mob/living/carbon/human/target = picked
		if(!istype(target) || QDELETED(target) || !(target in admin_pool))
			return
		if(!target.client || !target.mind || target == recipient)
			return
		obsession = target

	new_owner.add_antag_datum(src)
	if(QDELETED(src) || !owner)
		to_chat(admin, span_warning("Could not assign [name]. No valid target or trauma was available."))
		return
	message_admins("[key_name_admin(admin)] made [key_name_admin(new_owner)] into [name].")
	log_admin("[key_name(admin)] made [key_name(new_owner)] into [name].")

#undef RANDOM_TARGET // BANDASTATION ADD

/datum/antagonist/obsessed/greet()
	play_stinger()
	owner.announce_objectives()

/datum/antagonist/obsessed/Destroy()
	QDEL_NULL(trauma)
	QDEL_LIST(objectives)
	obsession = null
	return ..()

/datum/antagonist/obsessed/get_preview_icon()
	var/datum/universal_icon/obsessed_icon = render_preview_outfit(preview_outfit)
	var/datum/universal_icon/blood_icon = uni_icon('icons/effects/blood.dmi', "uniformblood")
	blood_icon.blend_color(BLOOD_COLOR_RED, ICON_MULTIPLY)
	obsessed_icon.blend_icon(blood_icon, ICON_OVERLAY)

	var/datum/universal_icon/final_icon = finish_preview_icon(obsessed_icon)

	final_icon.blend_icon(
		uni_icon('icons/ui/antags/obsessed.dmi', "obsession"),
		ICON_OVERLAY,
		ANTAGONIST_PREVIEW_ICON_SIZE - 30,
		20,
	)

	return final_icon

/datum/outfit/obsessed
	name = "Obsessed (Preview only)"

	uniform = /obj/item/clothing/under/misc/overalls
	gloves = /obj/item/clothing/gloves/latex
	mask = /obj/item/clothing/mask/surgical
	neck = /obj/item/camera
	suit = /obj/item/clothing/suit/apron
	shoes = /obj/item/clothing/shoes/sneakers/black

/datum/outfit/obsessed/post_equip(mob/living/carbon/human/H)
	for(var/obj/item/carried_item in H.get_equipped_items(INCLUDE_POCKETS | INCLUDE_ACCESSORIES))
		carried_item.add_mob_blood(H)//Oh yes, there will be blood...
	H.regenerate_icons()

/**
 * Generate the complete objective set only once per target.
 *
 * Arguments:
 * * blacklist - Departing minds excluded from secondary targets during a replacement.
 */
/datum/antagonist/obsessed/forge_objectives(list/blacklist)
	var/datum/mind/obsession_mind = obsession?.mind
	if(!obsession_mind || length(objectives))
		return

	var/list/objectives_left = list(OBSESSED_OBJECTIVE_SPEND_TIME, OBSESSED_OBJECTIVE_POLAROID, OBSESSED_OBJECTIVE_HUG)
	var/datum/objective/assassinate/obsessed/kill = new
	kill.owner = owner
	kill.target = obsession_mind

	if(obsession_mind.current?.has_quirk(/datum/quirk/item_quirk/family_heirloom))
		objectives_left += OBSESSED_OBJECTIVE_HEIRLOOM

	// If they have no coworkers, jealousy will pick someone else on the station. This will never be a free objective.
	if(!is_captain_job(obsession_mind.assigned_role))
		objectives_left += OBSESSED_OBJECTIVE_JEALOUS

	for(var/i in 1 to objectives_to_generate)
		var/chosen_objective = pick_n_take(objectives_left)
		switch(chosen_objective)
			if(OBSESSED_OBJECTIVE_SPEND_TIME)
				var/datum/objective/spendtime/spendtime = new
				spendtime.owner = owner
				spendtime.target = obsession_mind
				objectives += spendtime
			if(OBSESSED_OBJECTIVE_POLAROID)
				var/datum/objective/polaroid/polaroid = new
				polaroid.owner = owner
				polaroid.target = obsession_mind
				polaroid.obsession_weakref = WEAKREF(obsession_mind.current)
				objectives += polaroid
			if(OBSESSED_OBJECTIVE_HUG)
				var/datum/objective/hug/hug = new
				hug.owner = owner
				hug.target = obsession_mind
				objectives += hug
			if(OBSESSED_OBJECTIVE_HEIRLOOM)
				var/datum/objective/steal/heirloom_thief/heirloom_thief = new
				heirloom_thief.owner = owner
				heirloom_thief.target = obsession_mind
				heirloom_thief.find_target()
				objectives += heirloom_thief
			if(OBSESSED_OBJECTIVE_JEALOUS)
				var/datum/objective/assassinate/jealous/jealous = new
				jealous.owner = owner
				jealous.obsessed_target = obsession_mind
				jealous.find_target(blacklist = blacklist) // BANDASTATION ADDITION
				objectives += jealous

	objectives += kill//finally add the assassinate last, because you'd have to complete it last to greentext.

	for(var/datum/objective/objective as anything in objectives)
		objective.update_explanation_text()

/datum/antagonist/obsessed/roundend_report_header()
	return span_header("Someone became obsessed!<br>")

/datum/antagonist/obsessed/roundend_report()
	var/list/report = list()

	if(!owner)
		CRASH("antagonist datum without owner")

	report += "<b>[printplayer(owner)]</b>"

	var/objectives_complete = TRUE
	if(objectives.len)
		report += printobjectives(objectives)
		for(var/datum/objective/objective in objectives)
			if(!objective.check_completion())
				objectives_complete = FALSE
				break
	if(trauma)
		if(trauma.total_time_creeping > 0)
			report += span_greentext("The [name] spent a total of [DisplayTimeText(trauma.total_time_creeping)] being near [obsession]!")
		else
			report += span_redtext("The [name] did not go near their obsession the entire round! That's extremely impressive!")
	else
		report += span_redtext("The [name] had no trauma attached to their antagonist ways! Either it bugged out or an admin incorrectly gave this good samaritan antag and it broke! You might as well show yourself!!")

	if(objectives.len == 0 || objectives_complete)
		report += "<span class='greentext big'>The [name] was successful!</span>"
	else
		report += "<span class='redtext big'>The [name] has failed!</span>"

	return report.Join("<br>")

//////////////////////////////////////////////////
///CREEPY objectives (few chosen per obsession)///
//////////////////////////////////////////////////

/datum/objective/assassinate/obsessed //just a creepy version of assassinate

/datum/objective/assassinate/obsessed/update_explanation_text()
	if(target?.current)
		explanation_text = "Убейте [target.name], [!target_role_type ? job_title_ru(target.assigned_role.title) : english_list(target.get_special_roles())]."
	else
		message_admins("WARNING! [ADMIN_LOOKUPFLW(owner)] obsessed objectives forged without an obsession!")
		explanation_text = "Free Objective"
		completed = TRUE

/datum/objective/assassinate/jealous //assassinate, but it changes the target to someone else in the previous target's department. cool, right?
	var/datum/mind/obsessed_target

/datum/objective/assassinate/jealous/update_explanation_text()
	..()
	if(target?.current && obsessed_target)
		explanation_text = "Убейте [target.name], коллегу [obsessed_target]."
	else
		explanation_text = "Free Objective"
		completed = TRUE

/datum/objective/assassinate/jealous/find_target(dupe_search_range, list/blacklist)
	if(is_unassigned_job(obsessed_target.assigned_role))
		return ..()

	var/list/viable_coworkers = list()
	var/list/all_coworkers = list()
	var/our_departments = obsessed_target.assigned_role.departments_bitflags
	for(var/datum/mind/crewmember as anything in get_crewmember_minds())
		if(crewmember in blacklist) // BANDASTATION ADDITION: exclude characters leaving the round.
			continue
		if(crewmember == obsessed_target || crewmember.has_antag_datum(/datum/antagonist/obsessed))
			continue // the jealousy target has to have a job, and not be the obsession or obsessed.

		if(our_departments & crewmember.assigned_role.departments_bitflags)
			viable_coworkers += crewmember
		all_coworkers += crewmember

	if(length(viable_coworkers)) // find someone in the same department
		target = pick(viable_coworkers)
	else if(length(all_coworkers)) // find someone who works on the station
		target = pick(all_coworkers)
	update_explanation_text()
	return target

/datum/objective/spendtime //spend some time around someone, handled by the obsessed trauma since that ticks
	name = "spendtime"
	var/timer = 0

/datum/objective/spendtime/update_explanation_text()
	if(!timer)
		timer = 5 MINUTES + pick(-60 SECONDS, 0)

	if(target?.current)
		explanation_text = "Проведите [DisplayTimeText(timer)] возле [target.name], пока они живы."
	else
		explanation_text = "Free Objective"
		completed = TRUE

/datum/objective/spendtime/check_completion()
	return timer <= 0 || completed

/datum/objective/hug//this objective isn't perfect. hugging the correct amount of times, then switching bodies, might fail the objective anyway. maybe i'll come back and fix this sometime.
	name = "hugs"
	var/hugs_needed = 0

/datum/objective/hug/update_explanation_text()
	if(!hugs_needed)
		hugs_needed = rand(4,6)
	if(target?.current)
		explanation_text = "Обнимите [target.name] [hugs_needed] раз, пока они живы."
	else
		explanation_text = "Free Objective"
		completed = TRUE

/datum/objective/hug/check_completion()
	return hugs_needed <= 0 || completed

/datum/objective/polaroid //take a picture of the target with you in it.
	name = "polaroid"
	/// Weakref to our obsession's original mob
	var/datum/weakref/obsession_weakref

/datum/objective/polaroid/update_explanation_text()
	if(target?.current)
		explanation_text = "Сделайте фото [target.name], пока они живы, и храните фотографию у себя."
	else
		explanation_text = "Free Objective"
		completed = TRUE

/datum/objective/polaroid/check_completion()
	for(var/obj/item/photo/photo in owner.current?.get_all_contents())
		if((obsession_weakref in photo.picture?.mobs_seen) && !(obsession_weakref in photo.picture?.dead_seen))
			return TRUE
	return FALSE


/datum/objective/steal/heirloom_thief //exactly what it sounds like, steal someone's heirloom.
	name = "heirloomthief"

/datum/objective/steal/heirloom_thief/update_explanation_text()
	if(steal_target)
		explanation_text = "Украдите семейную реликвию, [steal_target.declent_ru(NOMINATIVE)], которая чтится у [target.name]."
	else
		explanation_text = "Free Objective"
		completed = TRUE

/datum/objective/steal/heirloom_thief/find_target(dupe_search_range, list/blacklist)
	for(var/datum/quirk/item_quirk/family_heirloom/quirky in target?.current?.quirks)
		steal_target = quirky.heirloom?.resolve()
		RegisterSignal(steal_target, COMSIG_QDELETING, PROC_REF(steal_target_deleted))
		break

	update_explanation_text()
	return steal_target

/datum/objective/steal/heirloom_thief/check_completion()
	return (!isnull(steal_target) && (steal_target in owner.current?.get_all_contents())) || completed

/datum/objective/steal/heirloom_thief/proc/steal_target_deleted()
	SIGNAL_HANDLER
	steal_target = null // it's gone, and so are our hopes and dreams

#undef OBSESSED_OBJECTIVE_SPEND_TIME
#undef OBSESSED_OBJECTIVE_POLAROID
#undef OBSESSED_OBJECTIVE_HUG
#undef OBSESSED_OBJECTIVE_HEIRLOOM
#undef OBSESSED_OBJECTIVE_JEALOUS
