/** Powered hull compartments for Ontos S. */
/area/shuttle/overmap_ship/ontos_s
	name = "Ontos S"
	requires_power = TRUE

/area/shuttle/overmap_ship/ontos_s/bridge
	name = "Ontos S: рубка"

/area/shuttle/overmap_ship/ontos_s/cargo
	name = "Ontos S: грузовой отсек"

/area/shuttle/overmap_ship/ontos_s/crew
	name = "Ontos S: жилой отсек"

/obj/docking_port/mobile/overmap_ship/ontos_s
	name = "Ontos S"
	shuttle_id = "overmap_ontos_s"
	area_type = /area/shuttle/overmap_ship/ontos_s
	ship_class = OVERMAP_SHIP_SMALL

/** Registration stored on the removable transponder board. */
/obj/item/circuitboard/computer/overmap_transponder/ontos_s
	registration_faction = "Независимые"
	callsign = "Ontos S"

/obj/machinery/computer/overmap_transponder/ontos_s
	circuit = /obj/item/circuitboard/computer/overmap_transponder/ontos_s

/** These named variants retain the standard engine behavior. */
/obj/machinery/power/shuttle_engine/propulsion/ontos_s
	name = "маршевый двигатель Ontos S"

/obj/machinery/overmap_bluespace_drive/ontos_s
	name = "блюспейс-двигатель Ontos S"

/obj/machinery/ship_engine/thruster/ontos_s
	name = "маневровый двигатель Ontos S"

MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/ship_engine/thruster/ontos_s, APC_PIXEL_OFFSET)
