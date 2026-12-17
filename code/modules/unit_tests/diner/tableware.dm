/// A custom salad and a table recipe both consume a bowl but take separate component paths.
/datum/unit_test/diner_salads/Run()
	var/mob/living/carbon/human/consistent/chef = allocate(/mob/living/carbon/human/consistent)
	var/turf/counter = get_turf(chef)
	var/obj/item/reagent_containers/cup/bowl/diner/bowl = allocate(/obj/item/reagent_containers/cup/bowl/diner)
	var/obj/item/food/grown/apple/apple = allocate(/obj/item/food/grown/apple)
	TEST_ASSERT(chef.put_in_active_hand(apple), "Could not hold the apple.")
	apple.melee_attack_chain(chef, bowl, list())
	var/obj/item/food/salad/empty/custom = locate() in counter
	TEST_ASSERT_NOTNULL(custom, "The first ingredient failed to turn the bowl into a salad.")
	TEST_ASSERT_EQUAL(custom.icon, 'modular_bandastation/overmap/icons/diner_bowls.dmi', "Custom salad lost the diner bowl.")
	var/obj/item/food/grown/carrotlike/carrot/carrot = allocate(/obj/item/food/grown/carrotlike/carrot)
	TEST_ASSERT(chef.put_in_active_hand(carrot), "Could not hold the carrot.")
	carrot.melee_attack_chain(chef, custom, list())
	SEND_SIGNAL(custom, COMSIG_FOOD_CONSUMED, chef, chef)
	qdel(custom)
	var/obj/item/reagent_containers/cup/bowl/diner/returned = locate() in counter
	TEST_ASSERT_NOTNULL(returned, "Eating a custom salad did not return the branded bowl.")
	qdel(returned)
	var/datum/crafting_recipe/food/greek_salad/recipe = allocate(/datum/crafting_recipe/food/greek_salad)
	var/obj/item/food/salad/greek_salad/greek = allocate(/obj/item/food/salad/greek_salad)
	var/obj/item/reagent_containers/cup/bowl/diner/used = allocate(/obj/item/reagent_containers/cup/bowl/diner)
	greek.on_craft_completion(list(used), recipe, chef)
	// Personal crafting deletes consumed ingredients after the recipe callback.
	qdel(used)
	TEST_ASSERT_EQUAL(greek.declent_ru(GENITIVE), "миски греческого салата", "A table recipe did not retain the diner serving.")
	SEND_SIGNAL(greek, COMSIG_FOOD_CONSUMED, chef, chef)
	var/returned_count = 0
	for(var/obj/item/reagent_containers/cup/bowl/empty in counter)
		TEST_ASSERT(istype(empty, /obj/item/reagent_containers/cup/bowl/diner), "The original bowl spawned alongside the diner bowl.")
		returned_count++
	TEST_ASSERT_EQUAL(returned_count, 1, "The recipe did not return exactly one bowl.")

/// A custom soda follows the actual holder, while a scanned serving keeps its original animation.
/datum/unit_test/diner_mix/Run()
	var/mob/living/carbon/human/consistent/guest = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/reagent_containers/cup/glass/drinkingglass/diner/glass = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass/diner)
	TEST_ASSERT(guest.put_in_active_hand(glass), "Could not hold the glass.")
	glass.reagents.add_reagent(/datum/reagent/consumable/space_cola, 10)
	glass.reagents.add_reagent(/datum/reagent/consumable/limejuice, 10)
	var/list/layers = list()
	for(var/mutable_appearance/part as anything in glass.overlays)
		if(part.icon == glass.icon)
			layers += part.icon_state
	TEST_ASSERT(("fill_5" in layers) && ("gas_7_5" in layers) && ("edge_25_5" in layers), "Missing liquid, carbonation or lime.")
	var/list/dish = list()
	var/icon/sample = diner_serving_icon(glass, dish)
	var/list/animation = dish["animation"]
	TEST_ASSERT_EQUAL(length(animation?["delays"]), 24, "The menu lost the layered drink's timeline.")
	TEST_ASSERT_EQUAL(animation["image"], icon2base64(sample), "The menu and showcase received different frames.")
	var/moving = FALSE
	var/first = icon2base64(icon(sample, "", SOUTH, 1))
	for(var/index in 2 to 24)
		if(first != icon2base64(icon(sample, "", SOUTH, index)))
			moving = TRUE
			break
	TEST_ASSERT(moving, "The sample repeats a single frame.")
	glass.try_drink(guest, guest)
	TEST_ASSERT_EQUAL(glass.reagents.total_volume, 15, "A sip did not lower the level.")
	layers.Cut()
	for(var/mutable_appearance/part as anything in glass.overlays)
		if(part.icon == glass.icon)
			layers += part.icon_state
	TEST_ASSERT(("fill_4" in layers) && ("edge_25_4" in layers) && !("edge_25_5" in layers), "The garnish stayed at the old level.")
	TEST_ASSERT_EQUAL(icon2base64(sample), animation["image"], "A sip changed the previously scanned drink.")
	glass.reagents.clear_reagents()
	TEST_ASSERT_EQUAL(glass.icon_state, "hf_empty", "The mix left its base after emptying.")
	for(var/mutable_appearance/part as anything in glass.overlays)
		TEST_ASSERT(part.icon != 'modular_bandastation/overmap/icons/diner_mixes.dmi', "Empty glass retained a mix layer.")
	glass.reagents.add_reagent(/datum/reagent/consumable/limejuice, 5)
	glass.reagents.add_reagent(/datum/reagent/consumable/lemonjuice, 5)
	glass.reagents.add_reagent(/datum/reagent/consumable/orangejuice, 5)
	TEST_ASSERT_EQUAL(glass.icon_state, "hf_triple_citrus", "The completed recipe lost its own art.")
