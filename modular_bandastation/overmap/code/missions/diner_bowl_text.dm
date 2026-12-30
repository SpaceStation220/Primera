/// Several servings share art but differ in flavour. Preserve the stock disguise for blood.
/obj/item/reagent_containers/cup/bowl/diner
	/// Last caption whose case forms were installed.
	var/list/last_caption
	/// Fixed genitive complement and description for each standard bowl style.
	var/static/list/soup_captions = list(
		/datum/reagent/water = list("воды", "Очень мокрая миска."),
		/datum/reagent/consumable/nutriment/soup/meatball_soup = list("супа с фрикадельками", "Вот это у тебя шары, парень! ШАРЫ!"),
		/datum/reagent/consumable/nutriment/soup/vegetable_soup = list("овощного супа", "По-настоящему веганское блюдо."),
		/datum/reagent/consumable/nutriment/soup/nettle = list("крапивного супа", "Подумать только, ботаник мог бы забить вас такой крапивой до смерти."),
		/datum/reagent/consumable/nutriment/soup/wingfangchu = list("супа «Вин Фан Чу»", "Пикантное блюдо из инопланетного крыла-шмыла в соевом соусе."),
		/datum/reagent/consumable/nutriment/soup/hotchili = list("чили кон карне", "Особо острый техасский чили. Тревога пятой степени!"),
		/datum/reagent/consumable/nutriment/soup/hotchili/ghost = list("призрачного чили кон карне", "Запредельно острый техасский чили. Тревога <i>седьмой</i> степени! Оказывается, и такая бывает."),
		/datum/reagent/consumable/nutriment/soup/coldchili = list("чили фрио", "Эту ледяную кашу и жидкостью-то назвать трудно!"),
		/datum/reagent/consumable/nutriment/soup/clownchili = list("чили кон карнавал", "Вкусное рагу из мяса, перца чили и очень, очень солёных клоунских слёз."),
		/datum/reagent/consumable/nutriment/soup/chili_sin_carne = list("чили син карне", "Для омбре, которым карне ни к чему."),
		/datum/reagent/consumable/nutriment/soup/chili_sin_carne/ghost = list("призрачного чили син карне", "Для омбре, которым карне ни к чему, а вот пожар во рту — в самый раз."),
		/datum/reagent/consumable/nutriment/soup/tomato = list("томатного супа", "Пьёшь его и чувствуешь себя вампиром! Томатным вампиром..."),
		/datum/reagent/consumable/nutriment/soup/eyeball = list("супа с глазами", "Он смотрит на вас в ответ..."),
		/datum/reagent/consumable/nutriment/soup/miso = list("мисо-супа", "Лучший суп во Вселенной! Ням!!!"),
		/datum/reagent/blood = list("томатного супа", "Пахнет медью."),
		/datum/reagent/consumable/nutriment/soup/slime = list("супа из слайма", "Если нет воды, её можно заменить слезами."),
		/datum/reagent/consumable/nutriment/soup/clown_tears = list("клоунских слёз", "Не очень смешно."),
		/datum/reagent/consumable/nutriment/soup/mystery = list("загадочного супа", "Загадка в том, почему вы его ещё не едите."),
		/datum/reagent/consumable/nutriment/soup/monkey = list("супа «Обезьянья радость»", "Вкусный суп с клёцками и кусками обезьяньего мяса, сваренными до готовности в бульоне с лёгким привкусом банана."),
		/datum/reagent/consumable/nutriment/soup/mushroom = list("супа из лисичек", "Вкусный и сытный грибной суп."),
		/datum/reagent/consumable/nutriment/soup/white_beet = list("борща", "Постойте, а как это пишется?.."),
		/datum/reagent/consumable/nutriment/soup/stew = list("рагу", "Приятное горячее рагу. Полезно и сил прибавляет."),
		/datum/reagent/consumable/nutriment/soup/sweetpotato = list("супа из батата", "Вкуснейший батат в виде супа."),
		/datum/reagent/consumable/nutriment/soup/red_beet = list("супа из красной свёклы", "Настоящий деликатес."),
		/datum/reagent/consumable/nutriment/soup/drake_beet = list("супа из драконьей свёклы", "Суп из драконьей свёклы и жил, оставшихся на шкуре дракона."),
		/datum/reagent/consumable/nutriment/soup/french_onion = list("французского лукового супа", "Так хорош, что и взрослый мим расплачется."),
		/datum/reagent/consumable/nutriment/soup/bisque = list("биска", "Классическое блюдо из Космической Франции."),
		/datum/reagent/consumable/nutriment/soup/iceberg = list("супа «Айсберг»", "Чуть лучше супа желаний. Здесь хоть что-то питательное есть."),
		/datum/reagent/consumable/nutriment/soup/bungo = list("карри с бунго", "Острое овощное карри с непритязательным плодом бунго. Экзотика!"),
		/datum/reagent/consumable/nutriment/soup/electrons = list("электронного супа", "Кулинарная диковинка эфириалов. Над правильно приготовленным супом образуется собственная миниатюрная погодная система."),
		/datum/reagent/consumable/nutriment/soup/pea = list("горохового супа", "Простой суп из колотого гороха."),
		/datum/reagent/consumable/nutriment/soup/indian_curry = list("индийского куриного карри", "Мягкий сливочный карри со старого субконтинента. Космобританцы любят его за то, что он напоминает им о Британской Индии."),
		/datum/reagent/consumable/nutriment/soup/oatmeal = list("овсяной каши", "Хорошая миска овсянки."),
		/datum/reagent/consumable/nutriment/soup/goulash = list("гуляша из волка", "Густой суп с большим количеством мяса. В этот вариант идут волчьи жилы."),
		/datum/reagent/consumable/nutriment/soup/zurek = list("журека", "Традиционный польский суп с овощами, мясом и яйцом. Отлично идёт с хлебом."),
		/datum/reagent/consumable/nutriment/soup/cullen_skink = list("каллен-скинка", "Густой шотландский суп из копчёной рыбы, картофеля и лука."),
		/datum/reagent/consumable/nutriment/soup/chicken_noodle_soup = list("куриного супа с лапшой", "Сытный куриный суп с лапшой. Самое то, когда заболели и сидите дома."),
		/datum/reagent/consumable/nutriment/soup/corn_chowder = list("кукурузного чаудера", "Сливочный кукурузный чаудер с кусочками бекона и овощами. Одной миски всегда мало."),
		/datum/reagent/consumable/nutriment/soup/atrakor_dumplings = list("супа с пельменями Атракора", "Наваристый суп с мясными пельменями, который на Тизире традиционно подают на празднике Могущества Атракора. Пельмени лепят в образе самого Владыки Ночного Неба."),
		/datum/reagent/consumable/nutriment/soup/meatball_noodles = list("супа с лапшой и фрикадельками", "Сытный суп с фрикадельками и лапшой низая в наваристом бульоне. Часто его посыпают горстью рубленых орехов."),
		/datum/reagent/consumable/nutriment/soup/black_broth = list("тизирской чёрной похлёбки", "Колбаса и лук в крови с уксусом. Подаётся ледяной. На вкус так же сурово, как и звучит."),
		/datum/reagent/consumable/nutriment/soup/jellyfish = list("рагу из медузы", "Слизистое рагу из медузы. Если потрясти миску, оно задрожит."),
		/datum/reagent/consumable/nutriment/soup/rootbread = list("супа из корнехлеба", "Большая миска острого наваристого супа из корнехлеба. Приправ в нём много, и он очень вкусный."),
		/datum/reagent/consumable/nutriment/soup/cottonball = list("супа «Флёфрёленмэш»", "Суп из сырого хлопка в ароматном овощном бульоне. Нравится только нианам и тем, у кого преступно дурной вкус."),
		/datum/reagent/consumable/nutriment/soup/cheese = list("супа «Элостеррмэш»", "Простой и сытный суп из домашнего сыра и батата. Сырные сгустки придают ему густоту, сыворотка добавляет объёма, а вкус дают и те и другая!"),
		/datum/reagent/consumable/nutriment/soup/seed = list("супа «Мисклмэш»", "Суп из семян, которые сначала проращивают, а потом варят. Бульон получается особенно горьким, и горечь обычно уравновешивают уксусом."),
		/datum/reagent/consumable/nutriment/soup/beans = list("похлёбки «Прикельдрёндолхаскл»", "Острая фасолевая похлёбка с большим количеством овощей. Во флоте ниан её часто подают с рисом или хлебом как сытное блюдо."),
		/datum/reagent/consumable/nutriment/soup/moth_oats = list("похлёбки «Хэфмисклхаскл»", "Острая фасолевая похлёбка с большим количеством овощей. Во флоте ниан её часто подают с рисом или хлебом как сытное блюдо."),
		/datum/reagent/consumable/nutriment/soup/fire_soup = list("супа «Тёмпрёткракклмэш»", "Тёмпрёткракклмэш, или суп «Изжога», — холодное блюдо лесных ниан. Своим названием он обязан розовому цвету и обжигающей остроте перца чили."),
		/datum/reagent/consumable/nutriment/soup/rice_porridge = list("рисовой каши", "Рисовая каша почти без вкуса, зато сытная. Китайцы называют её конджи, а нианы — хёлльфлёфмисклслёск."),
		/datum/reagent/consumable/nutriment/soup/cornmeal_porridge = list("кукурузной каши", "Эта каша вкуснее большинства других и хорошо сочетается с разными добавками."),
		/datum/reagent/consumable/nutriment/soup/cheese_porridge = list("сырной каши", "Сытная кукурузная каша с сыром и сливочным вкусом."),
		/datum/reagent/consumable/nutriment/soup/toechtauese_rice_porridge = list("рисовой каши с сиропом тводетсека", "Во флоте ниан часто подают рисовую кашу с сиропом тводетсека. Она вкуснее обычной хотя бы потому, что острее."),
		/datum/reagent/consumable/nutriment/soup/red_porridge = list("красной каши с йогуртом", "Красная каша с йогуртом. По названию и овощам в составе трудно догадаться, что она сладкая. Во флоте ниан её обычно подают на десерт."),
		/datum/reagent/consumable/nutriment/soup/dashi = list("бульона даси", "Бульон из комбу и кацуобуси, основа множества японских блюд."),
		/datum/reagent/consumable/nutriment/soup/teriyaki = list("соуса терияки", "Японский соус с ярко выраженным вкусом умами."),
		/datum/reagent/consumable/nutriment/soup/curry_sauce = list("соуса карри", "Простой соус карри, который подходит ко множеству блюд."),
		/datum/reagent/consumable/nutriment/soup/shoyu_ramen = list("рамэна сёю", "Рамэн на основе соевого соуса с лапшой, рыбной котлетой, мясом на гриле и варёным яйцом."),
		/datum/reagent/consumable/nutriment/soup/gyuramen = list("гюрамэна мий кэзу", "Наваристый говяжий рамэн с луком и сыром. В одном вкусном блюде сошлись традиции нескольких кухонь."),
		/datum/reagent/consumable/nutriment/soup/new_osaka_sunrise = list("супа «Рассвет Новой Осаки»", "Яркий, насыщенный мисо-суп с тофу. Его часто подают на традиционный марсианский завтрак, по крайней мере в столице."),
		/datum/reagent/consumable/nutriment/soup/satsuma_black = list("супа «Чёрная Сацума»", "Густой и сытный марсианский суп с морепродуктами и лапшой. Чернила кальмара придают ему яркий вкус моря."),
		/datum/reagent/consumable/nutriment/soup/dragon_ramen = list("рамэна по-драконьи", "Для любителей рамэна, которые ненавидят собственные вкусовые рецепторы и пищеварительный тракт. По традиции в него кладут семь сортов чили, хотя после второго смысл как-то теряется."),
		/datum/reagent/consumable/nutriment/soup/hong_kong_borscht = list("борща по-гонконгски", "Этот суп ещё называют лосунтаном или русским супом. С восточноевропейским борщом у него общее разве что название. Основа здесь томатная, а свёклы и в помине нет."),
		/datum/reagent/consumable/nutriment/soup/hong_kong_macaroni = list("супа с макаронами по-гонконгски", "Любимое блюдо гонконгских чайных. На Марс его привезли кантонские поселенцы «Киберсан Индастриз», и там он стал таким же привычным завтраком, как и на родине."),
		/datum/reagent/consumable/nutriment/soup/foxs_prize_soup = list("супа «Лисья добыча»", "За основу взяли классический китайский суп с яичными хлопьями и добавили абураагэ и даси. Такое блюдо понравится любой голодной лисе."),
		/datum/reagent/consumable/nutriment/soup/secret_noodle_soup = list("супа с лапшой по секретному рецепту", "Приготовлен по секретному семейному рецепту (его печатают в нескольких кулинарных книгах). Какой секретный ингредиент, спросите вы? Им может оказаться что угодно..."),
		/datum/reagent/consumable/nutriment/soup/budae_jjigae = list("пудэ-ччигэ", "Блюдо появилось с приходом американцев в Южную Корею. Сосиски, ветчинную колбасу и печёную фасоль из обычного рациона американских военных баз 1960-х здесь сочетают с корейскими продуктами вроде кочхуджана и кимчхи."),
		/datum/reagent/consumable/ethanol/rubywise_ruin = list("«Рубиновой погибели»", "Пробуждает желания. Самые давние, самые глубокие, самые алые, те, о которых потом жалеешь больше всего."),
	)

/obj/item/reagent_containers/cup/bowl/diner/update_appearance(updates = ALL)
	. = ..()
	if(!(updates & (UPDATE_NAME | UPDATE_DESC)))
		return
	var/datum/reagent/main = reagents?.get_master_reagent()
	var/list/caption = main ? soup_captions[main.type] : null
	if(main?.type == /datum/reagent/water && length(reagents.reagent_list) > 2)
		var/static/list/diluted = list("чего-то водянистого", "Похоже, то, что в миске, сильно разбавили водой.")
		caption = diluted
	last_caption = apply_diner_caption(src, caption, last_caption, updates)

/obj/item/reagent_containers/cup/bowl/diner/describe_soups(list/examine_list, list/soups_found, unknown_volume)
	for(var/index in 1 to length(soups_found))
		var/datum/reagent/soup = soups_found[index]
		var/list/caption = soup_captions[soup.type]
		var/dish = caption ? caption[1] : soup.name
		soups_found[index] = "[round(soup.volume, 0.01)] ед. [dish]"
	if(unknown_volume > 0)
		soups_found += "[round(unknown_volume, 0.01)] ед. неизвестных веществ"
	examine_list += "В миске [jointext(soups_found, ", ")]."
