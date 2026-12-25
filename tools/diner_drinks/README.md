# Напитки «Хряка Форсажа»

В 32×32 вкус передают цвет и одна узнаваемая деталь. Сохраняй форму стакана и высоту донышка. Анимируй пену, лёд или пузырьки. Проверь стык цикла и вид на витрине.

- **Напиток.** Для нового коктейля добавь рисунок в конец `bar.py`, а его номер и имя — в раздел `bar` файла `states.json`. Свяжи имя с реагентом и подписью в `diner_drink_text.dm`. Из корня с Python и Pillow выполни `python -m tools.diner_drinks.render --install`.
- **Миски.** Для адаптации штатного блюда добавь состояние в `tools/diner_bowls/states.json` и выполни `python -m tools.diner_bowls.render --install`.
- **Стаканы.** В `cups.py` лежат оба стакана, маски и общая печать. Команда `python -m tools.diner_drinks.cups --install` обновляет бумажный стакан в атласе посуды. После изменения печати пересобери также напитки, смеси и книгу.
- **Книга.** Сохрани порядок первых 33 иконок для кранов. Если атлас заполнен, увеличь `rows` в `DinerSodaArt.tsx`. Обнови иконки командой `python -m tools.diner_soda.render --drinks`.
- **Розлив.** Эффекты задаёт `DinerSodaFountain.ts`, экспорт слоёв — `canvas.cjs`. Запусти `python -m tools.diner_soda.render --install` с зависимостями TGUI и Playwright.
- **Смеси.** Слои добавок для разных уровней жидкости задаются в `mixes.py`. Пересборка — `python -m tools.diner_drinks.mixes --install`.
