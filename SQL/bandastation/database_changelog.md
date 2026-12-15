Any time you make a change to the schema files, remember to increment the database schema version. Generally increment the minor number, major should be reserved for significant changes to the schema. Both values go up to 255.

Make sure to also update `DB_MAJOR_VERSION_220` and `DB_MINOR_VERSION_220` in `modular_bandastation/_defines220/code/defines/subsystems.dm`.

The latest database version is 1.6. Apply missing versions in ascending order, including the revision insert exactly once per version.
Use your deployment's `FEEDBACK_TABLEPREFIX` on all table names, including references and `schema_revision_220`.
The full `bandastation_update.sql` recreates existing tables and is only for a new database.

---

Version 1.6, 15 December 2026

Stop collection and ingestion during the migration. Check for orphaned rows from earlier cleanup runs first.
If either count is nonzero, reconcile those rows from a backup or archive them and resolve the missing references before continuing.
Keep foreign key checks enabled.

```sql
SELECT COUNT(*) AS orphan_subsystems FROM `perf_snapshot_subsystems` d
LEFT JOIN `perf_snapshot` s ON s.id = d.snapshot_id WHERE s.id IS NULL;
SELECT COUNT(*) AS orphan_procs FROM `perf_snapshot_procs` d
LEFT JOIN `perf_snapshot` s ON s.id = d.snapshot_id WHERE s.id IS NULL;
```

Deleting an expired snapshot now removes its details atomically. Stop on any error and record the revision only after all three changes succeed.

```sql
ALTER TABLE `perf_snapshot_subsystems`
	ADD FOREIGN KEY (`snapshot_id`) REFERENCES `perf_snapshot` (`id`) ON DELETE CASCADE;
ALTER TABLE `perf_snapshot_procs`
	ADD FOREIGN KEY (`snapshot_id`) REFERENCES `perf_snapshot` (`id`) ON DELETE CASCADE;
ALTER TABLE `perf_events` ADD KEY `idx_recorded_at` (`recorded_at`);

INSERT INTO `schema_revision_220` (`major`, `minor`) VALUES (1, 6);
```

---

Version 1.5, 15 December 2026
Created performance analytics tables (`perf_*`). Apply the table prefix used by your deployment to all table names.

