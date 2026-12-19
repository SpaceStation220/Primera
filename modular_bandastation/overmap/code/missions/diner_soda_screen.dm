/// The cup rests on the grate. Its north frame is empty behind the cabinet.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/display_beaker()
	return mutable_appearance(icon, cup_kind(beaker) == "paper" ? "disp_paper" : "disp_beaker")

/// Only the physical serving bay uses 32 px overlays. The monitor is a menu display.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/soda_screen_overlays()
	. = list()
	if(dir == NORTH)
		return
	// Both feeds are mechanical. The empty sockets are part of the unlit housing too.
	var/unlocked = cups_unlocked()
	for(var/kind in cup_stacks)
		var/count = length(cup_stacks[kind])
		if(unlocked && !count)
			continue
		var/stock = unlocked ? (count == 1 ? "one" : "full") : "sealed"
		. += mutable_appearance(icon, "feed_[kind]_[stock]")
	if(!beaker || !is_operational || panel_open || !anchored)
		return
	if(screen_fill > 0)
		var/level = clamp(round(screen_fill * 4 + 0.5), 1, 4)
		var/liquid_state = cup_kind(beaker) == "paper" ? "paper_[level]" : "cup_[level]"
		var/mutable_appearance/liquid = mutable_appearance(icon, liquid_state)
		liquid.color = screen_color
		. += liquid
	if(screen_action == "pour")
		var/mutable_appearance/jet = mutable_appearance(icon, "jet")
		jet.color = screen_stream_color
		. += jet
		. += mutable_appearance(icon, "flash")

/// Match flavor() in DinerSodaFountain.ts, including its non-linear chroma correction.
/// The canvas exporter checks this palette against the actual loaded dyes.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/soda_color(list/mixture)
	var/static/list/pigments = list(
		"#96e6ff", "#56e7ef", "#c1c6ff", "#aa5c23", "#e99033", "#ffe53b", "#c03f0c",
		"#e11b41", "#ade642", "#61d99d", "#ad70fb", "#ff3849", "#5ade58", "#f9ab50",
		"#1ed5e1", "#f7762c", "#902e12", null, null, null, null, "#72351c", "#fff7ce",
		"#ff0e35", "#97ea4b", "#5bf8d7", "#ff9916", "#ffce3c", "#fffbda", "#bb3120",
		"#c91850", "#8b1531", "#a4cbee",
	)
	var/red = 0
	var/green = 0
	var/blue = 0
	var/weight = 0
	var/intensity = 0
	var/brightness = 0
	for(var/list/ingredient as anything in mixture)
		var/art = ingredient["art"]
		var/mass = ingredient["volume"]
		if(art == 3 || mass <= 0)
			continue
		switch(art)
			if(1, 2)
				mass *= 0.4
			if(23)
				mass *= 0.65
			if(24)
				mass *= 2.45
			if(29)
				mass *= 0.05
		var/dye = (art > 0 && art <= length(pigments)) ? pigments[art] : null
		var/list/channels = rgb2num(dye || ingredient["color"] || "#becde1")
		red += mass * channels[1]
		green += mass * channels[2]
		blue += mass * channels[3]
		var/high = max(channels[1], channels[2], channels[3])
		brightness += mass * high
		intensity += mass * (high - min(channels[1], channels[2], channels[3]))
		weight += mass
	if(!weight)
		return pigments[3]
	red /= weight
	green /= weight
	blue /= weight
	intensity /= weight
	brightness /= weight
	var/peak = max(red, green, blue)
	var/span = peak - min(red, green, blue)
	if(span < intensity * 0.9)
		var/gain = max(span, min(intensity * 0.79, span * 3.4)) / max(1, span)
		var/strength = peak + (brightness - peak) * 0.8
		red = max(0, strength - (peak - red) * gain)
		green = max(0, strength - (peak - green) * gain)
		blue = max(0, strength - (peak - blue) * gain)
	return rgb(round(red + 0.5), round(green + 0.5), round(blue + 0.5))

/// The menu display owns and deletes its diner_element children.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/clear_soda_screen()
	if(world_screen)
		vis_contents -= world_screen
		QDEL_NULL(world_screen)

