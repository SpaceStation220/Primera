#define GOLDEN_GARDREN_RETRACT_TIME (0.8 SECONDS)
#define GOLDEN_GARDREN_UNDOCK_TIME (1.4 SECONDS)

/datum/action/vehicle/sealed/mecha/golden_gardren_separate
	name = "Разделение"
	desc = "Разделиться на Голдена и Гардрена. Нужны подтверждение обоих пилотов и свободная клетка рядом."
	button_icon = 'modular_bandastation/golden_gardren/icons/actions.dmi'
	button_icon_state = "separate"

/datum/action/vehicle/sealed/mecha/golden_gardren_separate/Trigger(mob/clicker, trigger_flags)
	. = ..()
	if(!.)
		return
	if(!istype(chassis, /obj/vehicle/sealed/mecha/golden_gardren) || !(owner in chassis.occupants))
		return
	INVOKE_ASYNC(GLOBAL_PROC, GLOBAL_PROC_REF(golden_gardren_try_separate), chassis, owner)

/obj/vehicle/sealed/mecha/golden_gardren/proc/separate_blocker(ignore_busy = FALSE, check_exit = TRUE)
	if(QDELETED(docked_golden) || QDELETED(docked_gardren))
		return "этот мех нельзя разделить"
	if(!isturf(loc))
		return "здесь нельзя разделиться"
	if(get_integrity() <= 0 || completely_disabled)
		return "мех неисправен"
	if(is_currently_ejecting || golden_gardren_is_ejecting(src) || !COOLDOWN_FINISHED(src, transformation_cooldown) || (!ignore_busy && (src in GLOB.golden_gardren_busy)))
		return "мех занят"
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/gun = get_machine_gun()
	if(gun?.firing_burst)
		return "дождитесь окончания пулемётной очереди"
	if(occupant_amount() < max_occupants)
		return "для разделения нужны два пилота"
	for(var/mob/living/pilot as anything in occupants)
		if(!golden_gardren_pilot_ready(src, pilot))
			return "оба пилота должны быть в состоянии управлять"
	if(check_exit && !golden_gardren_find_exit_turf(src, first_available = TRUE))
		return "нет места для разделения"
	return null

/proc/golden_gardren_try_separate(obj/vehicle/sealed/mecha/golden_gardren/combined, mob/living/initiator)
	if(QDELETED(combined) || !golden_gardren_pilot_ready(combined, initiator))
		return
	var/blocker = combined.separate_blocker()
	if(blocker)
		combined.balloon_alert(initiator, blocker)
		return
	var/mob/living/partner
	for(var/mob/living/occupant as anything in combined.occupants)
		if(occupant != initiator)
			partner = occupant
			break
	GLOB.golden_gardren_busy += combined
	var/failure = golden_gardren_confirm_pair(initiator, partner, "Разделение", CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(golden_gardren_separate_recheck), combined, initiator, partner))
	if(!failure)
		combined.play_transformation("golden_gardren-retract", GOLDEN_GARDREN_RETRACT_TIME)
		playsound(combined, 'modular_bandastation/golden_gardren/sound/retract.ogg', 75, FALSE)
		sleep(GOLDEN_GARDREN_RETRACT_TIME)
		var/blockage = golden_gardren_separate_recheck(combined, initiator, partner)
		if(blockage)
			failure = "Разделение сорвалось: [blockage]."
			if(!QDELETED(combined) && length(combined.occupants))
				combined.play_transformation("golden_gardren-deploy", GOLDEN_GARDREN_RETRACT_TIME)
	GLOB.golden_gardren_busy -= combined
	if(failure)
		golden_gardren_notify(list(initiator, partner), failure)
		return
	if(!combined.disassemble())
		golden_gardren_notify(list(initiator, partner), "Разделение сорвалось: нет места для Голдена.")

/proc/golden_gardren_separate_recheck(obj/vehicle/sealed/mecha/golden_gardren/combined, mob/living/initiator, mob/living/partner)
	if(QDELETED(combined) || !golden_gardren_pilot_ready(combined, initiator) || !golden_gardren_pilot_ready(combined, partner))
		return "пилоты сменились или утратили возможность управлять"
	return combined.separate_blocker(ignore_busy = TRUE)

