/area/shuttle/overmap_ship/phenomenal
	name = "Phenomenal"
	requires_power = TRUE

/area/shuttle/overmap_ship/phenomenal/cargo
	name = "Phenomenal: Грузовой отсек"
	icon_state = "cargo_bay"

/area/shuttle/overmap_ship/phenomenal/medical
	name = "Phenomenal: Медотсек"
	icon_state = "medbay"

/area/shuttle/overmap_ship/phenomenal/hall
	name = "Phenomenal: Общий зал"
	icon_state = "hall"

/area/shuttle/overmap_ship/phenomenal/bridge
	name = "Phenomenal: Мостик"
	icon_state = "bridge"

/area/shuttle/overmap_ship/phenomenal/engineering
	name = "Phenomenal: Пост управления реактором"
	icon_state = "engine_control"

/area/shuttle/overmap_ship/phenomenal/reactor
	name = "Phenomenal: Реакторная"
	icon_state = "engine"

/obj/item/circuitboard/computer/overmap_transponder/phenomenal
	registration_faction = "Независимые"
	callsign = "Phenomenal"
	build_path = /obj/machinery/computer/overmap_transponder/phenomenal

/obj/machinery/computer/overmap_transponder/phenomenal
	circuit = /obj/item/circuitboard/computer/overmap_transponder/phenomenal
