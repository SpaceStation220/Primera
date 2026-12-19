/// Load an old slot with no Unathi-specific fields, then persist separate colours and layers.
/datum/unit_test/unathi_preferences
	parent_type = /datum/unit_test/sierra_background_fixture

/datum/unit_test/unathi_preferences/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = make_preferences(mock_client)
	TEST_ASSERT(preferences.save_character(), "Could not prepare the legacy slot.")
	var/list/saved = preferences.get_save_data_for_savefile_identifier(PREFERENCE_CHARACTER)
	for(var/key in saved.Copy())
		if(findtext(key, "unathi_"))
			saved -= key
	var/list/legacy = list(
		"species" = "lizard",
		"sierra_social" = "unathi_kharsi",
		"feature_lizard_horns" = "Left Broken",
		"feature_lizard_snout" = "Sharp + Light",
		"feature_lizard_frills" = "Cobrahood",
		"feature_lizard_body_markings" = "Dark Tiger Body",
		"feature_lizard_tail" = "Light Tiger",
		"feature_lizard_spines" = "Long + Membrane",
		"feature_lizard_legs" = "Digitigrade Legs",
		"feature_mcolor" = "#427051",
	)
	for(var/key in legacy)
		saved[key] = legacy[key]
	TEST_ASSERT(preferences.load_character(), "Loading an existing lizard slot failed.")
	for(var/key in legacy)
		var/datum/preference/entry = GLOB.preference_entries_by_key[key]
		TEST_ASSERT_EQUAL(entry.serialize(preferences.read_preference(entry.type)), legacy[key], "Legacy selection [key] changed on load.")
	for(var/key in list("feature_unathi_crest", "feature_unathi_facial", "feature_unathi_markings"))
		var/datum/preference/entry = GLOB.preference_entries_by_key[key]
		TEST_ASSERT_EQUAL(preferences.read_preference(entry.type), SPRITE_ACCESSORY_NONE, "An old character acquired a new layer.")
	for(var/key in list(FEATURE_UNATHI_HORNS_COLOR, FEATURE_UNATHI_FRILLS_COLOR, FEATURE_UNATHI_BODY_COLOR))
		var/datum/preference/entry = GLOB.preference_entries_by_key[key]
		TEST_ASSERT_EQUAL(preferences.read_preference(entry.type), legacy["feature_mcolor"], "An old character lost its inherited colour.")

	var/list/changes = list(
		"feature_mcolor" = "#000000",
		"feature_unathi_crest" = "Cobra Hood",
		"feature_unathi_facial" = "Long Webbed Frills",
		"feature_unathi_markings" = "Tiger Head and Face",
		"feature_lizard_body_markings" = "Unathi Banded",
		FEATURE_UNATHI_HORNS_COLOR = "#223344",
		FEATURE_UNATHI_FRILLS_COLOR = "#334455",
		FEATURE_UNATHI_BODY_COLOR = "#445566",
		FEATURE_UNATHI_MARKINGS_COLOR = "#556677",
		FEATURE_UNATHI_CREST_COLOR = "#667788",
		FEATURE_UNATHI_CREST_DETAIL_COLOR = "#778899",
		FEATURE_UNATHI_FACIAL_COLOR = "#889955",
		FEATURE_UNATHI_FACIAL_DETAIL_COLOR = "#998855",
	)
	for(var/key in changes)
		TEST_ASSERT(preferences.update_preference(GLOB.preference_entries_by_key[key], changes[key]), "Cannot set [key].")
	TEST_ASSERT(preferences.save_character() && preferences.save_preferences(), "Failed to flush the Unathi slot.")
	var/datum/preferences/reloaded = make_preferences(mock_client)
	var/mob/living/carbon/human/dummy/consistent/preview = allocate(/mob/living/carbon/human/dummy/consistent)
	reloaded.apply_prefs_to(preview)
	TEST_ASSERT_EQUAL(preview.dna.species.type, /datum/species/lizard, "Unathi failed to spawn from the old identifier.")
	TEST_ASSERT_EQUAL(reloaded.read_preference(/datum/preference/choiced/sierra_background/social), "unathi_kharsi", "Clan lost on save.")
	TEST_ASSERT_EQUAL(preview.dna.features[FEATURE_HORNS], "Left Broken", "The crest replaced existing horns.")
	TEST_ASSERT_EQUAL(preview.dna.features[FEATURE_TAIL_LIZARD], "Light Tiger", "The tail changed.")
	var/list/expected = list()
	for(var/key in changes)
		var/datum/preference/entry = GLOB.preference_entries_by_key[key]
		TEST_ASSERT_EQUAL(reloaded.read_preference(entry.type), changes[key], "New selection [key] changed on disk.")
		var/feature = key
		if(istype(entry, /datum/preference/choiced/species_feature))
			var/datum/preference/choiced/species_feature/choice = entry
			feature = choice.feature_key
		else if(key == "feature_mcolor")
			feature = FEATURE_MUTANT_COLOR
		expected[feature] = changes[key]
		TEST_ASSERT_EQUAL(preview.dna.features[feature], changes[key], "Preview did not receive [key].")
	preview.dna.unique_features = preview.dna.generate_unique_features()
	for(var/block_type in GLOB.dna_feature_blocks)
		var/datum/dna_block/feature/block = GLOB.dna_feature_blocks[block_type]
		if(!(block.feature_key in expected))
			continue
		preview.dna.features[block.feature_key] = null
		block.apply_to_mob(preview, preview.dna.unique_features)
		TEST_ASSERT_EQUAL(preview.dna.features[block.feature_key], expected[block.feature_key], "DNA round trip failed for [block.feature_key].")
		expected -= block.feature_key
	TEST_ASSERT(!length(expected), "Missing Unathi DNA blocks.")
	TEST_ASSERT(reloaded.update_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_MOTH), "Could not switch species.")
	var/datum/preference/color/mutant_color/colour = GLOB.preference_entries[/datum/preference/color/mutant_color]
	TEST_ASSERT(!colour.is_valid("#000000", reloaded), "Other species lost their colour restriction.")

