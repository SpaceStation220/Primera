/datum/diner_business
	/// Shared by the branch terminals until the next successful purchase.
	var/list/cached_upgrade_status

/// The immutable upgrade catalog, in display order and indexed by offer ID.
/datum/diner_business/proc/offers()
	var/static/list/catalog
	if(catalog)
		return catalog
	catalog = list()
	var/previous_id
	for(var/tier in 1 to length(menu_limits))
		var/limit = menu_limits[tier]
		var/id = "menu_[limit]"
		catalog[id] = list(
			"name" = "Меню на [limit] [declension_ru(limit, "позицию", "позиции", "позиций")]",
			"category" = "Меню",
			"price" = menu_prices[tier],
			"tier" = tier,
			"prerequisite" = previous_id,
		)
		previous_id = id
	catalog += list(
		"ordering" = list("name" = "Корзина и печать чеков", "category" = "Заказы и вызов", "price" = 60),
		"pagers" = list(
			"name" = "Печать пищалок",
			"category" = "Заказы и вызов",
			"price" = 80,
			"prerequisite" = "ordering",
		),
		"packer" = list("name" = "Работа с чеками", "category" = "Сборка заказов", "price" = 60),
		"packing_select" = list(
			"name" = "Раздельная сборка",
			"category" = "Сборка заказов",
			"price" = 80,
			"prerequisite" = "packer",
		),
		"soda_book" = list("name" = "Книга рецептов", "category" = "Раздатчик содовой", "price" = soda_book_price),
		"soda_pour" = list(
			"name" = "Розлив из рецепта",
			"category" = "Раздатчик содовой",
			"price" = soda_pour_price,
			"prerequisite" = "soda_book",
		),
		"classic" = list("name" = "Классика", "category" = "Серии тары", "price" = 0),
	)
	for(var/id in packaging_styles)
		catalog[id] = list(
			"name" = packaging_styles[id]["name"],
			"category" = "Серии тары",
			"price" = cosmetic_price,
		)
	catalog["showcase"] = list("name" = "Витрина", "category" = "Подача блюд", "price" = 0)
	for(var/id in dish_effects)
		catalog[id] = list(
			"name" = dish_effects[id],
			"category" = "Подача блюд",
			"price" = cosmetic_price,
		)
	for(var/id in catalog)
		var/list/offer = catalog[id]
		offer["id"] = id
		var/prerequisite = offer["prerequisite"]
		if(prerequisite)
			offer["requires"] = catalog[prerequisite]["name"]
	return catalog

/// Evaluate an offer against the current branch licenses and menu tier.
/datum/diner_business/proc/offer_status(list/offer)
	if(!offer["price"])
		return list("owned" = TRUE, "available" = FALSE)
	var/tier = offer["tier"]
	if(tier)
		return list("owned" = tier <= menu_tier, "available" = tier == menu_tier + 1)
	var/owned = (offer["id"] in upgrades)
	var/prerequisite = offer["prerequisite"]
	return list("owned" = owned, "available" = !owned && (!prerequisite || (prerequisite in upgrades)))

/// Only paid offers need a changing state. Purchases always recheck the live branch.
/datum/diner_business/proc/upgrade_status()
	if(!cached_upgrade_status)
		var/list/catalog = offers()
		cached_upgrade_status = list()
		for(var/id in catalog)
			var/list/offer = catalog[id]
			if(offer["price"])
				cached_upgrade_status[id] = offer_status(offer)
	return cached_upgrade_status

/// Commit exactly one current offer, including in the case of two simultaneous clicks.
/datum/diner_business/proc/purchase_upgrade(id, price)
	if(!istext(id) || !IS_FINITE(price) || price <= 0 || QDELETED(account))
		return FALSE
	var/list/catalog = offers()
	var/list/offer = catalog[id]
	if(!offer || offer["price"] != price)
		return FALSE
	var/list/status = offer_status(offer)
	if(!status["available"] || !account.adjust_money(-price))
		return FALSE
	cached_upgrade_status = null
	if(offer["tier"])
		menu_tier = offer["tier"]
	else
		upgrades += id
		if(id == "soda_book" || id == "soda_pour")
			SEND_SIGNAL(src, COMSIG_DINER_SODA_UPGRADE)
	return TRUE
