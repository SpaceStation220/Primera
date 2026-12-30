#define BARTENDER_SLIDE_STEP_DELAY (0.5 SECONDS)
#define BARTENDER_SLIDE_COMBAT_DELAY (0.2 SECONDS)
#define BARTENDER_SLIDE_MAX_TABLES 10
#define BARTENDER_SLIDE_SOUND_VOLUME 12
#define BARTENDER_SLIDE_SOUND_RANGE 5
#define BARTENDER_SLIDE_THROW_SPIN_DURATION (0.5 SECONDS)
#define BARTENDER_SLIDE_BREAKABLE_FALL_DURATION (0.15 SECONDS)
#define BARTENDER_SLIDE_MIN_FLOOR_TRAVEL 5
#define BARTENDER_SLIDE_MAX_FLOOR_TRAVEL 15

/// Starts a container sliding parallel to the table the active skillchip holder faces.
/datum/action/cooldown/bartender_slide
	name = "Пустить по столу"
	desc = "Возьмите ёмкость в активную руку, встаньте лицом к столу и выберите соседний стол слева или справа от него. В боевом режиме тара скользит быстрее. Максимум 10 столов."
	button_icon = 'icons/obj/drinks/drinks.dmi'
	button_icon_state = "glass_empty"
	check_flags = AB_CHECK_CONSCIOUS|AB_CHECK_INCAPACITATED|AB_CHECK_HANDS_BLOCKED|AB_CHECK_LYING
	click_to_activate = TRUE
	can_be_shared = FALSE
	cooldown_time = 1 SECONDS
	/// Coordinates of the targeting click, used only during this activation.
	var/list/placement_modifiers

/datum/action/cooldown/bartender_slide/IsAvailable(feedback = FALSE)
	var/obj/item/skillchip/drunken_brawler/chip = target
	return owner && istype(chip) && chip.active && chip.holding_brain?.owner == owner && ..()

/datum/action/cooldown/bartender_slide/set_click_ability(mob/on_who)
	. = ..()
	if(.)
		on_who.balloon_alert(on_who, "выберите стол слева или справа")

/datum/action/cooldown/bartender_slide/InterceptClickOn(mob/living/clicker, params, atom/target)
	if(clicker != owner)
		return FALSE
	// A rejected target must not also place the held item or make the user turn.
	var/was_targeting = (clicker.click_intercept == src)
	placement_modifiers = params ? params2list(params) : null
	. = ..() || was_targeting
	placement_modifiers = null

