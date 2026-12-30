/datum/unit_test/bartender_slide
	var/list/spun_items = list()
	var/list/spin_durations = list()
	var/list/spin_turfs = list()
	var/list/spin_during_fall = list()

/datum/unit_test/bartender_slide/proc/record_spin(atom/source, speed, loops)
	SIGNAL_HANDLER
	if(loops == 1)
		spun_items[source] = (isnull(spun_items[source]) ? 0 : spun_items[source]) + 1
		spin_durations[source] = speed
		spin_turfs[source] = get_turf(source)
		var/datum/component/bartender_slide/slide = source.GetComponent(/datum/component/bartender_slide)
		spin_during_fall[source] = !!(slide?.fall_spin_started && !slide.slide_sound && !slide.landing && slide.segment_turf == get_turf(source) && slide.segment_start_time == world.time && slide.segment_duration == speed)

/datum/unit_test/bartender_slide/Run()
	var/turf/user_turf = run_loc_floor_bottom_left
	var/turf/start_turf = get_step(user_turf, NORTH)
	var/turf/side_turf = get_step(start_turf, EAST)
	var/turf/edge_turf = get_step(side_turf, EAST)
	var/obj/structure/table/start_table = allocate(/obj/structure/table, start_turf)
	var/obj/structure/table/side_table = allocate(/obj/structure/table, side_turf)
	var/mob/living/carbon/human/bartender = allocate(/mob/living/carbon/human/consistent, user_turf)
	var/mob/living/carbon/human/customer = allocate(/mob/living/carbon/human/consistent, get_step(side_turf, SOUTH))
	// The glasses retain only their native safe-throw trait, not our HUD action.
	var/obj/item/clothing/glasses/sunglasses/reagent/goggles = allocate(/obj/item/clothing/glasses/sunglasses/reagent)
	TEST_ASSERT(bartender.equip_to_slot_if_possible(goggles, ITEM_SLOT_EYES), "The bartender must be able to wear the beer goggles.")
	TEST_ASSERT(HAS_TRAIT(bartender, TRAIT_BOOZE_SLIDER), "The beer goggles must grant their native trait.")
	var/datum/action/cooldown/bartender_slide/action = locate() in bartender.actions
	TEST_ASSERT_NULL(action, "The glasses alone must not grant the new action.")
	TEST_ASSERT(bartender.dropItemToGround(goggles), "The glasses must be removable.")

	var/obj/item/skillchip/drunken_brawler/chip = allocate(/obj/item/skillchip/drunken_brawler)
	TEST_ASSERT_NULL(bartender.implant_skillchip(chip), "Force Addiction should implant normally.")
	TEST_ASSERT_NULL(chip.try_activate_skillchip(silent = TRUE, force = TRUE), "The skillchip should activate.")
	TEST_ASSERT(HAS_TRAIT(bartender, TRAIT_DRUNKEN_BRAWLER), "Force Addiction must retain its original combat trait.")
	TEST_ASSERT(!HAS_TRAIT(bartender, TRAIT_BOOZE_SLIDER), "Force Addiction must not grant the glasses' safe-throw trait.")
	action = locate() in bartender.actions
	TEST_ASSERT_NOTNULL(action, "The active chip must grant the slide button without glasses.")
	TEST_ASSERT_EQUAL(action.cooldown_time, 1 SECONDS, "Sliding must have a one second cooldown.")

	// The original glasses cannot grant or retain the chip-only ability.
	TEST_ASSERT(bartender.equip_to_slot_if_possible(goggles, ITEM_SLOT_EYES), "The bartender should be able to wear the goggles again.")
	TEST_ASSERT(action.Trigger(bartender), "The active chip should permit targeting.")
	chip.try_deactivate_skillchip(silent = TRUE, force = TRUE)
	TEST_ASSERT(!HAS_TRAIT(bartender, TRAIT_DRUNKEN_BRAWLER), "The combat trait must still be removed on deactivation.")
	TEST_ASSERT(HAS_TRAIT(bartender, TRAIT_BOOZE_SLIDER), "The glasses must retain their normal trait.")
	TEST_ASSERT(!(action in bartender.actions), "Deactivating the chip must hide the button even with glasses.")
	TEST_ASSERT_NULL(bartender.click_intercept, "Deactivating the chip must cancel targeting.")
	TEST_ASSERT(!action.IsAvailable(), "The removed action must be unavailable.")
	TEST_ASSERT(!action.Activate(side_table), "Direct activation without the active chip must be rejected.")
	TEST_ASSERT_NULL(chip.try_activate_skillchip(silent = TRUE, force = TRUE), "Reactivating the chip should restore the action.")
	TEST_ASSERT(bartender.dropItemToGround(goggles), "Removing the glasses must not affect the chip's action.")
	TEST_ASSERT(action in bartender.actions, "The slide action must work with Force Addiction alone.")

	var/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test/glass = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test)
	glass.reagents.add_reagent(/datum/reagent/water, 10)
	var/normal_movement_animation = glass.animate_movement
	TEST_ASSERT_EQUAL(glass.bartender_slide_launch_sound(), 'sound/items/handling/drinkglass_drop.ogg', "Glass must retain its legacy placement fallback.")
	TEST_ASSERT(bartender.put_in_active_hand(glass), "The bartender must hold the glass.")
	bartender.set_combat_mode(FALSE)
	bartender.setDir(NORTH)
	TEST_ASSERT(action.Trigger(bartender), "The action should enter targeting mode.")
	action.InterceptClickOn(bartender, null, start_table)
	TEST_ASSERT_EQUAL(bartender.get_active_held_item(), glass, "Clicking the front table must not start the slide.")
	TEST_ASSERT_EQUAL(bartender.click_intercept, action, "An invalid target should keep targeting active.")
	var/launch_time = world.time
	TEST_ASSERT(action.InterceptClickOn(bartender, "icon-x=22;icon-y=9", side_table), "The adjacent side table should be a valid target.")
	TEST_ASSERT_NULL(bartender.click_intercept, "A successful launch must end targeting mode.")
	TEST_ASSERT_EQUAL(glass.loc, start_turf, "The item must start on the table in front of the bartender.")

	var/datum/component/bartender_slide/glass_slide = glass.GetComponent(/datum/component/bartender_slide)
	TEST_ASSERT_NOTNULL(glass_slide, "The component should be registered.")
	var/datum/sound_token/motion_token = glass_slide.slide_sound
	TEST_ASSERT_NOTNULL(motion_token, "The one-shot slide sound should start immediately with sliding.")
	TEST_ASSERT(!motion_token.repeating, "The slide sound must not repeat.")
	TEST_ASSERT(motion_token.delete_on_end, "The one-shot token must delete itself after playback.")
	TEST_ASSERT_EQUAL(motion_token.volume, 12, "Slide foley must remain quieter than normal impacts.")
	TEST_ASSERT_EQUAL(motion_token.source, glass, "The sound must follow the container, not the bartender.")
	TEST_ASSERT_EQUAL(glass.animate_movement, NO_STEPS, "Native tile glide must be disabled while pixel animation drives the slide.")
	TEST_ASSERT_EQUAL(glass_slide.segment_start_time, launch_time, "The slide must start during activation, not after a placement timer.")
	TEST_ASSERT_EQUAL(glass_slide.segment_start_x, glass.base_pixel_x + 6, "The first placement must use the clicked X coordinate.")
	TEST_ASSERT_EQUAL(glass_slide.segment_duration, max(world.tick_lag, (0.5 SECONDS) * (10 / ICON_SIZE_X)), "The initial partial tile must use the new slide speed.")
	TEST_ASSERT_EQUAL(glass.pixel_y, glass.base_pixel_y - 7, "The first placement must use the clicked Y coordinate.")

	TEST_ASSERT_EQUAL(glass.slide_placement_sounds, 1, "The launch must retain the ordinary placement sound.")
	TEST_ASSERT_EQUAL(glass.slide_surface_selections, 1, "Exactly one surface sound must be selected at launch.")
	TEST_ASSERT_EQUAL(glass.slide_launch_sounds, 0, "Eligible vessels must not play the old launch cue as well.")

	var/cooldown_end = action.next_use_time
	chip.try_deactivate_skillchip(silent = TRUE, force = TRUE)
	TEST_ASSERT(!(action in bartender.actions), "Deactivating the chip must remove the button immediately.")
	TEST_ASSERT_NULL(chip.try_activate_skillchip(silent = TRUE, force = TRUE), "Reactivating the chip should succeed.")
	TEST_ASSERT(action in bartender.actions, "Reactivation must restore the same action.")
	TEST_ASSERT_EQUAL(action.next_use_time, cooldown_end, "Reactivating must not reset the one-second cooldown.")

	var/deadline = world.time + 4 SECONDS
	UNTIL(glass.loc == side_turf || QDELETED(glass) || world.time >= deadline)
	TEST_ASSERT_EQUAL(glass.loc, side_turf, "The item must reach the adjacent table before falling.")
	TEST_ASSERT_EQUAL(glass.slide_surface_selections, 1, "Crossing table boundaries must not restart the sound.")
	TEST_ASSERT(QDELETED(motion_token) || glass_slide.slide_sound == motion_token, "Crossing a boundary must not create another token.")
	TEST_ASSERT_EQUAL(glass.reagents.total_volume, 10, "Liquids should not spill during the slide.")
	TEST_ASSERT_EQUAL(glass.pixel_y, glass.base_pixel_y - 7, "The next table must preserve the perpendicular click position.")
	TEST_ASSERT_EQUAL(glass_slide.segment_start_x, glass.base_pixel_x - ICON_SIZE_X * 0.5, "The tile boundary must rebase to the same world coordinate.")
	TEST_ASSERT_EQUAL(glass.animate_movement, NO_STEPS, "Crossing a table must not restore native tile glide.")
	TEST_ASSERT_EQUAL(glass_slide.segment_duration, max(world.tick_lag, 0.5 SECONDS), "A full table must take 0.5 seconds.")
	TEST_ASSERT_NULL(glass.throwing, "The sliding glass must remain an ordinary pickable item.")
	glass.attack_hand(customer, list())
	TEST_ASSERT_EQUAL(customer.get_active_held_item(), glass, "Another player must be able to pick up a sliding glass.")
	TEST_ASSERT_NULL(glass.GetComponent(/datum/component/bartender_slide), "Pickup must cancel the slide.")
	TEST_ASSERT(QDELETED(motion_token), "Pickup must stop the slide sound for every listener.")
	TEST_ASSERT_EQUAL(glass.animate_movement, normal_movement_animation, "Pickup must restore the item movement renderer.")

	// Wait for the normal ability cooldown, then let a second glass fall.
	deadline = world.time + 4 SECONDS
	UNTIL(action.IsAvailable() || world.time >= deadline)
	TEST_ASSERT(action.IsAvailable(), "The cooldown should expire.")
	var/obj/item/reagent_containers/cup/glass/drinkingglass/unclaimed = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass)
	unclaimed.reagents.add_reagent(/datum/reagent/water, 10)
	RegisterSignal(unclaimed, COMSIG_ATOM_SPIN_ANIMATION, PROC_REF(record_spin))
	bartender.set_combat_mode(TRUE)
	TEST_ASSERT(bartender.put_in_active_hand(unclaimed), "The bartender must hold the second glass.")
	TEST_ASSERT(action.Trigger(bartender, target = side_table), "The unclaimed glass should slide.")
	var/datum/component/bartender_slide/fast_slide = unclaimed.GetComponent(/datum/component/bartender_slide)
	TEST_ASSERT_NOTNULL(fast_slide, "The combat-mode glass should have a slide component.")
	TEST_ASSERT_EQUAL(fast_slide.step_delay, 0.2 SECONDS, "Combat mode must use 0.2 seconds per tile.")
	bartender.set_combat_mode(FALSE)
	deadline = world.time + 6 SECONDS
	UNTIL(unclaimed.loc == side_turf || QDELETED(unclaimed) || world.time >= deadline)
	TEST_ASSERT_EQUAL(unclaimed.loc, side_turf, "The combat-mode glass must reach the second table.")
	TEST_ASSERT_EQUAL(fast_slide.segment_duration, max(world.tick_lag, 0.2 SECONDS), "The launch speed must remain fixed after toggling combat mode.")
	UNTIL(QDELETED(unclaimed) || world.time >= deadline)
	TEST_ASSERT(QDELETED(unclaimed), "Glass must break after its rotation.")
	TEST_ASSERT_EQUAL(spun_items[unclaimed], 1, "Glass must perform exactly one full rotation.")
	TEST_ASSERT_EQUAL(spin_durations[unclaimed], max(world.tick_lag, 0.15 SECONDS), "Glass should use the short fall duration, not the old half-second delay.")
	TEST_ASSERT_EQUAL(spin_turfs[unclaimed], edge_turf, "Its rotation should occur past the counter.")
	TEST_ASSERT(spin_during_fall[unclaimed], "Rotation must occur during floor motion, with no active slide audio.")
	var/obj/item/broken_bottle/fragments = locate() in edge_turf
	TEST_ASSERT_NOTNULL(fragments, "The glass fragments must be on the first tile past the counter.")
	var/fragment_travel = fragments.pixel_x - fragments.base_pixel_x + ICON_SIZE_X * 0.5
	TEST_ASSERT(fragment_travel >= 5 && fragment_travel <= 15, "The fragments must land 5–15 pixels into the floor.")
	TEST_ASSERT_EQUAL(customer.get_active_held_item(), glass, "The collected glass must remain in the customer's hand.")
	TEST_ASSERT_EQUAL(glass.reagents.total_volume, 10, "The collected glass must retain its contents.")

	deadline = world.time + 4 SECONDS
	UNTIL(action.IsAvailable() || world.time >= deadline)
	var/obj/item/reagent_containers/cup/bucket/bucket = allocate(/obj/item/reagent_containers/cup/bucket)
	bucket.reagents.add_reagent(/datum/reagent/water, 10)
	var/normal_bucket_animation = bucket.animate_movement
	RegisterSignal(bucket, COMSIG_ATOM_SPIN_ANIMATION, PROC_REF(record_spin))
	TEST_ASSERT_EQUAL(bucket.bartender_slide_liquid_sound(), SFX_DEFAULT_LIQUID_SLOSH, "A filled bucket should use the same slosh as a jerrycan.")
	TEST_ASSERT_EQUAL(bucket.bartender_slide_launch_sound(), SFX_DEFAULT_LIQUID_SLOSH, "A bucket must use the jerrycan sound at launch.")
	TEST_ASSERT(bartender.put_in_active_hand(bucket), "The bartender must hold the bucket.")
	TEST_ASSERT(action.Trigger(bartender, target = side_table), "Non-glass reagent containers must slide too.")
	var/datum/component/bartender_slide/bucket_slide = bucket.GetComponent(/datum/component/bartender_slide)
	TEST_ASSERT_NULL(bucket_slide.slide_sound, "Buckets must not play the new sound or the old crawl loop.")
	deadline = world.time + 6 SECONDS
	UNTIL(bucket.loc == edge_turf || QDELETED(bucket) || world.time >= deadline)
	var/datum/component/bartender_slide/falling = bucket.GetComponent(/datum/component/bartender_slide)
	if(falling)
		TEST_ASSERT_NULL(falling.slide_sound, "No sliding sound should play during the fall animation.")
		TEST_ASSERT_EQUAL(falling.segment_turf, edge_turf, "The final animation belongs to the first floor tile.")
		var/floor_travel = falling.segment_end_x - falling.segment_start_x
		TEST_ASSERT(floor_travel >= 5 && floor_travel <= 15, "The container must travel 5–15 pixels into the floor.")
		TEST_ASSERT_EQUAL(bucket.animate_movement, NO_STEPS, "Landing must not introduce a second native glide.")
	UNTIL(!bucket.GetComponent(/datum/component/bartender_slide) || world.time >= deadline)
	TEST_ASSERT_NULL(bucket.GetComponent(/datum/component/bartender_slide), "The impact must follow the short landing segment.")
	TEST_ASSERT_EQUAL(bucket.animate_movement, normal_bucket_animation, "Floor impact must restore the normal renderer.")
	TEST_ASSERT(!QDELETED(bucket), "The bucket must not break.")
	TEST_ASSERT_EQUAL(bucket.loc, edge_turf, "The bucket must land past the edge.")
	var/bucket_travel = bucket.pixel_x - bucket.base_pixel_x + ICON_SIZE_X * 0.5
	TEST_ASSERT(bucket_travel >= 5 && bucket_travel <= 15, "The bucket must land 5–15 pixels into the floor.")
	TEST_ASSERT_EQUAL(bucket.reagents.total_volume, 0, "An open bucket must spill on impact.")
	TEST_ASSERT(bucket in spun_items, "A surviving container must receive the native throw spin when it lands.")
	TEST_ASSERT_NULL(bucket.bartender_slide_liquid_sound(), "An empty container must not play a liquid sound.")

	deadline = world.time + 4 SECONDS
	UNTIL(action.IsAvailable() || world.time >= deadline)
	var/obj/item/reagent_containers/cup/glass/waterbottle/sealed = allocate(/obj/item/reagent_containers/cup/glass/waterbottle)
	var/volume_before = sealed.reagents.total_volume
	TEST_ASSERT_EQUAL(sealed.bartender_slide_liquid_sound(), SFX_PLASTIC_BOTTLE_LIQUID_SLOSH, "Plastic bottles must retain their native liquid sound.")
	RegisterSignal(sealed, COMSIG_ATOM_SPIN_ANIMATION, PROC_REF(record_spin))
	TEST_ASSERT(bartender.put_in_active_hand(sealed), "The bartender must hold the capped bottle.")
	TEST_ASSERT(action.Trigger(bartender, target = side_table), "A capped bottle should be accepted.")
	deadline = world.time + 6 SECONDS
	UNTIL(!sealed.GetComponent(/datum/component/bartender_slide) || world.time >= deadline)
	TEST_ASSERT(!QDELETED(sealed), "The plastic bottle must survive falling.")
	TEST_ASSERT_EQUAL(sealed.loc, edge_turf, "The capped bottle must land past the table.")
	var/sealed_travel = sealed.pixel_x - sealed.base_pixel_x + ICON_SIZE_X * 0.5
	TEST_ASSERT(sealed_travel >= 5 && sealed_travel <= 15, "The closed bottle must stop 5–15 pixels into the first floor tile.")
	TEST_ASSERT_EQUAL(sealed.bartender_slide_launch_sound(), SFX_DEFAULT_LIQUID_SLOSH, "Plastic bottle legacy placement fallback must still resolve to jerrycan slosh.")
	TEST_ASSERT_EQUAL(sealed.reagents.total_volume, volume_before, "The capped bottle must retain its contents.")
	TEST_ASSERT(sealed in spun_items, "A closed plastic bottle must spin upon landing.")
	var/obj/item/reagent_containers/cup/beaker/beaker = allocate(/obj/item/reagent_containers/cup/beaker)
	beaker.reagents.add_reagent(/datum/reagent/water, 20)
	TEST_ASSERT_EQUAL(beaker.bartender_slide_impact_sound(), beaker.drop_sound, "A beaker must keep its own material landing sound.")
	TEST_ASSERT_NULL(beaker.bartender_slide_liquid_sound(), "A beaker must use its own impact sound rather than an extra slosh.")
	TEST_ASSERT_EQUAL(beaker.bartender_slide_launch_sound(), 'sound/items/handling/beaker_place.ogg', "The beaker legacy placement fallback must still resolve to its table placement sound.")
	var/obj/item/reagent_containers/cup/glass/shaker/shaker = allocate(/obj/item/reagent_containers/cup/glass/shaker)
	shaker.reagents.add_reagent(/datum/reagent/water, 20)
	TEST_ASSERT_EQUAL(shaker.bartender_slide_impact_sound(), 'sound/items/handling/materials/metal_drop.ogg', "A shaker must use the same impact sound as an iron sheet.")
	TEST_ASSERT_NULL(shaker.bartender_slide_liquid_sound(), "The shaker should use its metal impact sound.")
	TEST_ASSERT_EQUAL(shaker.bartender_slide_launch_sound(), 'sound/items/handling/materials/metal_drop.ogg', "The shaker motion cue must match metal rods.")

	var/obj/item/reagent_containers/cup/jerrycan/jerrycan = allocate(/obj/item/reagent_containers/cup/jerrycan)
	TEST_ASSERT_EQUAL(jerrycan.bartender_slide_empty_placement_sound(), 'sound/items/handling/materials/plastic_drop.ogg', "An empty jerrycan must use a plastic placement sound.")
	TEST_ASSERT_EQUAL(shaker.bartender_slide_empty_placement_sound(), 'sound/items/handling/materials/metal_drop.ogg', "An empty shaker must use a metal placement sound.")
	TEST_ASSERT_EQUAL(beaker.bartender_slide_empty_placement_sound(), 'sound/items/handling/beaker_place.ogg', "An empty beaker must use its placement sound.")
	TEST_ASSERT_EQUAL(jerrycan.bartender_slide_launch_sound(), 'sound/items/handling/materials/plastic_drop.ogg', "The jerrycan motion cue must match a plastic sheet.")
	var/obj/item/reagent_containers/cup/glass/drinkingglass/shotglass/shot = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass/shotglass)
	shot.reagents.add_reagent(/datum/reagent/water, 10)
	TEST_ASSERT_EQUAL(shot.bartender_slide_launch_sound(), SFX_DEFAULT_LIQUID_SLOSH, "A filled shot glass must retain its legacy safe-throw slosh.")
	var/obj/item/reagent_containers/cup/glass/bottle/bottle = allocate(/obj/item/reagent_containers/cup/glass/bottle)
	bottle.reagents.add_reagent(/datum/reagent/water, 50)
	TEST_ASSERT_EQUAL(bottle.bartender_slide_launch_sound(), SFX_DEFAULT_LIQUID_SLOSH, "A filled glass bottle must retain its legacy safe-throw slosh.")

	// Each requested family must select one of the supplied foley clips.
	var/obj/item/reagent_containers/cup/bottle/medical_bottle = allocate(/obj/item/reagent_containers/cup/bottle)
	var/obj/item/reagent_containers/cup/glass/mug/mug = allocate(/obj/item/reagent_containers/cup/glass/mug)
	var/obj/item/reagent_containers/cup/maunamug/heated_mug = allocate(/obj/item/reagent_containers/cup/maunamug)
	var/obj/item/reagent_containers/cup/soda_cans/cola/can = allocate(/obj/item/reagent_containers/cup/soda_cans/cola)
	var/obj/item/reagent_containers/cup/soup_pot/pot = allocate(/obj/item/reagent_containers/cup/soup_pot)
	var/list/sliding_sounds = list(
		'sound/items/handling/reagent_containers/bartender_slide/glass_slide_02.ogg',
		'sound/items/handling/reagent_containers/bartender_slide/glass_slide_03.ogg',
		'sound/items/handling/reagent_containers/bartender_slide/glass_slide_04.ogg',
	)
	for(var/obj/item/reagent_containers/vessel as anything in list(beaker, bottle, medical_bottle, shot, sealed, mug, heated_mug, can, pot))
		TEST_ASSERT(vessel.bartender_slide_surface_sound() in sliding_sounds, "Requested vessel must use the supplied slide sounds: [vessel.type].")
	TEST_ASSERT_NULL(shaker.bartender_slide_surface_sound(), "Shakers must retain their original cue.")
	TEST_ASSERT_NULL(jerrycan.bartender_slide_surface_sound(), "Jerrycans must retain their original cue.")
	TEST_ASSERT_NULL(bucket.bartender_slide_surface_sound(), "Buckets must retain their original cue.")

	chip.try_deactivate_skillchip(silent = TRUE, force = TRUE)
	TEST_ASSERT(!(action in bartender.actions), "The chip alone must control the ability.")
	TEST_ASSERT(!HAS_TRAIT(bartender, TRAIT_BOOZE_SLIDER), "The glasses' trait must remain absent when no glasses are worn.")
	TEST_ASSERT(customer.equip_to_slot_if_possible(goggles, ITEM_SLOT_EYES), "Another person must be able to wear the goggles normally.")
	var/datum/action/cooldown/bartender_slide/customer_action = locate() in customer.actions
	TEST_ASSERT_NULL(customer_action, "The glasses must not grant the new slide action to another wearer.")

