/// A quick exam must never reveal the code. A full exam must recheck the same eyes on completion.
/datum/unit_test/replicant_penlight
	var/exams_started = 0
	var/obj/item/organ/eyes/replacement
	var/mob/living/carbon/human/patient

/datum/unit_test/replicant_penlight/proc/count_exams()
	SIGNAL_HANDLER
	exams_started++

/datum/unit_test/replicant_penlight/proc/replace_eyes()
	SIGNAL_HANDLER
	replacement.replace_into(patient)

/datum/unit_test/replicant_penlight/Run()
	var/mob/living/carbon/human/examiner = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/control = allocate(/mob/living/carbon/human/consistent)
	patient = allocate(/mob/living/carbon/human/consistent)
	patient.set_species(/datum/species/human/replicant)
	patient.mind_initialize()
	patient.mind.capture_replicant_identity(patient, list("true_name" = "Миднайт Блэк", "iris_digits" = "209"))
	examiner.set_combat_mode(FALSE)
	examiner.zone_selected = BODY_ZONE_PRECISE_EYES
	RegisterSignal(examiner, COMSIG_DO_AFTER_BEGAN, PROC_REF(count_exams))

	for(var/light_type in list(/obj/item/flashlight, /obj/item/flashlight/seclite))
		var/obj/item/flashlight/light = allocate(light_type)
		examiner.put_in_hands(light)
		light.set_light_on(TRUE)
		TEST_ASSERT_EQUAL(light.interact_with_atom(patient, examiner, list()), ITEM_INTERACT_SUCCESS, "The ordinary pupil check stopped working.")
		TEST_ASSERT(!findtext(jointext(light.eye_examine(patient, examiner), ""), "MB209"), "A nonmedical light revealed the mark.")
		examiner.dropItemToGround(light)
	TEST_ASSERT_EQUAL(exams_started, 0, "A nonmedical light started an iris exam.")

	for(var/pen_type in list(/obj/item/flashlight/pen, /obj/item/flashlight/pen/paramedic))
		var/obj/item/flashlight/pen/pen = allocate(pen_type)
		examiner.put_in_hands(pen)
		pen.set_light_on(TRUE)
		var/previous = exams_started
		TEST_ASSERT_EQUAL(pen.interact_with_atom(control, examiner, list()), ITEM_INTERACT_SUCCESS, "The human pupil exam failed.")
		TEST_ASSERT_EQUAL(exams_started, previous + 1, "The time taken to examine a human would give away their species.")
		TEST_ASSERT_EQUAL(pen.interact_with_atom(patient, examiner, list()), ITEM_INTERACT_SUCCESS, "The replicant pupil exam failed.")
		TEST_ASSERT_EQUAL(exams_started, previous + 2, "A medical penlight skipped the detailed exam.")
		TEST_ASSERT_EQUAL(pen.examine_iris(patient, examiner), "MB209", "A completed medical exam failed to read the iris.")
		TEST_ASSERT_NULL(pen.examine_iris(control, examiner), "A human iris produced a marking.")
		pen.set_light_on(FALSE)
		TEST_ASSERT_NULL(pen.examine_iris(patient, examiner), "An unlit penlight revealed the code.")
		examiner.dropItemToGround(pen)

	var/obj/item/flashlight/pen/medical = allocate(/obj/item/flashlight/pen)
	examiner.put_in_hands(medical)
	medical.set_light_on(TRUE)
	var/obj/item/clothing/glasses/sunglasses/shades = allocate(/obj/item/clothing/glasses/sunglasses)
	patient.equip_to_slot_if_possible(shades, ITEM_SLOT_EYES)
	TEST_ASSERT_NULL(medical.examine_iris(patient, examiner), "The exam saw through eye protection.")
	patient.dropItemToGround(shades)
	replacement = allocate(/obj/item/organ/eyes/robotic/basic)
	RegisterSignal(examiner, COMSIG_DO_AFTER_ENDED, PROC_REF(replace_eyes))
	TEST_ASSERT_NULL(medical.examine_iris(patient, examiner), "A last-moment eye replacement revealed the old code.")
	UnregisterSignal(examiner, COMSIG_DO_AFTER_ENDED)
	TEST_ASSERT_EQUAL(patient.get_organ_slot(ORGAN_SLOT_EYES), replacement, "The test did not replace the eyes.")
	TEST_ASSERT_NULL(medical.examine_iris(patient, examiner), "An eye implant exposed the old mark.")
	UnregisterSignal(examiner, COMSIG_DO_AFTER_BEGAN)
