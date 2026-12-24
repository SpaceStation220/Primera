/obj/machinery/dna_scannernew
	name = "\improper DNA scanner"
	desc = "It scans DNA structures."
	icon = 'icons/obj/machines/cloning.dmi'
	icon_state = "scanner"
	base_icon_state = "scanner"
	density = TRUE
	obj_flags = BLOCKS_CONSTRUCTION // Becomes undense when the door is open
	interaction_flags_mouse_drop = NEED_DEXTERITY
	occupant_typecache = list(/mob/living, /obj/item/bodypart/head, /obj/item/organ/brain)
	circuit = /obj/item/circuitboard/machine/dnascanner

	var/locked = FALSE
	var/damage_coeff = 1
	var/scan_level
	var/precision_coeff = 1
	var/message_cooldown
	var/breakout_time = 120 SECONDS
	var/obj/machinery/computer/dna_console/linked_console = null
	/// The target prototype is read-only. Only a fresh species instance can be given to the patient.
	var/datum/species/transformation_target
	/// Weak reference to the original species instance. A different body or species invalidates the cycle.
	var/datum/weakref/transformation_source
	/// Distinguishes retries on the same patient, even after the console reconnects to another scanner.
	var/transformation_id
	/// Absolute end and duration in deciseconds, fixed when the scanner starts.
	var/transformation_end
	var/transformation_duration

/obj/machinery/dna_scannernew/RefreshParts()
	. = ..()
	scan_level = 0
	damage_coeff = 0
	precision_coeff = 0
	for(var/datum/stock_part/scanning_module/scanning_module in component_parts)
		scan_level += scanning_module.tier
	for(var/datum/stock_part/matter_bin/matter_bin in component_parts)
		precision_coeff = matter_bin.tier
	for(var/datum/stock_part/micro_laser/micro_laser in component_parts)
		damage_coeff = micro_laser.tier

/obj/machinery/dna_scannernew/examine(mob/user)
	. = ..()
	if(in_range(user, src) || isobserver(user))
		. += span_notice("The status display reads: Radiation pulse accuracy increased by factor <b>[precision_coeff**2]</b>.<br>Radiation pulse damage decreased by factor <b>[damage_coeff**2]</b>.")

/obj/machinery/dna_scannernew/update_icon_state()
	//no power or maintenance
	if(machine_stat & (NOPOWER|BROKEN))
		icon_state = "[base_icon_state][state_open ? "_open" : null]_unpowered"
		return ..()

	if((machine_stat & MAINT) || panel_open)
		icon_state = "[base_icon_state][state_open ? "_open" : null]_maintenance"
		return ..()

	//running and someone in there
	if(occupant)
		icon_state = "[base_icon_state]_occupied"
		return ..()

	//running
	icon_state = "[base_icon_state][state_open ? "_open" : null]"
	return ..()

/obj/machinery/dna_scannernew/proc/toggle_open(mob/user)
	if(panel_open)
		to_chat(user, span_notice("Close the maintenance panel first."))
		return

	if(state_open)
		close_machine()
		return

	else if(locked)
		to_chat(user, span_notice("The bolts are locked down, securing the door shut."))
		return

	open_machine()

/obj/machinery/dna_scannernew/container_resist_act(mob/living/user)
	if(HAS_TRAIT(user, TRAIT_PRIMITIVE) || user.ai_controller)
		if(locked)
			return //Your primitive brain cant escape a dna scanner noob
	else if(!locked) //Not locked and not primitive? escape immediately
		open_machine()

	user.change_next_special_move(CLICK_CD_BREAKOUT)
	user.visible_message(span_notice("You see [user] kicking against the door of [src]!"), \
		span_notice("You lean on the back of [src] and start pushing the door open... (this will take about [DisplayTimeText(breakout_time)].)"), \
		span_hear("You hear a metallic creaking from [src]."))
	if(do_after(user,(breakout_time), target = src))
		if(!user || IS_UNCONSCIOUS_OR_CRIT(user) || user.loc != src || state_open || !locked || HAS_TRAIT(user, TRAIT_PRIMITIVE) || user.ai_controller)
			return
		locked = FALSE
		user.visible_message(span_warning("[user] successfully broke out of [src]!"), \
			span_notice("You successfully break out of [src]!"))
		open_machine()

/obj/machinery/dna_scannernew/proc/locate_computer(type_)
	for(var/direction in GLOB.cardinals)
		var/C = locate(type_, get_step(src, direction))
		if(C)
			return C
	return null

