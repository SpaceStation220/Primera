#define NIKO_KNEEL_STEPS 10

/mob/living/silicon/robot
	/// The pilot can reverse the transition before reaching either endpoint.
	var/niko_standby_requested = FALSE
	/// Also the vertical displacement of equipment from its standing position, in pixels.
	var/niko_standby_step = 0
	var/niko_standby_timer

/mob/living/silicon/robot/proc/has_niko_chassis()
	return icon == 'modular_bandastation/borgs/icons/humanoid_borgs.dmi' && model?.cyborg_icon == icon

/mob/living/silicon/robot/proc/can_niko_standby()
	return has_niko_chassis() && stat == STABLE && !incapacitated && !low_power_mode && !is_empty_shell() && !HAS_TRAIT(src, TRAIT_NO_TRANSFORM)

/mob/living/silicon/robot/proc/set_niko_standby(enabled)
	if(niko_standby_requested == enabled || (enabled && !can_niko_standby()))
		return FALSE
	niko_standby_requested = enabled
	if(!enabled && !niko_standby_step)
		reset_niko_standby()
	else if(!niko_standby_timer)
		schedule_niko_standby_step()
	update_icons()
	return TRUE

/mob/living/silicon/robot/proc/schedule_niko_standby_step()
	niko_standby_timer = addtimer(CALLBACK(src, PROC_REF(advance_niko_standby)), 0.1 SECONDS, TIMER_STOPPABLE | TIMER_DELETE_ME)

/mob/living/silicon/robot/proc/advance_niko_standby()
	niko_standby_timer = null
	if(niko_standby_requested && niko_standby_step < NIKO_KNEEL_STEPS)
		niko_standby_step++
		// Hold the last lit pose for one interval before switching off the visor.
		schedule_niko_standby_step()
	else if(!niko_standby_requested && niko_standby_step)
		niko_standby_step--
		if(niko_standby_step)
			schedule_niko_standby_step()
	update_icons()

/mob/living/silicon/robot/proc/reset_niko_standby()
	deltimer(niko_standby_timer)
	niko_standby_timer = null
	niko_standby_step = 0
	niko_standby_requested = FALSE

/mob/living/silicon/robot/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change = TRUE)
	. = ..()
	if(loc != old_loc && (niko_standby_requested || niko_standby_step) && !QDELETED(model))
		reset_niko_standby()
		update_icons()

#undef NIKO_KNEEL_STEPS
