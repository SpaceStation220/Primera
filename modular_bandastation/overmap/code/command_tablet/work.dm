/// A task for named crew, a leadership role, or the first volunteer for a paid assignment.
/datum/command_tablet_task
	var/id
	var/title
	var/description
	var/department
	var/author_name
	/// Manifest references keyed to the names recorded when the task was assigned.
	var/list/assignees = list()
	var/target_role
	var/status = "new"
	var/comment = ""
	var/priority
	var/deadline
	var/list/history = list()
	/// Published amount and department stay visible after settlement. Only a live hold owns funds.
	var/reward = 0
	var/reward_account
	var/datum/weakref/reward_source
	var/datum/weakref/reward_payee
	var/author_ref
	/// The current volunteer's slice of the ledger, shared by the task card and the journal.
	var/list/worker_history

/datum/command_tablet_task/Destroy()
	var/datum/bank_account/department/source = reward_source?.resolve()
	source?.command_tablet_release(reward)
	return ..()

/datum/command_tablet_task/proc/is_assignee(datum/record/crew/member, role)
	return target_role ? (role == target_role) : (REF(member) in assignees)

/datum/command_tablet_task/proc/assignee_names()
	var/list/names = list()
	for(var/assignee_id in assignees)
		names += assignees[assignee_id]
	return names.Join(", ")

/datum/command_tablet_task/proc/can_manage(datum/record/crew/member, role)
	if(role == COMMAND_TABLET_ADJUTANT)
		return FALSE
	return role && role == department

/// Former assignees must also drop a reassigned task from their open windows.
/datum/command_tablet_task/proc/record_change(datum/record/crew/member, new_status, detail, reassigned = FALSE)
	var/list/entry = list(
		"time" = round_timestamp("hh:mm"),
		"type" = new_status,
		"reason" = detail,
		"actor" = member.name,
		"reference" = id,
	)
	history += list(entry)
	if(worker_history)
		worker_history += list(entry)
	if(GLOB.command_tablets.tasks[id] == src)
		GLOB.command_tablets.refresh_tablets(task = reassigned ? null : src)

/// Validate the entire selection before creating or altering a task.
/datum/command_tablet_service/proc/task_assignees(role, targets, legacy_target)
	if(isnull(targets) && istext(legacy_target))
		targets = list(legacy_target)
	if(!islist(targets) || !length(targets) || length(targets) > length(GLOB.manifest.general))
		return null
	var/list/assignees = list()
	for(var/target_id in targets)
		var/datum/record/crew/target = crew_member(target_id)
		if(!target || !allows_employee(role, target))
			return null
		assignees[REF(target)] = target.name
	return assignees

