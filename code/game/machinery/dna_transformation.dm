/**
 * Interrupt a species change without replacing the patient's species, brain, head or torso.
 * Progress is a fraction of the scanner cycle. Returns TRUE if any parts were actually changed.
 */
/mob/living/carbon/human/proc/partial_species_change(datum/species/target_species, progress)
	if(!dna?.species || !istype(target_species) || dna.species.type == target_species.type)
		return FALSE
	if((dna.species.inherent_biotypes | target_species.inherent_biotypes) & MOB_ROBOTIC)
		return FALSE

	// Only replace organs the patient still has, respecting transplants and species-specific absences.
	var/list/organ_options = list()
	for(var/obj/item/organ/organ as anything in organs)
		if(organ.slot == ORGAN_SLOT_BRAIN || (organ.organ_flags & (ORGAN_EXTERNAL | ORGAN_ROBOTIC | ORGAN_UNREMOVABLE)))
			continue
		var/obj/item/organ/target_type = target_species.get_mutant_organ_type_for_slot(organ.slot)
		if(!target_type || (initial(target_type.organ_flags) & ORGAN_ROBOTIC))
			continue
		if(!get_bodypart(deprecise_zone(initial(target_type.zone))))
			continue
		var/original_type = dna.species.get_mutant_organ_type_for_slot(organ.slot)
		if(!organ.get_replaceability(target_type, original_type, dna.species, replace_current = FALSE))
			continue
		// Neither cardiac arrest nor eye scarring is represented by the organ's damage percentage.
		if(astype(organ, /obj/item/organ/eyes)?.scarring)
			continue
		if(organ.slot == ORGAN_SLOT_HEART && !astype(organ, /obj/item/organ/heart)?.is_beating())
			continue
		organ_options[organ] = target_type

	var/changed = FALSE
	for(var/obj/item/organ/old_organ as anything in pick_transformation_parts(organ_options, progress))
		var/organ_type = organ_options[old_organ]
		var/obj/item/organ/new_organ = new organ_type()
		if(!new_organ.get_availability(target_species, src))
			qdel(new_organ)
			continue
		new_organ.set_organ_damage(new_organ.maxHealth * old_organ.damage / old_organ.maxHealth)
		if(!new_organ.Insert(src, special = TRUE, movement_flags = NO_ID_TRANSFER | DELETE_IF_REPLACED))
			qdel(new_organ)
			continue
		// A later complete conversion should replace this organ, but not a surgical transplant.
		new_organ.transformed_from = WEAKREF(dna.species)
		changed = TRUE

	var/list/limb_options = list()
	for(var/zone in GLOB.limb_zones)
		var/obj/item/bodypart/limb = get_bodypart(zone)
		var/target_limb_type = target_species.bodypart_overrides[zone]
		if(!limb || !target_limb_type || limb.type == target_limb_type)
			continue
		if(!BODYPART_CAN_BE_BIOSCRAMBLED(limb) || (limb.change_exempt_flags & BP_BLOCK_CHANGE_SPECIES))
			continue
		if(limb.bodypart_flags & (BODYPART_IMPLANTED | BODYPART_UNREMOVABLE | BODYPART_PSEUDOPART))
			continue
		// Deleting the old limb would erase these injuries and any attached items.
		if(length(limb.wounds) || length(limb.scars) || limb.get_reported_surgery_state())
			continue
		if(length(limb.embedded_objects) || length(limb.applied_items))
			continue
		limb_options[limb] = target_limb_type

	for(var/obj/item/bodypart/old_limb as anything in pick_transformation_parts(limb_options, progress))
		var/limb_type = limb_options[old_limb]
		var/obj/item/bodypart/new_limb = new limb_type()
		new_limb.set_initial_damage(old_limb.brute_dam, old_limb.burn_dam)
		if(!new_limb.replace_limb(src, drop_old_limb = FALSE))
			qdel(new_limb)
			continue
		new_limb.update_limb(is_creating = TRUE)
		changed = TRUE

	if(changed)
		update_body()
	return changed

/// Keep at least one original and one transformed part in each group whenever possible.
/mob/living/carbon/human/proc/pick_transformation_parts(list/candidates, progress)
	PRIVATE_PROC(TRUE)
	if(length(candidates) < 2)
		return candidates
	return pick_n(candidates, clamp(round(length(candidates) * progress, 1), 1, length(candidates) - 1))
