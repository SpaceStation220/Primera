/// The label stays on the dish when it is removed from the bag.
/datum/component/diner_dish_label
	dupe_mode = COMPONENT_DUPE_UNIQUE_PASSARGS
	/// Grammatical gender for arbitrary labels without dictionary forms.
	var/original_gender
	/// Name currently written on the label.
	var/title

/datum/component/diner_dish_label/Initialize(new_title)
	var/obj/item/item = parent
	if(!is_diner_menu_sample(item))
		return COMPONENT_INCOMPATIBLE
	original_gender = item.declent_ru("gender")
	apply_label(new_title)

/datum/component/diner_dish_label/InheritComponent(datum/component/diner_dish_label/new_label, i_am_original, new_title)
	apply_label(new_label ? new_label.title : new_title)

/// Use known inflections when they preserve the exact printed title.
/datum/component/diner_dish_label/proc/apply_label(new_title)
	var/obj/item/item = parent
	title = new_title
	var/base_name = initial(item.name)
	// The editor pre-fills the translated nominative, including any drink or salad suffix.
	var/list/forms = item.ru_names
	if(forms?["base"] != base_name || forms?[NOMINATIVE] != title)
		forms = ru_names_toml(base_name)
	if(!length(forms) || forms[NOMINATIVE] != title)
		// Treat an arbitrary menu title as a fixed proper name.
		forms = ru_names_list(base_name, title, title, title, title, title, title, original_gender)
	item.ru_names_rename(forms)
	item.name = title

/// Loose items, tray contents and unpacked takeaway orders share the same buffer.
/obj/machinery/diner/packer
	name = "Упаковщик «Пит-стоп»"
	desc = "Собирает заказ на поднос или в пакет. Для кухонной копии на обоих есть зажим."
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "packer"
	view_kind = "packer"
	has_printer = TRUE
	/// Physical items mapped to unique slot IDs. Two identical dishes may belong to different orders.
	var/list/loaded = list()
	/// Flattened serving previews, valid only while the same appearance is in the buffer.
	var/list/serving_previews = list()
	/// Drive the press only after a successful handoff, even if other items were ejected.
	var/packed_count = 0
	/// Short-lived snapshots only. The physical order goes straight to the operator.
	var/mutable_appearance/pressed_order
	/// The matching open bag while the jaws are apart.
	var/mutable_appearance/open_bag
	/// Includes receipts, keeping the list bounded even with multiple orders.
	var/const/capacity = 32

/obj/machinery/diner/packer/Destroy()
	pressed_order = null
	open_bag = null
	dump_inventory_contents(loaded)
	loaded.Cut()
	serving_previews.Cut()
	return ..()

/obj/machinery/diner/packer/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone in loaded)
		serving_previews -= gone
		loaded -= gone
		revision++
		if(!QDELETED(src))
			update_appearance(UPDATE_ICON)

/obj/machinery/diner/packer/update_icon_state()
	if(panel_open)
		icon_state = initial(icon_state)
	else if(open_bag)
		icon_state = "packer_press"
	else if(pressed_order)
		icon_state = "packer_out"
	else
		icon_state = length(loaded) ? "packer_feed" : initial(icon_state)
	return ..()

/// Keep the actual serving on the rollers, clipped between the jaws in each projection.
/obj/machinery/diner/packer/update_overlays()
	. = ..()
	if(panel_open)
		return
	if(pressed_order)
		. += open_bag || pressed_order
		return
	var/has_slip = FALSE
	var/obj/item/sample
	for(var/obj/item/item as anything in loaded)
		if(istype(item, /obj/item/paper/carbon_copy/diner))
			has_slip = TRUE
		else if(!sample)
			sample = item
		if(sample && has_slip)
			break
	if(sample)
		var/static/list/apertures = list()
		var/icon/aperture = apertures["[dir]"]
		if(!aperture)
			aperture = icon('modular_bandastation/overmap/icons/diner_service.dmi', "packer_aperture", dir)
			apertures["[dir]"] = aperture
		var/mutable_appearance/belt = mutable_appearance(appearance_flags = KEEP_TOGETHER)
		belt.filters = filter(type = "alpha", icon = aperture)
		belt.overlays += press_item(sample, dir == EAST ? 1 : (dir == WEST ? -1 : 0), (dir & (EAST | WEST)) ? -2 : -1)
		. += belt
	if(has_slip)
		. += "packer_slip"

