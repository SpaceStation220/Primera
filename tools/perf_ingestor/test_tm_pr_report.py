"""Unit tests for tools/perf_ingestor/tm_pr_report.py."""

from __future__ import annotations

import contextlib
from datetime import datetime, timedelta, timezone
import io
import json
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))

import tm_pr_report  # noqa: E402


class SQLiteTMReportAdapter:
	def __init__(self) -> None:
		self.conn = sqlite3.connect(":memory:")
		self.conn.executescript(
			"""
			CREATE TABLE perf_symbol_dict (
				id INTEGER PRIMARY KEY AUTOINCREMENT,
				kind INTEGER NOT NULL,
				name TEXT NOT NULL,
				UNIQUE(kind, name)
			);
			CREATE TABLE perf_round_summary (
				round_id INTEGER PRIMARY KEY,
				started_at TEXT NOT NULL,
				duration_sec INTEGER NOT NULL DEFAULT 3600,
				snapshot_count INTEGER NOT NULL DEFAULT 30,
				master_commit TEXT,
				has_testmerges INTEGER NOT NULL DEFAULT 0,
				testmerge_count INTEGER NOT NULL DEFAULT 0,
				init_total_ms INTEGER NOT NULL DEFAULT 0,
				spike_count INTEGER NOT NULL DEFAULT 0,
				avg_players REAL NOT NULL DEFAULT 0,
				avg_td REAL NOT NULL DEFAULT 0,
				p50_td REAL NOT NULL DEFAULT 0,
				p95_td REAL NOT NULL DEFAULT 0,
				avg_mc_ms REAL NOT NULL DEFAULT 0,
				avg_sendmaps_ms REAL NOT NULL DEFAULT 0,
				avg_air_ms REAL NOT NULL DEFAULT 0,
				avg_unaccounted_ms REAL NOT NULL DEFAULT 0,
				hard_deletes_total INTEGER NOT NULL DEFAULT 0
			);
			CREATE TABLE perf_round_testmerges (
				round_id INTEGER NOT NULL,
				pr_number INTEGER NOT NULL,
				pr_title TEXT,
				PRIMARY KEY (round_id, pr_number)
			);
			CREATE TABLE perf_round_subsystems (
				round_id INTEGER NOT NULL,
				symbol_id INTEGER NOT NULL,
				avg_cost_ms REAL NOT NULL DEFAULT 0,
				PRIMARY KEY (round_id, symbol_id)
			);
			CREATE TABLE perf_round_procs (
				round_id INTEGER NOT NULL,
				phase INTEGER NOT NULL,
				symbol_id INTEGER NOT NULL,
				self_ms REAL NOT NULL DEFAULT 0,
				PRIMARY KEY (round_id, phase, symbol_id)
			);
			CREATE TABLE perf_round_harddels (
				round_id INTEGER NOT NULL,
				symbol_id INTEGER NOT NULL,
				hard_delete_ms REAL NOT NULL DEFAULT 0,
				PRIMARY KEY (round_id, symbol_id)
			);
			"""
		)
		self.conn.commit()

	def add_symbol(self, kind: int, name: str) -> int:
		self.conn.execute(
			"INSERT OR IGNORE INTO perf_symbol_dict (kind, name) VALUES (?, ?)",
			(kind, name),
		)
		row = self.conn.execute(
			"SELECT id FROM perf_symbol_dict WHERE kind = ? AND name = ?",
			(kind, name),
		).fetchone()
		return int(row[0])

	def add_round(
		self,
		round_id: int,
		master_commit: str,
		has_tm: int,
		avg_td: float,
		avg_mc_ms: float,
		init_total_ms: int,
		days_ago: int = 1,
		duration_sec: int = 3600,
		snapshot_count: int = 30,
		avg_players: float = 70.0,
		testmerge_count: int | None = None,
	) -> None:
		ts = (datetime.now(timezone.utc) - timedelta(days=days_ago)).strftime("%Y-%m-%d %H:%M:%S")
		tm_cnt = testmerge_count if testmerge_count is not None else (1 if has_tm else 0)
		self.conn.execute(
			"""
			INSERT INTO perf_round_summary (
				round_id, started_at, duration_sec, snapshot_count, master_commit, has_testmerges,
				testmerge_count, init_total_ms, spike_count, avg_players, avg_td, p50_td, p95_td,
				avg_mc_ms, avg_sendmaps_ms, avg_air_ms, avg_unaccounted_ms, hard_deletes_total
			) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?, ?, 12.0, 4.0, 2.0, 100)
			""",
			(
				round_id, ts, duration_sec, snapshot_count, master_commit, has_tm,
				tm_cnt, init_total_ms, avg_players, avg_td, avg_td * 0.7, avg_td * 1.8, avg_mc_ms,
			),
		)

	def fetch_recent_tm_prs(self, min_rounds: int, lookback_days: int, limit: int) -> list[dict]:
		cutoff = (datetime.now(timezone.utc) - timedelta(days=lookback_days)).strftime("%Y-%m-%d %H:%M:%S")
		rows = self.conn.execute(
			"""
			SELECT tm.pr_number, MAX(tm.pr_title),
				GROUP_CONCAT(DISTINCT tm.round_id),
				GROUP_CONCAT(DISTINCT r.master_commit),
				MAX(tm.round_id) AS last_rid
			FROM perf_round_testmerges tm
			JOIN perf_round_summary r ON r.round_id = tm.round_id
			WHERE r.started_at >= ?
			GROUP BY tm.pr_number
			HAVING COUNT(DISTINCT tm.round_id) >= ?
			ORDER BY last_rid DESC
			LIMIT ?
			""",
			(cutoff, min_rounds, limit),
		).fetchall()
		return [
			{
				"pr_number": int(pr_num),
				"pr_title": str(title or ""),
				"round_ids": [int(x) for x in str(rids or "").split(",") if x],
				"master_commits": [x for x in str(commits or "").split(",") if x],
			}
			for pr_num, title, rids, commits, _ in rows
		]

	def fetch_round_samples(self, round_ids: list[int]) -> list[tm_pr_report.RoundSample]:
		if not round_ids:
			return []
		placeholders = ", ".join(["?"] * len(round_ids))
		rows = self.conn.execute(
			f"""
			SELECT round_id, duration_sec, snapshot_count, testmerge_count, avg_players,
				avg_td, p50_td, p95_td, avg_mc_ms, avg_sendmaps_ms, avg_air_ms,
				avg_unaccounted_ms, init_total_ms, spike_count, hard_deletes_total
			FROM perf_round_summary
			WHERE round_id IN ({placeholders})
			ORDER BY round_id ASC
			""",
			round_ids,
		).fetchall()
		return [
			tm_pr_report.RoundSample(
				round_id=int(r[0]),
				duration_sec=int(r[1] or 0),
				snapshot_count=int(r[2] or 0),
				testmerge_count=int(r[3] or 0),
				avg_players=float(r[4] or 0.0),
				avg_td=float(r[5] or 0.0),
				p50_td=float(r[6] or 0.0),
				p95_td=float(r[7] or 0.0),
				avg_mc_ms=float(r[8] or 0.0),
				avg_sendmaps_ms=float(r[9] or 0.0),
				avg_air_ms=float(r[10] or 0.0),
				avg_unaccounted_ms=float(r[11] or 0.0),
				init_total_ms=float(r[12] or 0.0),
				spike_count=int(r[13] or 0),
				hard_deletes_total=int(r[14] or 0),
			)
			for r in rows
		]

	def fetch_clean_baseline_round_ids(self, master_commits: list[str], lookback_days: int) -> list[int]:
		if not master_commits:
			return []
		cutoff = (datetime.now(timezone.utc) - timedelta(days=lookback_days * 2)).strftime("%Y-%m-%d %H:%M:%S")
		placeholders = ", ".join(["?"] * len(master_commits))
		rows = self.conn.execute(
			f"""
			SELECT round_id FROM perf_round_summary
			WHERE has_testmerges = 0 AND master_commit IN ({placeholders}) AND started_at >= ?
			ORDER BY round_id DESC
			""",
			[*master_commits, cutoff],
		).fetchall()
		return [int(r[0]) for r in rows]

	def fetch_symbol_averages(self, kind: str, round_ids: list[int]) -> dict[str, float]:
		if not round_ids:
			return {}
		placeholders = ", ".join(["?"] * len(round_ids))
		if kind == "procs":
			sql = (
				"SELECT d.name, SUM(rp.self_ms) * 60.0 / MAX(SUM(MAX(r.duration_sec, 60)), 60) "
				"FROM perf_round_procs rp "
				"JOIN perf_round_summary r ON r.round_id = rp.round_id "
				"JOIN perf_symbol_dict d ON d.id = rp.symbol_id "
				f"WHERE rp.phase = 1 AND rp.round_id IN ({placeholders}) GROUP BY d.id, d.name"
			)
		elif kind == "subsystems":
			sql = (
				"SELECT d.name, SUM(rs.avg_cost_ms * MAX(r.snapshot_count, 1)) / MAX(SUM(MAX(r.snapshot_count, 1)), 1) "
				"FROM perf_round_subsystems rs "
				"JOIN perf_round_summary r ON r.round_id = rs.round_id "
				"JOIN perf_symbol_dict d ON d.id = rs.symbol_id "
				f"WHERE rs.round_id IN ({placeholders}) GROUP BY d.id, d.name"
			)
		else:
			sql = (
				"SELECT d.name, SUM(rh.hard_delete_ms) * 60.0 / MAX(SUM(MAX(r.duration_sec, 60)), 60) "
				"FROM perf_round_harddels rh "
				"JOIN perf_round_summary r ON r.round_id = rh.round_id "
				"JOIN perf_symbol_dict d ON d.id = rh.symbol_id "
				f"WHERE rh.round_id IN ({placeholders}) GROUP BY d.id, d.name"
			)
		return {str(r[0]): float(r[1] or 0.0) for r in self.conn.execute(sql, round_ids).fetchall()}


