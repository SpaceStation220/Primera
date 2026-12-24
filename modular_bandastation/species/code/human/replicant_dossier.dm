#define REPLICANT_SHORT_LIMIT 48
#define REPLICANT_PURPOSE_LIMIT 160
#define REPLICANT_NOTES_LIMIT 800
#define REPLICANT_MEMORY_LIMIT 400

/// Private roleplay notes. Saving them is independent of the two mandatory identity fields.
/datum/preference/replicant_dossier
	savefile_key = "replicant_dossier"
	savefile_identifier = PREFERENCE_CHARACTER
	category = "replicant"
	can_randomize = FALSE
	should_update_preview = FALSE
	var/static/list/field_limits = list(
		"creation_date" = REPLICANT_SHORT_LIMIT,
		"actual_age" = REPLICANT_SHORT_LIMIT,
		"biological_age" = REPLICANT_SHORT_LIMIT,
		"service_life" = REPLICANT_SHORT_LIMIT,
		"purpose" = REPLICANT_PURPOSE_LIMIT,
		"notes" = REPLICANT_NOTES_LIMIT,
	)

/datum/preference/replicant_dossier/is_accessible(datum/preferences/preferences)
	return ..() && preferences.read_preference(/datum/preference/choiced/species) == /datum/species/human/replicant

/datum/preference/replicant_dossier/create_default_value()
	var/list/dossier = list()
	for(var/field in field_limits)
		dossier[field] = ""
	dossier["memories"] = list("", "", "")
	return dossier

/datum/preference/replicant_dossier/compile_constant_data()
	return list(
		"short_limit" = REPLICANT_SHORT_LIMIT,
		"purpose_limit" = REPLICANT_PURPOSE_LIMIT,
		"notes_limit" = REPLICANT_NOTES_LIMIT,
		"memory_limit" = REPLICANT_MEMORY_LIMIT,
	)

/datum/preference/replicant_dossier/is_valid(value, datum/preferences/preferences)
	if(!islist(value) || length(value) != length(field_limits) + 1)
		return FALSE
	for(var/field, limit in field_limits)
		if(!istext(value[field]) || length_char(value[field]) > limit)
			return FALSE
	var/list/fragments = value["memories"]
	if(!islist(fragments) || length(fragments) != 3)
		return FALSE
	for(var/index in 1 to 3)
		if(!istext(fragments[index]) || length_char(fragments[index]) > REPLICANT_MEMORY_LIMIT)
			return FALSE
	return TRUE

/datum/preference/replicant_dossier/proc/clean_entry(entry, limit)
	var/static/regex/control_characters = regex(@"[\x00-\x08\x0B-\x1F\x7F]", "g")
	var/carriage_return = ascii2text(13)
	entry = replacetext(replacetext(entry, "[carriage_return]\n", "\n"), carriage_return, "\n")
	return trim(STRIP_HTML_FULL(control_characters.Replace(entry, ""), limit + 1))

/datum/preference/replicant_dossier/deserialize(input, datum/preferences/preferences)
	if(!is_valid(input, preferences))
		return null
	var/list/dossier = create_default_value()
	for(var/field, limit in field_limits)
		dossier[field] = clean_entry(input[field], limit)
	for(var/index in 1 to 3)
		dossier["memories"][index] = clean_entry(input["memories"][index], REPLICANT_MEMORY_LIMIT)
	return dossier

/datum/preference/replicant_dossier/serialize(list/input)
	var/list/dossier = input.Copy()
	var/list/fragments = input["memories"]
	dossier["memories"] = fragments.Copy()
	return dossier

/datum/preference/replicant_dossier/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	// No public character data or DNA. Capture the selected slot once, after mind transfer.
	return

#undef REPLICANT_SHORT_LIMIT
#undef REPLICANT_PURPOSE_LIMIT
#undef REPLICANT_NOTES_LIMIT
#undef REPLICANT_MEMORY_LIMIT

/datum/mind
	/// Frozen at spawn. Never feed player-authored text to the memory, story or painting systems.
	var/list/replicant_dossier
	/// The original player, since a mind's key can change during the round.
	var/replicant_dossier_owner
	/// Only for private recollections, independent of the current body's organs.
	var/last_replicant_memory
	COOLDOWN_DECLARE(replicant_memory_cooldown)

/datum/mind/proc/capture_replicant_dossier(datum/preferences/preferences, owner_ckey)
	if(!replicant_true_name || !owner_ckey || !is_species(current, /datum/species/human/replicant))
		return
	var/datum/preference/replicant_dossier/pref = GLOB.preference_entries[/datum/preference/replicant_dossier]
	var/list/notes = pref.serialize(preferences.read_preference(pref.type))
	var/list/fragments = list()
	for(var/fragment in notes["memories"])
		if(length(fragment))
			fragments |= fragment
	notes["memories"] = fragments
	replicant_dossier_owner = owner_ckey
	replicant_dossier = notes
	replicant_dossier["true_name"] = replicant_true_name
	var/mob/living/carbon/human/body = current
	var/datum/species/human/replicant/species = body.dna.species
	replicant_dossier["code"] = species.tissue_code

/// A ghost, a different mind in this body, or a new player controlling this mind cannot read the notes.
/datum/mind/proc/owns_replicant_dossier(mob/viewer)
	if(!replicant_dossier || viewer != current || !isliving(viewer) || viewer.mind != src)
		return FALSE
	var/client/reader = GET_CLIENT(viewer)
	return reader && reader.ckey == replicant_dossier_owner
