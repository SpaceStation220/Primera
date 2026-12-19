/obj/item/reagent_containers/condiment/diner_teriyaki
	name = "teriyaki sauce"
	desc = "Сладкий соевый соус для бургеров и хот-догов."
	icon_state = "soysauce"
	list_reagents = list(/datum/reagent/consumable/nutriment/soup/teriyaki = 50)

/** Only paid ingredient contracts count towards the next price. */
/datum/diner_business/proc/unlock_price()
	return min(40, 15 + 5 * length(unlocked))

/// Local stock and prices are independent of the station's kitchen console.
/obj/machinery/diner/supply
	name = "Автомат снабжения «Дозаправка»"
	desc = "Здесь кухня пополняет запасы, а управляющий оформляет допуски. Всё за счёт филиала."
	icon = 'modular_bandastation/overmap/icons/diner_service.dmi'
	icon_state = "supply"
	view_kind = "supply"
	/// Public catalog entries keyed by product ID.
	var/list/products = list()
	/// Only paths explicitly stocked by this machine can be dispensed.
	var/list/product_paths = list()
	/// These items require payment for goods only.
	var/list/basic_products = list()
	/// The physical supplier's shared cart, keyed by product ID.
	var/list/cart = list()
	/// Whole-cart revision used for absolute edits and checkout.
	var/cart_revision = 0
	/// Maximum number of items the machine can dispense in a single batch.
	var/const/max_batch_quantity = 40
	/// Account change signals must see a cart that cannot be edited or paid again.
	var/batch_payment_pending = FALSE
	/// The receipt outlives the cleared cart for the duration of the dispenser cycle.
	var/last_batch_cost
	/// First three product IDs on the paid ticket, in cart order.
	var/list/last_batch_items = list()
	/// Short fixed pause between batches.
	COOLDOWN_DECLARE(next_batch)
	/// Multiple permits can be paid for while the stamp is still audible.
	COOLDOWN_DECLARE(next_stamp_sound)
	/// Kitchen categories in display order.
	var/list/categories = list()

