# Инструменты и MCP

Команды выполняются из корня checkout. Требования: Windows, PowerShell 5.1 или 7, Python 3.11+, Node.js 20+ с npm, Git, `rg` и Microsoft Edge. Карта скриптов — [tools/agents/README](../tools/agents/README.md).

| Задача | Команда / инструмент |
| --- | --- |
| Git-аудит | `py -3 -B tools/agents/repo/inspect-repo.py status` |
| Includes DM | `py -3 -B tools/agents/repo/inspect-repo.py includes --path modular_bandastation/modular_bandastation.dme --depth 1 --limit 30` |
| Чтение UTF-8 | `py -3 -B tools/agents/repo/inspect-repo.py read --path tgstation.dme --start 1 --count 40` |
| Поиск / браузер | Встроенный `rg`/поиск или проектные MCP (`bandastation-ripgrep`, `bandastation-browser`) |
| Задачи | [TASK_STATE](TASK_STATE.md) |

## Установка проектных MCP (для локальных CLI вроде Codex)

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File tools/agents/setup-tools.ps1
# После перемещения checkout или обновления путей:
tools/agents/setup-tools.ps1 -ConfigOnly
```

- Зависимости (`@playwright/mcp` `0.0.80`, `mcp-ripgrep` `0.4.0`, SDK `1.29.0`; [MIT LICENSE](../tools/agents/mcp/ripgrep/LICENSE)) ставятся по lock-файлам с SHA256-проверкой в `%LOCALAPPDATA%/BandaStation/agent-tools/` (вне Git).
- Setup генерирует локальный `.codex/config.toml` из [шаблона](templates/codex.toml) для текущего checkout. Глобальные конфиги, модели, approvals и custom hooks/cache не перезаписываются. `-Repair` чинит управляемый cache; `-BrowserSeed` / `-RipgrepSeed` переиспользуют совместимый runtime.
- `bandastation-ripgrep` ограничен checkout (без `.git` и симлинков), `bandastation-browser` запускает изолированный headless Edge 1920×1080 (без пользовательских cookies). Останавливай только свои процессы.

## TGUI в браузере и отладка

- Preview без запуска игры: `bin/tgui-preview.cmd` или `tools/build/build.bat tgui-preview` (`http://127.0.0.1:5173/`, порт задаётся `--port=...`). Формат fixture/JSON — [tgui/docs/preview.md](../tgui/docs/preview.md), компоненты — [каталог tgui-core](https://tgstation.github.io/tgui-core/), токены — `~tgui-core/styles` и `tgui/packages/tgui/styles/`.
- Live-отладка в клиенте: `bin/tgui-dev.cmd`; DM hot-reload работает под отладчиком `auxtools` (`.vscode/launch.json`).
- Перед PR: `tools/build/build.bat tgui tgui-lint tgui-test` (или `bin/tgui-build.cmd`), `dreamchecker`, `tools/ci/check_grep.sh`, относящиеся `dm-test`.

## Карты через MCP

Для карт используй отдельный `bandastation-maps`: `tools/agents/setup-maps.ps1` (добавляет только свою секцию в локальный config и закреплённый SDK/Windows renderer; чужие таблицы, global config, hooks и excludes сохраняются).

- Проверки: `node tools/agents/mcp/maps-mcp.cjs --check` и `node tools/agents/tests/test-maps-mcp.cjs` (доступность tools в текущем клиенте проверяй отдельно после подключения/переоткрытия проекта).
- Чтение/поиск, изображения, транзакционные правки и maplint описаны в [maps/README](../tools/agents/maps/README.md). Перед изменением смотри общий вид, детали и референс; после prepare сравнивай исходник и кандидат в одинаковых координатах/масштабе. Статический PNG/maplint не заменяет проверку механики в BYOND.

## Проверка набора

```powershell
tools/agents/check.ps1                    # документация, синтаксис, task state, перенос, Git-guard
node tools/agents/mcp/ripgrep-mcp.cjs --check
node tools/agents/mcp/playwright-mcp.cjs --check
node tools/agents/tests/test-ripgrep-mcp.cjs
node tools/agents/tests/test-mcp.cjs
```

`--check` проверяет наличие runtime; `test-*.cjs` выполняют полный цикл `initialize → tools/list → tools/call → shutdown`. Подключение MCP в чате зависит от настроек клиента. Ограничения и перенос — [KNOWN_ISSUES](KNOWN_ISSUES.md), [PORTING](PORTING.md).
