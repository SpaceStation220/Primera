// Durability belongs to the organ, including after a transplant. Keep human names and sprites.
#define REPLICANT_ORGAN_STATS(base_organ) \
	maxHealth = base_organ::maxHealth * 6 / 5; \
	low_threshold = base_organ::low_threshold * 6 / 5; \
	high_threshold = base_organ::high_threshold * 6 / 5

/obj/item/organ/heart/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/heart)

/obj/item/organ/lungs/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/lungs)

/obj/item/organ/lungs/smoker_lungs/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/lungs/smoker_lungs)

/obj/item/organ/liver/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/liver)

/obj/item/organ/eyes/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/eyes)

/obj/item/organ/ears/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/ears)

/obj/item/organ/tongue/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/tongue)

/obj/item/organ/stomach/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/stomach)

/obj/item/organ/appendix/replicant
	REPLICANT_ORGAN_STATS(/obj/item/organ/appendix)

#undef REPLICANT_ORGAN_STATS

// Trauma, brain death and revival use absolute brain damage. Preserve that scale and the normal decay time.
/obj/item/organ/brain/replicant
	decay_factor = /obj/item/organ/brain::decay_factor * 6 / 5

/obj/item/organ/brain/replicant/apply_organ_damage(damage_amount, maximum = maxHealth, required_organ_flag = NONE, absolute = FALSE)
	if(!absolute && damage_amount > 0)
		damage_amount = damage_amount * 5 / 6
	return ..(damage_amount, maximum, required_organ_flag)

/// Setting a specific value (e.g. organ replacement or destruction) must still be exact.
/obj/item/organ/brain/replicant/set_organ_damage(damage_amount, required_organ_flag = NONE)
	return apply_organ_damage(damage_amount - damage, required_organ_flag = required_organ_flag, absolute = TRUE)

/obj/item/organ
	/// Donor tissue identifier. Do not copy it to blood traces, DNA features or the recipient.
	var/replicant_marking

/datum/species/human/replicant
	/// Used only to mark native tissue grown by this body after character creation.
	var/tissue_code

/// Only cloning carries the body's tissue code. Copying an appearance or a public DNA profile must not.
/datum/dna/proc/copy_for_cloning(datum/dna/new_dna, transfer_flags = COPY_DNA_SE|COPY_DNA_SPECIES)
	. = copy_dna(new_dna, transfer_flags)
	var/datum/species/human/replicant/original = species
	var/datum/species/human/replicant/replica = new_dna.species
	if(!istype(original) || !original.tissue_code || !istype(replica))
		return
	// Stored profiles have no holder. A newly grown body already has its organs after set_species().
	replica.tissue_code = original.tissue_code
	var/mob/living/carbon/body = new_dna.holder
	if(istype(body))
		replica.mark_native_organs(body.organs)

/datum/species/human/replicant/proc/mark_native_organs(list/organs)
	for(var/obj/item/organ/organ as anything in organs)
		if(organ.replicant_marking || !IS_ORGANIC_ORGAN(organ))
			continue
		if(organ.type == get_mutant_organ_type_for_slot(organ.slot) || organ.type == smoker_lungs)
			organ.replicant_marking = tissue_code

/// Regrowing a missing organ must never stamp an existing transplant with the recipient's code.
/datum/species/human/replicant/regenerate_organs(mob/living/carbon/organ_holder, datum/species/old_species, replace_current = TRUE, list/excluded_zones, visual_only = FALSE, replace_missing = TRUE)
	if(!tissue_code)
		return ..()
	var/list/existing = organ_holder.organs.Copy()
	. = ..()
	mark_native_organs(organ_holder.organs - existing)
