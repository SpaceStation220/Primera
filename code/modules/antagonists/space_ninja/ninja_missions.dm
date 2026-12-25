#define NINJA_CONTRACT_GENERIC "Общий контракт"
#define NINJA_CONTRACT_PROTECTOR "Защитник"
#define NINJA_CONTRACT_HACKER "Хакер"
#define NINJA_CONTRACT_KILLER "Ликвидатор"

/datum/antagonist/ninja
	/// One-use authorization from the administrator who explicitly requested a rival.
	var/datum/weakref/rival_requester
	/// An administrator may supply a single bespoke order instead of rolling generic objectives.
	var/custom_order

/datum/antagonist/ninja/proc/choose_admin_contract(mob/admin)
	rival_requester = null
	var/random_profile = "Случайная специализация"
	var/custom_profile = "Собственный приказ"
	var/choice = tgui_input_list(admin, "Какой контракт выдать ниндзя?", "Клан Паука", list(random_profile, NINJA_CONTRACT_GENERIC, NINJA_CONTRACT_PROTECTOR, NINJA_CONTRACT_HACKER, NINJA_CONTRACT_KILLER, custom_profile))
	if(!choice)
		return FALSE
	if(choice == custom_profile)
		custom_order = stripped_input(admin, "Какой приказ получил ниндзя?", "Клан Паука")
		if(!custom_order)
			return FALSE
		choice = NINJA_CONTRACT_GENERIC
	mission_name = choice == random_profile ? null : choice
	if(mission_name == NINJA_CONTRACT_GENERIC)
		return TRUE
	choice = tgui_alert(admin, "Назначить дополнительные роли подходящим игрокам с включённым предпочтением?", "Противники клана", list("Да", "Только существующие", "Отмена"))
	if(!choice || choice == "Отмена")
		return FALSE
	if(choice == "Да")
		if(!check_rights_for(admin?.client, R_ADMIN))
			return FALSE
		rival_requester = WEAKREF(admin)
	return TRUE

/// Consume an explicit administrator request and ask Dynamic for one eligible crew rival.
/datum/antagonist/ninja/proc/request_admin_rival()
	PRIVATE_PROC(TRUE)
	var/mob/admin = rival_requester?.resolve()
	rival_requester = null
	if(!check_rights_for(admin?.client, R_ADMIN))
		return null

	var/static/list/roles = list(
		NINJA_CONTRACT_PROTECTOR = /datum/dynamic_ruleset/roundstart/traitor,
		NINJA_CONTRACT_HACKER = /datum/dynamic_ruleset/roundstart/vampire,
		NINJA_CONTRACT_KILLER = /datum/dynamic_ruleset/roundstart/changeling,
	)
	var/profile = mission_name || pick(roles)
	var/datum/dynamic_purchase/purchase = SSdynamic.force_run_midround(
		roles[profile],
		admin = admin,
		excluded_candidates = list(owner),
	)
	if(!length(purchase?.successful_minds))
		if(!QDELETED(admin))
			to_chat(admin, span_warning("Dynamic could not recruit a rival. The contract will use existing targets if possible."))
		return null

	mission_name = profile
	var/datum/mind/recipient = purchase.successful_minds[1]
	return recipient.has_antag_datum(purchase.resolved_ruleset.delivery_type)

/// Return living station rivals with a usable body, excluding the operative.
/datum/antagonist/ninja/proc/available_rivals(role_type)
	PRIVATE_PROC(TRUE)
	var/list/rivals = list()
	for(var/datum/mind/rival as anything in get_antag_minds(role_type))
		if(rival == owner || !considered_alive(rival) || !rival.current.client || !is_station_level(rival.current.z))
			continue
		rivals += rival
	return rivals

