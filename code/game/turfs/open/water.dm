/turf/open/water
	name = "water"
	gender = PLURAL
	desc = "Shallow water."
	icon = 'icons/turf/floors.dmi'
	icon_state = "riverwater_motion"
	baseturfs = /turf/open/water
	planetary_atmos = TRUE
	slowdown = 1
	bullet_sizzle = TRUE
	bullet_bounce_sound = null //needs a splashing sound one day.
	turf_flags = NO_RUST
	footstep = FOOTSTEP_WATER
	barefootstep = FOOTSTEP_WATER
	clawfootstep = FOOTSTEP_WATER
	heavyfootstep = FOOTSTEP_WATER
	underfloor_accessibility = UNDERFLOOR_INTERACTABLE
	///The transparency of the immerse element's overlay
	var/immerse_overlay_alpha = 180
	///Icon state to use for the immersion mask
	var/immerse_overlay = "immerse"

	/// Fishing element for this specific water tile
	var/datum/fish_source/fishing_datum = /datum/fish_source/river

	/// Whether the immerse element has been added yet or not
	var/immerse_added = FALSE

	/**
	 * Variables used for the swimming tile element. If TRUE, we pass these values to the element.
	 * - is_swimming_tile: Whether or not we add the element to this tile.
	 * - stamina_entry_cost: how much stamina it costs to enter the swimming tile, and for each move into a tile
	 * - ticking_stamina_cost: How much stamina is lost for staying in the water.
	 * - ticking_oxy_damage: How much oxygen is lost per tick when drowning in water. Also determines how many breathes are lost.
	 * - exhaust_swimmer_prob: The likelihood that someone suffers stamina damage when entering a swimming tile.
	 */
	var/is_swimming_tile = FALSE
	var/stamina_entry_cost = 7
	var/ticking_stamina_cost = 5
	var/ticking_oxy_damage = 2
	var/exhaust_swimmer_prob = 30

	var/datum/reagent/reagent_to_extract = /datum/reagent/water

/turf/open/water/Initialize(mapload)
	. = ..()
	RegisterSignal(src, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(on_atom_inited))
	AddElement(/datum/element/watery_tile)
	if(!isnull(fishing_datum))
		add_lazy_fishing(fishing_datum)
	ADD_TRAIT(src, TRAIT_CATCH_AND_RELEASE, INNATE_TRAIT)
	if(reagent_to_extract)
		AddElement(/datum/element/reagent_scoopable_atom, reagent_to_extract)

///We lazily add the immerse element when something is spawned or crosses this turf and not before.
/turf/open/water/proc/on_atom_inited(datum/source, atom/movable/movable)
	SIGNAL_HANDLER
	UnregisterSignal(src, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON)
	make_immersed(movable)

/turf/open/water/Entered(atom/movable/arrived)
	. = ..()
	make_immersed(arrived)

/turf/open/water/initialize_occupant(atom/movable/occupant)
	. = ..()
	make_immersed(occupant)

///Makes this turf immersable, return true if we actually did anything so child procs don't have to repeat our checks
/turf/open/water/proc/make_immersed(atom/movable/triggering_atom)
	if(immerse_added || is_type_in_typecache(triggering_atom, GLOB.immerse_ignored_movable))
		return FALSE
	AddElement(/datum/element/immerse, immerse_overlay, immerse_overlay_alpha)
	immerse_added = TRUE
	if(is_swimming_tile)
		AddElement(/datum/element/swimming_tile, stamina_entry_cost, ticking_stamina_cost, ticking_oxy_damage, exhaust_swimmer_prob)
	return TRUE

/turf/open/water/Destroy()
	UnregisterSignal(src, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON)
	return ..()


/turf/open/water/jungle

/turf/open/water/no_planet_atmos
	baseturfs = /turf/open/water/no_planet_atmos
	planetary_atmos = FALSE

/turf/open/water/no_planet_atmos/deep
	name = "deep water"
	desc = "Less shallow water."
	icon_state = "deep_riverwater_motion"
	immerse_overlay = "immerse_deep"
	baseturfs = /turf/open/water/no_planet_atmos/deep
	is_swimming_tile = TRUE

/turf/open/water/no_planet_atmos/deep/lethal
	name = "treacherous water"
	desc = "Less shallow, very dangerous water. You feel like it would be a very bad idea to enter this water."
	stamina_entry_cost = 25
	ticking_stamina_cost = 15
	ticking_oxy_damage = 2
	exhaust_swimmer_prob = 100

