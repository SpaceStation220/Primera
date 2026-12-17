#define DINER_MIX_ICON 'modular_bandastation/overmap/icons/diner_mixes.dmi'
#define DINER_MIX_LEVELS 13

/// Pick the strongest tap in a family. A fixed tie order keeps equal parts stable after a transfer.
/proc/diner_mix_primary(list/mix, list/family)
	var/winner
	var/amount = 0
	for(var/key in family)
		if(mix[key] > amount)
			winner = key
			amount = mix[key]
	return winner

/**
 * Compose a serving over the base glass. The tap_art keys match DinerSodaFountain.ts.
 * Each vertical pixel has its own set of clipped animations, shared by every recipe.
 * * mix - volume by string tap id, including the original juices of Triple Citrus
 * * fill - occupied fraction of the container
 * * liquid_color - corrected dispenser pigment in RGB hex
 */
/proc/diner_mix_layers(list/mix, fill, liquid_color)
	. = list()
	if(fill <= 0)
		return

	var/level = clamp(round(fill * DINER_MIX_LEVELS + 0.5), 1, DINER_MIX_LEVELS)
	var/mutable_appearance/liquid = mutable_appearance(DINER_MIX_ICON, "fill_[level]")
	liquid.color = liquid_color
	. += liquid
	. += mutable_appearance(DINER_MIX_ICON, "shade_[level]")

	// One animation per depth, so an elaborate order still fits in a nine-pixel glass.
	var/static/list/ribbons = list("31", "32", "24", "29", "28", "30", "27", "25", "6")
	var/static/list/heads = list("23", "10", "22", "16")
	var/static/list/gas = list("2", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "33")
	var/static/list/left = list("27", "30", "8", "15", "13", "14", "33", "17")
	var/static/list/right = list("25", "6", "5", "9", "12", "11")
	var/static/list/hot = list("22", "4")

	var/total = 0
	for(var/key in mix)
		total += mix[key]
	// Water's surface glint yields to pulp or syrup, even in a diluted drink.
	var/depth_id = diner_mix_primary(mix, ribbons)
	if(!depth_id && mix["1"])
		depth_id = "1"
	if(depth_id)
		var/strength = min(255, round(140 + 460 * mix[depth_id] / total))
		. += mutable_appearance(DINER_MIX_ICON, "depth_[depth_id]_[level]", alpha = strength)
	var/head_id = diner_mix_primary(mix, heads)
	if(head_id)
		. += mutable_appearance(DINER_MIX_ICON, "head_[head_id]_[level]")
	var/gas_id = diner_mix_primary(mix, gas)
	if(gas_id)
		var/carbonation = 0
		for(var/key in gas)
			carbonation += mix[key]
		var/gas_strength = min(255, round(100 + 310 * carbonation / total))
		. += mutable_appearance(DINER_MIX_ICON, "gas_[gas_id]_[level]", alpha = gas_strength)

	// Ice and fresh mint reserve opposite sides. The other slots follow the surface.
	var/left_id = mix["3"] ? "3" : diner_mix_primary(mix, left)
	var/right_id = mix["26"] ? "26" : diner_mix_primary(mix, right)
	if(!left_id && mix["6"] && mix["25"])
		left_id = "lemon"
		right_id = mix["26"] ? "26" : "25"
	if(left_id)
		. += mutable_appearance(DINER_MIX_ICON, "edge_[left_id]_[level]")
	if(right_id)
		. += mutable_appearance(DINER_MIX_ICON, "edge_[right_id]_[level]")

	// Hot steam rises in the middle while cold mist drops over the rim.
	var/hot_id = diner_mix_primary(mix, hot)
	if(hot_id)
		var/heat = 1 - 0.2 * min(1, mix["26"] / 2) - 0.27 * min(1, mix["3"] / 12)
		var/steam = round(heat * min(255, 60 + 180 * fill + 110 * mix[hot_id] / total))
		. += mutable_appearance(DINER_MIX_ICON, "air_[hot_id]", alpha = steam)
	if(mix["26"])
		var/mist = min(255, round(60 + 180 * fill + 160 * mix["26"] / total))
		. += mutable_appearance(DINER_MIX_ICON, "air_26", alpha = mist)
	. += mutable_appearance(DINER_MIX_ICON, "front")

#undef DINER_MIX_LEVELS
#undef DINER_MIX_ICON
