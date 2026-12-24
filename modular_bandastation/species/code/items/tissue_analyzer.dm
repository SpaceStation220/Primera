/// A separate examination path. Neither a living subject nor an autopsy scan is a tissue sample.
/obj/item/tissue_analyzer
	name = "CentCom tissue analyzer"
	desc = "Прибор для специальной генетической экспертизы. Приложите его к извлечённому органу на столе или в свободной руке. Требуется медицинский доступ ЦК."
	icon = 'icons/obj/devices/scanner.dmi'
	icon_state = "gene"
	inhand_icon_state = "healthanalyzer"
	worn_icon_state = "healthanalyzer"
	lefthand_file = 'icons/mob/inhands/equipment/medical_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/equipment/medical_righthand.dmi'
	slot_flags = ITEM_SLOT_BELT
	w_class = WEIGHT_CLASS_SMALL
	item_flags = NOBLUDGEON
	obj_flags = CONDUCTS_ELECTRICITY
	req_access = list(ACCESS_CENT_MEDICAL)

/obj/item/tissue_analyzer/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	var/obj/item/organ/sample = interacting_with
	if(!istype(sample))
		if(!isliving(interacting_with))
			return NONE
		balloon_alert(user, "нужен извлечённый орган!")
		return ITEM_INTERACT_BLOCKING
	if(!check_access(user.get_idcard()))
		balloon_alert(user, "нужен медицинский доступ ЦК!")
		return ITEM_INTERACT_BLOCKING
	if(!IS_ORGANIC_ORGAN(sample))
		balloon_alert(user, "нет органической ткани!")
		return ITEM_INTERACT_BLOCKING
	if(!can_analyze(sample, user))
		return ITEM_INTERACT_BLOCKING
	balloon_alert(user, "экспертиза тканей...")
	if(!do_after(user, 5 SECONDS, sample, extra_checks = CALLBACK(src, PROC_REF(can_analyze), sample, user)))
		return ITEM_INTERACT_BLOCKING
	if(QDELETED(src) || !can_analyze(sample, user))
		return ITEM_INTERACT_BLOCKING
	add_fingerprint(user)
	if(sample.replicant_marking)
		to_chat(user, span_notice("Экспертиза тканей ЦК. Образец содержит генетическую метку репликанта <b>[sample.replicant_marking]</b>. Код принадлежит донору органа."))
	else
		to_chat(user, span_notice("Экспертиза тканей ЦК. В образце генетическая метка не обнаружена."))
	return ITEM_INTERACT_SUCCESS

/// Require a loose organ, even when examining a severed limb or an organ in another mob's inventory.
/obj/item/tissue_analyzer/proc/can_analyze(obj/item/organ/sample, mob/living/user)
	if(QDELETED(user) || QDELETED(sample) || !user.is_holding(src) || !check_access(user.get_idcard()))
		return FALSE
	if(sample.owner || sample.bodypart_owner || !IS_ORGANIC_ORGAN(sample))
		return FALSE
	if(!user.is_holding(sample) && !(isturf(sample.loc) && user.Adjacent(sample)))
		return FALSE
	return !user.is_blind() && user.can_read(src, READING_CHECK_LITERACY, silent = TRUE)
