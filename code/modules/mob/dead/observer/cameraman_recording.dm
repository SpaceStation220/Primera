/// Applies tile scale from either the panel or native map wheel through the same bounded path.
/datum/cameraman/proc/set_tile_scale(value)
	if(!isnum(value) || !owner?.client || owner.client != viewer || isnull(tile_scale))
		return FALSE
	var/new_scale = clamp(round(value, 0.1), 0.1, 9)
	if(new_scale == tile_scale)
		return FALSE
	tile_scale = new_scale
	INVOKE_ASYNC(src, PROC_REF(update_zoom))
	SStgui.update_uis(src)
	return TRUE

/// Applies base framing from the panel or Shift+wheel without bypassing server view limits.
/datum/cameraman/proc/set_view_range(value)
	if(!isnum(value) || !owner?.client || owner.client != viewer || isnull(tile_scale) || (SSlag_switch.measures[DISABLE_GHOST_ZOOM_TRAY] && !viewer.holder))
		return FALSE
	var/max_view = viewer.prefs.unlock_content ? GHOST_MAX_VIEW_RANGE_MEMBER : GHOST_MAX_VIEW_RANGE_DEFAULT
	var/extra_view = 2 * (clamp(round(value), GHOST_MIN_VIEW_RANGE, max_view) - GHOST_MIN_VIEW_RANGE)
	if(base_view_width == extra_view && base_view_height == extra_view)
		return FALSE
	base_view_width = extra_view
	base_view_height = extra_view
	INVOKE_ASYNC(src, PROC_REF(update_zoom))
	SStgui.update_uis(src)
	return TRUE

/// Updates the complete right sidebar and recalculates Fit after its layout changes.
/datum/cameraman/proc/apply_sidebar()
	winset(viewer, SKIN_MAINWINDOW_SPLIT, list("right" = sidebar_hidden ? "" : (sidebar_pane || "info_and_buttons")))
	INVOKE_ASYNC(src, PROC_REF(update_zoom))

/// Keeps native zoom centered in a fixed map control and loads enough tiles to fill it.
/datum/cameraman/proc/update_zoom(refresh_frame = FALSE)
	if(!owner?.client || owner.client != viewer || isnull(tile_scale))
		return
	zoom_request_id++
	var/request_id = zoom_request_id
	var/client/zoom_client = viewer
	var/list/sizes = params2list(winget(zoom_client, "[SKIN_MAPWINDOW_MAP];[SKIN_MAINWINDOW_SPLIT]", "size"))
	if(QDELETED(src) || !owner?.client || owner.client != zoom_client || request_id != zoom_request_id || isnull(tile_scale))
		return
	var/list/map_size = splittext(sizes["[SKIN_MAPWINDOW_MAP].size"], "x")
	var/list/split_size = splittext(sizes["[SKIN_MAINWINDOW_SPLIT].size"], "x")
	if(length(map_size) != 2 || length(split_size) != 2)
		return
	var/map_width = text2num(map_size[1])
	var/map_height = text2num(map_size[2])
	var/split_width = text2num(split_size[1])
	if(map_width <= 0 || map_height <= 0 || split_width <= 0)
		return
	if(refresh_frame && !sidebar_hidden)
		sidebar_map_fraction = map_width / split_width
	var/list/default_size = getviewsize(zoom_client.view_size.default)
	var/base_width = default_size[1] + base_view_width
	var/base_height = default_size[2] + base_view_height
	// The reference keeps its shown-sidebar proportions when that pane is detached.
	var/fit_width = split_width * sidebar_map_fraction / (base_width * ICON_SIZE_X)
	var/fit_height = map_height / (base_height * ICON_SIZE_Y)
	var/fit_zoom = fit_letterbox ? min(fit_width, fit_height) : max(fit_width, fit_height)
	var/zoom = fit_zoom * tile_scale
	var/required_width = ceil(map_width / (ICON_SIZE_X * zoom))
	var/required_height = ceil(map_height / (ICON_SIZE_Y * zoom))
	// Odd dimensions keep the camera's tile at the exact center.
	required_width += !(required_width % 2)
	required_height += !(required_height % 2)
	var/max_view = zoom_client.prefs.unlock_content ? GHOST_MAX_VIEW_RANGE_MEMBER : GHOST_MAX_VIEW_RANGE_DEFAULT
	var/max_offset = (SSlag_switch.measures[DISABLE_GHOST_ZOOM_TRAY] && !zoom_client.holder) ? 0 : 2 * (max_view - GHOST_MIN_VIEW_RANGE)
	var/desired_width = max(base_width, required_width)
	var/desired_height = max(base_height, required_height)
	view_capped = desired_width > default_size[1] + max_offset || desired_height > default_size[2] + max_offset || zoom_client.view_size.is_suppressed
	var/width_offset = clamp(desired_width - default_size[1], 0, max_offset)
	var/height_offset = clamp(desired_height - default_size[2], 0, max_offset)
	if(!zoom_client.view_size.is_suppressed && (zoom_client.view_size.width != width_offset || zoom_client.view_size.height != height_offset))
		updating_view = TRUE
		zoom_client.view_size.setBoth(width_offset, height_offset)
		updating_view = FALSE
	zoom_client.view_size.zoom = zoom
	winset(zoom_client, SKIN_MAPWINDOW_MAP, "zoom=[zoom]")

