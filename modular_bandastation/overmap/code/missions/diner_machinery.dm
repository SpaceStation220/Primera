/// Tabletop equipment of the independent diner.
/obj/machinery/diner
	name = "терминал закусочной"
	icon = 'icons/obj/devices/modular_laptop.dmi'
	icon_state = "laptop"
	anchored = TRUE
	density = FALSE
	pass_flags = PASSTABLE
	anchored_tabletop_offset = 6
	processing_flags = START_PROCESSING_MANUALLY
	/// The site owns the business, never the machine.
	var/datum/diner_business/business
	/// TGUI view selected by the machine subtype.
	var/view_kind
	/// Both printers take the same two removable cartridges.
	var/has_printer = FALSE
	/// Actual stock travels with the paper cartridge.
	var/obj/item/diner_cartridge/paper
	/// Plastic feed for trays or pagers.
	var/obj/item/diner_cartridge/plastic/plastic
	/// Invalidate pending interactions after servicing, moving or changing the drawer state.
	var/revision = 0
	/// Login is local to this machine and the exact credential worn by its operator.
	var/datum/weakref/operator_ref
	/// The ID worn at login.
	var/datum/weakref/card_ref

/obj/machinery/diner/Initialize(mapload)
	. = ..()
	register_context()
	var/area/ruin/space/has_grav/allamericandiner/operational/site = get_area(src)
	if(istype(site))
		business = site.get_business()
	if(has_printer)
		paper = new(src)
		plastic = new(src)
		if(mapload)
			paper.remaining = paper.capacity
			plastic.remaining = plastic.capacity

/obj/machinery/diner/Destroy()
	clear_operator()
	paper = null
	plastic = null
	business = null
	return ..()

/// Factory stock is only issued to the original map equipment.
/obj/item/diner_cartridge
	name = "diner paper cartridge"
	desc = "Бумага для чеков и пакетов «Хряк Форсаж»."
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "cassette_paper"
	w_class = WEIGHT_CLASS_SMALL
	custom_price = 0
	/// Units still available to the printer.
	var/remaining = 0
	/// Maximum number of sheets in a single cartridge.
	var/const/capacity = 100

/obj/item/diner_cartridge/plastic
	name = "diner plastic cartridge"
	desc = "Пластик для пищалок, флаеров и подносов «Хряк Форсаж»."
	icon_state = "cassette_plastic"

/obj/item/diner_cartridge/examine(mob/user)
	. = ..()
	. += span_notice("[istype(src, /obj/item/diner_cartridge/plastic) ? "Заготовок" : "Листов"] [remaining] из [capacity].")

/obj/machinery/diner/examine(mob/user)
	. = ..()
	if(has_printer)
		. += span_notice("Бумага — [paper ? paper.remaining : "нет кассеты"]. Пластик — [plastic ? plastic.remaining : "нет кассеты"].")
		if(panel_open)
			. += span_notice("ЛКМ — вынуть кассету для бумаги. ПКМ — вынуть кассету для пластика.")

/obj/machinery/diner/update_overlays()
	. = ..()
	if(!panel_open)
		return
	if(!has_printer)
		if(view_kind)
			. += "service_[view_kind]"
		return
	. += "[view_kind]_panel"
	if(paper)
		. += "[view_kind]_paper"
	if(plastic)
		. += "[view_kind]_plastic"

/obj/machinery/diner/on_set_panel_open(old_value)
	. = ..()
	clear_operator()
	revision++
	SStgui.update_uis(src)

/obj/machinery/diner/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == paper)
		paper = null
	else if(gone == plastic)
		plastic = null
	else
		return
	if(!QDELETED(src))
		revision++
		update_appearance(UPDATE_OVERLAYS)
		SStgui.update_uis(src)

/// The service hatch and manual release still work during a blackout.
/obj/machinery/diner/proc/can_service(mob/living/user)
	return within_reach(user) && user.can_interact_with(src) && staff_card(user, TRUE)

/obj/machinery/diner/screwdriver_act(mob/living/user, obj/item/tool)
	if(!can_service(user))
		return ITEM_INTERACT_BLOCKING
	return default_deconstruction_screwdriver(user, tool)

