/// Cosmetic lower-face cybernetics for the standard human head.
/obj/item/organ/cyberimp/mouth/facial_augment
	abstract_type = /obj/item/organ/cyberimp/mouth/facial_augment
	slot = ORGAN_SLOT_FACIAL_AUGMENT
	w_class = WEIGHT_CLASS_TINY
	icon_state = "implant_mask"
	aug_icon = 'modular_bandastation/augmentation_preferences/icons/facial_augments_human.dmi'
	/// Finish shown when the implant is examined.
	var/manufacturer = "Bishop"
	/// Whether the wearer has chosen to leave the mouth mechanism open.
	var/manually_open = FALSE
	/// Stoppable timer for the one-shot eating animation.
	var/eating_timer

/obj/item/organ/cyberimp/mouth/facial_augment/Destroy()
	deltimer(eating_timer)
	eating_timer = null
	return ..()

/obj/item/organ/cyberimp/mouth/facial_augment/examine(mob/user)
	. = ..()
	. += span_notice("Производитель: [manufacturer].")

/obj/item/organ/cyberimp/mouth/facial_augment/can_insert_into(mob/living/carbon/receiver, special = FALSE, movement_flags)
	if(!..() || !ishuman(receiver))
		return FALSE
	var/mob/living/carbon/human/human_receiver = receiver
	return human_receiver.dna?.species.id == SPECIES_HUMAN && !isnull(human_receiver.get_bodypart(BODY_ZONE_HEAD))

/obj/item/organ/cyberimp/mouth/facial_augment/on_mob_insert(mob/living/carbon/organ_owner, special = FALSE, movement_flags)
	. = ..()
	RegisterSignal(organ_owner, COMSIG_LIVING_EAT_FOOD, PROC_REF(on_eat))
	RegisterSignal(organ_owner, COMSIG_ATOM_EXPOSE_REAGENTS, PROC_REF(on_ingest))
	RegisterSignals(organ_owner, list(COMSIG_MOB_EQUIPPED_ITEM, COMSIG_MOB_UNEQUIPPED_ITEM), PROC_REF(on_inventory_changed))
	RegisterSignal(organ_owner, COMSIG_SPECIES_GAIN, PROC_REF(on_species_changed))
	update_overlay_state()

/obj/item/organ/cyberimp/mouth/facial_augment/on_mob_remove(mob/living/carbon/organ_owner, special = FALSE, movement_flags)
	. = ..()
	UnregisterSignal(organ_owner, list(COMSIG_LIVING_EAT_FOOD, COMSIG_ATOM_EXPOSE_REAGENTS, COMSIG_MOB_EQUIPPED_ITEM, COMSIG_MOB_UNEQUIPPED_ITEM, COMSIG_SPECIES_GAIN))
	manually_open = FALSE
	finish_eating()

/obj/item/organ/cyberimp/mouth/facial_augment/get_overlay_state()
	if(manually_open || has_cigarette())
		return "[aug_overlay]_open"
	if(eating_timer)
		return "[aug_overlay]_eat"
	return aug_overlay

/// Unequip signals run before the mask slot is cleared, but after IN_INVENTORY is removed.
/obj/item/organ/cyberimp/mouth/facial_augment/proc/has_cigarette()
	var/obj/item/mask = owner?.get_item_by_slot(ITEM_SLOT_MASK)
	return istype(mask, /obj/item/clothing/mask/cigarette) && (mask.item_flags & IN_INVENTORY)

/// Show one eating cycle; overlapping food/reagent signals share the current cycle.
/obj/item/organ/cyberimp/mouth/facial_augment/proc/on_eat(datum/source)
	SIGNAL_HANDLER
	if(source != owner || eating_timer || manually_open || has_cigarette())
		return
	// The DMI's eight frame delays total 1.12 seconds.
	eating_timer = addtimer(CALLBACK(src, PROC_REF(finish_eating)), 1.12 SECONDS, TIMER_STOPPABLE|TIMER_DELETE_ME)
	update_overlay_state()

/// Drinks and pills expose their recipient with INGEST, unlike injections or splashes.
/obj/item/organ/cyberimp/mouth/facial_augment/proc/on_ingest(datum/source, list/reagents, datum/reagents/source_reagents, methods)
	SIGNAL_HANDLER
	if(methods & INGEST)
		on_eat(source)

/// Keep the mouth open while a cigarette or cigar occupies the normal mask slot.
/obj/item/organ/cyberimp/mouth/facial_augment/proc/on_inventory_changed(datum/source, obj/item/item)
	SIGNAL_HANDLER
	if(source == owner)
		update_overlay_state()

