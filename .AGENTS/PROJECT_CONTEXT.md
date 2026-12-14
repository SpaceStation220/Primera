# Контекст BandaStation

Русскоязычный форк tgstation для SS220. Проверяй факты по текущему checkout. Версии определяют [dependencies.sh](../dependencies.sh), `.tgs.yml` и файлы зависимостей.

| Область | Откуда начинать |
| --- | --- |
| DM | [tgstation.dme](../tgstation.dme) включает `code/` и [модули форка](../modular_bandastation/modular_bandastation.dme). У модулей есть собственные DME и метаданные, см. [пример](../modular_bandastation/example/_example.dme) |
| Озвучка | Только [TTS220](../modular_bandastation/tts/_tts.dme), `SStts220`. Проверяй с выключенным legacy TTS. Не адаптируй `SStts` без прямого запроса |
| Карты, ресурсы | `_maps/`, JSON и DM-шаблоны, `tools/mapmerge2/`, [maplint](../tools/maplint/README.md), `icons/`, `sound/`, модульные каталоги |
| TGUI | [README](../tgui/README.md), `tgui/packages/`, [скрипты](../tgui/package.json), [тестовая среда](../tgui/bunfig.toml) |
| Переводы | По одному TOML на имя в `modular_bandastation/translations/public/ru_names/`. [Сборщик](../tools/translations/merge_ru_names.py) создаёт `ru_names.toml` |
| Сборка | `BUILD.cmd` → `tools/build/build.bat` → `tools/bootstrap/javascript.bat` → [build.ts](../tools/build/build.ts) |
| CI и линтеры | [CI Suite](../.github/workflows/ci_suite.yml), [линтеры](../.github/workflows/run_linters.yml), [SpacemanDMM.toml](../SpacemanDMM.toml), [OpenDream](../__odlint.dm) |
| Персистентность | `SQL/` содержит схему и миграции. Конфигурацию `config/` меняют и на развёртываниях |

Не редактируй вручную сгенерированные переводы и сборки TGUI. До переноса механики с другого билда проверь местные API, зависимости и лицензию. Перед синхронизацией Git сверь адреса remotes, refs и локальные коммиты.