/turf/open/water/beach
	planetary_atmos = FALSE
	gender = PLURAL
	desc = "Come on in, it's great!"
	icon = 'icons/turf/beach.dmi'
	icon_state = "water"
	base_icon_state = "water"
	baseturfs = /turf/open/water/beach
	fishing_datum = /datum/fish_source/ocean/beach
	reagent_to_extract = /datum/reagent/water/salt

/turf/open/water/beach/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_MESSAGE_IN_A_BOTTLE_LOCATION, INNATE_TRAIT)

/// Deep water drains stamina and starts drowning you
/turf/open/water/deep_beach
	name = "deep water"
	desc = "Don't forget your life jacket."
	immerse_overlay = "immerse_deep"
	icon = 'icons/turf/beach.dmi'
	icon_state = "deepwater"
	base_icon_state = "deepwater"
	baseturfs = /turf/open/water/deep_beach
	fishing_datum = /datum/fish_source/ocean
	is_swimming_tile = TRUE

/turf/open/water/deep_beach/lethal
	name = "treacherous water"
	desc = "You think entering this water would probably go extremely badly."

/turf/open/water/lavaland_atmos
	initial_gas_mix = LAVALAND_DEFAULT_ATMOS

/turf/open/water/lavaland_atmos/basalt
	icon = 'icons/turf/floors/water_lavaland.dmi'
	icon_state = "water_lavaland-255"
	base_icon_state = "water_lavaland"
	smoothing_flags = SMOOTH_BITMASK | SMOOTH_BORDER
	smoothing_groups = SMOOTH_GROUP_TURF_OPEN + SMOOTH_GROUP_FLOOR_WATER_LAVALAND
	canSmoothWith = SMOOTH_GROUP_FLOOR_WATER_LAVALAND + SMOOTH_GROUP_FLOOR_SIDERITE + SMOOTH_GROUP_FLOOR_SHALE + SMOOTH_GROUP_FLOOR_BASALT + SMOOTH_GROUP_MINERAL_WALLS + SMOOTH_GROUP_RED_ROCK_WALLS + SMOOTH_GROUP_SHALE_WALLS
	fishing_datum = /datum/fish_source/ocean
	/// *Inverse* smoothing bitflag for basalt overlays
	var/basalt_junction = NONE
	/// *Inverse* smoothing bitflag for siderite overlays
	var/siderite_junction = NONE
	/// *Inverse* smoothing bitflag for shale overlays
	var/shale_junction = NONE

/turf/open/water/lavaland_atmos/basalt/bitmask_smooth()
	. = ..()
	basalt_junction = ALL_SMOOTHING_JUNCTIONS
	siderite_junction = ALL_SMOOTHING_JUNCTIONS
	shale_junction = ALL_SMOOTHING_JUNCTIONS
	// We need to convert basalt/siderite/shale groups into a readable format
	var/static/basalt_group = null
	var/static/siderite_group = null
	var/static/shale_group = null
	if (isnull(basalt_group))
		SET_SMOOTHING_GROUPS(SMOOTH_GROUP_FLOOR_BASALT + SMOOTH_GROUP_MINERAL_WALLS, basalt_group)
		SET_SMOOTHING_GROUPS(SMOOTH_GROUP_FLOOR_SIDERITE + SMOOTH_GROUP_RED_ROCK_WALLS, siderite_group)
		SET_SMOOTHING_GROUPS(SMOOTH_GROUP_FLOOR_SHALE + SMOOTH_GROUP_SHALE_WALLS, shale_group)
	// After smoothing normally we can check our smoothed directions for possible basalt/siderite/shale tiles
	for (var/check_dir in GLOB.alldirs)
		var/junction = dir_to_junction(check_dir) | all_junctions_of_dir(check_dir)
		if (!(junction & smoothing_junction))
			continue
		var/turf/to_smooth = get_step(src, check_dir)
		if (!istype(to_smooth) || !to_smooth.smoothing_groups)
			continue
		for(var/key, group in to_smooth.smoothing_groups)
			if (group & basalt_group[key])
				basalt_junction &= ~junction
			else if (group & siderite_group[key])
				siderite_junction &= ~junction
			else if (group & shale_group[key])
				shale_junction &= ~junction

