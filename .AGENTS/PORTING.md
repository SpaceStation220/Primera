# Git-защита и перенос

`AGENTS.md`, `.AGENTS/` и `tools/agents/` — версионируемые исходники. Машинный `.codex/`, рабочий `task_state/` и старый `.AGENTS/local/` исключаются локально в `.git/info/exclude` и защищаются pre-commit hook'ом (не обходи через `git add -f` / `--no-verify`).

```powershell
tools/agents/repo/local-only.ps1 -Action install
tools/agents/repo/local-only.ps1 -Action check
```

Custom hook, `core.hooksPath`, конфиг и чужой cache сохраняются без автоматического слияния. Hook локален и не заменяет серверную политику.

## Перенос в другой checkout

Основной путь — получить ветку через Git и выполнить `tools/agents/setup-tools.ps1`. Для передачи без Git:

```powershell
tools/agents/export-toolkit.ps1 -Destination (Join-Path $env:TEMP 'BandaStation-agent-toolkit')
# В созданном каталоге:
py -3 -B payload/tools/agents/lib/toolkit.py verify --bundle .
./Install.ps1 -Repository '<путь к BandaStation checkout>'
```

- Экспорт пишет в новый каталог `payload/` (без истории задач, конфига и зависимостей), `Install.ps1` и SHA256 `manifest.json`.
- `Install.ps1` проверяет `tgstation.dme`, `modular_bandastation/modular_bandastation.dme` и Git root; существующие различающиеся файлы не перезаписывает, Git-индекс не меняет.
- По умолчанию перенос запускает `setup-tools.ps1 -ConfigOnly` (`-InstallDependencies` ставит MCP-зависимости). После переноса выполни `tools/agents/check.ps1` и smoke-тесты из [TOOLS](TOOLS.md).
