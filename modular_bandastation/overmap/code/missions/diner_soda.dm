/// Keep the housing and its interface when the appliance is rebuilt.
/obj/item/circuitboard/machine/chem_dispenser/drinks/fullupgrade/diner
	name = "Boar Rush Soda Dispenser"
	build_path = /obj/machinery/chem_dispenser/drinks/fullupgrade/diner

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner
	name = "раздатчик содовой «Хряк Форсаж»"
	desc = "Настольный автомат с экраном для гостей. Все краны разблокированы."
	icon = 'modular_bandastation/overmap/icons/diner_soda.dmi'
	nopower_state = "soda_dispenser_off"
	has_panel_overlay = TRUE
	circuit = /obj/item/circuitboard/machine/chem_dispenser/drinks/fullupgrade/diner
	/// Site licenses travel with this machine. Saved recipes still belong to the dispenser.
	var/datum/diner_business/business
	/// Separate read-only TGUI source. No dispenser actions or private recipes are exposed.
	var/datum/diner_soda_display/display
	/// Each feed holds the actual items loaded into this machine, apart from the one under the tap.
	var/list/cup_stacks = list("paper" = list(), "glass" = list())
	var/static/list/cup_limits = list("paper" = 7, "glass" = 8)
	/// Only confirmed physical pours enqueue a dose, including partially completed recipes.
	var/list/pending_doses = list()
	/// Serial distinguishes identical successive pours from periodic TGUI refreshes.
	var/event_id = 0
	var/event_type = "reset"
	var/list/event_doses = list()
	/// State sampled by the small live DMI on the rear of the cabinet.
	var/screen_fill = 0
	var/screen_color = "#ffffff"
	var/screen_stream_color = "#ffffff"
	var/screen_action = "idle"
	/// Only the transition from pouring to full can start the wings on the cabinet.
	var/show_completion = FALSE
	var/list/screen_ingredients = list()
	var/screen_stream_art = 0
	var/screen_duration = 0
	/// One completion callback per action. Motion is local to the client.
	var/screen_timer
	/// Projected surface shared with the menu terminal.
	var/obj/effect/abstract/diner_display/soda/world_screen
	/// Stable effect identifiers shared with the TGUI canvas. Never index the sorted tap list.
	var/static/list/tap_art = list(
		/datum/reagent/water = 1,
		/datum/reagent/consumable/sodawater = 2,
		/datum/reagent/consumable/ice = 3,
		/datum/reagent/consumable/tea = 4,
		/datum/reagent/consumable/icetea = 5,
		/datum/reagent/consumable/lemonjuice = 6,
		/datum/reagent/consumable/space_cola = 7,
		/datum/reagent/consumable/dr_gibb = 8,
		/datum/reagent/consumable/lemon_lime = 9,
		/datum/reagent/consumable/melon_soda = 10,
		/datum/reagent/consumable/pwr_game = 11,
		/datum/reagent/consumable/shamblers = 12,
		/datum/reagent/consumable/spacemountainwind = 13,
		/datum/reagent/consumable/sol_dry = 14,
		/datum/reagent/consumable/space_up = 15,
		/datum/reagent/consumable/ethanol/thirteenloko = 16,
		/datum/reagent/consumable/ethanol/whiskey_cola = 17,
		/datum/reagent/consumable/coffee = 22,
		/datum/reagent/consumable/cream = 23,
		/datum/reagent/consumable/grenadine = 24,
		/datum/reagent/consumable/limejuice = 25,
		/datum/reagent/consumable/menthol = 26,
		/datum/reagent/consumable/orangejuice = 27,
		/datum/reagent/consumable/pineapplejuice = 28,
		/datum/reagent/consumable/sugar = 29,
		/datum/reagent/consumable/tomatojuice = 30,
		/datum/reagent/toxin/mindbreaker = 31,
		/datum/reagent/toxin/staminatoxin = 32,
		/datum/reagent/consumable/tonic = 33,
	)

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/Initialize(mapload)
	. = ..()
	RegisterSignal(src, COMSIG_STORAGE_DUMP_CONTENT, PROC_REF(on_storage_dump))
	display = new(src)
	refresh_soda_screen()
	var/area/ruin/space/has_grav/allamericandiner/operational/site = get_area(src)
	if(istype(site))
		bind_business(site.get_business())

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/bind_business(datum/diner_business/site)
	if(business)
		UnregisterSignal(business, COMSIG_DINER_SODA_UPGRADE)
	business = site
	if(business)
		RegisterSignal(business, COMSIG_DINER_SODA_UPGRADE, PROC_REF(refresh_licenses))
	if(!QDELETED(src))
		update_appearance(UPDATE_OVERLAYS)

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/refresh_licenses()
	SIGNAL_HANDLER
	update_appearance(UPDATE_OVERLAYS)
	update_static_data_for_all_viewers()

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/Destroy()
	for(var/kind in cup_stacks)
		dump_inventory_contents(cup_stacks[kind])
	clear_soda_screen()
	QDEL_NULL(display)
	bind_business(null)
	if(screen_timer)
		deltimer(screen_timer)
	if(beaker?.reagents)
		UnregisterSignal(beaker.reagents, COMSIG_REAGENTS_HOLDER_UPDATED)
	return ..()

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/update_overlays()
	. = ..()
	// The service hatch overlaps the tops of the feeds. The jet belongs above the cup.
	if(panel_open)
		. = soda_screen_overlays() + .
	else
		. += soda_screen_overlays()
	if(display && !QDELETED(src))
		refresh_soda_screen()

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/wrench_act(mob/living/user, obj/item/tool)
	if(panel_open)
		return default_change_direction_wrench(user, tool)
	return ..()

