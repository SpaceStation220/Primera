#!/usr/bin/env python3
"""Generate and optionally publish Testmerge PR performance comparison comments."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import logging
import os
from pathlib import Path
import sys
import tempfile
from typing import Any, Protocol
import urllib.request

sys.path.insert(0, str(Path(__file__).resolve().parent))

import ingest  # noqa: E402

LOGGER = logging.getLogger("perf_tm_report")

COMMENT_MARKER_PREFIX = "<!-- perf-analytics-tm-report:PR#"

# viewerDidAuthor also works with installation tokens that cannot call GET /user.
REPORT_COMMENTS_QUERY = """
query($owner: String!, $name: String!, $number: Int!, $cursor: String) {
	repository(owner: $owner, name: $name) {
		issueOrPullRequest(number: $number) {
			__typename
			... on PullRequest {
				number
				comments(first: 100, after: $cursor) {
					nodes { fullDatabaseId body viewerDidAuthor }
					pageInfo { hasNextPage endCursor }
				}
			}
		}
	}
}
"""


def make_marker(pr_number: int) -> str:
	return f"{COMMENT_MARKER_PREFIX}{pr_number} -->"


@dataclass(frozen=True)
class SymbolDelta:
	name: str
	base_ms: float
	pr_ms: float
	delta_ms: float
	delta_pct: float | None


@dataclass(frozen=True)
class RoundMetrics:
	rounds: int
	avg_players: float
	avg_tidi: float
	avg_mc_ms: float
	avg_sendmaps_ms: float
	avg_air_ms: float
	avg_unaccounted_ms: float
	avg_init_ms: float
	avg_spikes: float
	avg_harddels: float


@dataclass(frozen=True)
class PRPerfReport:
	pr_number: int
	pr_title: str
	master_commits: list[str]
	pr_metrics: RoundMetrics
	base_metrics: RoundMetrics | None
	top_procs: list[SymbolDelta]
	top_subsystems: list[SymbolDelta]
	top_harddels: list[SymbolDelta]


class TMReportAdapter(Protocol):
	def fetch_recent_tm_prs(
		self,
		min_rounds: int,
		lookback_days: int,
		limit: int,
	) -> list[dict[str, Any]]: ...

	def fetch_round_metrics(self, round_ids: list[int]) -> RoundMetrics | None: ...

	def fetch_clean_baseline_round_ids(
		self,
		master_commits: list[str],
		lookback_days: int,
	) -> list[int]: ...

	def fetch_symbol_averages(
		self,
		kind: str,
		round_ids: list[int],
	) -> dict[str, float]: ...


class MySQLTMReportAdapter:
	def __init__(
		self,
		host: str,
		port: int,
		user: str,
		password: str,
		database: str,
		table_prefix: str = "",
	) -> None:
		if not ingest.TABLE_PREFIX_RE.fullmatch(table_prefix):
			raise ValueError(f"Invalid table prefix: {table_prefix!r}")
		self.prefix = table_prefix
		self._conn = ingest.MySQLAdapter._connect(host, port, user, password, database)

	def _table(self, name: str) -> str:
		return f"`{self.prefix}{name}`"

	def close(self) -> None:
		self._conn.close()

	def fetch_recent_tm_prs(
		self,
		min_rounds: int,
		lookback_days: int,
		limit: int,
	) -> list[dict[str, Any]]:
		sql = (
			"SELECT tm.pr_number, MAX(tm.pr_title), MAX(tm.round_id) AS last_round_id "
			f"FROM {self._table('perf_round_testmerges')} tm "
			f"INNER JOIN {self._table('perf_round_summary')} r ON r.round_id = tm.round_id "
			"WHERE r.started_at >= (NOW() - INTERVAL %s DAY) "
			"GROUP BY tm.pr_number "
			"HAVING COUNT(DISTINCT tm.round_id) >= %s "
			"ORDER BY last_round_id DESC "
			"LIMIT %s"
		)
		cur = self._conn.cursor()
		try:
			cur.execute(sql, (lookback_days, min_rounds, limit))
			ordered_prs: dict[int, dict[str, Any]] = {}
			seen_rounds: dict[int, set[int]] = {}
			seen_commits: dict[int, set[str]] = {}
			for pr_num, title, _last_rid in cur.fetchall():
				pr_int = int(pr_num)
				ordered_prs[pr_int] = {
					"pr_number": pr_int,
					"pr_title": str(title or ""),
					"round_ids": [],
					"master_commits": [],
				}
				seen_rounds[pr_int] = set()
				seen_commits[pr_int] = set()
			if not ordered_prs:
				return []
			placeholders = ", ".join(["%s"] * len(ordered_prs))
			detail_sql = (
				"SELECT DISTINCT tm.pr_number, tm.round_id, r.master_commit "
				f"FROM {self._table('perf_round_testmerges')} tm "
				f"INNER JOIN {self._table('perf_round_summary')} r ON r.round_id = tm.round_id "
				f"WHERE tm.pr_number IN ({placeholders}) "
				"AND r.started_at >= (NOW() - INTERVAL %s DAY) "
				"ORDER BY tm.round_id ASC"
			)
			cur.execute(detail_sql, [*ordered_prs.keys(), lookback_days])
			for pr_num, round_id, commit in cur.fetchall():
				pr_int = int(pr_num)
				entry = ordered_prs.get(pr_int)
				if entry is None:
					continue
				rid = int(round_id)
				if rid not in seen_rounds[pr_int]:
					seen_rounds[pr_int].add(rid)
					entry["round_ids"].append(rid)
				commit_str = str(commit or "").strip()
				if commit_str and commit_str not in seen_commits[pr_int]:
					seen_commits[pr_int].add(commit_str)
					entry["master_commits"].append(commit_str)
			return list(ordered_prs.values())
		finally:
			cur.close()

	def fetch_round_metrics(self, round_ids: list[int]) -> RoundMetrics | None:
		if not round_ids:
			return None
		placeholders = ", ".join(["%s"] * len(round_ids))
		sql = (
			"SELECT COUNT(*), AVG(avg_players), AVG(avg_tidi), AVG(avg_mc_ms), "
			"AVG(avg_sendmaps_ms), AVG(avg_air_ms), AVG(avg_unaccounted_ms), "
			"AVG(init_total_ms), AVG(spike_count), AVG(hard_deletes_total) "
			f"FROM {self._table('perf_round_summary')} "
			f"WHERE round_id IN ({placeholders})"
		)
		cur = self._conn.cursor()
		try:
			cur.execute(sql, round_ids)
			row = cur.fetchone()
			if not row or not row[0]:
				return None
			return RoundMetrics(
				rounds=int(row[0]),
				avg_players=float(row[1] or 0.0),
				avg_tidi=float(row[2] or 0.0),
				avg_mc_ms=float(row[3] or 0.0),
				avg_sendmaps_ms=float(row[4] or 0.0),
				avg_air_ms=float(row[5] or 0.0),
				avg_unaccounted_ms=float(row[6] or 0.0),
				avg_init_ms=float(row[7] or 0.0),
				avg_spikes=float(row[8] or 0.0),
				avg_harddels=float(row[9] or 0.0),
			)
		finally:
			cur.close()

	def fetch_clean_baseline_round_ids(
		self,
		master_commits: list[str],
		lookback_days: int,
	) -> list[int]:
		clean_commits = [c for c in dict.fromkeys(master_commits) if c]
		if not clean_commits:
			return []
		placeholders = ", ".join(["%s"] * len(clean_commits))
		sql = (
			f"SELECT round_id FROM {self._table('perf_round_summary')} "
			f"WHERE has_testmerges = 0 AND master_commit IN ({placeholders}) "
			"AND started_at >= (NOW() - INTERVAL %s DAY) "
			"ORDER BY round_id DESC"
		)
		cur = self._conn.cursor()
		try:
			cur.execute(sql, [*clean_commits, lookback_days * 2])
			return [int(row[0]) for row in cur.fetchall()]
		finally:
			cur.close()

	def fetch_symbol_averages(
		self,
		kind: str,
		round_ids: list[int],
	) -> dict[str, float]:
		if not round_ids:
			return {}
		placeholders = ", ".join(["%s"] * len(round_ids))
		if kind == "procs":
			sql = (
				"SELECT d.name, AVG(rp.self_ms) "
				f"FROM {self._table('perf_round_procs')} rp "
				f"INNER JOIN {self._table('perf_symbol_dict')} d ON d.id = rp.symbol_id "
				f"WHERE rp.phase = 1 AND rp.round_id IN ({placeholders}) "
				"GROUP BY d.id, d.name"
			)
		elif kind == "subsystems":
			sql = (
				"SELECT d.name, AVG(rs.avg_cost_ms) "
				f"FROM {self._table('perf_round_subsystems')} rs "
				f"INNER JOIN {self._table('perf_symbol_dict')} d ON d.id = rs.symbol_id "
				f"WHERE rs.round_id IN ({placeholders}) "
				"GROUP BY d.id, d.name"
			)
		elif kind == "harddels":
			sql = (
				"SELECT d.name, AVG(rh.hard_delete_ms) "
				f"FROM {self._table('perf_round_harddels')} rh "
				f"INNER JOIN {self._table('perf_symbol_dict')} d ON d.id = rh.symbol_id "
				f"WHERE rh.round_id IN ({placeholders}) "
				"GROUP BY d.id, d.name"
			)
		else:
			raise ValueError(f"Unsupported symbol kind: {kind!r}")
		cur = self._conn.cursor()
		try:
			cur.execute(sql, round_ids)
			return {str(row[0]): float(row[1] or 0.0) for row in cur.fetchall()}
		finally:
			cur.close()


def _calc_pct(base_val: float, pr_val: float) -> float | None:
	if base_val <= 0:
		return None
	return ((pr_val - base_val) / base_val) * 100.0


def _compute_symbol_deltas(
	base_map: dict[str, float],
	pr_map: dict[str, float],
	limit: int = 5,
) -> list[SymbolDelta]:
	names = set(base_map.keys()) | set(pr_map.keys())
	deltas: list[SymbolDelta] = []
	for name in names:
		base_ms = base_map.get(name, 0.0)
		pr_ms = pr_map.get(name, 0.0)
		diff = pr_ms - base_ms
		if abs(diff) < 0.01:
			continue
		deltas.append(
			SymbolDelta(
				name=name,
				base_ms=round(base_ms, 2),
				pr_ms=round(pr_ms, 2),
				delta_ms=round(diff, 2),
				delta_pct=(round(pct, 1) if (pct := _calc_pct(base_ms, pr_ms)) is not None else None),
			)
		)
	deltas.sort(key=lambda item: (-abs(item.delta_ms), item.name))
	return deltas[:limit]


def build_pr_reports(
	db: TMReportAdapter,
	min_rounds: int = 3,
	lookback_days: int = 14,
	limit: int = 30,
) -> list[PRPerfReport]:
	prs = db.fetch_recent_tm_prs(min_rounds=min_rounds, lookback_days=lookback_days, limit=limit)
	reports: list[PRPerfReport] = []
	for entry in prs:
		pr_round_ids: list[int] = entry["round_ids"]
		pr_metrics = db.fetch_round_metrics(pr_round_ids)
		if pr_metrics is None:
			continue
		commits: list[str] = entry["master_commits"]
		base_round_ids = db.fetch_clean_baseline_round_ids(commits, lookback_days)
		base_metrics = db.fetch_round_metrics(base_round_ids) if base_round_ids else None

		if base_round_ids:
			top_procs = _compute_symbol_deltas(
				db.fetch_symbol_averages("procs", base_round_ids),
				db.fetch_symbol_averages("procs", pr_round_ids),
			)
			top_subsystems = _compute_symbol_deltas(
				db.fetch_symbol_averages("subsystems", base_round_ids),
				db.fetch_symbol_averages("subsystems", pr_round_ids),
			)
			top_harddels = _compute_symbol_deltas(
				db.fetch_symbol_averages("harddels", base_round_ids),
				db.fetch_symbol_averages("harddels", pr_round_ids),
			)
		else:
			top_procs = _compute_symbol_deltas({}, db.fetch_symbol_averages("procs", pr_round_ids))
			top_subsystems = _compute_symbol_deltas({}, db.fetch_symbol_averages("subsystems", pr_round_ids))
			top_harddels = _compute_symbol_deltas({}, db.fetch_symbol_averages("harddels", pr_round_ids))

		reports.append(
			PRPerfReport(
				pr_number=entry["pr_number"],
				pr_title=entry["pr_title"],
				master_commits=commits,
				pr_metrics=pr_metrics,
				base_metrics=base_metrics,
				top_procs=top_procs,
				top_subsystems=top_subsystems,
				top_harddels=top_harddels,
			)
		)
	return reports


def _fmt_delta(base_val: float | None, pr_val: float, unit: str = "") -> str:
	if base_val is None:
		return "n/a"
	diff = pr_val - base_val
	sign = "+" if diff > 0 else ""
	pct = _calc_pct(base_val, pr_val)
	pct_str = f" ({sign}{pct:.1f}%)" if pct is not None else ""
	return f"{sign}{diff:.2f}{unit}{pct_str}"


def _render_symbol_section(title: str, rows: list[SymbolDelta]) -> list[str]:
	if not rows:
		return []
	lines = [
		"<details>",
		f"<summary>{title} (Top-{len(rows)})</summary>",
		"",
		"| Символ | Base ms | PR ms | Дельта |",
		"| --- | ---: | ---: | ---: |",
	]
	for item in rows:
		sign = "+" if item.delta_ms > 0 else ""
		pct_text = f" ({sign}{item.delta_pct:.1f}%)" if item.delta_pct is not None else ""
		lines.append(
			f"| `{item.name}` | {item.base_ms:.2f} | {item.pr_ms:.2f} | {sign}{item.delta_ms:.2f}{pct_text} |"
		)
	lines.extend(["", "</details>", ""])
	return lines


def render_pr_comment(report: PRPerfReport) -> str:
	pr = report.pr_metrics
	base = report.base_metrics
	marker = make_marker(report.pr_number)

	if base is None:
		status = "ℹ️ Недостаточно чистых раундов без testmerges на тех же коммитах `master` для A/B-сравнения."
	else:
		tidi_pct = _calc_pct(base.avg_tidi, pr.avg_tidi) or 0.0
		mc_pct = _calc_pct(base.avg_mc_ms, pr.avg_mc_ms) or 0.0
		init_pct = _calc_pct(base.avg_init_ms, pr.avg_init_ms) or 0.0
		has_regression = (
			(tidi_pct > 20.0 and (pr.avg_tidi - base.avg_tidi) > 1.0)
			or (mc_pct > 20.0 and (pr.avg_mc_ms - base.avg_mc_ms) > 1.0)
			or (init_pct > 25.0 and (pr.avg_init_ms - base.avg_init_ms) > 500.0)
		)
		has_improvement = (
			(tidi_pct < -15.0 and (base.avg_tidi - pr.avg_tidi) > 1.0)
			or (mc_pct < -15.0 and (base.avg_mc_ms - pr.avg_mc_ms) > 1.0)
		)
		if has_regression:
			status = "⚠️ Обнаружена потенциальная деградация производительности относительно чистого `master`."
		elif has_improvement:
			status = "✅ Производительность улучшилась относительно чистого `master`."
		else:
			status = "📊 Производительность в пределах нормы относительно чистого `master`."

	commits_short = ", ".join(f"`{c[:7]}`" for c in report.master_commits[:5]) or "`n/a`"
	base_rounds = base.rounds if base else 0
	lines = [
		marker,
		f"### 📊 Performance Analytics — Testmerge PR #{report.pr_number}",
		"",
		status,
		"",
		f"- **Раундов с PR:** {pr.rounds} | **Чистых базовых раундов:** {base_rounds} | **Master:** {commits_short}",
		"",
		"| Метрика | Чистый `master` | С PR | Дельта |",
		"| --- | ---: | ---: | ---: |",
		f"| Средний онлайн | {f'{base.avg_players:.1f}' if base else 'n/a'} | {pr.avg_players:.1f} | {_fmt_delta(base.avg_players if base else None, pr.avg_players)} |",
		f"| TD % | {f'{base.avg_tidi:.2f}%' if base else 'n/a'} | {pr.avg_tidi:.2f}% | {_fmt_delta(base.avg_tidi if base else None, pr.avg_tidi, '%')} |",
		f"| MC ms | {f'{base.avg_mc_ms:.2f}' if base else 'n/a'} | {pr.avg_mc_ms:.2f} | {_fmt_delta(base.avg_mc_ms if base else None, pr.avg_mc_ms, ' ms')} |",
		f"| SendMaps ms | {f'{base.avg_sendmaps_ms:.2f}' if base else 'n/a'} | {pr.avg_sendmaps_ms:.2f} | {_fmt_delta(base.avg_sendmaps_ms if base else None, pr.avg_sendmaps_ms, ' ms')} |",
		f"| Air ms | {f'{base.avg_air_ms:.2f}' if base else 'n/a'} | {pr.avg_air_ms:.2f} | {_fmt_delta(base.avg_air_ms if base else None, pr.avg_air_ms, ' ms')} |",
		f"| Unaccounted ms | {f'{base.avg_unaccounted_ms:.2f}' if base else 'n/a'} | {pr.avg_unaccounted_ms:.2f} | {_fmt_delta(base.avg_unaccounted_ms if base else None, pr.avg_unaccounted_ms, ' ms')} |",
		f"| Init ms | {f'{base.avg_init_ms:.0f}' if base else 'n/a'} | {pr.avg_init_ms:.0f} | {_fmt_delta(base.avg_init_ms if base else None, pr.avg_init_ms, ' ms')} |",
		f"| Спайки / раунд | {f'{base.avg_spikes:.2f}' if base else 'n/a'} | {pr.avg_spikes:.2f} | {_fmt_delta(base.avg_spikes if base else None, pr.avg_spikes)} |",
		f"| Hard-Deletes / раунд | {f'{base.avg_harddels:.1f}' if base else 'n/a'} | {pr.avg_harddels:.1f} | {_fmt_delta(base.avg_harddels if base else None, pr.avg_harddels)} |",
		"",
	]
	lines.extend(_render_symbol_section("Подсистемы (отклонения ms)", report.top_subsystems))
	lines.extend(_render_symbol_section("Проки (отклонения self ms)", report.top_procs))
	lines.extend(_render_symbol_section("Hard-Deletes (отклонения ms)", report.top_harddels))
	return "\n".join(lines).rstrip() + "\n"


def _github_request(
	method: str,
	url: str,
	token: str,
	payload: dict[str, Any] | None = None,
	opener: Any = None,
) -> Any:
	data = json.dumps(payload).encode("utf-8") if payload is not None else None
	req = urllib.request.Request(
		url,
		data=data,
		method=method,
		headers={
			"Accept": "application/vnd.github+json",
			"Authorization": f"Bearer {token}",
			"Content-Type": "application/json",
			"User-Agent": "bandastation-perf-analytics",
		},
	)
	open_fn = opener.open if opener is not None else urllib.request.urlopen
	with open_fn(req, timeout=20) as resp:
		raw = resp.read().decode("utf-8")
		return json.loads(raw) if raw else None


def publish_github_comment(
	repo: str,
	pr_number: int,
	body: str,
	token: str,
	api_base: str = "https://api.github.com",
	opener: Any = None,
) -> str:
	marker = make_marker(pr_number)
	if type(pr_number) is not int or pr_number <= 0 or body.partition("\n")[0].removesuffix("\r") != marker:
		raise ValueError("Invalid report number or marker")
	owner, name = repo.split("/")
	base = api_base.rstrip("/")
	cursor = None
	while True:
		response = _github_request(
			"POST", f"{base}/graphql", token, opener=opener,
			payload={
				"query": REPORT_COMMENTS_QUERY,
				"variables": {"owner": owner, "name": name, "number": pr_number, "cursor": cursor},
			},
		)
		if not isinstance(response, dict) or response.get("errors"):
			raise RuntimeError("Could not verify GitHub PR and comment ownership")
		data = response.get("data")
		repo_data = data.get("repository") if isinstance(data, dict) else None
		if not isinstance(repo_data, dict):
			raise RuntimeError("Malformed GitHub GraphQL repository response")
		target = repo_data.get("issueOrPullRequest")
		if not isinstance(target, dict) or target.get("__typename") != "PullRequest" or target.get("number") != pr_number:
			return "skipped (not a pull request)"
		comments = target.get("comments")
		if not isinstance(comments, dict) or not isinstance(comments.get("nodes"), list):
			raise RuntimeError("Malformed GitHub GraphQL comments response")
		for comment in comments["nodes"]:
			if not comment or comment["viewerDidAuthor"] is not True:
				continue
			old_body = comment["body"]
			if old_body.partition("\n")[0].removesuffix("\r") != marker:
				continue
			if old_body.strip() == body.strip():
				return "unchanged"
			comment_id = int(comment["fullDatabaseId"])
			patch_url = f"{base}/repos/{repo}/issues/comments/{comment_id}"
			_github_request("PATCH", patch_url, token, payload={"body": body}, opener=opener)
			return "updated"
		page_info = comments.get("pageInfo")
		if not isinstance(page_info, dict) or not page_info.get("hasNextPage"):
			break
		cursor = page_info.get("endCursor")

	post_url = f"{base}/repos/{repo}/issues/{pr_number}/comments"
	_github_request("POST", post_url, token, payload={"body": body}, opener=opener)
	return "created"


def write_json_atomic(out_path: Path, payload: Any) -> None:
	out_path.parent.mkdir(parents=True, exist_ok=True)
	target_mode = 0o644
	if os.name != "nt" and out_path.exists():
		target_mode = out_path.stat().st_mode & 0o777
	content = json.dumps(payload, ensure_ascii=False, indent="\t") + "\n"
	tmp = tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=out_path.parent, delete=False)
	try:
		with tmp:
			tmp.write(content)
			tmp.flush()
			os.fsync(tmp.fileno())
		if os.name != "nt":
			os.chmod(tmp.name, target_mode)
		os.replace(tmp.name, out_path)
	finally:
		Path(tmp.name).unlink(missing_ok=True)


def build_arg_parser() -> argparse.ArgumentParser:
	parser = argparse.ArgumentParser(description="Build and publish Testmerge PR performance comments.")
	parser.add_argument("--host", default="127.0.0.1")
	parser.add_argument("--port", type=int, default=3306)
	parser.add_argument("--user", required=True)
	parser.add_argument(
		"--password",
		default=os.environ.get("PERF_DB_PASSWORD", ""),
		help="Database password (prefer PERF_DB_PASSWORD env var to avoid exposing secrets in process listings).",
	)
	parser.add_argument("--database", required=True)
	parser.add_argument("--table-prefix", default="")
	parser.add_argument("--min-rounds", type=int, default=3)
	parser.add_argument("--lookback-days", type=int, default=14)
	parser.add_argument("--limit", type=int, default=30)
	parser.add_argument("--output-json", help="Write rendered reports JSON to file for GitHub Actions.")
	parser.add_argument("--publish-github", action="store_true", help="Publish comments directly to GitHub.")
	parser.add_argument("--repo", help="GitHub repository in owner/name format.")
	parser.add_argument(
		"--github-token",
		default=os.environ.get("GITHUB_TOKEN", ""),
		help="GitHub token (prefer GITHUB_TOKEN env var to avoid exposing secrets in process listings).",
	)
	parser.add_argument("--dry-run", action="store_true")
	parser.add_argument("--log-level", default="INFO", choices=["DEBUG", "INFO", "WARNING", "ERROR"])
	return parser


def main(argv: list[str] | None = None) -> int:
	parser = build_arg_parser()
	args = parser.parse_args(argv)
	logging.basicConfig(
		level=getattr(logging, args.log_level),
		format="%(asctime)s [%(levelname)s] %(message)s",
	)

	if args.publish_github and not args.dry_run:
		if not args.repo or not args.github_token:
			parser.error("--publish-github requires --repo and --github-token (or GITHUB_TOKEN).")

	db = MySQLTMReportAdapter(
		host=args.host,
		port=args.port,
		user=args.user,
		password=args.password,
		database=args.database,
		table_prefix=args.table_prefix,
	)
	try:
		reports = build_pr_reports(
			db,
			min_rounds=args.min_rounds,
			lookback_days=args.lookback_days,
			limit=args.limit,
		)
	finally:
		db.close()

	rendered = [
		{
			"pr_number": r.pr_number,
			"marker": make_marker(r.pr_number),
			"body": render_pr_comment(r),
		}
		for r in reports
	]

	if args.output_json:
		out_path = Path(args.output_json)
		write_json_atomic(out_path, rendered)
		LOGGER.info("Wrote %d PR report(s) to %s", len(rendered), out_path)

	if args.dry_run:
		for item in rendered:
			print(item["body"])
		return 0

	if args.publish_github:
		errors = 0
		for item in rendered:
			try:
				status = publish_github_comment(
					repo=args.repo,
					pr_number=item["pr_number"],
					body=item["body"],
					token=args.github_token,
				)
				LOGGER.info("PR #%s: %s", item["pr_number"], status)
			except (OSError, RuntimeError, ValueError) as exc:
				errors += 1
				LOGGER.error("Failed to publish PR #%s: %s", item["pr_number"], exc)
		return 1 if errors else 0

	return 0


if __name__ == "__main__":
	sys.exit(main())
