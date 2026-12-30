# Лицевые аугментации человека

Графика подготовлена для предложения sukatts. Ресурс `../../facial_augments_human.dmi` содержит две конструкции в шести палитрах — Bishop, Hephaestus, Interdyne, Shellguard, Xion и Zeng-Hu.

## Источники и лицензия

Палитры взяты из `modular_bandastation/augmentation_preferences/icons/*_augments.dmi` Primera. Скрытые подложки человеческого тела, глаз, волос и одежды в исходниках происходят из `icons/mob/human/` и `icons/mob/clothing/`. Авторы этих ресурсов — участники Primera/BandaStation и tgstation.

База исходных ресурсов — [Primera 9d6cc9c](https://github.com/SpaceStation220/Primera/tree/9d6cc9c577daa5907addaf86fb482d26a09d47f9). Новые лицевые оверлеи и производные изображения распространяются на условиях [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), с сохранением атрибуции исходных подложек.

Конструктивные референсы — механическая челюсть и раскрывающиеся лицевые пластины из киберпанк-фантастики, в том числе Cyberpunk: Edgerunners (CD PROJEKT RED / TRIGGER). Пиксели кадров и фанарта в игровые оверлеи не переносились.

## Редактирование

Каждый `.aseprite` имеет кадр 32×32, 40 кадров, 12 тегов и раздельные слои Mechanism, Mounts, Plates, Details. Два скрытых слоя Reference human M/F служат подложками и не входят в экспорт.

PNG-атласы — 320×128. Строки SOUTH, NORTH, EAST, WEST. Колонки — idle, open, eat1…eat8.

В DMI для каждой модели есть основной state, `_open` и однократный `_eat`. Длительность восьми кадров `_eat` — 1,12 секунды. При изменении таймингов синхронно обновлять длительность визуального таймера в `facial_augment_organs.dm`.

Изображение `preview.gif` показывает сборку исходных спрайтов на штатной кукле. Runtime-посадка дополнительно покрыта screenshot-тестом `facial_augmentation_appearance`.