/turf/open/water/lavaland_atmos/basalt/smooth_icon()
	. = ..()
	update_appearance(~UPDATE_SMOOTHING)

/turf/open/water/lavaland_atmos/basalt/update_overlays()
	. = ..()
	if (basalt_junction != ALL_SMOOTHING_JUNCTIONS)
		. += mutable_appearance('icons/turf/floors/basalt_outline.dmi', "basalt_outline-[basalt_junction]")
	if (siderite_junction != ALL_SMOOTHING_JUNCTIONS)
		. += mutable_appearance('icons/turf/floors/siderite_outline.dmi', "siderite_outline-[siderite_junction]")
	if (shale_junction != ALL_SMOOTHING_JUNCTIONS)
		. += mutable_appearance('icons/turf/floors/shale_outline.dmi', "shale_outline-[shale_junction]")

/turf/open/water/lavaland_atmos/basalt/get_smooth_underlay_icon(mutable_appearance/underlay_appearance, turf/asking_turf, adjacency_dir)
	underlay_appearance.icon = /turf/open/misc/asteroid/basalt::icon
	underlay_appearance.icon_state = /turf/open/misc/asteroid/basalt::icon_state
	return TRUE

/turf/open/water/beach/tizira
	desc = "Shallow water. It somehow reminds you of lizardfolk."
	icon_state = "tizira_water"
	base_icon_state = "tizira_water"
	baseturfs = /turf/open/water/beach/tizira
	fishing_datum = /datum/fish_source/tizira

/**
 * A special subtype of water with steam particles and a status effect similar to showers, that's however only applied if
 * the living mob inside the turf is actually immersed in it (eg. not flying, not floating).
 */
/turf/open/water/hot_spring
	name = "hot spring"
	icon_state = "pool_1"
	desc = "Water kept warm through some unknown heat source, possibly a geothermal heat source far underground. \
		Whatever it is, it feels pretty damn nice to swim, and you can even catch a glimpse of \
		the odd fish darting through the water."
	baseturfs = /turf/open/water/hot_spring
	planetary_atmos = FALSE
	immerse_overlay_alpha = 190
	fishing_datum = /datum/fish_source/hot_spring
	reagent_to_extract = /datum/reagent/water/mineral

/turf/open/water/hot_spring/Initialize(mapload)
	. = ..()
	// We need to add the immerse element now because the icon_states are randomized and
	// we don't want to end up with 4 different immerse elements, which would cause
	// the immerse trait to be repeatedly removed and readded as someone moves within the pool,
	// replacing the status effect over and over, which can be seen through the status effect alert icon.
	if(!immerse_added)
		AddElement(/datum/element/immerse, immerse_overlay, immerse_overlay_alpha)
		immerse_added = TRUE
	icon_state = "pool_[rand(1, 4)]"
	var/obj/effect/abstract/shared_particle_holder/holder = add_shared_particles(/particles/hotspring_steam, "hot_springs_[GET_TURF_PLANE_OFFSET(src)]", pool_size = 4)
	// Render the steam over mobs and objects on the game plane
	holder.vis_flags &= ~VIS_INHERIT_PLANE
	// And be unaffected by ambient occlusions, which would render the steam grey
	holder.plane = MUTATE_PLANE(MASSIVE_OBJ_PLANE, src)
	add_filter("hot_spring_waves", 1, wave_filter(y = 1, size = 1, offset = 0, flags = WAVE_BOUNDED))
	var/filter = get_filter("hot_spring_waves")
	animate(filter, offset = 1, time = 3 SECONDS, loop = -1, easing = QUAD_EASING)
	animate(offset = 0, time = 3 SECONDS, easing = QUAD_EASING)

/turf/open/water/hot_spring/Destroy()
	remove_shared_particles("hot_springs_[GET_TURF_PLANE_OFFSET(src)]")
	remove_filter("hot_spring_waves")
	for(var/atom/movable/movable as anything in contents)
		exit_hot_spring(movable)
	return ..()

/turf/open/water/hot_spring/Entered(atom/movable/arrived, atom/old_loc)
	. = ..()
	if(!(flags_1 & INITIALIZED_1))
		return
	if(!(arrived.flags_1 & INITIALIZED_1)) // If arrived hasn't finished its own Initialize() yet (e.g. during its own creation during mapload), on_atom_inited() will already call enter_hot_spring() for it once
		return
	enter_hot_spring(arrived)

