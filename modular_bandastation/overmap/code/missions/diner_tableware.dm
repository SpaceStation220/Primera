/// Keep ordinary plates separate from the packer's receipt-bearing /obj/item/plate/diner.
/obj/item/plate/diner_standard
	oversize_message = "слишком большой предмет"
	full_message = "нет места"
	desc = "На неё можно положить еду. Мощно. Когда не приходится есть спагетти прямо с письменного стола, настроение улучшается."
	icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'

/obj/item/plate/small/diner
	oversize_message = "слишком большой предмет"
	full_message = "нет места"
	desc = "Маленькая тарелка. В самый раз для закусок, десертов и модной современной кухни."
	icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'

/obj/item/plate/large/diner
	oversize_message = "слишком большой предмет"
	full_message = "нет места"
	desc = "Большая тарелка для выездных банкетов. Её также ценят ведущие мукбангов и другие люди внушительной комплекции."
	icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'

/obj/item/plate/diner_standard/placement_text(obj/item/food_item)
	return diner_placement_text(food_item, src)

/obj/item/plate/small/diner/placement_text(obj/item/food_item)
	return diner_placement_text(food_item, src)

/obj/item/plate/large/diner/placement_text(obj/item/food_item)
	return diner_placement_text(food_item, src)

/proc/diner_placement_text(obj/item/food_item, obj/item/plate/plate)
	return "Вы кладёте [food_item.declent_ru(ACCUSATIVE)] на [plate.declent_ru(ACCUSATIVE)]."

/obj/item/storage/bag/tray/diner
	desc = "Металлический поднос для еды."
	icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'

/obj/item/reagent_containers/cup/bowl/diner
	desc = "Простая миска для супов и салатов."
	icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'
	fill_icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'

/// Keep the state selected by the recipe or glass style. Unadapted dishes retain their original art.
/proc/apply_diner_bowl_icon(obj/item/serving)
	if(icon_exists('modular_bandastation/overmap/icons/diner_bowls.dmi', serving.icon_state))
		serving.icon = 'modular_bandastation/overmap/icons/diner_bowls.dmi'

/obj/item/reagent_containers/cup/bowl/diner/on_cup_change(datum/glass_style/style)
	. = ..()
	apply_diner_bowl_icon(src)

/// A style without its own icon (e.g. dashi) also triggers reset, even after a styled soup.
/obj/item/reagent_containers/cup/bowl/diner/on_cup_reset()
	. = ..()
	icon = initial(icon)
	icon_state = initial(icon_state)

/// Keep the paper cup's two states and tint only the visible surface of the drink.
/obj/item/reagent_containers/cup/glass/sillycup/diner
	desc = "Бумажный стаканчик для воды."
	icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'
	fill_icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'
	fill_icon_state = "paper_fill"
	fill_icon_thresholds = list(0)

/obj/item/storage/box/cups/diner
	desc = "На лицевой стороне коробки изображён бумажный стаканчик."
	icon = 'modular_bandastation/overmap/icons/diner_tableware.dmi'
	icon_state = "box"
	illustration = null

/obj/item/storage/box/cups/diner/PopulateContents()
	for(var/i in 1 to 7)
		new /obj/item/reagent_containers/cup/glass/sillycup/diner(src)

/obj/item/reagent_containers/cup/glass/drinkingglass/diner
	desc = "Обычный питьевой стакан."
	icon = 'modular_bandastation/overmap/icons/diner_drinks.dmi'
	icon_state = "hf_empty"
	base_icon_state = "hf_empty"
	fill_icon = 'modular_bandastation/overmap/icons/diner_drinks.dmi'
	fill_icon_state = "hf_fill"
	base_container_type = /obj/item/reagent_containers/cup/glass/drinkingglass

/// Apply the regular style and food preferences first. Only the diner catalog has local captions.
/obj/item/reagent_containers/cup/glass/drinkingglass/diner/on_cup_change(datum/glass_style/style)
	. = ..()
	apply_diner_drink(style.required_drink_type)

/// The component also resets for juices and syrups without a standard glass style.
/obj/item/reagent_containers/cup/glass/drinkingglass/diner/on_cup_reset()
	. = ..()
	icon = initial(icon)
	icon_state = initial(icon_state)
	if(reagents.total_volume)
		var/datum/reagent/main_reagent = reagents.get_master_reagent()
		apply_diner_drink(main_reagent?.type)

/// Reactions already replaced their ingredients. Only the remaining mixture needs layers.
/obj/item/reagent_containers/cup/glass/drinkingglass/diner/proc/apply_diner_drink(main_type)
	var/state
	if(length(reagents.reagent_list) > 1)
		state = diner_canned_state()
		if(!state)
			for(var/datum/reagent/ingredient as anything in reagents.reagent_list)
				if(diner_tap_art(ingredient.type) || ingredient.type == /datum/reagent/consumable/triple_citrus)
					fill_icon_thresholds = null
					icon = 'modular_bandastation/overmap/icons/diner_mixes.dmi'
					icon_state = "base"
					return
	var/list/states = diner_glass_states()
	state ||= states[main_type]
	if(state)
		fill_icon_thresholds = null
		icon = initial(icon)
		icon_state = state

/obj/item/reagent_containers/cup/glass/drinkingglass/diner/update_overlays()
	. = ..()
	if(icon != 'modular_bandastation/overmap/icons/diner_mixes.dmi')
		return
	var/list/amounts = list()
	var/list/mixture = diner_soda_mixture(reagents, amounts)
	. += diner_mix_layers(amounts, reagents.total_volume / volume, diner_soda_color(mixture))

/// Three cans pour two reagents. Check only those exact blends, in either pour order.
/obj/item/reagent_containers/cup/glass/drinkingglass/diner/proc/diner_canned_state()
	var/list/contents_list = reagents.reagent_list
	if(length(contents_list) == 2)
		var/datum/reagent/first = contents_list[1]
		var/datum/reagent/second = contents_list[2]
		if(second.type == /datum/reagent/consumable/space_cola || second.type == /datum/reagent/nitrogen)
			first = contents_list[2]
			second = contents_list[1]
		if(first.type == /datum/reagent/consumable/space_cola)
			if(second.type == /datum/reagent/consumable/orangejuice && abs(first.volume - second.volume) <= CHEMICAL_QUANTISATION_LEVEL)
				return "hf_starkist"
			if(second.type == /datum/reagent/toxin/lipolytic && abs(first.volume - 2 * second.volume) <= 2 * CHEMICAL_QUANTISATION_LEVEL)
				return "hf_lipo"
		else if(first.type == /datum/reagent/nitrogen && second.type == /datum/reagent/oxygen && abs(first.volume - 4 * second.volume) <= 4 * CHEMICAL_QUANTISATION_LEVEL)
			return "hf_air"
