/// A table recipe consumes the bowl and creates an ordinary salad object, including rice dishes.
/obj/item/reagent_containers/cup/bowl/diner/used_in_craft(atom/result, datum/crafting_recipe/current_recipe)
	. = ..()
	if(!istype(result, /obj/item/food/salad))
		return
	var/static/list/servings = list(
		/obj/item/food/salad/aesirsalad = list("салата асов", "Пожалуй, слишком великолепен, чтобы простые смертные могли в полной мере им насладиться."),
		/obj/item/food/salad/herbsalad = list("салата из зелени", "Вкусный салат с яблоками сверху."),
		/obj/item/food/salad/validsalad = list("салата «Валидный»", "Обычный салат из зелени с фрикадельками и ломтиками жареного картофеля. Ничего подозрительного."),
		/obj/item/food/salad/fruit = list("фруктового салата", "Обычный фруктовый салат."),
		/obj/item/food/salad/jungle = list("салата «Джунгли»", "Миска экзотических фруктов."),
		/obj/item/food/salad/citrusdelight = list("салата «Цитрусовый восторг»", "Цитрусовая перегрузка!"),
		/obj/item/food/salad/edensalad = list("райского салата", "Салат, полный ещё не раскрытого потенциала."),
		/obj/item/food/salad/kale_salad = list("салата из кудрявой капусты", "Полезный салат из кудрявой капусты, заправленный маслом. В самый раз для тёплых летних месяцев."),
		/obj/item/food/salad/greek_salad = list("греческого салата", "Популярный салат из помидоров, лука, феты и оливок с оливковым маслом. Хотя чего-то в нём будто не хватает..."),
		/obj/item/food/salad/caesar_salad = list("салата «Цезарь»", "Простой, но вкусный салат из лука, латука, сухариков и тёртого сыра с масляной заправкой. Подаётся с кусочком питы!"),
		/obj/item/food/salad/spring_salad = list("весеннего салата", "Простой салат из моркови, латука и горошка с маслом и щепоткой соли."),
		/obj/item/food/salad/potato_salad = list("картофельного салата", "Варёный картофель с варёными яйцами, луком и майонезом. Без него не обходится ни одно уважающее себя барбекю."),
		/obj/item/food/salad/spinach_fruit_salad = list("салата из шпината с фруктами", "Яркий фруктовый салат из шпината, ягод и кусочков ананаса с масляной заправкой. Вкуснятина!"),
		/obj/item/food/salad/antipasto_salad = list("салата «Антипасто»", "Традиционный итальянский салат из салями, моцареллы, оливок и помидоров. Его часто подают первым."),
		/obj/item/food/salad/fleet_salad = list("флотского салата", "Лёртонкнусксольт, или флотский салат на общегалактическом, часто подают в закусочных и столовых на кораблях Флота. Жареный сыр делает салат особенно сытным, а сухарики приятно хрустят."),
		/obj/item/food/salad/cotton_salad = list("хлопкового салата", "Салат с хлопком и простой заправкой. Видимо, либо поблизости нианы, либо Юг снова восстал."),
		/obj/item/food/salad/moth_kachumbari = list("качумбари по рецепту ниан", "Качумбари родом из Кении. Это ещё одно любимое блюдо людей, которое переняли нианы, хотя кое-какие ингредиенты пришлось заменить."),
		/obj/item/food/salad/ricepudding = list("рисового пудинга", "Все любят рисовый пудинг!"),
		/obj/item/food/salad/ricepork = list("риса со свининой", "Ну, на вид это свинина..."),
		/obj/item/food/salad/risotto = list("ризотто", "Доказательство того, что итальянцы укротили все углеводы."),
		/obj/item/food/salad/eggbowl = list("риса с яйцом", "Миска риса с яичницей."),
		/obj/item/food/salad/gumbo = list("гамбо с вигной", "Острое и пряное блюдо из мяса и риса."),
		/obj/item/food/salad/hurricane_rice = list("жареного риса «Ураган»", "Это острое блюдо по мотивам наси-горенга родом с ночных рынков марсианского Проспекта. Своим названием оно обязано тому, что при жарке рис высоко подбрасывают. В основном потому, что посетителям нравится зрелище."),
		/obj/item/food/salad/ikareis = list("икарейса", "Острое блюдо из риса с чернилами кальмара, перцем, луком, колбасой и ароматным чили."),
		/obj/item/food/salad/hawaiian_fried_rice = list("жареного риса по-гавайски", "Жареный рис по-гавайски собран из ингредиентов, характерных для Гавайев, включая нарезанный кубиками чап и, что спорно, ананас. Рецепт не относится к традиционной гавайской кухне. Ценители спорят, место ли ананасу в рисе."),
		/obj/item/food/salad/ketchup_fried_rice = list("жареного риса с кетчупом", "Классическое японское домашнее блюдо с колбасой, овощами, вустерским соусом, рисом и, конечно же, кетчупом."),
		/obj/item/food/salad/mediterranean_fried_rice = list("жареного риса по-средиземноморски", "Необычный вариант жареного риса с травами, сыром, оливками и, конечно, фрикадельками. Что-то среднее между ризотто и жареным рисом."),
		/obj/item/food/salad/egg_fried_rice = list("жареного риса с яйцом", "Для самого простого варианта жареного риса нужны только рис, яйцо и соевый соус. Просто, изящно, а вариаций бесконечно много."),
		/obj/item/food/salad/bibimbap = list("пибимпапа", "Корейское блюдо из риса с разными добавками. Подаётся в горячей каменной миске."),
		/obj/item/food/salad/bulgogi_noodles = list("лапши с пулькоги", "Мясо на гриле по-корейски с лапшой! Для остроты добавляют кочхуджан."),
		/obj/item/food/salad/yakisoba_katsu = list("якисобы с кацу", "Мясо в панировке, обжаренное во фритюре, на подушке из жареной лапши. Вкусно, хоть и непривычно."),
		/obj/item/food/salad/martian_fried_noodles = list("жареной лапши по-марсиански", "Жареная лапша с Красной планеты. Как и во многих марсианских блюдах, в ней есть что-то от малайской, тайской, китайской, корейской и японской кухни."),
		/obj/item/food/salad/simple_fried_noodles = list("простой жареной лапши", "Простая и вкусная жареная лапша. Отличная основа для повара, который хочет приготовить её по-своему."),
		/obj/item/food/salad/setagaya_curry = list("карри «Сэтагая»", "Это карри стало знаменитым благодаря кафе в Сэтагае. Теперь владельцы кафе по всему человеческому космосу держат его подробный рецепт в строгом секрете. Говорят, вкус этого блюда восстанавливает душу едока. Что бы это ни значило."),
		/obj/item/food/salad/agedashi_tofu = list("агэдаси-тофу", "Хрустящий жареный тофу в насыщенном бульоне со вкусом умами. Его часто подают в идзакаях."),
		/obj/item/food/salad/po_kok_gai = list("курицы по-португальски", "Это классическое блюдо Макао появилось во времена португальского колониализма. Его называют галинья а португеза, или курица по-португальски, хотя само блюдо родом из Макао. Это курица в «португальском соусе», мягком карри на кокосовой основе."),
		/obj/item/food/salad/huoxing_tofu = list("тофу «Хосин»", "Вариант мапо-тофу, который прославился в Проспекте, гастрономической Мекке Марса. Если хорошенько прищуриться, он даже похож на Марс."),
		/obj/item/food/salad/galinha_de_cabidela = list("курицы кабидела", "Рис кабидела родом из Португалии, где его традиционно готовят с курицей. В Макао вместо неё используют утку. На Марсе под влиянием европейской кухни прижился вариант с курицей."),
		/obj/item/food/salad/katsu_curry = list("кацу-карри", "Мясо в панировке, обжаренное во фритюре, подают на рисе с соусом карри."),
		/obj/item/food/salad/beef_bowl = list("риса с говядиной", "Тушёную говядину с луком и бульоном даси подают на рисе. Обычно добавляют маринованный имбирь, молотый чили и яичницу."),
		/obj/item/food/salad/salt_chilli_bowl = list("риса с осьминогом, солью и чили", "Острая вариация на японский тэндон в традиции домбури. Этот вкус покорил весь Марс."),
		/obj/item/food/salad/kansai_bowl = list("риса по-кансайски", "Конохадон, как ещё называют этот домбури, характерен для региона Кансай. На рис кладут рыбный рулет камабоко, яйцо и лук."),
		/obj/item/food/salad/eigamudo_curry = list("карри «Эйгамудо»", "Странное карри из какофонии ингредиентов. Наверняка где-то есть тот, кому оно по вкусу. Удачи его найти."),
		/obj/item/food/salad/pineapple_foster = list("ананасов «Фостер»", "Классическая марсианская версия другого классического десерта. Подрумяненные сладкие ананасы с риском возгорания от низкого до умеренного."),
		/obj/item/food/salad/sprout_bowl = list("риса «Спраут»", "Блюдо названо в честь родной планеты эфириалов. За основу взяли домбури, а привычные добавки заменили рыбой для сашими и маринованной электрической лозой."),
	)
	var/obj/item/food/salad/dish = result
	var/list/caption = servings[dish.type]
	if(caption)
		dish.desc = caption[2]
		diner_salad_serving(dish, caption[1])
		// Fried rice, bibimbap and noodles are served with an empty slot for extra toppings.
		var/datum/component/ingredients_holder/toppings = dish.GetComponent(/datum/component/ingredients_holder)
		if(toppings && !toppings.replacement && !length(toppings.ingredient_names) && !istype(toppings, /datum/component/ingredients_holder/diner))
			var/fill_type = toppings.fill_type
			var/ingredient_type = toppings.ingredient_type
			var/max_ingredients = toppings.max_ingredients
			qdel(toppings)
			dish.AddComponent(/datum/component/ingredients_holder/diner, null, fill_type, ingredient_type, max_ingredients, screentip_verb = "Добавить")

