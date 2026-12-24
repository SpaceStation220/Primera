/datum/species/human/replicant/proc/on_death(mob/living/source)
	SIGNAL_HANDLER
	awaiting_revival = TRUE

/datum/species/human/replicant/proc/on_revive(mob/living/source, full_heal_flags)
	SIGNAL_HANDLER
	if(!awaiting_revival || source.stat == DEAD)
		return
	awaiting_revival = FALSE
	if(!(full_heal_flags & HEAL_ADMIN))
		source.mind?.recall_replicant_memory(source, "Пока к вам возвращается сознание, всплывает воспоминание.")

/datum/species/human/replicant/proc/on_replicant_dream(mob/living/carbon/source)
	SIGNAL_HANDLER
	if(source.stat == STABLE && source.IsSleeping() && prob(20))
		source.mind?.recall_replicant_memory(source, "Сквозь сон проступает знакомая картина.")

/datum/species/human/replicant/proc/on_replicant_mood(mob/living/carbon/source)
	SIGNAL_HANDLER
	var/stressed = source.mob_mood?.enabled && source.mob_mood.mood_level <= MOOD_LEVEL_SAD3
	if(under_severe_stress == stressed)
		return
	under_severe_stress = stressed
	if(stressed && source.stat == STABLE && !IS_UNCONSCIOUS(source) && prob(35))
		source.mind?.recall_replicant_memory(source, "На миг настоящее отступает, уступая место воспоминанию.")

/datum/species/human/replicant/proc/on_replicant_blackout(mob/living/carbon/source)
	SIGNAL_HANDLER
	// Sleep applies this trait before the status effect is visible to IsSleeping().
	if(HAS_TRAIT_FROM(source, TRAIT_KNOCKEDOUT, TRAIT_STATUS_EFFECT(/datum/status_effect/incapacitating/sleeping::id)))
		return
	if(!awaiting_revival && source.stat != DEAD && prob(30))
		source.mind?.recall_replicant_memory(source, "Перед тем как всё меркнет, вы вспоминаете…")

/// Never add private writing to a public memory, a dream pool or a visible message.
/datum/mind/proc/recall_replicant_memory(mob/living/source, prompt)
	if(!owns_replicant_dossier(source) || source.stat == DEAD || !COOLDOWN_FINISHED(src, replicant_memory_cooldown))
		return
	var/list/fragments = replicant_dossier["memories"]
	if(!length(fragments))
		return
	var/list/choices = length(fragments) > 1 ? (fragments - last_replicant_memory) : fragments
	last_replicant_memory = pick(choices)
	COOLDOWN_START(src, replicant_memory_cooldown, 5 MINUTES)
	to_chat(source.client, span_notice("[prompt]<br><i>«[html_encode(last_replicant_memory)]»</i>"), avoid_highlighting = TRUE)

// Movement modifiers can be shared. Only adjust the contribution for the current mover.
/datum/movespeed_modifier/bulky_drag/get_rp_speed(mob/mover)
	. = ..()
	// Dragging a prone person uses the same modifier and must remain unchanged.
	if(isobj(mover?.pulling) && is_species(mover, /datum/species/human/replicant))
		. *= 0.75

/datum/movespeed_modifier/human_carry/get_rp_speed(mob/mover)
	. = ..()
	if(is_species(mover, /datum/species/human/replicant))
		. *= 0.75

/datum/movespeed_modifier/damage_slowdown/get_rp_speed(mob/mover)
	. = ..()
	if(!is_species(mover, /datum/species/human/replicant))
		return
	// updatehealth uses the greater of injury and stamina loss. Stamina already has its own reduction.
	var/mob/living/carbon/human/human = mover
	var/injury = human.maxHealth - human.health
	var/fatigue = human.get_stamina_loss()
	if(injury > fatigue)
		. *= max(0.8, fatigue / injury)
