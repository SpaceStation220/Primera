/// Roundstart application uses the normal saved body-modification preference.
/datum/unit_test/facial_augmentation_selection

/datum/unit_test/facial_augmentation_selection/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/tongue/original_tongue = human.get_organ_slot(ORGAN_SLOT_TONGUE)
	var/datum/preference/body_modifications/preference = GLOB.preference_entries[/datum/preference/body_modifications]

	preference.apply_to_human(human, list("facial_jaw_bishop" = list()))
	var/obj/item/organ/cyberimp/mouth/facial_augment/jaw/bishop/jaw = human.get_organ_slot(ORGAN_SLOT_FACIAL_AUGMENT)
	TEST_ASSERT(istype(jaw), "Saved jaw selection did not install the chosen implant.")
	var/obj/item/bodypart/head/head = human.get_bodypart(BODY_ZONE_HEAD)
	TEST_ASSERT(jaw.bodypart_aug in head.bodypart_overlays, "The jaw was not attached to the actual head overlay.")

	preference.apply_to_human(human, list("facial_plate_shellguard" = list()))
	var/obj/item/organ/cyberimp/mouth/facial_augment/plate/shellguard/plate = human.get_organ_slot(ORGAN_SLOT_FACIAL_AUGMENT)
	TEST_ASSERT(istype(plate), "Saved faceplate selection did not install the chosen implant.")
	TEST_ASSERT(QDELETED(jaw), "Replacing a facial style left the previous implant installed.")
	TEST_ASSERT_EQUAL(human.get_organ_slot(ORGAN_SLOT_TONGUE), original_tongue, "A cosmetic facial implant replaced the tongue.")
	TEST_ASSERT_NULL(human.get_item_by_slot(ITEM_SLOT_MASK), "A facial implant occupied the clothing mask slot.")

	var/mob/living/carbon/human/nonhuman = allocate(/mob/living/carbon/human/consistent)
	nonhuman.set_species(/datum/species/lizard)
	preference.apply_to_human(nonhuman, list("facial_plate_shellguard" = list()))
	TEST_ASSERT_NULL(nonhuman.get_organ_slot(ORGAN_SLOT_FACIAL_AUGMENT), "The human-only start preference applied to a lizard.")
	var/obj/item/organ/cyberimp/mouth/facial_augment/plate/bishop/rejected = allocate(/obj/item/organ/cyberimp/mouth/facial_augment/plate/bishop)
	TEST_ASSERT(!rejected.Insert(nonhuman, special = TRUE), "Surgical insertion bypassed the human-only restriction.")

/// Actual bites, oral reagent transfer, action buttons, and mask equipment drive the mouth pose.
/datum/unit_test/facial_augmentation_interactions

/datum/unit_test/facial_augmentation_interactions/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/cyberimp/mouth/facial_augment/plate/bishop/plate = allocate(/obj/item/organ/cyberimp/mouth/facial_augment/plate/bishop)
	TEST_ASSERT(plate.Insert(human, special = TRUE), "Could not install the faceplate.")
	var/obj/item/food/bread/plain/bread = allocate(/obj/item/food/bread/plain)
	var/datum/component/edible/edible = bread.GetComponent(/datum/component/edible)
	edible.TakeBite(human, human)
	TEST_ASSERT_EQUAL(plate.bodypart_aug.icon_state, "mask_bishop_eat", "A real bite did not animate the installed faceplate.")
	var/animation_deadline = world.time + 3 SECONDS
	UNTIL(isnull(plate.eating_timer) || world.time >= animation_deadline)
	TEST_ASSERT_NULL(plate.eating_timer, "The eating animation did not finish.")
	TEST_ASSERT_EQUAL(plate.bodypart_aug.icon_state, "mask_bishop", "The faceplate did not return to its resting pose.")

	var/obj/item/reagent_containers/cup/glass/drinkingglass/drink = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass)
	drink.reagents.add_reagent(/datum/reagent/water, 5)
	drink.reagents.trans_to(human, 1, methods = INGEST)
	TEST_ASSERT_EQUAL(plate.bodypart_aug.icon_state, "mask_bishop_eat", "Oral reagent transfer did not animate the installed faceplate.")

	var/datum/action/item_action/organ_action/facial_plate/toggle = locate() in plate.actions
	TEST_ASSERT_NOTNULL(toggle, "The installed faceplate has no action button.")
	var/drinking_timer = plate.eating_timer
	TEST_ASSERT(toggle.Trigger(human), "The wearer could not activate the faceplate action.")
	TEST_ASSERT_EQUAL(plate.bodypart_aug.icon_state, "mask_bishop_open", "The action did not leave the faceplate open.")
	TEST_ASSERT(!deltimer(drinking_timer), "Manual opening left an old animation timer scheduled.")
	TEST_ASSERT(toggle.Trigger(human), "The wearer could not close the faceplate.")
	TEST_ASSERT_EQUAL(plate.bodypart_aug.icon_state, "mask_bishop", "The action did not restore the closed faceplate.")

	var/obj/item/clothing/mask/cigarette/cigarette = allocate(/obj/item/clothing/mask/cigarette)
	TEST_ASSERT(human.equip_to_slot_if_possible(cigarette, ITEM_SLOT_MASK), "The faceplate prevented wearing a cigarette.")
	TEST_ASSERT_EQUAL(plate.bodypart_aug.icon_state, "mask_bishop_open", "Equipping a cigarette did not keep the faceplate open.")
	TEST_ASSERT(human.dropItemToGround(cigarette), "Could not remove the cigarette.")
	TEST_ASSERT_EQUAL(plate.bodypart_aug.icon_state, "mask_bishop", "Removing the cigarette left the automatic mouth pose open.")

	var/obj/item/clothing/mask/breath/breath_mask = allocate(/obj/item/clothing/mask/breath)
	TEST_ASSERT(human.equip_to_slot_if_possible(breath_mask, ITEM_SLOT_MASK), "The faceplate prevented wearing a breathing mask.")
	TEST_ASSERT(human.is_mouth_covered(), "The breathing-mask fixture did not cover the mouth.")
	TEST_ASSERT(!edible.TakeBite(human, human), "The cosmetic faceplate bypassed the normal mouth-cover restriction.")
	TEST_ASSERT_NULL(plate.eating_timer, "A blocked bite still animated the faceplate.")