/obj/vehicle/sealed/mecha/golden_gardren/proc/disassemble()
	if(separate_blocker(check_exit = FALSE))
		return FALSE
	var/turf/frame_turf = get_turf(src)
	var/turf/golden_turf = golden_gardren_find_exit_turf(src)
	if(!golden_turf)
		return FALSE
	var/obj/vehicle/sealed/mecha/golden/golden = docked_golden
	var/obj/vehicle/sealed/mecha/gardren/gardren = docked_gardren
	var/mob/living/main_pilot = find_seat_occupant(VEHICLE_CONTROL_DRIVE)
	var/mob/living/gunner = find_seat_occupant(VEHICLE_CONTROL_EQUIPMENT)
	var/integrity_share = get_integrity() / max_integrity

	undock_component(gardren, frame_turf)
	undock_component(golden, golden_turf)
	transfer_support_parts(gardren)
	return_machine_gun_ammo(golden, gardren, frame_turf)
	gardren.update_integrity(max(1, round(gardren.max_integrity * integrity_share)))
	golden.update_integrity(max(1, round(golden.max_integrity * integrity_share)))

	if(main_pilot)
		transfer_pilot(gardren, main_pilot)
	if(gunner)
		transfer_pilot(golden, gunner)
	for(var/mob/living/leftover as anything in occupants?.Copy())
		mob_exit(leftover, silent = TRUE)

	gardren.setDir(dir)
	golden.setDir(dir)
	// Match the last retraction frame, then clear the collar before jumping to the selected turf.
	var/offset_x = (frame_turf.x - golden_turf.x) * ICON_SIZE_X
	var/offset_y = (frame_turf.y - golden_turf.y) * ICON_SIZE_Y
	var/original_layer = golden.layer
	golden.layer = gardren.layer - 0.01
	golden.pixel_x = golden.base_pixel_x + offset_x
	golden.pixel_y = golden.base_pixel_y + offset_y + 6
	golden.play_transformation("golden-undock", GOLDEN_GARDREN_UNDOCK_TIME)
	gardren.play_transformation("gardren-undock", GOLDEN_GARDREN_UNDOCK_TIME)
	animate(golden, time = 0.1 SECONDS)
	animate(pixel_y = golden.base_pixel_y + offset_y + 32, time = 0.3 SECONDS, easing = SINE_EASING)
	animate(pixel_x = golden.base_pixel_x + offset_x * 0.6, pixel_y = golden.base_pixel_y + max(offset_y, offset_y / 2) + 40, layer = original_layer, time = 0.3 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(pixel_x = golden.base_pixel_x, pixel_y = golden.base_pixel_y, time = 0.4 SECONDS, easing = QUAD_EASING | EASE_IN)
	gardren.visible_message(span_notice("[golden.declent_ru(NOMINATIVE)] спрыгивает с плеч [gardren.declent_ru(GENITIVE)]!"))
	playsound(golden, 'modular_bandastation/golden_gardren/sound/undock.ogg', 75, FALSE)
	log_message("Separated into [golden] and [gardren].", LOG_MECHA)
	qdel(src)
	return TRUE

/obj/vehicle/sealed/mecha/golden_gardren/proc/return_machine_gun_ammo(obj/vehicle/sealed/mecha/golden/golden, obj/vehicle/sealed/mecha/gardren/gardren, turf/drop_turf)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/source = get_machine_gun()
	if(!source)
		return
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/golden_gun = golden.get_machine_gun()
	var/share = CEILING((source.projectiles + source.projectiles_cache) / 2, 1)
	golden_gardren_transfer_ammo(source, golden_gun, share)
	golden_gardren_transfer_ammo(source, gardren.get_machine_gun())
	golden_gardren_transfer_ammo(source, golden_gun)
	var/overflow = source.projectiles + source.projectiles_cache
	if(overflow > 0)
		var/obj/item/mecha_ammo/lmg/ammo_box = new(drop_turf)
		ammo_box.rounds = overflow
		ammo_box.qdel_on_empty = TRUE
		ammo_box.set_custom_materials(null)

/obj/vehicle/sealed/mecha/golden_gardren/proc/undock_component(obj/vehicle/sealed/mecha/component, turf/destination)
	UnregisterSignal(component, COMSIG_QDELETING)
	if(component == docked_golden)
		docked_golden = null
	else if(component == docked_gardren)
		docked_gardren = null
	component.forceMove(destination)
	component.completely_disabled = FALSE
	START_PROCESSING(SSobj, component)

#undef GOLDEN_GARDREN_RETRACT_TIME
#undef GOLDEN_GARDREN_UNDOCK_TIME
