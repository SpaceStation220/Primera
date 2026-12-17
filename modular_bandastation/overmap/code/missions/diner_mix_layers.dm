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
/obj/item/reagent_containers/cup/glass/drinkingglass/diner/proc/diner_mix_layers(list/mix, fill, liquid_color)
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
	var/static/list/heads = list(
		"23" = " под шапкой белой пены", "10" = " под бледно-зелёной пенкой",
		"22" = " под рыжей пенкой", "16" = " под золотистой пенкой",
	)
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
	var/static/list/trails = list("31" = "радужные полосы", "32" = "алые полосы", "24" = "багровые струйки")
	var/static/list/garnishes = list(
		"lemon" = "жёлтая долька", "6" = "жёлтая долька", "27" = "оранжевая долька",
		"9" = "зелёная долька", "13" = "зелёная долька", "25" = "зелёная долька",
		"5" = "ломтик фрукта", "17" = "ломтик фрукта", "8" = "красная ягода", "15" = "красная ягода",
		"14" = "завиток цедры", "33" = "завиток цедры", "30" = "красный плод",
		"11" = "розовая звёздочка", "12" = "полосатая спираль",
	)
	var/tint = diner_mix_color_name(liquid_color)
	if(level <= 2)
		tint = "На донышке — [LOWER_TEXT(tint)]"
	. = "[tint] напиток[left_id == "3" ? " со льдом" : ""][foam]."

	var/trail = trails[depth_id]
	if(level > 2 && trail)
		. += gas_id ? " Сквозь [trail] бегут пузырьки." : " Ко дну тянутся [trail]."
	else if(gas_id)
		. += level > 2 ? " Со дна поднимаются пузырьки." : " На поверхности лопаются пузырьки."
	else if(depth_id == "29")
		. += " Внутри искрятся крупинки."
	else if(depth_id in list("27", "28", "30"))
		. += " Внутри плавают хлопья мякоти."
	else if(depth_id == "1" && !foam)
		. += " По поверхности скользит блик."

	if(hot_id && right_id == "26")
		return . + " Вверх вьётся пар, вниз стекает голубая дымка."
	if(hot_id)
		return . + " Над стаканом вьётся пар."
	if(right_id == "26")
		return . + " Через край струится голубая дымка."
	var/left = garnishes[left_id]
	var/right = garnishes[right_id]
	if((left_id in list("lemon", "27", "13")) && (right_id in list("6", "9", "25")))
		. += " У края качаются две дольки."
	else if(left && left == right)
		. += " У края качаются два ломтика фрукта."
	else if(left && right)
		. += " У края качаются [left] и [right]."
	else if(left || right)
		. += " У края качается [left || right]."

#undef DINER_MIX_LEVELS
#undef DINER_MIX_ICON
