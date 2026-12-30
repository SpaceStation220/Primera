/// Carrier compartments use separate APCs and atmospheric alarms.
/area/shuttle/overmap_ship/atlas
	name = "Атлас"
	requires_power = TRUE
	static_lighting = TRUE
	default_gravity = STANDARD_GRAVITY

/area/shuttle/overmap_ship/atlas/engineering
	name = "Атлас — Машинное отделение"

/area/shuttle/overmap_ship/atlas/docks
	name = "Атлас — Стыковочный отсек"

/area/shuttle/overmap_ship/atlas/crew
	name = "Атлас — Кают-компания"

/area/shuttle/overmap_ship/atlas/bridge
	name = "Атлас — Рубка"

/datum/roundstart_away_mission/atlas
	is_nt_patrol = TRUE
	name = "Патрульный авианосец НТ"
	map_path = "_maps/map_files/overmap_ships/atlas.dmm"
	ship_names = list("Атлас")
	commander_job = /datum/job/away_mission/nt_patrol_commander/atlas_commander
	briefing_type = /datum/memory/key/nt_patrol_orders/atlas
	crew_jobs = list(
		/datum/job/away_mission/nt_patrol_commander/atlas_commander,
		/datum/job/away_mission/nt_patrol_pilot/atlas_pilot,
		/datum/job/away_mission/nt_patrol_pilot/atlas_shuttle,
		/datum/job/away_mission/nt_patrol_engineer/atlas_engineer,
		/datum/job/away_mission/nt_patrol_medic/atlas_medic,
		/datum/job/away_mission/nt_patrol_officer/atlas_officer,
	)

/datum/job/away_mission/nt_patrol_commander/atlas_commander
	title = "Командир «Атласа» НТ"
	description = "Координирует экипаж и снабжение корабля."
	outfit = /datum/outfit/job/nt_patrol/commander/atlas_commander

/datum/outfit/job/nt_patrol/commander/atlas_commander
	name = /datum/job/away_mission/nt_patrol_commander/atlas_commander::title
	jobtype = /datum/job/away_mission/nt_patrol_commander/atlas_commander
	id_trim = /datum/id_trim/nt_patrol/armory/commander/atlas_commander

/datum/id_trim/nt_patrol/armory/commander/atlas_commander
	assignment = /datum/job/away_mission/nt_patrol_commander/atlas_commander::title

/obj/effect/landmark/away_mission/atlas_commander
	job_type = /datum/job/away_mission/nt_patrol_commander/atlas_commander

/datum/job/away_mission/nt_patrol_pilot/atlas_pilot
	title = "Пилот «Атласа» НТ"
	description = "Управляет авианосцем и отвечает за навигацию."
	outfit = /datum/outfit/job/nt_patrol/pilot/atlas_pilot
	supervisors = "командиром «Атласа» НТ"

/datum/outfit/job/nt_patrol/pilot/atlas_pilot
	name = /datum/job/away_mission/nt_patrol_pilot/atlas_pilot::title
	jobtype = /datum/job/away_mission/nt_patrol_pilot/atlas_pilot
	id_trim = /datum/id_trim/nt_patrol/pilot/atlas_pilot

/datum/id_trim/nt_patrol/pilot/atlas_pilot
	assignment = /datum/job/away_mission/nt_patrol_pilot/atlas_pilot::title

/obj/effect/landmark/away_mission/atlas_pilot
	job_type = /datum/job/away_mission/nt_patrol_pilot/atlas_pilot

/datum/job/away_mission/nt_patrol_pilot/atlas_shuttle
	title = "Пилот боевого челнока «Атласа» НТ"
	description = "Пилотирует один из двух боевых челноков «Клещ»."
	spawn_positions = 2
	total_positions = 2
	outfit = /datum/outfit/job/nt_patrol/pilot/atlas_shuttle
	supervisors = "командиром «Атласа» НТ"

/datum/outfit/job/nt_patrol/pilot/atlas_shuttle
	name = /datum/job/away_mission/nt_patrol_pilot/atlas_shuttle::title
	jobtype = /datum/job/away_mission/nt_patrol_pilot/atlas_shuttle
	id_trim = /datum/id_trim/nt_patrol/pilot/atlas_shuttle

