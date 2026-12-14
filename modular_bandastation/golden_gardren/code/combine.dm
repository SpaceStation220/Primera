#define GOLDEN_GARDREN_CONFIRM_TIME (15 SECONDS)
#define GOLDEN_GARDREN_COMBINE_TIME (1.5 SECONDS)

GLOBAL_LIST_EMPTY(golden_gardren_busy)

/datum/action/vehicle/sealed/mecha/golden_gardren_combine
	name = "Объединение"
	desc = "Объединиться с соседним мехом пары в Голден-Гардрен. Нужно подтверждение обоих пилотов."
	button_icon = 'modular_bandastation/golden_gardren/icons/actions.dmi'
	button_icon_state = "combine"

/datum/action/vehicle/sealed/mecha/golden_gardren_combine/Trigger(mob/clicker, trigger_flags)
	. = ..()
	if(!.)
		return
	if(!chassis || !(owner in chassis.occupants))
		return
	INVOKE_ASYNC(GLOBAL_PROC, GLOBAL_PROC_REF(golden_gardren_try_combine), chassis, owner)

/proc/golden_gardren_pilot_ready(obj/vehicle/sealed/mecha/mech, mob/living/pilot)
	return !QDELETED(pilot) && pilot.loc == mech && mech.is_occupant(pilot) && pilot.stat == STABLE && !pilot.incapacitated

/proc/golden_gardren_confirm_pair(mob/living/initiator, mob/living/partner, title, datum/callback/recheck)
	var/list/answers = list("Да", "Нет")
	if(tgui_alert(initiator, "Подтвердить действие «[title]»?", title, answers, GOLDEN_GARDREN_CONFIRM_TIME) != "Да")
		return "[title] отменено: подтверждение не получено."
	var/failure = recheck.Invoke()
	if(failure)
		return "[title] сорвалось: [failure]."
	to_chat(initiator, span_notice("Ожидаем подтверждения второго пилота."))
	if(tgui_alert(partner, "[initiator.declent_ru(NOMINATIVE)] запрашивает действие «[title]». Согласиться?", title, answers, GOLDEN_GARDREN_CONFIRM_TIME) != "Да")
		return "[title] отменено: подтверждение не получено."
	failure = recheck.Invoke()
	return failure ? "[title] сорвалось: [failure]." : null

/proc/golden_gardren_pilot(obj/vehicle/sealed/mecha/mech)
	for(var/mob/living/occupant as anything in mech.occupants)
		if(golden_gardren_pilot_ready(mech, occupant))
			return occupant
	return null

/proc/golden_gardren_combine_blocker(obj/vehicle/sealed/mecha/golden/golden, obj/vehicle/sealed/mecha/gardren/gardren)
	if(QDELETED(golden) || QDELETED(gardren))
		return "пара не найдена"
	if(!isturf(golden.loc) || !isturf(gardren.loc) || golden.z != gardren.z || get_dist(golden, gardren) > 1)
		return "мехи должны стоять рядом"
	for(var/obj/vehicle/sealed/mecha/golden_gardren_base/mech as anything in list(golden, gardren))
		if(mech.get_integrity() <= 0 || mech.completely_disabled)
			return "[mech.name] неисправен"
		if(mech.is_currently_ejecting || golden_gardren_is_ejecting(mech) || !COOLDOWN_FINISHED(mech, transformation_cooldown))
			return "[mech.name] занят"
		var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/gun = mech.get_machine_gun()
		if(gun?.firing_burst)
			return "[mech.name] ещё ведёт огонь из пулемёта"
		if(!golden_gardren_pilot(mech))
			return length(mech.occupants) ? "пилот [mech.name] не в состоянии управлять" : "в [mech.name] нет пилота"
	return null

/proc/golden_gardren_combine_recheck(obj/vehicle/sealed/mecha/golden/golden, obj/vehicle/sealed/mecha/gardren/gardren, mob/living/golden_pilot, mob/living/gardren_pilot)
	var/blocker = golden_gardren_combine_blocker(golden, gardren)
	if(blocker)
		return blocker
	if(!golden_gardren_pilot_ready(golden, golden_pilot) || !golden_gardren_pilot_ready(gardren, gardren_pilot))
		return "пилоты сменились"
	return null

