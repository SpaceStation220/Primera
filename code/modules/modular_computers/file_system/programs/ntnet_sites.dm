#define NTNET_SITE_LIMIT 100
#define NTNET_SITE_CREATION_LIMIT 300
#define NTNET_OWNER_SITE_LIMIT 3
#define NTNET_SITE_BLOCK_LIMIT 40
#define NTNET_SITE_BLOCK_LENGTH 1500
#define NTNET_SITE_CONTENT_LENGTH 12000
#define NTNET_SITE_UPLOAD_MAX_PARTS 64
#define NTNET_SITE_UPLOAD_MAX_PART_BYTES 8192
#define NTNET_SITE_UPLOAD_MAX_BYTES 128000
#define NTNET_SITE_UPLOAD_TIMEOUT (120 SECONDS)

/datum/ntnet_site
	/// Unique within the round, even if an address is reused.
	var/id
	var/address
	var/datum/weakref/owner
	var/owner_name
	/// A validated snapshot; only replaced, never edited in place.
	var/list/draft
	/// Independent snapshot visible to readers, or null when unpublished.
	var/list/published
	var/revision = 1
	var/published_revision = 0
	var/created_at
	var/published_at
	var/next_edit = 0
	var/next_publish = 0

/datum/ntnet_site/New(site_id, site_address, mob/living/user, list/initial_draft)
	. = ..()
	id = site_id
	address = site_address
	owner = WEAKREF(user.mind)
	owner_name = user.real_name
	draft = initial_draft
	created_at = world.time

/datum/ntnet_site/proc/is_owner(mob/living/user)
	return isliving(user) && user.client && user.mind && user.mind.current == user && owner.resolve() == user.mind

/datum/ntnet_site/proc/metadata(list/snapshot)
	return list(
		"id" = id,
		"address" = address,
		"title" = snapshot["title"],
		"category" = snapshot["category"],
		"owner" = owner_name,
		"published" = !isnull(published),
		"revision" = snapshot == published ? published_revision : revision,
	)

/datum/controller/subsystem/modular_computers/proc/ntnet_site_categories()
	return list("Заведения", "Торговля", "Новости", "Личные страницы", "Объявления", "Развлечения", "Прочее")

/datum/controller/subsystem/modular_computers/proc/ntnet_site_address(value)
	if(!istext(value) || length(value) > 40)
		return null
	var/address = lowertext(trim(value))
	if(copytext(address, 1, 9) == "ntnet://")
		address = copytext(address, 9)
	var/static/regex/address_pattern = regex(@"^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$")
	if(!address_pattern.Find(address) || length(address) < 3 || length(address) > 32)
		return null
	return address