/datum/command_tablet_service/proc/create_task(datum/record/crew/member, role, list/params, list/reply)
	var/title = command_tablet_text(params["title"], 120)
	if(!length(title))
		return "Введите название поручения."
	var/target_role = params["role"]
	var/list/assignees
	var/reward
	var/datum/bank_account/department/source
	var/payment_key
	if(!isnull(params["reward"]))
		var/account_id = params["account"]
		if(!istext(account_id) || !can_spend(role, account_id))
			return "Объявить награду можно только из своего бюджета."
		if(!isnull(target_role) || !isnull(params["target"]) || !isnull(params["targets"]))
			return "Для открытого поручения не нужно назначать исполнителя."
		reward = command_tablet_number(params["reward"])
		var/request_id = command_tablet_text(params["requestId"], 80)
		if(!reward || !length(request_id))
			return "Укажите награду целым числом от 1 до 10 000 000 кр."
		payment_key = "reward/[REF(member)]/[request_id]"
		if(processed_payments[payment_key])
			return "Эта награда уже опубликована."
		source = SSeconomy.get_dep_account(account_id)
		if(!source?.command_tablet_reserve(reward))
			return "В бюджете недостаточно свободных средств для награды."
	else if(target_role)
		if(role != COMMAND_TABLET_CAPTAIN || !istext(target_role) || !(target_role in role_names) || (target_role in list(COMMAND_TABLET_CAPTAIN, COMMAND_TABLET_ADJUTANT)))
			return "Выберите руководящую роль."
		if(!isnull(params["targets"]) || params["target"])
			return "Выберите сотрудников или одну руководящую роль."
	else
		assignees = task_assignees(role, params["targets"], params["target"])
		if(!assignees)
			return "Выберите доступных исполнителей."

	var/datum/command_tablet_task/task = new
	task.id = new_id()
	task.title = title
	task.description = command_tablet_text(params["description"], 1000)
	task.priority = command_tablet_text(params["priority"], 40)
	task.deadline = command_tablet_text(params["deadline"], 40)
	task.department = role
	task.author_name = member.name
	task.target_role = target_role
	tasks[task.id] = task
	if(reward)
		task.author_ref = REF(member)
		task.reward = reward
		task.reward_account = source.department_id
		task.reward_source = WEAKREF(source)
		task.status = "open"
		processed_payments[payment_key] = task.id
		if(reply)
			reply["taskId"] = task.id
		task.record_change(member, task.status, "[title] · [source.account_holder] · зарезервировано [reward] кр.")
		return null
	if(assignees)
		task.assignees = assignees
	var/assigned_to = target_role ? role_names[target_role] : task.assignee_names()
	task.record_change(member, "new", "[title] · [assigned_to]")
	if(target_role)
		notify_role(target_role, "Новое поручение: [title].")
	else
		for(var/assignee_id in task.assignees)
			notify_member(crew_member(assignee_id), "Новое поручение: [title].", program_name = "command_tasks")
	return null

/datum/command_tablet_service/proc/update_task(datum/record/crew/member, role, list/params)
	var/task_id = params["id"]
	if(!istext(task_id))
		return "Поручение недоступно."
	var/datum/command_tablet_task/task = tasks[task_id]
	if(!task || (task.status in list("closed", "canceled")) || role == COMMAND_TABLET_ADJUTANT)
		return "Поручение уже закрыто или недоступно."
	var/new_status = params["status"]
	var/comment = command_tablet_text(params["comment"], 600)
	if(task.reward)
		if(!isnull(params["targets"]) || !isnull(params["target"]) || !isnull(params["role"]))
			return "Исполнитель сам берёт открытое поручение."
		if(params["revision"] != length(task.history))
			return "Поручение изменилось. Проверьте его состояние."
		return update_reward(task, member, role, new_status, comment)
	var/can_manage = task.can_manage(member, role)
	if(!isnull(params["targets"]) || !isnull(params["target"]))
		if(!can_manage)
			return "Изменить исполнителей может руководитель."
		var/list/assignees = task_assignees(role, params["targets"], params["target"])
		if(!assignees)
			return "Выберите доступных исполнителей."
		var/list/added = assignees - task.assignees
		if(!task.target_role && !length(added) && length(assignees) == length(task.assignees))
			return "Состав исполнителей уже сохранён."
		task.target_role = null
		task.assignees = assignees
		var/replaced_all = length(added) == length(assignees)
		if(replaced_all)
			task.status = "new"
		if(replaced_all || length(comment))
			task.comment = comment
		task.record_change(member, task.status, "Обновлён состав исполнителей — [task.assignee_names()]. [comment]", reassigned = TRUE)
		for(var/assignee_id in added)
			notify_member(crew_member(assignee_id), "Вам передано поручение: [task.title].", program_name = "command_tasks")
		return null
	if(new_status == task.status)
		return "Этот статус уже установлен."
	if(new_status in list("closed", "canceled"))
		if(!can_manage)
			return "Закрыть поручение может руководитель."
	else if(!(new_status in list("working", "blocked", "review")) || (!task.is_assignee(member, role) && !(can_manage && new_status == "working")))
		return "Действие недоступно для этого поручения."
	task.status = new_status
	task.comment = comment
	task.record_change(member, new_status, comment)
	if(new_status in list("review", "blocked"))
		notify_role(task.department, "Обновлено поручение: [task.title]. [comment]")
	return null