/obj/machinery/diner/supply/Initialize(mapload)
	. = ..()
	var/category = "Продукты"
	add_ingredient(category, /datum/orderable_item/milk_eggs/meat_beef, 15, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/milk_eggs/milk, 10, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/milk_eggs/soymilk, 10, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/milk_eggs/eggs, 15, basic = TRUE, pack_size = 12)
	add_ingredient(category, /datum/orderable_item/veggies/potato, 5, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/reagents/flour, 10, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/reagents/enzyme, 5, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/reagents/salt, 5, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/reagents/pepper, 5, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/reagents/ketchup, 5, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/reagents/mayonnaise, 5, basic = TRUE)
	add_ingredient(category, /datum/orderable_item/reagents/mustard, 5, basic = TRUE)

	category = "Мясо и рыба"
	add_ingredient(category, /datum/orderable_item/milk_eggs/meat_pork, 20)
	add_ingredient(category, /datum/orderable_item/milk_eggs/chicken, 15)
	add_ingredient(category, /datum/orderable_item/milk_eggs/fillet, 10)
	add_ingredient(category, /obj/item/food/meat/slab/rawcrab, 15)
	add_ingredient(category, /datum/orderable_item/milk_eggs/chap, 15)

	category = "Овощи и зелень"
	add_ingredient(category, /datum/orderable_item/veggies/tomato, 5)
	add_ingredient(category, /datum/orderable_item/veggies/carrot, 5)
	add_ingredient(category, /datum/orderable_item/veggies/eggplant, 5)
	add_ingredient(category, /datum/orderable_item/veggies/cabbage, 5)
	add_ingredient(category, /datum/orderable_item/veggies/onion, 5)
	add_ingredient(category, /datum/orderable_item/veggies/redonion, 5)
	add_ingredient(category, /datum/orderable_item/veggies/cucumbers, 5)
	add_ingredient(category, /datum/orderable_item/veggies/bell_pepper, 5)
	add_ingredient(category, /datum/orderable_item/veggies/corn, 5)
	add_ingredient(category, /datum/orderable_item/veggies/garlic, 5)
	add_ingredient(category, /datum/orderable_item/veggies/peas, 5)
	add_ingredient(category, /datum/orderable_item/veggies/herbs, 5)
	add_ingredient(category, /datum/orderable_item/veggies/soybean, 5)
	add_ingredient(category, /datum/orderable_item/veggies/redbeet, 5)
	add_ingredient(category, /datum/orderable_item/veggies/pumpkin, 5)
	add_ingredient(category, /datum/orderable_item/veggies/sweetpotato, 5)
	add_ingredient(category, /datum/orderable_item/veggies/parsnip, 5)
	add_ingredient(category, /datum/orderable_item/veggies/chili, 5)
	add_ingredient(category, /datum/orderable_item/veggies/chanterelle, 5)
	add_ingredient(category, /datum/orderable_item/veggies/pickles, 15, max_amount = 4, pack_size = 10)

	category = "Фрукты и ягоды"
	add_ingredient(category, /datum/orderable_item/veggies/apple, 5)
	add_ingredient(category, /datum/orderable_item/veggies/banana, 5)
	add_ingredient(category, /datum/orderable_item/veggies/orange, 5)
	add_ingredient(category, /datum/orderable_item/veggies/lemon, 5)
	add_ingredient(category, /datum/orderable_item/veggies/lime, 5)
	add_ingredient(category, /datum/orderable_item/veggies/watermelon, 5)
	add_ingredient(category, /datum/orderable_item/veggies/pineapple, 10)
	add_ingredient(category, /datum/orderable_item/veggies/cherries, 5)
	add_ingredient(category, /datum/orderable_item/veggies/berries, 5)

	category = "Бакалея и десерты"
	add_ingredient(category, /datum/orderable_item/reagents/rice, 10)
	add_ingredient(category, /datum/orderable_item/reagents/cornmeal, 10)
	add_ingredient(category, /datum/orderable_item/reagents/sugar, 5)
	add_ingredient(category, /datum/orderable_item/reagents/olive_oil, 10)
	add_ingredient(category, /datum/orderable_item/reagents/peanut_butter, 10)
	add_ingredient(category, /datum/orderable_item/reagents/cherryjelly, 10)
	add_ingredient(category, /datum/orderable_item/reagents/honey, 10, max_amount = 2)
	add_ingredient(category, /datum/orderable_item/veggies/cocoa, 5)
	add_ingredient(category, /datum/orderable_item/veggies/vanillapod, 5)
	add_ingredient(category, /datum/orderable_item/veggies/oat, 5)
	add_ingredient(category, /datum/orderable_item/veggies/peanut, 5)
	add_ingredient(category, /datum/orderable_item/milk_eggs/cream, 10)
	add_ingredient(category, /datum/orderable_item/milk_eggs/yoghurt, 10)
	add_ingredient(category, /datum/orderable_item/reagents/coconut_milk, 10)
	add_ingredient(category, /obj/item/food/chocolatebar, 10)
	add_ingredient(category, /obj/item/food/seaweedsheet, 3)

	category = "Соусы и приправы"
	add_ingredient(category, /datum/orderable_item/reagents/bbqsauce, 10)
	add_ingredient(category, /datum/orderable_item/reagents/red_bay, 10)
	add_ingredient(category, /obj/item/reagent_containers/condiment/diner_teriyaki, 10)
	add_ingredient(category, /datum/orderable_item/reagents/soysauce, 5)
	add_ingredient(category, /datum/orderable_item/reagents/vinegar, 5)
	add_ingredient(category, /datum/orderable_item/reagents/curry_powder, 10)
	add_ingredient(category, /datum/orderable_item/reagents/dashi_concentrate, 10)
	add_ingredient(category, /datum/orderable_item/reagents/worcestershire, 10)

	category = "Посуда"
	add_product(category, /obj/item/plate/diner_standard, "Тарелка", 2, basic = TRUE)
	add_product(category, /obj/item/plate/small/diner, "Тарелка для закусок", 1, basic = TRUE)
	add_product(category, /obj/item/plate/large/diner, "Блюдо для шведского стола", 3, basic = TRUE)
	add_product(category, /obj/item/reagent_containers/cup/bowl/diner, "Миска", 1, basic = TRUE)
	add_product(category, /obj/item/reagent_containers/cup/glass/drinkingglass/diner, "Стакан", 1, basic = TRUE)
	add_product(category, /obj/item/storage/bag/tray/diner, "Круглый поднос", 3, basic = TRUE)
	add_product(category, /obj/item/storage/box/cups/diner, "Бумажные стаканчики (7 шт.)", 5, basic = TRUE)