/// Count distinct vampires whose blood can be identified by the clan scanner.
/datum/antagonist/ninja/proc/count_blood_donors()
	PRIVATE_PROC(TRUE)
	var/donors = 0
	for(var/datum/mind/vampire as anything in available_rivals(/datum/antagonist/vampire))
		var/mob/living/carbon/human/body = vampire.current
		if(istype(body) && ispath(body.get_blood_reagent(), /datum/reagent/blood) && (body.get_bloodtype()?.blood_flags & BLOOD_ADD_DNA))
			donors++
	return donors

/**
 * Build a protection contract only when the client has a real adversary.
 *
 * Existing rivals retain their targets. An explicitly recruited traitor can receive a new maroon order.
 *
 * Arguments:
 * * recruit - Optional traitor granted by an administrator for this mission.
 */
/datum/antagonist/ninja/proc/build_protection_contract(datum/antagonist/traitor/recruit)
	PRIVATE_PROC(TRUE)
	var/datum/objective/protect/ninja/protection = new
	protection.owner = owner
	if(recruit && protection.find_target(list(src), list(recruit.owner)))
		assign_client_to_rivals(protection, list(recruit), new_recruits = TRUE)
		return protection

	var/list/crew = get_crewmember_minds()
	var/list/targets = list()
	for(var/role_type in list(/datum/antagonist/traitor, /datum/antagonist/vampire, /datum/antagonist/changeling))
		for(var/datum/mind/rival as anything in available_rivals(role_type))
			var/datum/antagonist/role = rival.has_antag_datum(role_type)
			if(!role)
				continue
			for(var/datum/objective/contract as anything in role.objectives)
				if(!istype(contract, /datum/objective/maroon) && !istype(contract, /datum/objective/assassinate))
					continue
				var/datum/mind/client_mind = contract.target
				if(!client_mind || client_mind == owner || client_mind == rival)
					continue
				if(!(client_mind in crew) || !protection.is_valid_target(client_mind))
					continue
				if(!is_station_level(client_mind.current.z))
					continue
				targets[client_mind] = contract

	if(!length(targets))
		qdel(protection)
		return null
	protection.link_hunter(targets[pick(targets)])
	return protection

/datum/antagonist/ninja/forge_objectives()
	if(mission_name == NINJA_CONTRACT_GENERIC && custom_order)
		var/datum/objective/custom/order = new
		order.owner = owner
		order.explanation_text = custom_order
		objectives += order
		return

	var/datum/antagonist/recruit
	if(rival_requester)
		var/mob/living/operative = owner.current
		recruit = request_admin_rival()
		if(QDELETED(src) || QDELETED(operative) || owner?.current != operative)
			return

	assign_clan_mission(recruit)

/**
 * Choose a viable clan contract and issue only objectives supported by its targets.
 *
 * Arguments:
 * * recruit - Optional rival recruited for an administrator's request.
 */