/// Bilingual uses names, while native speech and upbringing use type paths.
/datum/unit_test/unathi_language/Run()
	var/datum/preference/choiced/language/language = allocate(/datum/preference/choiced/language)
	language.cached_values = list("Random", /datum/language/draconic::name)
	var/list/old_slot = list("language" = "Draconic")
	var/value = language.read(old_slot)
	TEST_ASSERT_EQUAL(value, "Синтаунати", "A legacy Bilingual slot fell back to Random.")
	TEST_ASSERT_EQUAL(GLOB.language_types_by_name[value], /datum/language/draconic, "The new name does not resolve to the original language.")
	TEST_ASSERT(language.write(old_slot, value), "Could not save the new language name.")
	TEST_ASSERT_EQUAL(language.read(old_slot), value, "The new language name did not survive reloading.")
	TEST_ASSERT_EQUAL(language.deserialize("unknown_language"), "Random", "An invalid language bypassed validation.")

/datum/unit_test/unathi_emotes/Run()
	var/mob/living/carbon/human/consistent/unathi = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/consistent/human = allocate(/mob/living/carbon/human/consistent)
	unathi.dna.features[FEATURE_TAIL_LIZARD] = "Smooth"
	unathi.set_species(/datum/species/lizard)
	for(var/key in list("hiss_u", "roar_u", "threat", "rumble", "whip", "whip_l"))
		TEST_ASSERT_EQUAL(length(GLOB.emote_list[key]), 1, "Duplicate or missing Unathi emote [key].")
		var/datum/emote/emote = get_available_emote(unathi, key)
		TEST_ASSERT_NOTNULL(emote, "Cannot use [key] in the emote panel.")
		TEST_ASSERT_NULL(get_available_emote(human, key), "A human could use [key].")
		TEST_ASSERT(emote.get_sound(unathi), "Missing sound for [key].")
		TEST_ASSERT(findtext(emote.select_param(unathi, "Test Target"), "Test Target"), "Lost target of [key].")
		TEST_ASSERT(unathi.emote(key, intentional = TRUE), "Could not dispatch [key].")
	for(var/key in list("hiss", "roar", "laugh"))
		TEST_ASSERT(get_available_emote(human, key) && get_available_emote(unathi, key), "Common [key] became inaccessible.")
	var/obj/item/organ/tail/tail = unathi.get_organ_slot(ORGAN_SLOT_EXTERNAL_TAIL)
	tail.Remove(unathi)
	qdel(tail)
	TEST_ASSERT(!get_available_emote(unathi, "whip") && !get_available_emote(unathi, "whip_l"), "A missing tail could strike the floor.")

/// Catch missing masks and incomplete wag animations at the accessory registry boundary.
/datum/unit_test/unathi_sprites/Run()
	for(var/feature in list(FEATURE_UNATHI_CREST, FEATURE_UNATHI_FACIAL, FEATURE_UNATHI_MARKINGS))
		var/list/choices = SSaccessories.feature_list[feature]
		TEST_ASSERT(SPRITE_ACCESSORY_NONE in choices, "No blank choice for [feature].")
		for(var/choice in choices)
			var/datum/sprite_accessory/accessory = choices[choice]
			if(accessory.icon_state == SPRITE_ACCESSORY_NONE)
				continue
			TEST_ASSERT(icon_exists(accessory.icon, "[accessory.icon_state]_head"), "Missing [feature] sprite for [choice].")
	for(var/choice in list("Unathi Smooth", "Unathi Tiger", "Unathi Spikes"))
		var/datum/sprite_accessory/tail = SSaccessories.feature_list[FEATURE_TAIL_LIZARD][choice]
		TEST_ASSERT_NOTNULL(tail, "Missing [choice] tail.")
		for(var/layer in list(EXTERNAL_FRONT, EXTERNAL_BEHIND))
			TEST_ASSERT(icon_exists(tail.icon, "m_tail_lizard_[tail.icon_state]_[layer]"), "Missing resting [choice] layer.")
			TEST_ASSERT(icon_exists(tail.icon, "m_tail_lizard_wagging_[tail.icon_state]_[layer]"), "Missing wagging [choice] layer.")