/datum/controller/subsystem/modular_computers/proc/ntnet_site_snapshot(title, category, list/blocks)
	if(!istext(title) || length(title) > 256 || !istext(category) || !(category in ntnet_site_categories()))
		return null
	var/static/regex/title_control = regex(@"[\x00-\x1F\x7F]")
	var/static/regex/block_control = regex(@"[\x00-\x08\x0B-\x1F\x7F]")
	var/static/regex/format_invalid = regex(@"[^0-9a-f]")
	if(title_control.Find(title))
		return null
	title = trim(title)
	if(!length(title) || length_char(title) > 64 || !islist(blocks) || length(blocks) > NTNET_SITE_BLOCK_LIMIT)
		return null
	var/list/clean_blocks = list()
	var/total_length = 0
	for(var/index = 1; index <= length(blocks); index++)
		var/list/block = blocks[index]
		if(!islist(block) || length(block) < 2 || length(block) > 6)
			return null
		var/block_type = block["type"]
		var/block_text = block["text"]
		if(!istext(block_type) || !(block_type in list("h1", "h2", "p", "list", "hr", "price", "table", "info", "quote", "spacer")))
			return null
		if(!istext(block_text) || length(block_text) > NTNET_SITE_BLOCK_LENGTH * 4 || length_char(block_text) > NTNET_SITE_BLOCK_LENGTH || block_control.Find(block_text))
			return null
		var/list/clean_block = list("type" = block_type, "text" = block_text)
		var/extra_length = 0
		for(var/field in block)
			if(!istext(field))
				return null
			if(field == "type" || field == "text")
				continue
			var/value = block[field]
			if(!istext(value) || length(value) > (field == "format" ? NTNET_SITE_BLOCK_LENGTH : 400))
				return null
			switch(field)
				if("align")
					if(!(block_type in list("h1", "h2", "p", "info", "quote")) || !(value in list("left", "center", "right")))
						return null
				if("listStyle")
					if(block_type != "list" || !(value in list("bullet", "number")))
						return null
				if("header")
					if(block_type != "table" || !(value in list("show", "hide")))
						return null
				if("variant")
					if(block_type != "info" || !(value in list("info", "success", "warning", "important")))
						return null
				if("author")
					if(block_type != "quote" || length_char(value) > 100 || title_control.Find(value))
						return null
					extra_length += length_char(value)
				if("infoTitle")
					if(block_type != "info" || length_char(value) > 100 || title_control.Find(value))
						return null
					extra_length += length_char(value)
				if("format")
					// The mask has one ASCII hex digit per Unicode character of the text.
					if(!(block_type in list("h1", "h2", "p", "list", "price", "table", "info", "quote")) || !length(value) || length(value) != length_char(block_text) || format_invalid.Find(value))
						return null
				if("spacing")
					if(block_type != "spacer" || !(value in list("small", "medium", "large")))
						return null
				else
					return null
			clean_block[field] = value
		if(block_type == "hr" || block_type == "spacer")
			block_text = ""
		if(block_type == "price" && length(block_text))
			var/list/rows = splittext(block_text, "\n")
			if(length(rows) > 20)
				return null
			for(var/row in rows)
				var/list/columns = splittext(row, "\t")
				if(length(columns) != 2 || length_char(columns[1]) > 100 || length_char(columns[2]) > 40)
					return null
		if(block_type == "table")
			var/list/rows = splittext(block_text, "\n")
			if(!length(rows) || length(rows) > 21)
				return null
			var/column_count = 0
			for(var/row in rows)
				var/list/columns = splittext(row, "\t")
				if(!column_count)
					column_count = length(columns)
					if(column_count < 2 || column_count > 4)
						return null
				if(length(columns) != column_count)
					return null
				for(var/cell in columns)
					if(length_char(cell) > 100)
						return null
		var/block_length = length_char(block_text) + extra_length
		if(block_length > NTNET_SITE_BLOCK_LENGTH)
			return null
		total_length += block_length
		if(total_length > NTNET_SITE_CONTENT_LENGTH)
			return null
		clean_block["text"] = block_text
		clean_blocks += list(clean_block)
	return list("title" = title, "category" = category, "blocks" = clean_blocks)

/// Copy a validated snapshot while preserving the ordered, non-associative block list.
/datum/controller/subsystem/modular_computers/proc/ntnet_copy_site_snapshot(list/snapshot)
	var/list/copied_blocks = list()
	var/list/source_blocks = snapshot["blocks"]
	for(var/index = 1; index <= length(source_blocks); index++)
		var/list/block = source_blocks[index]
		copied_blocks += list(block.Copy())
	return list("title" = snapshot["title"], "category" = snapshot["category"], "blocks" = copied_blocks)

