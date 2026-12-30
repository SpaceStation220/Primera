/// Like a secure locker, the till stays unlocked until somebody locks it again.
/obj/machinery/diner/register
	name = "Касса «Хряк Форсаж»"
	desc = "Касса придорожной закусочной. Стоит оставить её открытой, и до выручки дотянется любой."
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "register"
	view_kind = "register"
	/// Public access belongs to the physical drawer, independent of any open UI.
	var/drawer_open = FALSE
	/// The drawer only has slots for these denominations.
	var/const/max_bill = 200

/obj/machinery/diner/register/screwdriver_act(mob/living/user, obj/item/tool)
	if(drawer_open)
		balloon_alert(user, "сначала закройте кассу")
		return ITEM_INTERACT_BLOCKING
	return ..()

/obj/machinery/diner/register/can_be_unfasten_wrench(mob/user, silent)
	if(drawer_open)
		if(!silent)
			balloon_alert(user, "сначала закройте кассу")
		return FAILED_UNFASTEN
	return ..()

/obj/machinery/diner/register/ui_interact(mob/user, datum/tgui/ui)
	if(!ui && in_reach(user) && !can_view(user))
		balloon_alert(user, "в доступе отказано!")
		return
	return ..()

/obj/machinery/diner/register/can_view(mob/living/user)
	return drawer_open || (obj_flags & EMAGGED) || staff_card(user, TRUE)

/// Only the same uninterrupted attempt may open the drawer. Reclosing it cancels pending attempts.
/obj/machinery/diner/register/proc/can_pry(mob/living/user, obj/item/tool, start_revision)
	if(revision != start_revision || drawer_open || (obj_flags & EMAGGED) || !in_reach(user))
		return FALSE
	return !QDELETED(tool) && tool.tool_behaviour == TOOL_CROWBAR && user.get_active_held_item() == tool

/obj/machinery/diner/register/crowbar_act(mob/living/user, obj/item/tool)
	if(panel_open)
		return ..()
	if(drawer_open || (obj_flags & EMAGGED))
		balloon_alert(user, "касса не заперта")
		return ITEM_INTERACT_BLOCKING
	var/start_revision = revision
	if(!can_pry(user, tool, start_revision) || !tool.tool_start_check(user))
		return ITEM_INTERACT_BLOCKING
	user.visible_message(
		span_warning("[user] пытается отжать кассу!"),
		span_notice("Вы начинаете отжимать кассу..."),
		span_hear("Слышен скрежет металла."),
	)
	add_fingerprint(user)
	if(!tool.use_tool(src, user, 20 SECONDS, volume = 80, extra_checks = CALLBACK(src, PROC_REF(can_pry), user, tool, start_revision)))
		return ITEM_INTERACT_BLOCKING
	if(!can_pry(user, tool, start_revision))
		return ITEM_INTERACT_BLOCKING
	set_drawer_open(TRUE, user)
	balloon_alert(user, "касса открыта!")
	return ITEM_INTERACT_SUCCESS

/obj/machinery/diner/register/emag_act(mob/user, obj/item/card/emag/emag_card)
	if(obj_flags & EMAGGED)
		return FALSE
	obj_flags |= EMAGGED
	revision++
	playsound(src, SFX_SPARKS, 50, vary = TRUE, extrarange = SHORT_RANGE_SOUND_EXTRARANGE)
	do_sparks(3, cardinal_only = FALSE, source = src)
	if(user)
		balloon_alert(user, "замок взломан!")
	SStgui.update_uis(src)
	return TRUE

/obj/machinery/diner/register/examine(mob/user)
	. = ..()
	if(obj_flags & EMAGGED)
		. += span_warning("Замок кассы взломан.")
		if(panel_open)
			. += span_notice("Для замены сгоревшей проводки нужен один отрезок кабеля.")

/obj/machinery/diner/register/update_icon_state()
	icon_state = drawer_open ? "register_open" : "register"
	return ..()

/obj/machinery/diner/register/ui_data(mob/user)
	var/can_call = !!staff_card(user, TRUE)
	return list(
		"can_call" = can_call,
		"pager_enabled" = ("pagers" in business.upgrades),
		"pagers" = can_call ? business.pager_status() : list(),
		"kind" = view_kind,
		"balance" = business.account.account_balance,
		"drawer_open" = drawer_open,
		"lock_broken" = !!(obj_flags & EMAGGED),
	)

/// Access is required only for unlocking. Allow a customer to secure an unattended till.
/obj/machinery/diner/register/proc/toggle_drawer(mob/living/user)
	if(!in_reach(user))
		return FALSE
	if(!can_view(user))
		balloon_alert(user, "в доступе отказано!")
		return FALSE
	set_drawer_open(!drawer_open, user)
	return TRUE

/// Normal access and a forced opening move the same drawer without changing the lock.
/obj/machinery/diner/register/proc/set_drawer_open(open, mob/living/user)
	PRIVATE_PROC(TRUE)
	drawer_open = open
	revision++
	add_fingerprint(user)
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	update_appearance(UPDATE_ICON_STATE)
	SStgui.update_uis(src)