/// A rotation changes only the projection. Unrelated overlay updates do not restart a pour.
/obj/machinery/chem_dispenser/drinks/fullupgrade/diner/proc/refresh_soda_screen()
	if(!is_operational || panel_open || !anchored || dir == SOUTH)
		clear_soda_screen()
		return
	var/scene_key = "[event_id]-[screen_action]-[!!beaker]-[cup_kind(beaker)]-[screen_fill]-[screen_color]-[jointext(screen_ingredients, ",")]"
	if(world_screen?.scene_key == scene_key)
		world_screen.project(dir)
		return
	var/previous_fill = world_screen ? world_screen.current_fill() : screen_fill
	var/previous_color = world_screen?.liquid_color
	clear_soda_screen()
	world_screen = new
	world_screen.scene_key = scene_key
	world_screen.project(dir)
	var/obj/effect/abstract/diner_element/wings = world_screen.compose(src, previous_fill, previous_color)
	vis_contents += world_screen
	if(wings)
		flick("full", wings)

/// Same part(), vis_flags, KEEP_TOGETHER and destruction as the menu screen.
/// All layers are exported from the 232 by 174 TGUI canvas before projection.
/obj/effect/abstract/diner_display/soda
	icon = 'modular_bandastation/overmap/icons/diner_soda_screen.dmi'
	var/scene_key
	var/liquid_color
	var/start_fill
	var/end_fill
	var/started
	var/duration
	var/facing

/// The glass aperture is at (5,9) on the back and at (4,9) or (21,9) on a profile.
/obj/effect/abstract/diner_display/soda/proc/project(direction)
	if(facing == direction)
		return
	facing = direction
	var/static/icon/aperture = icon('modular_bandastation/overmap/icons/diner_soda_screen.dmi', "mask")
	filters = filter(type = "alpha", icon = aperture)
	// Center an unscaled 232x174 layer in a 32x32 world cell, then align the CRT.
	pixel_z = -72
	if(direction == NORTH)
		pixel_w = -100
		transform = matrix(22 / 232, 0, 0, 0, 17 / 174, -0.5)
	else
		pixel_w = direction == EAST ? -109 : -92
		transform = matrix(7 / 232, 0, 0.5, 0, 17 / 174, -0.5)

/// The menu factory already establishes parent plane, ordering, offsets and lifetime.
/obj/effect/abstract/diner_display/soda/proc/art(state, pigment, x = 0, y = 0)
	var/obj/effect/abstract/diner_element/piece = part(state, x, y)
	piece.icon = icon
	if(pigment)
		piece.color = pigment
	return piece

/// Sample a running pour only when a new event interrupts it.
/obj/effect/abstract/diner_display/soda/proc/current_fill()
	if(!duration)
		return end_fill
	return start_fill + (end_fill - start_fill) * clamp((world.time - started) / duration, 0, 1)

/// Keep the floor at canvas row 148. The 88 px column rises from that fixed baseline.
/obj/effect/abstract/diner_display/soda/proc/column(state, pigment, old_pigment)
	var/obj/effect/abstract/diner_element/piece = art(state, pigment)
	var/matrix/target = matrix(1, 0, 0, 0, end_fill, -61 * (1 - end_fill))
	if(!duration)
		piece.transform = target
		return
	piece.transform = matrix(1, 0, 0, 0, max(0.001, start_fill), -61 * (1 - start_fill))
	if(old_pigment && start_fill)
		piece.color = old_pigment
	animate(piece, transform = target, color = pigment, time = duration)

/// Ice and garnishes move with the meniscus without being vertically stretched.
/obj/effect/abstract/diner_display/soda/proc/floater(state, x = 0, shift = 0, pigment)
	var/end = round(88 * (end_fill - 1)) + shift
	var/obj/effect/abstract/diner_element/piece = art(state, pigment, x, end)
	if(duration)
		piece.pixel_z = round(88 * (start_fill - 1)) + shift
		animate(piece, pixel_z = end, time = duration)

