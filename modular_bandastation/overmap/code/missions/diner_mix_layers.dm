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

/// Use the non-cream ingredients for the hue and the cream fraction for lightness.
/proc/diner_mix_cream_color(list/mixture, liquid_color, cream, body)
	var/list/base = list()
	for(var/list/ingredient as anything in mixture)
		if(ingredient["art"] != 23)
			base += list(ingredient)
	var/list/ink = rgb2num(diner_soda_color(base))
	var/peak = max(ink[1], ink[2], ink[3])
	var/span = max(115, peak - min(ink[1], ink[2], ink[3]))
	for(var/channel in 1 to 3)
		ink[channel] = round(255 * (1 - (peak - ink[channel]) / span) + 0.5)
	var/syrup = rgb(ink[1], ink[2], ink[3])
	var/pastel = rgb_gradient(0.23 + 0.53 * sqrt(cream), 0, syrup, 1, "#fffff9")
	var/toffee = rgb_gradient(cream, 0, "#bd541b", 1, "#ffe798")
	var/hue = clamp((peak - 114) / 58, 0, 1)
	var/flavour = rgb_gradient(hue * hue * (3 - 2 * hue), 0, toffee, 1, pastel)
	var/milk = rgb_gradient(min(1, body * 3), 0, "#fff3c9", 1, flavour)
	return rgb_gradient(min(1, 1.38 * sqrt(cream)), 0, liquid_color, 1, milk)

/**
 * Compose a serving over the base glass. The tap_art keys match DinerSodaFountain.ts.
 * Each vertical pixel has its own set of clipped animations, shared by every recipe.
 * * mix - volume by string tap id, including the original juices of Triple Citrus
 * * fill - occupied fraction of the container
 * * mixture - the dispenser's ingredients, including any off-menu pigments
 */
/obj/item/reagent_containers/cup/glass/drinkingglass/diner/proc/diner_mix_layers(list/mix, fill, list/mixture)
	. = list()
	if(fill <= 0)
		return

	var/total = 0
	for(var/list/ingredient as anything in mixture)
		total += ingredient["volume"]
	if(total <= 0)
		return
	var/liquid_color = diner_soda_color(mixture)
	var/cream = mix["23"] / total
	if(cream)
		liquid_color = diner_mix_cream_color(mixture, liquid_color, cream, (total - mix["23"] - mix["3"]) / total)
	var/sugar = mix["29"] / total
	var/granular = sugar > 0.5
	if(granular)
		liquid_color = rgb_gradient(sugar, 0.5, liquid_color, 1, "#fff8dc")
	var/level = clamp(round(fill * DINER_MIX_LEVELS + 0.5), 1, DINER_MIX_LEVELS)
	var/mutable_appearance/liquid = mutable_appearance(DINER_MIX_ICON, "fill_[level]")
	liquid.color = liquid_color
	. += liquid
	. += mutable_appearance(DINER_MIX_ICON, "shade_[level]")

	// One animation per depth, so an elaborate order still fits in a nine-pixel glass.
	var/static/list/ribbons = list("31", "32", "24", "28", "30", "27", "25", "6")
	var/static/list/heads = list(
		"23" = " под сливочной пенкой", "10" = " под бледно-зелёной пенкой",
		"22" = " под рыжей пенкой", "16" = " под золотистой пенкой",
	)
	var/static/list/gas = list("2", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "33")
	var/static/list/left = list("27", "30", "8", "15", "13", "17")
	var/static/list/right = list("25", "6", "5", "9")
	var/static/list/hot = list("22", "4")

	var/detail = min(1, 0.5 + level / 10)
	// Water's surface glint yields to pulp or syrup, even in a diluted drink.
	var/depth_id = diner_mix_primary(mix, ribbons)
	if(!depth_id && granular)
		depth_id = "29"
	if(!depth_id && mix["1"])
		depth_id = "1"
	if(depth_id)
		var/strength = round(detail * min(255, 115 + 500 * mix[depth_id] / total))
		if(depth_id == "29")
			strength = round(35 + 220 * sugar)
		. += mutable_appearance(DINER_MIX_ICON, "depth_[depth_id]_[level]", alpha = strength)
	var/head_id = cream ? "23" : diner_mix_primary(mix, heads)
	if(head_id)
		var/foam = min(255, round(145 + 350 * mix[head_id] / total))
		. += mutable_appearance(DINER_MIX_ICON, "head_[head_id]_[level]", alpha = foam)
	var/gas_id = diner_mix_primary(mix, gas)
	if(gas_id)
		var/carbonation = 0
		for(var/key in gas)
			carbonation += mix[key]
		var/gas_strength = round(min(255, 105 + 310 * carbonation / total) * (1 - min(0.55, cream * 2)))
		. += mutable_appearance(DINER_MIX_ICON, "gas_[gas_id]_[level]", alpha = gas_strength)

	// Ice and fresh mint reserve opposite sides. The other slots follow the surface.
	var/left_id = mix["3"] ? "3" : diner_mix_primary(mix, left)
	var/right_id = mix["26"] ? "26" : diner_mix_primary(mix, right)
	if(!left_id && mix["6"] && mix["25"])
		left_id = "lemon"
		right_id = mix["26"] ? "26" : "25"
	// Reserve the left slot for ice even if the drink already includes a cube.
	if(left_id == "17" || (!left_id && right_id == "5"))
		left_id = "3"
	if(!right_id && mix["17"])
		right_id = "17"
	if(left_id)
		. += mutable_appearance(DINER_MIX_ICON, "edge_[left_id]_[level]")
	if(right_id)
		. += mutable_appearance(DINER_MIX_ICON, "edge_[right_id]_[level]")

	var/hot_id = diner_mix_primary(mix, hot)
	if(hot_id)
		var/heat = 1 - 0.2 * min(1, mix["26"] / 2) - 0.27 * min(1, mix["3"] / 12)
		var/steam = round(heat * min(255, 42 + 165 * fill + 115 * mix[hot_id] / total) * detail)
		. += mutable_appearance(DINER_MIX_ICON, "air_[hot_id]", alpha = steam)
	if(mix["26"] && level > 9)
		var/mist = round(min(255, 100 + 110 * fill + 220 * mix["26"] / total) * min(1, (level - 9) / 3))
		. += mutable_appearance(DINER_MIX_ICON, "air_26", alpha = mist)
	. += mutable_appearance(DINER_MIX_ICON, "front")

	// Use only the winning layers, including when ice or a leaf displaced another garnish.
	mix_caption ||= list("с напитком", null)
	mix_caption[2] = diner_mix_description(liquid_color, level, depth_id, heads[head_id], gas_id, left_id, right_id, hot_id)

