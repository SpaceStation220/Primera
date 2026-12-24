/// Exercise the real slot save and reload without opening any player files.
/datum/preferences/replicant_test/load_path(ckey, filename = "preferences.json")
	path = "data/replicant_tests/[ckey]-[filename]"

/datum/preferences/replicant_test/Destroy(force)
	var/save_path = path
	if(parent?.prefs == src)
		parent.prefs = null
	parent = null
	. = ..()
	fdel(save_path)
	fdel(PREFS_BACKUP_PATH(save_path))

/datum/unit_test/replicant_dossier
	var/datum/preference/choiced/species/species_pref
	var/list/original_choices

/datum/unit_test/replicant_dossier/Destroy()
	if(species_pref)
		species_pref.cached_values = original_choices
	return ..()

/datum/unit_test/replicant_dossier/Run()
	// CI can start without the server's roundstart species list. Keep the real slot validation in use.
	species_pref = GLOB.preference_entries[/datum/preference/choiced/species]
	original_choices = species_pref.cached_values
	species_pref.cached_values = species_pref.get_choices() | list(/datum/species/human, /datum/species/human/replicant)

	var/datum/client_interface/player = allocate(/datum/client_interface)
	var/datum/preferences/prefs = allocate(/datum/preferences/replicant_test, player)
	var/datum/preference/replicant_dossier/pref = GLOB.preference_entries[/datum/preference/replicant_dossier]
	var/datum/preference/replicant_identity/identity_pref = GLOB.preference_entries[/datum/preference/replicant_identity]
	var/list/entries = pref.create_default_value()
	TEST_ASSERT(prefs.update_preference(species_pref, SPECIES_HUMAN), "Could not select a human.")
	TEST_ASSERT_EQUAL(prefs.read_preference(species_pref.type), /datum/species/human, "Expected a human before testing dossier access.")
	TEST_ASSERT(!prefs.update_preference(pref, entries), "A human could edit a replicant dossier.")
	player.donator_level = DONATOR_TIER_4
	TEST_ASSERT(!prefs.update_preference(species_pref, SPECIES_REPLICANT), "Tier 4 could select a replicant.")
	player.donator_level = DONATOR_TIER_5
	TEST_ASSERT(prefs.update_preference(species_pref, SPECIES_REPLICANT), "Tier 5 could not select a replicant.")
	TEST_ASSERT_EQUAL(prefs.read_preference(species_pref.type), /datum/species/human/replicant, "The selected replicant was replaced by another species.")
	TEST_ASSERT(prefs.update_preference(identity_pref, list("true_name" = "Миднайт Блэк", "iris_digits" = "209")), "Setting the mandatory identity failed.")
	TEST_ASSERT(prefs.update_preference(pref, entries), "A blank dossier must be valid.")
	var/datum/job_character_selection/choice = prefs.select_job_character(SSjob.get_job(JOB_ASSISTANT), forced_slot = 1)
	var/selection_error = choice.error
	qdel(choice)
	TEST_ASSERT_NULL(selection_error, "An empty dossier blocked joining. [selection_error]")
	entries["notes"] = "  <b>Запись</b>\nЛичная  "
	entries["memories"] = list("Снег", "Шум дождя", "Снег")
	TEST_ASSERT(prefs.update_preference(pref, entries), "A partially filled dossier was rejected.")
	entries["memories"][1] = "Changed"
	entries["memories"][3] = 123
	TEST_ASSERT(!prefs.update_preference(pref, entries), "A non-text entry was accepted.")
	entries["memories"][3] = repeat_string(401, "я")
	TEST_ASSERT(!prefs.update_preference(pref, entries), "An oversized memory was accepted.")
	TEST_ASSERT(prefs.save_character(), "Could not save the dossier.")
	prefs.switch_to_slot(2)
	player.donator_level = DONATOR_TIER_4
	choice = prefs.select_job_character(SSjob.get_job(JOB_ASSISTANT), latejoin = TRUE, forced_slot = 1)
	var/fallback_species = choice.species
	qdel(choice)
	TEST_ASSERT_EQUAL(fallback_species, /datum/species/human, "A saved replicant slot bypassed the tier requirement on late join.")
	player.donator_level = DONATOR_TIER_5
	var/list/other_slot = prefs.read_preference(pref.type)
	TEST_ASSERT_EQUAL(other_slot["notes"], "", "A second character inherited the first slot's notes.")
	TEST_ASSERT_EQUAL(other_slot["memories"][1], "", "A second character inherited a memory.")
	prefs.save_preferences()
	var/datum/preferences/reloaded = allocate(/datum/preferences/replicant_test, player)
	reloaded.switch_to_slot(1)
	TEST_ASSERT_EQUAL(reloaded.read_preference(species_pref.type), /datum/species/human/replicant, "Reloading the slot changed the species.")
	var/list/restored = reloaded.read_preference(pref.type)
	TEST_ASSERT_EQUAL(restored["notes"], "Запись\nЛичная", "Markup or whitespace was not sanitized correctly.")
	TEST_ASSERT_EQUAL(restored["memories"][1], "Снег", "Reload or a rejected edit changed a saved memory.")

	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent)
	patient.mind_initialize()
	patient.set_species(/datum/species/human/replicant)
	patient.mock_client = player
	player.mob = patient
	var/datum/mind/mind = patient.mind
	mind.capture_replicant_identity(patient, reloaded.read_preference(identity_pref.type))
	mind.capture_replicant_dossier(reloaded, player.ckey)
	var/datum/memory_panel/panel = allocate(/datum/memory_panel, patient, mind)
	var/list/panel_data = panel.ui_data(patient)
	var/list/snapshot = panel_data["replicant_dossier"]
	TEST_ASSERT_NOTNULL(snapshot, "Owner could not open their private dossier.")
	TEST_ASSERT_EQUAL(snapshot["code"], "MB209", "The dossier did not retain the owner's marking.")
	TEST_ASSERT_EQUAL(length(snapshot["memories"]), 2, "Duplicate memories were not filtered.")
	TEST_ASSERT(!findtext(json_encode(panel_data["memories"]), "Снег"), "A private memory entered the art and story system.")
	TEST_ASSERT(reloaded.update_preference(pref, pref.create_default_value()), "Clearing all optional fields failed.")
	TEST_ASSERT_EQUAL(snapshot["memories"][1], "Снег", "Editing a slot changed the current round.")

	var/datum/client_interface/stranger = allocate(/datum/client_interface)
	patient.mock_client = stranger
	var/list/stale_data = panel.ui_data(patient)
	TEST_ASSERT("replicant_dossier" in stale_data, "The old window did not receive an explicit reset.")
	TEST_ASSERT_NULL(stale_data["replicant_dossier"], "The open window kept its private data after losing the owner.")
	var/datum/memory_panel/other_panel = allocate(/datum/memory_panel, patient, mind)
	var/list/other_data = other_panel.ui_data(patient)
	TEST_ASSERT_NULL(other_data["replicant_dossier"], "Another player controlling the same mind could open the dossier.")
	mind.recall_replicant_memory(patient, "Test")
	TEST_ASSERT_NULL(mind.last_replicant_memory, "A recollection was sent to a different player.")
	patient.mock_client = player
	patient.Sleeping(5 SECONDS)
	TEST_ASSERT_NULL(mind.last_replicant_memory, "Falling asleep was mistaken for a blackout.")
	patient.SetSleeping(0)
	patient.death()
	patient.revive(ADMIN_HEAL_ALL)
	TEST_ASSERT_NULL(mind.last_replicant_memory, "An admin revival should not trigger a recollection.")
	patient.death()
	patient.revive(HEAL_ALL)
	var/first = mind.last_replicant_memory
	TEST_ASSERT(first in snapshot["memories"], "Revival did not recall an authored memory.")
	mind.recall_replicant_memory(patient, "Test")
	TEST_ASSERT_EQUAL(mind.last_replicant_memory, first, "A second memory bypassed the cooldown.")
	COOLDOWN_RESET(mind, replicant_memory_cooldown)
	mind.recall_replicant_memory(patient, "Test")
	TEST_ASSERT_NOTEQUAL(mind.last_replicant_memory, first, "Two different memories repeated immediately.")
	COOLDOWN_RESET(mind, replicant_memory_cooldown)
	mind.capture_replicant_dossier(reloaded, player.ckey)
	mind.recall_replicant_memory(patient, "Test")
	TEST_ASSERT(COOLDOWN_FINISHED(mind, replicant_memory_cooldown), "An empty dossier triggered a recollection.")
	patient.mock_client = null
	player.mob = null