/datum/action/cooldown/bartender_slide/Activate(atom/target)
	var/mob/living/user = owner
	if(!istype(user) || !IsAvailable(feedback = TRUE))
		return FALSE
	if(!isturf(user.loc) || !(user.dir in GLOB.cardinals))
		user.balloon_alert(user, "встаньте лицом к столу")
		return FALSE

	var/obj/item/reagent_containers/container = user.get_active_held_item()
	if(!istype(container) || !container.reagents || istype(container, /obj/item/reagent_containers/applicator) || container.anchored || (container.item_flags & ABSTRACT))
		user.balloon_alert(user, "возьмите ёмкость в активную руку")
		return FALSE

	var/turf/start_turf = get_step(user, user.dir)
	var/obj/structure/table/start_table = get_bartender_slide_table(start_turf)
	if(!start_table || !user.Adjacent(start_table))
		user.balloon_alert(user, "перед вами должен быть стол")
		return FALSE
	if(!user.can_perform_action(start_table, NEED_HANDS|NEED_DEXTERITY|FORBID_TELEKINESIS_REACH))
		return FALSE
	// A table may share its turf with another dense structure (e.g. a window).
	if(start_turf.density || !start_turf.ClickCross(REVERSE_DIR(user.dir), FALSE, start_table, container))
		user.balloon_alert(user, "стол недоступен")
		return FALSE

	var/obj/structure/table/side_table = target
	if(!istype(side_table) || QDELETED(side_table) || side_table.is_flipped || !isturf(side_table.loc))
		user.balloon_alert(user, "выберите соседний стол")
		return FALSE

	var/turf/side_turf = side_table.loc
	var/slide_direction = get_dir(start_turf, side_turf)
	if(side_turf != get_step(start_turf, turn(user.dir, 90)) && side_turf != get_step(start_turf, turn(user.dir, -90)))
		user.balloon_alert(user, "нужен стол слева или справа")
		return FALSE
	if(!start_turf.ClickCross(slide_direction, TRUE, side_table, container) || side_turf.density || !side_turf.ClickCross(REVERSE_DIR(slide_direction), FALSE, side_table, container))
		user.balloon_alert(user, "путь перекрыт")
		return FALSE

	// Use identical coordinates to normal table placement; the side-table click
	// picks the point on the starting table as well as the direction.
	var/x_offset = 0
	var/y_offset = 0
	if(LAZYACCESS(placement_modifiers, ICON_X) && LAZYACCESS(placement_modifiers, ICON_Y))
		x_offset = clamp(text2num(LAZYACCESS(placement_modifiers, ICON_X)) - ICON_SIZE_X * 0.5, -ICON_SIZE_X * 0.5, ICON_SIZE_X * 0.5)
		y_offset = clamp(text2num(LAZYACCESS(placement_modifiers, ICON_Y)) - ICON_SIZE_Y * 0.5, -ICON_SIZE_Y * 0.5, ICON_SIZE_Y * 0.5)
	if(!user.transfer_item_to_turf(container, start_turf, x_offset, y_offset, silent = FALSE, animate_drop = FALSE))
		return FALSE
	if(QDELETED(container) || container.loc != start_turf)
		return FALSE

	// Normal table placement already calls dropped() and its native sound.
	// Some liquid vessels define no drop_sound; keep the placement cue for
	// those items too, separately from the single movement sound below.
	if(!container.drop_sound)
		container.play_bartender_slide_placement_fallback()

	container.add_fingerprint(user)
	log_combat(user, start_table, "slid a container", container, "containing [container.reagents?.get_reagent_log_string()] towards [dir2text(slide_direction)]")
	user.visible_message(span_notice("[user] пускает [container] скользить вдоль стола."), span_notice("Вы пускаете [container] скользить вдоль стола."))
	var/datum/component/bartender_slide/slide = container.AddComponent(/datum/component/bartender_slide, slide_direction, user.combat_mode)
	// Start only after the component is fully registered. No placement timer.
	if(!QDELETED(slide))
		slide.slide_step()
	StartCooldown()
	return TRUE

/// Returns an upright table at the specified turf. Flipped tables are not a sliding surface.
/proc/get_bartender_slide_table(turf/table_turf)
	if(!table_turf)
		return null
	for(var/obj/structure/table/table in table_turf)
		if(!QDELETED(table) && !table.is_flipped)
			return table
	return null

/// Owns the movement of a single sliding container independently of the bartender or skillchip.
/datum/component/bartender_slide
	dupe_mode = COMPONENT_DUPE_UNIQUE
	/// Cardinal direction of travel, fixed at launch.
	var/slide_direction
	/// Travel time per full tile, determined by combat mode at launch.
	var/step_delay
	/// Count the starting table and each subsequent supporting table once.
	var/tables_entered = 1
	/// Glide size before starting, to restore normal item movement on cancellation.
	var/original_glide_size
	/// Restore the normal movement renderer after this pixel-controlled slide.
	var/original_animate_movement
	/// Next turf expected from our own Move; all other movement interrupts the slide.
	var/turf/expected_turf
	/// Timer for the next step, cancelled on pickup, movement or deletion.
	var/step_timer
	/// A quiet, positional one-shot sound belonging only to this slide.
	var/datum/sound_token/slide_sound
	/// Once started, the sound must not restart on any subsequent tile.
	var/slide_sound_started = FALSE
	/// The actual tile remains the supporting table until the item reaches its edge.
	var/turf/segment_turf
	var/segment_start_x
	var/segment_start_y
	var/segment_end_x
	var/segment_end_y
	var/segment_start_time
	var/segment_duration
	/// Set only during the normal floor impact; broken glass can preserve its landing offset.
	var/landing = FALSE
	/// The normal throw-spin animation is already running during this fall.
	var/fall_spin_started = FALSE