class _FakeHTTPResponse:
	def __init__(self, data: object) -> None:
		self._buf = io.BytesIO(json.dumps(data).encode("utf-8"))

	def read(self) -> bytes:
		return self._buf.read()

	def __enter__(self) -> _FakeHTTPResponse:
		return self

	def __exit__(self, *args: object) -> None:
		return None


class _FakeOpener:
	def __init__(self, initial_comments: list[dict] | None = None, target: str = "PullRequest") -> None:
		self.comments = list(initial_comments or [])
		self.target = target
		self.writes: list[tuple[str, str]] = []

	def open(self, req: object, timeout: int = 20) -> _FakeHTTPResponse:
		method = req.get_method()  # type: ignore[attr-defined]
		url = req.full_url  # type: ignore[attr-defined]
		raw_data = req.data  # type: ignore[attr-defined]
		payload = json.loads(raw_data.decode("utf-8")) if raw_data else None
		if url.endswith("/graphql"):
			variables = payload["variables"]
			start = int(variables["cursor"] or 0)
			target: dict[str, object] = {"__typename": self.target}
			if self.target == "PullRequest":
				target["number"] = variables["number"]
				target["comments"] = {
					"nodes": self.comments[start:start + 100],
					"pageInfo": {"hasNextPage": len(self.comments) > start + 100, "endCursor": str(start + 100)},
				}
			return _FakeHTTPResponse({"data": {"repository": {"issueOrPullRequest": target}}})
		self.writes.append((method, url))
		if method == "POST":
			created = {"fullDatabaseId": "999", "body": payload["body"], "viewerDidAuthor": True}
			self.comments.append(created)
			return _FakeHTTPResponse(created)
		if method == "PATCH":
			for item in self.comments:
				if url.endswith(f"/{item['fullDatabaseId']}"):
					item["body"] = payload["body"]
					return _FakeHTTPResponse(item)
		raise AssertionError(f"Unexpected {method} {url}")


