/// Each test uses a private remote room and restores the running map's overmap configuration.
/datum/unit_test/overmap_comms
	abstract_type = /datum/unit_test/overmap_comms
	var/list/original_overmap
	var/datum/turf_reservation/remote_room

/datum/unit_test/overmap_comms/New()
	. = ..()
	original_overmap = SSmapping.current_map.space_overmap
	SSmapping.current_map.space_overmap = original_overmap || list("station_id" = "unit_test")

/datum/unit_test/overmap_comms/Destroy()
	SSmapping.current_map.space_overmap = original_overmap
	. = ..()
	QDEL_NULL(remote_room)

/// Routing a copy must use its sender's original location and each recipient's current location.
/datum/unit_test/overmap_comms/message_delivery/Run()
	remote_room = SSmapping.request_turf_block_reservation(3, 3, 1, turf_type_override = /turf/open/indestructible)
	TEST_ASSERT_NOTNULL(remote_room, "The remote room must be available")
	var/turf/here = run_loc_floor_bottom_left
	var/turf/there = remote_room.bottom_left_turfs[1]
	var/obj/item/modular_computer/pda/sender = allocate(/obj/item/modular_computer/pda, here)
	var/obj/item/modular_computer/pda/local_tablet = allocate(/obj/item/modular_computer/pda, here)
	var/obj/item/modular_computer/pda/remote_tablet = allocate(/obj/item/modular_computer/pda, there)
	var/datum/computer_file/program/messenger/local_app = locate() in local_tablet.stored_files
	var/datum/computer_file/program/messenger/remote_app = locate() in remote_tablet.stored_files
	TEST_ASSERT_NOTNULL(local_app, "Local PDA must have Messenger installed")
	TEST_ASSERT_NOTNULL(remote_app, "Remote PDA must have Messenger installed")
	var/obj/machinery/requests_console/local_console = allocate(/obj/machinery/requests_console, here)
	var/obj/machinery/requests_console/remote_console = allocate(/obj/machinery/requests_console, there)
	local_console.department = "Test routing department"
	remote_console.department = local_console.department
	// Both recipients are deliberately on the same distribution list. The relay copies the signal after the sender moves.
	var/datum/signal/subspace/messaging/tablet_message/pda_message = allocate(/datum/signal/subspace/messaging/tablet_message, sender, list(
		"targets" = list(local_app, remote_app),
		"message" = "Original location",
		"fakename" = "Local dispatch",
		"fakejob" = "Dispatch",
		"automated" = TRUE,
	))
	var/datum/signal/subspace/messaging/rc/request = allocate(/datum/signal/subspace/messaging/rc, sender, list(
		"recipient_department" = local_console.department,
		"sender_department" = "Dispatch",
		"message" = "Local request",
		"priority" = REQ_NORMAL_MESSAGE_PRIORITY,
	))
	sender.forceMove(there)
	var/datum/signal/subspace/messaging/tablet_message/relayed_pda = pda_message.copy()
	var/datum/signal/subspace/messaging/rc/relayed_request = request.copy()
	relayed_pda.broadcast()
	relayed_request.broadcast()
	qdel(relayed_pda)
	qdel(relayed_request)
	TEST_ASSERT_EQUAL(length(local_app.saved_chats), 1, "The PDA at the original location must receive the message")
	TEST_ASSERT_EQUAL(length(remote_app.saved_chats), 0, "A remote PDA must not receive it after the sender moves")
	TEST_ASSERT_EQUAL(length(local_console.messages), 1, "The console at the original location must receive the request")
	TEST_ASSERT_EQUAL(length(remote_console.messages), 0, "A console in the same department at a different location must not receive it")

/// A laptop keeps its membership but cannot read or export the station channel after departure.
/datum/unit_test/overmap_comms/chat_history
	var/datum/ntnet_conversation/room

/datum/unit_test/overmap_comms/chat_history/Destroy()
	QDEL_NULL(room)
	return ..()

