#define DINER_DISPLAY_INTERVAL (5.6 SECONDS)
#define DINER_PITCH_INTERVAL (10 * DINER_DISPLAY_INTERVAL)
#define DINER_PITCH_RANGE 5
#define DINER_DESCRIPTION_LIMIT 160

/// An unfinished order belongs to one visitor at one terminal.
/datum/diner_basket
	/// Menu IDs and quantities, never credentials or guest names.
	var/list/items = list()
	/// Local changes do not invalidate another customer's click.
	var/changes = 0
	/// Only the visitor whose order printed should see the receipt feed advance.
	var/printed_count = 0
	/// Discard an abandoned order two minutes after closing the window.
	var/expiry

/datum/diner_basket/Destroy()
	if(expiry)
		deltimer(expiry)
	return ..()

/datum/diner_business
	/// Only changes to published dishes affect public windows.
	var/public_catalog_revision = 0
	/// Includes private drafts and their order.
	var/editor_catalog_revision = 0

/// Pair each dynamic update with the matching catalogue, including the first update after loading.
/datum/tgui/diner_menu
	/// Last catalogue and access level actually sent to this window.
	var/sent_revision
	var/sent_editor

/datum/tgui/diner_menu/get_payload(custom_data, with_data, with_static_data)
	. = ..(custom_data, with_data, FALSE)
	var/list/catalog = catalog_for_update(.["data"], with_static_data)
	if(catalog)
		.["static_data"] = catalog

/// No catalogue is sent on a config-only message or an unchanged periodic update.
/datum/tgui/diner_menu/proc/catalog_for_update(list/data, force = FALSE)
	if(!data)
		return
	var/editor = !!data["editor"]
	var/current = data["catalog_revision"]
	if(!force && sent_revision == current && sent_editor == editor)
		return
	sent_revision = current
	sent_editor = editor
	return src_object.ui_static_data(user)

/datum/tgui/diner_menu/on_message(type, list/payload, list/href_list)
	var/first_handshake = !initialized && (type == "ready" || type == "ping/reply")
	. = ..()
	if(first_handshake && !closing)
		SStgui.try_update_ui(user, src_object, src)

/// The counter shares its catalogue and printer, but keeps orders separate.
/obj/machinery/diner/menu
	name = "Меню «Хряк Форсаж»"
	desc = "Электронное меню у стойки. В меню можно внести блюдо по образцу, а в приёмник вернуть пищалку или флаер."
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "menu"
	view_kind = "menu"
	has_printer = TRUE
	/// Plastic recovered from pagers and flyers when the cartridge couldn't accept it.
	var/reclaimed_plastic = 0
	/// Published IDs selected on this device, with their prepared thumbnail and effect.
	var/list/showcase = list()
	/// Only the current advertisement owns client-side animation tracks.
	var/obj/effect/abstract/diner_display/display
	/// Dish currently advertised, even when nobody has TGUI open.
	var/displayed_id
	/// Announce dishes from this terminal's display to nearby guests.
	var/barker = FALSE
	/// Avoid repeating a dish when the rotation evenly divides ten slides.
	var/last_pitch_id
	COOLDOWN_DECLARE(next_pitch)
	/// One timer for the next slide or a single dish's announcement.
	var/showcase_timer
	/// Weak visitor references do not retain departed characters.
	var/list/baskets = list()
	/// Keep bulk flyer printing separate from the customer's receipt.
	COOLDOWN_DECLARE(next_flyer)
	/// Limit paper spam even when two customers alternate at the same terminal.
	COOLDOWN_DECLARE(next_print)
	/// Suppress overlapping beeps without delaying the next sample.
	COOLDOWN_DECLARE(next_scan_sound)

/obj/machinery/diner/menu/Initialize(mapload)
	. = ..()
	RegisterSignal(src, COMSIG_ATOM_POST_DIR_CHANGE, PROC_REF(screen_turned))

/obj/machinery/diner/menu/add_tts_component()
	AddComponent(/datum/component/tts_component, /datum/tts_seed/silero/cyberpunk_sebastian)

