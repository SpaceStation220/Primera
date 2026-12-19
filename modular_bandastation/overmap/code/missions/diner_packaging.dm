/// The same clip holds a single physical kitchen slip outside the storage slots.
/datum/component/diner_receipt_clip
	dupe_mode = COMPONENT_DUPE_UNIQUE
	/// Kept in nullspace until detached, preserving handwritten notes and stamps.
	var/obj/item/paper/carbon_copy/diner/receipt

/datum/component/diner_receipt_clip/Initialize()
	if(!istype(parent, /obj/item/storage) && !istype(parent, /obj/item/plate/diner))
		return COMPONENT_INCOMPATIBLE

/datum/component/diner_receipt_clip/RegisterWithParent()
	RegisterSignal(parent, COMSIG_ATOM_EXAMINE, PROC_REF(on_examine))
	RegisterSignal(parent, COMSIG_ATOM_ITEM_INTERACTION, PROC_REF(on_item_interaction))

/datum/component/diner_receipt_clip/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_ATOM_EXAMINE, COMSIG_ATOM_ITEM_INTERACTION))

/datum/component/diner_receipt_clip/Destroy(force)
	if(receipt)
		UnregisterSignal(receipt, COMSIG_QDELETING)
		QDEL_NULL(receipt)
	return ..()

/datum/component/diner_receipt_clip/proc/on_examine(obj/item/source, mob/user, list/examine_list)
	SIGNAL_HANDLER
	if(receipt)
		examine_list += span_notice(receipt.order.render())
		examine_list += span_notice("Снимите кухонную копию чека с зажима через Alt + ПКМ.")
	else
		examine_list += span_notice("К зажиму можно прикрепить кухонную копию чека.")

/datum/component/diner_receipt_clip/proc/on_item_interaction(obj/item/source, mob/living/user, obj/item/tool, list/modifiers)
	SIGNAL_HANDLER
	if(istype(tool, /obj/item/paper/carbon/diner))
		source.balloon_alert(user, "нужна кухонная копия")
		return ITEM_INTERACT_BLOCKING
	if(!istype(tool, /obj/item/paper/carbon_copy/diner))
		return NONE
	if(receipt)
		source.balloon_alert(user, "чек уже закреплён")
		return ITEM_INTERACT_BLOCKING
	if(user.get_active_held_item() != tool || !user.temporarilyRemoveItemFromInventory(tool))
		return ITEM_INTERACT_BLOCKING
	attach(tool)
	return ITEM_INTERACT_SUCCESS

/// The packer and a hand-applied copy use the same clip.
/datum/component/diner_receipt_clip/proc/attach(obj/item/paper/carbon_copy/diner/slip)
	var/obj/item/container = parent
	slip.moveToNullspace()
	receipt = slip
	RegisterSignal(slip, COMSIG_QDELETING, PROC_REF(clear_receipt))
	slip.order.label_item(container)
	container.update_appearance()

/datum/component/diner_receipt_clip/proc/clear_receipt()
	SIGNAL_HANDLER
	var/obj/item/container = parent
	receipt = null
	container.ru_names_rename(ru_names_toml(initial(container.name)))
	container.name = container.declent_ru(NOMINATIVE)
	container.update_appearance()

/// Called by click_alt_secondary after the usual range and interaction checks.
/datum/component/diner_receipt_clip/proc/detach(mob/user)
	if(!receipt)
		return NONE
	var/obj/item/container = parent
	var/obj/item/paper/carbon_copy/diner/slip = receipt
	UnregisterSignal(slip, COMSIG_QDELETING)
	clear_receipt()
	slip.forceMove(container.drop_location())
	user.put_in_hands(slip)
	return CLICK_ACTION_SUCCESS

