/// Both halves share the same printed order. Handwriting and subsequent menu edits are independent.
/datum/diner_order
	/// Printed serial, also used to qualify position IDs.
	var/number
	/// The printed name is optional, and is never read back from paper.
	var/guest_name
	/// A returned pager keeps its number on the slip.
	var/pager_number
	/// Default packaging requested by the guest.
	var/takeaway = TRUE
	/// Price at checkout, in credits.
	var/total = 0
	/// Shared row objects in print order and by ID for server-side label validation.
	var/list/rows = list()
	var/list/positions = list()

/datum/diner_order/proc/add_position(id, label, price, amount)
	var/key = "[number]:[id]"
	var/list/row = list("id" = key, "name" = label, "amount" = amount, "price" = price)
	positions[key] = row
	rows += list(row)
	total += price * amount

/// The serial and guest name stay unchanged in every grammatical case.
/datum/diner_order/proc/label_suffix()
	var/suffix = number ? " №[number]" : ""
	if(length(guest_name))
		suffix += " — [guest_name]"
	return suffix

/// Both halves of a receipt and its carrier use their own dictionary entries.
/datum/diner_order/proc/label_item(obj/item/item)
	var/base_name = initial(item.name)
	item.ru_names_rename(ru_names_toml(base_name, suffix = label_suffix(), override_base = base_name))
	item.name = item.declent_ru(NOMINATIVE)

/// Paper uses a table, while a clipped receipt uses inline examine text.
/datum/diner_order/proc/render(paper = FALSE)
	var/fulfillment = takeaway ? "С собой" : "Здесь"
	var/list/lines = list()
	if(paper)
		lines += "<h2>Заказ №[number]<span data-takeaway='[takeaway]'>[fulfillment]</span></h2>"
		if(length(guest_name))
			lines += "<p>[html_encode(guest_name)]</p>"
		lines += "<table><tbody>"
	else
		lines += "Заказ[html_encode(label_suffix())] — [fulfillment]"
		if(pager_number)
			lines += "Пищалка №[pager_number] — 0 кр."
	for(var/list/row as anything in rows)
		var/label = html_encode(row["name"])
		var/quantity = "[row["amount"]] × [row["price"]]"
		var/subtotal = row["amount"] * row["price"]
		if(paper)
			lines += "<tr><td>[label]</td><td>[quantity]</td><td>[subtotal] кр.</td></tr>"
		else
			lines += "[label] — [quantity] = [subtotal] кр."
	if(paper)
		if(pager_number)
			lines += "<tr><td>Пищалка №[pager_number]</td><td>1 × 0</td><td>0 кр.</td></tr>"
		lines += "</tbody></table><p><b>Итого [total] кр.</b></p>"
	else
		lines += "Итого [total] кр."
	return jointext(lines, paper ? "" : "<br>")

/obj/item/paper/carbon/diner
	name = "diner guest receipt"
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "receipt"
	copy_hint = "ПКМ — оторвать кухонную копию."
	copy_required_message = "Сначала отделите кухонную копию."
	copy_missing_message = "Кухонную копию уже сняли."
	copy_removed_message = "Вы отрываете кухонную копию."
	/// Shared with the kitchen copy when torn off.
	var/datum/diner_order/order

/obj/item/paper/carbon/diner/attack_self_secondary(mob/user, modifiers)
	if(..() || !user.is_holding(src))
		return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN
	removecopy(user)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/item/paper/carbon/diner/removecopy(mob/living/user)
	var/was_copied = copied
	. = ..()
	// Paper windows do not auto-update. Refresh an already open guest slip after tearing.
	if(!was_copied && copied)
		SStgui.update_uis(src)

/obj/item/paper/carbon/diner/ui_data(mob/user)
	. = ..()
	.["diner_receipt"] = copied ? "guest" : "whole"

/obj/item/paper/carbon/diner/carbon_copy_name(obj/item/paper/copy)
	return copy.name

/obj/item/paper/carbon/diner/update_icon_state()
	. = ..()
	icon_state = copied ? "receipt_guest" : "receipt"

/obj/item/paper/carbon/diner/copy(paper_type = /obj/item/paper, atom/location = loc, colored = TRUE, greyscale_override = null)
	if(paper_type == /obj/item/paper/carbon_copy)
		paper_type = /obj/item/paper/carbon_copy/diner
	. = ..(paper_type, location, colored, greyscale_override)
	var/obj/item/paper/carbon_copy/diner/kitchen_copy = .
	if(istype(kitchen_copy))
		if(order)
			kitchen_copy.order = order
		kitchen_copy.order.label_item(kitchen_copy)

/// The guest keeps the original when the kitchen copy is clipped to the order.
/obj/item/paper/carbon_copy/diner
	name = "diner kitchen copy"
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "receipt_kitchen"
	show_written_words = FALSE
	/// A loose, unprinted kitchen slip has no positions.
	var/datum/diner_order/order = new

/obj/item/paper/carbon_copy/diner/ui_data(mob/user)
	. = ..()
	.["diner_receipt"] = "kitchen"

/// Snapshot the order. The kitchen copy uses the standard, single tear-off carbon mechanism.
/obj/machinery/diner/menu/proc/print_order(mob/living/user, list/cart, takeaway, pager_number, guest_name)
	if(!paper?.remaining)
		balloon_alert(user, paper ? "бумага кончилась" : "нет кассеты для бумаги")
		return FALSE
	if(!isnull(guest_name))
		if(!istext(guest_name) || length_char(guest_name) > 48 || findtext(guest_name, "\n") || findtext(guest_name, ascii2text(13)))
			return FALSE
		guest_name = trim(STRIP_HTML_SIMPLE(guest_name, 49))
	var/datum/diner_order/order = new
	order.number = business.last_order + 1
	order.guest_name = guest_name
	order.takeaway = takeaway
	for(var/id in cart)
		var/list/dish = business.dishes[id]
		if(!dish || !dish["active"])
			return FALSE
		order.add_position(id, dish["name"], dish["price"], cart[id])
	var/obj/item/diner_pager/pager
	if(!isnull(pager_number))
		pager = print_pager(pager_number)
		if(!pager)
			balloon_alert(user, "пищалка недоступна")
			return FALSE
	paper.remaining--
	business.last_order = order.number
	if(pager)
		order.pager_number = pager.number
		pager.guest_name = guest_name
	cart.Cut()
	COOLDOWN_START(src, next_print, 2 SECONDS)
	var/obj/item/paper/carbon/diner/receipt = new(get_turf(src))
	receipt.order = order
	order.label_item(receipt)
	receipt.add_raw_text(order.render(TRUE))
	receipt.update_appearance()
	show_handoff("menu_print")
	if(pager)
		addtimer(CALLBACK(src, PROC_REF(show_handoff), "menu_pager"), 0.6 SECONDS)
	playsound(src, 'sound/machines/computer/paper_insert.ogg', 20, FALSE, SHORT_RANGE_SOUND_EXTRARANGE)
	user.put_in_hands(receipt)
	if(pager)
		user.put_in_hands(pager)
	return TRUE