/// Check the volunteer once when listing the board, then again at claim time.
/datum/command_tablet_service/proc/reward_claim_account(datum/record/crew/member, role) as /datum/bank_account
	if(role || !(member in GLOB.manifest.general))
		return null
	var/datum/bank_account/account = member_account(member)
	if(account && !IS_DEPARTMENTAL_ACCOUNT(account))
		return account
	return null

/// Neither the author nor a current budget holder can take the reward.
/datum/command_tablet_service/proc/can_claim_reward(datum/command_tablet_task/task, datum/record/crew/member, budget_role)
	return task.status == "open" && task.author_ref != REF(member) && !can_spend(budget_role, task.reward_account)

/// A reward stays reserved across claims and revisions until the posting is canceled or paid.
/datum/command_tablet_service/proc/update_reward(datum/command_tablet_task/task, datum/record/crew/member, role, action, comment)
	var/datum/bank_account/department/source = task.reward_source?.resolve()
	if(!source || source != SSeconomy.get_dep_account(task.reward_account))
		return "Бюджет награды недоступен."
	var/manages_task = task.can_manage(member, role) && can_spend(role, task.reward_account)
	var/datum/record/crew/worker = length(task.assignees) ? crew_member(task.assignees[1]) : null
	var/details
	var/worker_notice
	switch(action)
		if("claim")
			var/datum/bank_account/account = reward_claim_account(member, role)
			if(!account || !can_claim_reward(task, member, get_role(member)))
				return "Это поручение уже занято или недоступно вам."
			task.assignees[REF(member)] = member.name
			task.reward_payee = WEAKREF(account)
			task.worker_history = list()
			task.status = "working"
			details = "Поручение взято за [task.reward] кр."
		if("release")
			if(task.status != "working" || (worker != member && !manages_task))
				return "Нельзя освободить это поручение."
			if(worker != member && !length(comment))
				return "Укажите причину возврата поручения на доску."
			task.assignees.Cut()
			task.reward_payee = null
			task.worker_history = null
			task.status = "open"
			details = "Поручение снова доступно. [comment]"
			worker_notice = details
		if("review")
			if(task.status != "working" || worker != member || !length(comment))
				return "Исполнитель должен приложить отчёт о работе."
			task.status = "review"
			details = comment
		if("working")
			if(task.status != "review" || !manages_task || !length(comment))
				return "Укажите, что исполнителю нужно доработать."
			task.status = "working"
			details = "Возвращено на доработку. [comment]"
			worker_notice = details
		if("closed")
			if(task.status != "review" || !manages_task || !worker || worker == member)
				return "Выплату должен подтвердить руководитель, который не выполнял это поручение."
			var/datum/bank_account/recipient = task.reward_payee?.resolve()
			if(!recipient || recipient != member_account(worker) || recipient == member_account(member))
				return "Личный счёт исполнителя недоступен или изменился."
			if(source.account_balance < source.command_tablet_reserved || !source.command_tablet_release(task.reward))
				return "Не удалось списать зарезервированную награду."
			if(!recipient.transfer_money(source, task.reward, task.title, "Награда", "[member.name] ([role_names[role]])", task.id))
				source.command_tablet_reserve(task.reward)
				return "Банк отклонил выплату. Поручение осталось на проверке."
			task.reward_source = null
			task.status = "closed"
			var/list/payment = source.command_tablet_history[length(source.command_tablet_history)]
			payment["reference"] = task.id
			details = "Выплачено [task.reward] кр. · [worker.name]. [comment]"
			worker_notice = "Работа принята. Начислено [task.reward] кр. [comment]"
		if("canceled")
			if(!manages_task || !length(comment))
				return "Для отмены руководитель должен указать причину."
			if(!source.command_tablet_release(task.reward))
				return "Не удалось освободить резерв."
			task.reward_source = null
			task.status = "canceled"
			details = "Освобождено [task.reward] кр. [comment]"
			worker_notice = "Поручение отменено. [comment]"
		else
			return "Неизвестное действие с наградой."
	task.comment = task.status == "open" || action == "claim" ? "" : comment
	task.record_change(member, task.status, details, reassigned = action == "release")
	if(worker_notice && worker && member != worker)
		notify_member(worker, "Поручение №[task.id] «[task.title]». [worker_notice]", program_name = "command_tasks")
	if(action == "review")
		notify_role(task.department, "[member.name] сдал отчёт по поручению №[task.id] «[task.title]». Награда [task.reward] кр.", tablet_alert = TRUE)
	return null

