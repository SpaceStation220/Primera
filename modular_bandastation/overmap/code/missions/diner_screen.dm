/// Front aperture of diner_service.dmi's tabletop menu.
#define DINER_SCREEN_WIDTH 20
#define DINER_SCREEN_HEIGHT 12

/// Every effect works in double pixels until the final projection.
#define DINER_SCREEN_ART 'modular_bandastation/overmap/icons/diner_screen.dmi'

/**
 * Fit the visible pixels of a flattened serving to the glass, preserving its aspect ratio.
 * Leave space for the parts of each effect that extend past the serving.
 */
/datum/diner_business/proc/dish_thumbnail(icon/sample, effect, list/bounds, frame_count = 1)
	var/icon/food = icon(sample)
	var/width = food.Width()
	var/height = food.Height()
	// A sample with offset overlays can be larger than its base sprite. Bound the pixel scan.
	var/reduction = max(width, height) / 64
	if(reduction > 1)
		width = max(1, round(width / reduction))
		height = max(1, round(height / reduction))
		food.Scale(width, height)
	// Steam and bubbles can extend past the first frame. Use one crop and anchor for the cycle.
	var/icon/silhouette = food
	if(frame_count > 1)
		silhouette = icon(food, "", SOUTH, 1)
		for(var/frame_index in 2 to frame_count)
			silhouette.Blend(icon(food, "", SOUTH, frame_index), ICON_OVERLAY)
	var/left = width
	var/right = 0
	var/bottom = height
	var/top = 0
	for(var/x in 1 to width)
		for(var/y in 1 to height)
			if(!silhouette.GetPixel(x, y))
				continue
			left = min(left, x)
			right = max(right, x)
			bottom = min(bottom, y)
			top = max(top, y)
	if(!right)
		return null
	food.Crop(left, bottom, right, top)
	// These are the framing limits of the dish, not the full reach of the particles.
	// Each row gives the maximum width and height, then the x and y offsets.
	var/static/list/framing = list(
		"boost" = list(26, 20, 1, -1),
		"gloss" = list(36, 22, 0, -1),
		"grill" = list(30, 19, 0, -2),
		"pepper" = list(28, 19, 0, -2),
		"airlock" = list(28, 18, 0, 0),
		"condiment" = list(22, 19, 0, -1),
		"jukebox" = list(22, 18, 0, -2),
		"fizz" = list(22, 18, 0, -2),
		"transporter" = list(30, 18, 0, 0),
		"lid" = list(24, 19, 0, 0),
		"cheese" = list(26, 14, -1, -3),
		"orbit" = list(22, 17, 0, 0),
		"crown" = list(20, 16, 0, -1),
		"contact" = list(26, 14, 0, -4),
	)
	var/list/frame = istext(effect) ? framing[effect] : null
	var/max_width = frame ? frame[1] : (isnull(effect) ? 26 : 32)
	var/max_height = frame ? frame[2] : 20
	var/offset_x = frame ? frame[3] : 0
	var/offset_y = frame ? frame[4] : 0
	var/scale = min(max_width / food.Width(), max_height / food.Height(), 2)
	if(effect == "condiment")
		// The bottle starts nine source pixels beyond the dish. Keep its nozzle in view.
		scale = min(scale, 23.6 / (food.Width() / 2 + 9.5))
		offset_x = round(min(-1.8, 16.7 - (food.Width() / 2 + 9) * scale) + 0.5)
	else if(effect == "lid")
		scale = min(scale, 38 / (food.Width() + 14), 23.4 / (food.Height() + 6))
	width = max(1, round(food.Width() * scale + 0.5))
	height = max(1, round(food.Height() * scale + 0.5))
	if(width != food.Width() || height != food.Height())
		food.Scale(width, height)
	bounds["width"] = width
	bounds["height"] = height
	bounds["x"] = offset_x
	bounds["y"] = offset_y
	if(frame_count > 1)
		// Pad the animated icon itself. Blending onto a single blank frame loses the native delays.
		var/padding_x = DINER_SCREEN_WIDTH - round(width / 2)
		var/padding_y = DINER_SCREEN_HEIGHT - round(height / 2)
		food.Crop(1 - padding_x, 1 - padding_y, DINER_SCREEN_WIDTH * 2 - padding_x, DINER_SCREEN_HEIGHT * 2 - padding_y)
		return food
	var/icon/picture = icon(DINER_SCREEN_ART, "blank")
	picture.Blend(food, ICON_OVERLAY, 1 + DINER_SCREEN_WIDTH - round(width / 2), 1 + DINER_SCREEN_HEIGHT - round(height / 2))
	return picture

