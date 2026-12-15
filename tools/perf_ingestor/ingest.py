#!/usr/bin/env python3
"""External profiler JSON ingestor for BandaStation performance analytics."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import logging
import os
from pathlib import Path
import re
import sys
import time
from typing import Any, Protocol

LOGGER = logging.getLogger("perf_ingestor")

SYMBOL_KIND_PROC = 2
SYMBOL_KIND_SENDMAPS = 4
PHASE_ROUND = 1
PHASE_INIT = 2
PHASE_SENDMAPS = 3
TRIGGER_PERIODIC = 1
TRIGGER_SPIKE = 2
TRIGGER_INIT = 3
TRIGGER_SHUTDOWN = 4
MAX_SYMBOL_LEN = 255
STATE_FILE_NAME = ".ingest_state.json"
PROFILE_SEQ_RE = re.compile(r"^profiler-[^-]+-[^-]+-(\d+)\.json$")
TABLE_PREFIX_RE = re.compile(r"^[A-Za-z0-9_]*$")


@dataclass(frozen=True)
class ProcEntry:
	name: str
	self_ms: float
	total_ms: float
	real_ms: float
	over_ms: float
	calls: int


@dataclass(frozen=True)
class IngestConfig:
	top_self: int = 40
	top_total: int = 40
	top_over: int = 25
	min_self_ms: float = 20.0
	max_procs: int = 80
	orphan_grace_seconds: int = 300
	delete_orphans_after_seconds: int = 86400
	max_file_bytes: int = 64 * 1024 * 1024
	delete_after_ingest: bool = False
	dry_run: bool = False


class DatabaseAdapter(Protocol):
	def begin(self) -> None: ...
	def commit(self) -> None: ...
	def rollback(self) -> None: ...
	def finish_read(self) -> None: ...
	def ensure_symbol_ids(self, kind: int, names: list[str]) -> dict[str, int]: ...
	def find_snapshot(self, round_id: int, profile_file: str) -> tuple[int, int] | None: ...
	def upsert_snapshot_procs(self, snapshot_id: int, rows: list[tuple[int, ProcEntry]]) -> None: ...
	def accumulate_round_procs(self, round_id: int, phase: int, rows: list[tuple[int, ProcEntry]]) -> None: ...
	def mark_snapshot_ingested(self, snapshot_id: int) -> None: ...
	def prune_old_snapshots(self, periodic_days: int, spike_days: int) -> dict[str, int]: ...


def _to_float(value: Any) -> float:
	if value is None or isinstance(value, bool):
		return 0.0
	try:
		num = float(value)
	except (TypeError, ValueError):
		return 0.0
	return num if num == num else 0.0


def _to_int(value: Any) -> int:
	if value is None or isinstance(value, bool):
		return 0
	try:
		return max(0, int(float(value)))
	except (TypeError, ValueError):
		return 0


def parse_profile_entries(raw_data: Any) -> list[ProcEntry]:
	if not isinstance(raw_data, list):
		return []
	merged: dict[str, ProcEntry] = {}
	for item in raw_data:
		if not isinstance(item, dict):
			continue
		raw_name = item.get("name")
		if not isinstance(raw_name, str):
			continue
		name = raw_name.strip()[:MAX_SYMBOL_LEN]
		if not name:
			continue
		self_ms = max(0.0, _to_float(item.get("self")) * 1000.0)
		total_ms = max(0.0, _to_float(item.get("total")) * 1000.0)
		real_ms = max(0.0, _to_float(item.get("real")) * 1000.0)
		over_ms = max(0.0, _to_float(item.get("over")) * 1000.0)
		calls = _to_int(item.get("calls"))
		prev = merged.get(name)
		if prev is None:
			merged[name] = ProcEntry(
				name=name,
				self_ms=self_ms,
				total_ms=total_ms,
				real_ms=real_ms,
				over_ms=over_ms,
				calls=calls,
			)
		else:
			merged[name] = ProcEntry(
				name=name,
				self_ms=prev.self_ms + self_ms,
				total_ms=prev.total_ms + total_ms,
				real_ms=prev.real_ms + real_ms,
				over_ms=prev.over_ms + over_ms,
				calls=prev.calls + calls,
			)
	return list(merged.values())


def parse_profile_json(text: str) -> list[ProcEntry]:
	data = json.loads(text)
	return parse_profile_entries(data)


def parse_sendmaps_entries(raw_data: Any) -> list[ProcEntry]:
	if not isinstance(raw_data, list):
		return []
	merged: dict[str, ProcEntry] = {}
	for item in raw_data:
		if not isinstance(item, dict):
			continue
		raw_name = item.get("name")
		if not isinstance(raw_name, str):
			continue
		name = raw_name.strip()[:MAX_SYMBOL_LEN]
		if not name:
			continue
		ms = max(0.0, _to_float(item.get("value")) * 1000.0)
		calls = _to_int(item.get("calls"))
		if ms <= 0 and calls <= 0:
			continue
		prev = merged.get(name)
		if prev is None:
			merged[name] = ProcEntry(
				name=name,
				self_ms=ms,
				total_ms=ms,
				real_ms=ms,
				over_ms=0.0,
				calls=calls,
			)
		else:
			merged[name] = ProcEntry(
				name=name,
				self_ms=prev.self_ms + ms,
				total_ms=prev.total_ms + ms,
				real_ms=prev.real_ms + ms,
				over_ms=0.0,
				calls=prev.calls + calls,
			)
	return sorted(merged.values(), key=lambda e: (-e.self_ms, -e.calls, e.name))


def parse_sendmaps_json(text: str) -> list[ProcEntry]:
	data = json.loads(text)
	return parse_sendmaps_entries(data)


def _load_companion_sendmaps(file_path: Path, config: IngestConfig) -> list[ProcEntry]:
	if not file_path.name.startswith("profiler-"):
		return []
	sendmaps_path = file_path.with_name(f"sendmaps-{file_path.name[len('profiler-'):]}")
	if not sendmaps_path.is_file():
		return []
	try:
		file_size = sendmaps_path.stat().st_size
	except OSError as exc:
		LOGGER.warning("Failed to stat companion sendmaps %s: %s", sendmaps_path, exc)
		return []
	if config.max_file_bytes > 0 and file_size > config.max_file_bytes:
		LOGGER.warning(
			"Skipping oversized sendmaps %s (%d bytes > limit %d)",
			sendmaps_path,
			file_size,
			config.max_file_bytes,
		)
		return []
	try:
		raw_text = sendmaps_path.read_text(encoding="utf-8", errors="replace")
		return parse_sendmaps_json(raw_text)
	except (OSError, json.JSONDecodeError) as exc:
		LOGGER.warning("Failed to parse companion sendmaps %s: %s", sendmaps_path, exc)
		return []


def select_top_procs(
	entries: list[ProcEntry],
	top_self: int = 40,
	top_total: int = 40,
	top_over: int = 25,
	min_self_ms: float = 20.0,
	max_procs: int = 80,
) -> list[ProcEntry]:
	if not entries:
		return []
	selected: dict[str, ProcEntry] = {}
	if top_self > 0:
		for entry in sorted(entries, key=lambda e: (-e.self_ms, -e.total_ms, e.name))[:top_self]:
			if entry.self_ms > 0 or entry.total_ms > 0 or entry.calls > 0:
				selected[entry.name] = entry
	if top_total > 0:
		for entry in sorted(entries, key=lambda e: (-e.total_ms, -e.self_ms, e.name))[:top_total]:
			if entry.total_ms > 0 or entry.self_ms > 0 or entry.calls > 0:
				selected[entry.name] = entry
	if top_over > 0:
		for entry in sorted(entries, key=lambda e: (-e.over_ms, -e.self_ms, e.name))[:top_over]:
			if entry.over_ms > 0:
				selected[entry.name] = entry
	if min_self_ms >= 0:
		for entry in entries:
			if entry.self_ms >= min_self_ms:
				selected[entry.name] = entry
	ordered = sorted(
		selected.values(),
		key=lambda e: (-e.self_ms, -e.total_ms, -e.over_ms, e.name),
	)
	if max_procs > 0:
		return ordered[:max_procs]
	return ordered


def discover_round_dirs(logs_root: Path) -> list[Path]:
	if not logs_root.exists():
		return []
	direct_meta = logs_root / "profiler" / "round_meta.json"
	dirs: set[Path] = set()
	if direct_meta.is_file():
		dirs.add(logs_root)
	for meta_path in logs_root.rglob("round_meta.json"):
		if meta_path.is_file() and meta_path.parent.name == "profiler":
			dirs.add(meta_path.parent.parent)
	return sorted(dirs)


def _load_round_meta(round_dir: Path) -> dict[str, Any] | None:
	meta_path = round_dir / "profiler" / "round_meta.json"
	if not meta_path.is_file():
		return None
	try:
		meta = json.loads(meta_path.read_text(encoding="utf-8", errors="replace"))
	except (OSError, json.JSONDecodeError) as exc:
		LOGGER.warning("Failed to read %s: %s", meta_path, exc)
		return None
	if not isinstance(meta, dict) or not isinstance(meta.get("round_id"), int):
		LOGGER.warning("Invalid round_meta.json in %s", meta_path)
		return None
	return meta


def _cleanup_profile_file(file_path: Path) -> None:
	file_path.unlink(missing_ok=True)
	if file_path.name.startswith("profiler-"):
		sendmaps_path = file_path.with_name(f"sendmaps-{file_path.name[len('profiler-'):]}")
		sendmaps_path.unlink(missing_ok=True)


def _dump_sort_key(prof_path: Path) -> tuple[int, str]:
	match = PROFILE_SEQ_RE.match(prof_path.name)
	if match:
		return (int(match.group(1)), prof_path.name)
	return (0, prof_path.name)


def _collect_profile_files(round_dir: Path) -> list[tuple[str, Path, int]]:
	items: list[tuple[str, Path, int]] = []
	init_path = round_dir / "init_profiler.json"
	if init_path.is_file():
		items.append(("init_profiler.json", init_path, PHASE_INIT))
	profiler_dir = round_dir / "profiler"
	if profiler_dir.is_dir():
		for prof_path in sorted(profiler_dir.glob("profiler-*.json"), key=_dump_sort_key):
			if prof_path.is_file():
				items.append((f"profiler/{prof_path.name}", prof_path, PHASE_ROUND))
	return items


def compute_profile_deltas(
	entries: list[ProcEntry],
	prev_entries: dict[str, ProcEntry],
) -> list[ProcEntry]:
	if not prev_entries:
		return entries
	deltas: list[ProcEntry] = []
	for cur in entries:
		prev = prev_entries.get(cur.name)
		if prev is None:
			deltas.append(cur)
			continue
		if (
			cur.calls < prev.calls
			or cur.self_ms + 1e-6 < prev.self_ms
			or cur.total_ms + 1e-6 < prev.total_ms
		):
			deltas.append(cur)
			continue
		d_self = max(0.0, cur.self_ms - prev.self_ms)
		d_total = max(0.0, cur.total_ms - prev.total_ms)
		d_real = max(0.0, cur.real_ms - prev.real_ms)
		d_over = max(0.0, cur.over_ms - prev.over_ms)
		d_calls = max(0, cur.calls - prev.calls)
		if d_self > 0 or d_total > 0 or d_real > 0 or d_over > 0 or d_calls > 0:
			deltas.append(
				ProcEntry(
					name=cur.name,
					self_ms=d_self,
					total_ms=d_total,
					real_ms=d_real,
					over_ms=d_over,
					calls=d_calls,
				)
			)
	return deltas


def _load_round_profile_state(
	round_dir: Path,
	max_file_bytes: int,
) -> tuple[int, dict[str, ProcEntry]]:
	state_path = round_dir / "profiler" / STATE_FILE_NAME
	if not state_path.is_file():
		return (0, {})
	try:
		if max_file_bytes > 0 and state_path.stat().st_size > max_file_bytes:
			return (0, {})
		raw = json.loads(state_path.read_text(encoding="utf-8", errors="replace"))
	except (OSError, json.JSONDecodeError) as exc:
		LOGGER.warning("Failed to read state %s: %s", state_path, exc)
		return (0, {})
	if not isinstance(raw, dict):
		return (0, {})
	last_snapshot_id = _to_int(raw.get("last_snapshot_id"))
	raw_entries = raw.get("entries")
	prev: dict[str, ProcEntry] = {}
	if isinstance(raw_entries, dict):
		for name, vals in raw_entries.items():
			if not isinstance(name, str) or not isinstance(vals, list) or len(vals) < 5:
				continue
			prev[name] = ProcEntry(
				name=name,
				self_ms=max(0.0, _to_float(vals[0])),
				total_ms=max(0.0, _to_float(vals[1])),
				real_ms=max(0.0, _to_float(vals[2])),
				over_ms=max(0.0, _to_float(vals[3])),
				calls=_to_int(vals[4]),
			)
	return (last_snapshot_id, prev)


def _save_round_profile_state(
	round_dir: Path,
	last_snapshot_id: int,
	entries: list[ProcEntry],
) -> None:
	state_path = round_dir / "profiler" / STATE_FILE_NAME
	tmp_path = round_dir / "profiler" / f"{STATE_FILE_NAME}.tmp"
	payload = {
		"last_snapshot_id": last_snapshot_id,
		"entries": {
			e.name: [e.self_ms, e.total_ms, e.real_ms, e.over_ms, e.calls]
			for e in entries
			if e.self_ms > 0 or e.total_ms > 0 or e.real_ms > 0 or e.over_ms > 0 or e.calls > 0
		},
	}
	tmp_path.write_text(json.dumps(payload), encoding="utf-8")
	os.replace(tmp_path, state_path)


def _read_profile_entries(file_path: Path, max_file_bytes: int) -> list[ProcEntry] | None:
	try:
		file_size = file_path.stat().st_size
	except OSError as exc:
		LOGGER.error("Failed to stat %s: %s", file_path, exc)
		return None
	if max_file_bytes > 0 and file_size > max_file_bytes:
		LOGGER.error(
			"Skipping oversized profile %s (%d bytes > limit %d)",
			file_path,
			file_size,
			max_file_bytes,
		)
		return None
	try:
		raw_text = file_path.read_text(encoding="utf-8", errors="replace")
		return parse_profile_json(raw_text)
	except (OSError, json.JSONDecodeError) as exc:
		LOGGER.error("Failed to parse %s: %s", file_path, exc)
		return None


def ingest_round_dir(
	round_dir: Path,
	db: DatabaseAdapter,
	config: IngestConfig,
	now_ts: float | None = None,
) -> dict[str, int]:
	stats = {
		"ingested": 0,
		"already_ingested": 0,
		"skipped_pending": 0,
		"skipped_orphan": 0,
		"deleted": 0,
		"errors": 0,
	}
	meta = _load_round_meta(round_dir)
	if meta is None:
		return stats

	round_id = meta["round_id"]
	current_ts = time.time() if now_ts is None else now_ts
	last_snapshot_id, prev_entries = _load_round_profile_state(round_dir, config.max_file_bytes)

	for rel_path, file_path, phase in _collect_profile_files(round_dir):
		snapshot_row = db.find_snapshot(round_id, rel_path)
		if snapshot_row is None:
			try:
				age = current_ts - file_path.stat().st_mtime
			except OSError:
				age = 0.0
			if (
				config.delete_after_ingest
				and not config.dry_run
				and config.delete_orphans_after_seconds > 0
				and age >= config.delete_orphans_after_seconds
			):
				_cleanup_profile_file(file_path)
				stats["deleted"] += 1
				LOGGER.warning(
					"Deleted stale orphan profile %s (round %s, age %.0fs)",
					file_path,
					round_id,
					age,
				)
			elif age >= config.orphan_grace_seconds:
				stats["skipped_orphan"] += 1
				LOGGER.warning(
					"Orphan profile %s (round %s, age %.0fs): no perf_snapshot row",
					file_path,
					round_id,
					age,
				)
			else:
				stats["skipped_pending"] += 1
				if phase == PHASE_ROUND:
					# Preserve dump sequence order so later dumps wait for pending delta baseline.
					break
			continue

		snapshot_id, procs_ingested = snapshot_row
		if procs_ingested == 1:
			stats["already_ingested"] += 1
			if phase == PHASE_ROUND and snapshot_id > last_snapshot_id:
				recovered = _read_profile_entries(file_path, config.max_file_bytes)
				if recovered is None:
					stats["errors"] += 1
					break
				if not config.dry_run:
					try:
						_save_round_profile_state(round_dir, snapshot_id, recovered)
					except OSError as exc:
						stats["errors"] += 1
						LOGGER.error(
							"Failed to recover delta state for round %s from %s: %s",
							round_id,
							file_path,
							exc,
						)
						break
				last_snapshot_id = snapshot_id
				prev_entries = {e.name: e for e in recovered}
			if config.delete_after_ingest and not config.dry_run:
				_cleanup_profile_file(file_path)
				stats["deleted"] += 1
			continue

		entries = _read_profile_entries(file_path, config.max_file_bytes)
		if entries is None:
			stats["errors"] += 1
			continue

		delta_entries = compute_profile_deltas(entries, prev_entries) if phase == PHASE_ROUND else entries
		top_entries = select_top_procs(
			delta_entries,
			top_self=config.top_self,
			top_total=config.top_total,
			top_over=config.top_over,
			min_self_ms=config.min_self_ms,
			max_procs=config.max_procs,
		)
		sendmaps_entries = _load_companion_sendmaps(file_path, config)

		if config.dry_run:
			stats["ingested"] += 1
			if phase == PHASE_ROUND:
				if snapshot_id > last_snapshot_id:
					last_snapshot_id = snapshot_id
				prev_entries = {e.name: e for e in entries}
			LOGGER.info(
				"[dry-run] round=%s snapshot=%s file=%s selected=%d/%d sendmaps=%d",
				round_id,
				snapshot_id,
				rel_path,
				len(top_entries),
				len(delta_entries),
				len(sendmaps_entries),
			)
			continue

		try:
			db.begin()
			if top_entries:
				sym_map = db.ensure_symbol_ids(SYMBOL_KIND_PROC, [e.name for e in top_entries])
				rows = [(sym_map[e.name], e) for e in top_entries if e.name in sym_map]
				if rows:
					db.upsert_snapshot_procs(snapshot_id, rows)
					db.accumulate_round_procs(round_id, phase, rows)
			if sendmaps_entries:
				sm_map = db.ensure_symbol_ids(SYMBOL_KIND_SENDMAPS, [e.name for e in sendmaps_entries])
				sm_rows = [(sm_map[e.name], e) for e in sendmaps_entries if e.name in sm_map]
				if sm_rows:
					db.upsert_snapshot_procs(snapshot_id, sm_rows)
					db.accumulate_round_procs(round_id, PHASE_SENDMAPS, sm_rows)
			db.mark_snapshot_ingested(snapshot_id)
			db.commit()
		except Exception as exc:
			db.rollback()
			stats["errors"] += 1
			LOGGER.error("DB ingest failed for %s (snapshot %s): %s", file_path, snapshot_id, exc)
			if phase == PHASE_ROUND:
				# Do not advance delta state past a failed DB write.
				break
			continue

		stats["ingested"] += 1
		if phase == PHASE_ROUND:
			try:
				_save_round_profile_state(round_dir, snapshot_id, entries)
			except OSError as exc:
				stats["errors"] += 1
				LOGGER.error("Failed to save state for round %s (%s): %s", round_id, file_path, exc)
				# Keep source profile intact so the next pass can recover the delta baseline.
				break
			last_snapshot_id = snapshot_id
			prev_entries = {e.name: e for e in entries}

		if config.delete_after_ingest:
			_cleanup_profile_file(file_path)
			stats["deleted"] += 1

	if (
		config.delete_after_ingest
		and not config.dry_run
		and config.delete_orphans_after_seconds > 0
	):
		state_path = round_dir / "profiler" / STATE_FILE_NAME
		if state_path.is_file() and not any((round_dir / "profiler").glob("profiler-*.json")):
			try:
				state_age = current_ts - state_path.stat().st_mtime
			except OSError:
				state_age = 0.0
			if state_age >= config.delete_orphans_after_seconds:
				state_path.unlink(missing_ok=True)

	return stats


class MySQLAdapter:
	def __init__(
		self,
		host: str,
		port: int,
		user: str,
		password: str,
		database: str,
		table_prefix: str = "",
	) -> None:
		if not TABLE_PREFIX_RE.match(table_prefix):
			raise ValueError(f"Invalid table prefix: {table_prefix!r}")
		self.prefix = table_prefix
		self._conn = self._connect(host, port, user, password, database)
		self._symbol_cache: dict[tuple[int, str], int] = {}
		self._staged_symbols: dict[tuple[int, str], int] = {}

	@staticmethod
	def _connect(host: str, port: int, user: str, password: str, database: str) -> Any:
		try:
			import pymysql
			conn = pymysql.connect(
				host=host,
				port=port,
				user=user,
				password=password,
				database=database,
				charset="utf8mb4",
				autocommit=False,
			)
			return conn
		except ImportError:
			pass
		try:
			import mysql.connector
			conn = mysql.connector.connect(
				host=host,
				port=port,
				user=user,
				password=password,
				database=database,
				charset="utf8mb4",
				autocommit=False,
			)
			return conn
		except ImportError as exc:
			raise RuntimeError(
				"MySQL driver not installed. Install 'pymysql' or 'mysql-connector-python'."
			) from exc

	def _table(self, name: str) -> str:
		return f"`{self.prefix}{name}`"

	def close(self) -> None:
		self._conn.close()

	def begin(self) -> None:
		# Drivers with autocommit=False implicitly start a transaction on query.
		return

	def commit(self) -> None:
		self._conn.commit()
		if self._staged_symbols:
			self._symbol_cache.update(self._staged_symbols)
			self._staged_symbols.clear()

	def rollback(self) -> None:
		self._staged_symbols.clear()
		self._conn.rollback()

	def finish_read(self) -> None:
		self._staged_symbols.clear()
		self._conn.rollback()

	def find_snapshot(self, round_id: int, profile_file: str) -> tuple[int, int] | None:
		sql = (
			f"SELECT id, procs_ingested FROM {self._table('perf_snapshot')} "
			"WHERE round_id = %s AND profile_file = %s ORDER BY id DESC LIMIT 1"
		)
		cur = self._conn.cursor()
		try:
			cur.execute(sql, (round_id, profile_file))
			row = cur.fetchone()
			if row is None:
				return None
			return (int(row[0]), int(row[1]))
		finally:
			cur.close()
			self._conn.rollback()

	def ensure_symbol_ids(self, kind: int, names: list[str]) -> dict[str, int]:
		clean_names = list(dict.fromkeys(n[:MAX_SYMBOL_LEN] for n in names if n))
		missing = [
			n for n in clean_names
			if (kind, n) not in self._symbol_cache and (kind, n) not in self._staged_symbols
		]
		if missing:
			cur = self._conn.cursor()
			try:
				insert_sql = f"INSERT IGNORE INTO {self._table('perf_symbol_dict')} (kind, name) VALUES (%s, %s)"
				cur.executemany(insert_sql, [(kind, n) for n in missing])
				placeholders = ", ".join(["%s"] * len(missing))
				select_sql = (
					f"SELECT id, name FROM {self._table('perf_symbol_dict')} "
					f"WHERE kind = %s AND name IN ({placeholders})"
				)
				cur.execute(select_sql, [kind, *missing])
				for sym_id, sym_name in cur.fetchall():
					self._staged_symbols[(kind, str(sym_name))] = int(sym_id)
			finally:
				cur.close()
		result: dict[str, int] = {}
		for n in clean_names:
			sym_id = self._symbol_cache.get((kind, n))
			if sym_id is None:
				sym_id = self._staged_symbols.get((kind, n))
			if sym_id is not None:
				result[n] = sym_id
		return result

	def upsert_snapshot_procs(self, snapshot_id: int, rows: list[tuple[int, ProcEntry]]) -> None:
		if not rows:
			return
		sql = (
			f"INSERT INTO {self._table('perf_snapshot_procs')} "
			"(snapshot_id, symbol_id, self_ms, total_ms, real_ms, over_ms, calls) "
			"VALUES (%s, %s, %s, %s, %s, %s, %s) "
			"ON DUPLICATE KEY UPDATE "
			"self_ms = VALUES(self_ms), total_ms = VALUES(total_ms), "
			"real_ms = VALUES(real_ms), over_ms = VALUES(over_ms), calls = VALUES(calls)"
		)
		params = [
			(snapshot_id, sym_id, e.self_ms, e.total_ms, e.real_ms, e.over_ms, e.calls)
			for sym_id, e in rows
		]
		cur = self._conn.cursor()
		try:
			cur.executemany(sql, params)
		finally:
			cur.close()

	def accumulate_round_procs(self, round_id: int, phase: int, rows: list[tuple[int, ProcEntry]]) -> None:
		if not rows:
			return
		sql = (
			f"INSERT INTO {self._table('perf_round_procs')} "
			"(round_id, phase, symbol_id, self_ms, total_ms, real_ms, over_ms, calls) "
			"VALUES (%s, %s, %s, %s, %s, %s, %s, %s) "
			"ON DUPLICATE KEY UPDATE "
			"self_ms = self_ms + VALUES(self_ms), "
			"total_ms = total_ms + VALUES(total_ms), "
			"real_ms = real_ms + VALUES(real_ms), "
			"over_ms = over_ms + VALUES(over_ms), "
			"calls = calls + VALUES(calls)"
		)
		params = [
			(round_id, phase, sym_id, e.self_ms, e.total_ms, e.real_ms, e.over_ms, e.calls)
			for sym_id, e in rows
		]
		cur = self._conn.cursor()
		try:
			cur.executemany(sql, params)
		finally:
			cur.close()

	def mark_snapshot_ingested(self, snapshot_id: int) -> None:
		sql = f"UPDATE {self._table('perf_snapshot')} SET procs_ingested = 1 WHERE id = %s"
		cur = self._conn.cursor()
		try:
			cur.execute(sql, (snapshot_id,))
		finally:
			cur.close()

	def prune_old_snapshots(self, periodic_days: int, spike_days: int) -> dict[str, int]:
		cur = self._conn.cursor()
		try:
			where_clause = (
				"(s.trigger_type IN (%s, %s, %s) AND s.recorded_at < (NOW() - INTERVAL %s DAY)) "
				"OR (s.trigger_type = %s AND s.recorded_at < (NOW() - INTERVAL %s DAY))"
			)
			params = (
				TRIGGER_PERIODIC,
				TRIGGER_INIT,
				TRIGGER_SHUTDOWN,
				periodic_days,
				TRIGGER_SPIKE,
				spike_days,
			)

			cur.execute(
				f"DELETE ss FROM {self._table('perf_snapshot_subsystems')} ss "
				f"INNER JOIN {self._table('perf_snapshot')} s ON s.id = ss.snapshot_id "
				f"WHERE {where_clause}",
				params,
			)
			subsystems_deleted = max(0, cur.rowcount)

			cur.execute(
				f"DELETE sp FROM {self._table('perf_snapshot_procs')} sp "
				f"INNER JOIN {self._table('perf_snapshot')} s ON s.id = sp.snapshot_id "
				f"WHERE {where_clause}",
				params,
			)
			procs_deleted = max(0, cur.rowcount)

			cur.execute(
				f"DELETE s FROM {self._table('perf_snapshot')} s WHERE {where_clause}",
				params,
			)
			snapshots_deleted = max(0, cur.rowcount)

			cur.execute(
				f"DELETE FROM {self._table('perf_events')} "
				"WHERE recorded_at < (NOW() - INTERVAL %s DAY)",
				(periodic_days,),
			)
			events_deleted = max(0, cur.rowcount)
			self._conn.commit()
			return {
				"snapshots": snapshots_deleted,
				"snapshot_subsystems": subsystems_deleted,
				"snapshot_procs": procs_deleted,
				"events": events_deleted,
			}
		except Exception:
			self._conn.rollback()
			raise
		finally:
			cur.close()


def _merge_stats(total: dict[str, int], part: dict[str, int]) -> None:
	for key, val in part.items():
		total[key] = total.get(key, 0) + val


def run_once(logs_dirs: list[Path], db: DatabaseAdapter, config: IngestConfig) -> dict[str, int]:
	total = {
		"ingested": 0,
		"already_ingested": 0,
		"skipped_pending": 0,
		"skipped_orphan": 0,
		"deleted": 0,
		"errors": 0,
	}
	try:
		for logs_root in logs_dirs:
			for round_dir in discover_round_dirs(logs_root):
				_merge_stats(total, ingest_round_dir(round_dir, db, config))
	finally:
		finish_read = getattr(db, "finish_read", None)
		if callable(finish_read):
			finish_read()
	return total


def build_arg_parser() -> argparse.ArgumentParser:
	parser = argparse.ArgumentParser(description="Ingest BYOND world.Profile JSON dumps into MySQL.")
	parser.add_argument("--logs-dir", action="append", required=True, help="Root logs directory (repeatable).")
	parser.add_argument("--host", default="127.0.0.1")
	parser.add_argument("--port", type=int, default=3306)
	parser.add_argument("--user", required=True)
	parser.add_argument("--password", default=os.environ.get("PERF_DB_PASSWORD", ""))
	parser.add_argument("--database", required=True)
	parser.add_argument("--table-prefix", default="")
	mode = parser.add_mutually_exclusive_group()
	mode.add_argument("--once", action="store_true", help="Run a single ingest pass and exit (default).")
	mode.add_argument("--watch", action="store_true", help="Continuously poll logs directories.")
	parser.add_argument("--interval", type=int, default=15, help="Poll interval in seconds for --watch.")
	parser.add_argument("--dry-run", action="store_true", help="Parse and select Top-K without writing DB or deleting.")
	delete_group = parser.add_mutually_exclusive_group()
	delete_group.add_argument("--delete-after-ingest", action="store_true", help="Delete processed profiler JSON files.")
	delete_group.add_argument("--keep-files", action="store_true", help="Keep profiler JSON files (default).")
	parser.add_argument("--prune", action="store_true", help="Prune old perf_snapshot rows while keeping round summaries.")
	parser.add_argument("--periodic-days", type=int, default=30)
	parser.add_argument("--spike-days", type=int, default=180)
	parser.add_argument("--top-self", type=int, default=40)
	parser.add_argument("--top-total", type=int, default=40)
	parser.add_argument("--top-over", type=int, default=25)
	parser.add_argument("--min-self-ms", type=float, default=20.0)
	parser.add_argument("--max-procs", type=int, default=80)
	parser.add_argument("--orphan-grace-seconds", type=int, default=300)
	parser.add_argument(
		"--delete-orphans-after-hours",
		type=int,
		default=24,
		help="Delete orphan profile files older than N hours when --delete-after-ingest is set (0 disables).",
	)
	parser.add_argument(
		"--max-file-mb",
		type=int,
		default=64,
		help="Skip profiler JSON files larger than N MiB (0 disables).",
	)
	parser.add_argument(
		"--auto-prune-hours",
		type=int,
		default=6,
		help="In --watch mode, automatically run prune every N hours (0 disables).",
	)
	parser.add_argument("--log-level", default="INFO", choices=["DEBUG", "INFO", "WARNING", "ERROR"])
	return parser


def main(argv: list[str] | None = None) -> int:
	parser = build_arg_parser()
	args = parser.parse_args(argv)
	logging.basicConfig(
		level=getattr(logging, args.log_level),
		format="%(asctime)s [%(levelname)s] %(message)s",
	)

	logs_dirs = [Path(p) for p in args.logs_dir]
	config = IngestConfig(
		top_self=args.top_self,
		top_total=args.top_total,
		top_over=args.top_over,
		min_self_ms=args.min_self_ms,
		max_procs=args.max_procs,
		orphan_grace_seconds=args.orphan_grace_seconds,
		delete_orphans_after_seconds=max(0, args.delete_orphans_after_hours) * 3600,
		max_file_bytes=max(0, args.max_file_mb) * 1024 * 1024,
		delete_after_ingest=bool(args.delete_after_ingest),
		dry_run=bool(args.dry_run),
	)

	db = MySQLAdapter(
		host=args.host,
		port=args.port,
		user=args.user,
		password=args.password,
		database=args.database,
		table_prefix=args.table_prefix,
	)
	try:
		last_prune_at = 0.0
		if args.prune and not args.dry_run:
			pruned = db.prune_old_snapshots(args.periodic_days, args.spike_days)
			last_prune_at = time.monotonic()
			LOGGER.info("Pruned old snapshot data: %s", pruned)

		if args.watch:
			auto_prune_seconds = max(0, args.auto_prune_hours) * 3600
			while True:
				summary = run_once(logs_dirs, db, config)
				LOGGER.info("Ingest pass: %s", summary)
				if auto_prune_seconds > 0 and not args.dry_run:
					now_mono = time.monotonic()
					if last_prune_at == 0.0 or (now_mono - last_prune_at) >= auto_prune_seconds:
						pruned = db.prune_old_snapshots(args.periodic_days, args.spike_days)
						last_prune_at = now_mono
						LOGGER.info("Auto-pruned expired data: %s", pruned)
				time.sleep(max(1, args.interval))
		else:
			summary = run_once(logs_dirs, db, config)
			LOGGER.info("Ingest summary: %s", summary)
			return 1 if summary["errors"] > 0 else 0
	except KeyboardInterrupt:
		LOGGER.info("Interrupted, exiting.")
		return 0
	finally:
		db.close()


if __name__ == "__main__":
	sys.exit(main())
