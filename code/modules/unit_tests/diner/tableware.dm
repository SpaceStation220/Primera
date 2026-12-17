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
