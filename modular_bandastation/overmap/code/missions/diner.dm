/// One round's accounts and stock permissions belong to the site, even when its equipment is destroyed.
/area/ruin/space/has_grav/allamericandiner/operational
	/// Created by the first diner appliance.
	var/datum/diner_business/business

/// Appliances, the public phone and the first flyers can load in any order.
/area/ruin/space/has_grav/allamericandiner/operational/proc/get_business() as /datum/diner_business
	if(!business)
		business = new
	return business

/area/ruin/space/has_grav/allamericandiner/operational/Destroy()
	QDEL_NULL(business)
	return ..()

/datum/job/away_mission/diner
	/// The fixed diner has one slot per job. Follow the occupant across body changes.
	var/datum/weakref/shift_mind

/datum/job/away_mission/diner/after_spawn(mob/living/spawned, client/player_client)
	. = ..()
	shift_mind = WEAKREF(spawned.mind)

/// A borrowed pass cannot replace the wearer's assigned job or their own ID.
/datum/job/away_mission/diner/proc/staff_pass(mob/living/user)
	var/obj/item/card/id/advanced/diner/card = user.get_idcard(FALSE)
	if(istype(card) && card.registered_name == user.real_name && outfit && istype(card.trim, outfit::id_trim))
		return card

/// A disconnected, unconscious or uncredentialed employee cannot run the counter.
/datum/diner_business/proc/on_duty(job_type)
	var/datum/job/away_mission/diner/job = SSjob.get_job_type(job_type)
	var/datum/mind/employee = job.shift_mind?.resolve()
	if(employee?.assigned_role != job)
		return FALSE
	var/mob/living/worker = employee.current
	return worker?.client && !IS_UNCONSCIOUS_OR_CRIT(worker) && job.staff_pass(worker)

/// The guard and janitor can both cover a shift without any of the regular operators.
/datum/diner_business/proc/can_manage(datum/job/away_mission/diner/job)
	var/static/list/priority = list(
		/datum/job/away_mission/diner/manager,
		/datum/job/away_mission/diner/chef,
		/datum/job/away_mission/diner/waiter,
	)
	for(var/job_type in priority)
		if(job.type == job_type)
			return TRUE
		if(on_duty(job_type))
			return FALSE
	return istype(job, /datum/job/away_mission/diner/guard) || istype(job, /datum/job/away_mission/diner/janitor)

/// Shared diner state. No station payroll, personal bank cards or cross-round persistence.
/datum/diner_business
	/// Cash deposited at the register, less purchases and withdrawals.
	var/datum/bank_account/account
	/// Paid product IDs unlocked for this round.
	var/list/unlocked = list()
	/// Current expansion tier, including the free tier.
	var/menu_tier = 1
	/// Simultaneous listings at each tier.
	var/static/list/menu_limits = list(3, 5, 8, 12, 20)
	/// Each menu expansion is purchased in order.
	var/static/list/menu_prices = list(0, 40, 60, 80, 100)
	/// A single dish effect or packaging series.
	var/const/cosmetic_price = 10
	/// Equipment, dish effects and packaging styles authorized for this branch.
	var/list/upgrades = list()
	/// Display effects available for individual authorization.
	var/static/list/dish_effects = list(
		"gloss" = "Глянец",
		"neon" = "Неоновый кант",
		"grill" = "С гриля",
		"boost" = "Форсаж",
		"condiment" = "Турбосоус",
		"pepper" = "Метеорный перец",
		"jukebox" = "Джукбокс",
		"transporter" = "Буфет-телепорт",
		"airlock" = "Ледяной шлюз",
		"lid" = "Вакуумный колпак",
		"cheese" = "Сырная тяга",
		"fizz" = "Шипучий лёд",
		"orbit" = "Сахарная орбита",
		"crown" = "Король закусочной",
		"contact" = "Первый контакт",
	)
	/// The same print run is available on both paper bags and serving trays.
	var/static/list/packaging_styles = list(
		"wrap_berry" = list("name" = "Хряк на связи", "suffix" = "_berry"),
		"wrap_mint" = list("name" = "Такси «Комета»", "suffix" = "_mint"),
		"wrap_blue" = list("name" = "Обед на орбите", "suffix" = "_blue"),
		"wrap_cargo" = list("name" = "Груз 220", "suffix" = "_cargo"),
		"wrap_ship" = list("name" = "Верфи Зувийена", "suffix" = "_ship"),
		"wrap_honk" = list("name" = "ХОНК!", "suffix" = "_honk"),
		"wrap_lava" = list("name" = "Лаваленд", "suffix" = "_lava"),
	)
	/// Saved menu entries by immutable ID, including unpublished dishes.
	var/list/dishes = list()
	/// Monotonic IDs prevent an old button from selecting a replacement dish.
	var/last_dish = 0
	/// Sequence shared by all printed receipts.
	var/last_order = 0
	/// Live receivers indexed by their printed number. Removed on COMSIG_QDELETING.
	var/list/pagers = list()

/datum/diner_business/New()
	. = ..()
	account = new("Хряк Форсаж", player_account = FALSE)
	account.adjust_money(150)

/datum/diner_business/Destroy()
	pagers.Cut()
	QDEL_NULL(account)
	return ..()

/// The standard appearance is always available.
/datum/diner_business/proc/can_use_dish_effect(effect)
	return isnull(effect) || (istext(effect) && (effect in dish_effects) && (effect in upgrades))