class TMPRReportTests(unittest.TestCase):
	def make_db(self) -> SQLiteTMReportAdapter:
		db = SQLiteTMReportAdapter()
		self.addCleanup(db.conn.close)
		return db

	def test_report_rejects_malformed_table_prefix_before_connecting(self) -> None:
		with patch.object(tm_pr_report.ingest.MySQLAdapter, "_connect") as connect:
			with self.assertRaisesRegex(ValueError, "Invalid table prefix"):
				tm_pr_report.MySQLTMReportAdapter("localhost", 3306, "reader", "", "test", "SS13_\n")
			connect.assert_not_called()

	def test_build_reports_respects_min_rounds_and_computes_ab_deltas(self) -> None:
		db = self.make_db()
		ss_id = db.add_symbol(1, "Atmospherics")
		proc_id = db.add_symbol(2, "/datum/gas_mixture/proc/react")
		hd_id = db.add_symbol(3, "/obj/effect/smoke")

		# Clean baseline on commit aaa111 (3 rounds, 60m each)
		db.add_round(101, "aaa1111", 0, avg_td=5.0, avg_mc_ms=20.0, init_total_ms=10000, duration_sec=3600)
		db.add_round(102, "aaa1111", 0, avg_td=5.2, avg_mc_ms=20.4, init_total_ms=10100, duration_sec=3600)
		db.add_round(103, "aaa1111", 0, avg_td=4.8, avg_mc_ms=19.6, init_total_ms=9900, duration_sec=3600)
		for rid in (101, 102, 103):
			db.conn.execute("INSERT INTO perf_round_subsystems VALUES (?, ?, 4.0)", (rid, ss_id))
			db.conn.execute("INSERT INTO perf_round_procs VALUES (?, 1, ?, 600.0)", (rid, proc_id))
			db.conn.execute("INSERT INTO perf_round_harddels VALUES (?, ?, 300.0)", (rid, hd_id))

		# PR #501 with 3 rounds (meets min_rounds=3) on aaa111 -> clear regression
		for rid, td_v, mc_v in ((201, 12.0, 32.0), (202, 12.5, 33.0), (203, 11.5, 31.0)):
			db.add_round(rid, "aaa1111", 1, avg_td=td_v, avg_mc_ms=mc_v, init_total_ms=11000, duration_sec=3600)
			db.conn.execute("INSERT INTO perf_round_testmerges VALUES (?, 501, 'Heavy atmos rework')", (rid,))
			db.conn.execute("INSERT INTO perf_round_subsystems VALUES (?, ?, 11.5)", (rid, ss_id))
			db.conn.execute("INSERT INTO perf_round_procs VALUES (?, 1, ?, 2700.0)", (rid, proc_id))
			db.conn.execute("INSERT INTO perf_round_harddels VALUES (?, ?, 1320.0)", (rid, hd_id))

		# PR #502 with only 2 rounds -> skipped when min_rounds=3
		for rid in (301, 302):
			db.add_round(rid, "bbb2222", 1, avg_td=4.0, avg_mc_ms=18.0, init_total_ms=9500)
			db.conn.execute("INSERT INTO perf_round_testmerges VALUES (?, 502, 'Small tweak')", (rid,))
		db.conn.commit()

		reports = tm_pr_report.build_pr_reports(db, min_rounds=3, lookback_days=14, limit=10)
		self.assertEqual([r.pr_number for r in reports], [501])
		rep = reports[0]
		self.assertEqual(rep.pr_metrics.rounds, 3)
		self.assertIsNotNone(rep.base_metrics)
		assert rep.base_metrics is not None
		self.assertEqual(rep.base_metrics.rounds, 3)
		# Procs & harddels are duration-normalized to ms/min (2700/60 - 600/60 = 35.0; 1320/60 - 300/60 = 17.0).
		self.assertAlmostEqual(rep.top_procs[0].delta_ms, 35.0)
		self.assertAlmostEqual(rep.top_subsystems[0].delta_ms, 7.5)
		self.assertAlmostEqual(rep.top_harddels[0].delta_ms, 17.0)
		assert rep.td_stats is not None
		self.assertAlmostEqual(rep.td_stats.cliffs_delta, 1.0)
		self.assertAlmostEqual(rep.td_stats.p_value, 0.1)

		comment = tm_pr_report.render_pr_comment(rep)
		self.assertTrue(comment.startswith("<!-- perf-analytics-tm-report:PR#501 -->"))
		self.assertIn("⚠️ Обнаружена статистически подтверждённая деградация", comment)
		self.assertIn("/datum/gas_mixture/proc/react", comment)

	def test_duration_normalization_cuped_and_confounder_warnings(self) -> None:
		# Exact Mann-Whitney U, Hodges-Lehmann, and Cliff's delta sanity checks.
		self.assertAlmostEqual(tm_pr_report.hodges_lehmann_shift([1.0, 2.0, 3.0], [4.0, 5.0, 6.0]), 3.0)
		self.assertAlmostEqual(tm_pr_report.cliffs_delta([1.0, 2.0, 3.0], [4.0, 5.0, 6.0]), 1.0)
		self.assertAlmostEqual(tm_pr_report.mann_whitney_u_pvalue([1.0, 2.0, 3.0], [4.0, 5.0, 6.0]), 0.1)

		# CUPED removes pure player-count confounding when PR runs at higher pop than baseline.
		base_p = [20.0, 30.0, 40.0, 50.0, 60.0, 70.0]
		base_y = [p * 0.5 for p in base_p]
		pr_p = [70.0, 80.0, 90.0]
		pr_y = [p * 0.5 for p in pr_p]
		adj_b, adj_p, applied = tm_pr_report.cuped_adjust_pair(base_y, base_p, pr_y, pr_p)
		self.assertTrue(applied)
		self.assertAlmostEqual(tm_pr_report.hodges_lehmann_shift(adj_b, adj_p), 0.0, places=5)

		# Unequal round duration (90m PR vs 30m base at identical ms/min rate) must yield ~0 proc delta.
		db = self.make_db()
		proc_id = db.add_symbol(2, "/proc/steady")
		for rid in (501, 502):
			db.add_round(rid, "ddd4444", 0, avg_td=4.0, avg_mc_ms=10.0, init_total_ms=10000, duration_sec=1800, avg_players=30.0)
			db.conn.execute("INSERT INTO perf_round_procs VALUES (?, 1, ?, 300.0)", (rid, proc_id))
		for rid in (601, 602, 603):
			db.add_round(rid, "ddd4444", 1, avg_td=12.0, avg_mc_ms=25.0, init_total_ms=10000, duration_sec=5400, avg_players=80.0, testmerge_count=3)
			db.conn.execute("INSERT INTO perf_round_testmerges VALUES (?, 701, 'Confounded PR')", (rid,))
			db.conn.execute("INSERT INTO perf_round_procs VALUES (?, 1, ?, 900.0)", (rid, proc_id))
		db.conn.commit()

		reports = tm_pr_report.build_pr_reports(db, min_rounds=3)
		self.assertEqual(len(reports), 1)
		self.assertEqual(reports[0].top_procs, [])
		comment = tm_pr_report.render_pr_comment(reports[0])
		self.assertIn("Предварительный сигнал деградации", comment)
		self.assertIn("разный средний онлайн", comment)
		self.assertIn("совместный тестмерж", comment)

	def test_render_without_clean_baseline_handles_gracefully(self) -> None:
		db = self.make_db()
		for rid in (401, 402, 403):
			db.add_round(rid, "ccc3333", 1, avg_td=6.0, avg_mc_ms=21.0, init_total_ms=10200)
			db.conn.execute("INSERT INTO perf_round_testmerges VALUES (?, 601, 'No baseline PR')", (rid,))
		db.conn.commit()

		reports = tm_pr_report.build_pr_reports(db, min_rounds=3)
		self.assertEqual(len(reports), 1)
		self.assertIsNone(reports[0].base_metrics)
		comment = tm_pr_report.render_pr_comment(reports[0])
		self.assertIn("Недостаточно чистых раундов", comment)

	def test_publish_github_comment_creates_skips_and_updates(self) -> None:
		opener = _FakeOpener()
		marker = tm_pr_report.make_marker(777)
		body_v1 = f"{marker}\nReport v1\n"
		body_v2 = f"{marker}\nReport v2\n"

		status1 = tm_pr_report.publish_github_comment(
			"org/repo", 777, body_v1, "tok", opener=opener,
		)
		self.assertEqual(status1, "created")

		status2 = tm_pr_report.publish_github_comment(
			"org/repo", 777, body_v1, "tok", opener=opener,
		)
		self.assertEqual(status2, "unchanged")

		status3 = tm_pr_report.publish_github_comment(
			"org/repo", 777, body_v2, "tok", opener=opener,
		)
		self.assertEqual(status3, "updated")
		self.assertEqual(opener.writes, [
			("POST", "https://api.github.com/repos/org/repo/issues/777/comments"),
			("PATCH", "https://api.github.com/repos/org/repo/issues/comments/999"),
		])
		self.assertEqual(opener.comments[0]["body"], body_v2)

	def test_update_only_own_exact_marker_across_pages(self) -> None:
		marker = tm_pr_report.make_marker(777)
		opener = _FakeOpener([
			{"fullDatabaseId": "1", "body": f"{marker}\nForeign", "viewerDidAuthor": False},
			{"fullDatabaseId": "2", "body": f"{marker} extra\nUser text", "viewerDidAuthor": True},
			*({"fullDatabaseId": str(i), "body": "Other", "viewerDidAuthor": False} for i in range(3, 101)),
			{"fullDatabaseId": "5000000000", "body": f"{marker}\r\nOld", "viewerDidAuthor": True},
		])
		tm_pr_report.publish_github_comment("org/repo", 777, f"{marker}\nNew", "tok", opener=opener)
		self.assertEqual(opener.writes, [
			("PATCH", "https://api.github.com/repos/org/repo/issues/comments/5000000000"),
		])

	def test_do_not_publish_to_issue_or_under_wrong_marker(self) -> None:
		opener = _FakeOpener(target="Issue")
		body = f"{tm_pr_report.make_marker(777)}\nReport"
		tm_pr_report.publish_github_comment("org/repo", 777, body, "tok", opener=opener)
		self.assertEqual(opener.writes, [])
		opener.target = "PullRequest"
		with self.assertRaises(ValueError):
			tm_pr_report.publish_github_comment("org/repo", 778, body, "tok", opener=opener)
		self.assertEqual(opener.writes, [])

	def test_malformed_graphql_response_raises_runtime_error_and_atomic_json(self) -> None:
		from unittest import mock

		with tempfile.TemporaryDirectory() as tmp:
			out_file = Path(tmp) / "nested" / "reports.json"
			tm_pr_report.write_json_atomic(out_file, [{"pr_number": 42, "ok": True}])
			self.assertEqual(json.loads(out_file.read_text(encoding="utf-8")), [{"pr_number": 42, "ok": True}])
			self.assertEqual([p.name for p in out_file.parent.iterdir()], ["reports.json"])

		body = f"{tm_pr_report.make_marker(777)}\nReport"
		with mock.patch.object(tm_pr_report, "_github_request", return_value={"data": {"repository": None}}):
			with self.assertRaises(RuntimeError):
				tm_pr_report.publish_github_comment("org/repo", 777, body, "tok")

	def test_output_json_rejects_directory_before_connecting(self) -> None:
		with tempfile.TemporaryDirectory() as tmp:
			target_dir = Path(tmp) / "target_dir"
			target_dir.mkdir()
			bad_paths = [str(target_dir), f"{tmp}/subdir/", ""]
			with patch.object(tm_pr_report.ingest.MySQLAdapter, "_connect") as connect:
				for bad in bad_paths:
					with contextlib.redirect_stderr(io.StringIO()):
						with self.assertRaises(SystemExit) as ctx:
							tm_pr_report.main(["--user", "reader", "--database", "test", "--output-json", bad])
					self.assertNotEqual(ctx.exception.code, 0)
				connect.assert_not_called()
			with self.assertRaises(IsADirectoryError):
				tm_pr_report.write_json_atomic(target_dir, [])
			self.assertEqual([p.name for p in Path(tmp).iterdir()], ["target_dir"])


if __name__ == "__main__":
	unittest.main()
