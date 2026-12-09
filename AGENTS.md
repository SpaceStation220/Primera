# AGENTS.md — BandaStation

Общайся на русском языке. Имена символов, пути, команды и фрагменты кода оставляй в оригинале. Не предполагай: до правки проследи `entrypoint → include → вызовы → состояние → потребитель` и побочные эффекты.

## 1. Принципы и границы

- **Проверка запроса:** если запрос содержит ошибку (лечит симптом вместо причины в общем коде, дублирует механику, противоречит гайдам, не имеет проверяемого критерия или требует согласования крупного PR), укажи на проблему со ссылкой на код/правило, предложи 1–3 альтернативы и дождись решения. Неоднозначный запрос уточняй конкретным scope и критерием готовности.
- **Границы diff:** меняй только запрошенное поведение и непосредственно нужные места; без попутного рефакторинга, переименований и правок соседнего кода (найденные рядом баги сообщай отдельно).
- **Минимальное решение:** сначала ищи готовый proc, компонент, элемент, trait, define, `COOLDOWN_*` или TGUI-компонент в `code/` и `modular_bandastation/`. Без спекулятивных обёрток, лишних опций и «на потом» кода. Осознанный компромисс помечай `// shortcut: <limit>, <when to upgrade>`.
- **Запреты:**
  - не добавляй legacy-метки `SS220 EDIT` / `BANDASTATION EDIT` (`ADDITION`, `REMOVAL`, `START`/`END`) и не требуй их на ревью;
  - не добавляй комментарии об авторстве ИИ и обёртки начала/конца агентских правок;
  - не редактируй вручную generated-файлы (`ru_names.toml`, собранные TGUI-бандлы);
  - не перезаписывай чужие незафиксированные изменения и не выполняй `commit`/`push`/PR без прямого запроса (ревью всегда read-only);
  - не обходи Git-guard (`git add -f`, `--no-verify`) и не выводи секреты/пользовательские runtime-данные.

## 2. Контекст и источники истины

BandaStation — форк `tgstation/tgstation` (SS13): BYOND Dream Maker (DM), TGUI (React 19 + TypeScript + Biome + Dart Sass), SQL, `.dmm`-карты. Полная карта путей и сборки — в [PROJECT_CONTEXT](.AGENTS/PROJECT_CONTEXT.md).

- **Ключевые инварианты проекта:**
  - озвучка только через `SStts220` (`modular_bandastation/tts/`); legacy `SStts` (`code/controllers/subsystem/tts.dm`) не используется и не расширяется;
  - переводы имён — `.toml`-фрагменты в `modular_bandastation/translations/public/ru_names/*.toml`;
  - конфиги в `config/` сохраняют обратную совместимость при деплое без обновления конфига.
- **Приоритет истины:** актуальный код и конфиги линтеров ([SpacemanDMM.toml](SpacemanDMM.toml), [__odlint.dm](__odlint.dm), [biome.json](biome.json), [tgui/tsconfig.json](tgui/tsconfig.json)) → проектные гайды → общие знания tg/DM. Старый код — контекст, не образец.
- **Гайды:** [STYLE](.github/guides/STYLE.md), [STANDARDS](.github/guides/STANDARDS.md), [AUTODOC](.github/guides/AUTODOC.md), [HARDDELETES](.github/guides/HARDDELETES.md), [CI](.github/guides/CI.md), [ATOMIZATION](.github/guides/ATOMIZATION.md), [CONTRIBUTING](.github/CONTRIBUTING.md), [TGUI](tgui/README.md) ([tutorial](tgui/docs/tutorial-and-examples.md), [state](tgui/docs/state-usage.md), [preview](tgui/docs/preview.md), [tests](tgui/docs/writing-tests.md)), [DM tests](code/modules/unit_tests/README.md).

## 3. Стандарты кода и ревью

Едины для разработки и ревью (замечание на ревью ссылается на конкретный файл и путь выполнения):