/// Discard the human-shaped implant when the wearer changes to an incompatible species.
/obj/item/organ/cyberimp/mouth/facial_augment/proc/on_species_changed(mob/living/carbon/human/source, datum/species/new_species)
	SIGNAL_HANDLER
	if(source != owner || new_species.id == SPECIES_HUMAN)
		return
	Remove(source, special = TRUE)
	forceMove(source.drop_location())

/// Cancel a pending cycle and restore the current manual or cigarette pose.
/obj/item/organ/cyberimp/mouth/facial_augment/proc/finish_eating()
	deltimer(eating_timer)
	eating_timer = null
	update_overlay_state()

/// Articulated cosmetic jaw with an exposed mouth.
/obj/item/organ/cyberimp/mouth/facial_augment/jaw
	abstract_type = /obj/item/organ/cyberimp/mouth/facial_augment/jaw
	name = "cybernetic jaw prosthesis"
	desc = "A cosmetic articulated jaw prosthesis. It preserves normal eating, speech, and breathing."

/// Cosmetic faceplate with a manually opening mouth mechanism.
/obj/item/organ/cyberimp/mouth/facial_augment/plate
	abstract_type = /obj/item/organ/cyberimp/mouth/facial_augment/plate
	name = "cybernetic facial plate"
	desc = "A cosmetic lower-face plate with retracting mouth panels. It opens for food and leaves the mask slot free."
	actions_types = list(/datum/action/item_action/organ_action/facial_plate)

/obj/item/organ/cyberimp/mouth/facial_augment/plate/ui_action_click(mob/user, datum/action/action)
	if(user != owner)
		return FALSE
	if(!istype(action, /datum/action/item_action/organ_action/facial_plate))
		return ..()
	if(has_cigarette())
		user.balloon_alert(user, "сначала уберите сигарету!")
		return FALSE
	manually_open = !manually_open
	finish_eating()
	user.balloon_alert(user, manually_open ? "пластина открыта" : "пластина закрыта")
	return TRUE

/// Allows the wearer to keep the cosmetic faceplate open.
/datum/action/item_action/organ_action/facial_plate
	name = "Открыть/закрыть лицевую пластину"
	desc = "Оставить рот открытым или вернуть автоматическое раскрытие при еде."

/// Bishop finish of the articulated jaw.
/obj/item/organ/cyberimp/mouth/facial_augment/jaw/bishop
	aug_overlay = "jaw_bishop"

/// Hephaestus finish of the articulated jaw.
/obj/item/organ/cyberimp/mouth/facial_augment/jaw/hephaestus
	aug_overlay = "jaw_hephaestus"
	manufacturer = "Hephaestus"

/// Interdyne finish of the articulated jaw.
/obj/item/organ/cyberimp/mouth/facial_augment/jaw/interdyne
	aug_overlay = "jaw_interdyne"
	manufacturer = "Interdyne"

/// Shellguard finish of the articulated jaw.
/obj/item/organ/cyberimp/mouth/facial_augment/jaw/shellguard
	aug_overlay = "jaw_shellguard"
	manufacturer = "Shellguard"

/// Xion finish of the articulated jaw.
/obj/item/organ/cyberimp/mouth/facial_augment/jaw/xion
	aug_overlay = "jaw_xion"
	manufacturer = "Xion"

/// Zeng-Hu finish of the articulated jaw.
/obj/item/organ/cyberimp/mouth/facial_augment/jaw/zenghu
	aug_overlay = "jaw_zenghu"
	manufacturer = "Zeng-Hu"

/// Bishop finish of the retracting faceplate.
/obj/item/organ/cyberimp/mouth/facial_augment/plate/bishop
	aug_overlay = "mask_bishop"

/// Hephaestus finish of the retracting faceplate.
/obj/item/organ/cyberimp/mouth/facial_augment/plate/hephaestus
	aug_overlay = "mask_hephaestus"
	manufacturer = "Hephaestus"

/// Interdyne finish of the retracting faceplate.
/obj/item/organ/cyberimp/mouth/facial_augment/plate/interdyne
	aug_overlay = "mask_interdyne"
	manufacturer = "Interdyne"

/// Shellguard finish of the retracting faceplate.
/obj/item/organ/cyberimp/mouth/facial_augment/plate/shellguard
	aug_overlay = "mask_shellguard"
	manufacturer = "Shellguard"

/// Xion finish of the retracting faceplate.
/obj/item/organ/cyberimp/mouth/facial_augment/plate/xion
	aug_overlay = "mask_xion"
	manufacturer = "Xion"

/// Zeng-Hu finish of the retracting faceplate.
/obj/item/organ/cyberimp/mouth/facial_augment/plate/zenghu
	aug_overlay = "mask_zenghu"
	manufacturer = "Zeng-Hu"