/datum/antagonist/ninja/proc/assign_clan_mission(datum/antagonist/recruit)
	var/datum/objective/protect/ninja/protection
	var/donors = 0
	var/list/quarry = list()
	var/list/available = list()
	if(!mission_name || mission_name == NINJA_CONTRACT_PROTECTOR)
		protection = build_protection_contract(recruit)
		if(protection)
			available += NINJA_CONTRACT_PROTECTOR
	if(!mission_name || mission_name == NINJA_CONTRACT_HACKER)
		donors = count_blood_donors()
		if(donors)
			available += NINJA_CONTRACT_HACKER
	if(!mission_name || mission_name == NINJA_CONTRACT_KILLER)
		for(var/datum/mind/changeling as anything in available_rivals(/datum/antagonist/changeling))
			quarry += WEAKREF(changeling)
		if(length(quarry))
			available += NINJA_CONTRACT_KILLER

	mission_name = length(available) ? pick(available) : NINJA_CONTRACT_GENERIC
	if(protection && mission_name != NINJA_CONTRACT_PROTECTOR)
		qdel(protection)
	var/list/targeted_goals = list()
	switch(mission_name)
		if(NINJA_CONTRACT_GENERIC)
			var/goal_type = pick(/datum/objective/assassinate, /datum/objective/steal)
			targeted_goals = list(goal_type, goal_type)
			if(prob(50))
				targeted_goals += /datum/objective/ninja_frame
			else
				add_demolition_contract()
		if(NINJA_CONTRACT_PROTECTOR)
			objectives += protection
			targeted_goals = list(
				/datum/objective/ninja_frame,
				/datum/objective/steal,
				/datum/objective/steal,
				/datum/objective/ninja_lesson,
			)
		if(NINJA_CONTRACT_HACKER)
			targeted_goals = list(/datum/objective/steal, /datum/objective/assassinate)
			var/datum/objective/ninja_blood/blood = new
			blood.owner = owner
			blood.target_amount = min(donors, 3)
			blood.update_explanation_text()
			objectives += blood
		if(NINJA_CONTRACT_KILLER)
			targeted_goals = list(/datum/objective/ninja_mindscan, /datum/objective/assassinate, /datum/objective/assassinate)
			add_demolition_contract()
			var/datum/objective/ninja_hunt/hunt = new
			hunt.owner = owner
			hunt.quarry = quarry
			hunt.target_amount = max(1, round(length(quarry) / 2))
			hunt.explanation_text = "Истребите генокрадов, проникших на станцию. Требуемое число целей — [hunt.target_amount]."
			objectives += hunt

	if(mission_name == NINJA_CONTRACT_GENERIC || mission_name == NINJA_CONTRACT_HACKER)
		var/hack_type = /datum/objective/research_secrets
		if(prob(50))
			for(var/obj/machinery/ai_law_rack/base/rack as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/ai_law_rack/base))
				if(rack.can_take_ninja_contract())
					hack_type = /datum/objective/ninja_ai_corrupt
					break
		var/datum/objective/hack = new hack_type()
		hack.owner = owner
		objectives += hack
		if(prob(50))
			targeted_goals += /datum/objective/ninja_mindscan
		else
			var/datum/objective/ninja_cash/cash = new
			cash.owner = owner
			objectives += cash
	var/list/assigned_targets = list()
	if(mission_name == NINJA_CONTRACT_PROTECTOR)
		assigned_targets += protection.target
	for(var/goal_type in targeted_goals)
		var/datum/objective/goal = new goal_type()
		goal.owner = owner
		if(!goal.find_target(list(src), assigned_targets))
			qdel(goal)
			continue
		objectives += goal
		if(goal.target)
			assigned_targets += goal.target

	if(prob(mission_name == NINJA_CONTRACT_HACKER ? 75 : 50))
		for(var/mob/living/silicon/robot/borg in GLOB.silicon_mobs)
			if(!borg.client || !borg.mind || borg.stat == DEAD || borg.shell || borg.has_faction(ROLE_NINJA) || !is_station_level(borg.z))
				continue
			var/datum/objective/cyborg_hijack/hijack = new
			hijack.owner = owner
			objectives += hijack
			break

	var/datum/objective/survive/survival = new
	survival.owner = owner
	objectives += survival

/datum/antagonist/ninja/proc/add_demolition_contract()
	var/list/areas = list()
	for(var/area/station/candidate in get_sorted_areas())
		if(is_station_level(candidate.z) && (candidate.area_flags & VALID_TERRITORY))
			areas += candidate
	if(!length(areas))
		return
	var/datum/objective/plant_explosive/charge = new
	charge.owner = owner
	charge.detonation_location = pick(areas)
	charge.explanation_text = "Установите и взорвите заряд клана в зоне «[charge.detonation_location]»."
	objectives += charge

/// Newly recruited traitors receive the client as a maroon target. Existing rivals only redirect a maroon contract they already hold.
/datum/antagonist/ninja/proc/assign_client_to_rivals(datum/objective/protect/ninja/protection, list/rivals, new_recruits)
	for(var/datum/antagonist/rival as anything in rivals)
		if(!rival.owner?.current || rival.owner == protection.target || rival.owner == owner)
			continue
		var/datum/objective/maroon/contract = locate() in rival.objectives
		if(!contract)
			if(!new_recruits)
				continue
			contract = new
			contract.owner = rival.owner
			rival.objectives += contract
		contract.target = protection.target
		contract.update_explanation_text()
		protection.link_hunter(contract)
		rival.owner.announce_objectives()