/obj/machinery/diner/add_context(atom/source, list/context, obj/item/held_item, mob/user)
	. = ..()
	if(held_item?.tool_behaviour == TOOL_WRENCH)
		context[SCREENTIP_CONTEXT_LMB] = panel_open ? "Повернуть" : (anchored ? "Открутить" : "Прикрутить")
		return CONTEXTUAL_SCREENTIP_SET

/obj/machinery/diner/wrench_act(mob/living/user, obj/item/tool)
	if(panel_open)
		if(!can_service(user))
			return ITEM_INTERACT_BLOCKING
		return default_change_direction_wrench(user, tool)
	if(default_unfasten_wrench(user, tool) == SUCCESSFUL_UNFASTEN)
		return ITEM_INTERACT_SUCCESS
	return ITEM_INTERACT_BLOCKING

/obj/machinery/diner/can_be_unfasten_wrench(mob/user, silent)
	if(panel_open)
		return FAILED_UNFASTEN
	return ..()

/obj/machinery/diner/set_anchored(anchorvalue)
	. = ..()
	if(isnull(.))
		return
	// Rotation intercepts Alt-click, which the installed packer uses for its manual release.
	if(anchored)
		RemoveElement(/datum/element/simple_rotation)
	else
		AddElement(/datum/element/simple_rotation)
		clear_operator()
		revision++
		SStgui.close_uis(src)

/obj/machinery/diner/attack_hand(mob/user, list/modifiers)
	. = ..()
	if(. || !panel_open || !has_printer || !can_service(user))
		return
	remove_cartridge(user, paper)
	return TRUE

/obj/machinery/diner/attack_hand_secondary(mob/user, list/modifiers)
	. = ..()
	if(. == SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN || !panel_open || !has_printer)
		return
	if(can_service(user))
		remove_cartridge(user, plastic)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/// Exited clears the slot even when a cartridge is destroyed or moved externally.
/obj/machinery/diner/proc/remove_cartridge(mob/living/user, obj/item/diner_cartridge/cartridge)
	if(!cartridge)
		balloon_alert(user, "отсек пуст")
		return
	cartridge.forceMove(drop_location())
	user.put_in_hands(cartridge)
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)

/// A cartridge can't be treated as a loose item for packing.
/obj/machinery/diner/proc/insert_cartridge(mob/living/user, obj/item/diner_cartridge/cartridge)
	if(!panel_open || !can_service(user) || user.get_active_held_item() != cartridge || cartridge.loc != user || (cartridge.flags_1 & HOLOGRAM_1))
		return ITEM_INTERACT_BLOCKING
	var/is_plastic = istype(cartridge, /obj/item/diner_cartridge/plastic)
	if(is_plastic ? plastic : paper)
		balloon_alert(user, "отсек занят")
		return ITEM_INTERACT_BLOCKING
	if(!user.transferItemToLoc(cartridge, src))
		return ITEM_INTERACT_BLOCKING
	if(is_plastic)
		plastic = cartridge
	else
		paper = cartridge
	revision++
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	update_appearance(UPDATE_OVERLAYS)
	return ITEM_INTERACT_SUCCESS

