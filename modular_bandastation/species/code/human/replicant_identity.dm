/datum/mind
	/// Private, original name. Public records and speech keep the character's chosen real_name.
	var/replicant_true_name

/// Store both fields together, so a failed edit cannot leave half of an identity in another slot.
/datum/preference/replicant_identity
	savefile_key = "replicant_identity"
	savefile_identifier = PREFERENCE_CHARACTER
	category = "replicant"
	can_randomize = FALSE
	should_update_preview = FALSE
	/// Each initial occupies exactly one Latin letter, even for sounds normally written with several.
	var/static/list/initials = list(
		"А" = "A", "Б" = "B", "В" = "V", "Г" = "G", "Д" = "D", "Е" = "E", "Ё" = "E", "Ж" = "Z",
		"З" = "Z", "И" = "I", "Й" = "Y", "К" = "K", "Л" = "L", "М" = "M", "Н" = "N", "О" = "O",
		"П" = "P", "Р" = "R", "С" = "S", "Т" = "T", "У" = "U", "Ф" = "F", "Х" = "K", "Ц" = "T",
		"Ч" = "C", "Ш" = "S", "Щ" = "S", "Ы" = "Y", "Э" = "E", "Ю" = "Y", "Я" = "Y",
	)
	/// The editor and server share the same color vocabulary. Other words are free-form.
	var/static/list/color_words = splittext("black блэк блек чёрный черный чёрная черная тёмный темный dark дарк ebony эбони угольный антрацит графит обсидиан оникс onyx \
		white уайт вайт белый белая светлый ivory айвори снежный жемчуг pearl перл кремовый \
		gray grey грей серый серая пепельный ash эш silver сильвер серебро серебристый стальной steel стил \
		red ред рэд красный красная алый алая scarlet скарлет скарлетт crimson кримсон багряный багровый бордовый рубин ruby руби вишнёвый вишневый кармин марсала \
		orange оранж оранжевый рыжий медный copper коралл coral персиковый \
		yellow йеллоу жёлтый желтый золотой золото gold голд янтарный янтарь amber эмбер амбер лимонный \
		green грин зелёный зеленый зелёная зеленая изумрудный изумруд emerald эмеральд мята мятный mint минт jade джейд нефрит оливковый лайм lime \
		blue блю синий синяя голубой голубая лазурь лазурный azure азур небесный navy нави кобальт сапфир sapphire индиго indigo ультрамарин ultramarine \
		cyan циан бирюза бирюзовый turquoise аквамарин aquamarine teal тил aqua аква \
		violet вайолет виолет фиолетовый фиолетовая лиловый сиреневый purple пёрпл пурпурный аметист amethyst лаванда lavender \
		pink пинк розовый розовая rose роуз роза magenta маджента фуксия fuchsia малиновый \
		brown браун коричневый каштановый бежевый беж beige охра шоколад бронза bronze песочный", " ")

/datum/preference/replicant_identity/is_accessible(datum/preferences/preferences)
	return ..() && preferences.read_preference(/datum/preference/choiced/species) == /datum/species/human/replicant

/datum/preference/replicant_identity/create_default_value()
	return list("true_name" = "", "iris_digits" = "")

/datum/preference/replicant_identity/compile_constant_data()
	return list("colors" = color_words, "initials" = initials, "max_length" = MAX_NAME_LEN)

/datum/preference/replicant_identity/proc/valid_name(value)
	if(!istext(value) || !length(value) || length_char(value) > MAX_NAME_LEN)
		return FALSE
	var/static/regex/name_pattern = regex(@"^[A-Za-zА-Яа-яЁё]+(?:[ '-][A-Za-zА-Яа-яЁё]+)*$")
	if(!name_pattern.Find(value) || name_pattern.match != value)
		return FALSE
	for(var/word in splittext(replacetext(LOWER_TEXT(value), "-", " "), " "))
		if(word in color_words)
			return TRUE
	return FALSE

/// Derive the whole mark from the private name and the player's digits. Never trust a supplied prefix.
/datum/preference/replicant_identity/proc/iris_code(list/identity)
	if(!islist(identity) || length(identity) != 2 || !valid_name(identity["true_name"]))
		return
	var/digits = identity["iris_digits"]
	var/static/regex/digit_pattern = regex(@"^[0-9]{3}$")
	if(!istext(digits) || length(digits) != 3 || !digit_pattern.Find(digits))
		return
	var/list/parts = splittext(replacetext(uppertext(identity["true_name"]), "-", " "), " ")
	if(length(parts) < 2)
		return
	var/first = copytext_char(parts[1], 1, 2)
	var/last = copytext_char(parts[length(parts)], 1, 2)
	var/prefix = "[initials[first] || first][initials[last] || last]"
	var/static/regex/initial_pattern = regex(@"^[A-Z]{2}$")
	if(initial_pattern.Find(prefix))
		return "[prefix][digits]"

/datum/preference/replicant_identity/is_valid(value, datum/preferences/preferences)
	// Every character needs an empty default, but only a complete identity allows a replicant to spawn.
	if(islist(value) && length(value) == 2 && value["true_name"] == "" && value["iris_digits"] == "")
		return TRUE
	return !isnull(iris_code(value))

/datum/preference/replicant_identity/deserialize(input, datum/preferences/preferences)
	if(!islist(input) || length(input) != 2 || !istext(input["true_name"]))
		return null
	var/name = trim(input["true_name"])
	// Older slots allowed arbitrary letters, a single name or no mark. Keep them editable until complete.
	var/legacy_code = input["iris_code"]
	if(istext(legacy_code) && valid_name(name))
		var/static/regex/legacy_pattern = regex(@"^[A-Za-z]{2}[0-9]{3}$")
		if(!length(legacy_code) || (length(legacy_code) == 5 && legacy_pattern.Find(legacy_code)))
			return list("true_name" = name, "iris_digits" = length(legacy_code) ? copytext(legacy_code, 3) : "")
	var/list/identity = list("true_name" = name, "iris_digits" = input["iris_digits"])
	return is_valid(identity) ? identity : null

/datum/preference/replicant_identity/serialize(list/input)
	return input.Copy()

/datum/preference/replicant_identity/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	// Apply only once after the final job slot and body have been confirmed.
	return

/// The private name follows the mind. The code belongs to the original tissue, outside the public DNA profile.
/datum/mind/proc/capture_replicant_identity(mob/living/carbon/human/body, list/identity)
	if(!is_species(body, /datum/species/human/replicant))
		return
	var/datum/preference/replicant_identity/identity_pref = GLOB.preference_entries[/datum/preference/replicant_identity]
	var/code = identity_pref.iris_code(identity)
	if(!code)
		return
	replicant_true_name = identity["true_name"]
	var/datum/species/human/replicant/species = body.dna.species
	species.tissue_code = code
	species.mark_native_organs(body.organs)

/// Check the selected profile without loading it into the editor or copying the private name into job data.
/datum/preferences/proc/replicant_profile_error(datum/job_character_selection/selection, datum/job/job, list/profile)
	if(selection.randomized || selection.species != /datum/species/human/replicant || !ispath(job.spawn_type, /mob/living/carbon/human))
		return
	var/datum/preference/replicant_identity/identity_pref = GLOB.preference_entries[/datum/preference/replicant_identity]
	var/list/identity = profile ? identity_pref.read(profile, src) : read_preference(identity_pref.type)
	if(!identity_pref.iris_code(identity))
		return "Слот [selection.slot]. На вкладке «Персонаж» укажите настоящее имя репликанта по цвету из двух или более частей и три цифры маркировки."
