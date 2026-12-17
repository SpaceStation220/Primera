/// The existing glass_style component may replace both fields, even on a text-only refresh.
/// Key the caption to the final sprite so a blended can and a single reagent take the same path.
/obj/item/reagent_containers/cup/glass/drinkingglass/diner
	/// Avoid rebuilding six case forms on every sip of the same drink.
	var/list/last_caption

/// Shared immutable captions by final glass state: genitive suffix, description, optional reagent type.
/proc/diner_glass_captions()
	var/static/list/captions = list(
		// Sodas and hot drinks
		"glass_clear" = list("воды", "Прародитель всех освежающих напитков.", /datum/reagent/water),
		"glass_clearcarb" = list("содовой", "Содовая. Почему бы не добавить скотча?", /datum/reagent/consumable/sodawater),
		"iceglass" = list("со льдом", "Вообще-то сюда полагается положить что-нибудь ещё…", /datum/reagent/consumable/ice),
		"teaglass" = list("чая", "Как-то неправильно пить чай из стакана.", /datum/reagent/consumable/tea),
		"icedteaglass" = list("холодного чая", "Полностью натуральный напиток, богатый антиоксидантами. Настоящий праздник вкуса.", /datum/reagent/consumable/icetea),
		"lemonglass" = list("лимонного сока", "Кисло…", /datum/reagent/consumable/lemonjuice),
		"spacecola" = list("колы «Space Cola»", "Стакан освежающей «Space Cola».", /datum/reagent/consumable/space_cola),
		"dr_gibb_glass" = list("газировки «Dr. Gibb»", "«Dr. Gibb». Звучит опаснее, чем есть на самом деле.", /datum/reagent/consumable/dr_gibb),
		"lemonlime" = list("газировки «Лимон-лайм»", "Вы почти уверены, что эта газировка никогда не соприкасалась с настоящими фруктами.", /datum/reagent/consumable/lemon_lime),
		"melon_soda" = list("дынной газировки", "Любимый напиток японских детей и тридцатилетних поклонников Японии.", /datum/reagent/consumable/melon_soda),
		"pwrgame" = list("газировки «Pwr Game»", "Хорошо сочетается с салатом Влада.", /datum/reagent/consumable/pwr_game),
		"shamblerjuice" = list("напитка «Shambler's Juice»", "М-м-м, аж пошатывает.", /datum/reagent/consumable/shamblers),
		"Space_mountain_wind_glass" = list("газировки «Space Mountain Wind»", "«Space Mountain Wind». Как известно, в космосе нет гор, только ветер.", /datum/reagent/consumable/spacemountainwind),
		"soldry" = list("имбирной газировки «Sol Dry»", "Мягкий имбирный напиток с успокаивающим действием.", /datum/reagent/consumable/sol_dry),
		"space-up_glass" = list("газировки «Space-Up»", "«Space-Up». Помогает сохранять хладнокровие.", /datum/reagent/consumable/space_up),
		"thirteen_loko_glass" = list("коктейля «Thirteen Loko»", "Стакан «Thirteen Loko». На вид высшего качества. Речь о напитке.", /datum/reagent/consumable/ethanol/thirteenloko),
		"whiskeycolaglass" = list("виски с колой", "С виду безобидная смесь колы и виски. Очень вкусно.", /datum/reagent/consumable/ethanol/whiskey_cola),
		"volt_energy" = list("энергетика «24-Volt Energy»", "Резкий, кислый, аж током бьёт!", /datum/reagent/consumable/volt_energy),
		"nuka_colaglass" = list("колы «Nuka Cola»", "Не плачь, не поднимай глаз, это всего лишь ядерная пустошь.", /datum/reagent/consumable/nuka_cola),
		"monkey_energy_glass" = list("энергетика «Monkey Energy»", "Выпустить на волю внутреннюю обезьяну можно, но как же хлопок открываемой банки?", /datum/reagent/consumable/monkey_energy),
		"grey_bull_glass" = list("энергетика «Grey Bull»", "На удивление совсем не серый.", /datum/reagent/consumable/grey_bull),
		// Dispensers and juices
		"hf_coffee" = list("кофе", "Осторожно, уроните — и во все стороны полетят брызги кипятка и осколки стекла.", /datum/reagent/consumable/coffee),
		"hf_cream" = list("сливок", "Фу-у-у…", /datum/reagent/consumable/cream),
		"hf_grenadine" = list("гренадина", "Вкусный ароматный сироп.", /datum/reagent/consumable/grenadine),
		"hf_limejuice" = list("сока лайма", "Стакан кисло-сладкого сока лайма.", /datum/reagent/consumable/limejuice),
		"hf_menthol" = list("с ментолом", "Натуральный мятный вкус. Язык слегка немеет.", /datum/reagent/consumable/menthol),
		"hf_orangejuice" = list("апельсинового сока", "Витамины! Ура!", /datum/reagent/consumable/orangejuice),
		"hf_pineapplejuice" = list("ананасового сока", "Терпкий тропический сок, вызывающий жаркие споры.", /datum/reagent/consumable/pineapplejuice),
		"hf_sugar" = list("с сахаром", null, /datum/reagent/consumable/sugar),
		"hf_tomatojuice" = list("томатного сока", "Вы уверены, что это томатный сок?", /datum/reagent/consumable/tomatojuice),
		"hf_mindbreaker" = list("с токсином «Майндбрейкер»", null, /datum/reagent/toxin/mindbreaker),
		"hf_tirizene" = list("с тиризеном", null, /datum/reagent/toxin/staminatoxin),
		"hf_tonic" = list("тоника", "У хинина странный вкус, зато космическая малярия вам не грозит.", /datum/reagent/consumable/tonic),
		"hf_mushi_kombucha" = list("комбучи «Муши»", null, /datum/reagent/consumable/ethanol/mushi_kombucha),
		"hf_wellcheers" = list("газировки «Wellcheers»", null, /datum/reagent/consumable/wellcheers),
		"hf_rootbeer" = list("корневого пива", "Стакан очень крепкого и невероятно сладкого корневого пива.", /datum/reagent/consumable/rootbeer),
		"hf_milk" = list("молока", "Белое, питательное и вкусное!", /datum/reagent/consumable/milk),
		"hf_soymilk" = list("соевого молока", "Белое, питательное и вкусное! Из сои!", /datum/reagent/consumable/soymilk),
		"hf_coconut_milk" = list("кокосового молока", "Вся суть тропиков надёжно заключена в стакане.", /datum/reagent/consumable/coconut_milk),
		"hf_yoghurt" = list("йогурта", null, /datum/reagent/consumable/yoghurt),
		"hf_applejuice" = list("яблочного сока", null, /datum/reagent/consumable/applejuice),
		"hf_banana" = list("бананового сока", "Чистая банановая эссенция. ХОНК.", /datum/reagent/consumable/banana),
		"hf_berryjuice" = list("ягодного сока", "Ягодный сок. А может, варенье. Какая разница?", /datum/reagent/consumable/berryjuice),
		"hf_watermelonjuice" = list("арбузного сока", "Стакан арбузного сока.", /datum/reagent/consumable/watermelonjuice),
		"hf_potato_juice" = list("картофельного сока", "Бе-е…", /datum/reagent/consumable/potato_juice),
		"hf_pumpkinjuice" = list("тыквенного сока", null, /datum/reagent/consumable/pumpkinjuice),
		"hf_carrotjuice" = list("морковного сока", "Та же морковь, только не хрустит.", /datum/reagent/consumable/carrotjuice),
		"hf_parsnipjuice" = list("сока пастернака", null, /datum/reagent/consumable/parsnipjuice),
		"hf_cucumberjuice" = list("огуречного сока", "Стакан огуречного сока.", /datum/reagent/consumable/cucumberjuice),
		// Bottles
		"hf_beer" = list("пива", "Пинта ледяного пива.", /datum/reagent/consumable/ethanol/beer),
		"hf_ale" = list("эля", "Пинта восхитительного ледяного эля.", /datum/reagent/consumable/ethanol/ale),
		"hf_light" = list("лёгкого пива", "Пинта водянистого лёгкого пива, холодного как лёд.", /datum/reagent/consumable/ethanol/beer/light),
		"hf_maltliquor" = list("солодового ликёра", "Пинта ледяного солодового ликёра.", /datum/reagent/consumable/ethanol/beer/maltliquor),
		"hf_whiskey" = list("виски", "Шелковистый виски с дымным ароматом выглядит в этом стакане весьма изысканно.", /datum/reagent/consumable/ethanol/whiskey),
		"hf_gin" = list("джина", "Стакан кристально чистого джина «Griffeater».", /datum/reagent/consumable/ethanol/gin),
		"hf_vodka" = list("водки", "В стакане водка. Xynta.", /datum/reagent/consumable/ethanol/vodka),
		"hf_tequila" = list("текилы", "Не хватает только цветных очков странной формы!", /datum/reagent/consumable/ethanol/tequila),
		"hf_rum" = list("рома", "Так и хочется вымолить себе пиратский костюм, правда?", /datum/reagent/consumable/ethanol/rum),
		"hf_vermouth" = list("вермута", "И зачем вы вообще пьёте его в чистом виде?", /datum/reagent/consumable/ethanol/vermouth),
		"hf_cognac" = list("коньяка", "Чёрт, стоит взять стакан в руку, и уже чувствуешь себя французским аристократом.", /datum/reagent/consumable/ethanol/cognac),
		"hf_wine" = list("вина", "Весьма изысканный на вид напиток.", /datum/reagent/consumable/ethanol/wine),
		"hf_kahlua" = list("кофейного ликёра «RR»", "ЧЁРТ, ДА ЭТО ВЫГЛЯДИТ РОБАСТНО!", /datum/reagent/consumable/ethanol/kahlua),
		"hf_amaretto" = list("амаретто", "С виду сладкий и густой, как сироп.", /datum/reagent/consumable/ethanol/amaretto),
		"hf_hcider" = list("крепкого сидра", "На вкус как осень… Нет, постойте, как листопад!", /datum/reagent/consumable/ethanol/hcider),
		"hf_absinthe" = list("абсента", "Крепость под стать запаху.", /datum/reagent/consumable/ethanol/absinthe),
		"hf_sake" = list("саке", "Традиционная чашечка саке.", /datum/reagent/consumable/ethanol/sake),
		"hf_grappa" = list("граппы", "Изысканный напиток. Его придумали, чтобы остатки винограда после изготовления вина не пропадали зря.", /datum/reagent/consumable/ethanol/grappa),
		"hf_applejack" = list("эпплджека", "Так и тянет пить его всю но-о-очь напролёт!", /datum/reagent/consumable/ethanol/applejack),
		"hf_wine_voltaic" = list("жёлтого вольтова вина", "Вино с электрическим зарядом. Подзаряжает эфириалов и при этом нетоксично.", /datum/reagent/consumable/ethanol/wine_voltaic),
		"hf_ethanol" = list("этанола", null, /datum/reagent/consumable/ethanol),
		"hf_fernet" = list("фернета", "Стакан чистого фернета. Только безумец станет пить его в одиночку.", /datum/reagent/consumable/ethanol/fernet),
		"hf_champagne" = list("шампанского", "В узком бокале хорошо видно, как медленно поднимаются пузырьки.", /datum/reagent/consumable/ethanol/champagne),
		"hf_goldschlager" = list("ликёра «Гольдшлегер»", "Стопроцентное доказательство того, что девочки-подростки выпьют что угодно, если там есть золото.", /datum/reagent/consumable/ethanol/goldschlager),
		"hf_patron" = list("текилы «Patrón»", "Пью «Patrón» в баре. Дамы здесь так себе.", /datum/reagent/consumable/ethanol/patron),
		"hf_kong" = list("виски «Kong»", "Пробуди в себе обезьяну!&#174;", /datum/reagent/consumable/ethanol/whiskey/kong),
		"hf_lizardwine" = list("вина ящеров", null, /datum/reagent/consumable/ethanol/lizardwine),
		"hf_trappist" = list("траппистского пива", "Католицизм с градусом в одном бокале.", /datum/reagent/consumable/ethanol/trappist),
		"hf_aged" = list("выдержанного рома", null, /datum/reagent/consumable/ethanol/rum/aged),
		// Coffee and desserts
		"hf_irishcoffee" = list("кофе по-ирландски", "Кофе с алкоголем. Пить его по утрам куда веселее, чем «Мимозу».", /datum/reagent/consumable/ethanol/irishcoffee),
		"hf_irish_cream" = list("ирландского сливочного ликёра", "Сливки с виски. А чего ещё вы ждали от ирландцев?", /datum/reagent/consumable/ethanol/irish_cream),
		"hf_irishcarbomb" = list("коктейля «Ирландская автомобильная бомба»", "«Ирландская автомобильная бомба».", /datum/reagent/consumable/ethanol/irishcarbomb),
		"hf_b52" = list("коктейля «Б-52»", "«Калуа», ирландский сливочный ликёр и коньяк. Вас разбомбит.", /datum/reagent/consumable/ethanol/b52),
		"hf_bananashake" = list("бананового шейка", "Молочный коктейль со вкусом банана.", /datum/reagent/consumable/bananashake),
		"hf_berry_blast" = list("смузи «Ягодный взрыв»", "Классический смузи из свежих ягод, собранных вручную. А может, и нет.", /datum/reagent/consumable/berry_blast),
		"hf_cafe_latte" = list("латте", "Приятный крепкий напиток. Хорошо освежает за чтением.", /datum/reagent/consumable/cafe_latte),
		"hf_caramelshake" = list("карамельного шейка", "Молочный коктейль со вкусом карамели.", /datum/reagent/consumable/caramelshake),
		"hf_cherryshake" = list("вишнёвого шейка", "Молочный коктейль со вкусом вишни.", /datum/reagent/consumable/cherryshake),
		"hf_chocolate_milk" = list("шоколадного молока", null, /datum/reagent/consumable/milk/chocolate_milk),
		"hf_choccyshake" = list("шоколадного шейка", "Молочный коктейль со вкусом шоколада.", /datum/reagent/consumable/choccyshake),
		"hf_funky_monkey" = list("смузи «Фанки Манки»", "Классический смузи с шоколадом и бананом. По официальным данным, ни одна обезьяна не пострадала.", /datum/reagent/consumable/funky_monkey),
		"hf_gibbfloats" = list("газировки «Dr. Gibb» с мороженым", "«Dr. Gibb» с мороженым сверху.", /datum/reagent/consumable/gibbfloats),
		"hf_glace" = list("глясе", /datum/glass_style/drinking_glass/glace::desc, /datum/reagent/consumable/glace),
		"hf_hot_coco" = list("горячего какао", "Любимый зимний напиток, с которым легко согреться.", /datum/reagent/consumable/hot_coco),
		"hf_icecoffee" = list("кофе со льдом", "Бодрит и освежает!", /datum/reagent/consumable/icecoffee),
		"hf_italian_coco" = list("горячего шоколада по-итальянски", "Вариация на тему любимого зимнего напитка. Всё для вашего удовольствия.", /datum/reagent/consumable/italian_coco),
		"hf_mokko" = list("мокко", /datum/glass_style/drinking_glass/mokko::desc, /datum/reagent/consumable/mokko),
		"hf_pumpkin_latte" = list("тыквенного латте", "Смесь кофе и тыквенного сока.", /datum/reagent/consumable/pumpkin_latte),
		"hf_soy_latte" = list("соевого латте", "Приятный освежающий напиток к хорошей книге.", /datum/reagent/consumable/soy_latte),
		"hf_strawberry_banana" = list("клубнично-бананового смузи", "Классический напиток, который сблизил столько людей…", /datum/reagent/consumable/strawberry_banana),
		"hf_strawberryshake" = list("клубничного шейка", "Молочный коктейль со вкусом клубники.", /datum/reagent/consumable/strawberryshake),
		"hf_vanilla_dream" = list("смузи «Ванильная мечта»", "Классический смузи с ванилью и свежими сливками.", /datum/reagent/consumable/vanilla_dream),
		"hf_vanillashake" = list("ванильного шейка", "Молочный коктейль со вкусом ванили.", /datum/reagent/consumable/vanillashake),
		// Refreshers
		"hf_agua_fresca" = list("агуа фреска", "На 90% состоит из воды, но всё равно освежает.", /datum/reagent/consumable/agua_fresca),
		"hf_aloe" = list("коктейля «Алоэ»", "Очень, очень, очень хорошо.", /datum/reagent/consumable/ethanol/aloe),
		"hf_arnold_palmer" = list("коктейля «Арнольд Палмер»", "После пары глотков так и хочется пару раз взмахнуть клюшкой для гольфа.", /datum/reagent/consumable/tea/arnold_palmer),
		"hf_bilk" = list("молочного пива", "Смесь молока и пива. Для алкоголиков, которые боятся остеопороза.", /datum/reagent/consumable/ethanol/bilk),
		"hf_bloody_mary" = list("коктейля «Кровавая Мэри»", "Томатный сок с водкой и капелькой лайма. На вкус как убийство в жидком виде.", /datum/reagent/consumable/ethanol/bloody_mary),
		"hf_cream_soda" = list("крем-соды", "Классическая космоамериканская газировка со вкусом ванили.", /datum/reagent/consumable/cream_soda),
		"hf_cucumberlemonade" = list("огуречного лимонада", "Лимонад пахнет огурцом. Уж этим-то я точно не отравлюсь.", /datum/reagent/consumable/cucumberlemonade),
		"hf_iced_beer" = list("пива со льдом", "Пиво такое холодное, что вокруг него замерзает воздух.", /datum/reagent/consumable/ethanol/iced_beer),
		"hf_lemonade" = list("лимонада", "Этот напиток почему-то вызывает ностальгию.", /datum/reagent/consumable/lemonade),
		"hf_mead" = list("медовухи", "Напиток из Вальхаллы.", /datum/reagent/consumable/ethanol/mead),
		"hf_roy_rogers" = list("коктейля «Рой Роджерс»", "На 90% в этом стакане сахар.", /datum/reagent/consumable/roy_rogers),
		"hf_sbiten" = list("сбитня", "Жгучая смесь водки и пряностей. Очень горячая.", /datum/reagent/consumable/ethanol/sbiten),
		"hf_screwdrivercocktail" = list("коктейля «Отвёртка»", "Простая, но превосходная смесь водки и апельсинового сока. В самый раз для уставшего инженера.", /datum/reagent/consumable/ethanol/screwdrivercocktail),
		"hf_shirley_temple" = list("коктейля «Ширли Темпл»", "Имбирный эль с гренадином промышленного производства.", /datum/reagent/consumable/shirley_temple),
		"hf_snowwhite" = list("коктейля «Белоснежка»", "Холодный освежающий напиток.", /datum/reagent/consumable/ethanol/snowwhite),
		"hf_squirt_cider" = list("сидра «Сквирт»", "Сидр «Сквирт» живо вас закалит. Если бы ещё не это затхлое послевкусие.", /datum/reagent/consumable/ethanol/squirt_cider),
		"hf_tiltaellen" = list("напитка «Тильтэллен»", "Фу… Свернулось.", /datum/reagent/consumable/ethanol/tiltaellen),
		"hf_triple_citrus" = list("коктейля «Тройной цитрус»", "Смесь цитрусовых соков. С кислинкой, но мягкая на вкус.", /datum/reagent/consumable/triple_citrus),
		"hf_vodkatonic" = list("водки с тоником", "На случай, если джин с тоником недостаточно русский.", /datum/reagent/consumable/ethanol/vodkatonic),
		// Cocktails
		"hf_antifreeze" = list("коктейля «Антифриз»", "Освежает как ничто другое.", /datum/reagent/consumable/ethanol/antifreeze),
		"hf_black_russian" = list("коктейля «Чёрный русский»", "Для тех, кто не переносит лактозу. Столь же изыскан, как «Белый русский».", /datum/reagent/consumable/ethanol/black_russian),
		"hf_blue_blazer" = list("коктейля «Синий блейзер»", "Зрелищный напиток, изобретённый одним из отцов коктейльного искусства. Горящий виски переливают из одного стакана в другой. Если на улице теплее 10 °C, подавать его не полагается, хотя на космической станции об этом можно не беспокоиться.", /datum/reagent/consumable/ethanol/blue_blazer),
		"hf_changelingsting" = list("коктейля «Жало генокрада»", "Напиток с жалом.", /datum/reagent/consumable/ethanol/changelingsting),
		"hf_crevice_spike" = list("коктейля «Шип из расщелины»", "Либо вышибет из вас хмель, либо вырубит вас самих. Скорее всего, и то и другое.", /datum/reagent/consumable/ethanol/crevice_spike),
		"hf_drunken_espatier" = list("коктейля «Пьяный десантник»", "С этим напитком легче смотреть смерти в лицо.", /datum/reagent/consumable/ethanol/drunken_espatier),
		"hf_hiveminderaser" = list("коктейля «Стиратель улья»", "На случай, если даже импланты защиты разума уже не спасают.", /datum/reagent/consumable/ethanol/hiveminderaser),
		"hf_mississippi_queen" = list("коктейля «Королева Миссисипи»", "Стрижка маллет и обрезанные джинсовые шорты в комплект не входят.", /datum/reagent/consumable/mississippi_queen),
		"hf_moonshine" = list("самогона", "Вот вы и опустились на самое дно… Ещё вчера вечером ваша печень собрала чемоданы и ушла.", /datum/reagent/consumable/ethanol/moonshine),
		"hf_moscow_mule" = list("коктейля «Московский мул»", "Холодный напиток, напоминающий о «Дереликте».", /datum/reagent/consumable/ethanol/moscow_mule),
		"hf_soundhand" = list("коктейля «Саундхэнд»", /datum/glass_style/drinking_glass/soundhand::desc, /datum/reagent/consumable/ethanol/soundhand),
		"hf_syndicatebomb" = list("коктейля «Бомба Синдиката»", "Бомба Синдиката.", /datum/reagent/consumable/ethanol/syndicatebomb),
		"hf_trans_siberian_express" = list("коктейля «Транс-Сибирский Экспресс»", /datum/glass_style/drinking_glass/trans_siberian_express::desc, /datum/reagent/consumable/ethanol/trans_siberian_express),
		"hf_whiskeysoda" = list("виски с содовой", "Освежает как ничто другое.", /datum/reagent/consumable/ethanol/whiskeysoda),
		"hf_whiskey_sour" = list("коктейля «Виски сауэр»", "Лимонный сок с виски и щепоткой сахара. На удивление приятно.", /datum/reagent/consumable/ethanol/whiskey_sour),
		"hf_white_russian" = list("коктейля «Белый русский»", "Очень приятный на вид напиток. Хотя это, типа, просто твоё мнение, чувак.", /datum/reagent/consumable/ethanol/white_russian),
		// Blended cans
		"hf_starkist" = list("газировки «Star-kist»", "Вкус звезды в жидком виде. И немного тунца…?"),
		"hf_lipo" = list("газировки «Lip-O»", /obj/item/reagent_containers/cup/soda_cans/lipo::desc),
		"hf_air" = list("воздуха из банки", "Дефицита воздуха нет. Не пить."),
	)
	return captions