/// Feed blank sheets or a plastic stack. Printed orders belong in the packer's loading bay.
/obj/machinery/diner/proc/load_printer(mob/living/user, obj/item/tool)
	if(!(tool.type == /obj/item/paper || istype(tool, /obj/item/paper_bin) || istype(tool, /obj/item/stack/sheet/plastic)))
		return NONE
	if(!in_reach(user) || !staff_card(user, TRUE) || user.get_active_held_item() != tool || tool.loc != user || (tool.flags_1 & HOLOGRAM_1) || (tool.resistance_flags & ON_FIRE))
		return ITEM_INTERACT_BLOCKING
	if(istype(tool, /obj/item/stack/sheet/plastic))
		var/obj/item/stack/sheet/plastic/stack = tool
		if(!plastic)
			balloon_alert(user, "нет кассеты для пластика")
			return ITEM_INTERACT_BLOCKING
		var/amount = min(plastic.capacity - plastic.remaining, stack.get_amount())
		if(amount <= 0 || !stack.use(amount))
			return ITEM_INTERACT_BLOCKING
		plastic.remaining += amount
	else if(istype(tool, /obj/item/paper_bin))
		var/obj/item/paper_bin/bin = tool
		// A bin may also hold real sheets with writing or stamps. Leave those intact.
		if(!paper)
			balloon_alert(user, "нет кассеты для бумаги")
			return ITEM_INTERACT_BLOCKING
		var/free = paper.capacity - paper.remaining
		if(free <= 0 || bin.papertype != /obj/item/paper)
			return ITEM_INTERACT_BLOCKING
		var/amount = min(free, bin.total_paper - length(bin.paper_stack))
		for(var/obj/item/paper/stacked in bin.paper_stack)
			if(amount >= free)
				break
			if(stacked.type != /obj/item/paper || !stacked.is_empty() || (stacked.flags_1 & HOLOGRAM_1) || (stacked.resistance_flags & ON_FIRE))
				continue
			bin.paper_stack -= stacked
			qdel(stacked)
			amount++
		if(!amount)
			return ITEM_INTERACT_BLOCKING
		bin.total_paper -= amount
		bin.update_appearance()
		paper.remaining += amount
	else
		var/obj/item/paper/sheet = tool
		if(!sheet.is_empty())
			return NONE
		if(!paper)
			balloon_alert(user, "нет кассеты для бумаги")
			return ITEM_INTERACT_BLOCKING
		if(paper.remaining >= paper.capacity || !user.transferItemToLoc(sheet, src))
			return ITEM_INTERACT_BLOCKING
		qdel(sheet)
		paper.remaining++
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	SStgui.update_uis(src)
	return ITEM_INTERACT_SUCCESS

/// Every employee can buy available stock and return empty containers. Counter staff can also unlock products.
/obj/machinery/diner/proc/staff_card(mob/living/user, service = FALSE)
	var/datum/job/away_mission/diner/job = user.mind?.assigned_role
	if(!istype(job))
		return null
	var/obj/item/card/id/advanced/diner/card = job.staff_pass(user)
	if(!card)
		return null
	if(!service || istype(job, /datum/job/away_mission/diner/chef) || istype(job, /datum/job/away_mission/diner/waiter))
		return card
	if(business?.can_manage(job))
		return card

/// Recheck the shift before login and each purchase of an upgrade.
/obj/machinery/diner/proc/management_card(mob/living/user)
	var/datum/job/away_mission/diner/job = user.mind?.assigned_role
	if(istype(job) && business?.can_manage(job))
		return job.staff_pass(user)

/// Physical access does not require the machine to be powered.
/obj/machinery/diner/proc/within_reach(mob/living/user)
	return !QDELETED(src) && !QDELETED(business) && isliving(user) && !QDELETED(user) && anchored && Adjacent(user) && !user.incapacitated && !IS_UNCONSCIOUS_OR_CRIT(user)

/// Normal operation also requires a closed service hatch.
/obj/machinery/diner/proc/in_reach(mob/living/user)
	return within_reach(user) && is_operational && !panel_open

/obj/machinery/diner/proc/can_view(mob/living/user)
	return view_kind == "menu" || staff_card(user, view_kind == "packer")

/obj/machinery/diner/ui_status(mob/user, datum/ui_state/state)
	if(!view_kind || !in_reach(user) || !can_view(user))
		return UI_CLOSE
	return ..()

/obj/machinery/diner/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	open_overmap_console(user, ui, "Diner", name, view_kind == "menu" ? /datum/tgui/diner_menu : /datum/tgui)

/obj/machinery/diner/ui_close(mob/user)
	. = ..()
	if(release_console_user(user))
		SStgui.update_uis(src)

/obj/machinery/diner/ui_data(mob/user)
	var/obj/item/card/id/card = management_card(user)
	var/logged_in = signed_in(user, card)
	return list(
		"kind" = view_kind,
		"balance" = business.account.account_balance,
		"can_manage" = !!card,
		"signed_in" = logged_in,
		"manager_name" = logged_in ? card.registered_name : null,
	)

