/// Each template load owns a separate cabin and power grid.
/area/shuttle/overmap_ship/kleshch_combat_s
	name = "Клещ — рубка"
	requires_power = TRUE
	static_lighting = TRUE
	default_gravity = STANDARD_GRAVITY

/obj/item/circuitboard/computer/overmap_transponder/nt/kleshch_combat_s
	callsign = "Клещ"
	build_path = /obj/machinery/computer/overmap_transponder/kleshch_combat_s

/obj/machinery/computer/overmap_transponder/kleshch_combat_s
	circuit = /obj/item/circuitboard/computer/overmap_transponder/nt/kleshch_combat_s
