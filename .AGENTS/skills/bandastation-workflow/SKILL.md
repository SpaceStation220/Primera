---
name: bandastation-workflow
description: Use when working on BandaStation DM modules, TGUI interfaces, .dmm maps, ru_names translations, or multi-step task_state workflows.
---

# Маршрут работы с BandaStation

Опирайся на [AGENTS.md](../../../AGENTS.md) и [PROJECT_CONTEXT](../../PROJECT_CONTEXT.md).

1. **Старт:** `py -3 -B tools/agents/repo/inspect-repo.py status`. При многоэтапной задаче заведи/открой `TaskId` через [TASK_STATE](../../TASK_STATE.md).
2. **DM / карты / переводы:**
   - Проверь реальные includes (`inspect-repo.py includes`) и цепочку в `.dme`; сборка через `tools/build/build.bat` (targets в `tools/build/build.ts`).
   - Переводы добавляй только `.toml`-фрагментами в `modular_bandastation/translations/public/ru_names/`.
   - Перед PR: `tools/ci/check_grep.sh`, `dreamchecker` (учитывая `tgstation.test.dme` по [KNOWN_ISSUES](../../KNOWN_ISSUES.md)), относящиеся `dm-test`.
3. **TGUI:**
   - Сверься с [WORKFLOW_RULES](../../WORKFLOW_RULES.md) и DM `ui_data`/`ui_static_data`/`ui_act`.
   - Визуально проверь через `bin/tgui-preview.cmd`, затем прогони `tools/build/build.bat tgui tgui-lint tgui-test` (или `bin/tgui-build.cmd`).
4. **Завершение:** проверь весь diff к базе, выполни `git diff --check` и `tools/agents/repo/local-only.ps1 -Action check`. Установка/smoke MCP — [TOOLS](../../TOOLS.md).