/// Protect the target shared with the clan's rivals.
/datum/objective/protect/ninja
	/// Assassination or maroon objectives linked to this client.
	var/list/hunter_contracts = list()

/**
 * Adopt a rival's target and follow its future replacements.
 *
 * Arguments:
 * * contract - The assassination or maroon order that threatens the client.
 */
/datum/objective/protect/ninja/proc/link_hunter(datum/objective/contract)
	hunter_contracts |= WEAKREF(contract)
	target = contract.target
	update_explanation_text()

/**
 * Follow the hunter's replacement after role-specific objectives have been resolved.
 *
 * A Changeling may already have picked a DNA-compatible identity and updated its maroon task.
 * Ordinary contracts can appear on either side of this objective in the global registry.
 */
/datum/objective/protect/ninja/replace_unavailable_target(datum/mind/old_target, list/blacklist)
	if(!length(hunter_contracts))
		return ..()
	if(target != old_target)
		return FALSE

	var/list/pending = list()
	var/list/excluded = list(old_target, owner) | blacklist
	var/datum/mind/replacement
	for(var/datum/weakref/ref as anything in hunter_contracts)
		var/datum/objective/contract = ref.resolve()
		if(!contract)
			continue
		excluded |= contract.owner
		if(contract.target == old_target)
			pending += contract
		else if(contract.target)
			replacement = contract.target

	if(!replacement && length(pending))
		var/datum/objective/primary = pending[1]
		pending -= primary
		if(primary.replace_unavailable_target(old_target, excluded))
			replacement = primary.target
			primary.owner?.announce_objectives()

	if(!replacement || (replacement in excluded) || !is_valid_target(replacement))
		for(var/datum/objective/contract as anything in pending)
			contract.cancel_unavailable_target()
		cancel_unavailable_target()
		return FALSE

	target = replacement
	update_explanation_text()
	for(var/datum/objective/contract as anything in pending)
		contract.target = target
		contract.update_explanation_text()
		contract.owner?.announce_objectives()
	return TRUE

/// Field scanners are issued with the contract. A replacement body can still use the original machines.
/datum/antagonist/ninja/proc/issue_scanner_kits(mob/living/carbon/human/operative)
	if(locate(/datum/objective/ninja_mindscan) in objectives)
		operative.put_in_hands(new /obj/item/ninja_scanner_kit/memory(operative.drop_location()))
	if(locate(/datum/objective/ninja_blood) in objectives)
		operative.put_in_hands(new /obj/item/ninja_scanner_kit/blood(operative.drop_location()))
		// The consumables belong to the contract. Redeploying a machine or cloning the operative cannot issue them again.
		operative.put_in_hands(new /obj/item/storage/box/syringes(operative.drop_location()))

/obj/item/ninja_scanner_kit
	abstract_type = /obj/item/ninja_scanner_kit
	desc = "Складной прибор клана Паука. Для установки встаньте лицом к свободному месту и активируйте комплект в руке."
	icon = 'icons/obj/storage/medkit.dmi'
	lefthand_file = 'icons/mob/inhands/equipment/medical_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/equipment/medical_righthand.dmi'
	w_class = WEIGHT_CLASS_SMALL
	/// Machine assembled when the operative unfolds the kit.
	var/scanner_type

/obj/item/ninja_scanner_kit/Initialize(mapload)
	. = ..()
	if(scanner_type)
		AddComponent(/datum/component/deployable, deploy_time = 3 SECONDS, thing_to_be_deployed = scanner_type, direction_setting = FALSE)