/obj/machinery/dna_scannernew/close_machine(atom/movable/target, density_to_set = TRUE)
	if(!state_open)
		return FALSE

	..()

	// DNA manipulators cannot operate on severed heads or brains
	if(iscarbon(occupant))
		if(linked_console)
			linked_console.on_scanner_close()

	return TRUE

/obj/machinery/dna_scannernew/open_machine(drop = TRUE, density_to_set = FALSE)
	if(state_open)
		return FALSE
	if(locked) //haha bro u cant open it its locked xD
		return FALSE

	..()

	if(linked_console)
		linked_console.reset_scanner_subject()

	return TRUE

/obj/machinery/dna_scannernew/relaymove(mob/living/user, direction)
	if(IS_UNCONSCIOUS_OR_CRIT(user) || locked)
		if(message_cooldown <= world.time)
			message_cooldown = world.time + 50
			to_chat(user, span_warning("[src]'s door won't budge!"))
		return
	open_machine()

/obj/machinery/dna_scannernew/screwdriver_act(mob/living/user, obj/item/tool)
	return occupant ? NONE : default_deconstruction_screwdriver(user, tool)

/obj/machinery/dna_scannernew/crowbar_act(mob/living/user, obj/item/tool)
	return default_pry_open(user, tool, close_after_pry = FALSE, open_density = FALSE, closed_density = TRUE, deconstruct_on_fail = TRUE)

/obj/machinery/dna_scannernew/interact(mob/user)
	toggle_open(user)

/obj/machinery/dna_scannernew/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/organ/brain))
		return ..()
	if(!state_open || panel_open || !user.transferItemToLoc(tool, src))
		return ITEM_INTERACT_BLOCKING
	close_machine(tool)
	return ITEM_INTERACT_SUCCESS

/obj/machinery/dna_scannernew/mouse_drop_receive(atom/target, mob/user, params)
	if(!iscarbon(target) && !(istype(target, /obj/item/organ/brain) && isturf(target.loc)))
		return
	close_machine(target)

/// All three stock parts contribute equally. A full tier 1 cycle takes a minute, tier 4 takes 15 seconds.
/obj/machinery/dna_scannernew/proc/get_transformation_duration()
	return CEILING((180 SECONDS) / max(3, scan_level + precision_coeff + damage_coeff), 1 SECONDS)

/// Check the actual patient, independently of any selection or cached subject in the console.
/obj/machinery/dna_scannernew/proc/can_transform_occupant()
	var/mob/living/carbon/human/patient = occupant
	if(state_open || !is_operational || !linked_console?.is_operational || !istype(patient) || QDELETED(patient) || patient.loc != src)
		return FALSE
	if(!patient.has_dna() || (patient.mob_biotypes & MOB_ROBOTIC) || HAS_TRAIT(patient, TRAIT_LESSER_HUMANOID))
		return FALSE
	if(patient.transformation_timer || HAS_TRAIT(patient, TRAIT_NO_TRANSFORM))
		return FALSE
	// Plasmamen are standard crew despite being inaccessible to the usual mutation sequencer.
	return patient.dna.species.id == SPECIES_PLASMAMAN || linked_console.can_modify_occupant()

/// Use the same non-premium catalog as character setup, excluding synthetic and felinid targets.
/obj/machinery/dna_scannernew/proc/get_transformation_target(species_id)
	if(!istext(species_id) || !(species_id in CONFIG_GET(keyed_list/roundstart_races)) || species_id == SPECIES_FELINE)
		return null
	var/datum/species/target = GLOB.species_prototypes[GLOB.species_list[species_id]]
	var/mob/living/carbon/human/patient = occupant
	if(!istype(patient) || !patient.dna || !(species_id in get_selectable_species()))
		return null
	if(!target || target.required_donator_level || (target.inherent_biotypes & MOB_ROBOTIC))
		return null
	// Target availability must not reveal a concealed species or allow it to be manufactured.
	if(target.get_public_species() != target || target.type == patient.dna.species.get_public_species().type)
		return null
	if(HAS_TRAIT(patient, TRAIT_VAMPIRE) && !target.is_vampire_compatible())
		return null
	return target

/obj/machinery/dna_scannernew/proc/start_transformation(species_id, mob/operator)
	if(transformation_target || !can_transform_occupant() || linked_console.genetic_damage_pulse_index)
		return FALSE
	var/datum/species/target = get_transformation_target(species_id)
	if(!target)
		return FALSE
	var/mob/living/carbon/human/patient = occupant
	var/static/next_cycle_id = 0
	transformation_id = ++next_cycle_id
	transformation_source = WEAKREF(patient.dna.species)
	transformation_target = target
	transformation_duration = get_transformation_duration()
	transformation_end = world.time + transformation_duration
	locked = TRUE
	update_use_power(ACTIVE_POWER_USE)
	if(!transformation_target)
		return FALSE
	begin_processing()
	log_combat(operator, patient, "started converting", src, "to [target.id]")
	to_chat(patient, span_warning("Капсула начинает преобразование тела."))
	return TRUE