/proc/golden_gardren_try_combine(obj/vehicle/sealed/mecha/source, mob/living/initiator)
	if(QDELETED(source) || !golden_gardren_pilot_ready(source, initiator))
		return
	var/obj/vehicle/sealed/mecha/golden/golden
	var/obj/vehicle/sealed/mecha/gardren/gardren
	if(istype(source, /obj/vehicle/sealed/mecha/golden))
		golden = source
		gardren = locate(/obj/vehicle/sealed/mecha/gardren) in orange(1, source)
	else if(istype(source, /obj/vehicle/sealed/mecha/gardren))
		gardren = source
		golden = locate(/obj/vehicle/sealed/mecha/golden) in orange(1, source)
	if(!golden || !gardren)
		source.balloon_alert(initiator, "рядом нет второго меха пары!")
		return
	if((golden in GLOB.golden_gardren_busy) || (gardren in GLOB.golden_gardren_busy))
		source.balloon_alert(initiator, "объединение уже идёт!")
		return
	var/blocker = golden_gardren_combine_blocker(golden, gardren)
	if(blocker)
		source.balloon_alert(initiator, blocker)
		return
	var/mob/living/golden_pilot = golden_gardren_pilot(golden)
	var/mob/living/gardren_pilot = golden_gardren_pilot(gardren)
	if(initiator != golden_pilot && initiator != gardren_pilot)
		return

	var/list/pair = list(golden, gardren)
	GLOB.golden_gardren_busy += pair
	var/failure = golden_gardren_combine(golden, gardren, golden_pilot, gardren_pilot, initiator)
	GLOB.golden_gardren_busy -= pair
	if(failure)
		golden_gardren_notify(list(golden_pilot, gardren_pilot), failure)

/proc/golden_gardren_combine(obj/vehicle/sealed/mecha/golden/golden, obj/vehicle/sealed/mecha/gardren/gardren, mob/living/golden_pilot, mob/living/gardren_pilot, mob/living/initiator)
	var/mob/living/partner = initiator == golden_pilot ? gardren_pilot : golden_pilot
	var/failure = golden_gardren_confirm_pair(initiator, partner, "Объединение", CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(golden_gardren_combine_recheck), golden, gardren, golden_pilot, gardren_pilot))
	if(failure)
		return failure

	gardren.visible_message(span_notice("[golden.declent_ru(NOMINATIVE)] взбирается на плечи [gardren.declent_ru(GENITIVE)]!"))
	playsound(gardren, 'modular_bandastation/golden_gardren/sound/dock.ogg', 75, FALSE)
	// Gardren's collar must cover Golden on descent regardless of which turf the jump starts on.
	var/original_layer = golden.layer
	golden.layer = gardren.layer - 0.01
	var/offset_x = (gardren.x - golden.x) * ICON_SIZE_X
	var/offset_y = (gardren.y - golden.y) * ICON_SIZE_Y
	golden.play_transformation("golden-dock", GOLDEN_GARDREN_COMBINE_TIME)
	gardren.play_transformation("gardren-dock", GOLDEN_GARDREN_COMBINE_TIME)
	animate(golden, time = 0.2 SECONDS)
	animate(pixel_x = golden.base_pixel_x + offset_x / 3, pixel_y = golden.base_pixel_y + max(offset_y, offset_y / 2) + 42, time = 0.4 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(pixel_x = golden.base_pixel_x + offset_x, pixel_y = golden.base_pixel_y + offset_y + 32, time = 0.3 SECONDS, easing = SINE_EASING)
	animate(time = 0.1 SECONDS)
	animate(pixel_y = golden.base_pixel_y + offset_y + 6, time = 0.4 SECONDS, easing = SINE_EASING)
	sleep(GOLDEN_GARDREN_COMBINE_TIME)
	if(!QDELETED(golden))
		golden.layer = original_layer

	failure = golden_gardren_combine_recheck(golden, gardren, golden_pilot, gardren_pilot)
	if(failure)
		if(!QDELETED(golden))
			animate(golden, pixel_x = golden.base_pixel_x, pixel_y = golden.base_pixel_y, time = 0.5 SECONDS)
		return "Объединение сорвалось: [failure]."

	var/obj/vehicle/sealed/mecha/golden_gardren/combined = new(gardren.loc, TRUE)
	combined.setDir(gardren.dir)
	animate(golden, pixel_x = golden.base_pixel_x, pixel_y = golden.base_pixel_y, time = 0)
	if(!combined.assemble(golden, gardren, golden_pilot, gardren_pilot))
		qdel(combined)
		return "Объединение сорвалось: не удалось пересадить пилотов."
	combined.play_transformation("golden_gardren-deploy", 0.8 SECONDS)
	combined.visible_message(span_boldnotice("[combined.declent_ru(NOMINATIVE)] поднимается во весь рост!"))
	playsound(combined, 'modular_bandastation/golden_gardren/sound/deploy.ogg', 75, FALSE)
	return null

/proc/golden_gardren_notify(list/pilots, message)
	for(var/mob/living/pilot in pilots)
		if(!QDELETED(pilot))
			to_chat(pilot, span_warning(message))

#undef GOLDEN_GARDREN_CONFIRM_TIME
#undef GOLDEN_GARDREN_COMBINE_TIME
