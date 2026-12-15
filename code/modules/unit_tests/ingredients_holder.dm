/// Moving the first patty out of the bun must not subtract its meat before the burger owns it.
/datum/unit_test/ingredients_holder_materials/Run()
	var/mob/living/carbon/human/consistent/chef = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/food/bun/bun = allocate(/obj/item/food/bun)
	var/datum/component/ingredients_holder/holder = bun.GetComponent(/datum/component/ingredients_holder)
	var/obj/item/food/patty/plain/first = allocate(/obj/item/food/patty/plain)
	var/obj/item/food/patty/plain/second = allocate(/obj/item/food/patty/plain)
	var/datum/material/meat = SSmaterials.get_material(/datum/material/meat)
	var/portion = first.custom_materials[meat]
	TEST_ASSERT(portion > 0, "The test needs a patty containing meat.")
	TEST_ASSERT(chef.put_in_active_hand(first), "Could not hold the first patty.")
	first.melee_attack_chain(chef, bun, list())
	var/obj/item/food/burger/empty/burger = holder.parent
	TEST_ASSERT(istype(burger) && first.loc == burger, "The first patty did not move into a custom burger.")
	TEST_ASSERT_EQUAL(burger.custom_materials?[meat], portion, "The first patty should contribute meat exactly once.")

	TEST_ASSERT(chef.put_in_active_hand(second), "Could not hold the second patty.")
	second.melee_attack_chain(chef, burger, list())
	TEST_ASSERT_EQUAL(burger.custom_materials?[meat], 2 * portion, "The second patty did not add its meat.")
	first.forceMove(get_turf(chef))
	TEST_ASSERT_EQUAL(burger.custom_materials?[meat], portion, "Removing one patty should leave the other's meat.")
	qdel(second)
	TEST_ASSERT_NULL(burger.custom_materials?[meat], "The last patty left a zero meat entry.")
	TEST_ASSERT_EQUAL(first.custom_materials[meat], portion, "Changing the burger modified the patty's materials.")
