/// Mutually exclusive human facial implants in the existing augmentation menu.
/datum/body_modification/implants/robotic/facial
	abstract_type = /datum/body_modification/implants/robotic/facial
	category = "Лицо"
	incompatible_body_modifications = list(
		"facial_jaw_bishop",
		"facial_jaw_hephaestus",
		"facial_jaw_interdyne",
		"facial_jaw_shellguard",
		"facial_jaw_xion",
		"facial_jaw_zenghu",
		"facial_plate_bishop",
		"facial_plate_hephaestus",
		"facial_plate_interdyne",
		"facial_plate_shellguard",
		"facial_plate_xion",
		"facial_plate_zenghu",
	)

/datum/body_modification/implants/robotic/facial/New()
	. = ..()
	// Saved preferences include this modification itself when applied at spawn.
	incompatible_body_modifications -= key

/datum/body_modification/implants/robotic/facial/can_be_applied(mob/living/carbon/target, additional_params)
	if(!..())
		return FALSE
	if(ishuman(target))
		var/mob/living/carbon/human/human_target = target
		return human_target.dna?.species.id == SPECIES_HUMAN && !isnull(human_target.get_bodypart(BODY_ZONE_HEAD))
	// Character setup passes the lobby mob, rather than the future human body.
	return target.client?.prefs?.read_preference(/datum/preference/choiced/species) == /datum/species/human

/datum/body_modification/implants/robotic/facial/get_description()
	return "Косметический лицевой имплант для человека. Сохраняет обычную еду, речь и слот маски. Можно выбрать только один вариант."

/// Bishop jaw roundstart choice.
/datum/body_modification/implants/robotic/facial/jaw_bishop
	key = "facial_jaw_bishop"
	name = "Протез челюсти Bishop"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/jaw/bishop

/// Hephaestus jaw roundstart choice.
/datum/body_modification/implants/robotic/facial/jaw_hephaestus
	key = "facial_jaw_hephaestus"
	name = "Протез челюсти Hephaestus"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/jaw/hephaestus

/// Interdyne jaw roundstart choice.
/datum/body_modification/implants/robotic/facial/jaw_interdyne
	key = "facial_jaw_interdyne"
	name = "Протез челюсти Interdyne"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/jaw/interdyne

/// Shellguard jaw roundstart choice.
/datum/body_modification/implants/robotic/facial/jaw_shellguard
	key = "facial_jaw_shellguard"
	name = "Протез челюсти Shellguard"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/jaw/shellguard

/// Xion jaw roundstart choice.
/datum/body_modification/implants/robotic/facial/jaw_xion
	key = "facial_jaw_xion"
	name = "Протез челюсти Xion"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/jaw/xion

/// Zeng-Hu jaw roundstart choice.
/datum/body_modification/implants/robotic/facial/jaw_zenghu
	key = "facial_jaw_zenghu"
	name = "Протез челюсти Zeng-Hu"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/jaw/zenghu

/// Bishop faceplate roundstart choice.
/datum/body_modification/implants/robotic/facial/plate_bishop
	key = "facial_plate_bishop"
	name = "Лицевая пластина Bishop"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/plate/bishop

/// Hephaestus faceplate roundstart choice.
/datum/body_modification/implants/robotic/facial/plate_hephaestus
	key = "facial_plate_hephaestus"
	name = "Лицевая пластина Hephaestus"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/plate/hephaestus

/// Interdyne faceplate roundstart choice.
/datum/body_modification/implants/robotic/facial/plate_interdyne
	key = "facial_plate_interdyne"
	name = "Лицевая пластина Interdyne"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/plate/interdyne

/// Shellguard faceplate roundstart choice.
/datum/body_modification/implants/robotic/facial/plate_shellguard
	key = "facial_plate_shellguard"
	name = "Лицевая пластина Shellguard"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/plate/shellguard

/// Xion faceplate roundstart choice.
/datum/body_modification/implants/robotic/facial/plate_xion
	key = "facial_plate_xion"
	name = "Лицевая пластина Xion"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/plate/xion

/// Zeng-Hu faceplate roundstart choice.
/datum/body_modification/implants/robotic/facial/plate_zenghu
	key = "facial_plate_zenghu"
	name = "Лицевая пластина Zeng-Hu"
	replacement_organ = /obj/item/organ/cyberimp/mouth/facial_augment/plate/zenghu