/datum/component/bartender_slide/Initialize(slide_direction, combat_mode = FALSE)
	var/obj/item/reagent_containers/container = parent
	if(!istype(container) || !isturf(container.loc) || !(slide_direction in GLOB.cardinals))
		return COMPONENT_INCOMPATIBLE
	src.slide_direction = slide_direction
	step_delay = combat_mode ? BARTENDER_SLIDE_COMBAT_DELAY : BARTENDER_SLIDE_STEP_DELAY
	original_glide_size = container.glide_size
	original_animate_movement = container.animate_movement

/datum/component/bartender_slide/RegisterWithParent()
	RegisterSignal(parent, COMSIG_MOVABLE_MOVED, PROC_REF(on_moved))
	RegisterSignals(parent, list(COMSIG_ITEM_PICKUP, COMSIG_ITEM_EQUIPPED, COMSIG_MOVABLE_PRE_THROW), PROC_REF(on_interrupted))

/datum/component/bartender_slide/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_MOVABLE_MOVED, COMSIG_ITEM_PICKUP, COMSIG_ITEM_EQUIPPED, COMSIG_MOVABLE_PRE_THROW))

/datum/component/bartender_slide/Destroy(force)
	QDEL_NULL(slide_sound)
	if(step_timer)
		deltimer(step_timer)
		step_timer = null
	var/obj/item/container = parent
	if(!QDELETED(container))
		if(fall_spin_started && !landing)
			animate(container, tag = "bartender_slide_fall")
		// Cancel our pixel animation without snapping a caught container to the
		// edge. If something else moved it, leave it at its normal offsets.
		if(segment_turf)
			var/fraction = clamp((world.time - segment_start_time) / max(segment_duration, world.tick_lag), 0, 1)
			var/stop_x = container.base_pixel_x
			var/stop_y = container.base_pixel_y
			if(container.loc == segment_turf)
				stop_x = round(segment_start_x + (segment_end_x - segment_start_x) * fraction)
				stop_y = round(segment_start_y + (segment_end_y - segment_start_y) * fraction)
			animate(container, pixel_x = stop_x, pixel_y = stop_y, time = 0, flags = ANIMATION_END_NOW)
		container.animate_movement = original_animate_movement
		container.set_glide_size(original_glide_size)
	expected_turf = null
	return ..()

/// A normal pickup, equip or throw cancels pending steps even if the item returns to the same turf.
/datum/component/bartender_slide/proc/on_interrupted(datum/source)
	SIGNAL_HANDLER
	qdel(src)

/// Only movement initiated by this component is allowed to keep the slide going.
/datum/component/bartender_slide/proc/on_moved(atom/movable/source, atom/old_loc, direction, forced)
	SIGNAL_HANDLER
	if(forced || !expected_turf || source.loc != expected_turf)
		qdel(src)