/// Look up the glass state of a single reagent or recipe output.
/proc/diner_glass_states()
	var/static/list/states
	if(!states)
		states = list()
		var/list/captions = diner_glass_captions()
		for(var/state in captions)
			var/list/caption = captions[state]
			var/reagent_type = length(caption) >= 3 ? caption[3] : null
			if(reagent_type)
				states[reagent_type] = state
	return states

/obj/item/reagent_containers/cup/glass/drinkingglass/diner/update_appearance(updates = ALL)
	. = ..()
	if(!(updates & (UPDATE_NAME | UPDATE_DESC)))
		return
	var/list/captions = diner_glass_captions()
	var/list/caption = icon == initial(icon) ? captions[icon_state] : null
	if(icon == 'modular_bandastation/overmap/icons/diner_mixes.dmi')
		var/static/list/mix_caption = list("авторской смеси", "Фирменный стакан «Хряка» с напитком по собственному рецепту.")
		caption = mix_caption
	last_caption = apply_diner_caption(src, caption, last_caption, updates)

/// Only the vessel is declined. Preserve names given by players.
/proc/apply_diner_caption(obj/item/reagent_containers/cup/vessel, list/caption, list/previous, updates)
	if(HAS_TRAIT(vessel, TRAIT_WAS_RENAMED))
		return previous
	if(caption && (updates & UPDATE_DESC))
		vessel.desc = caption[2] || initial(vessel.desc)
	if(!(updates & UPDATE_NAME))
		return previous
	var/base_name = initial(vessel.name)
	if(caption != previous)
		var/suffix = caption ? " [caption[1]]" : null
		vessel.ru_names_rename(ru_names_toml(base_name, suffix = suffix, override_base = base_name))
	if(caption)
		vessel.name = vessel.declent_ru(NOMINATIVE)
	return caption