/// SIDE_MAP depth belongs to the machine, not to the item's previous table or hand.
/obj/machinery/diner/packer/proc/press_item(obj/item/item, x, z)
	var/mutable_appearance/picture = copy_appearance_filter_overlays(item.appearance)
	picture.plane = FLOAT_PLANE
	picture.layer = FLOAT_LAYER
	picture.pixel_x = 0
	picture.pixel_y = 0
	picture.pixel_w = x
	picture.pixel_z = z
	return picture

/// Capture the chosen series before handing it over. No timers hold the food or its owner.
/obj/machinery/diner/packer/proc/show_order(obj/item/container, print_suffix, takeaway, has_slip)
	open_bag = null
	pressed_order = mutable_appearance(appearance_flags = KEEP_TOGETHER)
	var/static/icon/bounds = icon('icons/effects/alphacolors.dmi', "white")
	pressed_order.filters = filter(type = "alpha", icon = bounds)
	if(takeaway)
		if(length(container.contents))
			open_bag = mutable_appearance(icon, "bag[print_suffix]_open")
			open_bag.pixel_z = -5
			if(has_slip)
				var/mutable_appearance/slip = mutable_appearance(icon, "packer_slip")
				slip.pixel_z = 5
				open_bag.overlays += slip
		pressed_order.overlays += press_item(container, 0, -6)
	else
		var/mutable_appearance/tray = mutable_appearance(icon, container.icon_state)
		tray.pixel_z = dir == SOUTH ? -4 : (dir == NORTH ? 0 : -1)
		pressed_order.overlays += tray
		for(var/obj/item/serving in container.contents)
			pressed_order.overlays += press_item(serving, serving.pixel_w, serving.pixel_z + tray.pixel_z)
		if(has_slip && dir != NORTH)
			var/mutable_appearance/label = mutable_appearance(icon, "bag_label")
			label.pixel_w = dir == SOUTH ? 7 : (dir == EAST ? 6 : -17)
			label.pixel_z = dir == SOUTH ? -3 : 0
			pressed_order.overlays += label
	update_appearance(UPDATE_ICON)
	addtimer(CALLBACK(src, PROC_REF(advance_press)), open_bag ? 0.4 SECONDS : 0.8 SECONDS, TIMER_UNIQUE | TIMER_OVERRIDE | TIMER_NO_HASH_WAIT)

/// An immediately following order replaces this one, including its timer.
/obj/machinery/diner/packer/proc/advance_press()
	if(open_bag)
		open_bag = null
		addtimer(CALLBACK(src, PROC_REF(advance_press)), 0.8 SECONDS, TIMER_UNIQUE | TIMER_OVERRIDE | TIMER_NO_HASH_WAIT)
	else
		pressed_order = null
	update_appearance(UPDATE_ICON)

/obj/machinery/diner/packer/examine(mob/user)
	. = ..()
	if(!business || !("packer" in business.upgrades))
		. += span_notice("Приёмник под пломбой. Нужен допуск «Работа с чеками».")
	if(panel_open && length(loaded))
		. += span_notice("Alt + ЛКМ — освободить лоток.")

/obj/machinery/diner/packer/click_alt(mob/user)
	if(!panel_open || !can_service(user))
		return ..()
	dump_inventory_contents(loaded)
	return CLICK_ACTION_SUCCESS