/turf/open/water/hot_spring/initialize_occupant(atom/movable/occupant)
	. = ..()
	// Uninitialized occupants use on_atom_inited() once their own initialization finishes.
	if(!(occupant.flags_1 & INITIALIZED_1))
		return
	enter_hot_spring(occupant)

/turf/open/water/hot_spring/on_atom_inited(datum/source, atom/movable/movable)
	enter_hot_spring(movable)

///Registers the signals from the immerse element and calls dip_in if the movable has the required trait.
/turf/open/water/hot_spring/proc/enter_hot_spring(atom/movable/movable)
	if(is_type_in_typecache(movable, GLOB.immerse_ignored_movable)) // So we don't immerse weird things like turf decals/effects, projectiles, etc
		return FALSE
	RegisterSignal(movable, SIGNAL_ADDTRAIT(TRAIT_IMMERSED), PROC_REF(dip_in))
	if(isliving(movable)) //so far, exiting a hot spring only has effects on living mobs.
		RegisterSignal(movable, SIGNAL_REMOVETRAIT(TRAIT_IMMERSED), PROC_REF(dip_out))

	if(HAS_TRAIT(movable, TRAIT_IMMERSED))
		dip_in(movable)

///Handles washing the movable and adding a status effect plus mood event to living mobs.
/turf/open/water/hot_spring/proc/dip_in(atom/movable/movable)
	SIGNAL_HANDLER
	movable.wash(CLEAN_RAD | CLEAN_WASH)
	if(!isliving(movable))
		return

	var/mob/living/living = movable
	if(living.has_status_effect(/datum/status_effect/washing_regen/hot_spring))
		return
	living.apply_status_effect(/datum/status_effect/washing_regen/hot_spring)
	if(!HAS_TRAIT(living, TRAIT_WATER_HATER) || HAS_TRAIT(living, TRAIT_WATER_ADAPTATION))
		living.add_mood_event("hot_spring", /datum/mood_event/hot_spring)
	else
		living.add_mood_event("hot_spring", /datum/mood_event/hot_spring_hater)

/turf/open/water/hot_spring/Exited(atom/movable/gone, atom/new_loc)
	. = ..()
	exit_hot_spring(gone)

//Unregister the signals and remove the status effect from mobs unless they're moving to another hot spring turf.
/turf/open/water/hot_spring/proc/exit_hot_spring(atom/movable/movable)
	UnregisterSignal(movable, list(SIGNAL_ADDTRAIT(TRAIT_IMMERSED), SIGNAL_REMOVETRAIT(TRAIT_IMMERSED)))
	if(!isliving(movable))
		return
	var/mob/living/living = movable
	if(!living.has_status_effect(/datum/status_effect/washing_regen/hot_spring) || istype(living.loc, /turf/open/water/hot_spring))
		return
	dip_out(living)

///Handles removing the status effect from mobs.
/turf/open/water/hot_spring/proc/dip_out(mob/living/living)
	SIGNAL_HANDLER
	living.remove_status_effect(/datum/status_effect/washing_regen/hot_spring)
	if(!HAS_TRAIT(living, TRAIT_WATER_HATER) || HAS_TRAIT(living, TRAIT_WATER_ADAPTATION))
		living.add_mood_event("hot_spring", /datum/mood_event/hot_spring_left)
	else
		living.add_mood_event("hot_spring", /datum/mood_event/hot_spring_hater_left)

/turf/open/water/hot_spring/lavaland_atmos
	initial_gas_mix = LAVALAND_DEFAULT_ATMOS

/// Units of pure water needed for a single module to behave like a hot spring.
#define JACUZZI_CAPACITY 50