/// Saves and restores visibility around a clean recording view without writing preferences.
/datum/cameraman/proc/set_clean_frame(enabled)
	if(clean_frame == enabled)
		return
	if(enabled)
		clean_saved = list(
			"huds" = owner.ghost_hud_flags & GHOST_DATA_HUDS,
			"interface" = owner.hud_used.hud_version,
			"sidebar_hidden" = sidebar_hidden,
			"screentips" = owner.hud_used.screentips_enabled,
		)
	clean_frame = enabled
	if(enabled)
		if(owner.ghost_hud_flags & GHOST_DATA_HUDS)
			owner.toggle_ghost_hud_flag(GHOST_DATA_HUDS)
		owner.hud_used.screentips_enabled = SCREENTIP_PREFERENCE_DISABLED
		owner.hud_used.screentip_text.maptext = ""
		owner.hud_used.show_hud(HUD_STYLE_NOHUD)
		sidebar_hidden = TRUE
	else
		if((owner.ghost_hud_flags & GHOST_DATA_HUDS) != clean_saved["huds"])
			owner.toggle_ghost_hud_flag(GHOST_DATA_HUDS)
		owner.hud_used.screentips_enabled = clean_saved["screentips"]
		owner.hud_used.show_hud(clean_saved["interface"])
		sidebar_hidden = clean_saved["sidebar_hidden"]
		clean_saved = null
	apply_sidebar()
	for(var/plane in list(RUNECHAT_PLANE, BALLOON_CHAT_PLANE, HUD_PLANE, ABOVE_HUD_PLANE))
		for(var/atom/movable/screen/plane_master/master as anything in owner.hud_used.get_true_plane_masters(plane))
			apply_clean_frame(master)
	// Existing bubbles also disappear immediately; their normal timers still own cleanup.
	if(enabled)
		for(var/image/overlay in viewer.images.Copy())
			if(overlay.icon == 'icons/mob/effects/talk.dmi')
				viewer.images -= overlay

/// Applies a named filter to this viewer's planes; new planes use the same hook on show_to().
/datum/cameraman/proc/apply_clean_frame(atom/movable/screen/plane_master/master)
	if(!(master.real_plane in list(RUNECHAT_PLANE, BALLOON_CHAT_PLANE, HUD_PLANE, ABOVE_HUD_PLANE)))
		return
	if(clean_frame)
		master.add_filter("cameraman_clean_frame", 100, list("type" = "color", "color" = "#FFFFFF00"))
	else
		master.remove_filter("cameraman_clean_frame")

/// Rebuilds blank client-side overrides, including ghosts created after hiding was enabled.
/datum/cameraman/proc/update_ghost_masks()
	viewer.images -= ghost_masks
	ghost_masks.Cut()
	if(!hide_ghosts)
		return
	viewer.images -= GLOB.ghost_images_default + GLOB.ghost_images_simple
	for(var/image/ghost_image as anything in GLOB.ghost_images_default)
		var/mob/dead/observer/ghost = ghost_image.loc
		if(ghost == owner || QDELETED(ghost))
			continue
		var/image/mask = image('icons/blanks/32x32.dmi', ghost, "nothing")
		SET_PLANE_EXPLICIT(mask, GHOST_PLANE, ghost)
		mask.appearance_flags = APPEARANCE_UI_IGNORE_ALPHA
		mask.override = TRUE
		ghost_masks += mask
	viewer.images += ghost_masks

/// Uses the existing validated POI picker and orbit component to center on a moving target.
/datum/cameraman/proc/select_follow_target()
	var/datum/callback/validate = CALLBACK(GLOB.orbit_menu, TYPE_PROC_REF(/datum/orbit_menu, validate_mob_poi))
	var/list/targets = SSpoints_of_interest.get_mob_pois(validate)
	var/selection = tgui_input_list(owner, "Select a mob to follow.", "Cameraman", targets)
	if(QDELETED(src))
		return
	choosing_target = FALSE
	if(!selection || owner?.client != viewer || !isobserver(owner))
		return
	var/mob/target = targets[selection]
	if(target == owner || !SSpoints_of_interest.is_valid_poi(target, validate) || (is_secret_level(target.z) && !viewer.holder))
		return
	owner.reset_perspective(null)
	var/matrix/old_transform = matrix(owner.transform)
	if(!owner.orbit(target, 0, FALSE, 20, 36, FALSE))
		return
	owner.SpinAnimation(0, 0)
	owner.transform = old_transform
	owner.orbiting_ref = REF(target)