/// Animate to the exit boundary, or the center of the tenth table, at the launch speed.
/// Moving the logical item only at that boundary keeps picking it up consistent
/// with its visible location, instead of gliding through the following floor tile.
/datum/component/bartender_slide/proc/slide_step()
	step_timer = null
	var/obj/item/reagent_containers/container = parent
	if(QDELETED(container) || !isturf(container.loc) || container.throwing || container.pulledby || container.anchored)
		qdel(src)
		return

	var/turf/current_turf = container.loc
	if(!get_bartender_slide_table(current_turf))
		begin_landing(current_turf, advance_onto_floor = FALSE)
		return
	var/turf/next_turf = get_step(current_turf, slide_direction)
	if(tables_entered < BARTENDER_SLIDE_MAX_TABLES && (!next_turf || next_turf == current_turf))
		stop_on_table()
		return

	// Pixel animation is the only renderer of this movement. BYOND's normal
	// SLIDE_STEPS must not add a second tile-to-tile glide at a boundary.
	container.animate_movement = NO_STEPS
	segment_turf = current_turf
	segment_start_x = container.pixel_x
	segment_start_y = container.pixel_y
	segment_end_x = segment_start_x
	segment_end_y = segment_start_y
	// The last table is a stopping point, not another launch edge. Keep
	// the perpendicular click offset there just as on all earlier tables.
	var/reached_limit = tables_entered >= BARTENDER_SLIDE_MAX_TABLES
	var/edge_fraction = reached_limit ? 0 : 0.5
	if(slide_direction == EAST)
		segment_end_x = container.base_pixel_x + ICON_SIZE_X * edge_fraction
	else if(slide_direction == WEST)
		segment_end_x = container.base_pixel_x - ICON_SIZE_X * edge_fraction
	else if(slide_direction == NORTH)
		segment_end_y = container.base_pixel_y + ICON_SIZE_Y * edge_fraction
	else
		segment_end_y = container.base_pixel_y - ICON_SIZE_Y * edge_fraction

	var/fraction = (abs(segment_end_x - segment_start_x) / ICON_SIZE_X) + (abs(segment_end_y - segment_start_y) / ICON_SIZE_Y)
	segment_duration = step_delay * clamp(fraction, 0, 1)
	segment_start_time = world.time
	if(segment_duration <= 0)
		if(reached_limit)
			stop_at_limit()
		else
			cross_boundary()
		return

	segment_duration = max(world.tick_lag, segment_duration)
	start_motion_sound(container)
	animate(container, pixel_x = segment_end_x, pixel_y = segment_end_y, time = segment_duration, easing = LINEAR_EASING, flags = ANIMATION_END_NOW)
	step_timer = addtimer(CALLBACK(src, reached_limit ? PROC_REF(stop_at_limit) : PROC_REF(cross_boundary)), segment_duration, TIMER_STOPPABLE)

/// Start the movement cue once per launch, not once per tile.
/datum/component/bartender_slide/proc/start_motion_sound(obj/item/reagent_containers/container)
	if(slide_sound_started)
		return
	slide_sound_started = TRUE
	var/motion_sound = container.bartender_slide_surface_sound()
	if(!motion_sound)
		// Other containers keep the single native movement cue, without crawling.
		container.play_bartender_slide_launch_sound()
		return
	// A sound token can be cancelled immediately for every listener on fall,
	// pickup or stop. Natural completion deletes it without restarting it.
	slide_sound = new(container, motion_sound, _range = BARTENDER_SLIDE_SOUND_RANGE, _volume = BARTENDER_SLIDE_SOUND_VOLUME, _falloff_distance = 1, _delete_on_end = TRUE, _repeating = FALSE)
	RegisterSignal(slide_sound, COMSIG_QDELETING, PROC_REF(on_slide_sound_deleted))

/// Clear the token on natural completion or cancellation; retain the launch guard.
/datum/component/bartender_slide/proc/on_slide_sound_deleted(datum/source)
	SIGNAL_HANDLER
	if(slide_sound == source)
		slide_sound = null

/// Stop upright on the tenth table; only a missing supporting surface still causes a fall.
/datum/component/bartender_slide/proc/stop_at_limit()
	step_timer = null
	var/obj/item/reagent_containers/container = parent
	if(QDELETED(container) || !isturf(container.loc) || container.loc != segment_turf || container.throwing || container.pulledby || container.anchored)
		qdel(src)
		return
	var/turf/current_turf = segment_turf
	segment_turf = null
	if(!get_bartender_slide_table(current_turf))
		begin_landing(current_turf, advance_onto_floor = FALSE)
		return
	stop_on_table()