/// Briefly cover the projected dish without interrupting the shared showcase or the flyers.
/obj/machinery/diner/menu/proc/show_handoff(state)
	if(panel_open || !is_operational || !anchored)
		return
	var/atom/movable/flick_visual/output = flick_overlay_view(mutable_appearance(icon, state), 0.6 SECONDS)
	output.vis_flags = VIS_INHERIT_DIR | VIS_INHERIT_PLANE | VIS_INHERIT_ID

/obj/machinery/diner/menu/Destroy()
	if(showcase_timer)
		deltimer(showcase_timer)
		showcase_timer = null
	clear_display()
	if(!QDELETED(business))
		business.sync_flyers(src)
	showcase.Cut()
	QDEL_LIST_ASSOC_VAL(baskets)
	return ..()

/obj/machinery/diner/menu/proc/basket_for(mob/user) as /datum/diner_basket
	var/datum/weakref/key = WEAKREF(user)
	if(!baskets[key])
		baskets[key] = new /datum/diner_basket
	return baskets[key]

/obj/machinery/diner/menu/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	var/datum/diner_basket/basket = baskets[user.weak_reference]
	if(basket?.expiry && SStgui.get_open_ui(user, src))
		deltimer(basket.expiry)
		basket.expiry = null

/obj/machinery/diner/menu/ui_close(mob/user)
	. = ..()
	var/datum/weakref/key = user.weak_reference
	var/datum/diner_basket/basket = baskets[key]
	if(!basket || basket.expiry)
		return
	if(!length(basket.items))
		discard_basket(key)
		return
	basket.expiry = addtimer(CALLBACK(src, PROC_REF(discard_basket), key), 2 MINUTES, TIMER_STOPPABLE)

/obj/machinery/diner/menu/proc/discard_basket(datum/weakref/key)
	var/datum/diner_basket/basket = baskets[key]
	baskets -= key
	qdel(basket)

/obj/machinery/diner/menu/examine(mob/user)
	. = ..()
	if(reclaimed_plastic)
		. += span_notice("Пластик от возвращённых пищалок и флаеров — [reclaimed_plastic].")
	if(displayed_id && display)
		var/list/dish = business.dishes[displayed_id]
		. += span_boldnotice("[html_encode(dish["name"])] — [dish["price"]] кр.")
		if(length(dish["description"]))
			. += span_notice(html_encode(dish["description"]))

/obj/machinery/diner/menu/on_set_panel_open(old_value)
	. = ..()
	refresh_showcase()

/obj/machinery/diner/menu/on_set_is_operational(old_value)
	. = ..()
	if(business)
		refresh_showcase()

/obj/machinery/diner/menu/set_anchored(anchorvalue)
	. = ..()
	if(!isnull(.) && business)
		refresh_showcase()

/obj/machinery/diner/menu/proc/screen_turned()
	SIGNAL_HANDLER
	clear_display()
	refresh_showcase()

/// The browser only requests a dish. Its image, visibility and purchased effect are server-owned.
/obj/machinery/diner/menu/proc/set_showcase(mob/living/user, list/dish, version, enabled)
	if(!dish || !dish["active"] || !dish["sample_icon"] || version != dish["version"] || !in_reach(user) || !staff_card(user, TRUE))
		return FALSE
	var/id = dish["id"]
	if(!isnum(enabled) || (enabled != TRUE && enabled != FALSE) || enabled == (id in showcase))
		return FALSE
	if(enabled)
		showcase += id
	else
		showcase -= id
	refresh_showcase()
	return TRUE

