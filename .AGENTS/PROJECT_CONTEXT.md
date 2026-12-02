# Контекст BandaStation

При работе сверяйся с актуальными исходниками и конфигами, а не со старыми отчётами. Общие правила и границы — в [AGENTS.md](../AGENTS.md).

| Область | Источник фактов |
| --- | --- |
| DM include graph | `tgstation.dme` → `code/` и `modular_bandastation/modular_bandastation.dme` |
| Модули | `modular_bandastation/<module>/_*.dme`, `_*.dm`, `code/`; [пример](../modular_bandastation/example/_example.dme) |
| Озвучка | Только TTS220: `SStts220`, [модуль и includes](../modular_bandastation/tts/_tts.dme). Legacy `SStts` не используется |
| Карты | `_maps/`, конфиги/includes, [maplint](../tools/maplint/README.md), `tools/mapmerge2/` |
| Ресурсы | `icons/`, `sound/`, модульные каталоги; проверяй DM binding, атрибуцию и runtime |
| TGUI | `tgui/packages/`, `tgui/package.json`, lock/config; [руководство](../tgui/README.md) |
| Переводы имён | `modular_bandastation/translations/public/ru_names/*.toml` → `tools/translations/merge_ru_names.py` → generated `ru_names.toml` |
| Сборка | `BUILD.cmd` → `tools/build/build.bat` → `tools/bootstrap/javascript.bat` → `tools/build/build.ts` |
| Версии и CI | `dependencies.sh`, `.tgs.yml`, `.github/workflows/run_linters.yml`, `ci_suite.yml`, [DM unit tests](../code/modules/unit_tests/README.md) |

Примечания:
- Include-инспектор читает текстовые ссылки `#include`, а не выполняет препроцессор DM — условия подключения проверяются сборкой и `dreamchecker`.
- Имена Git remotes не гарантируют их назначение: перед синхронизацией проверяй адреса, точные refs и локальные коммиты. Не переноси структуру каталогов, API и соглашения другого SS13-билда без проверки по этой базе.
