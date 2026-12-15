# Ресурсы модуля Golden-Gardren

| Файл | Автор | Лицензия | Примечание |
| --- | --- | --- | --- |
| `icons/golden.dmi` | ZloyPe4eneg (исходник) | CC BY-SA 3.0 | Голден, 40×40. Закрытая и открытая кабина в четырёх направлениях, отдельный кадр обломков. |
| `icons/gardren.dmi` | ZloyPe4eneg (исходник) | CC BY-SA 3.0 | Гардрен, 40×40. Закрытая и открытая кабина в четырёх направлениях, отдельный кадр обломков. |
| `icons/golden_gardren.dmi` | ZloyPe4eneg (исходник) | CC BY-SA 3.0 | Голден-Гардрен, 64×64. Закрытая и открытая кабина в четырёх направлениях, отдельный кадр обломков. |
| `icons/actions.dmi` | ZloyPe4eneg (концепт) | CC BY-SA 3.0 | 43 кадра 32×32 для действий экипажа и пИИ. Для ракетного удара использован спрайт `mech_ivanov` из [actions_mecha.dmi](../../icons/mob/actions/actions_mecha.dmi) с новой палитрой и шкалой восстановления. |
| `icons/summon_jets.dmi` | ZloyPe4eneg (концепт) | CC BY-SA 3.0 | Сопла на руках Голдена и на ранцах Гардрена и Голден-Гардрена. По шесть кадров 80×64 и маска свечения для каждого из четырёх направлений. |
| `sound/takeoff.ogg`, `sound/retro.ogg` | [Авторы записей](#звуки) | CC BY-SA 3.0 | Набор тяги и тормозной импульс при вызове имплантом. |
| `sound/dock.ogg` | [Авторы записей](#звуки) | CC BY-SA 3.0 | Старт Голдена, работа приводов и стыковка. |
| `sound/deploy.ogg` | [Авторы записей](#звуки) | CC BY-SA 3.0 | Подъём корпуса, двойной удар замков и низкий рёв двигателя. |
| `sound/retract.ogg` | [Авторы записей](#звуки) | CC BY-SA 3.0 | Снижение оборотов, сброс давления и открытие замков. |
| `sound/undock.ogg` | [Авторы записей](#звуки) | CC BY-SA 3.0 | Выход из люка, закрытие панелей и приземление Голдена. |
| `sound/step_left.ogg`, `sound/step_right.ogg` | [Авторы записей](#звуки) | CC BY-SA 3.0 | Два чередующихся шага собранного Голден-Гардрена. Удар подошвы, отклик подвески и шум привода. |

Исходные спрайты мехов — ZloyPe4eneg. Для новой версии использованы эскизы OpenAI ImageGen по предоставленной иллюстрации серо-зелёного меха. Автор иллюстрации не указан. Сама иллюстрация и эскизы в DMI не включены.

Для каждой формы заново отрисованы корпус, открытая кабина и обломки. Свечение визора и индикаторов вынесено в отдельные кадры `-glow`. [Лист спрайтов](docs/sprites.png) показывает все три формы. Освещение в колонке «В темноте» имитировано. Нижняя строка показывает старые кнопки из PR №3. Актуальные иконки находятся в [actions.dmi](icons/actions.dmi).

Анимация объединения собрана из деталей этих спрайтов в четырёх направлениях. Голден запрыгивает на плечи Гардрена и опускается за подвижные бронепанели. У Голдена и Гардрена по 15 кадров стыковки (`golden-dock` и `gardren-dock`), у Голден-Гардрена 8 кадров раскрытия брони (`golden_gardren-deploy`).

При разделении Голден-Гардрен опускается и освобождает крепления за 8 кадров (`golden_gardren-retract`). Затем Голден спрыгивает на соседнюю клетку, а Гардрен закрывает люк. У каждого по 14 кадров в четырёх направлениях (`golden-undock` и `gardren-undock`).

## Звуки

Для звуков трансформации, шагов и полёта использованы фрагменты записей из каталога `sound/` проекта. При монтаже изменены скорость, высота и частотный баланс. Рёв двигателя, резонанс корпуса и отражения звука синтезированы для этой версии. Формат Ogg Vorbis, моно, 44,1 кГц.

| Исходные файлы в `sound/` | Авторы и записи | Лицензия источника |
| --- | --- | --- |
| `items/modsuit/rigstep_chonk.ogg` | majormoth, Aurora, см. [атрибуцию](../../sound/items/attributions.txt) | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) |
| `machines/crate/crate_close.ogg` | [lawnjelly](https://freesound.org/s/156892/) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| `misc/metal_creak.ogg` | [BloodPixelHero, Metal door creak](https://freesound.org/s/585323/) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `machines/airlock/airlock_latch_hiss.ogg` | [Usernameis1337](https://freesound.org/s/632755/) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `effects/heavy_drop1.ogg`, `effects/heavy_drop2.ogg` | [Rottako 1](https://freesound.org/s/693581/), [Rottako 2](https://freesound.org/s/693582/), обработка ArcaneMusic | CC0 |
| `effects/node_drilling.ogg` | [jedg](https://freesound.org/s/505826/), обработка ArcaneMusic | CC0 |
| `items/handling/materials/metal_pick_up.ogg` | [Hotlavaman](https://freesound.org/s/108673/) | CC0 |
| `machines/lever/lever_start.ogg`, `machines/lever/lever_stop.ogg` | [A_Kuha](https://freesound.org/s/676412/) | CC0 |
| `ambience/earth_rumble/earth_rumble.ogg` | [uagadugu, Cracking Earthquake](https://freesound.org/s/222521/) | CC0 |
| `items/jet_ignite.ogg`, `items/jet_active.ogg`, `items/jet_off.ogg` | [kyles](https://freesound.org/s/453408/) | CC0 |
