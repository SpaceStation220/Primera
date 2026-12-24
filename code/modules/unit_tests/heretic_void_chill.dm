/// A Void Chill HUD must not retain its target after the effect or the target is deleted.
/datum/unit_test/heretic_void_chill/Run()
	for(var/effect_type in list(/datum/status_effect/void_chill, /datum/status_effect/void_chill/lasting))
		var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent)
		ADD_TRAIT(patient, TRAIT_ANTIMAGIC, TRAIT_SOURCE_UNIT_TESTS)
		TEST_ASSERT_NULL(patient.apply_status_effect(effect_type, 1), "Magic resistance failed to block [effect_type].")
		REMOVE_TRAIT(patient, TRAIT_ANTIMAGIC, TRAIT_SOURCE_UNIT_TESTS)

		patient.apply_status_effect(effect_type, 1)
		var/datum/atom_hud/alternate_appearance/basic/heretic/initial_hud = patient.alternate_appearances?["heretic_status"]
		TEST_ASSERT_EQUAL(initial_hud?.target, patient, "[effect_type] did not display its HUD.")
		patient.remove_status_effect(effect_type)
		patient.update_icon(UPDATE_OVERLAYS)
		TEST_ASSERT(QDELETED(initial_hud), "Removing [effect_type] left its HUD alive.")
		TEST_ASSERT_NULL(patient.alternate_appearances?["heretic_status"], "The HUD returned after removing [effect_type].")

		patient.apply_status_effect(effect_type, 1)
		var/datum/atom_hud/alternate_appearance/basic/heretic/active_hud = patient.alternate_appearances?["heretic_status"]
		TEST_ASSERT_EQUAL(active_hud?.target, patient, "Reapplying [effect_type] did not restore its HUD.")
		qdel(patient)
		// A HUD created during deletion can be in the global list without being registered on the mob.
		for(var/datum/atom_hud/alternate_appearance/basic/heretic/hud in GLOB.active_alternate_appearances)
			if(hud.target == patient)
				TEST_FAIL("[effect_type] left a HUD referencing its deleted owner.")
				qdel(hud)