/// Records placement, motion and natural-stop cues independently.
/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test
	var/slide_sloshes = 0
	var/slide_placement_sounds = 0
	var/slide_launch_sounds = 0
	var/slide_surface_selections = 0

/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test/play_drop_sound(volume)
	slide_placement_sounds++
	return ..()

/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test/play_bartender_slide_launch_sound()
	slide_launch_sounds++
	return ..()

/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test/bartender_slide_surface_sound()
	slide_surface_selections++
	return ..()

/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test/play_bartender_slide_slosh()
	slide_sloshes++
	return ..()

// The standard 5x5 test area is too short to exercise the actual ten-table limit.
/datum/unit_test/bartender_slide_range
	var/datum/turf_reservation/counter

/datum/unit_test/bartender_slide_range/Destroy()
	QDEL_LIST(allocated)
	QDEL_NULL(counter)
	return ..()

/datum/unit_test/bartender_slide_range/Run()
	counter = SSmapping.request_turf_block_reservation(13, 3, 1, turf_type_override = /turf/open/indestructible)
	TEST_ASSERT_NOTNULL(counter, "Could not reserve the long counter.")
	var/turf/bottom_left = counter.bottom_left_turfs[1]
	var/turf/start_turf = locate(bottom_left.x + 1, bottom_left.y + 1, bottom_left.z)
	var/turf/tenth_turf = locate(start_turf.x + 9, start_turf.y, start_turf.z)
	var/turf/eleventh_turf = get_step(tenth_turf, EAST)
	for(var/index in 0 to 10)
		allocate(/obj/structure/table, locate(start_turf.x + index, start_turf.y, start_turf.z))

	// Test both speeds on a real row of eleven tables. The starting tile
	// counts as table one, and table eleven must never be reached.
	for(var/combat_mode in list(FALSE, TRUE))
		for(var/liquid_amount in list(0, 10))
			var/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test/glass = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test, start_turf)
			if(liquid_amount)
				glass.reagents.add_reagent(/datum/reagent/water, liquid_amount)
			glass.pixel_y = glass.base_pixel_y + 3
			var/normal_animation = glass.animate_movement
			var/datum/component/bartender_slide/slide = glass.AddComponent(/datum/component/bartender_slide, EAST, combat_mode)
			TEST_ASSERT_NOTNULL(slide, "The long counter needs a slide component.")
			slide.slide_step()
			var/datum/sound_token/range_token = slide.slide_sound
			TEST_ASSERT_NOTNULL(range_token, "A moving container should begin a one-shot slide sound.")
			var/deadline = world.time + 12 SECONDS
			UNTIL(glass.loc == tenth_turf || QDELETED(glass) || world.time >= deadline)
			TEST_ASSERT_EQUAL(glass.loc, tenth_turf, "The container must reach the tenth table.")
			TEST_ASSERT_EQUAL(slide.tables_entered, 10, "Count each supporting tile once, including the launch tile.")
			TEST_ASSERT(QDELETED(range_token), "The short sound should finish naturally before table ten.")
			TEST_ASSERT_NULL(slide.slide_sound, "The sound should not restart after finishing.")
			TEST_ASSERT_EQUAL(glass.slide_surface_selections, 1, "Exactly one sound selection for the entire long slide.")
			UNTIL(!glass.GetComponent(/datum/component/bartender_slide) || QDELETED(glass) || world.time >= deadline)
			TEST_ASSERT(!QDELETED(glass), "The range limit must not break glass.")
			TEST_ASSERT_NULL(glass.GetComponent(/datum/component/bartender_slide), "Movement must stop at table ten.")
			TEST_ASSERT_EQUAL(glass.loc, tenth_turf, "The glass must not enter table eleven.")
			TEST_ASSERT_EQUAL(glass.pixel_x, glass.base_pixel_x, "Stop at the center along the direction of travel.")
			TEST_ASSERT_EQUAL(glass.pixel_y, glass.base_pixel_y + 3, "Stopping must preserve the perpendicular offset.")
			TEST_ASSERT_EQUAL(glass.reagents.total_volume, liquid_amount, "Stopping on a table must not spill contents.")
			TEST_ASSERT_EQUAL(glass.slide_sloshes, liquid_amount ? 1 : 0, "Only a filled container should slosh on stopping.")
			TEST_ASSERT_EQUAL(glass.slide_placement_sounds, liquid_amount ? 0 : 1, "An empty glass should make exactly one native placement sound.")
			TEST_ASSERT(QDELETED(range_token), "Stopping at the limit must leave no active slide sound.")
			TEST_ASSERT_EQUAL(glass.animate_movement, normal_animation, "Stopping must restore normal item movement.")
			qdel(glass)
	TEST_ASSERT_NOTNULL(get_bartender_slide_table(eleventh_turf), "The counter must extend beyond the stopping point.")


	// A blocked step should make the same single sound on the supporting
	// table without falling, breaking glass or spilling its reagents.
	var/obj/structure/obstacle = allocate(/obj/structure, get_step(start_turf, EAST))
	obstacle.density = TRUE
	for(var/liquid_amount in list(0, 1))
		var/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test/blocked = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass/bartender_slide_test, start_turf)
		if(liquid_amount)
			blocked.reagents.add_reagent(/datum/reagent/water, liquid_amount)
		var/datum/component/bartender_slide/blocked_slide = blocked.AddComponent(/datum/component/bartender_slide, EAST, TRUE)
		TEST_ASSERT_NOTNULL(blocked_slide, "A blocked slide should still initialize.")
		blocked_slide.slide_step()
		var/datum/sound_token/blocked_token = blocked_slide.slide_sound
		TEST_ASSERT_NOTNULL(blocked_token, "The slide sound must start before reaching an obstacle.")
		var/deadline = world.time + 3 SECONDS
		UNTIL(!blocked.GetComponent(/datum/component/bartender_slide) || QDELETED(blocked) || world.time >= deadline)
		TEST_ASSERT(!QDELETED(blocked), "A blocker must not cause glass to break.")
		TEST_ASSERT_NULL(blocked.GetComponent(/datum/component/bartender_slide), "A blocked step must stop sliding.")
		TEST_ASSERT_EQUAL(blocked.loc, start_turf, "The blocked container should remain on the supporting table.")
		TEST_ASSERT_EQUAL(blocked.reagents.total_volume, liquid_amount, "Stopping at an obstacle must preserve liquid.")
		TEST_ASSERT_EQUAL(blocked.slide_sloshes, liquid_amount ? 1 : 0, "Only a filled blocked container should slosh.")
		TEST_ASSERT_EQUAL(blocked.slide_placement_sounds, liquid_amount ? 0 : 1, "An empty blocked glass should use its native placement sound once.")
		TEST_ASSERT(QDELETED(blocked_token), "Stopping at an obstacle must cancel the one-shot slide sound.")
		qdel(blocked)