/// Name the final pigment after the dispenser's colour correction.
/obj/item/reagent_containers/cup/glass/drinkingglass/diner/proc/diner_mix_color_name(liquid_color)
	var/list/hsl = rgb2num(liquid_color, COLORSPACE_HSL)
	var/lightness = hsl[3]
	if(lightness < 10)
		return "Почти чёрный"
	if(lightness > 92)
		return "Молочно-белый"
	if(hsl[2] < 12)
		return "Серебристый"
	switch(round(hsl[1]))
		if(12 to 38)
			if(lightness < 42)
				return lightness < 30 ? "Тёмно-коричневый" : "Коричневый"
			return lightness > 70 ? "Персиковый" : "Оранжевый"
		if(39 to 66)
			return lightness < 55 ? "Золотистый" : "Светло-жёлтый"
		if(67 to 88)
			return "Салатовый"
		if(89 to 155)
			return lightness < 35 ? "Тёмно-зелёный" : "Зелёный"
		if(156 to 184)
			return "Бирюзовый"
		if(185 to 245)
			return lightness > 55 ? "Голубой" : "Синий"
		if(246 to 304)
			return lightness > 66 ? "Сиреневый" : "Фиолетовый"
		if(305 to 344)
			return lightness > 60 ? "Розовый" : "Малиновый"
	if(lightness < 36)
		return "Бордовый"
	return lightness > 68 ? "Розовый" : "Алый"

/// Keep the glass description short enough to scan into a menu entry without truncation.
/obj/item/reagent_containers/cup/glass/drinkingglass/diner/proc/diner_mix_description(liquid_color, level, depth_id, foam, gas_id, left_id, right_id, hot_id)
	var/static/list/waves = list("31" = "радужная", "32" = "алая")
	var/static/list/garnishes = list(
		"lemon" = "жёлтая долька", "6" = "жёлтая долька", "27" = "оранжевая долька",
		"9" = "зелёная долька", "13" = "зелёная долька", "25" = "зелёная долька",
		"5" = "кружок лимона", "8" = "красная ягода", "15" = "красная ягода", "30" = "красный плод",
	)
	var/tint = diner_mix_color_name(liquid_color)
	if(level <= 2)
		tint = "На донышке — [LOWER_TEXT(tint)]"
	var/ice = left_id == "3" || right_id == "17" ? " со льдом" : ""
	if(left_id == "3" && right_id == "17")
		ice = " с двумя кубиками льда"
	. = "[tint] напиток[ice][foam]."

	if(level > 2 && depth_id == "24")
		. += gas_id ? " Над рубиновым слоем бегут пузырьки." : " У дна колышется рубиновый слой сиропа."
	else if(level > 2 && waves[depth_id])
		. += " Пробегает [waves[depth_id]] волна."
		if(gas_id)
			. += " Всплывают пузырьки."
	else if(gas_id)
		. += level > 2 ? " Со дна поднимаются пузырьки." : " На поверхности лопаются пузырьки."
	else if(level > 2 && depth_id == "29")
		. += " Поблёскивают крупинки сахара."
	else if(level > 2 && (depth_id in list("27", "28", "30")))
		. += " Внутри кружатся частички мякоти."
	else if(depth_id == "1" && !foam)
		. += " По поверхности скользит блик."

	if(hot_id && right_id == "26")
		return . + " Над стаканом пар, у мяты голубая дымка."
	if(hot_id)
		return . + " Над стаканом вьётся пар."
	if(right_id == "26")
		return . + " У мяты клубится голубая дымка."
	if(level <= 2)
		return
	var/left = garnishes[left_id]
	var/right = garnishes[right_id]
	if((left_id in list("lemon", "27", "13")) && (right_id in list("6", "9", "25")))
		. += " Плавают две дольки."
	else if(left && right)
		. += " Плавают [left] и [right]."
	else if(left || right)
		. += " Плавает [left || right]."

#undef DINER_MIX_LEVELS
#undef DINER_MIX_ICON