/// Use the base print state even when a receipt is attached.
/proc/diner_print_description(state)
	var/static/list/descriptions = list(
		// Классика
		"bag" = "Бумажный пакет с эмблемой закусочной «Хряк Форсаж».",
		"tray" = "По центру подноса виден силуэт бегущего хряка.",
		"mask" = "Прорези для глаз приходятся как раз на стёкла нарисованных очков.",
		// Хряк на связи
		"bag_berry" = "На пакете изображён хряк в гарнитуре оператора.",
		"tray_berry" = "Розовый поднос с пятачком посередине и ушками на бортике.",
		"mask_berry" = "Бумажная маска с пятачком и большими наушниками.",
		// Такси «Комета»
		"bag_mint" = "Жёлто-синий пакет с шашечками такси «Комета».",
		"tray_mint" = "По краю подноса тянется золотой хвост «Кометы».",
		"mask_mint" = "Бумажная маска хряка в фуражке водителя такси «Комета».",
		// Обед на орбите
		"bag_blue" = "На пакете изображён хряк в скафандре.",
		"tray_blue" = "В центре подноса видны очертания планеты с кольцами.",
		"mask_blue" = "Маска в виде космического шлема. На месте визора вырезаны отверстия для глаз.",
		// Груз 220
		"bag_cargo" = "Оранжевый пакет с крылышками и разметкой грузового ящика.",
		"tray_cargo" = "По бокам подноса выступают два белых крыла.",
		"mask_cargo" = "Бумажная маска крылатого хряка в защитных очках.",
		// Верфи Зувийена
		"bag_ship" = "Фиолетовый пакет с узором в виде сложенных крыльев моли.",
		"tray_ship" = "На подносе силуэт моли, как на латунной табличке у причала Каравана Зувийена.",
		"mask_ship" = "Фиолетовая маска хряка с бирюзовыми крыльями моли.",
		// ХОНК!
		"bag_honk" = "На дне пакета мелко напечатано «Загляните под поднос».",
		"tray_honk" = "На обороте подноса мелко напечатано «Загляните в пакет».",
		"mask_honk" = "Клоунская маска с красным пятачком и бумажными кудрями.",
		// Лаваленд
		"bag_lava" = "На пакете изображён хряк в шахтёрской каске с фонарём.",
		"tray_lava" = "Оранжевые полосы на тёмном бортике напоминают потоки лавы.",
		"mask_lava" = "Маска шахтёра с Лаваленда. Каска и налобный фонарь тоже из бумаги.",
	)
	return istext(state) ? descriptions[state] : null

/// Both the press and a customer's hand use the regular box weight budget and nesting checks.
/datum/storage/box/diner

/datum/storage/box/diner/New(atom/parent, max_slots, max_specific_storage, max_total_storage, rustle_sound, remove_rustle_sound)
	. = ..()
	set_holdable(
		cant_hold_list = /obj/item/plate/diner,
		exception_hold_list = list(/obj/item/plate, /obj/item/food, /obj/item/reagent_containers/cup),
	)

/// A plate cannot be smuggled into a backpack by putting the empty sack there first.
/datum/storage/box/diner/handle_enter(datum/source, obj/item/arrived)
	. = ..()
	var/obj/item/bag = parent
	if(istype(arrived) && arrived.w_class > bag.w_class)
		bag.update_weight_class(arrived.w_class)

/datum/storage/box/diner/handle_exit(datum/source, obj/item/gone)
	. = ..()
	var/obj/item/bag = parent
	var/size = initial(bag.w_class)
	for(var/obj/item/item in bag)
		size = max(size, item.w_class)
	if(size != bag.w_class)
		bag.update_weight_class(size)

/obj/item/storage/box/papersack/diner
	name = "diner takeaway bag"
	storage_type = /datum/storage/box/diner
	desc = "Бумажный пакет из закусочной «Хряк Форсаж»."
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "bag"
	lefthand_file = 'modular_bandastation/overmap/icons/diner_masks_lefthand.dmi'
	righthand_file = 'modular_bandastation/overmap/icons/diner_masks_righthand.dmi'
	design_changed_message = "рисунок изменён"
	empty_first_message = "сначала опустошите пакет"
	needs_pen_message = "нужна ручка"
	/// Selected print survives emptying the bag and drawing over it with a pen.
	var/print_suffix

