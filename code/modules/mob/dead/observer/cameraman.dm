/// Session-only recording controls, owned by one observer and discarded on logout.
/datum/cameraman
	/// Ghost using these controls.
	var/mob/dead/observer/owner
	/// Client whose skin and zoom must be restored on transfer.
	var/client/viewer
	/// Whether the ghost's own appearance is hidden.
	var/hidden = FALSE
	/// Whether speech is positioned relative to the camera.
	var/position_tts = TRUE
	/// Normalized movement speed: human running (0) through normal ghost movement (1).
	var/speed = 1
	/// Tile scale relative to Fit; cleared during teardown to restore normal zoom preferences.
	var/tile_scale = 1
	/// Whether the entire right sidebar is hidden.
	var/sidebar_hidden = FALSE
	/// Original right pane, restored when leaving ghost mode.
	var/sidebar_pane
	/// Original native resize handler, restored on teardown.
	var/map_resize_handler
	/// Whether Fit uses letterboxing or fills the available space.
	var/fit_letterbox = TRUE
	/// Discards obsolete asynchronous size queries.
	var/zoom_request_id = 0
	/// Shown-sidebar width as a fraction of the main split, preserving the Fit reference when hidden.
	var/sidebar_map_fraction = 1
	/// User-selected base framing offsets, independent of the view grown to fill the screen.
	var/base_view_width = 0
	/// Vertical base framing offset.
	var/base_view_height = 0
	/// Avoids scheduling a second zoom update for our own effective-view change.
	var/updating_view = FALSE
	/// Whether server view limits prevent filling the map control at the chosen scale.
	var/view_capped = FALSE
	/// Original sight flags.
	var/saved_sight
	/// Original lighting cutoff.
	var/saved_lighting
	/// Original data HUD selection.
	var/saved_huds
	/// Original screen control layout.
	var/saved_interface
	/// Original viewport offsets.
	var/list/saved_view
	/// Original appearance alpha, including ghost image overrides.
	var/list/saved_alpha
	/// Whether other ghosts are hidden for this viewer.
	var/hide_ghosts = FALSE
	/// Client-only blank appearances; rebuilt by the existing ghost image refresh.
	var/list/ghost_masks = list()
	/// Whether recording clutter is currently suppressed.
	var/clean_frame = FALSE
	/// Visibility state immediately before entering clean frame.
	var/list/clean_saved
	/// Three connection-local camera presets (speed, scale and view offsets).
	var/list/presets = list(null, null, null)
	/// Prevents overlapping target selection dialogs.
	var/choosing_target = FALSE

/datum/cameraman/New(mob/dead/observer/owner)
	src.owner = owner
	viewer = owner.client
	saved_sight = owner.sight
	saved_lighting = owner.lighting_cutoff
	saved_huds = owner.ghost_hud_flags & GHOST_DATA_HUDS
	saved_interface = owner.hud_used.hud_version
	saved_view = list(viewer.view_size.width, viewer.view_size.height)
	base_view_width = saved_view[1]
	base_view_height = saved_view[2]
	saved_alpha = list(owner.alpha, owner.ghostimage_default.alpha, owner.ghostimage_simple.alpha)
	var/list/skin_state = params2list(winget(viewer, "[SKIN_MAINWINDOW_SPLIT];[SKIN_MAPWINDOW_MAP]", "right;on-size;letterbox;size"))
	sidebar_pane = skin_state["[SKIN_MAINWINDOW_SPLIT].right"]
	sidebar_hidden = !length(sidebar_pane)
	map_resize_handler = skin_state["[SKIN_MAPWINDOW_MAP].on-size"]
	fit_letterbox = skin_state["[SKIN_MAPWINDOW_MAP].letterbox"] != "false"
	var/list/map_size = splittext(skin_state["[SKIN_MAPWINDOW_MAP].size"], "x")
	var/list/split_size = splittext(skin_state["[SKIN_MAINWINDOW_SPLIT].size"], "x")
	if(length(map_size) == 2 && length(split_size) == 2 && text2num(split_size[1]) > 0)
		sidebar_map_fraction = text2num(map_size[1]) / text2num(split_size[1])
	if(QDELETED(owner) || owner.client != viewer)
		return
	winset(viewer, SKIN_MAPWINDOW_MAP, "on-size=cameraman-resize")

