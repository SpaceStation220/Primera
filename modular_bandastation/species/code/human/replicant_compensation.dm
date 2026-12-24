#define REPLICANT_HARDCRIT_RESERVE 10
#define REPLICANT_CRIT_DAMAGE_FACTOR 0.8
#define REPLICANT_CRIT_BLEED_FACTOR 0.9
#define REPLICANT_CRIT_HUNGER_FACTOR 3

/datum/species/human/replicant
	/// One continuous episode can cross between soft and hard crit several times.
	var/compensating = FALSE

/datum/species/human/replicant/proc/setup_compensation(mob/living/carbon/human/human)
	RegisterSignal(human, COMSIG_MOB_STATCHANGE, PROC_REF(on_compensation_stat_change))
	if(human.stat == DEAD)
		return
	// Set the threshold before the first hit. A single hit can otherwise skip soft crit altogether.
	human.hardcrit_threshold -= REPLICANT_HARDCRIT_RESERVE
	if(human.health <= human.crit_threshold)
		// updatehealth also synchronizes the soft crit movement penalty.
		human.updatehealth()
		if(human.stat == SOFT_CRIT || human.stat == HARD_CRIT)
			set_compensation(human, TRUE)

/datum/species/human/replicant/proc/teardown_compensation(mob/living/carbon/human/human)
	UnregisterSignal(human, COMSIG_MOB_STATCHANGE)
	set_compensation(human, FALSE)
	human.remove_status_effect(/datum/status_effect/compensation_fatigue)
	if(human.stat == DEAD)
		return
	human.hardcrit_threshold += REPLICANT_HARDCRIT_RESERVE
	if(human.health <= human.crit_threshold)
		human.updatehealth()

/datum/species/human/replicant/proc/on_compensation_stat_change(mob/living/carbon/human/source, new_stat, old_stat)
	SIGNAL_HANDLER
	if(new_stat == DEAD)
		source.hardcrit_threshold += REPLICANT_HARDCRIT_RESERVE
		set_compensation(source, FALSE)
		source.remove_status_effect(/datum/status_effect/compensation_fatigue)
		return
	if(old_stat == DEAD)
		source.hardcrit_threshold -= REPLICANT_HARDCRIT_RESERVE
	// revive() temporarily sets HARD_CRIT even for a fully healed body.
	if(new_stat == SOFT_CRIT || new_stat == HARD_CRIT)
		if(source.health <= source.crit_threshold)
			set_compensation(source, TRUE)
	else if(compensating)
		set_compensation(source, FALSE)
		source.apply_status_effect(/datum/status_effect/compensation_fatigue)

/datum/species/human/replicant/proc/set_compensation(mob/living/carbon/human/human, enabled)
	if(compensating == enabled)
		return
	compensating = enabled
	// Bleeding wounds use this coefficient in both get_bleed_rate() and bleed().
	MODIFY_PHYSIOLOGY(human, PHYS_COEFF_BLEED, (enabled ? REPLICANT_CRIT_BLEED_FACTOR : 1 / REPLICANT_CRIT_BLEED_FACTOR))
	MODIFY_PHYSIOLOGY(human, OXY, (enabled ? REPLICANT_CRIT_DAMAGE_FACTOR : 1 / REPLICANT_CRIT_DAMAGE_FACTOR))
	MODIFY_PHYSIOLOGY(human, PHYS_COEFF_HUNGER_MOD, (enabled ? REPLICANT_CRIT_HUNGER_FACTOR : 1 / REPLICANT_CRIT_HUNGER_FACTOR))
	if(enabled)
		human.remove_status_effect(/datum/status_effect/compensation_fatigue)

/// Only ongoing damage to installed organic organs is buffered. Keep healing and absolute damage exact.
/mob/living/carbon/human/adjust_organ_loss(slot, amount, maximum, required_organ_flag = NONE)
	var/datum/species/human/replicant/species = dna?.species
	if(amount > 0 && istype(species) && species.compensating)
		var/obj/item/organ/organ = get_organ_slot(slot)
		if(organ && IS_ORGANIC_ORGAN(organ))
			amount *= REPLICANT_CRIT_DAMAGE_FACTOR
	return ..()

#undef REPLICANT_HARDCRIT_RESERVE
#undef REPLICANT_CRIT_DAMAGE_FACTOR
#undef REPLICANT_CRIT_BLEED_FACTOR
#undef REPLICANT_CRIT_HUNGER_FACTOR

/datum/status_effect/compensation_fatigue
	id = "compensation_fatigue"
	duration = 45 SECONDS
	tick_interval = STATUS_EFFECT_NO_TICK
	alert_type = null

/datum/status_effect/compensation_fatigue/on_apply()
	owner.add_movespeed_modifier(/datum/movespeed_modifier/compensation_fatigue)
	to_chat(owner, span_warning("Дышать становится легче, но ноги ещё подкашиваются от слабости."))
	return TRUE

/datum/status_effect/compensation_fatigue/on_remove()
	owner.remove_movespeed_modifier(/datum/movespeed_modifier/compensation_fatigue)

/datum/movespeed_modifier/compensation_fatigue
	multiplicative_slowdown = 0.3
	blacklisted_movetypes = FLYING | FLOATING