/// Only food actually prepared in a diner bowl should return one. Replace the existing trash element.
/proc/diner_salad_serving(obj/item/food/salad/dish, serving)
	// The ingredient holder takes its filling overlay from the dish's current icon.
	apply_diner_bowl_icon(dish)
	if(dish.trash_type == /obj/item/reagent_containers/cup/bowl)
		dish.RemoveElement(/datum/element/food_trash, dish.trash_type)
		dish.trash_type = /obj/item/reagent_containers/cup/bowl/diner
		dish.make_leave_trash()
	if(dish.GetComponent(/datum/component/diner_dish_label) || HAS_TRAIT(dish, TRAIT_WAS_RENAMED))
		return
	dish.ru_names_rename(ru_names_toml(/obj/item/reagent_containers/cup/bowl::name, suffix = " [serving]", override_base = initial(dish.name)))
	dish.name = dish.declent_ru(NOMINATIVE)

/// The same component moves from the original bowl to the custom salad on the first addition.
/obj/item/reagent_containers/cup/bowl/diner/add_salad_holder()
	AddComponent(/datum/component/ingredients_holder/diner, /obj/item/food/salad/empty, CUSTOM_INGREDIENT_ICON_FILL, max_ingredients = 6, screentip_verb = "Добавить")

/datum/component/ingredients_holder/diner
	pouring_message = "переливание..."
	invalid_ingredient_message = "сюда не подходит!"
	full_message = "миска переполнена!"