/datum/id_trim/nt_patrol/pilot/atlas_shuttle
	assignment = /datum/job/away_mission/nt_patrol_pilot/atlas_shuttle::title

/obj/effect/landmark/away_mission/atlas_port
	job_type = /datum/job/away_mission/nt_patrol_pilot/atlas_shuttle

/obj/effect/landmark/away_mission/atlas_starboard
	job_type = /datum/job/away_mission/nt_patrol_pilot/atlas_shuttle

/datum/job/away_mission/nt_patrol_engineer/atlas_engineer
	title = "Бортинженер «Атласа» НТ"
	description = "Обслуживает двигатели, энергосеть и жизнеобеспечение."
	outfit = /datum/outfit/job/nt_patrol/engineer/atlas_engineer
	supervisors = "командиром «Атласа» НТ"

/datum/outfit/job/nt_patrol/engineer/atlas_engineer
	name = /datum/job/away_mission/nt_patrol_engineer/atlas_engineer::title
	jobtype = /datum/job/away_mission/nt_patrol_engineer/atlas_engineer
	id_trim = /datum/id_trim/nt_patrol/engineer/atlas_engineer

/datum/id_trim/nt_patrol/engineer/atlas_engineer
	assignment = /datum/job/away_mission/nt_patrol_engineer/atlas_engineer::title

/obj/effect/landmark/away_mission/atlas_engineer
	job_type = /datum/job/away_mission/nt_patrol_engineer/atlas_engineer

/datum/job/away_mission/nt_patrol_officer/atlas_officer
	title = "Офицер «Атласа» НТ"
	description = "Охраняет экипаж и подменяет пилотов носителя и подов."
	outfit = /datum/outfit/job/nt_patrol/atlas_officer
	supervisors = "командиром «Атласа» НТ"
	spawn_positions = 3
	total_positions = 3

/datum/outfit/job/nt_patrol/atlas_officer
	name = /datum/job/away_mission/nt_patrol_officer/atlas_officer::title
	jobtype = /datum/job/away_mission/nt_patrol_officer/atlas_officer
	id_trim = /datum/id_trim/nt_patrol/armory/atlas_officer

/datum/id_trim/nt_patrol/armory/atlas_officer
	assignment = /datum/job/away_mission/nt_patrol_officer/atlas_officer::title

/obj/effect/landmark/away_mission/atlas_officer
	job_type = /datum/job/away_mission/nt_patrol_officer/atlas_officer

/datum/job/away_mission/nt_patrol_medic/atlas_medic
	title = "Фельдшер «Атласа» НТ"
	description = "Оказывает помощь экипажу и поддерживает готовность медотсека."
	outfit = /datum/outfit/job/nt_patrol/medic/atlas_medic
	supervisors = "командиром «Атласа» НТ"

/datum/outfit/job/nt_patrol/medic/atlas_medic
	name = /datum/job/away_mission/nt_patrol_medic/atlas_medic::title
	jobtype = /datum/job/away_mission/nt_patrol_medic/atlas_medic
	id_trim = /datum/id_trim/nt_patrol/medic/atlas_medic

/datum/id_trim/nt_patrol/medic/atlas_medic
	assignment = /datum/job/away_mission/nt_patrol_medic/atlas_medic::title

/obj/effect/landmark/away_mission/atlas_medic
	job_type = /datum/job/away_mission/nt_patrol_medic/atlas_medic

/datum/memory/key/nt_patrol_orders/atlas/get_names()
	var/orders = "Патрулируйте сектор. Выполняйте приказы Центрального командования и обеспечивайте работу авианосца «Атлас» НТ."
	var/datum/job/job = memorizer_mind.assigned_role
	if(istype(job, /datum/job/away_mission/nt_patrol_commander/atlas_commander))
		orders += " Координируйте экипаж и выполнение задач корабля."
	return list(orders)

/datum/job/away_mission/nt_patrol_medic/atlas_medic/after_roundstart_spawn(mob/living/spawning, client/player_client)
	. = ..()
	prepare_atlas_for_crew(spawning)

/obj/docking_port/mobile/overmap_ship/atlas
	/// Only the first crew member starts the optional shuttle delivery.
	var/guests_requested = FALSE