/// Opening the hatch also cancels a fastening action already in progress.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/can_be_unfasten_wrench(mob/user, silent)
	if(panel_open)
		return FAILED_UNFASTEN
	return ..()

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/set_anchored(anchorvalue)
	. = ..()
	if(display)
		update_appearance(UPDATE_OVERLAYS)

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/on_set_is_operational(old_value)
	. = ..()
	if(display)
		update_appearance(UPDATE_OVERLAYS)

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/replace_beaker(mob/living/user, obj/item/reagent_containers/new_beaker)
	// A second cup must never eject the drink in progress, even when its feed is full.
	if(beaker && new_beaker && cups_unlocked() && cup_kind(new_beaker))
		if(new_beaker != user.get_active_held_item() || !can_use_feeds(user))
			return FALSE
		var/kind = store_kind(new_beaker)
		if(!kind)
			balloon_alert(user, new_beaker.reagents?.total_volume ? "стакан не пуст" : "нет места для стакана")
			return FALSE
		if(!user.transferItemToLoc(new_beaker, src) || QDELETED(new_beaker) || new_beaker.loc != src)
			return FALSE
		cup_stacks[kind] += new_beaker
		stock_loaded(user)
		return TRUE
	. = ..()
	if(. && beaker && beaker == new_beaker)
		start_serving()

/// Manual insertion and the stack feed use the same dose tracker and guest display.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/start_serving()
	// A paper cup only has a 10u setting, even after the last glass used a different dose.
	if(length(beaker.possible_transfer_amounts) && !(amount in beaker.possible_transfer_amounts))
		amount = beaker.possible_transfer_amounts[1]
	RegisterSignal(beaker.reagents, COMSIG_REAGENTS_HOLDER_UPDATED, PROC_REF(on_contents_changed))
	show_event("reset")

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/Exited(atom/movable/gone, direction)
	var/removed = gone == beaker
	if(!removed && isitem(gone))
		var/list/stack = cup_stacks[cup_kind(gone)]
		if(stack?.Remove(gone) && !QDELETED(src))
			update_appearance(UPDATE_OVERLAYS)
	if(removed && beaker.reagents)
		UnregisterSignal(beaker.reagents, COMSIG_REAGENTS_HOLDER_UPDATED)
	. = ..()
	if(removed && !QDELETED(src))
		show_event("reset")

/// Keep paper and glass separate so the next pour always has the capacity shown to the operator.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/cup_kind(obj/item/cup)
	if(istype(cup, /obj/item/reagent_containers/cup/glass/sillycup/diner))
		return "paper"
	if(istype(cup, /obj/item/reagent_containers/cup/glass/drinkingglass/diner))
		return "glass"

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/cups_unlocked()
	return !QDELETED(business) && ("soda_cups" in business.upgrades)

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/can_use_feeds(mob/living/user)
	return is_operational && !panel_open && can_interact(user) && user.can_perform_action(src, FORBID_TELEKINESIS_REACH)