/// Natural stops play the filled jerrycan's slosh or the empty vessel's placement cue.
/// Pickup, external movement and floor impacts do not use this path.
/datum/component/bartender_slide/proc/stop_on_table()
	QDEL_NULL(slide_sound)
	var/obj/item/reagent_containers/container = parent
	if(!QDELETED(container) && isturf(container.loc) && get_bartender_slide_table(container.loc))
		if(container.reagents?.total_volume > 0)
			container.play_bartender_slide_slosh()
		else if(!container.play_drop_sound())
			container.sound_chain(container.bartender_slide_empty_placement_sound(), DROP_SOUND_VOLUME)
	qdel(src)

/// The old tile's exit edge and the next tile's entry edge are the same world
/// position. Cross once without native glide, then render the next segment.
/datum/component/bartender_slide/proc/cross_boundary()
	step_timer = null
	var/obj/item/reagent_containers/container = parent
	if(QDELETED(container) || !isturf(container.loc) || container.loc != segment_turf || container.throwing || container.pulledby || container.anchored)
		qdel(src)
		return

	var/turf/current_turf = segment_turf
	var/turf/next_turf = get_step(current_turf, slide_direction)
	// The old animation already ends at this point. Do not send another
	// zero-time animation in the old tile's coordinate system.
	segment_turf = null
	if(!get_bartender_slide_table(current_turf))
		begin_landing(current_turf, advance_onto_floor = FALSE)
		return
	if(!next_turf || next_turf == current_turf)
		stop_on_table()
		return

	expected_turf = next_turf
	// Keep the logical location in sync without an extra client-side glide.
	container.animate_movement = NO_STEPS
	var/moved = container.Move(next_turf, slide_direction, update_dir = FALSE)
	if(QDELETED(src))
		return
	expected_turf = null
	if(!moved || QDELETED(container) || container.loc != next_turf)
		// A blocked step ends on the previous supporting table, not a fall.
		if(!QDELETED(container) && container.loc == current_turf)
			stop_on_table()
		else
			qdel(src)
		return

	// Rebase the exact same world point into the new tile's coordinates.
	// This is also how Primera's pixel-controlled spacepods avoid a jump.
	// Set the offsets before sending a new animation, never animate the
	// 32-pixel coordinate wrap itself.
	container.animate_movement = NO_STEPS
	container.pixel_x = segment_end_x - (next_turf.x - current_turf.x) * ICON_SIZE_X
	container.pixel_y = segment_end_y - (next_turf.y - current_turf.y) * ICON_SIZE_Y

	if(!get_bartender_slide_table(next_turf))
		begin_landing(next_turf)
		return
	tables_entered++
	slide_step()

/// Move a few pixels onto the newly entered floor tile. Glass rotates once
/// with the same SpinAnimation helper as thrown items, during the fall itself,
/// not while waiting on the floor for a second timer.
/datum/component/bartender_slide/proc/begin_landing(turf/floor_turf, advance_onto_floor = TRUE)
	QDEL_NULL(slide_sound)
	var/obj/item/reagent_containers/container = parent
	segment_turf = floor_turf
	segment_start_x = container.pixel_x
	segment_start_y = container.pixel_y
	segment_end_x = segment_start_x
	segment_end_y = segment_start_y
	if(advance_onto_floor)
		// Roll exactly once for each fall, preserving the perpendicular
		// click coordinate and the chosen endpoint even while animating.
		var/floor_travel = rand(BARTENDER_SLIDE_MIN_FLOOR_TRAVEL, BARTENDER_SLIDE_MAX_FLOOR_TRAVEL)
		if(slide_direction == EAST)
			segment_end_x += floor_travel
		else if(slide_direction == WEST)
			segment_end_x -= floor_travel
		else if(slide_direction == NORTH)
			segment_end_y += floor_travel
		else
			segment_end_y -= floor_travel

	var/fraction = abs(segment_end_x - segment_start_x) / ICON_SIZE_X + abs(segment_end_y - segment_start_y) / ICON_SIZE_Y
	var/obj/item/reagent_containers/cup/glass/glass = container
	var/breakable = istype(glass) && glass.isGlass
	segment_duration = step_delay * fraction
	if(breakable)
		// Keep the quick v7 rotation even for a longer random landing.
		// The displacement and the single rotation finish together.
		segment_duration = BARTENDER_SLIDE_BREAKABLE_FALL_DURATION
	if(segment_duration <= 0)
		segment_turf = null
		fall_at(floor_turf)
		return
	segment_duration = max(world.tick_lag, segment_duration)
	segment_start_time = world.time
	container.animate_movement = NO_STEPS
	animate(container, pixel_x = segment_end_x, pixel_y = segment_end_y, time = segment_duration, easing = LINEAR_EASING, flags = ANIMATION_END_NOW)
	if(breakable)
		fall_spin_started = TRUE
		container.SpinAnimation(segment_duration, 1, tag = "bartender_slide_fall")
	step_timer = addtimer(CALLBACK(src, PROC_REF(finish_landing)), segment_duration, TIMER_STOPPABLE)

