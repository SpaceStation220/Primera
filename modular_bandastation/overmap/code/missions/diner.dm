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

/datum/diner_business/New()
	. = ..()
	account = new("Хряк Форсаж", player_account = FALSE)
	account.adjust_money(150)

/datum/diner_business/Destroy()
	QDEL_NULL(account)
	return ..()