/// Only empty, loose diner cups may enter their respective feed.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/store_kind(obj/item/cup)
	if(QDELETED(cup))
		return
	var/kind = cup_kind(cup)
	if(!kind || length(cup_stacks[kind]) >= cup_limits[kind])
		return
	if(!cup.reagents || cup.reagents.total_volume || length(cup.contents) || cup.anchored || (cup.flags_1 & HOLOGRAM_1) || HAS_TRAIT(cup, TRAIT_NODROP) || HAS_TRAIT(cup, TRAIT_NO_STORAGE_INSERT))
		return
	return kind

/// Dragging storage onto the dispenser and clicking it with a carrier share the same selective transfer.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/on_storage_dump(datum/source, datum/storage/storage, mob/user)
	SIGNAL_HANDLER
	if(isliving(user))
		load_cups(user, storage)
	return STORAGE_DUMP_HANDLED

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!tool.atom_storage || tool.is_chem_container())
		return ..()
	if(tool != user.get_active_held_item() || !load_cups(user, tool.atom_storage))
		return ITEM_INTERACT_BLOCKING
	return ITEM_INTERACT_SUCCESS

/// Do not empty unrelated items, nested containers, drinks or overflow onto the floor.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/load_cups(mob/living/user, datum/storage/storage)
	if(!can_use_feeds(user) || storage.locked || storage.real_location != storage.parent)
		return FALSE
	if(!cups_unlocked())
		balloon_alert(user, "гнёзда опломбированы")
		return FALSE
	var/atom/carrier = storage.parent
	if(!carrier.IsReachableBy(user) || (ismob(carrier.loc) && carrier.loc != user))
		return FALSE
	var/loaded = FALSE
	for(var/obj/item/cup in carrier.contents.Copy())
		if(QDELETED(carrier) || QDELETED(storage) || storage.locked || storage.real_location != carrier)
			break
		var/kind = store_kind(cup)
		if(!kind || cup.loc != carrier)
			continue
		storage.attempt_remove(cup, src, silent = TRUE)
		if(QDELETED(cup) || cup.loc != src)
			continue
		if(istype(carrier, /obj/item/plate))
			cup.pixel_x = cup.base_pixel_x
			cup.pixel_y = cup.base_pixel_y
		cup_stacks[kind] += cup
		loaded = TRUE
	if(!loaded)
		balloon_alert(user, "нечего загрузить или нет места")
		return FALSE
	stock_loaded(user)
	return TRUE

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/stock_loaded(mob/living/user)
	update_appearance(UPDATE_OVERLAYS)
	balloon_alert(user, "запас пополнен")
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	SStgui.update_uis(src)