/datum/unit_test/overmap_comms/chat_history/Run()
	remote_room = SSmapping.request_turf_block_reservation(3, 3, 1, turf_type_override = /turf/open/indestructible)
	TEST_ASSERT_NOTNULL(remote_room, "Remote news room allocation failed")
	var/turf/remote_tile = remote_room.bottom_left_turfs[1]
	var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	var/turf/station = locate(remote_tile.x, remote_tile.y, station_levels[1])
	var/mob/living/carbon/human/crew = allocate(/mob/living/carbon/human/consistent, station)
	var/obj/item/modular_computer/laptop/tablet = allocate(/obj/item/modular_computer/laptop, crew)
	var/datum/computer_file/program/chatclient/chat = allocate(/datum/computer_file/program/chatclient)
	TEST_ASSERT(tablet.store_file(chat), "The laptop must run the chat client")
	var/datum/tgui/ui = allocate(/datum/tgui, crew, tablet, "NtosNetChat")
	ui.status = UI_INTERACTIVE

	room = chat.create_new_channel("Local test room")
	TEST_ASSERT_NOTNULL(room, "A docked laptop must be able to create chat channels")
	room.add_message("Station message", "Testsender")
	var/list/chat_data = chat.ui_data(crew)
	TEST_ASSERT(length(chat_data["messages"]), "Station history missing on a station laptop")
	crew.forceMove(remote_tile)
	chat_data = chat.ui_data(crew)
	TEST_ASSERT(!length(chat_data["messages"]) && isnull(chat_data["active_channel"]), "Laptop continued to expose station chat history in flight")
	chat.ui_act("PRG_savelog", list("log_name" = "forbidden"), ui)
	TEST_ASSERT_NULL(tablet.find_file_by_name("forbidden"), "A stale selection exported a remote room")
	crew.forceMove(station)
	chat.ui_act("PRG_savelog", list("log_name" = "returned"), ui)
	TEST_ASSERT_NOTNULL(tablet.find_file_by_name("returned"), "Returning to station must restore local chat access")

/// Releasing a room refunds every stake, even when the owner and bettors have already flown away.
/datum/unit_test/overmap_comms/bet_refund/Run()
	remote_room = SSmapping.request_turf_block_reservation(2, 2, 1, turf_type_override = /turf/open/indestructible)
	TEST_ASSERT_NOTNULL(remote_room, "The test needs an independent room.")
	var/turf/room_tile = remote_room.bottom_left_turfs[1]
	var/datum/computer_file/program/betting/host = make_terminal(room_tile, "Host")
	var/datum/computer_file/program/betting/first = make_terminal(room_tile, "First bettor")
	var/datum/computer_file/program/betting/second = make_terminal(room_tile, "Second bettor")
	var/datum/bank_account/first_account = first.computer.stored_id.registered_account
	var/datum/bank_account/second_account = second.computer.stored_id.registered_account
	var/list/poll = list("title" = "Room wager", "description" = "Next shift", "option1" = "Heads", "option2" = "Tails")
	use_app(host, "create_bet", poll)
	var/datum/active_bet/room_bet = host.created_bet
	TEST_ASSERT_NOTNULL(room_bet, "SpaceBet must open the room's bet.")
	use_app(first, "place_bet", list("bet_selected" = room_bet.name, "option_selected" = "Heads", "money_betting" = 35))
	use_app(second, "place_bet", list("bet_selected" = room_bet.name, "option_selected" = "Tails", "money_betting" = 25))
	use_app(host, "lock_betting", list("bet_selected" = room_bet.name))
	TEST_ASSERT(room_bet.locked && first_account.account_balance == 65 && second_account.account_balance == 75, "Lock a funded bet with two different participants.")

	for(var/datum/computer_file/program/betting/app as anything in list(host, first, second))
		var/mob/operator = app.computer.loc
		operator.forceMove(run_loc_floor_bottom_left)
	poll["title"] = "Outside wager"
	use_app(first, "create_bet", poll)
	var/datum/active_bet/outside_bet = first.created_bet
	TEST_ASSERT_NOTNULL(outside_bet, "The second region must have an independent bet.")
	use_app(second, "place_bet", list("bet_selected" = outside_bet.name, "option_selected" = "Heads", "money_betting" = 10))
	TEST_ASSERT_EQUAL(second_account.account_balance, 65, "The independent stake must be debited first.")
	QDEL_NULL(remote_room)
	TEST_ASSERT(QDELETED(room_bet) && !(room_bet in GLOB.active_bets) && isnull(host.created_bet), "Closing the room must close its poll and release the owner's app.")
	TEST_ASSERT_EQUAL(first_account.account_balance, 100, "The first bettor must receive the full original stake.")
	TEST_ASSERT_EQUAL(second_account.account_balance, 90, "Only the 25-credit stake in the released room should be returned.")
	TEST_ASSERT(outside_bet in GLOB.active_bets, "Closing a room must preserve the other network's poll.")
	poll["title"] = "New host wager"
	use_app(host, "create_bet", poll)
	TEST_ASSERT_NOTNULL(host.created_bet, "The original owner must be able to open a new poll elsewhere.")
	host.computer.remove_file(host)
	TEST_ASSERT(first_account.account_balance == 100 && second_account.account_balance == 90, "Deleting the original app must not pay a second refund.")
	use_app(first, "select_winner", list("bet_selected" = outside_bet.name, "winning_answer" = "Heads"))
	TEST_ASSERT_EQUAL(second_account.account_balance, 100, "The unaffected bet must still pay its winner normally.")