/// Map supported stack types to cosmetic rims without applying material effects.
/proc/jacuzzi_rim_icon(material_type)
	switch(material_type)
		if(/obj/item/stack/sheet/bronze)
			return 'icons/turf/floors/jacuzzi_brass.dmi'
		if(/obj/item/stack/sheet/mineral/gold)
			return 'icons/turf/floors/jacuzzi_gold.dmi'
		if(/obj/item/stack/sheet/runed_metal)
			return 'icons/turf/floors/jacuzzi_runed.dmi'
		if(/obj/item/stack/sheet/mineral/uranium)
			return 'icons/turf/floors/jacuzzi_uranium.dmi'
		if(/obj/item/stack/sheet/mineral/silver)
			return 'icons/turf/floors/jacuzzi_silver.dmi'
		if(/obj/item/stack/sheet/mineral/adamantine)
			return 'icons/turf/floors/jacuzzi_adamantine.dmi'
		if(/obj/item/stack/sheet/mineral/bananium)
			return 'icons/turf/floors/jacuzzi_bananium.dmi'
		if(/obj/item/stack/sheet/mineral/diamond)
			return 'icons/turf/floors/jacuzzi_diamond.dmi'
		if(/obj/item/stack/ore/bluespace_crystal, /obj/item/stack/ore/bluespace_crystal/refined, /obj/item/stack/ore/bluespace_crystal/artificial, /obj/item/stack/sheet/bluespace_crystal)
			return 'icons/turf/floors/jacuzzi_bluespace.dmi'
		if(/obj/item/stack/sheet/mineral/sandstone)
			return 'icons/turf/floors/jacuzzi_sandstone.dmi'
	return null

/// Return the stack type stored on either form of the bath.
/proc/jacuzzi_get_rim(turf/open/target)
	if(istype(target, /turf/open/floor/jacuzzi))
		var/turf/open/floor/jacuzzi/module = target
		return module.rim_material
	if(istype(target, /turf/open/water/hot_spring/jacuzzi))
		var/turf/open/water/hot_spring/jacuzzi/module = target
		return module.rim_material
	return null

/// Restore the stored rim and its sprites after a change of turf.
/proc/jacuzzi_set_rim(turf/open/target, material_type)
	if(istype(target, /turf/open/floor/jacuzzi))
		var/turf/open/floor/jacuzzi/module = target
		module.rim_material = material_type
	else if(istype(target, /turf/open/water/hot_spring/jacuzzi))
		var/turf/open/water/hot_spring/jacuzzi/module = target
		module.rim_material = material_type
	else
		return
	var/rim_icon = jacuzzi_rim_icon(material_type)
	target.icon = rim_icon ? rim_icon : 'icons/turf/floors/jacuzzi.dmi'

/// Exchange a decorative unit for the previous one, leaving the water level intact.
/proc/jacuzzi_apply_rim(turf/open/target, obj/item/tool, mob/living/user)
	if(!istype(tool, /obj/item/stack))
		return NONE
	var/obj/item/stack/material_stack = tool
	var/new_material = material_stack.merge_type
	if(!jacuzzi_rim_icon(new_material))
		return NONE
	if(material_stack.is_cyborg)
		return ITEM_INTERACT_BLOCKING
	var/old_material = jacuzzi_get_rim(target)
	if(old_material == new_material)
		to_chat(user, span_notice("This module already has that decorative rim."))
		return ITEM_INTERACT_BLOCKING
	if(!material_stack.use(1))
		return ITEM_INTERACT_BLOCKING
	jacuzzi_set_rim(target, new_material)
	if(old_material)
		new old_material(target, 1)
	playsound(target, 'sound/items/weapons/genhit.ogg', 50, TRUE)
	to_chat(user, span_notice("You change the decorative rim of the jacuzzi."))
	return ITEM_INTERACT_SUCCESS

/// Describe the current trim or explain how to apply one.
/proc/jacuzzi_rim_examine(turf/open/target)
	var/obj/item/stack/material_type = jacuzzi_get_rim(target)
	if(material_type)
		return span_notice("Decorative rim: [initial(material_type.singular_name)]. The material is returned when removed.")
	return span_notice("Apply a decorative material to change the color of the rim.")

/// Accept intact exposed plating or suitable natural ground.
/proc/jacuzzi_valid_ground(turf/open/target)
	if(!istype(target) || target.density || isgroundlessturf(target))
		return FALSE
	if(istype(target, /turf/open/floor/plating))
		return !target.overfloor_placed && !target.broken && !target.burnt
	if(!istype(target, /turf/open/misc))
		return FALSE
	var/ground_type = LOWER_TEXT(target.type)
	var/ground_name = LOWER_TEXT(target.name)
	if(findtext(ground_type, "basalt") || findtext(ground_type, "snow") || findtext(ground_type, "ice") || findtext(ground_type, "lava") || findtext(ground_type, "shale"))
		return FALSE
	return findtext(ground_type, "sand") || findtext(ground_type, "dirt") || findtext(ground_type, "soil") || findtext(ground_type, "grass") || findtext(ground_name, "sand") || findtext(ground_name, "dirt") || findtext(ground_name, "soil")