/// Prepare the sample and any fixed silhouette once, including for repeated visits in the playlist.
/datum/diner_business/proc/dish_screen(icon/sample, effect, frame_count = 1)
	if(!sample)
		return list()
	var/list/slide = list()
	var/icon/panel = dish_thumbnail(sample, effect, slide, frame_count)
	if(!panel)
		return list()
	slide["picture"] = panel
	slide["effect"] = effect
	if(effect == "neon")
		var/icon/outline = icon(panel)
		// Blend the soft edge first so a single mask carries both the rim and its falloff.
		var/icon/halo = icon(panel)
		halo.Blend("#ffffff73", ICON_MULTIPLY)
		outline.Blend(halo, ICON_OVERLAY, -1, 1)
		outline.Blend(halo, ICON_OVERLAY, 3, 1)
		outline.Blend(halo, ICON_OVERLAY, 1, -1)
		outline.Blend(halo, ICON_OVERLAY, 1, 3)
		outline.Blend(panel, ICON_OVERLAY, 0, 1)
		outline.Blend(panel, ICON_OVERLAY, 2, 1)
		outline.Blend(panel, ICON_OVERLAY, 1, 0)
		outline.Blend(panel, ICON_OVERLAY, 1, 2)
		slide["outline"] = outline
	return slide

/// The housing stays in place. The masked image and all its children leave together.
/obj/machinery/diner/menu/proc/clear_display()
	if(display)
		vis_contents -= display
		QDEL_NULL(display)

/// All elements share the local coordinate system of the glass.
/obj/effect/abstract/diner_element
	icon = DINER_SCREEN_ART
	icon_state = "blank"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE
	appearance_flags = parent_type::appearance_flags & ~PIXEL_SCALE
	vis_flags = VIS_INHERIT_LAYER | VIS_INHERIT_PLANE | VIS_INHERIT_ID

/// Clip the entire composition once, then project it onto the sloping screen.
/obj/effect/abstract/diner_display
	icon = DINER_SCREEN_ART
	icon_state = "blank"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE
	vis_flags = VIS_INHERIT_LAYER | VIS_INHERIT_PLANE | VIS_INHERIT_ID
	appearance_flags = (parent_type::appearance_flags & ~PIXEL_SCALE) | KEEP_TOGETHER
	/// Identity changes when the sample, effect or direction is invalidated.
	var/list/slide

/obj/effect/abstract/diner_display/Destroy()
	slide = null
	var/list/parts = vis_contents.Copy()
	vis_contents.Cut()
	QDEL_LIST(parts)
	return ..()

/**
 * Add a shared effect or the current sample to the same local surface.
 * Masks use the original snapshot, so no frame of a particular meal needs to be generated.
 */
/obj/effect/abstract/diner_display/proc/part(state, x = 0, y = 0, masked = FALSE)
	var/obj/effect/abstract/diner_element/piece = new
	if(state)
		piece.icon_state = state
		if(masked)
			piece.filters = filter(type = "alpha", icon = slide["picture"])
	else
		piece.icon = slide["picture"]
		piece.icon_state = ""
	piece.pixel_w = x
	piece.pixel_z = y
	vis_contents += piece
	return piece

