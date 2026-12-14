---
name: bandastation-dm
description: Изменения Dream Maker в BandaStation, включая TTS220, сигналы, компоненты и DM-тесты.
---

# DM в BandaStation

1. Найди включение через `tgstation.dme` и локальные DME. Проследи родителя, overrides, вызовы и владельца состояния. Ищи существующие компоненты и сигналы в `code/__DEFINES/`, `modular_bandastation/_defines220/` и `modular_bandastation/_signals220/`.
2. Соблюдай [STYLE](../../../.github/guides/STYLE.md), [STANDARDS](../../../.github/guides/STANDARDS.md) и [AUTODOC](../../../.github/guides/AUTODOC.md). Используй табы, полные typepaths и статические типы. Для таймера проверь владельца и срок жизни `addtimer(CALLBACK(src, PROC_REF(finish), target), delay)`.
3. Пройди затронутые пункты [контракта и жизненного цикла](../../CODE_REVIEW.md), включая очистку ссылок, повторные действия и отмену за время ожидания. Для озвучки следуй [контексту TTS220](../../PROJECT_CONTEXT.md).
4. Выбери [проверки](../../VERIFICATION.md) и при необходимости [штатный DM-тест](../../../code/modules/unit_tests/README.md).
