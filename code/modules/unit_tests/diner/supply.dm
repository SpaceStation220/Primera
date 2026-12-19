/// Relative edits accumulate while stale absolute edits and oversized purchases leave the cart intact.
/datum/unit_test/diner_supply_cart/Run()
	var/datum/diner_business/business = allocate(/datum/diner_business)
	var/obj/machinery/diner/supply/supplier = allocate(/obj/machinery/diner/supply)
	supplier.business = business
	var/mob/living/carbon/human/consistent/staff = allocate_diner_staff(/datum/job/away_mission/diner/chef)
	ADD_TRAIT(staff, TRAIT_PRESERVE_UI_WITHOUT_CLIENT, TRAIT_SOURCE_UNIT_TESTS)
	var/datum/tgui/shop = allocate(/datum/tgui, staff, supplier, "Diner")
	shop.process_status()
	TEST_ASSERT_EQUAL(shop.status, UI_INTERACTIVE, "Issued kitchen staff ID could not open the supplier.")

	var/potato = "[/obj/item/food/grown/potato]"
	var/list/edit = list("target" = potato, "amt" = 10)
	TEST_ASSERT(!supplier.ui_act("cart_set", edit, shop, shop.state), "An absolute edit without a revision was accepted.")
	edit["revision"] = supplier.cart_revision
	var/list/click = list("target" = potato)
	TEST_ASSERT(supplier.ui_act("add_one", click, shop, shop.state), "The first relative click did not apply.")
	TEST_ASSERT(supplier.ui_act("add_one", click, shop, shop.state), "A quick repeat of a relative click was dropped.")
	TEST_ASSERT(!supplier.ui_act("cart_set", edit, shop, shop.state), "A stale absolute edit was accepted after two relative clicks.")
	TEST_ASSERT_EQUAL(supplier.cart[potato], 2, "The stale edit overwrote the two relative changes.")
	TEST_ASSERT(supplier.ui_act("remove_one", click, shop, shop.state), "The first relative decrement failed.")
	TEST_ASSERT(supplier.ui_act("remove_one", click, shop, shop.state), "A quick repeat of a decrement was dropped.")
	TEST_ASSERT_NULL(supplier.cart[potato], "Two decrements did not clear the line.")

	var/list/stock = list(
		potato,
		"[/obj/item/reagent_containers/condiment/enzyme]",
		"[/obj/item/reagent_containers/condiment/saltshaker]",
		"[/obj/item/reagent_containers/condiment/peppermill]",
	)
	for(var/id in stock)
		var/list/order = list("target" = id, "amt" = 10, "revision" = supplier.cart_revision)
		TEST_ASSERT(supplier.ui_act("cart_set", order, shop, shop.state), "Adding [id] within the batch limit failed.")
	var/extra = "[/obj/item/food/meat/slab]"
	var/revision = supplier.cart_revision
	TEST_ASSERT(!supplier.ui_act("add_one", list("target" = extra), shop, shop.state), "The cart accepted a 41st item.")
	TEST_ASSERT_EQUAL(supplier.cart_revision, revision, "The rejected edit changed the cart revision.")
	TEST_ASSERT_NULL(supplier.cart[extra], "The rejected edit changed the cart.")

	TEST_ASSERT(business.account.adjust_money(60), "Could not fund the full batch.")
	var/balance = business.account.account_balance
	var/list/quote = list("revision" = revision)
	supplier.cart[extra] = 1
	TEST_ASSERT(!supplier.ui_act("purchase", quote, shop, shop.state), "Checkout accepted an oversized cart.")
	TEST_ASSERT_EQUAL(business.account.account_balance, balance, "The oversized checkout debited the branch.")
	supplier.cart -= extra

	supplier.product_paths[potato] = null
	TEST_ASSERT(!supplier.ui_act("purchase", quote, shop, shop.state), "Checkout accepted a line without a delivery path.")
	TEST_ASSERT_EQUAL(business.account.account_balance, balance, "Checkout charged for a line without a delivery path.")
	TEST_ASSERT_EQUAL(supplier.cart_revision, revision, "The failed checkout invalidated the quote.")
	TEST_ASSERT_NULL(supplier.last_batch_cost, "The failed checkout registered a paid receipt.")
	supplier.product_paths[potato] = /obj/item/food/grown/potato

	TEST_ASSERT(business.account.adjust_money(199 - balance), "Could not lower the test balance below the quote.")
	TEST_ASSERT(!supplier.ui_act("purchase", quote, shop, shop.state), "The supplier accepted a payment without enough funds.")
	TEST_ASSERT_EQUAL(business.account.account_balance, 199, "The refused payment changed the balance.")
	TEST_ASSERT_EQUAL(supplier.cart_revision, revision, "The refused payment invalidated the quote.")
	TEST_ASSERT(business.account.adjust_money(balance - 199), "Could not restore the test balance.")
	TEST_ASSERT(supplier.ui_act("purchase", quote, shop, shop.state), "A valid 40-item order could not be delivered.")
	TEST_ASSERT_EQUAL(business.account.account_balance, balance - 200, "The 40-item order was not charged at catalog prices.")
	TEST_ASSERT(!supplier.ui_act("purchase", quote, shop, shop.state), "Reusing the paid quote placed a second order.")
	TEST_ASSERT_EQUAL(business.account.account_balance, balance - 200, "The reused quote debited the account again.")
	var/obj/item/food/grown/potato/delivered = locate() in get_turf(supplier)
	TEST_ASSERT(delivered && !length(supplier.cart), "Payment failed to deliver the order or clear the cart.")

