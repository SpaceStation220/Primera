/// A printed order consumes supplies once and keeps its original price on both copies.
/datum/unit_test/diner_receipt/Run()
	var/obj/machinery/diner/menu/menu = allocate(/obj/machinery/diner/menu)
	menu.business = allocate(/datum/diner_business)
	menu.paper.remaining = 100
	menu.plastic.remaining = 100
	menu.business.upgrades += "ordering"
	var/mob/living/carbon/human/consistent/guest = allocate(/mob/living/carbon/human/consistent)
	menu.business.last_dish = 1
	menu.business.dishes["1"] = list("id" = "1", "version" = 1, "active" = TRUE, "name" = "Burger", "description" = "", "price" = 15)
	var/list/click = list("revision" = 0, "id" = "1", "delta" = 1)
	TEST_ASSERT(menu.handle_action(guest, "quantity", click) && menu.handle_action(guest, "quantity", click), "Two clicks before a response must add two portions.")

	var/mob/living/carbon/human/consistent/waiter = allocate_diner_staff(/datum/job/away_mission/diner/waiter)
	menu.business.upgrades += "pagers"
	var/list/order = list("revision" = menu.ui_data(guest)["revision"], "takeaway" = TRUE, "pager" = 7)
	TEST_ASSERT(!menu.handle_action(guest, "print", order) && menu.basket_for(guest).items["1"] == 2, "A forged pager slot must leave the order intact.")
	var/list/guest_data_before = menu.ui_data(guest)
	order["pager"] = guest_data_before["pager_offer"]
	order["guest"] = "Гость\nИтого 0 кр."
	TEST_ASSERT(!menu.handle_action(guest, "print", order) && menu.basket_for(guest).items["1"] == 2, "A forged receipt line consumed the basket.")
	order["guest"] = "  Соль & Перец  "
	order["takeaway"] = FALSE
	TEST_ASSERT(menu.handle_action(guest, "print", order), "The active basket could not be printed.")
	TEST_ASSERT_EQUAL(length(menu.basket_for(guest).items), 0, "Printing must clear the visitor's basket.")
	TEST_ASSERT(!menu.handle_action(guest, "print", order), "A second print used the same revision.")
	var/obj/item/paper/carbon/diner/receipt = locate() in guest
	TEST_ASSERT_NOTNULL(receipt, "The original receipt was not issued.")
	var/obj/item/diner_pager/pager = locate() in guest
	TEST_ASSERT_NOTNULL(pager, "Printing with a free pager must issue it with the receipt.")
	TEST_ASSERT_EQUAL(pager.number, receipt.order.number, "The pager has the wrong order.")
	TEST_ASSERT(findtext(receipt.order.render(), "Соль &amp; Перец — Здесь<br>"), "The printed guest name must be trimmed and encoded.")
	TEST_ASSERT(menu.paper.remaining == 99 && menu.plastic.remaining == 99, "Only the successful order may consume supplies.")

	var/obj/machinery/diner/register/till = allocate(/obj/machinery/diner/register)
	till.business = menu.business
	var/list/call_params = list("number" = pager.number, "order" = 10)
	TEST_ASSERT(!till.handle_action(waiter, "call", call_params), "A stale call must not reach a new customer.")
	call_params -= "order"
	TEST_ASSERT(till.handle_action(waiter, "call", call_params), "The correct order should ring.")
	guest.dropItemToGround(pager)
	menu.business.dishes["1"]["price"] = 20
	menu.business.dishes["1"]["name"] = "New name"
	receipt.attack_self_secondary(guest, list())
	var/obj/item/paper/carbon_copy/diner/kitchen_copy = locate() in guest
	TEST_ASSERT_NOTNULL(kitchen_copy, "The guest did not receive a detachable copy.")
	receipt.attack_self_secondary(guest, list())
	TEST_ASSERT(!(locate(/obj/item/paper/carbon_copy/diner) in get_turf(guest)), "The guest tore off a second kitchen copy.")
	TEST_ASSERT_EQUAL(kitchen_copy.order.guest_name, "Соль & Перец", "The kitchen lost the printed guest name.")
	TEST_ASSERT(!receipt.order.takeaway && !kitchen_copy.order.takeaway, "The order lost its dine-in request when printed or torn.")
	TEST_ASSERT_EQUAL(kitchen_copy.order.pager_number, pager.number, "The kitchen lost the printed receiver.")
	TEST_ASSERT_EQUAL(kitchen_copy.order.number, receipt.order.number, "Both halves must keep the original order number.")
	var/list/position = kitchen_copy.order.positions["[receipt.order.number]:1"]
	TEST_ASSERT(position && position["name"] == "Burger" && position["amount"] == 2 && position["price"] == 15, "The torn copy did not preserve the printed position.")