/datum/cameraman/Destroy()
	if(clean_frame)
		set_clean_frame(FALSE)
	if(viewer)
		viewer.images -= ghost_masks
	ghost_masks.Cut()
	hide_ghosts = FALSE
	if(owner)
		owner.alpha = saved_alpha[1]
		owner.ghostimage_default?.alpha = saved_alpha[2]
		owner.ghostimage_simple?.alpha = saved_alpha[3]
		owner.sight = saved_sight
		owner.lighting_cutoff = saved_lighting
		if((owner.ghost_hud_flags & GHOST_DATA_HUDS) != saved_huds)
			owner.toggle_ghost_hud_flag(GHOST_DATA_HUDS)
		owner.hud_used?.show_hud(saved_interface)
		owner.update_sight()
	if(viewer)
		winset(viewer, SKIN_MAINWINDOW_SPLIT, "right=[sidebar_pane]")
		winset(viewer, SKIN_MAPWINDOW_MAP, list("on-size" = map_resize_handler))
		tile_scale = null
		viewer.view_size.setBoth(saved_view[1], saved_view[2])
	owner = null
	viewer = null
	return ..()

/datum/cameraman/ui_state(mob/user)
	return GLOB.observer_state

/datum/cameraman/ui_status(mob/user, datum/ui_state/state)
	if(user != owner || user.client != viewer)
		return UI_CLOSE
	return ..()

/datum/cameraman/ui_interact(mob/user, datum/tgui/ui)
	if(ui_status(user, ui_state(user)) <= UI_CLOSE)
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "Cameraman", "Cameraman")
		ui.open()

/datum/cameraman/ui_data(mob/user)
	return list(
		"hidden" = hidden,
		"huds" = !!(owner.ghost_hud_flags & GHOST_DATA_HUDS),
		"wallhack" = !!(owner.sight & SEE_TURFS),
		"night_vision" = owner.lighting_cutoff == LIGHTING_CUTOFF_FULLBRIGHT,
		"interface" = owner.hud_used.hud_version != HUD_STYLE_NOHUD,
		"stat_panel" = !sidebar_hidden,
		"position_tts" = position_tts,
		"hide_ghosts" = hide_ghosts,
		"clean_frame" = clean_frame,
		"following" = owner.orbit_target?.name,
		"choosing_target" = choosing_target,
		"presets" = list(!!presets[1], !!presets[2], !!presets[3]),
		"speed" = speed * 100,
		"tile_scale" = tile_scale,
		"view_range" = base_view_width / 2 + GHOST_MIN_VIEW_RANGE,
		"view_capped" = view_capped,
		"view_locked" = !!(SSlag_switch.measures[DISABLE_GHOST_ZOOM_TRAY] && !viewer.holder),
	)

/datum/cameraman/ui_static_data(mob/user)
	return list("max_view" = viewer.prefs.unlock_content ? GHOST_MAX_VIEW_RANGE_MEMBER : GHOST_MAX_VIEW_RANGE_DEFAULT)