/// Moving inside the machine keeps the same cup. Only handing it out triggers Exited().
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/move_cup(mob/living/user, action, kind)
	if(!istext(kind) || !(kind in cup_stacks) || !cups_unlocked() || !can_use_feeds(user))
		return FALSE
	var/list/stack = cup_stacks[kind]
	if(action == "store_cup")
		if(store_kind(beaker) != kind || beaker.loc != src)
			return FALSE
		UnregisterSignal(beaker.reagents, COMSIG_REAGENTS_HOLDER_UPDATED)
		stack += beaker
		beaker = null
		show_event("reset")
	else
		if(!length(stack))
			return FALSE
		var/obj/item/reagent_containers/cup = stack[length(stack)]
		if(QDELETED(cup) || cup.loc != src)
			return FALSE
		if(action == "take_cup")
			if(!user.put_in_active_hand(cup) && !user.put_in_inactive_hand(cup))
				balloon_alert(user, "нужна свободная рука")
				return FALSE
		else
			if(beaker || !cup.can_insert_container(user, src))
				return FALSE
			stack.Cut(length(stack))
			beaker = cup
			start_serving()
	playsound(src, 'sound/machines/click.ogg', 25, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	return TRUE

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/on_contents_changed()
	SIGNAL_HANDLER
	// Let the holder finish reactions and the dispenser collect all doses first.
	if(!screen_timer)
		addtimer(CALLBACK(src, PROC_REF(sync_screen)), 1, TIMER_UNIQUE)

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/dispense_into(datum/reagents/holder, reagent, volume)
	. = ..()
	if(. > 0 && beaker?.reagents == holder)
		pending_doses += list(ingredient_data(GLOB.chemical_reagents_list[reagent], .))

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/ingredient_data(datum/reagent/ingredient, volume)
	. = list(
		"id" = ingredient.name,
		"volume" = round(volume, CHEMICAL_VOLUME_ROUNDING),
		"color" = ingredient.color,
		"art" = tap_art[ingredient.type] || 0,
	)
	// This instant reaction replaces three juices with one product. Keep their slices at the surface.
	if(ingredient.type == /datum/reagent/consumable/triple_citrus)
		var/datum/chemical_reaction/reaction = GLOB.chemical_reactions_list[/datum/chemical_reaction/drink/triple_citrus]
		var/list/flavors = list()
		for(var/juice, units in reaction.required_reagents)
			flavors += list(ingredient_data(GLOB.chemical_reagents_list[juice], volume * units / reaction.results[ingredient.type]))
		.["flavors"] = flavors

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/scene_data()
	var/list/mixture = list()
	for(var/datum/reagent/ingredient as anything in beaker?.reagents.reagent_list)
		mixture += list(ingredient_data(ingredient, ingredient.volume))
	return list(
		"glass" = !isnull(beaker),
		"cupMaterial" = cup_kind(beaker),
		"capacity" = beaker?.volume || 0,
		"contents" = mixture,
		"event_id" = event_id,
		"event_type" = event_type,
		"doses" = event_doses,
	)

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/show_event(kind)
	event_id++
	event_type = kind
	event_doses = pending_doses
	pending_doses = list()
	if(screen_timer)
		deltimer(screen_timer)
		screen_timer = null
	if(kind != "reset" && beaker)
		screen_duration = 0.34 SECONDS
		if(length(event_doses))
			var/list/first = event_doses[1]
			screen_stream_color = soda_color(list(first))
			screen_stream_art = first["art"]
			// Match the single tap and multi-dose timings of createFountain.enqueue().
			screen_duration = (0.37 + first["volume"] * 0.018) SECONDS
			if(length(event_doses) > 1)
				screen_duration = 0
				for(var/list/dose as anything in event_doses)
					screen_duration += (0.16 + min(0.19, dose["volume"] * 0.012)) SECONDS
		screen_timer = addtimer(CALLBACK(src, PROC_REF(finish_event)), screen_duration, TIMER_STOPPABLE)
	sync_screen(kind)
	display?.update_data_for_all_viewers()

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/finish_event()
	screen_timer = null
	sync_screen(completed_pour = screen_action == "pour")

/// Push targets once. The native display animates between them without a server frame loop.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/sync_screen(kind, completed_pour = FALSE)
	if(!kind && screen_timer)
		return
	var/list/previous = screen_ingredients
	screen_ingredients = list()
	screen_fill = 0
	if(beaker)
		screen_fill = beaker.reagents.total_volume / max(1, beaker.volume)
		var/list/mixture = list()
		var/list/scene = scene_data()
		for(var/list/item as anything in scene["contents"])
			if(item["flavors"])
				mixture += item["flavors"]
			else
				mixture += list(item)
		for(var/list/item as anything in mixture)
			var/art = item["art"]
			if(art)
				screen_ingredients["[art]"] += item["volume"]
		// Product order can differ from pour order after a reaction. Keep existing slice slots.
		if(kind != "reset" && length(previous))
			for(var/key in previous.Copy())
				if(screen_ingredients[key])
					previous[key] = screen_ingredients[key]
				else
					previous -= key
			previous |= screen_ingredients
			screen_ingredients = previous
		screen_color = soda_color(mixture)
	screen_action = screen_timer ? kind : (screen_fill >= 1 ? "full" : "idle")
	show_completion = completed_pour && screen_action == "full"
	update_appearance(UPDATE_OVERLAYS)
	show_completion = FALSE

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/ui_interact(mob/user, datum/tgui/ui)
	var/datum/tgui/current = SStgui.try_update_ui(user, src, ui)
	if(!current && !ui)
		current = new(user, src, "DinerSoda", name)
		current.open()
	if(current && isliving(user))
		var/mob/living/operator = user
		current.set_autoupdate(!operator.has_status_effect(/datum/status_effect/hallucination))

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/ui_data(mob/user)
	. = ..()
	.["cup_counts"] = list("paper" = length(cup_stacks["paper"]), "glass" = length(cup_stacks["glass"]))
	.["store_kind"] = cups_unlocked() ? store_kind(beaker) : null
	.["scene"] = scene_data()
	for(var/list/tap as anything in .["chemicals"])
		var/path = GLOB.name2reagent[tap["id"]]
		tap["typepath"] = path
		tap["art"] = tap_art[path] || 0

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/ui_static_data(mob/user)
	. = list(
		"cups_unlocked" = cups_unlocked(),
		"book_unlocked" = !!(business && ("soda_book" in business.upgrades)),
		"pour_unlocked" = !!(business && ("soda_pour" in business.upgrades)),
	)
	if(!.["book_unlocked"])
		return
	var/list/stock = ..()
	.["book_tags"] = stock["all_bitflags"]
	.["book_recipes"] = soda_book()

/// Reuse the stock filters, alternatives and catalyst quantities. Never mutate the parent cache.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/soda_book()
	var/static/list/catalogue
	if(catalogue)
		return catalogue
	catalogue = list()
	var/list/states = diner_glass_states()
	// The TGUI atlas uses the first frame of each DMI state, omitting the two base states.
	var/list/atlas = icon_states_fast('modular_bandastation/overmap/icons/diner_drinks.dmi') - list("hf_empty", "hf_fill0")
	var/list/formulas = get_reaction_list()
	for(var/title in formulas)
		var/list/details = formulas[title]
		var/list/entry = details.Copy()
		var/datum/chemical_reaction/reaction = GLOB.chemical_reactions_list[entry["id"]]
		entry["name"] = title
		entry["icon"] = length(reaction.results) ? atlas.Find(states[reaction.results[1]]) : null
		entry["isColdRecipe"] = reaction.is_cold_recipe
		catalogue += list(entry)
	return catalogue

/// Check the exact formula, including alternatives. A licence never unlocks new chemicals.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/can_pour_from_book(recipe, reagent_name)
	if(!business || !("soda_book" in business.upgrades) || !("soda_pour" in business.upgrades))
		return FALSE
	if(!istext(recipe) || !istext(reagent_name))
		return FALSE
	var/path = GLOB.name2reagent[reagent_name]
	if(!(path in dispensable_reagents))
		return FALSE
	for(var/list/entry as anything in soda_book())
		if("[entry["id"]]" != recipe)
			continue
		var/datum/chemical_reaction/reaction = GLOB.chemical_reactions_list[entry["id"]]
		return (path in reaction.required_reagents) || (path in reaction.required_catalysts)
	return FALSE

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/handle_ui_act(action, params, datum/tgui/ui, datum/ui_state/state)
	switch(action)
		if("place_cup", "store_cup", "take_cup")
			return move_cup(ui.user, action, params["kind"])
		if("delete_recipe")
			return delete_saved_recipe(ui.user, params["recipe"])
		if("diner_dispense")
			if(!can_pour_from_book(params["recipe"], params["reagent"]))
				return FALSE
			return ui_act("dispense", list("reagent" = params["reagent"]), ui, state)
	return ..()

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/ui_act(action, params, datum/tgui/ui, datum/ui_state/state)
	if(action == "reaction_lookup")
		return FALSE
	if(action == "dispense" && (!istext(params["reagent"]) || !(GLOB.name2reagent[params["reagent"]] in dispensable_reagents)))
		return FALSE
	var/before = beaker?.reagents.total_volume
	. = ..()
	if(action == "dispense" || action == "dispense_recipe")
		if(length(pending_doses))
			show_event("pour")
			return TRUE
	else if(action == "remove" && beaker && beaker.reagents.total_volume < before)
		show_event("drain")

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/confirm_clear_recipes(mob/user)
	return tgui_alert(user, "Удалить все рецепты?", "Свои рецепты", list("Да", "Нет")) == "Да"

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/prompt_recipe_name(mob/user)
	return tgui_input_text(user, "Как назвать рецепт?", "Название рецепта", max_length = MAX_NAME_LEN, encode = FALSE)

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/decline_recipe_overwrite(mob/user, recipe_name)
	return tgui_alert(user, "Рецепт «[recipe_name]» уже существует. Перезаписать его?", "Свои рецепты", list("Да", "Нет")) == "Нет"

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/report_missing_reagent(mob/user, reagent)
	visible_message(span_warning("Раздатчик гудит."), span_hear("Вы слышите тихое гудение."))
	to_chat(user, span_warning("Раздатчик не может найти ингредиент <b>[reagent]</b>!"))

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/add_dispenser_instructions(mob/user, list/lines)
	if(panel_open)
		lines += span_notice("Сервисный люк открыт. Гаечный ключ поворачивает раздатчик на 90° по часовой стрелке.")
	else if(anchored)
		lines += span_notice("Чтобы повернуть раздатчик на месте, откройте сервисный люк отвёрткой и примените гаечный ключ.")
	else
		lines += span_notice("Alt + ЛКМ — повернуть влево. Alt + ПКМ — повернуть вправо. Гаечный ключ — закрепить раздатчик.")
	if(in_range(user, src) || isobserver(user))
		lines += span_notice("Показания дисплея\n\
			Скорость зарядки — <b>[display_power(recharge_amount, convert = FALSE)]</b>.\n\
			Расход энергии — <b>[siunit(power_cost, "J/u", 3)]</b>.")
	lines += span_notice("<b>ПКМ</b> — вынуть ёмкость из раздатчика.")

/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/examine(mob/user)
	. = ..()
	if(cups_unlocked())
		var/paper_count = length(cup_stacks["paper"])
		var/glass_count = length(cup_stacks["glass"])
		var/paper_label = declension_ru(paper_count, "бумажный стаканчик", "бумажных стаканчика", "бумажных стаканчиков")
		var/glass_label = declension_ru(glass_count, "стеклянный стакан", "стеклянных стакана", "стеклянных стаканов")
		. += span_notice("В гнёздах [paper_count] [paper_label] из [cup_limits["paper"]] и [glass_count] [glass_label] из [cup_limits["glass"]].")
		. += span_notice("Приложите к раздатчику коробку или поднос с пустыми стаканами. Если кран занят, стаканы можно загружать по одному.")
		. += span_notice("ЛКМ по гнезду — поставить стакан под кран или вернуть пустой в гнездо. ПКМ — взять стакан в руку.")
	else
		. += span_notice("Гнёзда для стаканов опломбированы. Допуск «Подача стаканов» продаётся в «Дозаправке».")
	if(display && is_operational && anchored && !panel_open)
		. += span_notice("<a href='byond://?src=[REF(display)];watch=1'>Посмотреть на гостевой экран</a>")

/// The public display uses the machine as its physical host, never its action handler.
/datum/diner_soda_display
	var/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/machine

/datum/diner_soda_display/New(obj/machinery/chem_dispenser/drinks/fullupgrade/diner/source)
	. = ..()
	machine = source

/datum/diner_soda_display/Destroy()
	SStgui.close_uis(src)
	machine = null
	return ..()

/datum/diner_soda_display/ui_host(mob/user)
	return machine

/datum/diner_soda_display/ui_status(mob/user, datum/ui_state/state)
	if(QDELETED(machine) || !machine.anchored || !machine.is_operational || machine.panel_open || !(machine in view(5, user)))
		return UI_CLOSE
	return min(UI_UPDATE, user.shared_ui_interaction(machine))

/datum/diner_soda_display/Topic(href, list/href_list)
	. = ..()
	if(!. && href_list["watch"] && usr && ui_status(usr, ui_state(usr)) == UI_UPDATE)
		ui_interact(usr)

/datum/diner_soda_display/ui_interact(mob/user, datum/tgui/ui)
	if(!SStgui.try_update_ui(user, src, ui) && !ui)
		ui = new(user, src, "DinerSodaDisplay", machine.name)
		ui.open()

/datum/diner_soda_display/ui_data(mob/user)
	return list("scene" = machine.scene_data())
