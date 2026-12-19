/// Check the threshold for tall burger previews without losing layers or exposing drafts.
/datum/unit_test/diner_tall_burger/Run()
	var/obj/machinery/diner/menu/menu = allocate(/obj/machinery/diner/menu)
	menu.business = allocate(/datum/diner_business)
	var/mob/living/carbon/human/consistent/chef = allocate_diner_staff(/datum/job/away_mission/diner/chef)
	var/obj/item/food/bun/bun = allocate(/obj/item/food/bun)
	var/datum/component/ingredients_holder/holder = bun.GetComponent(/datum/component/ingredients_holder)
	var/list/layers = list(/obj/item/food/patty/plain, /obj/item/food/cheese/wedge, /obj/item/food/grown/tomato, /obj/item/food/grown/cabbage)
	var/first_tower
	for(var/index in 1 to holder.max_ingredients)
		var/obj/item/food/ingredient = allocate(layers[1 + (index - 1) % length(layers)])
		TEST_ASSERT(chef.put_in_active_hand(ingredient), "Cannot pick up filling [index].")
		ingredient.melee_attack_chain(chef, holder.parent, list())
		if(!(index in list(5, 6, 12, holder.max_ingredients)))
			continue
		var/obj/item/food/burger/empty/burger = holder.parent
		TEST_ASSERT(chef.put_in_active_hand(burger), "Cannot hold the burger.")
		TEST_ASSERT_EQUAL(menu.item_interaction(chef, burger), ITEM_INTERACT_SUCCESS, "Cannot scan [index] fillings.")
		var/list/dish = menu.business.dishes["[menu.business.last_dish]"]
		chef.dropItemToGround(burger)
		TEST_ASSERT_EQUAL(length(burger.contents), index, "Scanning changed the actual fillings.")
		if(index == 5)
			TEST_ASSERT_NULL(dish["tower"], "A short burger requested a close-up.")
			continue
		TEST_ASSERT(length(dish["tower"]) && dish["tower"] != first_tower, "The close-up did not capture new layers.")
		first_tower ||= dish["tower"]
		TEST_ASSERT_EQUAL(icon2base64(diner_serving_icon(burger)), dish["image"], "The packer and menu show different layers.")
	TEST_ASSERT_EQUAL(menu.business.dishes["2"]["tower"], first_tower, "A later scan modified an earlier photo.")
	TEST_ASSERT(!length(menu.business.menu_rows()), "A private burger draft leaked to the public menu.")

/// Only staff can publish a current draft. Removing a dish must stop its rotation.
/datum/unit_test/diner_showcase/Run()
	var/obj/machinery/diner/menu/menu = allocate(/obj/machinery/diner/menu)
	menu.business = allocate(/datum/diner_business)
	var/mob/living/carbon/human/consistent/staff = allocate_diner_staff(/datum/job/away_mission/diner/chef)
	var/mob/living/carbon/human/consistent/guest = allocate(/mob/living/carbon/human/consistent)
	var/list/request = list("enabled" = TRUE, "version" = 1)
	var/list/edit = list("version" = 1, "active" = TRUE, "price" = 15, "category" = "", "description" = "", "effect" = null)
	var/obj/item/reagent_containers/cup/glass/drinkingglass/drink = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass)
	drink.reagents.add_reagent(/datum/reagent/consumable/ethanol/whiskey_cola, 25)
	for(var/obj/item/sample in list(drink, allocate(/obj/item/food/burger/plain)))
		staff.put_in_active_hand(sample)
		TEST_ASSERT_EQUAL(menu.item_interaction(staff, sample), ITEM_INTERACT_SUCCESS, "Scanning failed.")
		var/id = "[menu.business.last_dish]"
		request["id"] = id
		request["version"] = 1
		TEST_ASSERT(!menu.handle_action(staff, "showcase", request), "An unpublished sample appeared on the counter.")
		edit["name"] = sample.name
		edit["id"] = id
		TEST_ASSERT(menu.handle_action(staff, "save_dish", edit), "The item was not published.")
		TEST_ASSERT(!menu.handle_action(staff, "showcase", request), "A stale draft could be advertised.")
		request["version"] = 2
		TEST_ASSERT(!menu.handle_action(guest, "showcase", request), "A guest edited the display.")
		TEST_ASSERT(menu.handle_action(staff, "showcase", request), "The item could not be advertised.")
		staff.dropItemToGround(sample)
		qdel(sample)
	TEST_ASSERT(menu.showcase_timer && menu.displayed_id == "1", "Two advertised items did not start a rotation.")
	var/list/public_data = menu.ui_static_data(guest)
	TEST_ASSERT(!("sample_icon" in public_data["dishes"][1]), "A server image escaped into the UI payload.")
	TEST_ASSERT(menu.handle_action(staff, "delete", request), "The advertised dish could not be deleted.")
	TEST_ASSERT(menu.displayed_id == "1" && !menu.showcase_timer && length(menu.showcase) == 1, "A single dish must not keep the timer running.")