/// Simulate attendance without changing the round's real job assignments.
/datum/diner_business/unit_test_shift
	var/present_job

/datum/diner_business/unit_test_shift/on_duty(job_type)
	return present_job == job_type

/// Every diner job can run a solo shift. A returning senior revokes temporary privileges.
/datum/unit_test/diner_shift_cover/Run()
	var/datum/diner_business/unit_test_shift/shift = allocate(/datum/diner_business/unit_test_shift)
	var/obj/machinery/diner/supply/supplier = allocate(/obj/machinery/diner/supply)
	var/obj/machinery/diner/register/till = allocate(/obj/machinery/diner/register)
	supplier.business = shift
	till.business = shift
	var/datum/roundstart_away_mission/diner/mission = allocate(/datum/roundstart_away_mission/diner)
	for(var/job_type in mission.crew_jobs)
		var/mob/living/carbon/human/consistent/worker = allocate_diner_staff(job_type)
		ADD_TRAIT(worker, TRAIT_PRESERVE_UI_WITHOUT_CLIENT, TRAIT_SOURCE_UNIT_TESTS)
		var/obj/item/card/id/card = worker.get_idcard(FALSE)
		shift.present_job = null
		TEST_ASSERT(card && till.can_view(worker) && till.can_service(worker), "[job_type] cannot run the till alone.")
		TEST_ASSERT(supplier.can_view(worker) && supplier.management_card(worker) == card, "[job_type] cannot run supply alone.")
		TEST_ASSERT(supplier.log_in_operator(worker, card) && supplier.signed_in(worker), "[job_type] could not sign in.")
		shift.present_job = /datum/job/away_mission/diner/manager
		TEST_ASSERT_EQUAL(!!supplier.signed_in(worker), job_type == shift.present_job, "Wrong login after the manager returned for [job_type].")
		var/can_cover_chef = job_type == /datum/job/away_mission/diner/manager || job_type == /datum/job/away_mission/diner/chef
		var/service_role = can_cover_chef || job_type == /datum/job/away_mission/diner/waiter
		TEST_ASSERT(supplier.can_view(worker), "[job_type] cannot buy available products.")
		TEST_ASSERT_EQUAL(supplier.ui_data(worker)["can_unlock"], service_role, "Wrong unlock control for [job_type].")
		var/list/permit = list("id" = "[/obj/item/food/meat/slab/rawcrab]", "price" = shift.unlock_price())
		var/balance = shift.account.account_balance
		TEST_ASSERT_EQUAL(!!supplier.handle_action(worker, "unlock", permit), service_role, "Wrong product permissions for [job_type].")
		TEST_ASSERT_EQUAL(shift.account.account_balance, balance - (service_role ? permit["price"] : 0), "Wrong permit charge for [job_type].")
		shift.unlocked.Cut()
		COOLDOWN_RESET(supplier, next_batch)
		TEST_ASSERT(supplier.handle_action(worker, "add_one", list("target" = "[/obj/item/food/grown/potato]")), "Cannot order a basic product as [job_type].")
		TEST_ASSERT(supplier.handle_action(worker, "purchase", list("revision" = supplier.cart_revision)), "Cannot pay as [job_type].")
		shift.present_job = /datum/job/away_mission/diner/chef
		TEST_ASSERT_EQUAL(!!supplier.management_card(worker), can_cover_chef, "Wrong chef coverage for [job_type].")
		shift.present_job = /datum/job/away_mission/diner/waiter
		TEST_ASSERT_EQUAL(!!supplier.management_card(worker), service_role, "Wrong waiter coverage for [job_type].")
		TEST_ASSERT_EQUAL(!!till.can_view(worker), service_role, "Wrong till access for [job_type].")
		shift.present_job = null
		TEST_ASSERT(supplier.ui_data(worker)["can_unlock"], "[job_type] cannot unlock products while covering the shift.")
		if(job_type != /datum/job/away_mission/diner/manager)
			TEST_ASSERT(!supplier.signed_in(worker), "Revoked session resumed for [job_type].")
		card.registered_name = "Different employee"
		TEST_ASSERT(!supplier.can_view(worker) && !till.can_view(worker), "[job_type] used another person's ID.")