/// Job departments only help filter the staff roster. They never convey a tablet role.
/datum/command_tablet_service/proc/allows_employee(role, datum/record/crew/target)
	var/datum/bank_account/account = member_account(target)
	var/datum/job/job = account?.account_job
	if(role == COMMAND_TABLET_CAPTAIN)
		var/target_role = get_role(target)
		return (target_role && target_role != COMMAND_TABLET_CAPTAIN) || istype(job, /datum/job/bridge_assistant)
	if(role == ACCOUNT_SRV && istype(job, /datum/job/assistant))
		return TRUE
	var/department = staff_departments[role]
	return department && (department in job?.departments_list)

/datum/command_tablet_service/proc/notify_role(role, message, tablet_alert = FALSE, datum/record/crew/exclude)
	if(role == COMMAND_TABLET_CAPTAIN)
		var/datum/record/crew/captain = captain_record?.resolve() || find_member(captain_mind?.resolve())
		if(!captain && is_acting_captain(acting_record?.resolve()))
			captain = acting_record.resolve()
		if(captain && captain != exclude)
			notify_member(captain, message, tablet_alert)
		return
	for(var/record_ref in assignments)
		if(assignments[record_ref] == role)
			var/datum/record/crew/record = crew_member(record_ref)
			if(record && record != exclude)
				notify_member(record, message, tablet_alert)

/datum/command_tablet_service/proc/transfer(datum/record/crew/member, role, list/params, bonus)
	var/account_id = params["account"]
	var/amount = command_tablet_number(params["amount"])
	var/comment = command_tablet_text(params["comment"], 240)
	var/request_id = command_tablet_text(params["requestId"], 80)
	if(!istext(account_id) || !can_spend(role, account_id))
		return "Списание с этого счёта недоступно."
	if(!amount || !length(comment) || !length(request_id))
		return "Укажите сумму и основание платежа."
	var/payment_key = "[REF(member)]/[request_id]"
	if(processed_payments[payment_key])
		return "Этот перевод уже проведён."
	var/datum/bank_account/department/source = SSeconomy.get_dep_account(account_id)
	if(!source?.has_money(amount))
		return "Недостаточно свободных средств."
	var/datum/bank_account/recipient
	var/datum/record/crew/target
	if(!bonus && params["targetType"] == "department")
		var/department = params["target"]
		if(istext(department))
			recipient = SSeconomy.get_dep_account(department)
	else
		target = crew_member(params["target"])
		if(!target || target == member || (bonus && !allows_employee(role, target)))
			return "Выберите допустимого получателя."
		recipient = member_account(target)
	if(!recipient || recipient == source)
		return "Счёт получателя недоступен."
	var/transfer_id = new_id()
	var/event = bonus ? "Премия" : "Перевод"
	var/actor_name = "[member.name] ([role_names[role]])"
	if(!recipient.transfer_money(source, amount, comment, event, actor_name, transfer_id))
		return "Платёж отклонён банком."
	processed_payments[payment_key] = transfer_id
	if(target)
		notify_member(target, "[event] от [source.account_holder]: [amount] кр. [comment]")
	else
		var/datum/bank_account/department/receiving_department = recipient
		var/receiving_role = receiving_department.department_id
		if(receiving_role == ACCOUNT_CIV)
			receiving_role = ACCOUNT_SRV
		notify_role(receiving_role == ACCOUNT_COM ? COMMAND_TABLET_CAPTAIN : receiving_role, "[event] от [source.account_holder]: [amount] кр. [comment]")
	return null