/obj/machinery/dna_scannernew/process(seconds_per_tick)
	if(!transformation_target)
		return PROCESS_KILL
	if(!can_transform_occupant() || !locked)
		finish_transformation(interrupted = TRUE)
	else if(world.time >= transformation_end)
		finish_transformation(interrupted = FALSE)

/// Clear the cycle before changing organs. Power changes and removal may fire again during cleanup.
/obj/machinery/dna_scannernew/proc/finish_transformation(interrupted)
	if(!transformation_target)
		return
	var/mob/living/carbon/human/patient = occupant
	var/datum/species/target = transformation_target
	var/datum/species/source_species = transformation_source.resolve()
	var/progress = clamp(1 - (transformation_end - world.time) / transformation_duration, 0, 1)
	transformation_target = null
	transformation_source = null
	transformation_id = null
	transformation_end = null
	transformation_duration = null
	locked = FALSE
	end_processing()
	update_use_power(IDLE_POWER_USE)
	linked_console?.reset_scanner_subject()
	if(!istype(patient) || QDELETED(patient) || patient.loc != src || !source_species || patient.dna?.species != source_species)
		return
	if(patient.transformation_timer || HAS_TRAIT(patient, TRAIT_NO_TRANSFORM))
		return
	if(interrupted)
		if(progress > 0 && patient.partial_species_change(target, progress))
			to_chat(patient, span_danger("Аварийная остановка! Ваше тело изменилось лишь частично."))
		balloon_alert_to_viewers("преобразование прервано")
		return
	if(!get_transformation_target(target.id))
		return
	patient.set_species(target.type, replace_missing = GROW_NEW_SPECIES_ORGANS_ONLY)
	patient.dna.update_dna_identity(capture_original = FALSE)
	patient.updatehealth()
	to_chat(patient, span_notice("Преобразование тела завершено."))
	balloon_alert_to_viewers("преобразование завершено")

/obj/machinery/dna_scannernew/on_set_is_operational(old_value)
	. = ..()
	if(!is_operational)
		finish_transformation(interrupted = TRUE)

/obj/machinery/dna_scannernew/set_occupant(atom/movable/new_occupant)
	if(new_occupant != occupant)
		finish_transformation(interrupted = TRUE)
	return ..()

//This is only called by the scanner. if you ever want to use this outside of that context you'll need to refactor things a bit
/obj/machinery/dna_scannernew/proc/set_linked_console(new_console)
	if(linked_console)
		finish_transformation(interrupted = TRUE)
		UnregisterSignal(linked_console, COMSIG_QDELETING)
	linked_console = new_console
	if(linked_console)
		RegisterSignal(linked_console, COMSIG_QDELETING, PROC_REF(react_to_console_del))

/obj/machinery/dna_scannernew/proc/react_to_console_del(datum/source)
	SIGNAL_HANDLER
	set_linked_console(null)

//Just for transferring between genetics machines.
/obj/item/disk/data
	name = "\improper DNA data disk"
	icon_state = "datadisk0" //Gosh I hope syndies don't mistake them for the nuke disk.
	custom_materials = list(/datum/material/iron = SMALL_MATERIAL_AMOUNT * 3, /datum/material/glass = SMALL_MATERIAL_AMOUNT, /datum/material/silver = SMALL_MATERIAL_AMOUNT * 0.5)
	var/list/genetic_makeup_buffer = list()
	var/list/mutations = list()
	var/max_mutations = 10
	read_only = FALSE //Well,it's still a floppy disk

/obj/item/disk/data/Initialize(mapload)
	. = ..()
	icon_state = "datadisk[rand(0,7)]"
	set_sticker_icon_state(pick("o_dna1", "o_dna2"))
	if(length(genetic_makeup_buffer))
		var/datum/blood_type = genetic_makeup_buffer["blood_type"]
		if(blood_type)
			blood_type = get_blood_type(blood_type) || random_human_blood_type()

/obj/item/disk/data/debug
	name = "\improper CentCom DNA disk"
	desc = "A debug item for genetics"
	custom_materials = null

/obj/item/disk/data/debug/Initialize(mapload)
	. = ..()
	// Grabs all instances of mutations and adds them to the disk
	for(var/datum/mutation/mut as anything in subtypesof(/datum/mutation))
		var/datum/mutation/ref = GET_INITIALIZED_MUTATION(mut)
		mutations += ref
