"""Unit and integration tests for tools/perf_ingestor/ingest.py."""

from __future__ import annotations

from datetime import datetime, timezone
import json
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))

import ingest  # noqa: E402


class SQLiteTestAdapter:
	prefix = ""

	def __init__(self, fail_on_commit: bool = False) -> None:
		self.conn = sqlite3.connect(":memory:")
		self.fail_on_commit = fail_on_commit
		self._symbol_cache: dict[tuple[int, str], int] = {}
		self._staged_symbols: dict[tuple[int, str], int] = {}
		self.finish_read_calls = 0
		self._init_schema()

	def _init_schema(self) -> None:
		self.conn.executescript(
			"""
			CREATE TABLE perf_symbol_dict (
				id INTEGER PRIMARY KEY AUTOINCREMENT,
				kind INTEGER NOT NULL,
				name TEXT NOT NULL,
				UNIQUE(kind, name)
			);
			CREATE TABLE perf_snapshot (
				id INTEGER PRIMARY KEY AUTOINCREMENT,
				round_id INTEGER NOT NULL,
				recorded_at TEXT NOT NULL,
				trigger_type INTEGER NOT NULL,
				profile_file TEXT,
				procs_ingested INTEGER NOT NULL DEFAULT 0
			);
			CREATE TABLE perf_snapshot_procs (
				snapshot_id INTEGER NOT NULL,
				symbol_id INTEGER NOT NULL,
				self_ms REAL NOT NULL DEFAULT 0,
				total_ms REAL NOT NULL DEFAULT 0,
				real_ms REAL NOT NULL DEFAULT 0,
				over_ms REAL NOT NULL DEFAULT 0,
				calls INTEGER NOT NULL DEFAULT 0,
				PRIMARY KEY (snapshot_id, symbol_id)
			);
			CREATE TABLE perf_round_procs (
				round_id INTEGER NOT NULL,
				phase INTEGER NOT NULL,
				symbol_id INTEGER NOT NULL,
				self_ms REAL NOT NULL DEFAULT 0,
				total_ms REAL NOT NULL DEFAULT 0,
				real_ms REAL NOT NULL DEFAULT 0,
				over_ms REAL NOT NULL DEFAULT 0,
				calls INTEGER NOT NULL DEFAULT 0,
				PRIMARY KEY (round_id, phase, symbol_id)
			);
			"""
		)
		self.conn.commit()

	def insert_snapshot(
		self,
		round_id: int,
		trigger_type: int,
		profile_file: str,
		recorded_at: str | None = None,
	) -> int:
		ts = recorded_at or datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
		cur = self.conn.execute(
			"INSERT INTO perf_snapshot (round_id, recorded_at, trigger_type, profile_file, procs_ingested) VALUES (?, ?, ?, ?, 0)",
			(round_id, ts, trigger_type, profile_file),
		)
		snap_id = int(cur.lastrowid)
		self.conn.commit()
		return snap_id

	def begin(self) -> None:
		self.conn.execute("BEGIN")

	def commit(self) -> None:
		if self.fail_on_commit:
			raise RuntimeError("simulated commit failure")
		self.conn.commit()
		if self._staged_symbols:
			self._symbol_cache.update(self._staged_symbols)
			self._staged_symbols.clear()

	def rollback(self) -> None:
		self._staged_symbols.clear()
		if self.conn.in_transaction:
			self.conn.rollback()

	def finish_read(self) -> None:
		self.finish_read_calls += 1
		self._staged_symbols.clear()
		if self.conn.in_transaction:
			self.conn.rollback()

	def ensure_symbol_ids(self, kind: int, names: list[str]) -> dict[str, int]:
		clean = list(dict.fromkeys(names))
		missing = [
			n for n in clean
			if (kind, n) not in self._symbol_cache and (kind, n) not in self._staged_symbols
		]
		if missing:
			for name in missing:
				self.conn.execute(
					"INSERT OR IGNORE INTO perf_symbol_dict (kind, name) VALUES (?, ?)",
					(kind, name),
				)
			placeholders = ", ".join(["?"] * len(missing))
			cur = self.conn.execute(
				f"SELECT id, name FROM perf_symbol_dict WHERE kind = ? AND name IN ({placeholders})",
				[kind, *missing],
			)
			for sym_id, sym_name in cur.fetchall():
				self._staged_symbols[(kind, str(sym_name))] = int(sym_id)
		result: dict[str, int] = {}
		for n in clean:
			sid = self._symbol_cache.get((kind, n))
			if sid is None:
				sid = self._staged_symbols.get((kind, n))
			if sid is not None:
				result[n] = sid
		return result

	def find_snapshots(self, round_id: int) -> dict[str, tuple[int, int]]:
		rows = self.conn.execute(
			"SELECT profile_file, id, procs_ingested FROM perf_snapshot WHERE round_id = ? ORDER BY id",
			(round_id,),
		)
		return {path: (sid, done) for path, sid, done in rows}

	def upsert_snapshot_procs(self, snapshot_id: int, rows: list[tuple[int, ingest.ProcEntry]]) -> None:
		self.conn.executemany(
			"""
			INSERT INTO perf_snapshot_procs (snapshot_id, symbol_id, self_ms, total_ms, real_ms, over_ms, calls)
			VALUES (?, ?, ?, ?, ?, ?, ?)
			ON CONFLICT(snapshot_id, symbol_id) DO UPDATE SET
				self_ms = excluded.self_ms,
				total_ms = excluded.total_ms,
				real_ms = excluded.real_ms,
				over_ms = excluded.over_ms,
				calls = excluded.calls
			""",
			[(snapshot_id, sid, e.self_ms, e.total_ms, e.real_ms, e.over_ms, e.calls) for sid, e in rows],
		)

	def accumulate_round_procs(self, round_id: int, phase: int, rows: list[tuple[int, ingest.ProcEntry]]) -> None:
		self.conn.executemany(
			"""
			INSERT INTO perf_round_procs (round_id, phase, symbol_id, self_ms, total_ms, real_ms, over_ms, calls)
			VALUES (?, ?, ?, ?, ?, ?, ?, ?)
			ON CONFLICT(round_id, phase, symbol_id) DO UPDATE SET
				self_ms = perf_round_procs.self_ms + excluded.self_ms,
				total_ms = perf_round_procs.total_ms + excluded.total_ms,
				real_ms = perf_round_procs.real_ms + excluded.real_ms,
				over_ms = perf_round_procs.over_ms + excluded.over_ms,
				calls = perf_round_procs.calls + excluded.calls
			""",
			[(round_id, phase, sid, e.self_ms, e.total_ms, e.real_ms, e.over_ms, e.calls) for sid, e in rows],
		)

	def claim_snapshot(self, snapshot_id: int) -> bool:
		return self.conn.execute(
			"UPDATE perf_snapshot SET procs_ingested = 1 WHERE id = ? AND procs_ingested = 0",
			(snapshot_id,),
		).rowcount == 1