/// Keep menu order. A whole cycle of the selected effect takes 2.8 seconds.
/obj/machinery/diner/menu/proc/refresh_showcase(from_timer = FALSE)
	if(showcase_timer)
		deltimer(showcase_timer)
		showcase_timer = null
	var/list/playlist = list()
	if(anchored && is_operational && !panel_open && !QDELETED(business))
		for(var/id in business.dishes)
			if((id in showcase) && business.dishes[id]["active"])
				playlist += id
	if(!(displayed_id in playlist))
		displayed_id = length(playlist) ? playlist[1] : null
	if(displayed_id)
		if(!showcase[displayed_id])
			var/list/dish = business.dishes[displayed_id]
			var/frame_count = length(dish["animation"]?["delays"]) || 1
			showcase[displayed_id] = business.dish_screen(dish["sample_icon"], dish["effect"], frame_count)
		if(barker && COOLDOWN_FINISHED(src, next_pitch))
			if(!from_timer)
				COOLDOWN_START(src, next_pitch, DINER_PITCH_INTERVAL)
			else if(length(playlist) == 1 || last_pitch_id != displayed_id)
				COOLDOWN_START(src, next_pitch, DINER_PITCH_INTERVAL)
				announce_dish()
		if(length(playlist) > 1)
			var/next_id = playlist[playlist.Find(displayed_id) % length(playlist) + 1]
			showcase_timer = addtimer(CALLBACK(src, PROC_REF(next_showcase_dish), next_id), DINER_DISPLAY_INTERVAL, TIMER_STOPPABLE)
		else if(barker)
			showcase_timer = addtimer(CALLBACK(src, PROC_REF(next_showcase_dish), displayed_id), COOLDOWN_TIMELEFT(src, next_pitch), TIMER_STOPPABLE)
	var/list/slide = displayed_id ? showcase[displayed_id] : null
	if(display && display.slide != slide)
		clear_display()
	if(!display && length(slide))
		display = new
		display.play(slide, dir)
		vis_contents += display
	icon_state = display ? "menu_showcase" : "menu"
	if(!QDELETED(business))
		business.sync_flyers(src)

/obj/machinery/diner/menu/proc/next_showcase_dish(next_id)
	showcase_timer = null
	displayed_id = next_id
	refresh_showcase(from_timer = TRUE)

/// Only the first short sentence fits between the name and price on the counter speaker.
/datum/diner_business/proc/dish_pitch(list/dish)
	var/title = dish["name"]
	var/description = dish["description"]
	var/full_text = "[title] [description]"
	if(!reject_bad_text(full_text, ascii_only = FALSE) || is_ic_filtered(full_text) || findtext(full_text, "\n") || findtext(full_text, ascii2text(13)))
		return
	var/static/regex/punctuation = regex(@"[.!?]")
	if(!punctuation.Find(copytext_char(title, -1)))
		title += "!"
	var/end = findtext_char(description, punctuation)
	if(end && end <= 60)
		title += " [copytext_char(description, 1, end + 1)]"
	var/price = dish["price"]
	return "[title] Всего [price] [declension_ru(price, "кредит", "кредита", "кредитов")]!"

/// Silent intervals expire normally, so a returning listener never hears a backlog.
/obj/machinery/diner/menu/proc/announce_dish()
	for(var/mob/living/listener in get_hearers_in_view(DINER_PITCH_RANGE, src))
		if(!GET_CLIENT(listener) || IS_UNCONSCIOUS_OR_CRIT(listener))
			continue
		var/message = business.dish_pitch(business.dishes[displayed_id])
		if(message)
			last_pitch_id = displayed_id
			say(message, message_range = DINER_PITCH_RANGE)
		return

/// The same feed supplies pagers and portable menus, even if the cartridge was removed.
/obj/machinery/diner/menu/proc/use_plastic()
	if(reclaimed_plastic)
		reclaimed_plastic--
	else if(plastic?.remaining)
		plastic.remaining--
	else
		return FALSE
	return TRUE

/// Recycled plastic is available even when the cartridge has been moved to the packer.
/obj/machinery/diner/menu/proc/plastic_stock()
	if(!plastic)
		return reclaimed_plastic ? reclaimed_plastic : -1
	return plastic.remaining + reclaimed_plastic

/// Both devices cost one unit of plastic. Only the issuing branch accepts them back.
/obj/machinery/diner/menu/proc/return_device(mob/living/user, obj/item/device)
	if(istype(device, /obj/item/diner_pager))
		var/obj/item/diner_pager/pager = device
		if(business.pagers["[pager.number]"] != pager)
			return ITEM_INTERACT_BLOCKING
	else if(istype(device, /obj/item/diner_flyer))
		var/obj/item/diner_flyer/flyer = device
		if(flyer.business != business)
			return ITEM_INTERACT_BLOCKING
	else
		return ITEM_INTERACT_BLOCKING
	if((device.flags_1 & HOLOGRAM_1) || !user.transferItemToLoc(device, src))
		return ITEM_INTERACT_BLOCKING
	qdel(device)
	if(plastic && plastic.remaining < plastic.capacity)
		plastic.remaining++
	else
		reclaimed_plastic++
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	SStgui.update_uis(src)
	return ITEM_INTERACT_SUCCESS

