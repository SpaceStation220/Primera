/datum/crafting_recipe/blackcarpet
	name = "Black Carpet"
	reqs = list(
		/obj/item/stack/tile/carpet = 50,
		/obj/item/toy/crayon/black = 1,
	)
	result = /obj/item/stack/tile/carpet/black
	result_amount = 50
	category = CAT_TILES

/datum/crafting_recipe/wired_glass
	name = "Wired Glass Tile"
	result = /obj/item/stack/tile/light
	reqs = list(
		/obj/item/stack/sheet/iron = 1,
		/obj/item/stack/sheet/glass = 1,
		/obj/item/stack/cable_coil = 5,
	)
	category = CAT_TILES

/datum/crafting_recipe/circuit
	name = "Circuit Tile"
	result = /obj/item/stack/tile/circuit
	reqs = list(
		/obj/item/stack/sheet/iron = 1,
		/obj/item/stack/sheet/glass = 1,
		/obj/item/stack/cable_coil = 5,
	)
	category = CAT_TILES

/datum/crafting_recipe/goliath
	name = "Goliath Carpet"
	result = /obj/item/stack/tile/carpet/goliath
	reqs = list(
		/obj/item/stack/sheet/animalhide/goliath_hide = 1,
		/obj/item/stack/sheet/sinew = 1,
	)
	result_amount = 4

/datum/crafting_recipe/stained_glass_red
	name = "Red Stained Glass"
	reqs = list(
		/obj/item/stack/tile/glass = 40,
		/obj/item/stack/rods = 20,
		/obj/item/toy/crayon/red = 1,
	)
	result = /obj/item/stack/tile/stained_glass/red
	result_amount = 40
	category = CAT_TILES

/datum/crafting_recipe/stained_glass_orange
	name = "Orange Stained Glass"
	reqs = list(
		/obj/item/stack/tile/glass = 40,
		/obj/item/stack/rods = 20,
		/obj/item/toy/crayon/orange = 1,
	)
	result = /obj/item/stack/tile/stained_glass/orange
	result_amount = 40
	category = CAT_TILES

/datum/crafting_recipe/stained_glass_yellow
	name = "Yellow Stained Glass"
	reqs = list(
		/obj/item/stack/tile/glass = 40,
		/obj/item/stack/rods = 20,
		/obj/item/toy/crayon/yellow = 1,
	)
	result = /obj/item/stack/tile/stained_glass/yellow
	result_amount = 40
	category = CAT_TILES

/datum/crafting_recipe/stained_glass_green
	name = "Green Stained Glass"
	reqs = list(
		/obj/item/stack/tile/glass = 40,
		/obj/item/stack/rods = 20,
		/obj/item/toy/crayon/green = 1,
	)
	result = /obj/item/stack/tile/stained_glass/green
	result_amount = 40
	category = CAT_TILES

/datum/crafting_recipe/stained_glass_blue
	name = "Blue Stained Glass"
	reqs = list(
		/obj/item/stack/tile/glass = 40,
		/obj/item/stack/rods = 20,
		/obj/item/toy/crayon/blue = 1,
	)
	result = /obj/item/stack/tile/stained_glass/blue
	result_amount = 40
	category = CAT_TILES

/datum/crafting_recipe/stained_glass_purple
	name = "Purple Stained Glass"
	reqs = list(
		/obj/item/stack/tile/glass = 40,
		/obj/item/stack/rods = 20,
		/obj/item/toy/crayon/purple = 1,
	)
	result = /obj/item/stack/tile/stained_glass/purple
	result_amount = 40
	category = CAT_TILES

/datum/crafting_recipe/stained_glass_white
	name = "White Stained Glass"
	reqs = list(
		/obj/item/stack/tile/glass = 40,
		/obj/item/stack/rods = 20,
		/obj/item/toy/crayon/white = 1,
	)
	result = /obj/item/stack/tile/stained_glass/white
	result_amount = 40
	category = CAT_TILES

/datum/crafting_recipe/stained_glass_black
	name = "Black Stained Glass"
	reqs = list(
		/obj/item/stack/tile/glass = 40,
		/obj/item/stack/rods = 20,
		/obj/item/toy/crayon/black = 1,
	)
	result = /obj/item/stack/tile/stained_glass/black
	result_amount = 40
	category = CAT_TILES

/datum/crafting_recipe/skrellian_pearl_tiles
	name = "Skrellian pearl floor tiles"
	result = /obj/item/stack/tile/skrellian_pearl
	result_amount = 20
	reqs = list(
		/obj/item/stack/sheet/iron = 5,
		/obj/item/stack/sheet/plastic = 1,
	)
	category = CAT_TILES
	time = 3 SECONDS
	crafting_flags = CRAFT_NO_MATERIALS

/datum/crafting_recipe/skrellian_coral_tiles
	name = "Skrellian coral floor tiles"
	result = /obj/item/stack/tile/skrellian_coral
	result_amount = 20
	reqs = list(
		/obj/item/stack/sheet/iron = 5,
		/obj/item/stack/ore/glass = 5,
	)
	category = CAT_TILES
	time = 3 SECONDS
	crafting_flags = CRAFT_NO_MATERIALS

/datum/crafting_recipe/skrellian_azure_tiles
	name = "Skrellian azure floor tiles"
	result = /obj/item/stack/tile/skrellian_azure
	result_amount = 20
	reqs = list(
		/obj/item/stack/sheet/iron = 5,
		/obj/item/stack/tile/stained_glass/blue = 4,
	)
	category = CAT_TILES
	time = 3 SECONDS
	crafting_flags = CRAFT_NO_MATERIALS

/datum/crafting_recipe/jacuzzi_tile
	name = "Modular jacuzzi tile"
	result = /obj/item/stack/tile/jacuzzi
	reqs = list(/obj/item/stack/sheet/mineral/titanium = 1, /obj/item/stack/sheet/plastic = 2, /obj/item/stack/cable_coil = 5)
	time = 3 SECONDS
	category = CAT_TILES
