/obj/structure/chair/stool/bar/dark
	icon = 'modular_bandastation/objects/icons/obj/structures/chairs.dmi'
	icon_state = "bar_dark"
	item_chair = /obj/item/chair/stool/bar/dark

/obj/item/chair/stool/bar/dark
	icon = 'modular_bandastation/objects/icons/obj/structures/chairs.dmi'
	icon_state = "bar_toppled_dark"
	inhand_icon_state = "stool_bar_dark"
	origin_type = /obj/structure/chair/stool/bar/dark
	lefthand_file = 'modular_bandastation/objects/icons/mob/inhands/chairs_lefthand.dmi'
	righthand_file = 'modular_bandastation/objects/icons/mob/inhands/chairs_righthand.dmi'

MAPPING_DIRECTIONAL_HELPERS(/obj/item/chair/stool/bar/dark, 0)

// Comfy (also recoloring)
/obj/structure/chair/comfy/shuttle/tactical
	icon = 'modular_bandastation/objects/icons/obj/structures/chairs.dmi'
	icon_state = "shuttle_chair_dark"

/obj/structure/chair/comfy/corp
	icon = 'modular_bandastation/objects/icons/obj/structures/chairs.dmi'
	icon_state = "comfychair_corp"
	color = null

/obj/structure/chair/comfy/beige
	color = rgb(240, 240, 200)

/obj/structure/chair/comfy/black
	color = rgb(60, 60, 55)

/obj/structure/chair/comfy/red
	color = rgb(165, 65, 65)

/obj/structure/chair/comfy/brown
	color = rgb(141, 70, 0)

/obj/structure/chair/comfy/green
	color = rgb(80, 170, 85)

/obj/structure/chair/comfy/lime
	color = rgb(185, 210, 115)

/obj/structure/chair/comfy/yellow
	color = rgb(225, 215, 125)

/obj/structure/chair/comfy/blue
	color = rgb(80, 125, 220)

/obj/structure/chair/comfy/teal
	color = rgb(115, 215, 215)

/obj/structure/chair/comfy/purp
	color = rgb(100, 65, 120)

/obj/structure/chair/comfy/wolf_pelt_armchair
	name = "wolf pelt armchair"
	desc = "Массивное мягкое кресло, обтянутое выделанной кожей. Его подлокотники украшены имитациями волчьих голов."
	icon = 'modular_bandastation/objects/icons/obj/structures/wolf_pelt_armchair.dmi'
	icon_state = "wolf_pelt_armchair"
	color = null
	buildstacktype = /obj/item/stack/sheet/mineral/wood
	buildstackamount = 3
	custom_materials = list(/datum/material/wood = SHEET_MATERIAL_AMOUNT * 3)

/obj/structure/chair/comfy/wolf_pelt_armchair/atom_deconstruct(disassembled)
	. = ..()
	if(disassembled)
		new /obj/item/stack/sheet/leather(loc, 3)

/datum/crafting_recipe/wolf_pelt_armchair
	result = /obj/structure/chair/comfy/wolf_pelt_armchair
	reqs = list(
		/obj/item/stack/sheet/mineral/wood = 3,
		/obj/item/stack/sheet/leather = 3,
	)
	requirements_mats_blacklist = list(/obj/item/stack/sheet/leather)
	time = 5 SECONDS
	category = CAT_FURNITURE
	crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF | CRAFT_ON_SOLID_GROUND

/obj/structure/chair/comfy/vulp_pelt_armchair
	name = "genuine wolf pelt armchair"
	desc = "Массивное мягкое кресло, обтянутое густым мехом. В чертах волчьих голов на подлокотниках угадывается что-то подозрительно знакомое. Возможно, вы встречали их прежних владельцев на станции."
	icon = 'modular_bandastation/objects/icons/obj/structures/wolf_pelt_armchair.dmi'
	icon_state = "wolf_pelt_armchair"
	color = null
	buildstacktype = /obj/item/stack/sheet/mineral/wood
	buildstackamount = 3
	custom_materials = list(/datum/material/wood = SHEET_MATERIAL_AMOUNT * 3)

/obj/structure/chair/comfy/vulp_pelt_armchair/atom_deconstruct(disassembled)
	. = ..()
	if(disassembled)
		new /obj/item/stack/sheet/animalhide/carbon/vulpkanin(loc, 3)

/datum/crafting_recipe/vulp_pelt_armchair
	result = /obj/structure/chair/comfy/vulp_pelt_armchair
	reqs = list(
		/obj/item/stack/sheet/mineral/wood = 3,
		/obj/item/stack/sheet/animalhide/carbon/vulpkanin = 3,
	)
	requirements_mats_blacklist = list(/obj/item/stack/sheet/animalhide/carbon/vulpkanin)
	time = 5 SECONDS
	category = CAT_FURNITURE
	crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF | CRAFT_ON_SOLID_GROUND
