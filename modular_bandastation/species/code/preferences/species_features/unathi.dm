/// New head layers must be empty when an older character slot has no value for them.
/datum/preference/choiced/species_feature/unathi
	abstract_type = /datum/preference/choiced/species_feature/unathi
	savefile_identifier = PREFERENCE_CHARACTER
	category = PREFERENCE_CATEGORY_FEATURES
	should_generate_icons = TRUE
	randomize_by_default = FALSE

/datum/preference/choiced/species_feature/unathi/create_default_value()
	return SPRITE_ACCESSORY_NONE

/datum/preference/choiced/species_feature/unathi/icon_for(value)
	return generate_lizard_side_shot(get_accessory_for_value(value), feature_key, is_marking = TRUE)

/datum/preference/choiced/species_feature/unathi/compile_constant_data()
	var/list/data = ..()
	data[SUPPLEMENTAL_FEATURE_KEY] = "[feature_key]_color"
	return data

/datum/preference/choiced/species_feature/unathi/crest
	savefile_key = "feature_unathi_crest"
	main_feature_name = "Отростки головы"
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/unathi/crest

/datum/preference/choiced/species_feature/unathi/facial
	savefile_key = "feature_unathi_facial"
	main_feature_name = "Отростки морды"
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/unathi/facial

/datum/preference/choiced/species_feature/unathi/markings
	savefile_key = "feature_unathi_markings"
	main_feature_name = "Метки на голове"
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/unathi/markings

/datum/preference/choiced/species_feature/lizard_body_markings/compile_constant_data()
	var/list/data = ..()
	data[SUPPLEMENTAL_FEATURE_KEY] = FEATURE_UNATHI_BODY_COLOR
	return data

/datum/preference/choiced/species_feature/lizard_horns/compile_constant_data()
	var/list/data = ..()
	data[SUPPLEMENTAL_FEATURE_KEY] = FEATURE_UNATHI_HORNS_COLOR
	return data

/datum/preference/choiced/species_feature/lizard_frills/compile_constant_data()
	var/list/data = ..()
	data[SUPPLEMENTAL_FEATURE_KEY] = FEATURE_UNATHI_FRILLS_COLOR
	return data

/// Reuse the saved scale colour until the player chooses a separate colour.
/datum/preference/color/unathi
	abstract_type = /datum/preference/color/unathi
	savefile_identifier = PREFERENCE_CHARACTER
	category = PREFERENCE_CATEGORY_SUPPLEMENTAL_FEATURES
	randomize_by_default = FALSE

/datum/preference/color/unathi/create_informed_default_value(datum/preferences/preferences)
	return preferences.read_preference(/datum/preference/color/mutant_color)

/datum/preference/color/unathi/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	if(preferences.read_preference(/datum/preference/choiced/species) == /datum/species/lizard)
		target.dna.features[savefile_key] = value

/datum/preference/color/unathi/crest
	savefile_key = FEATURE_UNATHI_CREST_COLOR
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/unathi/crest

/datum/preference/color/unathi/facial
	savefile_key = FEATURE_UNATHI_FACIAL_COLOR
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/unathi/facial

/datum/preference/color/unathi/markings
	savefile_key = FEATURE_UNATHI_MARKINGS_COLOR
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/unathi/markings

/datum/preference/color/unathi/body
	savefile_key = FEATURE_UNATHI_BODY_COLOR
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/lizard

/datum/preference/color/unathi/horns
	savefile_key = FEATURE_UNATHI_HORNS_COLOR
	relevant_organ = /obj/item/organ/horns

/datum/preference/color/unathi/frills
	savefile_key = FEATURE_UNATHI_FRILLS_COLOR
	relevant_organ = /obj/item/organ/frills

/datum/preference/color/unathi/crest_detail
	savefile_key = FEATURE_UNATHI_CREST_DETAIL_COLOR
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/unathi/crest/detail
	category = PREFERENCE_CATEGORY_SECONDARY_FEATURES

/datum/preference/color/unathi/facial_detail
	savefile_key = FEATURE_UNATHI_FACIAL_DETAIL_COLOR
	relevant_body_markings = /datum/bodypart_overlay/simple/body_marking/unathi/facial/detail
	category = PREFERENCE_CATEGORY_SECONDARY_FEATURES