/// The single fall timer ends both motion and rotation and applies the impact.
/datum/component/bartender_slide/proc/finish_landing()
	step_timer = null
	var/obj/item/reagent_containers/container = parent
	if(QDELETED(container) || !isturf(container.loc) || container.loc != segment_turf || container.throwing || container.pulledby || container.anchored)
		qdel(src)
		return
	var/turf/floor_turf = segment_turf
	segment_turf = null
	fall_at(floor_turf)

/// Use the native break/spill and sound behavior at the exact floor position.
/// Nonbreakable containers retain their original throw animation after impact.
/datum/component/bartender_slide/proc/fall_at(turf/floor_turf)
	var/obj/item/reagent_containers/container = parent
	container.visible_message(span_notice("[container] падает со стола."))
	landing = TRUE
	container.throw_impact(floor_turf, null)
	if(!fall_spin_started && !QDELETED(container) && container.loc == floor_turf)
		container.SpinAnimation(BARTENDER_SLIDE_THROW_SPIN_DURATION, 1)
	if(!QDELETED(src))
		qdel(src)

/// For an empty vessel with no native drop_sound, use a dry material placement
/// cue instead of borrowing a liquid sound from the slide's launch.
/obj/item/reagent_containers/proc/bartender_slide_empty_placement_sound()
	if(istype(src, /obj/item/reagent_containers/cup/glass/shaker))
		return 'sound/items/handling/materials/metal_drop.ogg'
	if(istype(src, /obj/item/reagent_containers/cup/jerrycan))
		return 'sound/items/handling/materials/plastic_drop.ogg'
	if(istype(src, /obj/item/reagent_containers/cup/beaker))
		return 'sound/items/handling/beaker_place.ogg'
	var/obj/item/reagent_containers/cup/cup = src
	if(istype(cup) && cup.isGlass)
		return 'sound/items/handling/drinkglass_drop.ogg'
	// Some vessels have no explicit drop sound, but do have material data.
	var/dominant_amount = 0
	var/dominant_sound
	for(var/material in custom_materials)
		var/amount = custom_materials[material]
		if(amount <= dominant_amount)
			continue
		var/material_sound
		if(istype(material, /datum/material/glass) || ispath(material, /datum/material/glass))
			material_sound = 'sound/items/handling/drinkglass_drop.ogg'
		else if(istype(material, /datum/material/plastic) || ispath(material, /datum/material/plastic))
			material_sound = 'sound/items/handling/materials/plastic_drop.ogg'
		else if(istype(material, /datum/material/iron) || ispath(material, /datum/material/iron) || istype(material, /datum/material/titanium) || ispath(material, /datum/material/titanium))
			material_sound = 'sound/items/handling/materials/metal_drop.ogg'
		else if(istype(material, /datum/material/wood) || ispath(material, /datum/material/wood))
			material_sound = 'sound/items/handling/materials/wood_drop.ogg'
		if(material_sound)
			dominant_amount = amount
			dominant_sound = material_sound
	return dominant_sound || 'sound/items/handling/component_drop.ogg'

