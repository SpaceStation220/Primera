# Performance Analytics Ingestor

Внешний ингестор для переноса Top-K проков из файлов `init_profiler.json` и `profiler/profiler-*.json` в таблицы MySQL (`perf_snapshot_procs`, `perf_round_procs`) без парсинга больших JSON внутри BYOND.

## Требования

- Python 3.11+
- Для работы с реальной MySQL: `pymysql` или `mysql-connector-python` (`pip install pymysql`)
- Права пользователя БД на таблицы `perf_*`: `SELECT`, `INSERT`, `UPDATE`, `DELETE`

## Быстрый старт

Проверка без записи в БД и без удаления файлов:

```bash
python3 tools/perf_ingestor/ingest.py \
	--logs-dir /path/to/server/data/logs \
	--host 127.0.0.1 --user perf_ingestor --database bandastation \
	--dry-run --once
```

Постоянный воркер (опрос каждые 15 секунд с удалением обработанных `profiler-*.json`):

```bash
PERF_DB_PASSWORD="..." python3 tools/perf_ingestor/ingest.py \
	--logs-dir /path/to/server/data/logs \
	--host 127.0.0.1 --user perf_ingestor --database bandastation \
	--watch --interval 15 --delete-after-ingest
```

Очистка старых детальных срезов и событий (по умолчанию детальные срезы и события > 30 дней, спайки > 180 дней; таблицы `perf_round_*` не удаляются). В режиме `--watch` автоочистка запускается каждые 6 часов (`--auto-prune-hours`), а также серверный DM автоматически чистит устаревшие строки батчами при старте раунда (`PERF_ANALYTICS_RETENTION_DAYS 30`):

```bash
PERF_DB_PASSWORD="..." python3 tools/perf_ingestor/ingest.py \
	--logs-dir /path/to/server/data/logs \
	--host 127.0.0.1 --user perf_ingestor --database bandastation \
	--once --prune --periodic-days 30 --spike-days 180
```

## Примечание о безопасности

- Если строка `perf_snapshot` ещё не появилась в БД (асинхронная запись из DM в процессе), файл пропускается без удаления.
- `perf_round_procs` обновляется только при `procs_ingested = 0` внутри транзакции вместе с установкой `procs_ingested = 1`, что исключает двойной подсчёт при повторных запусках.
- Удаление исходного JSON (и парного `sendmaps-*.json`) выполняется только после успешного `COMMIT`.

## Авто-комментарии в Testmerge PR (`tm_pr_report.py`)

Скрипт `tm_pr_report.py` сравнивает раунды каждого активного Testmerge PR (от `--min-rounds`, по умолчанию 3) с чистыми раундами без testmerges на тех же коммитах `master`.

Вариант A — прямая публикация с хоста по крону (без открытия БД наружу):

```bash
PERF_DB_PASSWORD="..." GITHUB_TOKEN="..." python3 tools/perf_ingestor/tm_pr_report.py \
	--host 127.0.0.1 --user perf_readonly --database bandastation \
	--repo owner/repo --publish-github
```

Вариант B — генерация JSON для GitHub Action (`.github/workflows/perf_tm_report.yml` с секретом `PERF_TM_REPORTS_URL`):

```bash
PERF_DB_PASSWORD="..." python3 tools/perf_ingestor/tm_pr_report.py \
	--host 127.0.0.1 --user perf_readonly --database bandastation \
	--output-json /var/www/internal/perf_tm_reports.json
```
