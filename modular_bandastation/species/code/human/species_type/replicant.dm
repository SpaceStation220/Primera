/// An organic, human-looking species. Only the player chooses its origin and loyalties.
/datum/species/human/replicant
	name = "\improper Репликант"
	plural_form = "Репликанты"
	id = SPECIES_REPLICANT
	required_donator_level = DONATOR_TIER_5
	examine_limb_id = SPECIES_HUMAN
	changesource_flags = MIRROR_BADMIN
	inherent_traits = list(TRAIT_USES_SKINTONES, TRAIT_QUICK_CARRY)
	mutantbrain = /obj/item/organ/brain/replicant
	mutantheart = /obj/item/organ/heart/replicant
	mutantlungs = /obj/item/organ/lungs/replicant
	smoker_lungs = /obj/item/organ/lungs/smoker_lungs/replicant
	mutantliver = /obj/item/organ/liver/replicant
	mutanteyes = /obj/item/organ/eyes/replicant
	mutantears = /obj/item/organ/ears/replicant
	mutanttongue = /obj/item/organ/tongue/replicant
	mutantstomach = /obj/item/organ/stomach/replicant
	mutantappendix = /obj/item/organ/appendix/replicant
	environment_heat_gain = 1.1
	/// Revive signals can also be emitted by a heal on a living character.
	var/awaiting_revival = FALSE
	/// Mood updates fire repeatedly. Only react when crossing the severe stress threshold.
	var/under_severe_stress = FALSE

/datum/species/human/replicant/on_species_gain(mob/living/carbon/human/human, datum/species/old_species, pref_load, regenerate_icons = TRUE, replace_missing = TRUE)
	. = ..()
	MODIFY_PHYSIOLOGY(human, PHYS_COEFF_HUNGER_MOD, 1.2)
	MODIFY_PHYSIOLOGY(human, STAMINA, 0.8)
	human.update_movespeed()
	setup_compensation(human)
	awaiting_revival = human.stat == DEAD
	under_severe_stress = FALSE
	RegisterSignal(human, COMSIG_LIVING_DEATH, PROC_REF(on_death))
	RegisterSignal(human, COMSIG_LIVING_REVIVE, PROC_REF(on_revive))
	RegisterSignal(human, COMSIG_START_DREAMING, PROC_REF(on_replicant_dream))
	RegisterSignal(human, COMSIG_CARBON_MOOD_UPDATE, PROC_REF(on_replicant_mood))
	RegisterSignal(human, SIGNAL_ADDTRAIT(TRAIT_KNOCKEDOUT), PROC_REF(on_replicant_blackout))

/datum/species/human/replicant/on_species_loss(mob/living/carbon/human/human, datum/species/new_species, pref_load)
	UnregisterSignal(human, list(COMSIG_LIVING_DEATH, COMSIG_LIVING_REVIVE, COMSIG_START_DREAMING, COMSIG_CARBON_MOOD_UPDATE, SIGNAL_ADDTRAIT(TRAIT_KNOCKEDOUT)))
	teardown_compensation(human)
	MODIFY_PHYSIOLOGY(human, PHYS_COEFF_HUNGER_MOD, 1 / 1.2)
	MODIFY_PHYSIOLOGY(human, STAMINA, 1 / 0.8)
	human.update_movespeed()
	return ..()

/datum/species/human/replicant/get_physical_attributes()
	return "Внешне неотличимы от людей. Живые ткани, человеческая кровь и выносливые внутренние органы."

/datum/species/human/replicant/get_species_description()
	return "Репликанты — искусственно созданные люди. Сейчас они запрещены и тщательно скрывают своё происхождение. На станции вы числитесь человеком."

/datum/species/human/replicant/get_species_lore()
	return list(
		"Одних репликантов выращивали для тяжёлой работы во внешних мирах. Других — ради сердца, лёгких или печени, за которые заранее заплатил заказчик. С тех пор как репликантов запретили, выжившим приходится выдавать себя за обычных людей.",
		"Вашим первым воспоминанием может быть пробуждение во взрослом теле или детство в доме, которого никогда не существовало. Вы сами решаете, где и зачем создали вашего персонажа, чему он верит, как попал на станцию и кому доверяет.",
		"В личном досье можно указать дату создания, возраст, срок эксплуатации и назначение, а также записать до трёх воспоминаний. Все эти поля необязательны. Вы сами решаете, какие из воспоминаний правдивы. Срок эксплуатации остаётся частью истории персонажа.",
		"При создании репликанту дают имя по цвету или оттенку. Например, Миднайт Блэк — цвет полуночной темноты. Укажите настоящее имя в личных данных репликанта. В документах можно жить под псевдонимом.",
		"У каждого репликанта есть код из двух латинских инициалов настоящего имени и трёх цифр, которые выбираете вы. Например, у Миднайта Блэка с номером 209 код будет MB209. На родной радужке его можно разглядеть только после трёх секунд непрерывного осмотра медицинским фонариком-ручкой. На глазных протезах маркировки нет.",
		"В тканях каждого родного органа скрыта генетическая метка с тем же кодом. Прочитать её можно только при специальной экспертизе извлечённого органа. Все родные органы клона наследуют код оригинала. После пересадки орган сохраняет код донора. По нему нельзя установить происхождение получателя.",
	)

/datum/species/human/replicant/create_pref_unique_perks()
	return list(
		list(
			SPECIES_PERK_TYPE = SPECIES_POSITIVE_PERK,
			SPECIES_PERK_ICON = "heart-pulse",
			SPECIES_PERK_NAME = "Выносливые органы",
			SPECIES_PERK_DESC = "Все ваши родные органы выдерживают на 20% больше повреждений. Это свойство сохраняется при пересадке.",
		),
		list(
			SPECIES_PERK_TYPE = SPECIES_POSITIVE_PERK,
			SPECIES_PERK_ICON = "dumbbell",
			SPECIES_PERK_NAME = "Повышенная выносливость",
			SPECIES_PERK_DESC = "Вы теряете на 20% меньше выносливости. Ранения замедляют вас на 20% меньше. Вы быстрее поднимаете людей на плечи и на 25% меньше замедляетесь при переноске людей и перетаскивании грузов.",
		),
		list(
			SPECIES_PERK_TYPE = SPECIES_POSITIVE_PERK,
			SPECIES_PERK_ICON = "kit-medical",
			SPECIES_PERK_NAME = "Аварийная компенсация",
			SPECIES_PERK_DESC = "При тяжёлых ранениях вы дольше сохраняете сознание. В критическом состоянии вы медленнее теряете кровь, а урон от нехватки кислорода и постепенное повреждение органических органов снижаются на 20%. Расход питания утраивается. После стабилизации слабость замедляет вас на 45 секунд.",
		),
		list(
			SPECIES_PERK_TYPE = SPECIES_NEGATIVE_PERK,
			SPECIES_PERK_ICON = "temperature-high",
			SPECIES_PERK_NAME = "Ускоренный обмен веществ",
			SPECIES_PERK_DESC = "Вы расходуете на 20% больше питания и на 10% быстрее нагреваетесь в жаркой среде.",
		),
		list(
			SPECIES_PERK_TYPE = SPECIES_NEUTRAL_PERK,
			SPECIES_PERK_ICON = "fingerprint",
			SPECIES_PERK_NAME = "Вторая биография",
			SPECIES_PERK_DESC = "В документах и при сканировании вы числитесь человеком. Записанные вами воспоминания могут вернуться во сне, при сильном стрессе, потере сознания или после реанимации. Личное досье доступно вам в панели воспоминаний.",
		),
	)