/obj/item/ninja_scanner_kit/memory
	name = "комплект сканера памяти"
	icon_state = "medkit_surgery"
	inhand_icon_state = "medkit-surgical"
	scanner_type = /obj/machinery/ninja_mind_scanner

/obj/item/ninja_scanner_kit/blood
	name = "комплект анализатора крови"
	icon_state = "medkit_brute"
	inhand_icon_state = "medkit-brute"
	scanner_type = /obj/machinery/ninja_blood_scanner

/// Prefer a crew member who is already the target of an assassination contract.
/datum/objective/protect/ninja/find_target(dupe_search_range, list/blacklist)
	var/list/priority = list()
	var/list/crew = get_crewmember_minds()
	for(var/datum/mind/traitor as anything in get_antag_minds(/datum/antagonist/traitor))
		for(var/datum/objective/assassinate/contract in traitor.get_all_objectives())
			if((contract.target in crew) && contract.target != owner && !(contract.target in blacklist) && is_valid_target(contract.target))
				priority |= contract.target
	if(!length(priority))
		return ..()
	target = pick(priority)
	update_explanation_text()
	return target

/datum/objective/ninja_frame/is_valid_target(datum/mind/possible_target)
	return ..() && !HAS_TRAIT(possible_target.current, TRAIT_MINDSHIELD)

/datum/objective/ninja_frame/update_explanation_text()
	if(target)
		explanation_text = "Подставьте [target.name], [job_title_ru(target.assigned_role.title)]. Добейтесь заключения цели под стражу и сохраните ей жизнь."

/datum/objective/ninja_frame/check_completion()
	if(!considered_alive(target, enforce_human = TRUE))
		return FALSE
	var/datum/record/crew/record = find_record(target.name)
	var/area/current_area = get_area(target.current)
	return (record?.wanted_status in list(WANTED_PRISONER, WANTED_PAROLE, WANTED_DISCHARGED)) || istype(current_area, /area/station/security/prison) || istype(current_area, /area/shuttle/escape/brig)

/datum/objective/ninja_cash/New()
	. = ..()
	target_amount = max(1000, FLOOR(SSeconomy.station_total * 0.6, 1000))
	explanation_text = "Добудьте для клана [target_amount] кредитов. Держите наличные или голочипы при себе до конца смены."

/datum/objective/ninja_cash/check_completion()
	if(!considered_alive(owner))
		return FALSE
	var/total = 0
	for(var/obj/item/money in owner.current.get_all_contents())
		total += money.get_item_credit_value()
	return total >= target_amount

/datum/objective/ninja_lesson
	/// Actual damage delivered with the operative's wielded weapon.
	var/damage_dealt = 0

/datum/objective/ninja_lesson/find_target(dupe_search_range, list/blacklist)
	. = ..()
	if(target)
		RegisterSignal(target, COMSIG_MIND_TRANSFERRED, PROC_REF(change_body))
		RegisterSignal(target.current, COMSIG_MOB_AFTER_APPLY_DAMAGE, PROC_REF(count_damage))

/datum/objective/ninja_lesson/proc/change_body(datum/mind/source, mob/previous)
	SIGNAL_HANDLER
	if(previous)
		UnregisterSignal(previous, COMSIG_MOB_AFTER_APPLY_DAMAGE)
	if(source.current)
		RegisterSignal(source.current, COMSIG_MOB_AFTER_APPLY_DAMAGE, PROC_REF(count_damage))

/datum/objective/ninja_lesson/proc/count_damage(mob/living/source, damage, damage_type, def_zone, blocked, wound_bonus, exposed_wound_bonus, sharpness, attack_direction, obj/item/weapon)
	SIGNAL_HANDLER
	if(!completed && damage_type == BRUTE && damage > 0 && weapon && owner?.current?.is_holding(weapon))
		damage_dealt += damage
		if(damage_dealt >= 100)
			completed = TRUE

/datum/objective/ninja_lesson/check_completion()
	return completed && considered_alive(target, enforce_human = TRUE)