/// Match the kitchen console's names without depending on its initialization, stock or prices.
/// Ingredients not sold by the kitchen are specified by their item type directly.
/obj/machinery/diner/supply/proc/add_ingredient(category, source_type, cost, basic = FALSE, max_amount = 10, pack_size)
	var/obj/item/path = source_type
	var/title
	var/use_translate = TRUE
	if(ispath(source_type, /datum/orderable_item))
		var/datum/orderable_item/offer = source_type
		path = initial(offer.purchase_path)
		title = initial(offer.name)
		use_translate = initial(offer.use_translate)
	title ||= initial(path.name)
	if(use_translate)
		title = capitalize(declent_ru_initial(initial(path.name), override_backup = title))
	if(pack_size)
		title += " ([pack_size] шт.)"
	add_product(category, path, title, cost, basic, max_amount)

/** Use the same ID for the catalog, the shared cart and the branch's contracts. */
/obj/machinery/diner/supply/proc/add_product(category, obj/item/path, title, cost, basic = FALSE, max_amount = 10)
	var/id = "[path]"
	categories |= category
	product_paths[id] = path
	if(basic)
		basic_products += id
	products[id] = list(
		"ref" = id,
		"name" = title,
		"cat" = category,
		"icon" = initial(path.icon),
		"icon_state" = initial(path.icon_state),
		"cost" = cost,
		"max" = max_amount,
	)

/obj/machinery/diner/supply/ui_static_data(mob/user)
	return list(
		"order_datums" = assoc_to_values(products),
		"order_categories" = categories,
		"styles" = business.print_samples(),
		"preview_dish" = icon2base64(icon(/obj/item/food/burger/plain::icon, /obj/item/food/burger/plain::icon_state)),
		"upgrades" = assoc_to_values(business.offers()),
	)

/obj/machinery/diner/supply/ui_data(mob/user)
	. = ..()
	var/list/amounts = list()
	var/total = 0
	for(var/id in cart)
		var/list/product = products[id]
		amounts += list(list("ref" = id, "amt" = cart[id]))
		total += product["cost"] * cart[id]
	.["item_amts"] = amounts
	.["total_cost"] = total
	.["cart_revision"] = cart_revision
	.["off_cooldown"] = COOLDOWN_FINISHED(src, next_batch)
	.["last_batch_cost"] = .["off_cooldown"] ? null : last_batch_cost
	.["last_batch_items"] = .["off_cooldown"] ? list() : last_batch_items
	.["unlocked"] = basic_products + business.unlocked
	.["can_unlock"] = !!staff_card(user, service = TRUE)
	.["unlock_price"] = business.unlock_price()
	.["upgrade_status"] = business.upgrade_status()