```sql
CREATE TABLE IF NOT EXISTS `perf_symbol_dict` (
	`id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
	`kind` TINYINT UNSIGNED NOT NULL,
	`name` VARCHAR(255) NOT NULL,
	PRIMARY KEY (`id`),
	UNIQUE KEY `uq_kind_name` (`kind`, `name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_round_summary` (
	`round_id` INT(11) NOT NULL,
	`started_at` DATETIME NOT NULL,
	`ended_at` DATETIME NULL,
	`duration_sec` INT UNSIGNED NOT NULL DEFAULT 0,
	`map_name` VARCHAR(64) NULL,
	`end_state` VARCHAR(64) NULL,
	`mode_result` VARCHAR(64) NULL,
	`master_commit` CHAR(40) NULL,
	`head_commit` CHAR(40) NULL,
	`has_testmerges` TINYINT(1) NOT NULL DEFAULT 0,
	`testmerge_count` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
	`byond_version` VARCHAR(16) NULL,
	`init_total_ms` INT UNSIGNED NOT NULL DEFAULT 0,
	`snapshot_count` INT UNSIGNED NOT NULL DEFAULT 0,
	`spike_count` INT UNSIGNED NOT NULL DEFAULT 0,
	`avg_players` FLOAT NOT NULL DEFAULT 0,
	`peak_players` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
	`avg_tidi` FLOAT NOT NULL DEFAULT 0,
	`max_tidi` FLOAT NOT NULL DEFAULT 0,
	`avg_maptick` FLOAT NOT NULL DEFAULT 0,
	`max_maptick` FLOAT NOT NULL DEFAULT 0,
	`avg_cpu` FLOAT NOT NULL DEFAULT 0,
	`avg_sendmaps_ms` FLOAT NOT NULL DEFAULT 0,
	`avg_air_ms` FLOAT NOT NULL DEFAULT 0,
	`avg_mc_ms` FLOAT NOT NULL DEFAULT 0,
	`avg_unaccounted_ms` FLOAT NOT NULL DEFAULT 0,
	`hard_deletes_total` INT UNSIGNED NOT NULL DEFAULT 0,
	`runtimes_total` INT UNSIGNED NOT NULL DEFAULT 0,
	`runtimes_skipped_total` INT UNSIGNED NOT NULL DEFAULT 0,
	PRIMARY KEY (`round_id`),
	KEY `idx_started_at` (`started_at`),
	KEY `idx_master_commit` (`master_commit`, `has_testmerges`, `map_name`),
	KEY `idx_map_started` (`map_name`, `started_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_round_testmerges` (
	`round_id` INT(11) NOT NULL,
	`pr_number` INT UNSIGNED NOT NULL,
	`pr_commit` CHAR(40) NULL,
	`pr_title` VARCHAR(255) NULL,
	`pr_author` VARCHAR(64) NULL,
	PRIMARY KEY (`round_id`, `pr_number`),
	KEY `idx_pr_number` (`pr_number`, `round_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_snapshot` (
	`id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
	`round_id` INT(11) NOT NULL,
	`recorded_at` DATETIME NOT NULL,
	`round_time_ds` INT UNSIGNED NOT NULL DEFAULT 0,
	`trigger_type` TINYINT UNSIGNED NOT NULL DEFAULT 1,
	`drift_delta_ds` FLOAT NOT NULL DEFAULT 0,
	`players` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
	`living_mobs` INT UNSIGNED NOT NULL DEFAULT 0,
	`dead_mobs` INT UNSIGNED NOT NULL DEFAULT 0,
	`tidi` FLOAT NOT NULL DEFAULT 0,
	`tidi_avg` FLOAT NOT NULL DEFAULT 0,
	`tickdrift` FLOAT NOT NULL DEFAULT 0,
	`maptick` FLOAT NOT NULL DEFAULT 0,
	`world_cpu` FLOAT NOT NULL DEFAULT 0,
	`mc_total_ms` FLOAT NOT NULL DEFAULT 0,
	`sendmaps_ms` FLOAT NOT NULL DEFAULT 0,
	`air_ms` FLOAT NOT NULL DEFAULT 0,
	`unaccounted_ms` FLOAT NOT NULL DEFAULT 0,
	`timers_count` INT UNSIGNED NOT NULL DEFAULT 0,
	`db_queries_delta` INT UNSIGNED NOT NULL DEFAULT 0,
	`db_active` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
	`db_standby` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
	`hard_deletes_delta` INT UNSIGNED NOT NULL DEFAULT 0,
	`gc_total_delta` INT UNSIGNED NOT NULL DEFAULT 0,
	`runtimes_delta` INT UNSIGNED NOT NULL DEFAULT 0,
	`runtimes_skipped_delta` INT UNSIGNED NOT NULL DEFAULT 0,
	`machines_processing` INT UNSIGNED NOT NULL DEFAULT 0,
	`air_active_turfs` INT UNSIGNED NOT NULL DEFAULT 0,
	`air_excited_groups` INT UNSIGNED NOT NULL DEFAULT 0,
	`air_hotspots` INT UNSIGNED NOT NULL DEFAULT 0,
	`profile_file` VARCHAR(255) NULL,
	`procs_ingested` TINYINT(1) NOT NULL DEFAULT 0,
	PRIMARY KEY (`id`),
	KEY `idx_round_time` (`round_id`, `recorded_at`),
	KEY `idx_recorded_trigger` (`recorded_at`, `trigger_type`),
	KEY `idx_pending_ingest` (`procs_ingested`, `profile_file`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_snapshot_subsystems` (
	`snapshot_id` BIGINT UNSIGNED NOT NULL,
	`symbol_id` INT UNSIGNED NOT NULL,
	`cost_ms` FLOAT NOT NULL DEFAULT 0,
	`tick_usage` FLOAT NOT NULL DEFAULT 0,
	`tick_overrun` FLOAT NOT NULL DEFAULT 0,
	`ticks` FLOAT NOT NULL DEFAULT 0,
	`slept_delta` INT UNSIGNED NOT NULL DEFAULT 0,
	`fires_delta` INT UNSIGNED NOT NULL DEFAULT 0,
	PRIMARY KEY (`snapshot_id`, `symbol_id`),
	KEY `idx_symbol_snapshot` (`symbol_id`, `snapshot_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_snapshot_procs` (
	`snapshot_id` BIGINT UNSIGNED NOT NULL,
	`symbol_id` INT UNSIGNED NOT NULL,
	`self_ms` FLOAT NOT NULL DEFAULT 0,
	`total_ms` FLOAT NOT NULL DEFAULT 0,
	`real_ms` FLOAT NOT NULL DEFAULT 0,
	`over_ms` FLOAT NOT NULL DEFAULT 0,
	`calls` INT UNSIGNED NOT NULL DEFAULT 0,
	PRIMARY KEY (`snapshot_id`, `symbol_id`),
	KEY `idx_symbol_self` (`symbol_id`, `self_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_round_subsystems` (
	`round_id` INT(11) NOT NULL,
	`symbol_id` INT UNSIGNED NOT NULL,
	`init_ms` FLOAT NOT NULL DEFAULT 0,
	`avg_cost_ms` FLOAT NOT NULL DEFAULT 0,
	`max_cost_ms` FLOAT NOT NULL DEFAULT 0,
	`avg_tick_usage` FLOAT NOT NULL DEFAULT 0,
	`max_tick_overrun` FLOAT NOT NULL DEFAULT 0,
	`slept_total` INT UNSIGNED NOT NULL DEFAULT 0,
	`fires_total` INT UNSIGNED NOT NULL DEFAULT 0,
	PRIMARY KEY (`round_id`, `symbol_id`),
	KEY `idx_symbol_round` (`symbol_id`, `round_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_round_procs` (
	`round_id` INT(11) NOT NULL,
	`phase` TINYINT UNSIGNED NOT NULL DEFAULT 1,
	`symbol_id` INT UNSIGNED NOT NULL,
	`self_ms` FLOAT NOT NULL DEFAULT 0,
	`total_ms` FLOAT NOT NULL DEFAULT 0,
	`real_ms` FLOAT NOT NULL DEFAULT 0,
	`over_ms` FLOAT NOT NULL DEFAULT 0,
	`calls` BIGINT UNSIGNED NOT NULL DEFAULT 0,
	PRIMARY KEY (`round_id`, `phase`, `symbol_id`),
	KEY `idx_symbol_phase_round` (`symbol_id`, `phase`, `round_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_round_harddels` (
	`round_id` INT(11) NOT NULL,
	`symbol_id` INT UNSIGNED NOT NULL,
	`qdels` INT UNSIGNED NOT NULL DEFAULT 0,
	`failures` INT UNSIGNED NOT NULL DEFAULT 0,
	`hard_deletes` INT UNSIGNED NOT NULL DEFAULT 0,
	`destroy_ms` FLOAT NOT NULL DEFAULT 0,
	`hard_delete_ms` FLOAT NOT NULL DEFAULT 0,
	`hard_delete_max_ms` FLOAT NOT NULL DEFAULT 0,
	`slept_destroy` INT UNSIGNED NOT NULL DEFAULT 0,
	PRIMARY KEY (`round_id`, `symbol_id`),
	KEY `idx_symbol_hd` (`symbol_id`, `hard_delete_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `perf_events` (
	`id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
	`round_id` INT(11) NOT NULL,
	`recorded_at` DATETIME NOT NULL,
	`round_time_ds` INT UNSIGNED NOT NULL DEFAULT 0,
	`category` VARCHAR(32) NOT NULL,
	`label` VARCHAR(128) NOT NULL,
	`details` VARCHAR(255) NULL,
	PRIMARY KEY (`id`),
	KEY `idx_round_events` (`round_id`, `recorded_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

INSERT INTO `schema_revision_220` (`major`, `minor`) VALUES (1, 5);
```

---

Version 1.4, 10 November 2026
Created token accounts. Apply the table prefix used by your deployment to both table names.

```sql
CREATE TABLE IF NOT EXISTS `antag_tokens` (
	`ckey` VARCHAR(32) NOT NULL,
	`tokens` INT UNSIGNED NOT NULL DEFAULT 0,
	`last_token_at` DATETIME NULL DEFAULT NULL,
	PRIMARY KEY (`ckey`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

INSERT INTO `schema_revision_220` (`major`, `minor`) VALUES (1, 4);
```

---

Version 1.3, 29 January 2024, by ROdenFL
Created the table: minesweeper

```sql
CREATE TABLE `minesweeper` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`date` DATETIME NOT NULL DEFAULT current_timestamp(),
	`ckey` VARCHAR(32) NOT NULL COLLATE 'utf8mb4_unicode_ci',
	`nickname` VARCHAR(32) NOT NULL COLLATE 'utf8mb4_unicode_ci',
	`time` INT(10) UNSIGNED NOT NULL,
	`points` INT(10) UNSIGNED NOT NULL,
	`points_per_sec` FLOAT(10) UNSIGNED NOT NULL,
	`width` TINYINT(3) UNSIGNED NOT NULL,
	`height` TINYINT(3) UNSIGNED NOT NULL,
	`bombs` TINYINT(3) UNSIGNED NOT NULL,
    PRIMARY KEY (`id`)
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;
```

---

Version 1.2, 22 July 2024, by larentoun
Created the table: budget

```sql
CREATE TABLE `budget` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `date` DATETIME NOT NULL DEFAULT current_timestamp(),
    `ckey` VARCHAR(32) NULL DEFAULT NULL COLLATE 'utf8mb4_unicode_ci',
    `amount` INT(10) UNSIGNED NOT NULL,
    `source` VARCHAR(32) NOT NULL COLLATE 'utf8mb4_general_ci',
    `date_start` DATETIME NOT NULL DEFAULT current_timestamp(),
    `date_end` DATETIME NULL DEFAULT (current_timestamp() + interval 1 month),
    `is_valid` TINYINT(1) NOT NULL DEFAULT '1',
    `discord_id` bigint(20) DEFAULT NULL,
    PRIMARY KEY (`id`) USING BTREE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB;
```

---

Version 1.1, 17 April 2024, by larentoun
Created the tables: schema_revision220, ckey_whitelist, admin_wl

```sql
CREATE TABLE `schema_revision220` (
  `major` TINYINT(3) unsigned NOT NULL,
  `minor` TINYINT(3) unsigned NOT NULL,
  `date` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`major`, `minor`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
```

```sql
CREATE TABLE `ckey_whitelist` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`date` DATETIME DEFAULT now() NOT NULL,
	`ckey` VARCHAR(32) NOT NULL,
	`adminwho` VARCHAR(32) NOT NULL,
	`port` INT(5) UNSIGNED NOT NULL,
	`date_start` DATETIME DEFAULT now() NOT NULL,
	`date_end` DATETIME NULL,
	`is_valid` BOOLEAN DEFAULT true NOT NULL,
	PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
```

```sql
CREATE TABLE `admin_wl` (
	`id` int(11) NOT NULL AUTO_INCREMENT,
	`ckey` varchar(32) COLLATE utf8mb4_unicode_ci NOT NULL,
	`admin_rank` varchar(32) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'Administrator',
	`level` int(2) NOT NULL DEFAULT '0',
	`flags` int(16) NOT NULL DEFAULT '0',
	PRIMARY KEY (`id`),
	KEY `ckey` (`ckey`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
```

---