/datum/cameraman/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || ui.user != owner || owner.client != viewer || !isobserver(ui.user))
		return
	if(clean_frame && (action in list("huds", "interface", "stat_panel")))
		return FALSE
	var/value = text2num(params["value"])
	switch(action)
		if("clean_frame")
			set_clean_frame(!clean_frame)
			if(clean_frame)
				ui.close()
		if("hide_ghosts")
			hide_ghosts = !hide_ghosts
			owner.updateghostimages()
		if("follow")
			if(choosing_target)
				return FALSE
			choosing_target = TRUE
			INVOKE_ASYNC(src, PROC_REF(select_follow_target))
		if("stop_follow")
			owner.orbiting?.end_orbit(owner)
			owner.reset_perspective(null)
		if("reset_camera")
			speed = initial(speed)
			tile_scale = initial(tile_scale)
			base_view_width = 0
			base_view_height = 0
			INVOKE_ASYNC(src, PROC_REF(update_zoom))
		if("save_preset", "load_preset")
			var/slot = text2num(params["slot"])
			if(!(slot in list(1, 2, 3)))
				return FALSE
			if(action == "save_preset")
				presets[slot] = list(speed, tile_scale, base_view_width, base_view_height)
			else
				var/list/preset = presets[slot]
				if(!preset || (SSlag_switch.measures[DISABLE_GHOST_ZOOM_TRAY] && !viewer.holder))
					return FALSE
				var/max_offset = 2 * ((viewer.prefs.unlock_content ? GHOST_MAX_VIEW_RANGE_MEMBER : GHOST_MAX_VIEW_RANGE_DEFAULT) - GHOST_MIN_VIEW_RANGE)
				speed = preset[1]
				tile_scale = preset[2]
				base_view_width = clamp(preset[3], 0, max_offset)
				base_view_height = clamp(preset[4], 0, max_offset)
				INVOKE_ASYNC(src, PROC_REF(update_zoom))
		if("hidden")
			hidden = !hidden
			owner.alpha = hidden ? 0 : saved_alpha[1]
			owner.ghostimage_default.alpha = hidden ? 0 : saved_alpha[2]
			owner.ghostimage_simple.alpha = hidden ? 0 : saved_alpha[3]
		if("huds")
			owner.toggle_ghost_hud_flag(GHOST_DATA_HUDS)
		if("wallhack")
			owner.sight ^= SEE_TURFS|SEE_MOBS|SEE_OBJS
			owner.update_sight()
		if("night_vision")
			owner.lighting_cutoff = owner.lighting_cutoff == LIGHTING_CUTOFF_FULLBRIGHT ? LIGHTING_CUTOFF_VISIBLE : LIGHTING_CUTOFF_FULLBRIGHT
			owner.update_sight()
		if("interface")
			owner.hud_used.show_hud(owner.hud_used.hud_version == HUD_STYLE_NOHUD ? HUD_STYLE_STANDARD : HUD_STYLE_NOHUD)
		if("stat_panel")
			sidebar_hidden = !sidebar_hidden
			apply_sidebar()
		if("position_tts")
			position_tts = !position_tts
			owner.update_sight()
		if("speed")
			if(!isnum(value))
				return FALSE
			speed = clamp(value, 0, 100) / 100
		if("tile_scale")
			return set_tile_scale(value)
		if("view_range")
			return set_view_range(value)
		else
			return FALSE
	return TRUE

/// Tests the actual camera view at delivery time, including walls and the current viewport.
/datum/cameraman/proc/can_see_source(atom/source)
	if(!owner?.client || owner.client != viewer || !source || !viewer.eye)
		return FALSE
	// The client combines the camera perspective with the ghost's visual capabilities.
	return source in view(viewer.view, viewer)

GAME_VERB_PROC(/mob/dead/observer, cameraman_controls, "Cameraman", null)
	if(!cameraman)
		if(cameraman_initializing)
			return
		cameraman_initializing = TRUE
		cameraman = new(src)
		cameraman_initializing = FALSE
		if(QDELETED(src) || !client)
			QDEL_NULL(cameraman)
			return
		client?.view_size.apply()
	cameraman.ui_interact(src)

GAME_VERB_HIDDEN(/client, cameraman_resize, "cameraman-resize")
	if(!isobserver(mob))
		return
	var/mob/dead/observer/ghost = mob
	ghost.cameraman?.update_zoom(TRUE)

/// Opens recording controls even when the on-screen interface is hidden.
/datum/keybinding/mob/cameraman
	hotkey_keys = list("CtrlShiftC")
	name = "cameraman"
	full_name = "Cameraman controls"
	description = "Open the ghost recording panel."
	keybind_signal = COMSIG_KB_MOB_CAMERAMAN_DOWN