/obj/item/stack/tile/jacuzzi/place_tile(turf/open/floor/plating/target_plating, mob/user)
	return place_jacuzzi(target_plating, user)

/// Place one module above the original terrain so dismantling can restore it.
/obj/item/stack/tile/jacuzzi/proc/place_jacuzzi(turf/open/target, mob/user)
	if(!jacuzzi_valid_ground(target))
		to_chat(user, span_warning("This module requires bare plating, soil or sand."))
		return null
	for(var/obj/blocker in target)
		if(blocker.density || length(blocker.buckled_mobs))
			to_chat(user, span_warning("Something is in the way!"))
			return null
	if(!use(1))
		return null
	var/turf/open/floor/jacuzzi/placed = target.place_on_top(/turf/open/floor/jacuzzi, flags = CHANGETURF_INHERIT_AIR)
	if(!istype(placed))
		return null
	QUEUE_SMOOTH(placed)
	QUEUE_SMOOTH_NEIGHBORS(placed)
	playsound(placed, 'sound/items/weapons/genhit.ogg', 50, TRUE)
	return placed

/// An installed bath below capacity, including empty modules.
/turf/open/floor/jacuzzi
	name = "modular jacuzzi"
	desc = "A modular heated bath with a textured metal bottom."
	icon = 'icons/turf/floors/jacuzzi.dmi'
	icon_state = "jacuzzi_dry-0"
	base_icon_state = "jacuzzi_dry"
	floor_tile = /obj/item/stack/tile/jacuzzi
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = SMOOTH_GROUP_TURF_OPEN + SMOOTH_GROUP_JACUZZI_DRY
	canSmoothWith = SMOOTH_GROUP_JACUZZI_DRY
	tiled_turf = FALSE
	rcd_proof = TRUE
	/// Stored units before the bath converts to a hot spring.
	var/water_amount = 0
	/// Stack type returned on removal, or null for the factory rim.
	var/rim_material

/turf/open/floor/jacuzzi/Initialize(mapload)
	. = ..()
	if(rim_material)
		jacuzzi_set_rim(src, rim_material)
	QUEUE_SMOOTH(src)

/turf/open/floor/jacuzzi/examine(mob/user)
	. = ..()
	. += jacuzzi_rim_examine(src)
	. += span_notice("Right-click with an empty open container to scoop up to 10 units of water.")
	. += span_notice("Water: [water_amount]/[JACUZZI_CAPACITY] units. Use a crowbar to remove this module.")

/turf/open/floor/jacuzzi/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	var/rim_result = jacuzzi_apply_rim(src, tool, user)
	if(rim_result)
		return rim_result
	if(LAZYACCESS(modifiers, RIGHT_CLICK) && istype(tool, /obj/item/reagent_containers))
		return jacuzzi_scoop_water(src, tool, user)
	if(istype(tool, /obj/item/reagent_containers))
		var/obj/item/reagent_containers/container = tool
		if(container.is_open_container())
			return fill_jacuzzi(container, user)
	return ..()

/// Accept one transfer of plain water and switch to the appropriate turf.
/turf/open/floor/jacuzzi/proc/fill_jacuzzi(obj/item/reagent_containers/container, mob/living/user)
	if(!container.reagents || !container.reagents.total_volume)
		return ITEM_INTERACT_BLOCKING
	var/available = container.reagents.get_reagent_amount(/datum/reagent/water)
	if(available <= 0 || available < container.reagents.total_volume - 0.001)
		to_chat(user, span_warning("Only ordinary, unmixed water can be poured into the jacuzzi."))
		return ITEM_INTERACT_BLOCKING
	var/amount = min(available, JACUZZI_CAPACITY - water_amount, container.amount_per_transfer_from_this)
	if(amount <= 0)
		return ITEM_INTERACT_BLOCKING
	amount = container.reagents.remove_reagent(/datum/reagent/water, amount)
	if(amount <= 0)
		return ITEM_INTERACT_BLOCKING
	var/new_amount = min(JACUZZI_CAPACITY, water_amount + amount)
	playsound(src, 'sound/effects/slosh.ogg', 25, TRUE)
	to_chat(user, span_notice("You pour [amount] units of water into the jacuzzi ([new_amount]/[JACUZZI_CAPACITY])."))
	var/old_rim = rim_material
	var/turf/open/result = src
	if(new_amount >= JACUZZI_CAPACITY)
		result = ChangeTurf(/turf/open/water/hot_spring/jacuzzi, flags = CHANGETURF_INHERIT_AIR)
	else if(!istype(src, /turf/open/floor/jacuzzi/partial))
		var/turf/open/floor/jacuzzi/partial/new_partial = ChangeTurf(/turf/open/floor/jacuzzi/partial, flags = CHANGETURF_INHERIT_AIR)
		new_partial.water_amount = new_amount
		result = new_partial
	else
		water_amount = new_amount
	jacuzzi_set_rim(result, old_rim)
	QUEUE_SMOOTH(result)
	QUEUE_SMOOTH_NEIGHBORS(result)
	return ITEM_INTERACT_SUCCESS