/// The nozzle is at row 26. The jet reaches the surface and shortens as the cup fills.
/obj/effect/abstract/diner_display/soda/proc/stream(state, obj/machinery/chem_dispenser/drinks/fullupgrade/diner/source, colored = FALSE)
	var/obj/effect/abstract/diner_element/piece = art(state, colored ? source.screen_stream_color : null)
	piece.transform = matrix(1, 0, 0, 0, 0.01, 60)
	var/flight = min(1.6, duration * 0.3)
	var/first = 1 - 44 * start_fill / 61
	animate(piece, transform = matrix(1, 0, 0, 0, first, 61 * (1 - first)), time = flight, easing = QUAD_EASING | EASE_IN)
	var/last = 1 - 44 * end_fill / 61
	animate(transform = matrix(1, 0, 0, 0, last, 61 * (1 - last)), time = duration - flight)
	if(colored && length(source.event_doses) > 1)
		// Independent colour track. All queued changes play locally in the same stream.
		var/list/head = source.event_doses[1]
		animate(piece, color = source.screen_stream_color, time = (0.16 + min(0.19, head["volume"] * 0.012)) SECONDS, flags = ANIMATION_PARALLEL)
		for(var/index in 2 to length(source.event_doses))
			var/list/dose = source.event_doses[index]
			animate(color = source.soda_color(list(dose)), time = (0.16 + min(0.19, dose["volume"] * 0.012)) SECONDS)

/// Build only the effects present in this cup. The TGUI canvas owns every graphic.
/obj/effect/abstract/diner_display/soda/proc/compose(obj/machinery/chem_dispenser/drinks/fullupgrade/diner/source, previous_fill, previous_color)
	end_fill = clamp(source.screen_fill, 0, 1)
	liquid_color = source.screen_color
	started = world.time
	var/pouring = source.screen_action == "pour"
	duration = (pouring || source.screen_action == "drain") ? source.screen_duration : 0
	start_fill = duration ? previous_fill : end_fill
	if(!source.beaker)
		art("standby")
		return
	var/list/mix = source.screen_ingredients
	art("cabinet")
	if(pouring)
		art("lights", source.screen_stream_color)
	else if(source.show_completion)
		// Start at frame one once the screen is attached. The resting state is transparent.
		. = art("blank")
	var/paper_cup = source.cup_kind(source.beaker) == "paper"
	art(paper_cup ? "paper" : "glass")
	if(start_fill || end_fill)
		if(mix["3"] && length(mix) == 1 && source.beaker.reagents.total_volume == mix["3"])
			var/pile = mix["3"] <= 5 ? 5 : (mix["3"] <= 15 ? 15 : 30)
			art("pile_[pile]")
		else
			column("fill", liquid_color, previous_color)
			column("fill_shine")
			flavours(mix)
	if(pouring)
		var/id = source.screen_stream_art
		if((id == 3 || id == 29 || id == 31) && length(source.event_doses) == 1)
			stream("jet_[id]", source)
		else
			stream("jet", source, TRUE)
			stream("jet_shine", source)
		if(id != 3)
			floater("splash", 0, 0, source.screen_stream_color)
			floater("splash_shine")
	if(paper_cup)
		art(end_fill > 0 && end_fill < 0.25 ? "paper_low" : "paper_crest")
	else
		art("crest")
	art(pouring ? "open" : "spout")

/// A single gas layer uses the strongest fizzy ingredient's trajectory.
/obj/effect/abstract/diner_display/soda/proc/flavours(list/mix)
	var/static/list/gas = list("2", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "33")
	var/static/list/depth = list("6", "23", "24", "25", "27", "28", "29", "30", "31", "32")
	var/static/list/edge = list("26", "8", "15", "9", "13", "5", "16", "22", "23", "10", "29")
	var/static/list/cuts = list("6", "25", "27", "28", "30")
	var/static/list/slots = list(-28, 28, -14, 14, 0)
	var/primary
	var/amount = 0
	for(var/key in gas)
		if(mix[key] > amount)
			primary = key
			amount = mix[key]
	if(primary)
		column("gas_[primary]")
	for(var/key in depth)
		if(mix[key])
			column("depth_[key]")
	if(mix["3"] || mix["17"])
		floater("ice")
	else if(mix["5"])
		floater("ice_single")
	if(mix["22"])
		art("air_22")
	else if(mix["4"])
		art("air_4")
	if(mix["26"])
		art("air_26")
	var/decals = 0
	for(var/key in edge)
		if(mix[key])
			floater("edge_[key]")
			if(++decals == 2)
				break
	var/slot = 0
	for(var/key in mix)
		if(key in cuts)
			slot++
			floater("slice_[key]", slots[slot], slot % 2 ? 0 : 4)