/obj/item/storage/box/papersack/diner/Initialize(mapload, selected_print)
	print_suffix = selected_print
	. = ..()
	name = declent_ru(NOMINATIVE)
	AddComponent(/datum/component/diner_receipt_clip)
	// The parent builds its pen menu using src.icon, which is a different atlas.
	for(var/design in papersack_designs)
		papersack_designs[design] = image(/obj/item/storage/box/papersack::icon, icon_state = "paperbag_[design]")
	papersack_designs["None"] = image(initial(icon), icon_state = "bag[print_suffix]_open")

/obj/item/storage/box/papersack/diner/update_icon_state()
	var/previous_state = icon_state
	. = ..()
	if(design_choice != "None")
		icon = /obj/item/storage/box/papersack::icon
	else
		icon = initial(icon)
		if(!length(contents))
			icon_state = "bag[print_suffix]_open"
		else
			var/datum/component/diner_receipt_clip/clip = GetComponent(/datum/component/diner_receipt_clip)
			icon_state = clip?.receipt ? "bag[print_suffix]_receipt" : "bag[print_suffix]"
	if(icon_state != previous_state)
		update_slot_icon()

/obj/item/storage/box/papersack/diner/update_desc(updates)
	. = ..()
	switch(design_choice)
		if("NanotrasenStandard")
			desc = "Бумажный пакет с эмблемой Nanotrasen."
		if("SyndiSnacks")
			desc = "Пакет с эмблемой SyndiSnacks."
		if("Heart")
			desc = "Бумажный пакет с сердечком."
		if("SmileyFace")
			desc = "Бумажный пакет с нарисованной улыбкой."
		else
			desc = diner_print_description("bag[print_suffix]") || initial(desc)

/obj/item/storage/box/papersack/diner/examine(mob/user)
	. = ..()
	if(design_choice == "None")
		. += span_notice("Из пустого пакета без чека можно сделать маску. Прорежьте отверстия для глаз острым предметом.")

/obj/item/storage/box/papersack/diner/click_alt_secondary(mob/user)
	var/datum/component/diner_receipt_clip/clip = GetComponent(/datum/component/diner_receipt_clip)
	return clip.detach(user)

/obj/item/storage/box/papersack/diner/update_overlays()
	. = ..()
	var/datum/component/diner_receipt_clip/clip = GetComponent(/datum/component/diner_receipt_clip)
	if(clip?.receipt && icon_state != "bag[print_suffix]_receipt")
		. += mutable_appearance(initial(icon), "bag_label", appearance_flags = KEEP_APART | RESET_COLOR)

/obj/item/storage/box/papersack/diner/tool_act(mob/living/user, obj/item/tool, list/modifiers)
	if(IS_WRITING_UTENSIL(tool) || !tool.get_sharpness())
		return ..()
	if(length(contents))
		balloon_alert(user, empty_first_message)
		return ITEM_INTERACT_BLOCKING
	// Cutting the sack into a mask destroys the original container and its clip.
	var/datum/component/diner_receipt_clip/clip = GetComponent(/datum/component/diner_receipt_clip)
	if(clip?.receipt)
		balloon_alert(user, "сначала снимите чек")
		return ITEM_INTERACT_BLOCKING
	if(design_choice != "None" && design_choice != "SmileyFace")
		return ..()
	user.show_message(span_notice("Вы прорезаете отверстия для глаз."), MSG_VISUAL)
	new /obj/item/clothing/head/costume/papersack/diner(drop_location(), print_suffix)
	qdel(src)
	return ITEM_INTERACT_SUCCESS

/obj/item/clothing/head/costume/papersack/diner
	name = "diner paper mask"
	desc = "Фирменная маска из пакета «Хряк Форсаж» с прорезями для глаз."
	icon = 'modular_bandastation/overmap/icons/diner_masks.dmi'
	icon_state = "mask"
	worn_icon = 'modular_bandastation/overmap/icons/diner_masks_worn.dmi'
	lefthand_file = 'modular_bandastation/overmap/icons/diner_masks_lefthand.dmi'
	righthand_file = 'modular_bandastation/overmap/icons/diner_masks_righthand.dmi'

