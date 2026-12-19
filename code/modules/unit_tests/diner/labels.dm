/// Only valid links are applied after every selected item fits in the bag.
/datum/unit_test/diner_packer_labels/Run()
	var/obj/machinery/diner/packer/packer = allocate(/obj/machinery/diner/packer)
	packer.business = allocate(/datum/diner_business)
	packer.paper.remaining = 100
	packer.plastic.remaining = 100
	packer.business.upgrades += list("packer", "packing_select")
	var/mob/living/carbon/human/consistent/chef = allocate_diner_staff(/datum/job/away_mission/diner/chef)
	ADD_TRAIT(chef, TRAIT_PRESERVE_UI_WITHOUT_CLIENT, TRAIT_SOURCE_UNIT_TESTS)
	var/datum/tgui/ui = allocate(/datum/tgui, chef, packer, "Diner")
	ui.process_status()

	var/obj/item/food/burger/tofu/burger = allocate(/obj/item/food/burger/tofu)
	var/obj/item/food/burger/tofu/other_burger = allocate(/obj/item/food/burger/tofu)
	var/obj/item/pen/pen = allocate(/obj/item/pen)
	var/obj/item/paper/carbon_copy/diner/receipt = allocate(/obj/item/paper/carbon_copy/diner)
	var/obj/item/paper/carbon_copy/diner/other_receipt = allocate(/obj/item/paper/carbon_copy/diner)
	var/original_pen_name = pen.name
	receipt.order.number = 11
	receipt.order.add_position("1", "Первый заказ", 25, 1)
	other_receipt.order.number = 12
	other_receipt.order.takeaway = FALSE
	other_receipt.order.add_position("1", "Второй заказ", 10, 1)
	for(var/obj/item/item as anything in list(burger, other_burger, pen, receipt, other_receipt))
		TEST_ASSERT(chef.put_in_active_hand(item), "The cook could not hold [item].")
		TEST_ASSERT_EQUAL(packer.item_interaction(chef, item), ITEM_INTERACT_SUCCESS, "The packer rejected [item].")

	var/burger_id = packer.loaded[burger]
	var/other_burger_id = packer.loaded[other_burger]
	var/pen_id = packer.loaded[pen]
	var/list/link = list("item" = burger_id, "position" = "11:1", "name" = "Forged")
	var/list/order = list("revision" = packer.revision, "items" = list(burger_id, other_burger_id, pen_id), "links" = list(link))
	TEST_ASSERT(!packer.ui_act("pack", order, ui, ui.state), "A label without a receipt was accepted.")
	order["receipt"] = packer.loaded[receipt]
	link["position"] = "12:1"
	TEST_ASSERT(!packer.ui_act("pack", order, ui, ui.state), "A position from another receipt was accepted.")
	link["position"] = "11:1"
	order["links"] = list(link, link)
	TEST_ASSERT(!packer.ui_act("pack", order, ui, ui.state), "A duplicate item link was accepted.")
	order["links"] = list(link, list("item" = other_burger_id, "position" = "11:1"))
	TEST_ASSERT(!packer.ui_act("pack", order, ui, ui.state), "Two dishes were linked to one portion.")
	order["links"] = list(list("item" = pen_id, "position" = "11:1"))
	TEST_ASSERT(!packer.ui_act("pack", order, ui, ui.state), "A pen was accepted as a menu dish.")
	TEST_ASSERT(packer.revision == order["revision"] && burger.loc == packer && !burger.GetComponent(/datum/component/diner_dish_label), "Invalid requests must not move or rename anything.")

	order["items"] = list(burger_id, pen_id)
	order["links"] = list(link)
	pen.anchored = TRUE
	TEST_ASSERT(!packer.ui_act("pack", order, ui, ui.state), "An order with an item that cannot be stored must fail.")
	pen.anchored = FALSE
	TEST_ASSERT(burger.loc == packer && receipt.loc == packer && !burger.GetComponent(/datum/component/diner_dish_label), "Failed storage left behind a name or took the receipt.")

	order["revision"] = packer.revision
	order["items"] = list(packer.loaded[burger], pen_id)
	link["item"] = packer.loaded[burger]
	TEST_ASSERT(packer.ui_act("pack", order, ui, ui.state), "A valid label with an unlabelled extra could not be packed.")
	var/obj/item/storage/box/papersack/diner/bag = locate() in chef
	var/datum/component/diner_receipt_clip/clip = bag?.GetComponent(/datum/component/diner_receipt_clip)
	TEST_ASSERT(clip?.receipt == receipt && burger.loc == bag && pen.loc == bag, "The order was not delivered intact.")
	TEST_ASSERT_EQUAL(burger.name, "Первый заказ", "The item must take the printed name, regardless of the supplied text.")
	TEST_ASSERT_EQUAL(pen.name, original_pen_name, "An unlinked item must not be renamed.")
	TEST_ASSERT(!packer.ui_act("pack", order, ui, ui.state), "Replaying an order dispensed another bag.")