/obj/machinery/diner/menu/ui_data(mob/user)
	var/datum/diner_basket/basket = baskets[user.weak_reference]
	var/list/quantities = list()
	for(var/id in basket?.items)
		quantities += list(list("id" = id, "amount" = basket.items[id]))
	var/editor = !!staff_card(user, TRUE)
	var/list/featured = list()
	if(editor)
		for(var/id in showcase)
			featured += id
	var/stock = plastic_stock()
	var/pager_enabled = ("ordering" in business.upgrades) && ("pagers" in business.upgrades)
	var/mob/living/guest = user
	var/obj/item/card/id/guest_card = isliving(guest) ? guest.get_idcard(TRUE) : null
	return list(
		"id_name" = guest_card?.registered_name,
		"kind" = view_kind,
		"editor" = editor,
		"catalog_revision" = editor ? business.editor_catalog_revision : business.public_catalog_revision,
		"showcase" = featured,
		"can_print_flyer" = editor && stock > 0 && COOLDOWN_FINISHED(src, next_flyer),
		"barker" = barker,
		"unlocked_effects" = editor ? (business.upgrades & business.dish_effects) : list(),
		"limit" = business.menu_limits[business.menu_tier],
		"ordering" = ("ordering" in business.upgrades),
		"revision" = revision + (basket?.changes || 0),
		"menu_revision" = revision,
		"cart" = quantities,
		"printed_count" = basket?.printed_count || 0,
		"paper" = paper ? paper.remaining : -1,
		"plastic" = stock,
		"pager_enabled" = pager_enabled,
		"pager_offer" = pager_enabled && stock > 0 ? business.last_order + 1 : null,
	)

/obj/machinery/diner/menu/ui_static_data(mob/user)
	var/editor = !!staff_card(user, TRUE)
	var/list/effects = list()
	if(editor)
		for(var/id in business.dish_effects)
			effects += list(list("id" = id, "name" = business.dish_effects[id], "price" = business.cosmetic_price))
	var/static/list/icons = list(
		"pager_image" = icon2base64(icon('modular_bandastation/overmap/icons/diner_service.dmi', "pager")),
		"card_image" = icon2base64(icon('icons/obj/card.dmi', "card_grey")),
	)
	return list(
		"dishes" = business.menu_rows(editor),
		"effects" = effects,
	) + icons

/// Public devices never receive drafts or server icons.
/datum/diner_business/proc/menu_rows(editor = FALSE)
	var/list/rows = list()
	for(var/id in dishes)
		var/list/dish = dishes[id]
		if(editor || dish["active"])
			var/list/public_dish = dish.Copy()
			public_dish -= "sample_icon"
			rows += list(public_dish)
	return rows

/// Poured soups stay in a bowl. Hand-mixed salads become food after the first ingredient.
/proc/is_diner_menu_sample(obj/item/sample)
	if(istype(sample, /obj/item/reagent_containers/cup/bowl))
		return sample.reagents?.total_volume > 0
	return istype(sample, /obj/item/food) || istype(sample, /obj/item/reagent_containers/cup/glass) || istype(sample, /obj/item/reagent_containers/cup/soda_cans) || istype(sample, /obj/item/reagent_containers/cup/maunamug)

/// Only menu scans need animated drinks and the full burger stack for the close-up.
/proc/diner_serving_icon(obj/item/serving, list/menu_dish)
	if(istype(serving, /obj/item/food/burger/empty))
		var/datum/component/ingredients_holder/holder = serving.GetComponent(/datum/component/ingredients_holder)
		if(holder?.top_overlay && length(holder.filling_colors) >= 6)
			return diner_burger_icon(serving, holder.top_overlay, menu_dish)
	if(menu_dish && istype(serving, /obj/item/reagent_containers/cup/glass/drinkingglass))
		// Items carry a lighting mask. Flattening it with the glass would discard the animation.
		var/mutable_appearance/glass = copy_appearance_filter_overlays(serving.appearance)
		var/list/delays = diner_drink_delays(glass)
		if(length(delays) > 1)
			// A single-state DMI is already a PNG sprite sheet. Send it once with the catalog.
			var/icon/animated = getFlatIcon(glass)
			menu_dish["animation"] = list("image" = icon2base64(animated), "delays" = delays)
			return animated
	// Extract the still after flattening. BYOND can report 0x0 dimensions for a frame inserted into a blank icon.
	var/icon/flat = getFlatIcon(serving)
	return icon(flat, "", SOUTH, 1)

