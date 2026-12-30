/obj/item/bodypart/head/vulpkanin
	icon_greyscale = 'icons/bandastation/mob/species/vulpkanin/bodyparts.dmi'
	limb_id = SPECIES_VULPKANIN
	is_dimorphic = FALSE
	head_flags = HEAD_LIPS|HEAD_EYESPRITES|HEAD_EYECOLOR|HEAD_EYEHOLES|HEAD_DEBRAIN|HEAD_HAIR
	species_hair_mask = /datum/hair_mask/vulp

/obj/item/bodypart/chest/vulpkanin
	icon_greyscale = 'icons/bandastation/mob/species/vulpkanin/bodyparts.dmi'
	limb_id = SPECIES_VULPKANIN
	is_dimorphic = TRUE

/obj/item/bodypart/chest/vulpkanin/get_butt_sprite()
	return icon('icons/mob/butts.dmi', BUTT_SPRITE_VULPKANIN)

/obj/item/bodypart/arm/left/vulpkanin
	icon_greyscale = 'icons/bandastation/mob/species/vulpkanin/bodyparts.dmi'
	limb_id = SPECIES_VULPKANIN
	unarmed_attack_verbs = list("slash")
	grappled_attack_verb = "lacerate"
	unarmed_attack_effect = ATTACK_EFFECT_CLAW
	unarmed_attack_sound = 'sound/items/weapons/slice.ogg'
	unarmed_miss_sound = 'sound/items/weapons/slashmiss.ogg'

/obj/item/bodypart/arm/right/vulpkanin
	icon_greyscale = 'icons/bandastation/mob/species/vulpkanin/bodyparts.dmi'
	limb_id = SPECIES_VULPKANIN
	unarmed_attack_verbs = list("slash")
	grappled_attack_verb = "lacerate"
	unarmed_attack_effect = ATTACK_EFFECT_CLAW
	unarmed_attack_sound = 'sound/items/weapons/slice.ogg'
	unarmed_miss_sound = 'sound/items/weapons/slashmiss.ogg'

/obj/item/bodypart/leg/left/vulpkanin
	icon_greyscale = 'icons/bandastation/mob/species/vulpkanin/bodyparts.dmi'
	limb_id = SPECIES_VULPKANIN

/obj/item/bodypart/leg/right/vulpkanin
	icon_greyscale = 'icons/bandastation/mob/species/vulpkanin/bodyparts.dmi'
	limb_id = SPECIES_VULPKANIN

/obj/item/bodypart/leg/left/digitigrade/vulpkanin
	icon_greyscale = 'icons/bandastation/mob/species/vulpkanin/bodyparts.dmi'
	limb_id = BODYPART_ID_DIGITIGRADE
	species_id = SPECIES_VULPKANIN
	bodyshape = BODYSHAPE_HUMANOID
	footprint_sprite = FOOTPRINT_SPRITE_CLAWS
	footstep_type = FOOTSTEP_MOB_CLAW

/obj/item/bodypart/leg/left/digitigrade/vulpkanin/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/digitigrade_limb, SPECIES_VULPKANIN, initial(limb_id))

/obj/item/bodypart/leg/right/digitigrade/vulpkanin
	icon_greyscale = 'icons/bandastation/mob/species/vulpkanin/bodyparts.dmi'
	limb_id = BODYPART_ID_DIGITIGRADE
	species_id = SPECIES_VULPKANIN
	bodyshape = BODYSHAPE_HUMANOID
	footprint_sprite = FOOTPRINT_SPRITE_CLAWS
	footstep_type = FOOTSTEP_MOB_CLAW

/obj/item/bodypart/leg/right/digitigrade/vulpkanin/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/digitigrade_limb, SPECIES_VULPKANIN, initial(limb_id))

/// Reads the selected colors, not the geometry of the markings or transient render overlays.
/obj/item/bodypart/proc/get_vulpkanin_hide_profile()
	var/mob/living/carbon/human/human_owner = owner
	if(!istype(human_owner) || human_owner.dna?.species?.id != SPECIES_VULPKANIN)
		if(detached_hide_color_profile)
			return detached_hide_color_profile
		var/base_color = species_color || "#AE897A"
		return make_material_color_profile(list(base_color, base_color, base_color, base_color, base_color), list(TRUE, FALSE, FALSE, FALSE, FALSE))

	var/list/features = human_owner.dna.features
	var/base_color = species_color || features[FEATURE_MUTANT_COLOR] || "#AE897A"
	var/list/colors = list(
		base_color,
		features[FEATURE_VULPKANIN_BODY_MARKINGS_COLOR],
		features[FEATURE_VULPKANIN_HEAD_MARKINGS_COLOR],
		features[FEATURE_VULPKANIN_FACIAL_HAIR_COLOR],
		features[FEATURE_VULPKANIN_TAIL_MARKINGS_COLOR],
	)
	var/list/active_channels = list(
		TRUE,
		(features[FEATURE_VULPKANIN_CHEST_MARKINGS] && features[FEATURE_VULPKANIN_CHEST_MARKINGS] != SPRITE_ACCESSORY_NONE) || (features[FEATURE_VULPKANIN_LIMB_MARKINGS] && features[FEATURE_VULPKANIN_LIMB_MARKINGS] != SPRITE_ACCESSORY_NONE),
		features[FEATURE_VULPKANIN_HEAD_MARKINGS] && features[FEATURE_VULPKANIN_HEAD_MARKINGS] != SPRITE_ACCESSORY_NONE,
		features[FEATURE_VULPKANIN_FACIAL_HAIR] && features[FEATURE_VULPKANIN_FACIAL_HAIR] != SPRITE_ACCESSORY_NONE,
		features[FEATURE_VULPKANIN_TAIL_MARKINGS] && features[FEATURE_VULPKANIN_TAIL_MARKINGS] != SPRITE_ACCESSORY_NONE,
	)
	return make_material_color_profile(colors, active_channels)