/obj/machinery/diner/supply/handle_action(mob/living/user, action, list/params)
	if(!staff_card(user, service = (action == "unlock")))
		return FALSE
	switch(action)
		if("upgrade")
			var/id = params["id"]
			if(!istext(id) || !signed_in(user) || !business.purchase_upgrade(id, params["price"]))
				return FALSE
			play_permit_stamp()
			return TRUE
		if("unlock")
			var/id = params["id"]
			var/list/product = istext(id) ? products[id] : null
			var/price = business.unlock_price()
			if(!product || (id in basic_products) || (id in business.unlocked) || !IS_FINITE(params["price"]) || params["price"] != price)
				return FALSE
			if(QDELETED(business.account) || !business.account.adjust_money(-price))
				balloon_alert(user, "не хватает средств")
				return FALSE
			business.unlocked += id
			play_permit_stamp()
			return TRUE
		if("add_one", "remove_one", "cart_set")
			if(batch_payment_pending)
				return FALSE
			var/id = params["target"]
			var/list/product = istext(id) ? products[id] : null
			if(!product || (!(id in basic_products) && !(id in business.unlocked)))
				return FALSE
			var/current_amount = cart[id] || 0
			var/amount = params["amt"]
			if(action == "cart_set")
				if(!check_cart_revision(user, params["revision"]))
					return FALSE
			else
				// Relative clicks always apply to the live cart, even within a single UI update.
				amount = current_amount + (action == "add_one" ? 1 : -1)
			if(!IS_FINITE(amount) || round(amount) != amount || amount < 0 || amount > product["max"] || amount == current_amount)
				return FALSE
			var/increase = amount - current_amount
			if(increase > 0)
				var/quantity = increase
				for(var/product_id in cart)
					quantity += cart[product_id]
				if(quantity > max_batch_quantity)
					balloon_alert(user, "не больше [max_batch_quantity] за заказ")
					return FALSE
			if(amount)
				cart[id] = amount
			else
				cart -= id
			cart_revision++
			return TRUE
		if("purchase")
			if(!check_cart_revision(user, params["revision"]) || !length(cart))
				return FALSE
			return dispense_order(user)
	return FALSE

/// Absolute edits and checkout must refer to the cart the customer saw.
/obj/machinery/diner/supply/proc/check_cart_revision(mob/living/user, requested_revision)
	if(IS_FINITE(requested_revision) && requested_revision == cart_revision)
		return TRUE
	balloon_alert(user, "корзина изменилась")
	return FALSE

/obj/machinery/diner/supply/proc/play_permit_stamp()
	if(!COOLDOWN_FINISHED(src, next_stamp_sound))
		return
	COOLDOWN_START(src, next_stamp_sound, 0.9 SECONDS)
	playsound(src, 'sound/items/handling/standard_stamp.ogg', 35, FALSE, SHORT_RANGE_SOUND_EXTRARANGE)

/// Validate the whole cart and resolve each path before taking the payment.
/obj/machinery/diner/supply/proc/dispense_order(mob/living/user)
	if(batch_payment_pending || !COOLDOWN_FINISHED(src, next_batch))
		balloon_alert(user, "подождите секунду")
		return FALSE
	var/list/purchased = list()
	var/total = 0
	var/quantity = 0
	for(var/id in cart)
		var/list/product = products[id]
		var/amount = cart[id]
		if(!product || (!(id in basic_products) && !(id in business.unlocked)) || !IS_FINITE(amount) || amount < 1 || amount > product["max"] || round(amount) != amount)
			return FALSE
		var/path = product_paths[id]
		var/cost = product["cost"]
		if(!ispath(path, /obj/item) || id != "[path]" || !IS_FINITE(cost) || cost <= 0)
			balloon_alert(user, "товар недоступен")
			return FALSE
		quantity += amount
		if(quantity > max_batch_quantity)
			balloon_alert(user, "не больше [max_batch_quantity] за заказ")
			return FALSE
		purchased[path] = amount
		total += cost * amount
	var/turf/destination = get_turf(src)
	var/datum/bank_account/account = business.account
	if(!destination || !IS_FINITE(total) || total <= 0 || QDELETED(account))
		return FALSE
	batch_payment_pending = TRUE
	var/paid = account.adjust_money(-total)
	batch_payment_pending = FALSE
	if(!paid)
		balloon_alert(user, "не хватает средств")
		return FALSE
	last_batch_cost = total
	last_batch_items = list()
	for(var/id in cart)
		last_batch_items += id
		if(length(last_batch_items) == 3)
			break
	cart.Cut()
	cart_revision++
	COOLDOWN_START(src, next_batch, 1 SECONDS)
	flick("supply_receive", src)
	for(var/path in purchased)
		for(var/unit in 1 to purchased[path])
			new path(destination)
	playsound(src, 'sound/machines/machine_vend.ogg', 30, TRUE, SHORT_RANGE_SOUND_EXTRARANGE, frequency = 1.1)
	return TRUE
