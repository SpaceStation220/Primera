/// The two detail overlays follow their parent style, but keep their own dye on a severed head.
/datum/bodypart_overlay/simple/body_marking/unathi
	applies_to = list(/obj/item/bodypart/head)
	offset_location = UPPER_BODY
	/// Only beads and webbed styles have a second mask.
	var/is_detail = FALSE
	/// Snout markings remain visible under hair-covering caps.
	var/hide_flags = HIDEHAIR

/datum/bodypart_overlay/simple/body_marking/unathi/set_appearance(name, set_color)
	..()
	if(!is_detail || icon_state == SPRITE_ACCESSORY_NONE)
		return
	icon_state = icon_exists(icon, "[icon_state]_detail_head") ? "[icon_state]_detail" : SPRITE_ACCESSORY_NONE

/datum/bodypart_overlay/simple/body_marking/unathi/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	return ..() && !(owner?.obscured_slots & hide_flags) && !bodypart_owner.wearing_expedition_helmet(SPECIES_LIZARD)

/datum/bodypart_overlay/simple/body_marking/unathi/crest
	dna_feature_key = FEATURE_UNATHI_CREST
	dna_color_feature_key = FEATURE_UNATHI_CREST_COLOR

/datum/bodypart_overlay/simple/body_marking/unathi/crest/detail
	is_detail = TRUE
	dna_color_feature_key = FEATURE_UNATHI_CREST_DETAIL_COLOR

/datum/bodypart_overlay/simple/body_marking/unathi/facial
	dna_feature_key = FEATURE_UNATHI_FACIAL
	dna_color_feature_key = FEATURE_UNATHI_FACIAL_COLOR
	hide_flags = HIDEFACIALHAIR

/datum/bodypart_overlay/simple/body_marking/unathi/facial/detail
	is_detail = TRUE
	dna_color_feature_key = FEATURE_UNATHI_FACIAL_DETAIL_COLOR

/datum/bodypart_overlay/simple/body_marking/unathi/markings
	dna_feature_key = FEATURE_UNATHI_MARKINGS
	dna_color_feature_key = FEATURE_UNATHI_MARKINGS_COLOR
	hide_flags = HIDESNOUT

/// Select the matching Paradise mask from the actual snout, including after an organ change.
/datum/bodypart_overlay/simple/body_marking/unathi/markings/proc/marking_state(obj/item/bodypart/limb)
	var/datum/bodypart_overlay/mutant/snout/snout = locate() in limb.bodypart_overlays
	if(snout?.sprite_datum?.icon_state in list("sharp", "sharplight"))
		if(icon_exists(icon, "[icon_state]_sharp_head"))
			return "[icon_state]_sharp_head"
	return "[icon_state]_head"

/datum/bodypart_overlay/simple/body_marking/unathi/markings/get_image(obj/item/bodypart/limb, layer_index, layer_real)
	return mutable_appearance(icon, marking_state(limb), layer = layer_real)

/datum/bodypart_overlay/simple/body_marking/unathi/markings/icon_render_key(obj/item/bodypart/limb)
	. = ..()
	. += marking_state(limb)
