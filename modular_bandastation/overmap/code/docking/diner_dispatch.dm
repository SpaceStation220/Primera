#define DINER_SKAT_BERTH_ID "all_american_diner_skat_s"

/// The restaurant is a fixed trade outpost; it does not borrow the crew station's budget or catalogue.
/datum/overmap/station/diner/New(datum/overmap/sector/space/sector, id)
	..()
	shuttle_supply = new /datum/overmap/shuttle_supply/diner(src)

/obj/machinery/computer/overmap_dock_controller/diner_skat
	dock_name = "Хряк Форсаж (S)"
	site_id = DINER_SKAT_BERTH_ID
	slot_width = 6
	slot_height = 9
	row_offset = 6

/// The mapped console sits one tile closer to the hull than a full-length station quay controller.
/obj/machinery/computer/overmap_dock_controller/diner_skat/anchor_distance()
	return ..() - 1

/obj/machinery/computer/overmap_dispatch/diner
	desc = "Заказывает «Скат» к служебному причалу закусочной. Для оплаты держите свою ID-карту в руке."
	supply_type = /datum/overmap/shuttle_supply/diner
	site_id = DINER_SKAT_BERTH_ID

/obj/machinery/computer/overmap_dispatch/diner/supply_for(mob/user, allow_observer = FALSE)
	var/datum/overmap/shuttle_supply/supply = ..()
	if(!supply || (!isobserver(user) && !Adjacent(user)))
		return null
	var/datum/overmap/site/space/site = supply.station.sector.sites[site_id]
	var/obj/docking_port/stationary/overmap_berth/standard/runtime/slot = site?.berth
	var/obj/machinery/computer/overmap_dock_controller/diner_skat/controller = istype(slot) ? slot.controller_ref?.resolve() : null
	if(!istype(controller) || !Adjacent(controller) || get_area(controller) != get_area(src))
		return null
	return supply

/obj/machinery/computer/overmap_dispatch/diner/ui_data(mob/user)
	. = ..()
	.["payment_hint"] = "Для оплаты держите свою ID-карту в руке."

/obj/machinery/computer/overmap_dispatch/diner/payment_options(mob/user)
	var/datum/bank_account/account = overmap_diner_held_account(user)
	if(!account)
		return list()
	return list(list("id" = "[account.account_id]", "name" = "Личный счёт: [account.account_holder]", "available" = max(0, account.account_balance)))

/obj/machinery/computer/overmap_dispatch/diner/payment_account(mob/user, budget_id)
	var/datum/bank_account/account = overmap_diner_held_account(user)
	if(account && budget_id == "[account.account_id]")
		return account
	return null

/// Do not accept a worn, borrowed or departmental ID, or a client-supplied account reference.
/proc/overmap_diner_held_account(mob/living/carbon/human/user) as /datum/bank_account
	if(!istype(user) || !user.account_id)
		return null
	var/datum/bank_account/account = SSeconomy.bank_accounts_by_id["[user.account_id]"]
	if(QDELETED(account) || istype(account, /datum/bank_account/department))
		return null
	for(var/obj/item/card/id/card in user.held_items)
		if(card.registered_account == account && card.registered_name == user.real_name)
			return account
	return null

/datum/overmap/shuttle_supply/diner/shuttle_offers()
	if(!fexists("_maps/map_files/overmap_ships/skat_s.dmm") || !text2path("/area/shuttle/overmap_ship/skat_s") || !text2path("/obj/machinery/computer/overmap_transponder/skat_s"))
		return list()
	var/static/list/offers = list(
		"skat" = list("name" = "«Скат» S", "price" = 3000, "class" = OVERMAP_SHIP_SMALL, "map" = "_maps/map_files/overmap_ships/skat_s.dmm", "width" = 6, "height" = 9, "dwidth" = 1, "dheight" = 5),
	)
	return offers

/datum/overmap/shuttle_supply/diner/is_shuttle_order_dock(datum/overmap/site/space/site)
	return site?.id == DINER_SKAT_BERTH_ID && ..()

/datum/overmap/shuttle_supply/diner/payment_problem(mob/user, datum/bank_account/payer)
	if(QDELETED(payer) || payer != overmap_diner_held_account(user))
		return "Для оплаты держите свою ID-карту в руке."
	return null

/// The authored berth has one usable wall section, not a continuous nine-section station quay.
/// The same native fitting and gangway checks run on the actual hull at delivery; failure refunds the payer.
/datum/overmap/shuttle_supply/diner/order_dock_problem(datum/overmap/site/space/site)
	var/obj/docking_port/stationary/overmap_berth/standard/runtime/slot = site?.berth
	if(!istype(slot) || !slot.controller_valid())
		return "Контроллер причала недоступен."
	for(var/turf/tile as anything in slot.return_turfs())
		if(!overmap_standard_dock_clear_space(tile))
			return "Освободите площадку для «Ската»."
	var/list/rotation = overmap_port_rotation(slot.dir)
	// The sole port-side hatch on Skat is three rows from the north end of the berth.
	var/row = 3
	var/turf/wall_tile = locate(slot.x + (slot.width + 1) * rotation[1] - row * rotation[2], slot.y + (slot.width + 1) * rotation[2] + row * rotation[1], slot.z)
	var/obj/machinery/door/airlock/overmap_docking/wall/wall = locate() in wall_tile
	var/facing = turn(slot.dir, 90)
	var/problem = slot.wall_problem(wall, wall_tile, facing)
	if(problem)
		return problem
	if(!wall.anchored || !wall.hasPower() || !overmap_standard_dock_clear_space(get_step(wall_tile, facing)))
		return "Проверьте питание стыковочной секции и освободите проход для трапа."
	return null

#undef DINER_SKAT_BERTH_ID
