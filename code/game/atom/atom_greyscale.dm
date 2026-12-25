/atom
	///The config type to use for greyscaled sprites. Both this and greyscale_colors must be assigned to work.
	var/greyscale_config
	///A string of hex format colors to be used by greyscale sprites, ex: "#0054aa#badcff"
	var/greyscale_colors

/// Handles updates to greyscale value updates.
/// The colors argument can be either a list or the full color string.
/// Child procs should call parent last so the update happens after all changes.
/atom/proc/set_greyscale(list/colors, new_config)
	SHOULD_CALL_PARENT(TRUE)
	if(istype(colors))
		colors = colors.Join("")
	if(!isnull(colors) && greyscale_colors != colors) // If you want to disable greyscale stuff then give a blank string
		greyscale_colors = colors

	if(!isnull(new_config) && greyscale_config != new_config)
		greyscale_config = new_config

	update_greyscale()

/// Checks if this atom uses the GAGS system and if so updates the icon
/atom/proc/update_greyscale()
	SHOULD_CALL_PARENT(TRUE)
	if(greyscale_colors && greyscale_config)
		icon = SSgreyscale.GetColoredIconByType(greyscale_config, greyscale_colors)
	if(!smoothing_flags) // This is a bitfield but we're just checking that some sort of smoothing is happening
		return
	update_atom_colour()
	QUEUE_SMOOTH(src)

/// Creates a value-type material color profile. Each channel is one presence digit followed by #RRGGBB.
/// The channel order is defined by the material; assignment copies the value without sharing mutable data.
/proc/make_material_color_profile(list/colors, list/active_channels)
	var/profile = ""
	for(var/index in 1 to length(colors))
		var/present = index == 1 || isnull(active_channels) || active_channels[index]
		var/channel_color = uppertext(sanitize_hexcolor(colors[index] || colors[1] || COLOR_WHITE, include_crunch = TRUE))
		profile += "[present ? 1 : 0][channel_color]"
	return profile

/// Returns the original color, even for an inactive channel.
/proc/material_color_profile_channel(profile, channel)
	var/start = (channel - 1) * 8 + 1
	return copytext(profile, start + 1, start + 8)

/// Whether a channel has a corresponding feature in the source material.
/proc/material_color_profile_has_channel(profile, channel)
	var/start = (channel - 1) * 8 + 1
	return copytext(profile, start, start + 1) == "1"

/// GAGS color string. Inactive channels use the first channel without discarding their original colors.
/proc/material_color_profile_gags(profile)
	var/colors = ""
	var/base_color = material_color_profile_channel(profile, 1)
	for(var/channel in 1 to (length(profile) / 8))
		colors += material_color_profile_has_channel(profile, channel) ? material_color_profile_channel(profile, channel) : base_color
	return colors