- **DM-синтаксис и идиомы:** табы, полные typepaths без относительных определений (`SpacemanDMM.toml`), статические типы вместо `:`, ранние возвраты, запрет однострочного `if (...) stmt`, `static` вместо `global` в типах. Для новых механик предпочитай `HAS_TRAIT`/`ADD_TRAIT`, `COOLDOWN_*`, `LAZY*`-списки и `WEAKREF()`.
- **Includes и ассеты:** новый `.dm` подключён в активную цепочку `.dme`. Новые звуки/`.dmi`/изображения имеют `ATTRIBUTION.md`.
- **Жизненный цикл и GC:** атомы инициализируются в `Initialize()`, не в `New()`; родительские вызовы и возвращаемые значения сохраняются. Ссылки в глобальных/статических списках, компонентах, таймерах, колбэках, UI, `vis_contents`, оверлеях очищаются при удалении (`Destroy()` возвращает `..()`, проверка `QDELETED()`).
- **Сигналы и таймеры:** обработчики начинаются с `SIGNAL_HANDLER` и не спят; колбэки через `PROC_REF` / `TYPE_PROC_REF` / `GLOBAL_PROC_REF` (вместо `sleep` — `addtimer(CALLBACK(...))`). Переиспользуй `COMSIG_*` (`code/__DEFINES/`, `modular_bandastation/_defines220/`, `_signals220/`); для нового сигнала на корневом проке ставь `SHOULD_CALL_PARENT(TRUE)`.
- **Асинхронность (TOCTOU) и доверие:** после любого ожидания (`input`, `tgui_input_*`, `tgui_alert`, `do_after`, `sleep`, таймер) повторно проверяй актора, цель, дистанцию, права и состояние. Ввод игрока, `Topic`, `ui_act` и refs недоверенны: валидация на сервере, `locate(ref) in ...`.
- **Производительность и списки:** в `process(seconds_per_tick)` масштабируй эффекты на `seconds_per_tick`. На горячих путях (`fire()`, `process()`, `Life()`, `ui_data()`, частые сигналы) избегай глобальных сканов, `range()`/`view()` на тик и поллинга вместо сигналов. В `for` по однородным спискам используй `as anything`; не мутируй общие/статические списки по алиасу.
- **SQL:** параметризованные запросы, `format_table_name()`, без имени БД; изменения схемы обновляют changelog, `schema_revision` и `DB_MAJOR_VERSION`/`DB_MINOR_VERSION`.
- **TGUI:** форма `ui_data`/`ui_static_data` и `act()`/`ui_act` согласована с учётом `BooleanLike` (`null`/`0`/`""` vs JS); сервер — источник истины, критичные UI сохраняют non-TGUI путь. Детали UI/TSX/SCSS — в [WORKFLOW_RULES](.AGENTS/WORKFLOW_RULES.md).

## 4. Проверки, инструментарий и отчёт

- Выбирай минимально достаточную проверку под риск (таблица в [WORKFLOW_RULES](.AGENTS/WORKFLOW_RULES.md)). Тесты не добавляются ради покрытия; для нового DM-теста используй реальную точку входа, детерминизм, `allocate()`, очистку общего состояния и убирай `TEST_FOCUS`/`TEST_REPEAT`.
- До открытия PR (даже при правке доков) прогоняй `dreamchecker` с версией `SPACEMAN_DMM_VERSION` из [dependencies.sh](dependencies.sh) в корне репозитория (убедившись, что `tgstation.test.dme` не перехватывает `SpacemanDMM.toml`).
- Для TGUI запускай `tools/build/build.bat tgui tgui-lint tgui-test` (или `bin/tgui-build.cmd`); для DM — `tools/ci/check_grep.sh`, `dreamchecker`, относящиеся `dm-test`. Разделяй compile, unit-тесты, DM runtime и браузерное preview.
- Старт/финиш с агентским набором: `py -3 -B tools/agents/repo/inspect-repo.py status` → работа (для длинных задач [TASK_STATE](.AGENTS/TASK_STATE.md)) → проверка полного diff, `git diff --check` и `tools/agents/repo/local-only.ps1 -Action check`. Справочник `.AGENTS/`: [README](.AGENTS/README.md), [TOOLS](.AGENTS/TOOLS.md), [PORTING](.AGENTS/PORTING.md), [KNOWN_ISSUES](.AGENTS/KNOWN_ISSUES.md).
- **Итог ответа:** в конце содержательного ответа кратко указывай фактические проверки, что не проверялось и известные ограничения/риски.