/datum/controller/subsystem/modular_computers/proc/ntnet_create_site(mob/living/user, address, title, category)
	if(!isliving(user) || !user.client || !user.mind || user.mind.current != user)
		return "Не удалось определить владельца."
	address = ntnet_site_address(address)
	if(!address)
		return "Адрес: 3–32 латинские буквы, цифры или дефисы (не по краям)."
	if(ntnet_sites[address])
		return "Этот адрес уже занят."
	if(length(ntnet_sites) >= NTNET_SITE_LIMIT || ntnet_site_sequence >= NTNET_SITE_CREATION_LIMIT)
		return "Достигнут лимит сайтов на смену."
	var/datum/weakref/owner = WEAKREF(user.mind)
	if(world.time < ntnet_site_creation_cooldowns[owner])
		return "Подождите перед созданием следующего сайта."
	var/count = 0
	for(var/site_address in ntnet_sites)
		var/datum/ntnet_site/site = ntnet_sites[site_address]
		if(site.owner.resolve() == user.mind)
			count++
	if(count >= NTNET_OWNER_SITE_LIMIT)
		return "У одного персонажа может быть не более трёх сайтов."
	var/list/snapshot = ntnet_site_snapshot(title, category, list())
	if(!snapshot)
		return "Некорректное название или категория."
	ntnet_site_sequence++
	ntnet_sites[address] = new /datum/ntnet_site(ntnet_site_sequence, address, user, snapshot)
	ntnet_site_creation_cooldowns[owner] = world.time + 10 SECONDS
	log_game("[key_name(user)] created NTnet site [address] (id [ntnet_site_sequence]).")
	return null

/datum/computer_file/program/ntnet_web
	program_flags = PROGRAM_ON_NTNET_STORE | PROGRAM_REQUIRES_NTNET
	downloader_category = PROGRAM_CATEGORY_SERVICE
	program_open_overlay = "text"
	/// Feedback from the last operation on this device. No private content.
	var/feedback

/datum/computer_file/program/ntnet_web/proc/connected()
	return computer && computer.active_program == src && computer.get_ntnet_status()

/datum/computer_file/program/ntnet_web/explorer
	filename = "ntnet_explorer"
	filedesc = "NTnet Explorer"
	extended_desc = "Каталог и просмотр сайтов станционной сети NTnet."
	size = 4
	tgui_id = "NtosNTnetExplorer"
	program_icon = FA_ICON_GLOBE
	var/opened_address
	var/list/history = list()

/datum/computer_file/program/ntnet_web/explorer/ui_data(mob/user)
	var/list/data = list("connected" = !!connected(), "feedback" = feedback, "catalog" = list(), "categories" = SSmodular_computers.ntnet_site_categories(), "address" = opened_address, "canBack" = !!length(history), "page" = null)
	if(!connected())
		return data
	if(opened_address)
		var/datum/ntnet_site/site = SSmodular_computers.ntnet_sites[opened_address]
		if(site?.published)
			var/list/page = site.metadata(site.published)
			page["blocks"] = site.published["blocks"]
			data["page"] = page
		return data
	var/list/catalog = list()
	for(var/address in SSmodular_computers.ntnet_sites)
		var/datum/ntnet_site/site = SSmodular_computers.ntnet_sites[address]
		if(site.published)
			catalog += list(site.metadata(site.published))
	data["catalog"] = catalog
	return data

/datum/computer_file/program/ntnet_web/explorer/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || !connected())
		return
	switch(action)
		if("web_open")
			var/address = SSmodular_computers.ntnet_site_address(params["address"])
			if(!address)
				feedback = "Некорректный адрес."
				return TRUE
			feedback = null
			if(opened_address != address)
				history += (opened_address || "")
				if(length(history) > 20)
					history.Cut(1, 2)
				opened_address = address
			return TRUE
		if("web_home")
			opened_address = null
			history.Cut()
			feedback = null
			return TRUE
		if("web_back")
			if(length(history))
				opened_address = history[length(history)] || null
				history.Cut(length(history))
			feedback = null
			return TRUE
		if("web_refresh")
			feedback = null
			return TRUE

