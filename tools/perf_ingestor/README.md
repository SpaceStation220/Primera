# Performance Analytics Ingestor

Внешний ингестор для переноса Top-K проков из файлов `init_profiler.json` и `profiler/profiler-*.json` в таблицы MySQL (`perf_snapshot_procs`, `perf_round_procs`) без парсинга больших JSON внутри BYOND.

## Требования

- Python 3.11+
- Для MySQL или MariaDB установите `pymysql` или `mysql-connector-python`.

## Обновление БД и права

Остановите сбор и старый процесс импорта. Сохраните резервную копию. На существующей БД версии 1.4 выполните блок 1.5 из [журнала миграций](../../SQL/bandastation/database_changelog.md) (он включает внешние ключи `ON DELETE CASCADE`, индекс `idx_recorded_at` и регистрирует версию 1.5). Если вы ранее устанавливали тестовый черновик 1.5 без внешних ключей, пересоздайте таблицы `perf_*` или добавьте FK и `idx_recorded_at` вручную. Файл `bandastation_update.sql` пересоздаёт игровые таблицы и предназначен только для новой базы.

Используйте фактический `FEEDBACK_TABLEPREFIX` во всех именах таблиц, включая `REFERENCES`, таблицу ревизий и команды ниже. Например, для `SS13_` таблица снимков называется `SS13_perf_snapshot`. В этом случае передавайте обоим скриптам `--table-prefix SS13_`.

Выберите игровую БД в SQL-клиенте. Для отдельных, заранее созданных пользователей на хосте достаточно следующих прав. В примере таблицы без префикса. Проверьте прежние права через `SHOW GRANTS` и отзовите избыточные, включая `DELETE` у ингестора.

```sql
GRANT SELECT (id, round_id, profile_file, procs_ingested), UPDATE (procs_ingested)
    ON perf_snapshot TO 'perf_ingestor'@'127.0.0.1';
GRANT SELECT, INSERT ON perf_symbol_dict TO 'perf_ingestor'@'127.0.0.1';
GRANT INSERT, SELECT (self_ms, total_ms, real_ms, over_ms, calls), UPDATE (self_ms, total_ms, real_ms, over_ms, calls)
    ON perf_snapshot_procs TO 'perf_ingestor'@'127.0.0.1';
GRANT INSERT, SELECT (self_ms, total_ms, real_ms, over_ms, calls), UPDATE (self_ms, total_ms, real_ms, over_ms, calls)
    ON perf_round_procs TO 'perf_ingestor'@'127.0.0.1';

GRANT SELECT ON perf_round_testmerges TO 'perf_readonly'@'127.0.0.1';
GRANT SELECT ON perf_round_summary TO 'perf_readonly'@'127.0.0.1';
GRANT SELECT ON perf_symbol_dict TO 'perf_readonly'@'127.0.0.1';
GRANT SELECT ON perf_round_procs TO 'perf_readonly'@'127.0.0.1';
GRANT SELECT ON perf_round_subsystems TO 'perf_readonly'@'127.0.0.1';
GRANT SELECT ON perf_round_harddels TO 'perf_readonly'@'127.0.0.1';
```

Для игрового сервера с выдачей прав по таблицам нужен `DELETE` на `perf_snapshot` и `perf_events` в дополнение к правам сбора метрик. После миграции перезапустите сервер для проверки версии схемы. Сбор включается флагом `PERF_ANALYTICS_ENABLED`.

## Быстрый старт

Передайте пароль через переменную окружения `PERF_DB_PASSWORD`. Команда ниже проверяет чтение снимков без записи и удаления файлов.

```bash
python3 tools/perf_ingestor/ingest.py \
	--logs-dir /path/to/server/data/logs \
	--host 127.0.0.1 --user perf_ingestor --database bandastation \
	--dry-run --once
```

Для постоянного импорта запустите один процесс. Он проверяет логи каждые 15 секунд и удаляет обработанные файлы.

```bash
python3 tools/perf_ingestor/ingest.py \
	--logs-dir /path/to/server/data/logs \
	--host 127.0.0.1 --user perf_ingestor --database bandastation \
	--watch --interval 15 --delete-after-ingest
```

## Хранение данных

При включённом сборе игровой сервер в начале раунда удаляет до 500 просроченных снимков и до 1000 событий. InnoDB удаляет детали снимка каскадно. Итоги `perf_round_*` остаются. Если накопилась очередь, очистка может занять несколько раундов.

- `PERF_ANALYTICS_RETENTION_DAYS` по умолчанию равен 30. Ноль отключает всю очистку БД, включая спайки.
- `PERF_ANALYTICS_SPIKE_RETENTION_DAYS` по умолчанию равен 180. Ноль сохраняет спайки бессрочно.
- Python больше не удаляет строки БД. Перенесите сроки в конфиг игры и уберите из запуска `--prune`, `--periodic-days`, `--spike-days` и `--auto-prune-hours`.

## Повторный запуск

- По умолчанию исходные файлы сохраняются. С `--delete-after-ingest` файлы без соответствующего снимка тоже могут быть удалены через 24 часа. Задайте `--delete-orphans-after-hours 0`, чтобы сохранить их.
- Ингестор помечает снимок обработанным и обновляет итоги в одной транзакции. Для вычисления разности между накопительными профилями он хранит предыдущие значения в `profiler/.ingest_state.json`. Сохраняйте этот файл при перезапуске.
- После сбоя между записью в БД и сохранением состояния ингестор восстановит значения из последнего обработанного профиля. При потере обоих файлов импорт следующих профилей этого раунда приостановится до их восстановления. Достаточно вернуть один из них.

## Авто-комментарии в Testmerge PR (`tm_pr_report.py`)

Скрипт `tm_pr_report.py` сравнивает раунды каждого активного Testmerge PR (от `--min-rounds`, по умолчанию 3) с чистыми раундами без testmerges на тех же коммитах `master`.

Вариант A. Для прямой публикации с хоста задайте `GITHUB_TOKEN` с правом `Pull requests: write`. Хост проверяет PR и авторство комментариев через GitHub GraphQL и публикует через REST.

```bash
python3 tools/perf_ingestor/tm_pr_report.py \
	--host 127.0.0.1 --user perf_readonly --database bandastation \
	--repo owner/repo --publish-github
```

Вариант B. Для [GitHub Actions](../../.github/workflows/perf_tm_report.yml) задайте секрет `PERF_TM_REPORTS_URL` с прямой HTTPS-ссылкой без редиректов. Записывать JSON должен только доверенный процесс, поскольку бот публикует его содержимое в PR.

```bash
python3 tools/perf_ingestor/tm_pr_report.py \
	--host 127.0.0.1 --user perf_readonly --database bandastation \
	--output-json /var/www/internal/perf_tm_reports.json
```