/// Only a single layer has one unambiguous DMI timeline. Delays are in deciseconds.
/proc/diner_drink_delays(mutable_appearance/glass)
	if(length(glass.overlays) || length(glass.underlays))
		return
	var/list/metadata = icon_metadata(glass.icon)
	if(metadata?["width"] != 32 || metadata["height"] != 32)
		return
	for(var/list/state as anything in metadata["states"])
		if(state["name"] == glass.icon_state && !state["movement"] && !state["rewind"] && !state["loop_count"])
			return state["delay"]

/// Read the real stack, including its randomized horizontal offsets, before the 32px base would clip it.
/proc/diner_burger_icon(obj/item/food/burger/empty/burger, mutable_appearance/top, list/menu_dish)
	var/list/fillings = list()
	for(var/image/part as anything in burger.overlays)
		if(part.icon_state == "[initial(burger.icon_state)]_filling")
			fillings += part
	var/count = length(fillings)
	var/slots = min(count, 8)
	var/drop = slots - 2
	var/icon/base = icon(burger.icon, burger.icon_state, SOUTH, 1)
	var/icon/lid = icon(top.icon, top.icon_state, SOUTH, 1)
	var/icon/still = icon('icons/blanks/32x32.dmi', "nothing")
	still.Blend(base, ICON_OVERLAY, 1, 1 - drop)
	var/icon/tower
	var/rise = top.pixel_y + top.pixel_z
	if(menu_dish)
		tower = icon(base)
		tower.Crop(1, 1, base.Width(), base.Height() + rise)

	// Match ingredients_holder's two-pixel pitch, sampling evenly from first filling to last.
	var/slot = 1
	var/next = 1
	for(var/index in 1 to count)
		if(!tower && index != next)
			continue
		var/image/part = fillings[index]
		var/icon/filling = icon(part.icon, part.icon_state, SOUTH, 1)
		if(part.color)
			filling.Blend(part.color, ICON_MULTIPLY)
		var/x = 1 + part.pixel_x + part.pixel_w
		if(tower)
			tower.Blend(filling, ICON_OVERLAY, x, 1 + part.pixel_y + part.pixel_z)
		if(index == next)
			still.Blend(filling, ICON_OVERLAY, x, 2 * slot - drop)
			if(slot < slots)
				next = 1 + round(slot * (count - 1) / (slots - 1) + 0.5)
				slot++
	still.Blend(lid, ICON_OVERLAY, 1, 2 * slots + 4 - drop)
	if(tower)
		tower.Blend(lid, ICON_OVERLAY, 1, 1 + rise)
		menu_dish["tower"] = icon2base64(tower)
	return still

/obj/machinery/diner/menu/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(istype(tool, /obj/item/diner_cartridge))
		return insert_cartridge(user, tool)
	var/refill = load_printer(user, tool)
	if(refill)
		return refill
	var/returning_device = istype(tool, /obj/item/diner_pager) || istype(tool, /obj/item/diner_flyer)
	if(!returning_device && !is_diner_menu_sample(tool))
		return ..()
	if(!in_reach(user) || tool != user.get_active_held_item() || tool.loc != user)
		return ITEM_INTERACT_BLOCKING
	if(returning_device)
		return return_device(user, tool)
	if(!staff_card(user, TRUE) || (tool.flags_1 & HOLOGRAM_1))
		return ITEM_INTERACT_BLOCKING
	if(length(business.dishes) >= 40)
		balloon_alert(user, "для нового черновика удалите старую позицию")
		return ITEM_INTERACT_BLOCKING
	var/id = "[++business.last_dish]"
	// A filled glass or bowl can have a different description from its empty type.
	var/sample_description = GLOB.html_tags.Replace(tool.desc || "", "")
	var/list/dish = list(
		"id" = id,
		"version" = 1,
		"name" = trim(STRIP_HTML_SIMPLE(tool.declent_ru(NOMINATIVE), 49)),
		"description" = trim(STRIP_HTML_SIMPLE(html_decode(sample_description), DINER_DESCRIPTION_LIMIT + 1)),
		"category" = "",
		"effect" = null,
		"price" = 25,
		"active" = FALSE,
	)
	var/icon/sample_icon = diner_serving_icon(tool, dish)
	dish["image"] = icon2base64(dish["animation"] ? icon(sample_icon, "", SOUTH, 1) : sample_icon)
	dish["sample_icon"] = sample_icon
	business.dishes[id] = dish
	publish_menu(FALSE)
	SStgui.update_uis(src)
	if(COOLDOWN_FINISHED(src, next_scan_sound))
		COOLDOWN_START(src, next_scan_sound, 0.3 SECONDS)
		playsound(src, 'sound/items/barcodebeep.ogg', 20, FALSE, SHORT_RANGE_SOUND_EXTRARANGE)
	balloon_alert(user, "образец сохранён")
	return ITEM_INTERACT_SUCCESS