/// Static water below capacity does not grant hot spring effects.
/turf/open/floor/jacuzzi/partial
	icon_state = "jacuzzi_partial"
	base_icon_state = "jacuzzi_partial"
	smoothing_flags = NONE
	smoothing_groups = SMOOTH_GROUP_TURF_OPEN
	canSmoothWith = null

/// Removing a module requires a crowbar even when replacing the tile.
/turf/open/floor/jacuzzi/try_replace_tile(obj/item/stack/tile/tile, mob/user, list/modifiers)
	to_chat(user, span_warning("Remove the jacuzzi module with a crowbar first."))

/turf/open/floor/jacuzzi/pry_tile(obj/item/tool, mob/user, silent = FALSE)
	if(tool.tool_behaviour != TOOL_CROWBAR || !user)
		return null
	return jacuzzi_pry(src, tool, user)

/turf/open/floor/jacuzzi/crowbar_act(mob/living/user, obj/item/tool)
	jacuzzi_pry(src, tool, user)
	return TRUE

/// A full module uses the hot spring effects with a finite supply of water.
/turf/open/water/hot_spring/jacuzzi
	name = "modular jacuzzi"
	desc = "A modular heated bath filled with warm water."
	icon = 'icons/turf/floors/jacuzzi.dmi'
	icon_state = "jacuzzi_full-0"
	base_icon_state = "jacuzzi_full"
	baseturfs = /turf/open/floor/plating
	turf_flags = IS_SOLID | NO_RUST
	overfloor_placed = TRUE
	underfloor_accessibility = UNDERFLOOR_HIDDEN
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = SMOOTH_GROUP_TURF_OPEN + SMOOTH_GROUP_JACUZZI_FULL
	canSmoothWith = SMOOTH_GROUP_JACUZZI_FULL
	// A manufactured bath is not an unlimited source of reagents or fish.
	fishing_datum = null
	reagent_to_extract = null
	/// Stack type returned on removal, or null for the factory rim.
	var/rim_material

/turf/open/water/hot_spring/jacuzzi/Initialize(mapload)
	. = ..()
	if(rim_material)
		jacuzzi_set_rim(src, rim_material)
	// Native hot spring initialization randomizes pool_1..4 and applies a filter
	// to the entire turf. Our DMI animates only the water, leaving the rim still.
	remove_filter("hot_spring_waves")
	icon_state = "jacuzzi_full-0"
	QUEUE_SMOOTH(src)

/turf/open/water/hot_spring/jacuzzi/examine(mob/user)
	. = ..()
	. += jacuzzi_rim_examine(src)
	. += span_notice("Right-click with an empty open container to scoop up to 10 units of water.")
	. += span_notice("Water: [JACUZZI_CAPACITY]/[JACUZZI_CAPACITY] units. Use a crowbar to remove this module.")

/turf/open/water/hot_spring/jacuzzi/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	var/rim_result = jacuzzi_apply_rim(src, tool, user)
	if(rim_result)
		return rim_result
	if(LAZYACCESS(modifiers, RIGHT_CLICK) && istype(tool, /obj/item/reagent_containers))
		return jacuzzi_scoop_water(src, tool, user)
	if(istype(tool, /obj/item/reagent_containers))
		to_chat(user, span_warning("This module is already full."))
		return ITEM_INTERACT_BLOCKING
	return ..()

/turf/open/water/hot_spring/jacuzzi/crowbar_act(mob/living/user, obj/item/tool)
	jacuzzi_pry(src, tool, user)
	return TRUE

/turf/open/water/hot_spring/jacuzzi/Destroy()
	// During ChangeTurf, occupants still report this turf as their loc.
	// Explicitly clear the native status rather than letting it linger.
	for(var/mob/living/occupant in src)
		if(occupant.has_status_effect(/datum/status_effect/washing_regen/hot_spring))
			dip_out(occupant)
	return ..()