/// The native liquid sound of a filled jerrycan, deliberately independent of
/// the sliding item's material, contents or normal handling sounds.
/obj/item/reagent_containers/proc/play_bartender_slide_slosh()
	playsound(src, SFX_DEFAULT_LIQUID_SLOSH, LIQUID_SLOSHING_SOUND_VOLUME, vary = TRUE, ignore_walls = FALSE)

/// The new wooden-counter foley applies only to the requested vessel types.
/obj/item/reagent_containers/proc/bartender_slide_surface_sound()
	var/static/list/vessel_types = typecacheof(list(
		/obj/item/reagent_containers/cup/beaker,
		/obj/item/reagent_containers/cup/bottle,
		/obj/item/reagent_containers/cup/glass/bottle,
		/obj/item/reagent_containers/cup/glass/waterbottle,
		/obj/item/reagent_containers/cup/glass/drinkingglass,
		/obj/item/reagent_containers/cup/glass/mug,
		/obj/item/reagent_containers/cup/maunamug,
		/obj/item/reagent_containers/cup/glass/coffee_cup,
		/obj/item/reagent_containers/cup/glass/coffee,
		/obj/item/reagent_containers/cup/glass/ice,
		/obj/item/reagent_containers/cup/glass/sillycup,
		/obj/item/reagent_containers/cup/glass/colocup,
		/obj/item/reagent_containers/cup/soda_cans,
		/obj/item/reagent_containers/cup/soup_pot,
	))
	if(!is_type_in_typecache(src, vessel_types))
		return null
	return pick(
		'sound/items/handling/reagent_containers/bartender_slide/glass_slide_02.ogg',
		'sound/items/handling/reagent_containers/bartender_slide/glass_slide_03.ogg',
		'sound/items/handling/reagent_containers/bartender_slide/glass_slide_04.ogg',
	)

/// Legacy material cue, kept for unsupported vessels and as a placement fallback.

/obj/item/reagent_containers/proc/bartender_slide_launch_sound()
	if(istype(src, /obj/item/reagent_containers/cup/glass/shaker))
		return 'sound/items/handling/materials/metal_drop.ogg'
	if(istype(src, /obj/item/reagent_containers/cup/jerrycan))
		return 'sound/items/handling/materials/plastic_drop.ogg'
	if(istype(src, /obj/item/reagent_containers/cup/beaker))
		return 'sound/items/handling/beaker_place.ogg'
	var/obj/item/reagent_containers/cup/cup = src
	if(istype(cup) && cup.isGlass)
		return bartender_slide_glass_motion_sound()
	// Glass reagent vessels that cannot shatter can still sound like glass.
	// Match Primera's material rule (at least 60% glass).
	var/total_material_amount = 0
	var/glass_amount = 0
	for(var/material in custom_materials)
		var/amount = custom_materials[material]
		total_material_amount += amount
		if(istype(material, /datum/material/glass) || ispath(material, /datum/material/glass))
			glass_amount += amount
	if(glass_amount > 0 && glass_amount >= total_material_amount * 0.6)
		return bartender_slide_glass_motion_sound()
	return SFX_DEFAULT_LIQUID_SLOSH

/// Resolve one sound from the normal intact glass throw-drop chain.
/obj/item/reagent_containers/proc/bartender_slide_glass_motion_sound()
	// Match the reagent_container_sound_chain fill threshold and use just one
	// of its sounds, rather than playing the full chain a second time.
	if(reagents && reagents.total_volume > round(reagents.maximum_volume * 0.2, 1))
		if(reagent_container_liquid_sound)
			return reagent_container_liquid_sound
		if(filled_throw_drop_sound)
			return filled_throw_drop_sound
		if(filled_drop_sound)
			return filled_drop_sound
	if(throw_drop_sound)
		return throw_drop_sound
	if(drop_sound)
		return drop_sound
	return 'sound/items/handling/drinkglass_drop.ogg'