/// Unpublished dishes do not occupy paid menu slots.
/obj/machinery/diner/menu/proc/has_slot()
	var/published = 0
	for(var/id in business.dishes)
		if(business.dishes[id]["active"])
			published++
	return published < business.menu_limits[business.menu_tier]

/// Save all fields together. A second cook must not overwrite edits made after opening the card.
/obj/machinery/diner/menu/proc/save_dish(mob/living/user, list/dish, list/params)
	if(!dish || !in_reach(user) || !staff_card(user, TRUE))
		return FALSE
	if(params["version"] != dish["version"])
		balloon_alert(user, "эту позицию уже изменили")
		return FALSE

	var/label = params["name"]
	var/description = params["description"]
	var/price = params["price"]
	var/category = params["category"]
	var/effect = params["effect"]
	var/active = params["active"]
	if(!istext(label) || length_char(label) > 48 || !istext(description) || length_char(description) > DINER_DESCRIPTION_LIMIT || !istext(category) || length_char(category) > 24)
		return FALSE
	if(!IS_FINITE(price) || price < 1 || price > 10000 || round(price) != price || !("effect" in params) || !business.can_use_dish_effect(effect))
		return FALSE
	if(active != TRUE && active != FALSE)
		return FALSE
	if(active && !dish["active"] && !has_slot())
		balloon_alert(user, "меню заполнено")
		return FALSE
	label = trim(STRIP_HTML_SIMPLE(label, 49))
	if(!length(label))
		return FALSE
	description = trim(STRIP_HTML_SIMPLE(description, DINER_DESCRIPTION_LIMIT + 1))
	category = replacetext(category, "\n", " ")
	category = replacetext(category, ascii2text(13), " ")
	category = replacetext(category, "\t", " ")
	category = trim(STRIP_HTML_SIMPLE(category, 25))
	if(length(category))
		var/category_key = LOWER_TEXT(category)
		for(var/id in business.dishes)
			var/existing = business.dishes[id]["category"]
			if(existing && LOWER_TEXT(existing) == category_key)
				category = existing
				break

	// Presentation-only changes keep the guest's selection and any in-flight order valid.
	var/public_change = active || dish["active"]
	var/order_changed = dish["name"] != label || dish["description"] != description || dish["price"] != price || dish["active"] != active
	dish["version"]++
	dish["name"] = label
	dish["description"] = description
	dish["price"] = price
	dish["category"] = category
	var/refresh_screen = (dish["id"] in showcase) && (!active || dish["effect"] != effect)
	dish["effect"] = effect
	dish["active"] = active
	if(refresh_screen)
		if(active)
			showcase[dish["id"]] = null
		else
			showcase -= dish["id"]
		refresh_showcase()
	if(order_changed)
		menu_changed(dish["id"], public_change)
	else
		publish_menu(public_change)
	return TRUE

/// Every viewer picks up the latest applicable version on its next ordinary update.
/obj/machinery/diner/menu/proc/publish_menu(public_change = TRUE)
	business.editor_catalog_revision++
	if(public_change)
		business.public_catalog_revision++