/// A bounded, private staging buffer. Nothing is written to a site until commit.
/datum/ntnet_site_upload
	var/id
	var/datum/weakref/user_ref
	var/datum/weakref/window_ref
	var/operation
	var/address
	var/site_id
	var/revision
	var/count
	var/next = 0
	var/bytes = 0
	var/deadline
	var/state = "receiving"
	var/error
	var/list/parts = list()

/datum/ntnet_site_upload/proc/fail(message)
	state = "error"
	error = message
	parts.Cut()
	bytes = 0

/datum/ntnet_site_upload/proc/accept_part(index, part)
	if(state != "receiving")
		return FALSE
	if(!isnum(index) || index != round(index) || index < 0 || index >= count || !istext(part) || !length(part) || length(part) > NTNET_SITE_UPLOAD_MAX_PART_BYTES)
		fail("Некорректная часть документа NTnet.")
		return FALSE
	if(index < next)
		// An identical duplicate is harmless; a conflicting duplicate is not.
		if(parts[index + 1] == part)
			return TRUE
		fail("Повторная часть документа отличается от полученной.")
		return FALSE
	if(index != next || bytes + length(part) > NTNET_SITE_UPLOAD_MAX_BYTES)
		fail("Нарушен порядок частей или превышен лимит передачи NTnet.")
		return FALSE
	parts += part
	bytes += length(part)
	next++
	return TRUE

/datum/ntnet_site_upload/proc/decode_document()
	if(state != "receiving" || next != count || length(parts) != count)
		return null
	var/list/document
	try
		document = json_decode(jointext(parts, ""))
	catch
		return null
	if(!islist(document) || length(document) != 3 || !istext(document["title"]) || !istext(document["category"]) || !islist(document["blocks"]))
		return null
	return document

/datum/ntnet_site_upload/proc/status_data()
	return list("id" = id, "next" = next, "state" = state, "error" = error)

/datum/computer_file/program/ntnet_web/studio
	filename = "ntnet_studio"
	filedesc = "NTnet Studio"
	extended_desc = "Создание и публикация сайтов в станционной сети NTnet."
	size = 8
	can_run_on_flags = PROGRAM_CONSOLE | PROGRAM_LAPTOP
	tgui_id = "NtosNTnetStudio"
	program_icon = FA_ICON_EDIT
	var/selected_address
	var/datum/ntnet_site_upload/site_upload

/datum/computer_file/program/ntnet_web/studio/Destroy()
	QDEL_NULL(site_upload)
	return ..()

/datum/computer_file/program/ntnet_web/studio/proc/expire_site_upload(upload_id)
	if(site_upload?.id == upload_id && site_upload.state == "receiving" && world.time >= site_upload.deadline)
		site_upload.fail("Истекло время передачи документа NTnet.")

/datum/computer_file/program/ntnet_web/studio/proc/check_site_upload(mob/living/user)
	var/datum/ntnet_site/site = SSmodular_computers.ntnet_sites[site_upload.address]
	if(!site || !site.is_owner(user) || site.id != site_upload.site_id || selected_address != site_upload.address)
		site_upload.fail("Сайт недоступен. Передача отменена.")
		return FALSE
	if(site.revision != site_upload.revision)
		site_upload.fail("Версия изменилась во время передачи. Локальный документ не сохранён.")
		return FALSE
	return TRUE

