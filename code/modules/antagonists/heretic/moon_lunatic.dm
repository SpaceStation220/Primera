// A type of antagonist created by the moon ascension
/datum/antagonist/lunatic
	name = "\improper Лунатик"
	hijack_speed = 0
	antagpanel_category = ANTAG_GROUP_HORRORS
	show_in_antagpanel = FALSE
	suicide_cry = "СЛАВЬСЯ ПОСТАНОВЩИК!!"
	antag_moodlet = /datum/mood_event/heretics/lunatic
	antag_hud_name = "lunatic"
	can_assign_self_objectives = FALSE
	hardcore_random_bonus = FALSE
	// The mind of the ascended heretic who created us
	var/datum/mind/ascended_heretic
	// The body of the ascended heretic who created us
	var/mob/living/carbon/human/ascended_body
	// Actions granted by this datum, tracked for proper cleanup on body transfer
	var/datum/action/cooldown/lunatic_track/moon_track
	var/datum/action/cooldown/spell/touch/mansus_grasp/mad_touch

/datum/antagonist/lunatic/on_gain()
	owner.current.log_message("has become a Lunatic!", LOG_ATTACK, color="red")
	return ..()

/datum/antagonist/lunatic/forge_objectives()
	var/datum/objective/lunatic/lunatic_objective = locate() in objectives
	if(!lunatic_objective)
		lunatic_objective = new
		lunatic_objective.owner = owner
		objectives += lunatic_objective
	return lunatic_objective

/datum/antagonist/lunatic/on_removal()
	QDEL_NULL(moon_track)
	QDEL_NULL(mad_touch)
	owner?.current?.log_message("lost their Lunatic status!", LOG_ATTACK, color="red")
	return ..()

/// Runs when the moon heretic creates us, used to give the lunatic a master
/datum/antagonist/lunatic/proc/set_master(datum/mind/heretic_master, mob/living/carbon/human/heretic_body)
	src.ascended_heretic = heretic_master
	src.ascended_body = heretic_body

	var/datum/objective/lunatic/lunatic_objective = locate() in objectives
	if(lunatic_objective)
		lunatic_objective.master = heretic_master
		lunatic_objective.update_explanation_text()

	to_chat(owner, span_boldnotice("Разрушьте ложь, спасите правду, повинуясь вашему Постановщику - [heretic_master]!"))

/datum/antagonist/lunatic/apply_innate_effects(mob/living/mob_override)
	var/mob/living/our_mob = mob_override || owner.current
	handle_clown_mutation(our_mob, "Древнее знание, данное вам луной, позволило преодолеть свою клоунскую натуру, позволяя вам владеть оружием без вреда для себя.")
	our_mob.add_faction(FACTION_HERETIC)
	add_team_hud(our_mob, /datum/antagonist/lunatic)
	ADD_TRAIT(our_mob, TRAIT_MADNESS_IMMUNE, REF(src))
	if(!moon_track)
		moon_track = new(owner)
	if(!mad_touch)
		mad_touch = new(owner)
	mad_touch.Grant(our_mob)
	moon_track.Grant(our_mob)

/datum/antagonist/lunatic/remove_innate_effects(mob/living/mob_override)
	var/mob/living/our_mob = mob_override || owner.current
	handle_clown_mutation(our_mob, removing = FALSE)
	our_mob.remove_faction(FACTION_HERETIC)
	REMOVE_TRAIT(our_mob, TRAIT_MADNESS_IMMUNE, REF(src))
	mad_touch?.Remove(our_mob)
	moon_track?.Remove(our_mob)

// Mood event given to moon acolytes
/datum/mood_event/heretics/lunatic
	description = "ПРАВДА РАСКРЫТА, ЛОЖЬ УБИТА."
	mood_change = 10

/datum/objective/lunatic
	explanation_text = "Помогите вашему Постановщику. Если вы видите это сообщение, найдите в чате, кто это, и сообщите об этом"
	var/datum/mind/master
	// If the person with this objective is a lunatic master
	var/is_master = FALSE

/datum/objective/lunatic/update_explanation_text()
	. = ..()
	if(is_master)
		explanation_text = "Lead your lunatics to further your own goals!"
		return
	explanation_text = "Помогите вашему Постановщику - [master], не навредите вашим товарищам-лунатикам"

// Lunatic master
/datum/antagonist/lunatic/master
	name = "\improper Постановщик"
	antag_hud_name = "lunatic_master"

/datum/antagonist/lunatic/master/forge_objectives()
	var/datum/objective/lunatic/lunatic_objective = ..()
	lunatic_objective.is_master = TRUE
	lunatic_objective.update_explanation_text()

/datum/antagonist/lunatic/master/apply_innate_effects(mob/living/mob_override)
	var/mob/living/our_mob = mob_override || owner.current
	add_team_hud(our_mob, /datum/antagonist/lunatic)

/datum/antagonist/lunatic/master/remove_innate_effects(mob/living/mob_override)
	return
