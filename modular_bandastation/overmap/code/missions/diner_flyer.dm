#define FLYER_OFF 0
#define FLYER_SCREEN 1
#define FLYER_VOICE 2
#define FLYER_HEARING_RANGE 5
#define FLYER_QUIET_TIME (3 MINUTES)

/// Only this public handset belongs to the branch. A renamed phone elsewhere cannot take its place.
/obj/structure/transmitter/service/diner
	icon = 'modular_bandastation/overmap/icons/diner_phone.dmi'
	greyscale_config = null
	greyscale_colors = null
	display_name = /datum/roundstart_away_mission/diner::name

/obj/structure/transmitter/service/diner/Initialize(mapload)
	. = ..()
	handset.lefthand_file = 'modular_bandastation/overmap/icons/diner_phone_left.dmi'
	handset.righthand_file = 'modular_bandastation/overmap/icons/diner_phone_right.dmi'
	var/area/ruin/space/has_grav/allamericandiner/operational/site = get_area(src)
	if(istype(site))
		site.get_business().public_phone = WEAKREF(src)

/datum/diner_business
	/// Phone numbers are assigned by the exchange each round.
	var/datum/weakref/public_phone
	/// Only enabled menus in hands or on a surface need to follow the display.
	var/list/flyers = list()
	/// Deployed speakers, excluding items in hands, pockets and storage.
	var/list/flyer_speakers = list()
	/// Per-listener silence follows guests between rooms and survives power cycling.
	var/list/flyer_silence = list()
	/// The countertop screen alone selects the current dish and rotates the playlist.
	var/obj/machinery/diner/menu/showcase_source
	/// One BYOND animation graph is visible through every active flyer.
	var/obj/effect/abstract/diner_display/flyer_display
	/// One branch-wide call cycle, independent of how many copies were printed.
	var/flyer_voice_timer

/datum/diner_business/proc/stop_flyers()
	for(var/obj/item/diner_flyer/flyer as anything in flyers)
		flyer.vis_contents -= flyer_display
		SStgui.close_uis(flyer)
	showcase_source = null
	flyers.Cut()
	flyer_speakers.Cut()
	update_flyer_voice_timer()
	QDEL_NULL(flyer_display)

/// Use the terminal's prepared slide even when a flyer joins halfway through a rotation.
/datum/diner_business/proc/sync_flyers(obj/machinery/diner/menu/source)
	if(source.display)
		showcase_source = source
	else if(showcase_source == source)
		showcase_source = null
	else
		return
	refresh_flyer_display()
	update_flyer_voice_timer()

/datum/diner_business/proc/update_flyer_voice_timer()
	if(length(flyer_speakers) && flyer_display)
		if(!flyer_voice_timer)
			flyer_voice_timer = addtimer(CALLBACK(src, PROC_REF(announce_flyers)), 56 SECONDS, TIMER_LOOP | TIMER_STOPPABLE)
	else if(flyer_voice_timer)
		deltimer(flyer_voice_timer)
		flyer_voice_timer = null

/// All pocket screens share one south-facing render regardless of the terminal's orientation.
/datum/diner_business/proc/refresh_flyer_display()
	var/list/slide = length(flyers) ? showcase_source?.display?.slide : null
	if(flyer_display?.slide == slide)
		return
	var/obj/effect/abstract/diner_display/previous = flyer_display
	flyer_display = null
	if(length(slide))
		flyer_display = new
		flyer_display.play(slide, SOUTH)
		// Centre the same 40x24 slide in the pocket flyer's 14x8 window.
		flyer_display.pixel_z = 4
		flyer_display.transform = matrix(14 / 40, 0, 0, 0, 8 / 24, 0)
	for(var/obj/item/diner_flyer/flyer as anything in flyers)
		if(previous)
			flyer.vis_contents -= previous
		if(flyer_display)
			flyer.vis_contents += flyer_display
		flyer.update_appearance(UPDATE_ICON_STATE)
	qdel(previous)

/// A stack needs a single hearing check. Overlapping audiences must not hear a chorus.
/datum/diner_business/proc/announce_flyers()
	if(!showcase_source?.displayed_id || !length(flyer_speakers))
		return
	for(var/datum/weakref/listener as anything in flyer_silence)
		if(flyer_silence[listener] <= world.time || !listener.resolve())
			flyer_silence -= listener
	var/message = dish_pitch(dishes[showcase_source.displayed_id])
	if(!message)
		return
	var/list/checked = list()
	for(var/obj/item/diner_flyer/flyer as anything in flyer_speakers)
		if(!isturf(flyer.loc) || checked[flyer.loc])
			continue
		checked[flyer.loc] = TRUE
		var/list/audience = list()
		var/has_listener = FALSE
		for(var/mob/living/listener in get_hearers_in_view(FLYER_HEARING_RANGE, flyer))
			if(!GET_CLIENT(listener))
				continue
			var/datum/weakref/key = WEAKREF(listener)
			if(flyer_silence[key])
				has_listener = FALSE
				break
			audience += key
			if(!IS_UNCONSCIOUS_OR_CRIT(listener))
				has_listener = TRUE
		if(!has_listener)
			continue
		for(var/key in audience)
			flyer_silence[key] = world.time + FLYER_QUIET_TIME
		flyer.say(message, message_range = FLYER_HEARING_RANGE)