/// Recover the tile and trim after the removal delay, spilling the remaining water.
/proc/jacuzzi_pry(turf/open/target, obj/item/tool, mob/user)
	var/original_type = target.type
	var/datum/weakref/target_ref = WEAKREF(target)
	to_chat(user, span_notice("You begin prying up the jacuzzi module..."))
	tool.play_tool_sound(target, 80)
	if(!do_after(user, 3 SECONDS, target = target))
		return null
	if(target_ref.resolve() != target || target.type != original_type)
		return null
	var/water = 0
	if(istype(target, /turf/open/water/hot_spring/jacuzzi))
		water = JACUZZI_CAPACITY
	else if(istype(target, /turf/open/floor/jacuzzi))
		var/turf/open/floor/jacuzzi/dry = target
		water = dry.water_amount
	else
		return null
	var/old_rim = jacuzzi_get_rim(target)
	var/turf/open/underlying = target.ScrapeAway(flags = CHANGETURF_INHERIT_AIR)
	if(!istype(underlying) || istype(underlying, /turf/open/floor/jacuzzi) || istype(underlying, /turf/open/water/hot_spring/jacuzzi))
		return null
	new /obj/item/stack/tile/jacuzzi(underlying)
	if(old_rim)
		new old_rim(underlying, 1)
	if(water > 0 && !isgroundlessturf(underlying) && !isnoslipturf(underlying))
		underlying.MakeSlippery(TURF_WET_WATER, 10 SECONDS, min(water * 1.5 SECONDS, 60 SECONDS))
	QUEUE_SMOOTH_NEIGHBORS(underlying)
	to_chat(user, span_notice("You remove the jacuzzi module."))
	return underlying

/// Transfer at most ten units to an empty container and update this module only.
/proc/jacuzzi_scoop_water(turf/open/target, obj/item/container, mob/living/user)
	if(!container.is_open_container() || !container.reagents)
		to_chat(user, span_warning("You need an open container to scoop water."))
		return ITEM_INTERACT_BLOCKING
	if(container.reagents.total_volume > 0)
		to_chat(user, span_warning("Empty the container before scooping water."))
		return ITEM_INTERACT_BLOCKING
	var/water = 0
	if(istype(target, /turf/open/water/hot_spring/jacuzzi))
		water = JACUZZI_CAPACITY
	else if(istype(target, /turf/open/floor/jacuzzi))
		var/turf/open/floor/jacuzzi/module = target
		water = module.water_amount
	else
		return ITEM_INTERACT_BLOCKING
	if(water <= 0)
		to_chat(user, span_warning("This jacuzzi module is empty."))
		return ITEM_INTERACT_BLOCKING
	var/amount = min(10, water, container.reagents.maximum_volume - container.reagents.total_volume)
	if(amount <= 0)
		return ITEM_INTERACT_BLOCKING
	// Primera's add_reagent returns the actual volume accepted, not a boolean.
	var/transferred = container.reagents.add_reagent(/datum/reagent/water, amount)
	if(transferred <= 0)
		return ITEM_INTERACT_BLOCKING
	var/remaining = max(0, water - transferred)
	playsound(target, 'sound/effects/slosh.ogg', 25, TRUE)
	to_chat(user, span_notice("You scoop [transferred] units of water from the jacuzzi ([remaining]/[JACUZZI_CAPACITY] remaining)."))
	// Preserve the existing baseturf stack and air when changing the top turf.
	var/old_rim = jacuzzi_get_rim(target)
	var/turf/open/floor/jacuzzi/result
	if(remaining <= 0)
		result = target.ChangeTurf(/turf/open/floor/jacuzzi, flags = CHANGETURF_INHERIT_AIR)
	else if(istype(target, /turf/open/floor/jacuzzi/partial))
		result = target
	else
		result = target.ChangeTurf(/turf/open/floor/jacuzzi/partial, flags = CHANGETURF_INHERIT_AIR)
	if(istype(result))
		result.water_amount = remaining
		jacuzzi_set_rim(result, old_rim)
		QUEUE_SMOOTH(result)
		QUEUE_SMOOTH_NEIGHBORS(result)
	return ITEM_INTERACT_SUCCESS

#undef JACUZZI_CAPACITY