/obj/machinery/diner/packer/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(istype(tool, /obj/item/diner_cartridge))
		return insert_cartridge(user, tool)
	if(!in_reach(user) || tool != user.get_active_held_item())
		return ITEM_INTERACT_BLOCKING
	var/diner_bag = istype(tool, /obj/item/storage/box/papersack/diner)
	var/returning_container = !length(tool.contents) && (diner_bag || istype(tool, /obj/item/plate/diner))
	if(!staff_card(user, service = !returning_container))
		return ITEM_INTERACT_BLOCKING
	if(returning_container)
		return recycle_container(user, tool)
	var/refill = load_printer(user, tool)
	if(refill)
		return refill
	var/obj/item/carrier
	var/list/incoming = list(tool)
	if(diner_bag || istype(tool, /obj/item/storage/bag/tray) || istype(tool, /obj/item/plate/diner))
		carrier = tool
		if(carrier.atom_storage.locked)
			balloon_alert(user, diner_bag ? "пакет закрыт" : "поднос закрыт")
			return ITEM_INTERACT_BLOCKING
		if(!length(carrier.contents))
			balloon_alert(user, "поднос пуст")
			return ITEM_INTERACT_BLOCKING
		incoming = carrier.contents.Copy()
	if(length(loaded) + length(incoming) > capacity)
		balloon_alert(user, "лоток полон")
		return ITEM_INTERACT_BLOCKING
	var/has_receipt = (locate(/obj/item/paper/carbon_copy/diner) in loaded)
	for(var/obj/item/item as anything in incoming)
		if(!istype(item) || item.anchored || (item.item_flags & ABSTRACT) || (item.flags_1 & HOLOGRAM_1) || HAS_TRAIT(item, TRAIT_NODROP) || HAS_TRAIT(item, TRAIT_NO_STORAGE_INSERT))
			balloon_alert(user, "это нельзя упаковать")
			return ITEM_INTERACT_BLOCKING
		if(istype(item, /obj/item/paper/carbon_copy/diner))
			if(!("packer" in business.upgrades))
				balloon_alert(user, "приёмник чеков опломбирован")
				return ITEM_INTERACT_BLOCKING
			if(has_receipt && !("packing_select" in business.upgrades))
				balloon_alert(user, "в приёмнике уже есть чек")
				return ITEM_INTERACT_BLOCKING
			has_receipt = TRUE
	if(diner_bag)
		return recycle_container(user, carrier, incoming)
	if(carrier)
		if(!unload_carrier(carrier, incoming))
			SStgui.update_uis(src)
			return ITEM_INTERACT_BLOCKING
	else if(user.transferItemToLoc(tool, src) && !QDELETED(tool) && tool.loc == src)
		loaded[tool] = "[++revision]"
		update_appearance(UPDATE_ICON)
	else
		return ITEM_INTERACT_BLOCKING
	SStgui.update_uis(src)
	return ITEM_INTERACT_SUCCESS

/// Storage callbacks may move or delete an item during removal.
/obj/machinery/diner/packer/proc/unload_carrier(obj/item/carrier, list/incoming)
	for(var/obj/item/item as anything in incoming)
		if(QDELETED(carrier) || carrier.atom_storage.locked || QDELETED(item) || item.loc != carrier)
			update_appearance(UPDATE_ICON)
			return FALSE
		carrier.atom_storage.attempt_remove(item, src, silent = TRUE)
		if(QDELETED(item) || item.loc != src)
			continue
		// ItemRemovedFromPlate transfers the tray's click offsets to pixel_x/y.
		if(istype(carrier, /obj/item/plate/diner))
			item.pixel_x = item.base_pixel_x
			item.pixel_y = item.base_pixel_y
		loaded[item] = "[++revision]"
	update_appearance(UPDATE_ICON)
	return TRUE

/// Check the feed and take possession before unpacking a bag. Never shred its contents or clip.
/obj/machinery/diner/packer/proc/recycle_container(mob/living/user, obj/item/container, list/incoming)
	if(container.loc != user || (container.flags_1 & HOLOGRAM_1) || (container.resistance_flags & ON_FIRE))
		return ITEM_INTERACT_BLOCKING
	var/datum/component/diner_receipt_clip/clip = container.GetComponent(/datum/component/diner_receipt_clip)
	if(clip?.receipt && !length(incoming))
		balloon_alert(user, "сначала снимите чек")
		return ITEM_INTERACT_BLOCKING
	var/takeaway = !istype(container, /obj/item/plate/diner)
	var/obj/item/diner_cartridge/cartridge = takeaway ? paper : plastic
	if(!cartridge || cartridge.remaining >= cartridge.capacity)
		balloon_alert(user, cartridge ? "кассета полна" : (takeaway ? "нет кассеты для бумаги" : "нет кассеты для пластика"))
		return ITEM_INTERACT_BLOCKING
	if(!user.transferItemToLoc(container, src))
		return ITEM_INTERACT_BLOCKING
	if(length(incoming))
		unload_carrier(container, incoming)
	if(QDELETED(container) || container.loc != src || length(container.contents))
		if(!QDELETED(container) && container.loc == src)
			user.put_in_hands(container)
		SStgui.update_uis(src)
		return ITEM_INTERACT_BLOCKING
	if(clip?.receipt)
		clip.detach(user)
	qdel(container)
	cartridge.remaining++
	revision++
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	SStgui.update_uis(src)
	return ITEM_INTERACT_SUCCESS