/// The two coloured trails use the same silhouette as the moving sample.
/obj/effect/abstract/diner_display/proc/boost()
	var/obj/effect/abstract/diner_element/cyan = part(null, -2, -1)
	cyan.color = list(
		0, 0, 0,
		0, 0, 0,
		0, 0, 0,
		0.33, 1, 0.98,
	)
	cyan.alpha = 110
	var/obj/effect/abstract/diner_element/pink = part(null, -1, -1)
	pink.color = list(
		0, 0, 0,
		0, 0, 0,
		0, 0, 0,
		1, 0.31, 0.54,
	)
	pink.alpha = 110
	for(var/obj/effect/abstract/diner_element/echo as anything in list(cyan, pink))
		animate(echo, pixel_w = -4, time = 0.2 SECONDS, loop = -1)
		animate(pixel_w = echo == cyan ? -5 : 0, pixel_z = echo == cyan ? -2 : -1, alpha = 218, time = 0.4 SECONDS)
		animate(pixel_w = echo == cyan ? -2 : -1, pixel_z = -1, alpha = 110, time = 0.7 SECONDS)
		animate(time = 1.5 SECONDS)
	var/obj/effect/abstract/diner_element/trail = part("trails", 2, -1)
	trail.alpha = 115
	animate(trail, pixel_w = -3, alpha = 245, time = 0.6 SECONDS, loop = -1)
	animate(pixel_w = 2, alpha = 115, time = 0.7 SECONDS)
	animate(time = 1.5 SECONDS)
	var/obj/effect/abstract/diner_element/meal = part(null, 1, -1)
	meal.color = list(
		1.12, 0, 0,
		0, 1.12, 0,
		0, 0, 1.12,
		0.04, 0.01, 0.06,
	)
	animate(meal, pixel_w = -1, time = 0.2 SECONDS, loop = -1)
	animate(pixel_w = 5, pixel_z = 1, time = 0.3 SECONDS, easing = CUBIC_EASING | EASE_OUT)
	animate(pixel_w = 1, pixel_z = -1, time = 0.8 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(time = 1.5 SECONDS)

/// The common neon field rotates under the silhouette and travels with the meal.
/obj/effect/abstract/diner_display/proc/neon()
	var/obj/effect/abstract/diner_element/rim = part("neon")
	rim.filters = filter(type = "alpha", icon = slide["outline"])
	var/obj/effect/abstract/diner_element/meal = part()
	meal.alpha = 222
	for(var/obj/effect/abstract/diner_element/piece as anything in list(rim, meal))
		animate(piece, pixel_z = 1, time = 0.7 SECONDS, loop = -1, easing = SINE_EASING)
		animate(pixel_z = -1, time = 1.4 SECONDS, easing = SINE_EASING)
		animate(pixel_z = 0, time = 0.7 SECONDS, easing = SINE_EASING)

/// Press the dish and rebound in time with the shared cover.
/obj/effect/abstract/diner_display/proc/seal(obj/effect/abstract/diner_element/meal)
	var/obj/effect/abstract/diner_element/dome = part("lid", 0, 24)
	var/width_scale = clamp((slide["width"] + 10) / 28, 0.55, 1.15)
	var/height_scale = clamp(slide["height"] / 16, 0.55, 1.15)
	dome.transform = matrix(width_scale, 0, 0, 0, height_scale, 0)
	animate(dome, pixel_z = 0, time = 0.61 SECONDS, loop = -1, easing = CUBIC_EASING | EASE_OUT)
	animate(time = 1.12 SECONDS)
	animate(pixel_z = 24, time = 0.46 SECONDS, easing = QUAD_EASING | EASE_IN)
	animate(time = 0.61 SECONDS)
	animate(meal, transform = matrix(), time = 0.3 SECONDS, loop = -1)
	animate(transform = matrix(1.1, 0, 0, 0, 0.76, -2), time = 0.38 SECONDS)
	animate(time = 1.02 SECONDS)
	animate(transform = matrix(0.92, 0, 0, 0, 1.11, 2), time = 0.38 SECONDS)
	animate(transform = matrix(), time = 0.44 SECONDS)
	animate(time = 0.28 SECONDS)
	var/obj/effect/abstract/diner_element/shine = part("pane", -25)
	shine.alpha = 0
	animate(shine, alpha = 0, time = 0.56 SECONDS, loop = -1)
	animate(alpha = 185, pixel_w = 0, time = 0.43 SECONDS)
	animate(alpha = 0, pixel_w = 25, time = 0.43 SECONDS)
	animate(pixel_w = -25, time = 1.38 SECONDS)

/// Move the jagged leading edge of the mask with the scanner, then drop the assembled dish.
/obj/effect/abstract/diner_display/proc/transport(obj/effect/abstract/diner_element/meal)
	var/static/icon/scan_mask = icon(DINER_SCREEN_ART, "scan_mask")
	meal.filters = filter(type = "alpha", icon = scan_mask)
	var/obj/effect/abstract/diner_element/beam = part("scan", 0, 10)
	beam.transform = matrix(clamp((slide["width"] + 6) / 36, 0.45, 1), 0, 0, 0, 1, 0)
	beam.alpha = 0
	animate(beam, alpha = 255, time = 0.1 SECONDS, loop = -1)
	animate(pixel_z = -11, time = 0.35 SECONDS)
	animate(pixel_z = 10, time = 1 SECONDS)
	animate(alpha = 0, time = 0.15 SECONDS)
	animate(time = 1.2 SECONDS)
	animate(meal, pixel_z = 0, time = 1.45 SECONDS, loop = -1)
	animate(pixel_z = -3, time = 0.18 SECONDS, easing = QUAD_EASING | EASE_IN)
	animate(pixel_z = 0, time = 0.23 SECONDS, easing = SINE_EASING)
	animate(time = 0.94 SECONDS)
	// A filter shares its owner's animation queue. Keep both tracks running.
	animate(meal.filters[1], y = 0, time = 0.1 SECONDS, loop = -1, flags = ANIMATION_PARALLEL)
	animate(y = -22, time = 0.35 SECONDS)
	animate(y = 0, time = 1 SECONDS)
	animate(time = 1.35 SECONDS)

/// Keep the foot of the pull on the counter as the real serving lifts away from it.
/obj/effect/abstract/diner_display/proc/cheese()
	var/width_scale = clamp(slide["width"] / 24, 0.4, 1.1)
	var/obj/effect/abstract/diner_element/strings = part("cheese", 0, -5)
	strings.transform = matrix(width_scale, 0, 0, 0, 0.5, 0)
	var/obj/effect/abstract/diner_element/meal = part(null, -1, -3)
	animate(strings, pixel_z = -5, time = 0.2 SECONDS, loop = -1)
	animate(pixel_z = 0, transform = matrix(width_scale, 0, 0, 0, 1, 0), time = 0.9 SECONDS, easing = SINE_EASING)
	animate(time = 0.35 SECONDS)
	animate(pixel_z = -5, transform = matrix(width_scale, 0, 0, 0, 0.5, 0), time = 0.9 SECONDS, easing = SINE_EASING)
	animate(time = 0.45 SECONDS)
	animate(meal, pixel_z = -3, time = 0.2 SECONDS, loop = -1)
	animate(pixel_z = 4, pixel_w = 2, time = 0.9 SECONDS, easing = SINE_EASING)
	animate(time = 0.35 SECONDS)
	animate(pixel_z = -3, pixel_w = -1, time = 0.9 SECONDS, easing = SINE_EASING)
	animate(time = 0.45 SECONDS)

/// The crown seats on the top of the sample, including low, wide servings.
/obj/effect/abstract/diner_display/proc/crown()
	var/obj/effect/abstract/diner_element/wings = part("wings")
	wings.transform = matrix(clamp(slide["width"] / 16, 0.6, 1), 0, 0, 0, 1, 0)
	var/obj/effect/abstract/diner_element/meal = part(null, 0, -1)
	var/obj/effect/abstract/diner_element/jewel = part("crown", 0, 9)
	animate(jewel, pixel_z = 9, time = 0.15 SECONDS, loop = -1)
	animate(pixel_z = round(slide["height"] / 2) - 8, time = 0.55 SECONDS, easing = QUAD_EASING | EASE_IN)
	animate(time = 1.45 SECONDS)
	animate(pixel_z = 9, time = 0.5 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(time = 0.15 SECONDS)
	animate(meal, pixel_z = -4, time = 0.7 SECONDS, loop = -1, easing = SINE_EASING)
	animate(time = 1.45 SECONDS)
	animate(pixel_z = -1, time = 0.5 SECONDS, easing = SINE_EASING)
	animate(time = 0.15 SECONDS)

/// Ship, beam and lift all run on the same local animation clock.
/obj/effect/abstract/diner_display/proc/contact()
	var/obj/effect/abstract/diner_element/beam = part("cone")
	beam.alpha = 0
	animate(beam, alpha = 0, time = 0.55 SECONDS, loop = -1)
	animate(alpha = 255, time = 0.18 SECONDS)
	animate(time = 1.15 SECONDS)
	animate(alpha = 0, time = 0.3 SECONDS)
	animate(time = 0.62 SECONDS)
	var/obj/effect/abstract/diner_element/ship = part("saucer", -30)
	animate(ship, pixel_w = 0, time = 0.67 SECONDS, loop = -1, easing = SINE_EASING)
	animate(time = 1.49 SECONDS)
	animate(pixel_w = 30, time = 0.64 SECONDS, easing = SINE_EASING)
	var/obj/effect/abstract/diner_element/meal = part(null, 0, -4)
	animate(meal, pixel_z = -4, time = 0.59 SECONDS, loop = -1)
	animate(pixel_z = -1, time = 0.64 SECONDS, easing = SINE_EASING)
	animate(time = 0.32 SECONDS)
	animate(pixel_z = -4, time = 0.59 SECONDS, easing = QUAD_EASING | EASE_IN)
	animate(time = 0.66 SECONDS)

/**
 * The 40 by 24 surface is centred over a 32 by 32 machine. Clip and project the group once.
 * Shared sprite cycles and native transforms continue client-side even without an open TGUI.
 */
/obj/effect/abstract/diner_display/proc/play(list/settings, facing)
	slide = settings
	var/effect = slide["effect"]
	// Stationary frames already fit the aperture. Clip only motion that crosses the edge.
	switch(effect)
		if("neon", "boost", "grill", "pepper", "lid", "contact", "crown", "transporter")
			var/static/icon/glass = icon(DINER_SCREEN_ART, "glass")
			filters = filter(type = "alpha", icon = glass)
	// In SIDE_MAP, offset the glass with pixel_w and pixel_z so it stays in front of the housing.
	pixel_w = -4
	pixel_z = 4
	switch(facing)
		if(NORTH)
			transform = matrix(-0.5, 0, 0, 0, -5 / 24, 0.5)
		if(EAST, WEST)
			var/side = facing == EAST ? 1 : -1
			transform = matrix(0, -side * 5 / 24, side * 0.5, 0.4, 5 / 24, 2)
		else
			pixel_z = 5
			transform = matrix(0.5, 0, 0, 0, 0.5, 0)
	switch(effect)
		if("neon")
			return neon()
		if("boost")
			return boost()
		if("cheese")
			return cheese()
		if("contact")
			return contact()
		if("crown")
			return crown()
		if("orbit")
			part("orbit_far")
		if("jukebox")
			part("music")
		if("transporter")
			var/obj/effect/abstract/diner_element/relay = part("relay")
			relay.alpha = 0
			animate(relay, alpha = 255, time = 0.2 SECONDS, loop = -1)
			animate(time = 1.3 SECONDS)
			animate(alpha = 0, time = 0.8 SECONDS)
			animate(time = 0.5 SECONDS)
	var/x = slide["x"]
	var/y = slide["y"]
	var/obj/effect/abstract/diner_element/meal = part(null, x, y)
	switch(effect)
		if(null)
			animate(meal, pixel_z = 2, time = 1.4 SECONDS, loop = -1, easing = SINE_EASING)
			animate(pixel_z = 0, time = 1.4 SECONDS, easing = SINE_EASING)
		if("gloss")
			meal.color = list(
				1.12, 0, 0,
				0, 1.07, 0,
				0, 0, 1.06,
				0.09, 0.035, -0.01,
			)
			part("gloss", x, y, TRUE)
		if("grill")
			meal.color = list(
				1.13, 0, 0,
				0, 1.06, 0,
				0, 0, 1,
				0.09, 0.01, -0.05,
			)
			part("grill", x, y)
		if("condiment")
			part("ketchup", x, y, TRUE)
			part(slide["width"] < 13 ? "spout" : "bottle")
		if("pepper")
			var/obj/effect/abstract/diner_element/impact = part("pepper", x, y + 7 - round(slide["height"] / 2))
			impact.transform = matrix(clamp(slide["width"] / 18, 0.52, 1.1), 0, 0, 0, 1, 0)
		if("jukebox")
			// Three beats per 1.4 seconds. The notes and bars stay behind the uncoloured food.
			animate(meal, pixel_z = 2, time = 0.15 SECONDS, loop = -1, easing = QUAD_EASING | EASE_OUT)
			animate(pixel_z = -2, time = 0.2 SECONDS, easing = QUAD_EASING | EASE_IN)
			animate(time = 0.12 SECONDS)
			animate(pixel_z = 1, time = 0.15 SECONDS, easing = QUAD_EASING | EASE_OUT)
			animate(pixel_z = -2, time = 0.2 SECONDS, easing = QUAD_EASING | EASE_IN)
			animate(time = 0.11 SECONDS)
			animate(pixel_z = 1, time = 0.15 SECONDS, easing = QUAD_EASING | EASE_OUT)
			animate(pixel_z = -2, time = 0.2 SECONDS, easing = QUAD_EASING | EASE_IN)
			animate(time = 0.12 SECONDS)
		if("transporter")
			transport(meal)
		if("airlock")
			part("ice", x, y, TRUE)
			var/obj/effect/abstract/diner_element/frost = part("frost")
			frost.transform = matrix(clamp((slide["width"] + 6) / 32, 0.5, 1), 0, 0, 0, clamp((slide["height"] + 4) / 21, 0.6, 1), 0)
		if("fizz")
			part("fizz")
		if("orbit")
			part("orbit_near")
			animate(meal, pixel_z = 1, time = 0.7 SECONDS, loop = -1, easing = SINE_EASING)
			animate(pixel_z = -1, time = 1.4 SECONDS, easing = SINE_EASING)
			animate(pixel_z = 0, time = 0.7 SECONDS, easing = SINE_EASING)
		if("lid")
			seal(meal)

#undef DINER_SCREEN_WIDTH
#undef DINER_SCREEN_HEIGHT
#undef DINER_SCREEN_ART