/// Removal and transfer must cancel callbacks belonging to the previous wearer.
/datum/unit_test/facial_augmentation_lifecycle

/datum/unit_test/facial_augmentation_lifecycle/Run()
	var/mob/living/carbon/human/first_owner = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/next_owner = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/cyberimp/mouth/facial_augment/plate/bishop/plate = allocate(/obj/item/organ/cyberimp/mouth/facial_augment/plate/bishop)
	TEST_ASSERT(plate.Insert(first_owner, special = TRUE), "Could not install the lifecycle fixture.")
	var/obj/item/bodypart/head/old_head = first_owner.get_bodypart(BODY_ZONE_HEAD)
	var/obj/item/food/bread/plain/bread = allocate(/obj/item/food/bread/plain)
	var/datum/component/edible/edible = bread.GetComponent(/datum/component/edible)
	edible.TakeBite(first_owner, first_owner)
	var/old_timer = plate.eating_timer
	TEST_ASSERT_NOTNULL(old_timer, "The bite fixture did not schedule an animation.")

	plate.Remove(first_owner, special = TRUE)
	TEST_ASSERT_NULL(plate.eating_timer, "Removal kept an animation timer.")
	TEST_ASSERT(!deltimer(old_timer), "Removal left the previous wearer's timer scheduled.")
	TEST_ASSERT(!(plate.bodypart_aug in old_head.bodypart_overlays), "Removal left a facial overlay on the old head.")
	TEST_ASSERT(plate.Insert(next_owner, special = TRUE), "A removed implant could not be transplanted to another human.")

	edible.TakeBite(first_owner, first_owner)
	TEST_ASSERT_NULL(plate.eating_timer, "The previous wearer still controlled the transplanted implant.")
	edible.TakeBite(next_owner, next_owner)
	TEST_ASSERT_NOTNULL(plate.eating_timer, "The new wearer did not control the transplanted implant.")
	var/transferred_timer = plate.eating_timer
	next_owner.set_species(/datum/species/lizard)
	TEST_ASSERT_NULL(next_owner.get_organ_slot(ORGAN_SLOT_FACIAL_AUGMENT), "A species change kept a human facial implant active on a lizard.")
	TEST_ASSERT(!deltimer(transferred_timer), "Species change left an animation timer scheduled.")
	TEST_ASSERT(QDELETED(plate) || isnull(plate.owner), "Species change left the implant connected to the old body.")

/// Covers real bodypart layering and the open plate under normal protective clothing.
/datum/unit_test/facial_augmentation_appearance

/datum/unit_test/facial_augmentation_appearance/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/dummy/consistent)
	human.equipOutfit(/datum/outfit/job/assistant/consistent, visuals_only = TRUE)
	var/obj/item/organ/cyberimp/mouth/facial_augment/jaw/bishop/jaw = allocate(/obj/item/organ/cyberimp/mouth/facial_augment/jaw/bishop)
	TEST_ASSERT(jaw.Insert(human, special = TRUE), "Could not install the jaw rendering fixture.")
	test_screenshot("jaw", get_flat_icon_for_all_directions(human))
	jaw.Remove(human, special = TRUE)

	var/obj/item/organ/cyberimp/mouth/facial_augment/plate/shellguard/plate = allocate(/obj/item/organ/cyberimp/mouth/facial_augment/plate/shellguard)
	TEST_ASSERT(plate.Insert(human, special = TRUE), "Could not install the plate rendering fixture.")
	test_screenshot("plate_closed", get_flat_icon_for_all_directions(human))
	var/datum/action/item_action/organ_action/facial_plate/toggle = locate() in plate.actions
	TEST_ASSERT(toggle.Trigger(human), "Could not open the plate rendering fixture.")
	test_screenshot("plate_open", get_flat_icon_for_all_directions(human))
	var/obj/item/clothing/mask/gas/gas_mask = allocate(/obj/item/clothing/mask/gas)
	TEST_ASSERT(human.equip_to_slot_if_possible(gas_mask, ITEM_SLOT_MASK), "Could not equip the protective-mask rendering fixture.")
	test_screenshot("plate_gas_mask", get_flat_icon_for_all_directions(human))