/// A vessel with no native drop sound still gets one placement cue.
/obj/item/reagent_containers/proc/play_bartender_slide_placement_fallback()
	if(reagents?.total_volume > 0 && reagent_container_liquid_sound)
		playsound(src, reagent_container_liquid_sound, LIQUID_SLOSHING_SOUND_VOLUME, vary = TRUE, ignore_walls = FALSE)
		return
	var/placement_sound = bartender_slide_launch_sound()
	if(placement_sound != SFX_DEFAULT_LIQUID_SLOSH)
		sound_chain(placement_sound, DROP_SOUND_VOLUME)
	else
		play_bartender_slide_slosh()

/// Play exactly one additional sound when the initial slide begins.
/obj/item/reagent_containers/proc/play_bartender_slide_launch_sound()
	var/launch_sound = bartender_slide_launch_sound()
	if(launch_sound == SFX_DEFAULT_LIQUID_SLOSH)
		play_bartender_slide_slosh()
	else if(launch_sound == reagent_container_liquid_sound)
		playsound(src, launch_sound, LIQUID_SLOSHING_SOUND_VOLUME, vary = TRUE, ignore_walls = FALSE)
	else
		var/obj/item/reagent_containers/cup/cup = src
		var/is_glass_motion = istype(cup) && cup.isGlass && !istype(src, /obj/item/reagent_containers/cup/beaker)
		sound_chain(launch_sound, is_glass_motion ? YEET_SOUND_VOLUME : DROP_SOUND_VOLUME)

/// Resolve the physical impact sound without changing a container's normal sounds.
/obj/item/reagent_containers/proc/bartender_slide_impact_sound()
	if(istype(src, /obj/item/reagent_containers/cup/glass/shaker))
		return 'sound/items/handling/materials/metal_drop.ogg'
	if(reagents?.total_volume > 0 && filled_throw_drop_sound)
		return filled_throw_drop_sound
	if(throw_drop_sound)
		return throw_drop_sound
	if(reagents?.total_volume > 0 && filled_drop_sound)
		return filled_drop_sound
	return drop_sound

/// Filled nonbreakable vessels slosh once. Beakers and shakers use their own
/// physical landing sounds; an open vessel can still make its normal splash.
/obj/item/reagent_containers/proc/bartender_slide_liquid_sound()
	if(!reagents?.total_volume || istype(src, /obj/item/reagent_containers/cup/beaker) || istype(src, /obj/item/reagent_containers/cup/glass/shaker))
		return null
	if(reagent_container_liquid_sound)
		return reagent_container_liquid_sound
	return SFX_DEFAULT_LIQUID_SLOSH

/// Use the throw impact's normal sound hook, but only customize a sliding
/// container's floor landing. The ordinary throw and shattering paths stay intact.
/// The inherited reagent sound chain can slosh twice if no material sound exists;
/// resolving both sounds once here also fixes silent low-fill containers.
/obj/item/reagent_containers/throw_drop_sound_chain(volume)
	var/datum/component/bartender_slide/slide = GetComponent(/datum/component/bartender_slide)
	if(!slide?.landing)
		return ..()
	var/obj/item/reagent_containers/cup/cup = src
	if(istype(cup) && cup.isGlass)
		return ..()
	var/liquid_sound = bartender_slide_liquid_sound()
	if(liquid_sound)
		playsound(src, liquid_sound, LIQUID_SLOSHING_SOUND_VOLUME, vary = TRUE, ignore_walls = FALSE)
	var/impact_sound = bartender_slide_impact_sound()
	return sound_chain(impact_sound, volume) || !!liquid_sound

#undef BARTENDER_SLIDE_MAX_FLOOR_TRAVEL
#undef BARTENDER_SLIDE_MIN_FLOOR_TRAVEL
#undef BARTENDER_SLIDE_BREAKABLE_FALL_DURATION
#undef BARTENDER_SLIDE_THROW_SPIN_DURATION
#undef BARTENDER_SLIDE_SOUND_RANGE
#undef BARTENDER_SLIDE_SOUND_VOLUME
#undef BARTENDER_SLIDE_MAX_TABLES
#undef BARTENDER_SLIDE_COMBAT_DELAY
#undef BARTENDER_SLIDE_STEP_DELAY