/datum/computer_file/program/ntnet_web/studio/proc/receive_site_upload(action, list/params, datum/tgui/ui, mob/living/user)
	var/upload_id = params["upload_id"]
	var/static/regex/upload_id_pattern = regex(@"^[a-z0-9-]{1,64}$")
	if(!istext(upload_id) || length(upload_id) > 64 || !upload_id_pattern.Find(upload_id))
		return TRUE
	if(site_upload)
		expire_site_upload(site_upload.id)
	if(action == "site_upload_begin")
		if(site_upload?.id == upload_id)
			return TRUE // Do not restart or replay an existing transaction.
		if(site_upload?.state == "receiving" && site_upload.window_ref.resolve() && site_upload.window_ref.resolve() != ui)
			feedback = "На этом устройстве уже передаётся документ."
			return TRUE
		QDEL_NULL(site_upload)
		site_upload = new /datum/ntnet_site_upload
		site_upload.id = upload_id
		site_upload.user_ref = WEAKREF(user)
		site_upload.window_ref = WEAKREF(ui)
		site_upload.operation = params["operation"]
		site_upload.address = SSmodular_computers.ntnet_site_address(params["address"])
		site_upload.site_id = params["id"]
		site_upload.revision = params["revision"]
		site_upload.count = params["count"]
		var/count = site_upload.count
		if(!istext(site_upload.operation) || !(site_upload.operation in list("site_save", "site_publish")) || !site_upload.address || !isnum(site_upload.site_id) || !isnum(site_upload.revision) || !isnum(count) || count != round(count) || count < 1 || count > NTNET_SITE_UPLOAD_MAX_PARTS)
			site_upload.fail("Некорректные параметры передачи NTnet.")
			return TRUE
		if(!check_site_upload(user))
			return TRUE
		feedback = null
		site_upload.deadline = world.time + NTNET_SITE_UPLOAD_TIMEOUT
		addtimer(CALLBACK(src, PROC_REF(expire_site_upload), upload_id), NTNET_SITE_UPLOAD_TIMEOUT)
		return TRUE
	if(site_upload?.id != upload_id || site_upload.user_ref.resolve() != user || site_upload.window_ref.resolve() != ui || site_upload.state != "receiving")
		return TRUE
	if(action == "site_upload_cancel")
		site_upload.fail("Передача отменена.")
		return TRUE
	if(!check_site_upload(user))
		return TRUE
	if(action == "site_upload_part")
		site_upload.accept_part(params["index"], params["part"])
		return TRUE
	if(action != "site_upload_commit")
		return TRUE
	var/list/document = site_upload.decode_document()
	if(!document)
		site_upload.fail("Документ получен не полностью или содержит некорректный JSON.")
		return TRUE
	document["address"] = site_upload.address
	document["id"] = site_upload.site_id
	document["revision"] = site_upload.revision
	// Use the original save/publish path, including all validation and cooldowns.
	perform_site_action(site_upload.operation, document, user)
	var/datum/ntnet_site/site = SSmodular_computers.ntnet_sites[site_upload.address]
	if(site?.id == site_upload.site_id && site.revision == site_upload.revision + 1)
		site_upload.state = "complete"
		site_upload.parts.Cut()
		site_upload.bytes = 0
	else
		site_upload.fail(feedback ? feedback : "Сервер отклонил документ NTnet.")
	return TRUE

/datum/computer_file/program/ntnet_web/studio/ui_data(mob/user)
	var/list/data = list("connected" = !!connected(), "feedback" = feedback, "sites" = list(), "categories" = SSmodular_computers.ntnet_site_categories(), "authenticated" = FALSE, "selected" = null)
	if(!connected() || !isliving(user) || !user.client || !user.mind || user.mind.current != user)
		return data
	data["authenticated"] = TRUE
	if(site_upload && site_upload.user_ref.resolve() == user)
		expire_site_upload(site_upload.id)
		data["siteUpload"] = site_upload.status_data()
	else
		data["siteUpload"] = null
	var/list/owned = list()
	for(var/address in SSmodular_computers.ntnet_sites)
		var/datum/ntnet_site/site = SSmodular_computers.ntnet_sites[address]
		if(!site.is_owner(user))
			continue
		owned += list(site.metadata(site.draft))
		if(address == selected_address)
			var/list/selected = site.metadata(site.draft)
			selected["blocks"] = site.draft["blocks"]
			data["selected"] = selected
	data["sites"] = owned
	return data