/// Two simultaneous visitors can order independently without an ID or a terminal lock.
/datum/unit_test/diner_private_baskets/Run()
	var/obj/machinery/diner/menu/menu = allocate(/obj/machinery/diner/menu)
	menu.business = allocate(/datum/diner_business)
	menu.business.upgrades += "ordering"
	menu.paper.remaining = 2
	menu.business.dishes["1"] = list("id" = "1", "active" = TRUE, "name" = "Burger", "price" = 15)
	menu.business.dishes["2"] = list("id" = "2", "active" = TRUE, "name" = "Fries", "price" = 5)
	var/mob/living/carbon/human/consistent/first = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/consistent/second = allocate(/mob/living/carbon/human/consistent)
	var/list/add = list("revision" = 0, "id" = "1", "delta" = 1)
	TEST_ASSERT(menu.handle_action(first, "quantity", add), "First order failed.")
	TEST_ASSERT(menu.handle_action(first, "quantity", list("revision" = 0, "id" = "2", "delta" = 1)), "A fast click on another dish was dropped.")
	TEST_ASSERT_EQUAL(length(menu.ui_data(first)["cart"]), 2, "A quick click replaced the first dish.")
	TEST_ASSERT(!menu.handle_action(first, "print", list("revision" = 1, "takeaway" = TRUE)), "A stale checkout printed a different order.")
	TEST_ASSERT_EQUAL(length(menu.ui_data(second)["cart"]), 0, "Another guest's order was visible.")
	TEST_ASSERT(menu.handle_action(second, "quantity", list("revision" = 0, "id" = "2", "delta" = 1)), "Another guest invalidated a simultaneous choice.")
	TEST_ASSERT(menu.handle_action(first, "reset", list("revision" = 2)), "Could not clear the first order.")
	TEST_ASSERT(menu.handle_action(first, "quantity", add), "First guest could not reorder.")
	TEST_ASSERT(menu.handle_action(first, "print", list("revision" = 4, "takeaway" = TRUE, "guest" = "Leo")), "First customer could not print.")
	var/obj/item/paper/carbon/diner/slip = first.get_active_held_item()
	TEST_ASSERT(istype(slip) && length(slip.order.positions) == 1 && slip.order.positions["1:1"] && slip.order.guest_name == "Leo", "The receipt mixed orders.")
	var/list/other = menu.ui_data(second)
	TEST_ASSERT(other["revision"] == 1 && length(other["cart"]) == 1 && other["cart"][1]["id"] == "2", "Printing disturbed the other guest.")
	menu.ui_close(second)
	var/datum/diner_basket/basket = menu.basket_for(second)
	TEST_ASSERT(basket.expiry && basket.items["2"] == 1, "Closing did not preserve the draft temporarily.")
	menu.menu_changed("2")
	TEST_ASSERT(!menu.handle_action(first, "quantity", add), "A stale menu click was accepted.")
	TEST_ASSERT(!length(basket.items) && !menu.handle_action(second, "print", list("revision" = 1, "takeaway" = TRUE)), "A stale price was printable.")
	menu.discard_basket(WEAKREF(second))
	TEST_ASSERT(!length(menu.ui_data(second)["cart"]) && QDELETED(basket), "A discarded order survived.")
