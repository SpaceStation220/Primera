/// Only staff at the till see the list of active orders.
/datum/diner_business/proc/pager_status()
	var/list/receivers = list()
	for(var/serial in pagers)
		var/obj/item/diner_pager/pager = pagers[serial]
		receivers += list(list(
			"number" = pager.number,
			"guest" = pager.guest_name,
			"calling" = !COOLDOWN_FINISHED(pager, next_call),
		))
	return receivers

/// A serial belongs to this physical receiver until recycling or destruction.
/datum/diner_business/proc/register_pager(obj/item/diner_pager/pager)
	pagers["[pager.number]"] = pager
	RegisterSignal(pager, COMSIG_QDELETING, PROC_REF(on_pager_deleted))

/datum/diner_business/proc/on_pager_deleted(obj/item/diner_pager/pager)
	SIGNAL_HANDLER
	pagers -= "[pager.number]"

/// The receiver uses its order number until it is recycled.
/obj/item/diner_pager
	name = "diner pager"
	desc = "Пищит и мигает, когда зовут за заказом. Верните в меню у стойки."
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "pager"
	w_class = WEIGHT_CLASS_TINY
	/// Shared by the order, the receipt and the till's call button.
	var/number
	/// Customer name printed with this order.
	var/guest_name
	/// Repeated calls cannot stack audio or flashes.
	COOLDOWN_DECLARE(next_call)

/obj/item/diner_pager/Initialize(mapload, assigned_number)
	. = ..()
	number = assigned_number
	if(number)
		ru_names_rename(ru_names_toml(initial(name), suffix = " №[number]", override_base = initial(name)))
		name = declent_ru(NOMINATIVE)

/// Notify the carrier privately or show the number over an unattended pager.
/obj/item/diner_pager/proc/notify_guest()
	if(!COOLDOWN_FINISHED(src, next_call))
		return FALSE
	COOLDOWN_START(src, next_call, 5 SECONDS)
	ring()
	addtimer(CALLBACK(src, PROC_REF(ring)), 1 SECONDS)
	var/mob/holder = get(src, /mob)
	var/message = "заказ №[number] готов!"
	if(holder)
		holder.balloon_alert(holder, message)
		to_chat(holder, span_boldnotice(capitalize(message)))
	else if(isturf(loc))
		balloon_alert_to_viewers(message, vision_distance = 5)
	return TRUE

/// The signal follows the physical pager if someone picks it up between pulses.
/obj/item/diner_pager/proc/ring()
	playsound(get_turf(src), 'sound/machines/beep/triple_beep.ogg', 60, FALSE)
	icon_state = "pager_alert"
	addtimer(CALLBACK(src, PROC_REF(end_ring)), 0.6 SECONDS)

/// Restore the unlit case between the two pulses.
/obj/item/diner_pager/proc/end_ring()
	icon_state = initial(icon_state)

/// Reserve the physical receiver before handing out the receipt and then the pager.
/obj/machinery/diner/menu/proc/print_pager(number)
	if(!("ordering" in business.upgrades) || !("pagers" in business.upgrades) || number != business.last_order + 1 || !use_plastic())
		return null
	var/obj/item/diner_pager/pager = new(get_turf(src), number)
	business.register_pager(pager)
	return pager