/datum/objective/ninja_lesson/update_explanation_text()
	if(target)
		explanation_text = "Преподайте урок [target.name], [job_title_ru(target.assigned_role.title)]. Лично нанесите оружием в руке не менее 100 единиц физического урона. Цель должна выжить."

/datum/objective/ninja_hunt
	/// Minds active when the clan issued this contract.
	var/list/quarry

/datum/objective/ninja_hunt/check_completion()
	var/kills = 0
	for(var/datum/weakref/ref as anything in quarry)
		var/datum/mind/marked = ref.resolve()
		if(!marked || !considered_alive(marked))
			kills++
	return kills >= target_amount

/datum/objective/ninja_blood
	/// Donors whose blood was accepted by the laboratory.
	var/list/samples = list()

/obj/item/clothing/glasses/night/spider_clan
	/// Uploaded to these specific lenses after the clan has analysed the vampire samples.
	var/vampire_countermeasures = FALSE

/obj/item/mod/control/pre_equipped/ninja
	/// The implant defence is powered by the sealed, authenticated suit.
	var/vampire_countermeasures = FALSE

/datum/objective/ninja_blood/proc/finish_analysis(mob/living/carbon/human/operative)
	if(completed || length(samples) < target_amount)
		return
	completed = TRUE
	var/obj/item/clothing/glasses/night/spider_clan/visor = operative.glasses
	if(istype(visor))
		visor.vampire_countermeasures = TRUE
		to_chat(operative, span_notice("Анализатор обновил визор. В режиме защиты от вспышек он блокирует взгляд вампира."))
	var/obj/item/mod/control/pre_equipped/ninja/suit = operative.back
	if(istype(suit) && suit.operator(operative))
		suit.vampire_countermeasures = TRUE
		to_chat(operative, span_notice("Анализатор обновил костюм. При включённом питании он прерывает попытку подчинения ценой повреждения мозга."))

/datum/objective/ninja_blood/update_explanation_text()
	explanation_text = "Разверните выданный анализатор крови на станции. Поместите в него чистую кровь вампиров из шприцев или лабораторных стаканов. Требуемое число разных доноров — [target_amount]."

/datum/objective/ninja_mindscan
	/// Job titles given to the operative as leads.
	var/list/roles = list()
	/// Unique minds already scanned for this objective.
	var/list/scans = list()
	target_amount = 3

/datum/objective/ninja_mindscan/find_target(dupe_search_range, list/blacklist)
	. = ..()
	if(!target)
		return
	roles = list(target.assigned_role.title)
	var/list/other_roles = list()
	var/eligible_crew = 0
	for(var/datum/mind/crew as anything in get_crewmember_minds())
		if(crew == owner || (crew in blacklist) || !crew.assigned_role || !is_valid_target(crew))
			continue
		eligible_crew++
		if(crew.assigned_role != target.assigned_role)
			other_roles |= crew.assigned_role.title
	while(length(roles) < 3 && length(other_roles))
		roles += pick_n_take(other_roles)
	shuffle_inplace(roles)
	set_scan_quota(eligible_crew)

/datum/objective/ninja_mindscan/proc/set_scan_quota(eligible_crew)
	target_amount = clamp(round(eligible_crew / 10), initial(target_amount), 6)
	var/list/hints = list()
	for(var/role in roles)
		hints += job_title_ru(role)
	explanation_text = "Разверните выданный сканер памяти на станции. Клан сузил круг поиска до следующих профессий — [hints.Join(", ")]. Доставляйте сотрудников этих профессий к сканеру живыми. Найдите информатора либо соберите [target_amount] [declension_ru(target_amount, "отчёт", "отчёта", "отчётов")] от разных сотрудников."

#undef NINJA_CONTRACT_GENERIC
#undef NINJA_CONTRACT_PROTECTOR
#undef NINJA_CONTRACT_HACKER
#undef NINJA_CONTRACT_KILLER