/obj/item/clothing/head/costume/papersack/diner/Initialize(mapload, print_suffix)
	icon_state = "mask[print_suffix]"
	. = ..()
	name = declent_ru(NOMINATIVE)
	desc = diner_print_description(icon_state) || initial(desc)

/// Printed orders use the tray's capacity and Alt-click inventory, without bag shortcuts.
/datum/storage/bag/tray/diner
	preserve_item_pixels = TRUE
	allow_quick_gather = FALSE
	allow_quick_empty = FALSE
	numerical_stacking = FALSE

/datum/storage/bag/tray/diner/attempt_insert(obj/item/to_insert, mob/user, override = FALSE, force = STORAGE_NOT_LOCKED, messages = TRUE)
	. = ..()
	if(. && !QDELETED(to_insert) && to_insert.loc == parent)
		var/obj/item/plate/diner/tray = parent
		to_insert.remove_filter(HOVER_OUTLINE_FILTER)
		tray.AddToPlate(to_insert)

/// A table places the entire plate, including drinks and the clipped receipt.
/obj/item/plate/diner
	name = "diner serving tray"
	desc = "Поднос для подачи заказов в зале закусочной «Хряк Форсаж»."
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "tray"
	inhand_icon_state = "foodtray"
	worn_icon_state = "tray"
	slot_flags = ITEM_SLOT_BELT
	pickup_sound = SFX_TRAY_PICKUP
	drop_sound = SFX_TRAY_DROP
	fragile = FALSE
	custom_price = 0

/obj/item/plate/diner/Initialize(mapload, print_suffix)
	. = ..()
	icon_state = "tray[print_suffix]"
	name = declent_ru(NOMINATIVE)
	desc = diner_print_description(icon_state) || initial(desc)
	create_storage(storage_type = /datum/storage/bag/tray/diner)
	AddComponent(/datum/component/diner_receipt_clip)

/obj/item/plate/diner/click_alt_secondary(mob/user)
	var/datum/component/diner_receipt_clip/clip = GetComponent(/datum/component/diner_receipt_clip)
	return clip.detach(user)

/obj/item/plate/diner/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	// Storage accepts drinks as well as food. AddToPlate has already converted the offsets to w/z.
	if(!atom_storage.attempt_insert(tool, user) || QDELETED(tool) || tool.loc != src)
		return ITEM_INTERACT_BLOCKING
	if(LAZYACCESS(modifiers, ICON_X) && LAZYACCESS(modifiers, ICON_Y))
		// Keep the plate's food anchor, but allow clicks across the entire tray.
		tool.pixel_w = clamp(text2num(modifiers[ICON_X]), 1, ICON_SIZE_X) - ICON_SIZE_X / 2
		tool.pixel_z = clamp(text2num(modifiers[ICON_Y]), 1, ICON_SIZE_Y) + placement_offset
	return ITEM_INTERACT_SUCCESS

/obj/item/plate/diner/pre_attack(atom/target, mob/living/user, list/modifiers, list/attack_modifiers)
	// The parent uses the first item on a person. Never do that with cutlery or containers.
	if(iscarbon(target) && length(contents) && !IS_EDIBLE(contents[1]))
		return TRUE
	return ..()

/obj/item/plate/diner/update_overlays()
	. = ..()
	var/datum/component/diner_receipt_clip/clip = GetComponent(/datum/component/diner_receipt_clip)
	if(clip?.receipt)
		var/mutable_appearance/label = mutable_appearance(icon, "bag_label", appearance_flags = KEEP_APART | RESET_COLOR)
		// In SIDE_MAP, moving along y can hide the label behind the tray.
		label.pixel_w = 7
		label.pixel_z = 1
		. += label
