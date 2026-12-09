# Технические стандарты TGUI и таблица приёмки

Общие правила работы, границы diff и DM-стандарты заданы в [AGENTS.md](../AGENTS.md). Здесь собрана специфика TGUI и таблица выбора проверок.

## Стандарты TGUI (React 19 + TypeScript + Biome + Sass)

Источники: [TGUI README](../tgui/README.md), [biome.json](../biome.json), [tgui/tsconfig.json](../tgui/tsconfig.json), [main.scss](../tgui/packages/tgui/styles/main.scss).

- **Синтаксис и линтинг (`biome.json`, `tsc`):** 2 пробела для TSX/TS, single quotes, стрелочные функции (`useArrowFunction`), self-closing теги, без `var`, неиспользуемых импортов и `any`; типизируй `ui_data` и props (учитывай `strictNullChecks: true` и `BooleanLike`).
- **Компоненты и layout:** используй готовые компоненты `tgui-core/components` (`Window`, `Section`, `Stack`, `Button`, `Tabs`, `Input`, `Icon`, `LabeledList`, `NoticeBox`, `Box`) и штатные layouts вместо кастомных обёрток. Стили интерфейсов подключай в `tgui/packages/tgui/styles/main.scss` (современный Sass `@use`, не `@import`).
- **Масштабирование вместо `px`:** шрифты, отступы, карточки и скругления задавай в `em`/`rem` (`em()`/`rem()` из `styles/base.scss`) и токенах `~tgui-core/styles` (`--space-*`, `--border-radius-*`, `--border-thickness-*`), чтобы интерфейс масштабировался при любом `ui_scale`. Жёсткие `px` допустимы только для растровых спрайтов/иконок фиксированного размера.
- **Темизация и цвета:** не хардкодь `#hex`, `rgb()`, `rgba()` в `.tsx`/`.scss`. Используй CSS-переменные `~tgui-core/styles`, `styles/themes/*.scss` и `styles/css-variables.scss` (`--color-primary`, `--color-base`, `--color-text`, `--color-good`, `--color-bad`, `--color-border-primary` и др.) и relative color syntax (`hsl(from var(--color-...) ...)`).
- **Контракт DM ↔ TGUI и производительность:**
  - Контроллер TGUI (особенно отдельный `/datum`) реализует `ui_interact(mob/user, datum/tgui/ui)` через `SStgui.try_update_ui(user, src, ui)` без повторного пересоздания окна, если `try_update_ui` вернул `null` после `UI_CLOSE`.
  - Статичные каталоги и метаданные отдавай в `ui_static_data()` (с точечным `update_static_data()` при смене состояния), а не каждый тик в `ui_data()`.
  - В `ui_data()` избегай `view()`/`oview()`, побочных эффектов/чат-спама на тике поллинга и синхронной записи на диск без rate-limit и сброса при закрытии UI. На фронтенде выноси тяжёлую фильтрацию/группировку в `useMemo` и избегай лишних `useEffect` для производного состояния.
  - Клиентский `disabled` носит информативный характер; права, дистанция и состояние проверяются на сервере в `ui_act`.

## Таблица приёмки

Выбирай минимально достаточную проверку под конкретное изменение; обязательные проверки проекта сохраняются.

| Изменение | Проверка |
| --- | --- |
| DM | Includes/callsites, `tools/ci/check_grep.sh`, `dreamchecker`, штатная сборка, относящийся unit/runtime сценарий |
| TGUI | DM-контракт, `tools/build/build.bat tgui tgui-lint tgui-test` (или `bin/tgui-build.cmd`), [tgui-preview](../tgui/docs/preview.md) в браузере и кадр |
| Карты/ресурсы | Include/binding, maplint или DMI-проверка, атрибуция; runtime/кадр для поведения и внешнего вида |
| Переводы | Исходные TOML fragments, merge/schema и потребитель; generated `ru_names.toml` вручную не править |
| Агентский набор | `py -3 -B tools/agents/tests/check-content.py`, `git diff --check` и `tools/agents/repo/local-only.ps1 -Action check`; для утилит — `tools/agents/check.ps1` |
| MCP/установщик | Чистая установка/повтор, `initialize → tools/list → tools/call → shutdown` |

Build targets сверяй с `tools/build/build.ts` и [build README](../tools/build/README.md). DreamMaker-only не проверяет весь pipeline. Браузерный MCP проверяет веб-страницу, а не полноценный BYOND runtime.

После каждого изменения интерфейса TGUI открой затронутое окно через `bin/tgui-preview.cmd` с данными его DM-контракта. Проверь окно в штатном размере и затронутые состояния или действия, сохрани кадр и fixture в evidence.