/// A renamed or repriced dish needs to be selected again before checkout.
/obj/machinery/diner/menu/proc/menu_changed(id, public_change = TRUE)
	if(public_change)
		for(var/key in baskets)
			var/datum/diner_basket/basket = baskets[key]
			basket.items -= id
		revision++
	publish_menu(public_change)

/// Same-section swaps change display order while preserving cart contents and the editor draft.
/obj/machinery/diner/menu/proc/move_dish(mob/living/user, list/dish, direction, expected_revision)
	if(!dish || !in_reach(user) || !staff_card(user, TRUE))
		return FALSE
	if(!IS_FINITE(expected_revision) || expected_revision != business.editor_catalog_revision || (direction != -1 && direction != 1))
		return FALSE
	var/list/menu_dishes = business.dishes
	var/index = menu_dishes.Find(dish["id"])
	if(!index)
		return FALSE
	// Hidden and published dishes are shown in separate sequences in the editor.
	for(var/neighbor_index = index + direction, neighbor_index >= 1 && neighbor_index <= length(menu_dishes), neighbor_index += direction)
		var/list/neighbor = menu_dishes[menu_dishes[neighbor_index]]
		if(!!neighbor["active"] != !!dish["active"])
			continue
		menu_dishes.Swap(index, neighbor_index)
		if(length(showcase) > 1)
			refresh_showcase()
		publish_menu(dish["active"])
		return TRUE
	return FALSE

/obj/machinery/diner/menu/handle_action(mob/living/user, action, list/params)
	var/id = params["id"]
	var/list/dish = istext(id) ? business.dishes[id] : null
	if(action == "print_flyer")
		if(!in_reach(user) || !staff_card(user, TRUE) || !COOLDOWN_FINISHED(src, next_flyer) || !use_plastic())
			return FALSE
		COOLDOWN_START(src, next_flyer, 1 SECONDS)
		var/obj/item/diner_flyer/flyer = new(get_turf(src), business)
		user.put_in_hands(flyer)
		playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
		return TRUE
	if(action == "barker")
		var/enabled = params["enabled"]
		if(!in_reach(user) || !staff_card(user, TRUE) || !isnum(enabled) || (enabled != TRUE && enabled != FALSE) || barker == enabled)
			return FALSE
		barker = enabled
		refresh_showcase()
		SStgui.update_uis(src)
		return TRUE
	if(action == "showcase")
		return set_showcase(user, dish, params["version"], params["enabled"])
	if(action == "move_dish")
		return move_dish(user, dish, params["direction"], params["revision"])
	if(action == "save_dish")
		return save_dish(user, dish, params)
	if(action == "delete")
		if(!dish || !in_reach(user) || !staff_card(user, TRUE) || params["version"] != dish["version"])
			return FALSE
		business.dishes -= id
		if(id in showcase)
			showcase -= id
			refresh_showcase()
		menu_changed(id, dish["active"])
		return TRUE
	if(!("ordering" in business.upgrades))
		return FALSE
	var/datum/diner_basket/basket = basket_for(user)
	// Relative clicks can share a catalogue revision. Only checkout and reset replace the whole basket.
	var/adjusting = action == "quantity" || action == "remove"
	if(params["revision"] != (adjusting ? revision : revision + basket.changes))
		return FALSE
	var/list/cart = basket.items
	switch(action)
		if("quantity")
			var/delta = params["delta"]
			if(!dish || !dish["active"] || !isnum(delta) || (delta != 1 && delta != -1))
				return FALSE
			var/amount = cart[id] + delta
			if(amount < 1 || amount > 20)
				return FALSE
			cart[id] = amount
		if("remove")
			if(!dish || !cart[id])
				return FALSE
			cart -= id
		if("reset")
			cart.Cut()
		if("print")
			var/takeaway = params["takeaway"]
			if((takeaway != TRUE && takeaway != FALSE) || !length(cart) || !COOLDOWN_FINISHED(src, next_print))
				return FALSE
			if(!print_order(user, cart, takeaway, params["pager"], params["guest"]))
				return FALSE
			basket.printed_count++
		else
			return FALSE
	basket.changes++
	return TRUE

#undef DINER_DESCRIPTION_LIMIT
#undef DINER_PITCH_RANGE
#undef DINER_PITCH_INTERVAL
#undef DINER_DISPLAY_INTERVAL