/obj/docking_port/mobile/overmap_ship/atlas/Initialize(mapload, list/areas)
	. = ..()
	var/datum/overmap/sector/space/sector = SSovermap.get_sector(overmap_sector)
	if(!sector?.ready)
		return
	var/list/occupied = sector.taken_positions.Copy()
	for(var/datum/overmap/navigation/space/other as anything in sector.get_ship_navigations())
		occupied += list(list(other.motion.sector_x, other.motion.sector_y))
	var/gap = 2 * OVERMAP_SPACE_DOCK_RANGE
	// random_position may return its last rejected sample when the sector is crowded.
	for(var/attempt in 1 to 10)
		var/list/point = sector.random_position(1400, 1900, gap, reserve = FALSE)
		var/clear = TRUE
		for(var/datum/overmap/terrain/obstacle as anything in sector.contacts)
			if(!obstacle.blocking)
				continue
			var/list/nearest = obstacle.nearest(point[1], point[2])
			if((point[1] - nearest[1]) ** 2 + (point[2] - nearest[2]) ** 2 < OVERMAP_SPACE_DOCK_RANGE ** 2)
				clear = FALSE
				break
		if(!clear)
			continue
		for(var/list/taken as anything in occupied)
			if((point[1] - taken[1]) ** 2 + (point[2] - taken[2]) ** 2 < gap ** 2)
				clear = FALSE
				break
		if(clear)
			spawn_sector_x = point[1]
			spawn_sector_y = point[2]
			return

/datum/roundstart_away_mission/atlas/can_register_ship(obj/docking_port/mobile/overmap_ship/vessel)
	return ..() && (vessel.spawn_sector_x || vessel.spawn_sector_y)

/// The carrier must stay stationary until available guest gangways are deployed, before clients take control.
/proc/prepare_atlas_for_crew(mob/living/spawning)
	var/obj/docking_port/mobile/overmap_ship/atlas/carrier = spawning.mind?.away_mission_ship?.resolve()
	if(istype(carrier))
		carrier.prepare_ship()

/datum/job/away_mission/nt_patrol_commander/atlas_commander/after_roundstart_spawn(mob/living/spawning, client/player_client)
	. = ..()
	prepare_atlas_for_crew(spawning)

/datum/job/away_mission/nt_patrol_pilot/atlas_pilot/after_roundstart_spawn(mob/living/spawning, client/player_client)
	. = ..()
	prepare_atlas_for_crew(spawning)

/datum/job/away_mission/nt_patrol_pilot/atlas_shuttle/after_roundstart_spawn(mob/living/spawning, client/player_client)
	. = ..()
	prepare_atlas_for_crew(spawning)

/datum/job/away_mission/nt_patrol_engineer/atlas_engineer/after_roundstart_spawn(mob/living/spawning, client/player_client)
	. = ..()
	prepare_atlas_for_crew(spawning)

/datum/job/away_mission/nt_patrol_officer/atlas_officer/after_roundstart_spawn(mob/living/spawning, client/player_client)
	. = ..()
	prepare_atlas_for_crew(spawning)

/obj/docking_port/mobile/overmap_ship/atlas/record_away_crew(datum/mind/crew_mind)
	. = ..()
	// A latejoin launch still owns the loader until this claim returns.
	if(SSticker.IsRoundInProgress() && !guests_requested)
		INVOKE_ASYNC(src, PROC_REF(prepare_ship))

/// Couple the mapped bottles only after the ship reaches its initial berth.
/obj/docking_port/mobile/overmap_ship/atlas/proc/connect_canisters(obj/docking_port/mobile/overmap_ship/ship)
	for(var/area/room as anything in ship.shuttle_areas)
		for(var/obj/machinery/portable_atmospherics/canister/bottle in room)
			if(!ship.is_in_shuttle_bounds(bottle))
				continue
			var/obj/machinery/atmospherics/components/unary/portables_connector/port = locate() in get_turf(bottle)
			if(!port && istype(room, /area/shuttle/overmap_ship/atlas/docks))
				continue
			if(!port || !port.parents[1] || (bottle.connected_port != port && !bottle.connect(port)))
				log_world("ATLAS_FAILED: canister connection on [ship.shuttle_id] at [bottle.x],[bottle.y],[bottle.z].")
				return FALSE
	return TRUE