class PerfIngestorTests(unittest.TestCase):
	def test_parse_and_select_top_procs(self) -> None:
		raw = [
			{"name": "/proc/high_self", "self": 0.25, "total": 0.30, "real": 0.30, "over": 0.0, "calls": 10},
			{"name": "/proc/high_total", "self": 0.005, "total": 1.20, "real": 1.20, "over": 0.0, "calls": 5},
			{"name": "/proc/high_over", "self": 0.002, "total": 0.01, "real": 0.01, "over": 0.50, "calls": 2},
			{"name": "/proc/above_threshold", "self": 0.025, "total": 0.025, "real": 0.025, "over": 0.0, "calls": 100},
			{"name": "/proc/noise", "self": 0.001, "total": 0.001, "real": 0.001, "over": 0.0, "calls": 1},
			{"name": None, "self": 99.0},
		]
		entries = ingest.parse_profile_entries(raw)
		self.assertEqual(len(entries), 5)
		self.assertEqual(entries[0].self_ms, 250.0)

		selected = ingest.select_top_procs(
			entries,
			top_self=1,
			top_total=1,
			top_over=1,
			min_self_ms=20.0,
			max_procs=10,
		)
		names = [e.name for e in selected]
		self.assertEqual(
			set(names),
			{"/proc/high_self", "/proc/high_total", "/proc/high_over", "/proc/above_threshold"},
		)
		self.assertNotIn("/proc/noise", names)

		capped = ingest.select_top_procs(entries, top_self=5, top_total=5, top_over=5, min_self_ms=0.0, max_procs=2)
		self.assertEqual([e.name for e in capped], ["/proc/high_self", "/proc/above_threshold"])

	def test_ingest_round_idempotent_and_safe_delete(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			round_dir = Path(tmp) / "round_1001"
			prof_dir = round_dir / "profiler"
			prof_dir.mkdir(parents=True)
			(prof_dir / "round_meta.json").write_text(json.dumps({"round_id": 1001}), encoding="utf-8")
			(round_dir / "init_profiler.json").write_text(
				json.dumps([{"name": "/proc/init_heavy", "self": 0.4, "total": 0.5, "real": 0.5, "over": 0.0, "calls": 4}]),
				encoding="utf-8",
			)
			(prof_dir / "profiler-periodic-120-1.json").write_text(
				json.dumps([{"name": "/proc/tick_hot", "self": 0.1, "total": 0.2, "real": 0.2, "over": 0.01, "calls": 50}]),
				encoding="utf-8",
			)
			(prof_dir / "sendmaps-periodic-120-1.json").write_text("[]", encoding="utf-8")
			(prof_dir / "profiler-spike-180-2.json").write_text(
				json.dumps([{"name": "/proc/tick_hot", "self": 0.3, "total": 0.6, "real": 0.6, "over": 0.05, "calls": 60}]),
				encoding="utf-8",
			)

			db = SQLiteTestAdapter()
			init_id = db.insert_snapshot(1001, 3, "init_profiler.json")
			p1_id = db.insert_snapshot(1001, 1, "profiler/profiler-periodic-120-1.json")
			p2_id = db.insert_snapshot(1001, 2, "profiler/profiler-spike-180-2.json")

			cfg = ingest.IngestConfig(delete_after_ingest=False)
			first = ingest.run_once([Path(tmp)], db, cfg)
			self.assertEqual(first["ingested"], 3)
			self.assertEqual(first["errors"], 0)
			self.assertGreaterEqual(db.finish_read_calls, 1)

			# Second pass must be idempotent and never double-count perf_round_procs.
			statements = []
			db.conn.set_trace_callback(statements.append)
			second = ingest.run_once([Path(tmp)], db, cfg)
			db.conn.set_trace_callback(None)
			self.assertEqual(sum(stmt.startswith("SELECT") for stmt in statements), 1)
			self.assertEqual(second["ingested"], 0)
			self.assertEqual(second["already_ingested"], 3)

			# A second worker may have finished the init dump since our lookup.
			stale = db.find_snapshots(1001)
			stale["init_profiler.json"] = (init_id, 0)
			with patch.object(db, "find_snapshots", return_value=stale):
				retry = ingest.run_once([Path(tmp)], db, ingest.IngestConfig(delete_after_ingest=True))
			self.assertEqual(retry["ingested"], 0)
			self.assertTrue((round_dir / "init_profiler.json").exists())

			rows = db.conn.execute(
				"""
				SELECT d.name, rp.phase, rp.self_ms, rp.total_ms, rp.calls
				FROM perf_round_procs rp
				JOIN perf_symbol_dict d ON d.id = rp.symbol_id
				ORDER BY rp.phase, d.name
				"""
			).fetchall()
			self.assertEqual(len(rows), 2)
			self.assertEqual(rows[0][0], "/proc/tick_hot")
			self.assertEqual(rows[0][1], ingest.PHASE_ROUND)
			self.assertAlmostEqual(rows[0][2], 300.0)
			self.assertAlmostEqual(rows[0][3], 600.0)
			self.assertEqual(rows[0][4], 60)

			self.assertEqual(rows[1][0], "/proc/init_heavy")
			self.assertEqual(rows[1][1], ingest.PHASE_INIT)
			self.assertAlmostEqual(rows[1][2], 400.0)

			snap_flags = db.conn.execute(
				"SELECT id, procs_ingested FROM perf_snapshot ORDER BY id"
			).fetchall()
			self.assertEqual(snap_flags, [(init_id, 1), (p1_id, 1), (p2_id, 1)])

			# Deleting pass cleans already-ingested files.
			del_pass = ingest.run_once([Path(tmp)], db, ingest.IngestConfig(delete_after_ingest=True))
			self.assertEqual(del_pass["deleted"], 3)
			self.assertFalse((round_dir / "init_profiler.json").exists())
			self.assertFalse((prof_dir / "profiler-periodic-120-1.json").exists())
			self.assertFalse((prof_dir / "sendmaps-periodic-120-1.json").exists())
			self.assertFalse((prof_dir / "profiler-spike-180-2.json").exists())

	def test_commit_failure_preserves_file_and_skips_pending(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			round_dir = Path(tmp) / "round_1002"
			prof_dir = round_dir / "profiler"
			prof_dir.mkdir(parents=True)
			(prof_dir / "round_meta.json").write_text(json.dumps({"round_id": 1002}), encoding="utf-8")
			pending_file = prof_dir / "profiler-periodic-60-1.json"
			pending_sendmaps = prof_dir / "sendmaps-periodic-60-1.json"
			pending_file.write_text("[]", encoding="utf-8")
			pending_sendmaps.write_text("[]", encoding="utf-8")

			db = SQLiteTestAdapter(fail_on_commit=True)
			# First, no snapshot row exists -> skipped_pending, file stays.
			res_pending = ingest.run_once([Path(tmp)], db, ingest.IngestConfig(delete_after_ingest=True))
			self.assertEqual(res_pending["skipped_pending"], 1)
			self.assertTrue(pending_file.exists())
			self.assertTrue(pending_sendmaps.exists())

			# Now snapshot exists, but commit fails -> rolled back, file MUST remain.
			db.insert_snapshot(1002, 1, "profiler/profiler-periodic-60-1.json")
			res_err = ingest.run_once([Path(tmp)], db, ingest.IngestConfig(delete_after_ingest=True))
			self.assertEqual(res_err["errors"], 1)
			self.assertEqual(res_err["deleted"], 0)
			self.assertTrue(pending_file.exists())
			self.assertTrue(pending_sendmaps.exists())

	def test_legacy_prune_flags_cannot_delete_database_rows(self) -> None:
		with tempfile.TemporaryDirectory() as tmp, patch.object(ingest, "MySQLAdapter") as adapter:
			args = ["--logs-dir", tmp, "--database", "test", "--user", "test", "--prune",
					"--periodic-days", "0", "--spike-days", "0", "--auto-prune-hours", "1"]
			with self.assertLogs("perf_ingestor", level="WARNING"), patch("time.sleep", side_effect=KeyboardInterrupt):
				self.assertEqual(ingest.main([*args, "--watch"]), 0)
			with self.assertLogs("perf_ingestor", level="WARNING"):
				self.assertEqual(ingest.main([*args, "--once"]), 0)
			adapter.return_value.prune_old_snapshots.assert_not_called()

	def test_table_prefix_mismatch_keeps_files(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			prof = Path(tmp) / "profiler"
			prof.mkdir()
			(prof / "round_meta.json").write_text(json.dumps({"round_id": 1, "table_prefix": "SS13_"}))
			dump = prof / "profiler-periodic-60-1.json"
			dump.write_text("[]")
			db = SQLiteTestAdapter()
			cfg = ingest.IngestConfig(delete_after_ingest=True, delete_orphans_after_seconds=1)
			result = ingest.ingest_round_dir(Path(tmp), db, cfg, now_ts=dump.stat().st_mtime + 100)
			self.assertEqual(result["errors"], 1)
			self.assertTrue(dump.exists())

	def test_recover_snapshot_id_checkpoint_in_dump_order(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			prof = Path(tmp) / "profiler"
			prof.mkdir()
			(prof / "round_meta.json").write_text(json.dumps({"round_id": 1}))
			db = SQLiteTestAdapter()
			cfg = ingest.IngestConfig(delete_after_ingest=True)
			dumps = [prof / f"profiler-periodic-{60 * seq}-{seq}.json" for seq in (1, 2, 3)]
			for dump in reversed(dumps):
				db.insert_snapshot(1, 1, f"profiler/{dump.name}")
			dumps[0].write_text(json.dumps([{"name": "/proc/test", "self": 1}]))
			self.assertEqual(ingest.run_once([Path(tmp)], db, cfg)["ingested"], 1)
			state_path = prof / ingest.STATE_FILE_NAME
			state = json.loads(state_path.read_text())
			state.pop("last_seq", None)
			state_path.write_text(json.dumps(state))

			dumps[1].write_text(json.dumps([{"name": "/proc/test", "self": 2}]))
			with patch.object(ingest, "_save_round_profile_state", side_effect=OSError("interrupted")):
				self.assertEqual(ingest.run_once([Path(tmp)], db, cfg)["ingested"], 1)
			dumps[2].write_text(json.dumps([{"name": "/proc/test", "self": 3}]))
			self.assertEqual(ingest.run_once([Path(tmp)], db, cfg)["errors"], 0)
			self.assertEqual(db.conn.execute("SELECT self_ms FROM perf_round_procs").fetchall(), [(3000,)])

	def test_missing_baseline_cannot_recount_a_committed_dump(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			prof = Path(tmp) / "profiler"
			prof.mkdir()
			(prof / "round_meta.json").write_text(json.dumps({"round_id": 1}))
			db = SQLiteTestAdapter()
			cfg = ingest.IngestConfig(delete_after_ingest=True)
			first = prof / "profiler-periodic-60-1.json"
			first.write_text(json.dumps([{"name": "/proc/test", "self": 1}]))
			db.insert_snapshot(1, 1, f"profiler/{first.name}")
			self.assertEqual(ingest.run_once([Path(tmp)], db, cfg)["ingested"], 1)

			(prof / ingest.STATE_FILE_NAME).write_text('{"last_seq": 1}')
			second = prof / "profiler-periodic-120-2.json"
			second.write_text(json.dumps([{"name": "/proc/test", "self": 2}]))
			db.insert_snapshot(1, 1, f"profiler/{second.name}")
			self.assertEqual(ingest.run_once([Path(tmp)], db, cfg)["errors"], 1)
			self.assertTrue(second.exists())
			self.assertEqual(db.conn.execute("SELECT self_ms FROM perf_round_procs").fetchone(), (1000,))

	def test_oversized_file_skipped_and_stale_orphan_deleted(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			round_dir = Path(tmp) / "round_3001"
			prof_dir = round_dir / "profiler"
			prof_dir.mkdir(parents=True)
			(prof_dir / "round_meta.json").write_text(json.dumps({"round_id": 3001}), encoding="utf-8")

			big_file = prof_dir / "profiler-periodic-100-1.json"
			big_file.write_text('[{"name": "/proc/big", "self": 0.1}]', encoding="utf-8")
			orphan_file = prof_dir / "profiler-periodic-200-2.json"
			orphan_file.write_text("[]", encoding="utf-8")

			db = SQLiteTestAdapter()
			db.insert_snapshot(3001, 1, "profiler/profiler-periodic-100-1.json")

			cfg = ingest.IngestConfig(
				max_file_bytes=10,
				orphan_grace_seconds=60,
				delete_orphans_after_seconds=120,
				delete_after_ingest=True,
			)
			# Force old mtime via os.utime on orphan_file
			import os
			old_mtime = datetime.now(timezone.utc).timestamp() - 500
			os.utime(orphan_file, (old_mtime, old_mtime))

			res = ingest.ingest_round_dir(round_dir, db, cfg)
			self.assertEqual(res["errors"], 1)
			self.assertEqual(res["deleted"], 1)
			self.assertTrue(big_file.exists())
			self.assertFalse(orphan_file.exists())

	def test_ingest_companion_sendmaps_and_idempotency(self) -> None:
		parsed = ingest.parse_sendmaps_entries([
			{"name": "SendMaps", "value": 0.015, "calls": 10},
			{"name": "SendMaps", "value": 0.005, "calls": 5},
			{"name": "SendMaps: Zero", "value": 0, "calls": 0},
			{"name": "SendMaps: CallsOnly", "value": 0, "calls": 3},
		])
		self.assertEqual(len(parsed), 2)
		self.assertEqual(parsed[0].name, "SendMaps")
		self.assertAlmostEqual(parsed[0].self_ms, 20.0)
		self.assertEqual(parsed[0].calls, 15)
		self.assertEqual(parsed[1].name, "SendMaps: CallsOnly")

		with tempfile.TemporaryDirectory() as tmp:
			round_dir = Path(tmp) / "round_4001"
			prof_dir = round_dir / "profiler"
			prof_dir.mkdir(parents=True)
			(prof_dir / "round_meta.json").write_text(json.dumps({"round_id": 4001}), encoding="utf-8")

			prof1 = prof_dir / "profiler-periodic-600-1.json"
			sm1 = prof_dir / "sendmaps-periodic-600-1.json"
			prof1.write_text(
				json.dumps([{"name": "/proc/main_tick", "self": 0.05, "total": 0.05, "real": 0.05, "over": 0, "calls": 4}]),
				encoding="utf-8",
			)
			sm1.write_text(
				json.dumps([
					{"name": "SendMaps", "value": 0.042, "calls": 20},
					{"name": "SendMaps: Per client: Map data: Send changed turfs", "value": 0.031, "calls": 20},
				]),
				encoding="utf-8",
			)

			prof2 = prof_dir / "profiler-spike-900-2.json"
			sm2 = prof_dir / "sendmaps-spike-900-2.json"
			prof2.write_text(
				json.dumps([{"name": "/proc/spike_tick", "self": 0.08, "total": 0.08, "real": 0.08, "over": 0, "calls": 2}]),
				encoding="utf-8",
			)
			sm2.write_text("{corrupt json", encoding="utf-8")

			db = SQLiteTestAdapter()
			snap1 = db.insert_snapshot(4001, 1, "profiler/profiler-periodic-600-1.json")
			snap2 = db.insert_snapshot(4001, 2, "profiler/profiler-spike-900-2.json")

			cfg = ingest.IngestConfig(delete_after_ingest=False)
			res1 = ingest.ingest_round_dir(round_dir, db, cfg)
			self.assertEqual(res1["ingested"], 2)
			self.assertEqual(res1["errors"], 0)

			# SendMaps symbols stored under kind=4 and kept separate from phase=1 procs.
			kind4_names = [
				r[0]
				for r in db.conn.execute(
					"SELECT name FROM perf_symbol_dict WHERE kind = 4 ORDER BY name",
				).fetchall()
			]
			self.assertEqual(kind4_names, ["SendMaps", "SendMaps: Per client: Map data: Send changed turfs"])

			snap1_rows = db.conn.execute(
				"""
				SELECT d.kind, d.name, sp.self_ms, sp.calls
				FROM perf_snapshot_procs sp
				INNER JOIN perf_symbol_dict d ON d.id = sp.symbol_id
				WHERE sp.snapshot_id = ?
				ORDER BY d.kind, sp.self_ms DESC
				""",
				(snap1,),
			).fetchall()
			self.assertEqual(len(snap1_rows), 3)
			self.assertEqual(snap1_rows[0], (2, "/proc/main_tick", 50.0, 4))
			self.assertEqual(snap1_rows[1], (4, "SendMaps", 42.0, 20))

			phase1_rows = db.conn.execute(
				"SELECT COUNT(*) FROM perf_round_procs rp INNER JOIN perf_symbol_dict d ON d.id = rp.symbol_id WHERE rp.round_id = 4001 AND rp.phase = 1 AND d.kind = 4",
			).fetchone()[0]
			self.assertEqual(phase1_rows, 0)

			phase3_rows = db.conn.execute(
				"SELECT d.name, rp.self_ms, rp.calls FROM perf_round_procs rp INNER JOIN perf_symbol_dict d ON d.id = rp.symbol_id WHERE rp.round_id = 4001 AND rp.phase = 3 ORDER BY rp.self_ms DESC",
			).fetchall()
			self.assertEqual(
				phase3_rows,
				[
					("SendMaps", 42.0, 20),
					("SendMaps: Per client: Map data: Send changed turfs", 31.0, 20),
				],
			)

			# Corrupt sendmaps on snap2 must not block DM proc ingest.
			snap2_procs = db.conn.execute(
				"SELECT COUNT(*) FROM perf_snapshot_procs WHERE snapshot_id = ?",
				(snap2,),
			).fetchone()[0]
			self.assertEqual(snap2_procs, 1)

			# Re-running ingest must be idempotent for both procs and sendmaps.
			res2 = ingest.ingest_round_dir(round_dir, db, cfg)
			self.assertEqual(res2["already_ingested"], 2)
			phase3_after = db.conn.execute(
				"SELECT self_ms, calls FROM perf_round_procs WHERE round_id = 4001 AND phase = 3",
			).fetchall()
			self.assertEqual(sorted(phase3_after), [(31.0, 20), (42.0, 20)])

	def test_cumulative_profile_deltas_sequence_and_rollback_symbol_cache(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			round_dir = Path(tmp) / "round_5001"
			prof_dir = round_dir / "profiler"
			prof_dir.mkdir(parents=True)
			(prof_dir / "round_meta.json").write_text(json.dumps({"round_id": 5001}), encoding="utf-8")

			# seq=1: /proc/sub_threshold has 15ms (< min_self_ms=20) so not in Top-K of snap1
			f1 = prof_dir / "profiler-periodic-300-1.json"
			f1.write_text(
				json.dumps([
					{"name": "/proc/heavy", "self": 0.10, "total": 0.10, "real": 0.10, "over": 0, "calls": 10},
					{"name": "/proc/sub_threshold", "self": 0.015, "total": 0.015, "real": 0.015, "over": 0, "calls": 5},
				]),
				encoding="utf-8",
			)
			# seq=2 (spike name starts with 's' > 'p', must still sort before seq=3 periodic)
			f2 = prof_dir / "profiler-spike-400-2.json"
			f2.write_text(
				json.dumps([
					{"name": "/proc/heavy", "self": 0.15, "total": 0.15, "real": 0.15, "over": 0, "calls": 15},
					{"name": "/proc/sub_threshold", "self": 0.045, "total": 0.045, "real": 0.045, "over": 0, "calls": 12},
				]),
				encoding="utf-8",
			)
			# seq=3: /proc/heavy grew by another 0.05 (to 0.20), calls=20
			f3 = prof_dir / "profiler-periodic-600-3.json"
			f3.write_text(
				json.dumps([
					{"name": "/proc/heavy", "self": 0.20, "total": 0.20, "real": 0.20, "over": 0, "calls": 20},
					{"name": "/proc/sub_threshold", "self": 0.045, "total": 0.045, "real": 0.045, "over": 0, "calls": 12},
				]),
				encoding="utf-8",
			)

			db = SQLiteTestAdapter(fail_on_commit=True)
			s1 = db.insert_snapshot(5001, 1, "profiler/profiler-periodic-300-1.json")
			s3 = db.insert_snapshot(5001, 1, "profiler/profiler-periodic-600-3.json")

			# First run: commit fails on s1 (symbol cache MUST rollback), and s2 is pending so s3 waits.
			cfg_del = ingest.IngestConfig(top_self=1, top_total=0, top_over=0, min_self_ms=20.0, delete_after_ingest=True)
			res_err = ingest.run_once([Path(tmp)], db, cfg_del)
			self.assertEqual(res_err["errors"], 1)
			self.assertEqual(len(db._symbol_cache), 0)
			self.assertEqual(len(db._staged_symbols), 0)
			self.assertEqual(
				db.conn.execute("SELECT COUNT(*) FROM perf_symbol_dict").fetchone()[0],
				0,
			)

			# Fix commit, keep s2 missing -> s1 ingests, then stops at pending s2 (s3 NOT ingested out of order).
			db.fail_on_commit = False
			res_p1 = ingest.run_once([Path(tmp)], db, cfg_del)
			self.assertEqual(res_p1["ingested"], 1)
			self.assertEqual(res_p1["skipped_pending"], 1)
			self.assertFalse(f1.exists())
			self.assertTrue(f2.exists())
			self.assertTrue(f3.exists())
			self.assertEqual(db.conn.execute("SELECT procs_ingested FROM perf_snapshot WHERE id = ?", (s3,)).fetchone()[0], 0)

			# Now s2 row appears -> both s2 and s3 ingest in sequence order with exact deltas.
			s2 = db.insert_snapshot(5001, 2, "profiler/profiler-spike-400-2.json")
			res_p2 = ingest.run_once([Path(tmp)], db, cfg_del)
			self.assertEqual(res_p2["ingested"], 2)

			# Verify every perf_snapshot_procs row joins cleanly to perf_symbol_dict (rollback didn't break dict)
			s2_rows = dict(
				db.conn.execute(
					"""
					SELECT d.name, sp.self_ms
					FROM perf_snapshot_procs sp
					INNER JOIN perf_symbol_dict d ON d.id = sp.symbol_id
					WHERE sp.snapshot_id = ?
					""",
					(s2,),
				).fetchall()
			)
			self.assertAlmostEqual(s2_rows["/proc/heavy"], 50.0)
			# Sub-threshold proc delta: 45ms - 15ms = 30ms (not 45ms)
			self.assertAlmostEqual(s2_rows["/proc/sub_threshold"], 30.0)

			# Round totals equal final cumulative dump, not inflated by intermediate dumps.
			round_rows = dict(
				db.conn.execute(
					"""
					SELECT d.name, rp.self_ms
					FROM perf_round_procs rp
					INNER JOIN perf_symbol_dict d ON d.id = rp.symbol_id
					WHERE rp.round_id = 5001 AND rp.phase = 1
					""",
				).fetchall()
			)
			self.assertAlmostEqual(round_rows["/proc/heavy"], 200.0)
			self.assertAlmostEqual(round_rows["/proc/sub_threshold"], 30.0)

	def test_db_failure_stops_round_and_state_save_error_preserves_and_recovers(self) -> None:
		from unittest import mock

		# Case 1: commit failure on s1 stops s2 in same pass (1000ms -> 2000ms total must remain 2000ms).
		with tempfile.TemporaryDirectory() as tmp1:
			round_dir = Path(tmp1) / "round_6001"
			prof_dir = round_dir / "profiler"
			prof_dir.mkdir(parents=True)
			(prof_dir / "round_meta.json").write_text(json.dumps({"round_id": 6001}), encoding="utf-8")
			f1 = prof_dir / "profiler-periodic-100-1.json"
			f2 = prof_dir / "profiler-periodic-200-2.json"
			f1.write_text(json.dumps([{"name": "/proc/cum", "self": 1.0, "total": 1.0, "real": 1.0, "over": 0, "calls": 10}]), encoding="utf-8")
			f2.write_text(json.dumps([{"name": "/proc/cum", "self": 2.0, "total": 2.0, "real": 2.0, "over": 0, "calls": 20}]), encoding="utf-8")

			db1 = SQLiteTestAdapter()
			s1 = db1.insert_snapshot(6001, 1, "profiler/profiler-periodic-100-1.json")
			s2 = db1.insert_snapshot(6001, 1, "profiler/profiler-periodic-200-2.json")

			# Fail only the first commit call; s2 MUST NOT proceed in the same pass even though commit #2 would succeed.
			orig_commit = db1.commit
			calls = {"n": 0}

			def fail_first_commit() -> None:
				calls["n"] += 1
				if calls["n"] == 1:
					raise RuntimeError("transient commit failure")
				orig_commit()

			cfg = ingest.IngestConfig(delete_after_ingest=True)
			with mock.patch.object(db1, "commit", side_effect=fail_first_commit):
				res_fail = ingest.run_once([Path(tmp1)], db1, cfg)
			self.assertEqual(res_fail["errors"], 1)
			self.assertEqual(res_fail["ingested"], 0)
			self.assertEqual(calls["n"], 1)
			self.assertEqual(db1.conn.execute("SELECT procs_ingested FROM perf_snapshot WHERE id = ?", (s2,)).fetchone()[0], 0)

			res_ok = ingest.run_once([Path(tmp1)], db1, cfg)
			self.assertEqual(res_ok["ingested"], 2)
			total_ms = db1.conn.execute(
				"SELECT rp.self_ms FROM perf_round_procs rp JOIN perf_symbol_dict d ON d.id = rp.symbol_id WHERE rp.round_id = 6001 AND d.name = '/proc/cum'",
			).fetchone()[0]
			self.assertAlmostEqual(total_ms, 2000.0)
			self.assertEqual(db1.conn.execute("SELECT procs_ingested FROM perf_snapshot WHERE id = ?", (s1,)).fetchone()[0], 1)

		# Case 2: OSError saving state after commit keeps source f1 intact and already_ingested recovers state next pass.
		with tempfile.TemporaryDirectory() as tmp2:
			round_dir = Path(tmp2) / "round_6002"
			prof_dir = round_dir / "profiler"
			prof_dir.mkdir(parents=True)
			(prof_dir / "round_meta.json").write_text(json.dumps({"round_id": 6002}), encoding="utf-8")
			f1 = prof_dir / "profiler-periodic-100-1.json"
			f2 = prof_dir / "profiler-periodic-200-2.json"
			f1.write_text(json.dumps([{"name": "/proc/cum", "self": 1.0, "total": 1.0, "real": 1.0, "over": 0, "calls": 10}]), encoding="utf-8")
			f2.write_text(json.dumps([{"name": "/proc/cum", "self": 2.0, "total": 2.0, "real": 2.0, "over": 0, "calls": 20}]), encoding="utf-8")

			db2 = SQLiteTestAdapter()
			db2.insert_snapshot(6002, 1, "profiler/profiler-periodic-100-1.json")
			db2.insert_snapshot(6002, 1, "profiler/profiler-periodic-200-2.json")

			cfg = ingest.IngestConfig(delete_after_ingest=True)
			with mock.patch.object(ingest, "_save_round_profile_state", side_effect=OSError("disk full")):
				res_err = ingest.run_once([Path(tmp2)], db2, cfg)
			self.assertEqual(res_err["ingested"], 1)
			self.assertEqual(res_err["errors"], 1)
			self.assertEqual(res_err["deleted"], 0)
			# f1 MUST remain intact because state failed to save; f2 MUST wait.
			self.assertTrue(f1.exists())
			self.assertTrue(f2.exists())

			# Next pass: disk recovers -> already_ingested restores baseline from f1, deletes f1, and ingests f2 delta (1000ms).
			res_rec = ingest.run_once([Path(tmp2)], db2, cfg)
			self.assertEqual(res_rec["already_ingested"], 1)
			self.assertEqual(res_rec["ingested"], 1)
			self.assertEqual(res_rec["deleted"], 2)
			self.assertFalse(f1.exists())
			self.assertFalse(f2.exists())
			total_ms2 = db2.conn.execute(
				"SELECT rp.self_ms FROM perf_round_procs rp JOIN perf_symbol_dict d ON d.id = rp.symbol_id WHERE rp.round_id = 6002 AND d.name = '/proc/cum'",
			).fetchone()[0]
			self.assertAlmostEqual(total_ms2, 2000.0)

	def test_rejects_nonfinite_profile_metrics_and_bool_round_id(self) -> None:
		entries = ingest.parse_profile_entries([
			{"name": "/proc/inf", "self": float("inf"), "total": float("-inf"), "real": float("nan"), "over": 0.1, "calls": 3},
		])
		self.assertEqual(len(entries), 1)
		self.assertEqual(entries[0].self_ms, 0.0)
		self.assertEqual(entries[0].total_ms, 0.0)
		self.assertEqual(entries[0].real_ms, 0.0)
		self.assertAlmostEqual(entries[0].over_ms, 100.0)

		with tempfile.TemporaryDirectory() as tmp:
			round_dir = Path(tmp) / "round_bool"
			prof_dir = round_dir / "profiler"
			prof_dir.mkdir(parents=True)
			(prof_dir / "round_meta.json").write_text(json.dumps({"round_id": True}), encoding="utf-8")
			self.assertIsNone(ingest._load_round_meta(round_dir))


if __name__ == "__main__":
	unittest.main()