/// Only ordinary dishes and drink containers can be given a menu name.
/obj/machinery/diner/packer/proc/can_label(obj/item/item)
	return !QDELETED(item) && is_diner_menu_sample(item) && !(item.flags_1 & HOLOGRAM_1) && !(item.item_flags & ABSTRACT)

/// Share the carrier swatches with the packer. Only the supplier previews masks.
/datum/diner_business/proc/print_samples(include_masks = TRUE)
	var/static/list/styles
	var/static/list/styles_with_masks
	if(!styles)
		styles = list()
		for(var/id in list("classic") + packaging_styles)
			var/list/style = packaging_styles[id]
			var/suffix = style ? style["suffix"] : null
			var/icon/bag = icon('modular_bandastation/overmap/icons/diner_service.dmi', "bag[suffix]")
			var/icon/tray = icon('modular_bandastation/overmap/icons/diner_service.dmi', "tray[suffix]")
			styles += list(list(
				"id" = id,
				"name" = style ? style["name"] : "Классика",
				"bag" = icon2base64(bag),
				"tray" = icon2base64(tray),
			))
	if(!include_masks)
		return styles
	if(!styles_with_masks)
		styles_with_masks = list()
		for(var/list/sample as anything in styles)
			var/suffix = packaging_styles[sample["id"]]?["suffix"]
			var/mask = icon2base64(icon('modular_bandastation/overmap/icons/diner_masks.dmi', "mask[suffix]"))
			styles_with_masks += list(sample + list("mask" = mask))
	return styles_with_masks

/obj/machinery/diner/packer/ui_static_data(mob/user)
	return list(
		"styles" = business.print_samples(include_masks = FALSE),
		"bag_capacity" = /datum/storage/box/diner::max_slots,
		"tray_capacity" = /datum/storage/bag/tray::max_slots,
	)

/// Compare in draw order without allocating a temporary list on every UI tick.
/obj/machinery/diner/packer/proc/plate_matches(obj/item/plate/plate, list/parts)
	var/index = 0
	for(var/obj/item/part in plate.vis_contents)
		if(part.loc != plate)
			continue
		index++
		if(index > length(parts) || parts[index] != part.appearance)
			return FALSE
	return index == length(parts)

/obj/machinery/diner/packer/proc/plate_preview(obj/item/plate/plate)
	if(!length(plate.vis_contents))
		serving_previews -= plate
		return null
	var/list/preview = serving_previews[plate]
	if(preview && preview["appearance"] == plate.appearance && plate_matches(plate, preview["parts"]))
		return preview["image"]
	var/list/parts = list()
	var/icon/photo = plate_photo(plate, parts)
	if(!length(parts))
		serving_previews -= plate
		return null
	var/encoded = icon2base64(photo)
	serving_previews[plate] = list("appearance" = plate.appearance, "parts" = parts, "image" = encoded)
	return encoded

/// getFlatIcon omits vis_contents. Keep the click offsets and expand the canvas at all four edges.
/obj/machinery/diner/packer/proc/plate_photo(obj/item/plate/plate, list/parts)
	var/icon/photo = diner_serving_icon(plate)
	var/left = 0
	var/bottom = 0
	var/right = photo.Width()
	var/top = photo.Height()
	var/list/layers = list()
	for(var/obj/item/part in plate.vis_contents)
		if(part.loc != plate)
			continue
		parts += part.appearance
		var/icon/layer_icon = diner_serving_icon(part)
		layers[part] = layer_icon
		var/x = part.pixel_w + part.pixel_x
		var/y = part.pixel_z + part.pixel_y
		left = min(left, x)
		bottom = min(bottom, y)
		right = max(right, x + layer_icon.Width())
		top = max(top, y + layer_icon.Height())
	photo.Crop(1 + left, 1 + bottom, right, top)
	for(var/obj/item/part as anything in layers)
		photo.Blend(layers[part], ICON_OVERLAY, 1 + part.pixel_w + part.pixel_x - left, 1 + part.pixel_z + part.pixel_y - bottom)
	return photo

/// Plain sprites use DmIcon. Preserve the actual fillings, toppings and liquid colour for manual selection.
/obj/machinery/diner/packer/proc/serving_preview(obj/item/item)
	if(istype(item, /obj/item/plate))
		return plate_preview(item)
	if(!length(item.overlays) && !length(item.underlays) && !item.color)
		return null
	var/list/preview = serving_previews[item]
	if(!preview || preview["appearance"] != item.appearance)
		preview = list("appearance" = item.appearance, "image" = icon2base64(diner_serving_icon(item)))
		serving_previews[item] = preview
	return preview["image"]