/obj/machinery/diner/register/add_context(atom/source, list/context, obj/item/held_item, mob/user)
	. = ..()
	if(held_item?.tool_behaviour == TOOL_CROWBAR && anchored && !panel_open && !drawer_open && !(obj_flags & EMAGGED))
		context[SCREENTIP_CONTEXT_LMB] = "Отжать кассу"
		return CONTEXTUAL_SCREENTIP_SET
	if(panel_open && (obj_flags & EMAGGED) && istype(held_item, /obj/item/stack/cable_coil))
		context[SCREENTIP_CONTEXT_LMB] = "Починить замок"
		return CONTEXTUAL_SCREENTIP_SET
	if(anchored && !panel_open && isliving(user) && (!held_item || held_item == trade_hub_cash_in_hand(user)))
		context[SCREENTIP_CONTEXT_RMB] = drawer_open ? "Закрыть кассу" : "Открыть кассу"
		return CONTEXTUAL_SCREENTIP_SET

/obj/machinery/diner/register/attack_hand_secondary(mob/user, list/modifiers)
	. = ..()
	if(. == SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN)
		return
	if(!panel_open && isliving(user))
		toggle_drawer(user)
		return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/machinery/diner/register/item_interaction_secondary(mob/living/user, obj/item/tool, list/modifiers)
	if(tool != trade_hub_cash_in_hand(user))
		return ..()
	return toggle_drawer(user) ? ITEM_INTERACT_SUCCESS : ITEM_INTERACT_BLOCKING

/obj/machinery/diner/register/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(panel_open && istype(tool, /obj/item/stack/cable_coil))
		if(drawer_open || !can_service(user) || user.get_active_held_item() != tool || (tool.flags_1 & HOLOGRAM_1))
			return ITEM_INTERACT_BLOCKING
		if(!(obj_flags & EMAGGED))
			balloon_alert(user, "замок исправен")
			return ITEM_INTERACT_BLOCKING
		if(!tool.use(1))
			return ITEM_INTERACT_BLOCKING
		obj_flags &= ~EMAGGED
		revision++
		playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
		balloon_alert(user, "замок починен")
		SStgui.update_uis(src)
		return ITEM_INTERACT_SUCCESS
	if(tool != trade_hub_cash_in_hand(user))
		return ..()
	if(!in_reach(user))
		return ITEM_INTERACT_BLOCKING
	if(!drawer_open)
		balloon_alert(user, "касса закрыта")
		return ITEM_INTERACT_BLOCKING
	var/amount = tool.get_item_credit_value()
	if(!IS_FINITE(amount) || amount <= 0 || !trade_hub_charge_cash(tool, amount, user, get_turf(src)))
		return ITEM_INTERACT_BLOCKING
	business.account.adjust_money(amount)
	playsound(src, 'sound/effects/cashregister.ogg', 40, FALSE)
	balloon_alert(user, "внесено [amount] кр.")
	SStgui.update_uis(src)
	return ITEM_INTERACT_SUCCESS

/obj/machinery/diner/register/ui_static_data(mob/user)
	var/static/list/bills
	if(!bills)
		bills = list()
		for(var/obj/item/stack/spacecash/bill as anything in subtypesof(/obj/item/stack/spacecash))
			if(initial(bill.value) > max_bill)
				continue
			bills += list(list("value" = initial(bill.value)))
	return list("bills" = bills)

/obj/machinery/diner/register/handle_action(mob/living/user, action, list/params)
	if(action == "toggle_drawer")
		return params["open"] == !drawer_open && toggle_drawer(user)
	if(!in_reach(user))
		return FALSE
	if(action == "call")
		var/number = params["number"]
		if(!staff_card(user, TRUE) || !("pagers" in business.upgrades) || !IS_FINITE(number) || number < 1 || number != round(number))
			return FALSE
		var/obj/item/diner_pager/pager = business.pagers["[number]"]
		if(!pager || (!isnull(params["order"]) && params["order"] != number) || !pager.notify_guest())
			return FALSE
		return TRUE
	var/amount = params["amount"]
	if(action != "bill" || !drawer_open || !IS_FINITE(amount) || amount < 1 || amount > max_bill)
		return FALSE
	var/obj/item/stack/spacecash/denomination
	for(var/obj/item/stack/spacecash/bill as anything in subtypesof(/obj/item/stack/spacecash))
		if(initial(bill.value) == amount)
			denomination = bill
			break
	if(!denomination || !business.account.adjust_money(-amount))
		return FALSE
	// Avoid merging the payout into money on the counter before it reaches the cashier.
	var/obj/item/stack/spacecash/payout = new denomination(get_turf(src), 1, FALSE)
	user.put_in_hands(payout, merge_stacks = !!length(user.get_empty_held_indexes()))
	playsound(src, 'sound/effects/cashregister.ogg', 40, FALSE)
	return TRUE
