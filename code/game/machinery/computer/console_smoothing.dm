/// Join the shared smoothing group only when the placed machine uses the matching donor housing.
/obj/machinery/proc/enable_console_smoothing(housing_icon = 'icons/obj/machines/computer.dmi', housing_state = "computer")
	if(icon != housing_icon || icon_state != housing_state)
		return
	base_icon_state = housing_state
	smoothing_flags |= SMOOTH_BITMASK_CARDINALS | SMOOTH_PROC_FILTER
	set_smoothing_groups(SMOOTH_GROUP_CONSOLES)
	set_can_smooth_with(SMOOTH_GROUP_CONSOLES)
	// The map preview generator captures these machines before the first smoothing pass.
	if(!generate_map_preview)
		set_smoothed_icon_state(NONE)
	RegisterSignals(src, list(COMSIG_ATOM_POST_DIR_CHANGE, COMSIG_MOVABLE_SET_ANCHORED), PROC_REF(queue_console_smoothing))
	RegisterSignal(src, COMSIG_MOVABLE_MOVED, PROC_REF(on_console_moved))
	RegisterSignal(src, COMSIG_QDELETING, PROC_REF(on_console_removed))
	var/static/list/loc_connections = list(COMSIG_TURF_AREA_CHANGED = PROC_REF(queue_console_smoothing))
	AddElement(/datum/element/connect_loc, loc_connections)
	queue_console_smoothing()

/obj/machinery/proc/queue_console_smoothing()
	SIGNAL_HANDLER
	if(isturf(loc))
		QUEUE_SMOOTH(src)
		QUEUE_SMOOTH_NEIGHBORS(src)

/obj/machinery/proc/on_console_moved(datum/source, atom/old_loc)
	SIGNAL_HANDLER
	if(isturf(old_loc))
		QUEUE_SMOOTH_NEIGHBORS(old_loc)
	if(isturf(loc))
		queue_console_smoothing()
	else
		// Smoothing cannot process an atom in nullspace or inside a container.
		if(smoothing_flags & SMOOTH_QUEUED)
			SSicon_smooth.remove_from_queues(src)
		set_smoothed_icon_state(NONE)
		update_appearance(UPDATE_OVERLAYS)

/obj/machinery/proc/on_console_removed()
	SIGNAL_HANDLER
	if(isturf(loc))
		QUEUE_SMOOTH_NEIGHBORS(src)

/// Both consoles run this filter, so each can enforce its own area's smoothing restriction.
/obj/machinery/proc/console_junction(atom/neighbor, junction)
	SHOULD_BE_PURE(TRUE)
	if(!anchored || dir != neighbor.dir)
		return NONE
	if(pixel_x + pixel_w != neighbor.pixel_x + neighbor.pixel_w || pixel_y + pixel_z != neighbor.pixel_y + neighbor.pixel_z)
		return NONE
	var/area/console_area = get_area(src)
	if(console_area.area_limited_icon_smoothing && !istype(get_area(neighbor), console_area.area_limited_icon_smoothing))
		return NONE
	return junction

/obj/machinery/computer/smoothing_allowed(atom/smoothing_with, direction, junction)
	return console_junction(smoothing_with, junction)

/obj/machinery/modular_computer/smoothing_allowed(atom/smoothing_with, direction, junction)
	return console_junction(smoothing_with, junction)

/obj/machinery/power/solar_control/smoothing_allowed(atom/smoothing_with, direction, junction)
	return console_junction(smoothing_with, junction)
