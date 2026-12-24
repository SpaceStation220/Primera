/// The normal pupil report is immediate. The follow-up takes just as long on an unmarked patient.
/obj/item/flashlight/pen/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	. = ..()
	if(. != ITEM_INTERACT_SUCCESS || user.zone_selected != BODY_ZONE_PRECISE_EYES || interacting_with == user)
		return
	var/marking = examine_iris(interacting_with, user)
	if(marking)
		to_chat(user, span_notice("На краю радужки под прямым светом видна крошечная маркировка «[marking]»."))

/obj/item/flashlight/pen/proc/examine_iris(mob/living/carbon/human/patient, mob/living/user)
	var/obj/item/organ/eyes/eyes = patient.get_organ_slot(ORGAN_SLOT_EYES)
	if(!can_examine_iris(patient, user, eyes))
		return
	balloon_alert(user, "осмотр радужки...")
	if(!do_after(user, 3 SECONDS, patient, timed_action_flags = IGNORE_SLOWDOWNS, ipc_fixed_duration = TRUE, extra_checks = CALLBACK(src, PROC_REF(can_examine_iris), patient, user, eyes)))
		return
	if(!can_examine_iris(patient, user, eyes))
		return
	if(istype(eyes, /obj/item/organ/eyes/replicant) && eyes.replicant_marking)
		return eyes.replicant_marking
	balloon_alert(user, "осмотр завершён")

/obj/item/flashlight/pen/proc/can_examine_iris(mob/living/carbon/human/patient, mob/living/user, obj/item/organ/eyes/eyes)
	if(QDELETED(src) || QDELETED(patient) || QDELETED(user) || QDELETED(eyes))
		return FALSE
	if(!light_on || light_power < 0.5 || user.get_active_held_item() != src || user.combat_mode || user.zone_selected != BODY_ZONE_PRECISE_EYES)
		return FALSE
	return user != patient && !user.is_blind() && user.Adjacent(patient) && !patient.is_eyes_covered() && patient.get_organ_slot(ORGAN_SLOT_EYES) == eyes