/datum/computer_file/program/ntnet_web/studio/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || !connected())
		return
	var/mob/living/user = ui.user
	if(!isliving(user) || !user.client || !user.mind || user.mind.current != user)
		return
	if(action in list("site_upload_begin", "site_upload_part", "site_upload_commit", "site_upload_cancel"))
		return receive_site_upload(action, params, ui, user)
	return perform_site_action(action, params, user)

/datum/computer_file/program/ntnet_web/studio/proc/perform_site_action(action, list/params, mob/living/user)
	if(action == "site_create")
		feedback = SSmodular_computers.ntnet_create_site(user, params["address"], params["title"], params["category"])
		if(!feedback)
			selected_address = SSmodular_computers.ntnet_site_address(params["address"])
			feedback = "Сайт создан. Сохраните или опубликуйте содержимое."
		return TRUE
	if(action == "site_home")
		selected_address = null
		feedback = null
		return TRUE
	if(!(action in list("site_select", "site_save", "site_publish", "site_unpublish", "site_delete")))
		return
	var/address = SSmodular_computers.ntnet_site_address(params["address"])
	if(!address)
		feedback = "Некорректный адрес."
		return TRUE
	var/datum/ntnet_site/site = SSmodular_computers.ntnet_sites[address]
	if(!site || !site.is_owner(user) || params["id"] != site.id)
		feedback = "Сайт недоступен или принадлежит другому персонажу."
		return TRUE
	if(action == "site_select")
		selected_address = address
		feedback = null
		return TRUE
	if(params["revision"] != site.revision)
		feedback = "Версия изменилась. Откройте актуальный черновик."
		return TRUE
	if(world.time < site.next_edit)
		feedback = "Подождите секунду перед следующим изменением."
		return TRUE
	if(action == "site_delete")
		SSmodular_computers.ntnet_sites.Remove(address)
		log_game("[key_name(user)] deleted NTnet site [address] (id [site.id]).")
		qdel(site)
		selected_address = null
		feedback = "Сайт удалён."
		return TRUE
	if(action == "site_unpublish")
		site.published = null
		site.revision++
		site.next_edit = world.time + 1 SECONDS
		log_game("[key_name(user)] unpublished NTnet site [address] (id [site.id]).")
		feedback = "Сайт снят с публикации."
		return TRUE
	if(action == "site_publish" && world.time < site.next_publish)
		feedback = "Публиковать обновления можно раз в 10 секунд."
		return TRUE
	var/list/snapshot = SSmodular_computers.ntnet_site_snapshot(params["title"], params["category"], params["blocks"])
	if(!snapshot)
		feedback = "Некорректное содержимое или превышен лимит страницы."
		return TRUE
	site.draft = snapshot
	site.revision++
	site.next_edit = world.time + 1 SECONDS
	if(action == "site_publish")
		site.published = SSmodular_computers.ntnet_copy_site_snapshot(snapshot)
		site.published_revision = site.revision
		site.published_at = world.time
		site.next_publish = world.time + 10 SECONDS
		log_game("[key_name(user)] published NTnet site [address] (id [site.id], revision [site.revision]).")
		feedback = "Сайт опубликован."
	else
		log_game("[key_name(user)] saved NTnet draft [address] (id [site.id], revision [site.revision]).")
		feedback = "Черновик сохранён. Публичная версия не изменена."
	return TRUE

#undef NTNET_SITE_LIMIT
#undef NTNET_SITE_CREATION_LIMIT
#undef NTNET_OWNER_SITE_LIMIT
#undef NTNET_SITE_BLOCK_LIMIT
#undef NTNET_SITE_BLOCK_LENGTH
#undef NTNET_SITE_CONTENT_LENGTH

#undef NTNET_SITE_UPLOAD_MAX_PARTS
#undef NTNET_SITE_UPLOAD_MAX_PART_BYTES
#undef NTNET_SITE_UPLOAD_MAX_BYTES
#undef NTNET_SITE_UPLOAD_TIMEOUT