/obj/machinery/diner/packer/ui_data(mob/user)
	var/list/items = list()
	var/list/receipts = list()
	for(var/obj/item/item as anything in loaded)
		if(istype(item, /obj/item/paper/carbon_copy/diner))
			continue
		var/labelable = can_label(item)
		items += list(list(
			"id" = loaded[item],
			"name" = item.declent_ru(NOMINATIVE),
			"image" = (labelable || istype(item, /obj/item/plate)) ? serving_preview(item) : null,
			"icon" = item.icon,
			"icon_state" = item.icon_state,
			"labelable" = labelable,
		))
	for(var/obj/item/paper/carbon_copy/diner/receipt in loaded)
		var/datum/diner_order/order = receipt.order
		receipts += list(list(
			"id" = loaded[receipt],
			"order_number" = order.number,
			"guest_name" = order.guest_name,
			"pager_number" = order.pager_number,
			"total" = order.total,
			"positions" = order.rows,
			"takeaway" = order.takeaway,
		))
	return list(
		"kind" = view_kind,
		"revision" = revision,
		"capacity" = capacity,
		"packed_count" = packed_count,
		"paper" = paper ? paper.remaining : -1,
		"plastic" = plastic ? plastic.remaining : -1,
		"selective" = ("packing_select" in business.upgrades),
		"receipts_enabled" = ("packer" in business.upgrades),
		"unlocked_styles" = list("classic") + (business.upgrades & business.packaging_styles),
		"items" = items,
		"receipts" = receipts,
	)

/obj/machinery/diner/packer/handle_action(mob/living/user, action, list/params)
	if(!in_reach(user) || !staff_card(user, TRUE) || params["revision"] != revision)
		return FALSE
	if(action != "dispense_empty" && !length(loaded))
		return FALSE
	if(action == "eject")
		dump_inventory_contents(loaded)
		return TRUE
	if(action == "eject_one")
		var/id = params["id"]
		if(!istext(id))
			return FALSE
		for(var/obj/item/item as anything in loaded)
			if(loaded[item] != id || QDELETED(item) || item.loc != src)
				continue
			item.forceMove(drop_location())
			if(!QDELETED(item))
				user.put_in_hands(item)
			return TRUE
		return FALSE
	if(action != "pack" && action != "dispense_empty")
		return FALSE
	var/takeaway = params["takeaway"]
	if(!isnull(takeaway) && takeaway != TRUE && takeaway != FALSE)
		return FALSE
	var/style = params["style"]
	if(!isnull(style) && (!istext(style) || !(style in business.packaging_styles) || !(style in business.upgrades)))
		return FALSE
	var/selective = ("packing_select" in business.upgrades)
	var/list/ids = params["items"]
	var/receipt_id = params["receipt"]
	var/list/links = params["links"]
	if(action == "dispense_empty")
		if(isnull(takeaway) || !isnull(ids) || !isnull(receipt_id) || !isnull(links))
			return FALSE
		if(!selective)
			for(var/obj/item/item as anything in loaded)
				if(!istype(item, /obj/item/paper/carbon_copy/diner))
					return FALSE
		return pack_order(user, list(), null, null, takeaway, style)
	if(!isnull(links) && !islist(links))
		return FALSE
	if(selective)
		if(!islist(ids) || !length(ids) || length(ids) > length(loaded) || (!isnull(receipt_id) && !istext(receipt_id)))
			return FALSE
	else if(!isnull(ids) || !isnull(receipt_id) || length(links))
		return FALSE
	var/list/selected = list()
	var/obj/item/paper/carbon_copy/diner/receipt
	for(var/obj/item/item as anything in loaded)
		if(QDELETED(item) || item.loc != src)
			continue
		var/item_id = loaded[item]
		if(istype(item, /obj/item/paper/carbon_copy/diner))
			if(!selective || item_id == receipt_id)
				receipt = item
		else if(!selective || (item_id in ids))
			selected[item_id] = item
	if(!length(selected) || (selective && (length(selected) != length(ids) || (!isnull(receipt_id) && !receipt))))
		return FALSE
	var/list/labels
	if(length(links))
		labels = labels_for_order(links, selected, receipt)
		if(!labels)
			return FALSE
	if(isnull(takeaway))
		takeaway = receipt ? receipt.order.takeaway : TRUE
	return pack_order(user, assoc_to_values(selected), receipt, labels, takeaway, style)