/// A menu photo and a manual label must never replace a physical serving with a stock recipe.
/datum/unit_test/diner_custom_servings/Run()
	var/mob/living/carbon/human/consistent/chef = allocate_diner_staff(/datum/job/away_mission/diner/chef)
	ADD_TRAIT(chef, TRAIT_PRESERVE_UI_WITHOUT_CLIENT, TRAIT_SOURCE_UNIT_TESTS)
	var/obj/machinery/diner/menu/menu = allocate(/obj/machinery/diner/menu)
	var/obj/machinery/diner/packer/packer = allocate(/obj/machinery/diner/packer)
	menu.business = allocate(/datum/diner_business)
	packer.business = menu.business
	packer.paper.remaining = 100
	packer.plastic.remaining = 100
	packer.business.upgrades += list("packer", "packing_select")
	var/datum/tgui/ui = allocate(/datum/tgui, chef, packer, "Diner")
	ui.process_status()

	var/obj/item/reagent_containers/cup/bowl/poured = allocate(/obj/item/reagent_containers/cup/bowl)
	poured.reagents.add_reagent(/datum/reagent/consumable/orangejuice, 5)
	var/obj/item/reagent_containers/cup/glass/sillycup/diner/cup = allocate(/obj/item/reagent_containers/cup/glass/sillycup/diner)
	cup.reagents.add_reagent(/datum/reagent/consumable/space_cola, 5)
	var/obj/item/reagent_containers/cup/glass/drinkingglass/diner/glass = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass/diner)
	glass.reagents.add_reagent(/datum/reagent/consumable/space_cola, 10)
	glass.reagents.add_reagent(/datum/reagent/consumable/orangejuice, 5)
	var/list/servings = list(poured, cup, glass)
	var/obj/item/reagent_containers/cup/bowl/diner/base = allocate(/obj/item/reagent_containers/cup/bowl/diner)
	var/datum/component/ingredients_holder/holder = base.GetComponent(/datum/component/ingredients_holder)
	holder.add_ingredient(allocate(/obj/item/food/grown/apple))
	holder.add_ingredient(allocate(/obj/item/food/grown/carrotlike/carrot))
	servings += holder.parent

	for(var/obj/item/dish as anything in servings)
		TEST_ASSERT(chef.put_in_active_hand(dish), "Could not hold [dish.type].")
		TEST_ASSERT_EQUAL(menu.item_interaction(chef, dish), ITEM_INTERACT_SUCCESS, "Could not scan [dish.type].")
		var/list/draft = menu.business.dishes["[menu.business.last_dish]"]
		TEST_ASSERT(length(draft["image"]) && chef.is_holding(dish), "Missing serving or photo for [dish.type].")
		if(dish == glass)
			var/list/animation = draft["animation"]
			TEST_ASSERT(length(animation?["delays"]) > 1, "The menu lost the frame delays of [glass.icon_state].")
			TEST_ASSERT(animation["image"] && animation["image"] != draft["image"], "The menu froze the drink on its first frame.")
			var/list/slide = menu.business.dish_screen(draft["sample_icon"], "neon", length(animation["delays"]))
			var/icon/picture = slide["picture"]
			TEST_ASSERT(picture && icon2base64(picture) != icon2base64(icon(picture, "", SOUTH, 1)), "Neon flattened the animated drink.")
		TEST_ASSERT_EQUAL(packer.item_interaction(chef, dish), ITEM_INTERACT_SUCCESS, "Could not load [dish.type].")
		var/list/row = packer.ui_data(chef)["items"][1]
		TEST_ASSERT(row["labelable"], "Manual assignment unavailable for [dish.type].")
		if(dish == cup || dish == poured || length(dish.contents))
			TEST_ASSERT_EQUAL(row["image"], draft["image"], "The packer lost the filling of [dish.type].")
			var/list/cached = packer.serving_previews[dish]
			packer.ui_data(chef)
			TEST_ASSERT(cached && cached == packer.serving_previews[dish], "Unchanged preview was regenerated.")
		if(dish == poured || dish == cup)
			var/added_reagent = dish == poured ? /datum/reagent/consumable/space_cola : /datum/reagent/consumable/orangejuice
			dish.reagents.add_reagent(added_reagent, 5)
			TEST_ASSERT(packer.ui_data(chef)["items"][1]["image"] != row["image"], "The liquid preview of [dish.type] did not change after mixing.")
		var/contents_before = dish.reagents.get_reagent_log_string()
		var/list/ingredients = dish.contents.Copy()
		for(var/takeaway in list(TRUE, FALSE))
			var/obj/item/paper/carbon_copy/diner/receipt = allocate(/obj/item/paper/carbon_copy/diner)
			receipt.order.number = 1
			receipt.order.add_position("1", "От шефа", 25, 1)
			TEST_ASSERT(chef.put_in_active_hand(receipt), "Could not hold the kitchen slip.")
			TEST_ASSERT_EQUAL(packer.item_interaction(chef, receipt), ITEM_INTERACT_SUCCESS, "Could not load the slip.")
			var/list/order = list(
				"revision" = packer.revision,
				"items" = list(packer.loaded[dish]),
				"receipt" = packer.loaded[receipt],
				"links" = list(list("item" = packer.loaded[dish], "position" = "1:1")),
				"takeaway" = takeaway,
			)
			TEST_ASSERT(packer.ui_act("pack", order, ui, ui.state), "Cannot serve [dish.type], takeaway=[takeaway].")
			var/obj/item/carrier = dish.loc
			TEST_ASSERT(chef.is_holding(carrier) && !length(packer.serving_previews), "Serving or preview left in the machine.")
			TEST_ASSERT(carrier.atom_storage.attempt_remove(dish, get_turf(chef)), "Cannot unpack [dish.type].")
			TEST_ASSERT_EQUAL(dish.declent_ru(NOMINATIVE), "От шефа", "Manual title lost on [dish.type].")
			TEST_ASSERT_EQUAL(dish.reagents.get_reagent_log_string(), contents_before, "Contents changed on [dish.type].")
			TEST_ASSERT(dish.contents ~= ingredients, "Ingredients changed on [dish.type].")
			chef.dropItemToGround(carrier)
			if(takeaway)
				TEST_ASSERT(chef.put_in_active_hand(dish), "Could not pick up [dish.type].")
				TEST_ASSERT_EQUAL(packer.item_interaction(chef, dish), ITEM_INTERACT_SUCCESS, "Cannot reload [dish.type].")