/datum/component/ingredients_holder/diner/on_examine(atom/source, mob/user, list/examine_list)
	if(replacement)
		var/obj/item/reagent_containers/cup/bowl/bowl = source
		if(!bowl.reagents.total_volume)
			examine_list += "В миске нет ингредиентов."
		return
	var/list/ingredients = list()
	for(var/obj/item/ingredient in source)
		ingredients += ingredient.declent_ru(NOMINATIVE)
	if(!length(ingredients))
		examine_list += "Дополнительных ингредиентов нет."
		return
	var/static/list/portions = list(
		"small" = "Небольшая порция",
		"standard" = "Обычная порция",
		"big" = "Большая порция",
		"ridiculous" = "До смешного большая порция",
		"monstrous" = "Чудовищно большая порция",
	)
	var/portion = portions[custom_adjective()]
	if(istype(source, /obj/item/food/salad/empty))
		examine_list += "[portion] салата. В составе [jointext(ingredients, ", ")]."
	else
		examine_list += "[portion]. Дополнительные ингредиенты — [jointext(ingredients, ", ")]."

/datum/component/ingredients_holder/diner/update_serving_text(obj/item/ingredient)
	var/obj/item/food/salad/empty/salad = parent
	if(!istype(salad))
		// Toppings do not replace the name of a finished recipe.
		return
	if(length(ingredient_names) == 1)
		var/first = custom_name == ingredient.name ? ingredient.declent_ru(INSTRUMENTAL) : custom_name
		diner_salad_serving(salad, "салата с [first]")
		salad.desc = "Вкусный салат по индивидуальному рецепту."