/// Pocket catalogue. Ordering, editing and printing are exclusive to the countertop terminal.
/obj/item/diner_flyer
	name = "diner flyer"
	desc = "Карманное меню с прямой трансляцией из закусочной. Флаер можно вернуть в терминал у стойки."
	icon = 'modular_bandastation/overmap/icons/diner_flyer.dmi'
	icon_state = "flyer_empty"
	lefthand_file = 'modular_bandastation/overmap/icons/diner_flyer_left.dmi'
	righthand_file = 'modular_bandastation/overmap/icons/diner_flyer_right.dmi'
	w_class = WEIGHT_CLASS_TINY
	custom_price = 0
	/// Retain the original branch when carried away from the restaurant.
	var/datum/diner_business/business
	/// Local switch position is preserved in storage.
	var/mode = FLYER_SCREEN

/obj/item/diner_flyer/Initialize(mapload, datum/diner_business/branch)
	. = ..()
	business = branch
	if(!business)
		var/area/ruin/space/has_grav/allamericandiner/operational/site = get_area(src)
		if(istype(site))
			business = site.get_business()
	refresh_flyer()

/obj/item/diner_flyer/Destroy()
	disconnect_flyer()
	business = null
	return ..()

/obj/item/diner_flyer/add_tts_component()
	AddComponent(/datum/component/tts_component, /datum/tts_seed/silero/cyberpunk_sebastian)

/obj/item/diner_flyer/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change)
	. = ..()
	if(old_loc != loc)
		if(ismob(old_loc))
			SStgui.close_uis(src)
		refresh_flyer()

/obj/item/diner_flyer/equipped(mob/user, slot, initial)
	. = ..()
	refresh_flyer()

/obj/item/diner_flyer/proc/disconnect_flyer()
	if(QDELETED(business) || !(src in business.flyers))
		return
	if(business.flyer_display)
		vis_contents -= business.flyer_display
	business.flyers -= src
	business.flyer_speakers -= src
	if(!length(business.flyers))
		business.refresh_flyer_display()
	business.update_flyer_voice_timer()

/obj/item/diner_flyer/proc/refresh_flyer()
	var/mob/holder = ismob(loc) ? loc : null
	if(!mode || QDELETED(business) || (!isturf(loc) && !holder?.is_holding(src)))
		disconnect_flyer()
		update_appearance(UPDATE_ICON_STATE)
		return
	if(!(src in business.flyers))
		business.flyers += src
		if(business.flyer_display)
			vis_contents += business.flyer_display
		else
			business.refresh_flyer_display()
	if(mode == FLYER_VOICE && isturf(loc))
		business.flyer_speakers |= src
	else
		business.flyer_speakers -= src
	business.update_flyer_voice_timer()
	update_appearance(UPDATE_ICON_STATE)

/obj/item/diner_flyer/update_icon_state()
	var/previous_state = icon_state
	if(!mode || QDELETED(business) || !(src in business.flyers))
		icon_state = "flyer_off"
	else
		icon_state = business.flyer_display ? "flyer" : "flyer_empty"
		if(mode == FLYER_VOICE)
			icon_state += "_voice"
	if(icon_state != previous_state)
		update_inhand_icon()
	return ..()

/obj/item/diner_flyer/examine(mob/user)
	. = ..()
	if(mode && !QDELETED(business) && business.showcase_source?.displayed_id)
		var/list/dish = business.dishes[business.showcase_source.displayed_id]
		. += span_boldnotice("[html_encode(dish["name"])] — [dish["price"]] кр.")
	. += span_notice("ПКМ в руке — переключить режим. Сейчас [mode == FLYER_VOICE ? "витрина с голосом" : mode ? "витрина без звука" : "выключено"].")

/obj/item/diner_flyer/attack_self_secondary(mob/user, modifiers)
	. = ..()
	if(. || !user.is_holding(src))
		return
	mode = (mode + 1) % 3
	refresh_flyer()
	if(!mode)
		SStgui.close_uis(src)
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	balloon_alert(user, mode == FLYER_VOICE ? "зазывала включён" : mode ? "без звука" : "выключено")
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/item/diner_flyer/attack_self(mob/user, modifiers)
	if(!mode)
		balloon_alert(user, "меню выключено")
		return
	return ..()

/obj/item/diner_flyer/ui_state(mob/user)
	return GLOB.hands_state

/obj/item/diner_flyer/ui_status(mob/user, datum/ui_state/state)
	if(!mode || QDELETED(business))
		return UI_CLOSE
	return ..()

/obj/item/diner_flyer/ui_interact(mob/user, datum/tgui/ui)
	if(SStgui.try_update_ui(user, src, ui) || ui_status(user, ui_state(user)) < UI_UPDATE)
		return
	ui = new /datum/tgui/diner_menu(user, src, "Diner", "Карманное меню «Хряк Форсаж»")
	if(!ui.open())
		qdel(ui)

/obj/item/diner_flyer/ui_static_data(mob/user)
	return list("dishes" = business.menu_rows())

/obj/item/diner_flyer/ui_data(mob/user)
	var/obj/structure/transmitter/service/diner/phone = business.public_phone?.resolve()
	return list(
		"kind" = "flyer",
		"catalog_revision" = business.public_catalog_revision,
		"phone_name" = phone?.display_name || /datum/roundstart_away_mission/diner::name,
		"phone_number" = phone?.phone_id,
		"phone_available" = !!(phone?.has_working_handset() && !phone.do_not_disturb && phone.find_exchange()),
	)

#undef FLYER_OFF
#undef FLYER_SCREEN
#undef FLYER_VOICE
#undef FLYER_HEARING_RANGE
#undef FLYER_QUIET_TIME