/datum/unit_test/overmap_comms/bet_refund/proc/make_terminal(turf/place, owner)
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent, place)
	var/obj/item/modular_computer/pda/tablet = allocate(/obj/item/modular_computer/pda, operator)
	var/datum/computer_file/program/betting/app = allocate(/datum/computer_file/program/betting)
	TEST_ASSERT(tablet.store_file(app), "The tablet must accept SpaceBet.")
	var/datum/bank_account/account = allocate(/datum/bank_account, owner, null, 1, FALSE)
	account.account_balance = 100
	var/obj/item/card/id/card = allocate(/obj/item/card/id/advanced, operator)
	card.set_account(account)
	tablet.insert_id(card)
	return app

/datum/unit_test/overmap_comms/bet_refund/proc/use_app(datum/computer_file/program/betting/app, action, list/params)
	var/datum/tgui/ui = allocate(/datum/tgui, app.computer.loc, app.computer, "NtosSpaceBetting")
	app.ui_act(action, params, ui)

/// A live broadcast can share the technical camera network while its player-written title is local.
/datum/unit_test/overmap_comms/broadcast_title/Run()
	remote_room = SSmapping.request_turf_block_reservation(3, 3, 1, turf_type_override = /turf/open/indestructible)
	TEST_ASSERT_NOTNULL(remote_room, "The test needs a separate audience.")
	var/turf/here = run_loc_floor_bottom_left
	var/turf/there = remote_room.bottom_left_turfs[1]
	TEST_ASSERT(!stationtrauma_comms_local(here, there) && stationtrauma_comms_in_range(here, there), "The rooms must have distinct local networks but share camera coverage.")
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human/consistent, here)
	var/obj/machinery/computer/security/telescreen/entertainment/home_screen = allocate(/obj/machinery/computer/security/telescreen/entertainment, here)
	var/obj/machinery/computer/security/telescreen/entertainment/away_screen = allocate(/obj/machinery/computer/security/telescreen/entertainment, there)
	var/obj/item/broadcast_camera/camera = allocate(/obj/item/broadcast_camera/cargo, host)
	camera.broadcast_name = "Named overmap programme"
	camera.attack_self(host)
	var/local_title = "LIVE: [camera.broadcast_name]"
	var/remote_title = "LIVE: [initial(camera.broadcast_name)]"
	TEST_ASSERT_EQUAL(camera_title(home_screen, host, camera.internal_camera), local_title, "Local viewers should see the advertised title.")
	TEST_ASSERT_EQUAL(camera_title(away_screen, null, camera.internal_camera), remote_title, "The remote monitor should list the same camera under its default label.")
	var/mob/living/carbon/human/remote_viewer = allocate(/mob/living/carbon/human/consistent, there)
	TEST_ASSERT_EQUAL(camera_title(home_screen, remote_viewer, camera.internal_camera), remote_title, "A remote operator must not read the local title through another monitor.")
	away_screen.active_camera = camera.internal_camera
	var/list/data = away_screen.ui_data(remote_viewer)
	TEST_ASSERT_EQUAL(data["activeCamera"]["name"], remote_title, "The currently selected channel must use the same label as the list.")
	host.forceMove(there)
	data = away_screen.ui_data(remote_viewer)
	TEST_ASSERT_EQUAL(data["activeCamera"]["name"], local_title, "The broadcaster has entered the viewer's network.")
	camera.on_deactivating()

/datum/unit_test/overmap_comms/broadcast_title/proc/camera_title(obj/machinery/computer/security/screen, mob/user, obj/machinery/camera/camera)
	var/list/data = screen.ui_static_data(user)
	for(var/list/entry as anything in data["cameras"])
		if(entry["ref"] == REF(camera))
			return entry["name"]
	return null