/// Resolve untrusted links against the selected items and the exact printed receipt.
/obj/machinery/diner/packer/proc/labels_for_order(list/links, list/selected, obj/item/paper/carbon_copy/diner/receipt)
	if(!receipt?.order.number || receipt.loc != src || length(links) > length(selected))
		return null
	var/list/labels = list()
	var/list/quantities = list()
	for(var/list/link as anything in links)
		if(!islist(link))
			return null
		var/item_id = link["item"]
		var/position_id = link["position"]
		if(!istext(item_id) || !istext(position_id))
			return null
		var/obj/item/item = selected[item_id]
		var/list/position = receipt.order.positions[position_id]
		if(!can_label(item) || (item in labels) || !position || quantities[position_id] >= position["amount"])
			return null
		quantities[position_id]++
		labels[item] = position["name"]
	return labels

/// The receipt clips to the outside and never takes up a storage slot.
/obj/machinery/diner/packer/proc/pack_order(mob/living/user, list/selected, obj/item/paper/carbon_copy/diner/receipt, list/labels, takeaway, style)
	var/obj/item/diner_cartridge/cartridge = takeaway ? paper : plastic
	if(!cartridge)
		balloon_alert(user, takeaway ? "нет кассеты для бумаги" : "нет кассеты для пластика")
		return FALSE
	if(!cartridge.remaining)
		balloon_alert(user, takeaway ? "бумага кончилась" : "пластик кончился")
		return FALSE
	var/print_suffix = style ? business.packaging_styles[style]["suffix"] : null
	var/obj/item/container
	if(takeaway)
		container = new /obj/item/storage/box/papersack/diner(src, print_suffix)
	else
		container = new /obj/item/plate/diner(src, print_suffix)
	var/datum/storage/storage = container.atom_storage
	if(length(selected) > storage.max_slots)
		balloon_alert(user, takeaway ? "в пакете нет места" : "на подносе нет места")
		qdel(container)
		return FALSE
	var/weight = 0
	for(var/obj/item/item as anything in selected)
		weight += item.w_class
		if(!storage.can_insert(item, user, messages = FALSE))
			balloon_alert(user, takeaway ? "это не положить в пакет" : "это не поставить на поднос")
			qdel(container)
			return FALSE
	if(weight > storage.max_total_storage)
		balloon_alert(user, takeaway ? "пакет слишком тяжёлый" : "на подносе нет места")
		qdel(container)
		return FALSE
	for(var/obj/item/item as anything in selected)
		var/must_remain = !takeaway || (labels && (item in labels))
		if(item.loc != src || !storage.attempt_insert(item, user, messages = FALSE) || (must_remain && (QDELETED(item) || item.loc != container)))
			for(var/obj/item/unpacked in container.contents.Copy())
				unpacked.forceMove(src)
				loaded[unpacked] = "[++revision]"
			update_appearance(UPDATE_ICON)
			qdel(container)
			balloon_alert(user, "заказ не поместился")
			return FALSE
	if(!takeaway)
		// Centre each row once at the press. The plate keeps subsequent hand placements untouched.
		var/count = length(selected)
		var/back_row = count <= 3 ? count : round((count + 1) / 2)
		for(var/index in 1 to count)
			var/obj/item/dish = selected[index]
			var/front = index > back_row
			var/columns = front ? count - back_row : back_row
			var/column = front ? index - back_row : index
			dish.pixel_w = (2 * column - columns - 1) * round(12 / columns)
			dish.pixel_z = count <= 3 ? 0 : (front ? -3 : 3)
	// A blank carrier has no items leaving the machine to advance the revision in Exited().
	if(!length(selected))
		revision++
	cartridge.remaining--
	// Apply the labels only once every item has fit into the order.
	for(var/obj/item/item as anything in labels)
		item.AddComponent(/datum/component/diner_dish_label, labels[item])
	if(receipt)
		var/datum/component/diner_receipt_clip/clip = container.GetComponent(/datum/component/diner_receipt_clip)
		clip.attach(receipt)
	show_order(container, print_suffix, takeaway, !!receipt)
	container.forceMove(drop_location())
	user.put_in_hands(container)
	packed_count++
	if(takeaway)
		playsound(src, 'sound/items/handling/cardboard_box/cardboard_box_rustle.ogg', 40, FALSE)
	return TRUE