/obj/docking_port/mobile/overmap_ship/atlas/proc/prepare_ship()
	if(guests_requested)
		return
	guests_requested = TRUE
	UNTIL(!SSovermap.is_loading_ship())
	if(QDELETED(src) || !length(away_crew))
		return
	var/obj/docking_port/mobile/overmap_ship/vessel = src
	var/datum/overmap/navigation/space/host = vessel?.get_navigation()
	if(!vessel?.overmap_ship?.is_registered() || !host || host.docked || length(host.carrier_docks) != 2)
		log_world("ATLAS_FAILED: carrier or its two docks did not register.")
		return
	if(!connect_canisters(vessel))
		return
	var/datum/overmap/sector/space/home = host.sector
	var/guest_map_path = "_maps/map_files/overmap_ships/kleshch_combat_s.dmm"
	var/guest_count = fexists(guest_map_path) ? 2 : 0
	if(!guest_count)
		log_world("ATLAS: optional Combat-S template not installed; leaving both berths empty.")
	var/loaded_guest_count = 0
	for(var/index in 1 to guest_count)
		var/obj/docking_port/mobile/overmap_ship/guest = SSovermap.create_ship_from_template(
			guest_map_path,
			attach_to_sector = TRUE,
			place_ship = CALLBACK(src, PROC_REF(dock_guest), index),
			destination_sector_id = home.id,
		)
		var/datum/overmap/navigation/space/pilot = guest?.get_navigation()
		var/obj/docking_port/stationary/overmap_site/standard/berth = guest?.get_docked()
		if(!guest?.overmap_ship?.is_registered() || pilot?.carrier_host() != host || pilot.docked?.id != "atlas_s[index]" || !istype(berth) || berth.ship != guest || length(berth.gangways) != 1)
			log_world("ATLAS_FAILED: guest [index] did not reach atlas_s[index] with a deployed gangway.")
			return
		if(!connect_canisters(guest))
			return
		loaded_guest_count++
		log_world("ATLAS_GUEST_READY: [guest.shuttle_id] at [pilot.docked.id].")
	var/datum/overmap/site/space/docking_target/traffic = home.sites["traffic:carrier:[vessel.shuttle_id]"]
	if(traffic?.host != host || length(traffic.docking_service?.berths) != 2 || length(host.carrier_tree()) != 1 + loaded_guest_count)
		log_world("ATLAS_FAILED: incomplete carrier assembly.")
		return
	// Retain the solo dispatcher's native response for return trips.
	traffic.docking_service.automatic = TRUE

/// Place the guest within docking range before the ordinary starting-berth checks.
/obj/docking_port/mobile/overmap_ship/atlas/proc/dock_guest(index, obj/docking_port/mobile/overmap_ship/guest)
	var/datum/overmap/navigation/space/host = get_navigation()
	var/datum/overmap/navigation/space/pilot = guest.overmap_ship?.navigation
	var/datum/overmap/site/space/site = host?.sites["atlas_s[index]"]
	if(!host || !pilot || site?.host != host || pilot.sector != host.sector)
		log_world("ATLAS_FAILED: guest [index] host or berth mismatch.")
		return FALSE
	guest.initial_docking_site_id = site.id
	// Registration owns the internal ID. Only the removable board advertises the berth number.
	for(var/obj/machinery/computer/overmap_transponder/transponder as anything in guest.transponders)
		var/obj/item/circuitboard/computer/overmap_transponder/board = transponder.circuit
		if(istype(board) && board.loc == transponder)
			guest.name = board.callsign
			board.callsign = "[guest.name]-[index]"
	if(!pilot.sector.place_ship(pilot, site.sector_x, site.sector_y, pilot.motion.heading))
		log_world("ATLAS_FAILED: guest [index] placement rejected.")
		return FALSE
	pilot.encounter_x = pilot.motion.sector_x
	pilot.encounter_y = pilot.motion.sector_y
	. = pilot.place_starting_dock()
	if(!.)
		log_world("ATLAS_FAILED: [guest.shuttle_id] at [site.id]: [pilot.status]")

/obj/item/circuitboard/computer/overmap_transponder/nt/atlas
	callsign = "Атлас"
	build_path = /obj/machinery/computer/overmap_transponder/atlas

/obj/machinery/computer/overmap_transponder/atlas
	circuit = /obj/item/circuitboard/computer/overmap_transponder/nt/atlas