/obj/machinery/diner/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(..())
		return TRUE
	var/mob/living/user = ui.user
	if(ui_status(user, state) != UI_INTERACTIVE || !islist(params))
		return FALSE
	if(view_kind != "supply")
		return handle_action(user, action, params)
	var/obj/item/card/id/card = management_card(user)
	if(action == "login")
		return card && log_in_operator(user, card)
	if(action == "logout")
		return operator_ref?.resolve() == user && release_console_user(user)
	return handle_action(user, action, params)

/// Dispatch only after the current UI and role checks.
/obj/machinery/diner/proc/handle_action(mob/living/user, action, list/params)
	return FALSE

/// Check the exact credential and revoke the session when another employee takes over.
/obj/machinery/diner/proc/signed_in(mob/living/user, obj/item/card/id/card = management_card(user))
	if(operator_ref?.resolve() != user)
		return FALSE
	if(!card || card_ref?.resolve() != card || !in_reach(user))
		clear_operator(user)
		return FALSE
	return TRUE

/obj/machinery/diner/proc/on_console_user_moved(mob/living/source)
	SIGNAL_HANDLER
	if(!in_reach(source) && release_console_user(source))
		SStgui.update_uis(src)

/obj/machinery/diner/proc/on_console_user_left(mob/source)
	SIGNAL_HANDLER
	if(release_console_user(source))
		SStgui.update_uis(src)

/obj/machinery/diner/proc/on_operator_unequipped(mob/living/source)
	SIGNAL_HANDLER
	if(operator_ref?.resolve() == source && !signed_in(source))
		SStgui.update_uis(src)

/// The card can be removed from a worn PDA without unequipping the PDA.
/obj/machinery/diner/proc/on_operator_card_moved(obj/item/card/id/source)
	SIGNAL_HANDLER
	var/mob/user = operator_ref?.resolve()
	if(user && release_console_user(user))
		SStgui.update_uis(src)

/// Release the operator and any other appliance state tied to the departing user.
/obj/machinery/diner/proc/release_console_user(mob/user)
	if(!operator_ref || operator_ref != user?.weak_reference)
		return FALSE
	clear_operator(user)
	return TRUE

/obj/machinery/diner/proc/clear_operator(mob/user = operator_ref?.resolve())
	var/obj/item/card/id/card = card_ref?.resolve()
	operator_ref = null
	card_ref = null
	if(card)
		UnregisterSignal(card, COMSIG_MOVABLE_MOVED)
	if(user)
		UnregisterSignal(user, list(COMSIG_MOB_UNEQUIPPED_ITEM, COMSIG_MOVABLE_MOVED, COMSIG_MOB_LOGOUT, COMSIG_LIVING_DEATH, COMSIG_QDELETING))

/obj/machinery/diner/proc/log_in_operator(mob/living/user, obj/item/card/id/card)
	if(signed_in(user, card))
		return FALSE
	clear_operator()
	RegisterSignal(user, COMSIG_MOVABLE_MOVED, PROC_REF(on_console_user_moved))
	RegisterSignals(user, list(COMSIG_MOB_LOGOUT, COMSIG_LIVING_DEATH, COMSIG_QDELETING), PROC_REF(on_console_user_left))
	operator_ref = WEAKREF(user)
	card_ref = WEAKREF(card)
	RegisterSignal(user, COMSIG_MOB_UNEQUIPPED_ITEM, PROC_REF(on_operator_unequipped))
	RegisterSignal(card, COMSIG_MOVABLE_MOVED, PROC_REF(on_operator_card_moved))
	playsound(src, 'sound/machines/card_slide.ogg', 35, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	return TRUE

/obj/machinery/griddle/diner
	icon = 'modular_bandastation/overmap/icons/diner_kitchen.dmi'

/obj/machinery/oven/diner
	icon = 'modular_bandastation/overmap/icons/diner_kitchen.dmi'