/datum/keybinding/mob/cameraman/can_use(client/user)
	return isobserver(user.mob)

/datum/keybinding/mob/cameraman/down(client/user, turf/target, mousepos_x, mousepos_y)
	. = ..()
	if(.)
		return
	if(!isobserver(user.mob))
		return FALSE
	var/mob/dead/observer/ghost = user.mob
	ghost.cameraman_controls()
	return TRUE

/// Spatial TTS with visibility-based eligibility and no distance or atmospheric attenuation.
/datum/threed_sound/cameraman
	/// Client whose perspective drives this playback.
	var/client/camera_client
	/// Separately tracked eye when observing another mob.
	var/atom/camera_eye

/datum/threed_sound/cameraman/New(atom/new_parent, sound/new_sound, list/current_listeners, can_add_new_listeners = FALSE, volume = 50, sound_range = SOUND_RANGE, sound_length = 5 SECONDS, channel, preference_volume, preference_signal, falloff_exponent = SOUND_FALLOFF_EXPONENT, falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE, pressure_affected = TRUE, stop_channel_on_cleanup = TRUE)
	..()
	if(QDELETED(src))
		return
	for(var/mob/listener as anything in listeners)
		camera_client = listener.client
		RegisterSignals(listener, list(COMSIG_VIEWDATA_UPDATE, COMSIG_MOB_UPDATE_SIGHT), PROC_REF(on_moved))
		RegisterSignal(camera_client, COMSIG_CLIENT_SET_EYE, PROC_REF(on_camera_changed))
		RegisterSignal(camera_client, COMSIG_QDELETING, PROC_REF(parent_delete))
		on_camera_changed(camera_client, null, camera_client.eye)

/datum/threed_sound/cameraman/Destroy()
	if(camera_eye)
		UnregisterSignal(camera_eye, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
	camera_eye = null
	if(camera_client)
		UnregisterSignal(camera_client, list(COMSIG_CLIENT_SET_EYE, COMSIG_QDELETING))
	camera_client = null
	return ..()

/// Rebinds movement tracking when the ghost starts or stops observing another eye.
/datum/threed_sound/cameraman/proc/on_camera_changed(client/source, atom/old_eye, atom/new_eye)
	SIGNAL_HANDLER
	if(camera_eye)
		UnregisterSignal(camera_eye, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
	camera_eye = null
	if(new_eye && new_eye != parent && !(new_eye in listeners))
		camera_eye = new_eye
		RegisterSignal(camera_eye, COMSIG_MOVABLE_MOVED, PROC_REF(on_moved))
		RegisterSignal(camera_eye, COMSIG_QDELETING, PROC_REF(on_camera_deleted))
	update_all()

/// Releases an observed eye immediately when it is deleted.
/datum/threed_sound/cameraman/proc/on_camera_deleted(datum/source)
	SIGNAL_HANDLER
	UnregisterSignal(camera_eye, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
	camera_eye = null

/datum/threed_sound/cameraman/update_listener(mob/listener)
	var/mob/dead/observer/ghost = listener
	var/datum/cameraman/controls = ghost.cameraman
	var/sound/output = sound(our_sound)
	output.status = (listeners[listener] & SOUND_UPDATE) | (our_sound.status & SOUND_STREAM)
	output.volume = 0
	if(controls?.can_see_source(parent) && !HAS_TRAIT(ghost, TRAIT_DEAF))
		output.volume = ghost.client.prefs.read_preference(preference_volume)
		if(controls.position_tts)
			var/turf/camera = get_turf(ghost.client.eye)
			var/turf/source = get_turf(parent)
			// Normalize to retain direction without introducing BYOND distance attenuation.
			var/distance = max(1, get_dist(camera, source))
			output.x = (source.x - camera.x) / distance
			output.z = (source.y - camera.y) / distance
		else
			output.x = 0
			output.z = 0
	SEND_SOUND(listener, output)
