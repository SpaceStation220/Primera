import type {
	CommitCompareResult,
	CommitSummaryRow,
	CulpritHarddelItem,
	CulpritItem,
	CulpritKind,
	CulpritProcItem,
	CulpritSpikeItem,
	CulpritSubsystemItem,
	FilterState,
	PerfTabId,
	RoundDetail,
	RoundTrendPoint,
	SnapshotDetail,
	TestmergeABRow,
} from './types';

function shortSha(sha: string | null | undefined): string {
	return sha ? sha.slice(0, 7) : 'n/a';
}

function escapeMdCell(value: string | null | undefined, fallback = ''): string {
	if (value === null || value === undefined || value === '') {
		return fallback;
	}
	return value.replace(/\r?\n+/g, ' ').replace(/\|/g, '\\|').trim();
}

function fmtSigned(val: number | null | undefined, unit = ''): string {
	if (val === null || val === undefined) {
		return 'n/a';
	}
	const sign = val > 0 ? '+' : '';
	return `${sign}${val.toFixed(2)}${unit}`;
}

function formatFilterSummary(filters: FilterState): string {
	const parts: string[] = [];
	if (filters.round_from || filters.round_to) {
		parts.push(`Раунды: ${filters.round_from || '*'}..${filters.round_to || '*'}`);
	}
	if (filters.date_from || filters.date_to) {
		parts.push(`Даты: ${filters.date_from || '*'}..${filters.date_to || '*'}`);
	}
	if (filters.map_name && filters.map_name !== 'all') {
		parts.push(`Карта: ${filters.map_name}`);
	}
	if (filters.player_bucket !== 'all') {
		parts.push(`Онлайн: ${filters.player_bucket}`);
	}
	if (filters.clean_only) {
		parts.push('Без testmerges');
	}
	return parts.length ? parts.join(' | ') : 'Все раунды';
}

export function buildTrendsMarkdown(
	trends: RoundTrendPoint[],
	filters: FilterState,
): string {
	const lines: string[] = [
		'### Performance Trends Report',
		`Фильтры: \`${formatFilterSummary(filters)}\` (раундов: ${trends.length})`,
		'',
		'| Round | Map | Commit | Players (avg/peak) | TD (avg/P95/max) | MC ms/t | SendMaps ms/t | Init ms | Spikes |',
		'| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |',
	];
	for (const r of trends.slice(-20)) {
		lines.push(
			`| #${r.round_id} | ${escapeMdCell(r.map_name, 'n/a')} | \`${shortSha(r.master_commit)}\` | ${r.avg_players}/${r.peak_players} | ${r.avg_td}%/${r.p95_td ?? 0}%/${r.max_td}% | ${r.avg_mc_ms} | ${r.avg_sendmaps_ms} | ${r.init_total_ms} | ${r.spike_count} |`,
		);
	}
	return lines.join('\n');
}

export function buildRoundMarkdown(
	roundDetail: RoundDetail | null,
	snapshotDetail: SnapshotDetail | null,
): string {
	if (!roundDetail) {
		return '_Нет загруженного раунда для отчёта._';
	}
	const s = roundDetail.summary;
	const lines: string[] = [
		`### Round #${s.round_id} Performance Report`,
		`- **Карта:** ${s.map_name || 'n/a'} | **Master:** \`${shortSha(s.master_commit)}\` | **Длительность:** ${Math.round(s.duration_sec / 60)}m`,
		`- **Онлайн:** avg ${s.avg_players} / peak ${s.peak_players} | **TD:** avg ${s.avg_td}% / P50 ${s.p50_td ?? 0}% / P95 ${s.p95_td ?? 0}% / max ${s.max_td}% | **Спайки:** ${s.spike_count}`,
		`- **MC:** ${s.avg_mc_ms} ms/t | **SendMaps:** ${s.avg_sendmaps_ms} ms/t | **Air:** ${s.avg_air_ms} ms/t | **Unaccounted:** ${s.avg_unaccounted_ms} ms/t | **Init:** ${s.init_total_ms} ms`,
		`- **HardDeletes:** ${s.hard_deletes_total} | **Runtimes:** ${s.runtimes_total} (skipped: ${s.runtimes_skipped_total})`,
	];

	if (roundDetail.testmerges.length) {
		lines.push(
			`- **Testmerges:** ${roundDetail.testmerges.map((tm) => `#${tm.pr_number}`).join(', ')}`,
		);
	}

	if (roundDetail.procs_round.length) {
		lines.push(
			'',
			'#### Top-10 проков раунда',
			'| Proc | Self ms | Total ms | Over ms | Calls |',
			'| --- | ---: | ---: | ---: | ---: |',
		);
		for (const p of roundDetail.procs_round.slice(0, 10)) {
			lines.push(
				`| \`${p.name}\` | ${p.self_ms} | ${p.total_ms} | ${p.over_ms} | ${p.calls} |`,
			);
		}
	}

	if (roundDetail.subsystems.length) {
		lines.push(
			'',
			'#### Top-10 подсистем',
			'| Subsystem | Avg ms | Max ms | Init ms | Slept |',
			'| --- | ---: | ---: | ---: | ---: |',
		);
		for (const ss of roundDetail.subsystems.slice(0, 10)) {
			lines.push(
				`| ${ss.name} | ${ss.avg_cost_ms} | ${ss.max_cost_ms} | ${ss.init_ms} | ${ss.slept_total} |`,
			);
		}
	}

	if (roundDetail.sendmaps?.length) {
		lines.push(
			'',
			'#### Top-10 подфаз SendMaps',
			'| Phase | Time ms | Calls |',
			'| --- | ---: | ---: |',
		);
		for (const sm of roundDetail.sendmaps.slice(0, 10)) {
			lines.push(`| \`${sm.name}\` | ${sm.self_ms} | ${sm.calls} |`);
		}
	}

	if (snapshotDetail) {
		lines.push(
			'',
			`#### Выбранный срез #${snapshotDetail.id} (${snapshotDetail.recorded_at})`,
			`- TD: ${snapshotDetail.td}% | Drift delta: ${snapshotDetail.drift_delta_ds} ds | Players: ${snapshotDetail.players} | MC: ${snapshotDetail.mc_total_ms} ms | SendMaps: ${snapshotDetail.sendmaps_ms} ms | Unaccounted: ${snapshotDetail.unaccounted_ms} ms`,
		);
		if (snapshotDetail.procs.length) {
			lines.push('', '| Proc (срез) | Self ms | Total ms | Calls |', '| --- | ---: | ---: | ---: |');
			for (const p of snapshotDetail.procs.slice(0, 10)) {
				lines.push(`| \`${p.name}\` | ${p.self_ms} | ${p.total_ms} | ${p.calls} |`);
			}
		}
		if (snapshotDetail.sendmaps?.length) {
			lines.push('', '| SendMaps (срез) | Time ms | Calls |', '| --- | ---: | ---: |');
			for (const sm of snapshotDetail.sendmaps.slice(0, 8)) {
				lines.push(`| \`${sm.name}\` | ${sm.self_ms} | ${sm.calls} |`);
			}
		}
	}

	return lines.join('\n');
}

export function buildCulpritsMarkdown(
	items: CulpritItem[],
	kind: CulpritKind,
	filters: FilterState,
): string {
	const lines: string[] = [
		`### Top Culprits (${kind})`,
		`Фильтры: \`${formatFilterSummary(filters)}\``,
		'',
	];

	if (kind === 'procs') {
		lines.push('| Proc | Sum Self ms | Max Self ms | Sum Over ms | Rounds | Worst Round |', '| --- | ---: | ---: | ---: | ---: | ---: |');
		for (const item of items.slice(0, 20) as CulpritProcItem[]) {
			lines.push(`| \`${item.name}\` | ${item.sum_self_ms} | ${item.max_self_ms} | ${item.sum_over_ms} | ${item.rounds} | #${item.worst_round_id} |`);
		}
	} else if (kind === 'subsystems') {
		lines.push('| Subsystem | Avg Cost ms | Max Cost ms | Avg Init ms | Slept | Rounds | Worst Round |', '| --- | ---: | ---: | ---: | ---: | ---: | ---: |');
		for (const item of items.slice(0, 20) as CulpritSubsystemItem[]) {
			lines.push(`| ${item.name} | ${item.avg_cost_ms} | ${item.max_cost_ms} | ${item.avg_init_ms} | ${item.sum_slept} | ${item.rounds} | #${item.worst_round_id} |`);
		}
	} else if (kind === 'harddels') {
		lines.push('| Typepath | HardDel ms | Max ms | HardDels | Failures | Rounds | Worst Round |', '| --- | ---: | ---: | ---: | ---: | ---: | ---: |');
		for (const item of items.slice(0, 20) as CulpritHarddelItem[]) {
			lines.push(`| \`${item.name}\` | ${item.sum_hd_ms} | ${item.max_hd_ms} | ${item.sum_hds} | ${item.sum_failures} | ${item.rounds} | #${item.worst_round_id} |`);
		}
	} else {
		lines.push('| Round | Map | Time | Drift ds | TD % | MC ms | SendMaps ms | Unaccounted ms | Players |', '| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |');
		for (const item of items.slice(0, 20) as CulpritSpikeItem[]) {
			lines.push(`| #${item.round_id} | ${escapeMdCell(item.map_name, 'n/a')} | ${item.recorded_at} | ${item.drift_delta_ds} | ${item.td} | ${item.mc_total_ms} | ${item.sendmaps_ms} | ${item.unaccounted_ms} | ${item.players} |`);
		}
	}
	return lines.join('\n');
}

export function buildCommitsMarkdown(
	commits: CommitSummaryRow[],
	compare: CommitCompareResult | null,
	testmerges: TestmergeABRow[],
): string {
	const lines: string[] = ['### Commits & Testmerge A/B Report', ''];

	if (compare) {
		const a = compare.summary_a;
		const b = compare.summary_b;
		lines.push(
			`#### Сравнение \`${shortSha(a.commit)}\` (${a.rounds} r) -> \`${shortSha(b.commit)}\` (${b.rounds} r)`,
			`- **TD:** ${a.avg_td}% -> ${b.avg_td}% (${fmtSigned(b.avg_td - a.avg_td, '%')})`,
			`- **MC ms:** ${a.avg_mc_ms} -> ${b.avg_mc_ms} (${fmtSigned(b.avg_mc_ms - a.avg_mc_ms, ' ms')})`,
			`- **SendMaps ms:** ${a.avg_sendmaps_ms} -> ${b.avg_sendmaps_ms} (${fmtSigned(b.avg_sendmaps_ms - a.avg_sendmaps_ms, ' ms')})`,
			`- **Init ms:** ${a.avg_init_ms} -> ${b.avg_init_ms} (${fmtSigned(b.avg_init_ms - a.avg_init_ms, ' ms')})`,
			'',
		);
		if (compare.procs.length) {
			lines.push('| Top Proc Diff | A ms | B ms | Delta ms |', '| --- | ---: | ---: | ---: |');
			for (const p of compare.procs.slice(0, 12)) {
				lines.push(`| \`${p.name}\` | ${p.a_ms} | ${p.b_ms} | ${fmtSigned(p.delta_ms)} |`);
			}
			lines.push('');
		}
	}

	if (commits.length) {
		lines.push(
			'#### История коммитов',
			'| Commit | Rounds | Players | TD % | MC ms | SendMaps ms | Init ms |',
			'| --- | ---: | ---: | ---: | ---: | ---: | ---: |',
		);
		for (const c of commits.slice(-15)) {
			lines.push(
				`| \`${shortSha(c.commit)}\` | ${c.rounds} | ${c.avg_players} | ${c.avg_td} | ${c.avg_mc_ms} | ${c.avg_sendmaps_ms} | ${c.avg_init_ms} |`,
			);
		}
		lines.push('');
	}

	if (testmerges.length) {
		lines.push(
			'#### Testmerge PR A/B',
			'| PR | Rounds (PR/Base) | TD Delta | MC Delta ms | Init Delta ms |',
			'| --- | ---: | ---: | ---: | ---: |',
		);
		for (const tm of testmerges.slice(0, 15)) {
			lines.push(
				`| #${tm.pr_number} ${escapeMdCell(tm.pr_title)} | ${tm.pr_rounds}/${tm.base_rounds} | ${fmtSigned(tm.delta_td, '%')} | ${fmtSigned(tm.delta_mc_ms)} | ${fmtSigned(tm.delta_init_ms)} |`,
			);
		}
	}

	return lines.join('\n');
}

type AiDiagnosticPackInput = {
	activeTab: PerfTabId;
	filters: FilterState;
	currentRoundId: number | null;
	trends: RoundTrendPoint[];
	roundDetail: RoundDetail | null;
	snapshotDetail: SnapshotDetail | null;
	culprits: CulpritItem[];
	culpritsKind: CulpritKind;
	commitsSummary: CommitSummaryRow[];
	commitCompare: CommitCompareResult | null;
	testmergesAb: TestmergeABRow[];
};

function computeDiagnosisFlags(
	roundDetail: RoundDetail | null,
	snapshotDetail: SnapshotDetail | null,
	trends: RoundTrendPoint[],
): string[] {
	const flags: string[] = [];
	const summary = roundDetail?.summary;
	const refTdAvg = summary?.avg_td ?? trends[trends.length - 1]?.avg_td ?? 0;
	const refTdP95 = summary?.p95_td ?? trends[trends.length - 1]?.p95_td ?? 0;
	const refTdMax = Math.max(summary?.max_td ?? 0, snapshotDetail?.td ?? 0);
	const refMc = Math.max(summary?.avg_mc_ms ?? 0, snapshotDetail?.mc_total_ms ?? 0);
	const refSendmaps = Math.max(summary?.avg_sendmaps_ms ?? 0, snapshotDetail?.sendmaps_ms ?? 0);
	const refUnaccounted = Math.max(summary?.avg_unaccounted_ms ?? 0, snapshotDetail?.unaccounted_ms ?? 0);

	if (refTdAvg >= 15 || refTdP95 >= 35 || refTdMax >= 50) {
		flags.push(`HIGH_TD (avg=${refTdAvg}%, p95=${refTdP95}%, max=${refTdMax}%)`);
	}
	if (refMc >= 35) {
		flags.push(`HIGH_MC (${refMc} ms/tick)`);
	}
	if (refSendmaps >= 20) {
		flags.push(`HIGH_SENDMAPS (${refSendmaps} ms/tick)`);
	}
	if (refUnaccounted >= 10) {
		flags.push(`HIGH_UNACCOUNTED (${refUnaccounted} ms/tick; check BYOND/native/C-side/sleep overhead)`);
	}
	if ((summary?.spike_count ?? 0) >= 3) {
		flags.push(`SPIKE_BURST (${summary?.spike_count} spikes)`);
	}
	const hasHeavyHd =
		(summary?.hard_deletes_total ?? 0) >= 50 ||
		Boolean(roundDetail?.harddels.some((h) => h.hard_delete_ms >= 50));
	if (hasHeavyHd) {
		flags.push(`HARDDEL_HOTSPOT (total=${summary?.hard_deletes_total ?? 0})`);
	}
	if (roundDetail && !roundDetail.procs_round.length) {
		flags.push('PROCS_MISSING (external ingestor has not ingested profiler-*.json for this round)');
	}
	if (!flags.length) {
		flags.push('NOMINAL (no critical thresholds exceeded)');
	}
	return flags;
}

export function buildAiDiagnosticPack(input: AiDiagnosticPackInput): string {
	const {
		activeTab,
		filters,
		currentRoundId,
		trends,
		roundDetail,
		snapshotDetail,
		culprits,
		culpritsKind,
		commitsSummary,
		commitCompare,
		testmergesAb,
	} = input;

	const flags = computeDiagnosisFlags(roundDetail, snapshotDetail, trends);
	const lines: string[] = [
		'# BYOND/SS13 Performance Diagnostic Pack (BandaStation)',
		`Context: active_tab=${activeTab} | filters="${formatFilterSummary(filters)}" | current_round=${currentRoundId ?? 'n/a'}`,
		'',
		'## Auto-Diagnosis Flags',
		...flags.map((f) => `- ${f}`),
	];

	if (roundDetail) {
		const s = roundDetail.summary;
		lines.push(
			'',
			`## Active Round #${s.round_id}`,
			`- Meta: map=${s.map_name || 'n/a'} | commit=${shortSha(s.master_commit)} | byond=${s.byond_version || 'n/a'} | end_state=${s.end_state || 'n/a'} | duration=${Math.round(s.duration_sec / 60)}m`,
			`- Load: players=${s.avg_players}/${s.peak_players} | TD=avg:${s.avg_td}% p50:${s.p50_td ?? 0}% p95:${s.p95_td ?? 0}% max:${s.max_td}% | spikes=${s.spike_count} | MC=${s.avg_mc_ms}ms/t | SendMaps=${s.avg_sendmaps_ms}ms/t | Air=${s.avg_air_ms}ms/t | Unaccounted=${s.avg_unaccounted_ms}ms/t | Init=${s.init_total_ms}ms`,
			`- Health: hard_deletes=${s.hard_deletes_total} | runtimes=${s.runtimes_total} (skipped=${s.runtimes_skipped_total})`,
		);
		if (roundDetail.testmerges.length) {
			lines.push(
				`- Testmerges: ${roundDetail.testmerges.map((tm) => `#${tm.pr_number} ${tm.pr_title || ''}`.trim()).join('; ')}`,
			);
		}
		if (roundDetail.subsystems.length) {
			lines.push('', '### Subsystems (top 15)', 'name | avg_ms | max_ms | init_ms | usage% | overrun% | slept | fires');
			for (const ss of roundDetail.subsystems.slice(0, 15)) {
				lines.push(
					`${ss.name} | ${ss.avg_cost_ms} | ${ss.max_cost_ms} | ${ss.init_ms} | ${ss.avg_tick_usage} | ${ss.max_tick_overrun} | ${ss.slept_total} | ${ss.fires_total}`,
				);
			}
		}
		if (roundDetail.procs_round.length) {
			lines.push('', '### DM Procs (top 20)', 'proc | self_ms | total_ms | real_ms | over_ms | calls');
			for (const p of roundDetail.procs_round.slice(0, 20)) {
				lines.push(`${p.name} | ${p.self_ms} | ${p.total_ms} | ${p.real_ms} | ${p.over_ms} | ${p.calls}`);
			}
		}
		if (roundDetail.sendmaps?.length) {
			lines.push('', '### SendMaps Phases (top 12)', 'phase | ms | calls');
			for (const sm of roundDetail.sendmaps.slice(0, 12)) {
				lines.push(`${sm.name} | ${sm.self_ms} | ${sm.calls}`);
			}
		}
		if (roundDetail.procs_init.length) {
			lines.push('', '### Init Procs (top 10)', 'proc | self_ms | total_ms | calls');
			for (const p of roundDetail.procs_init.slice(0, 10)) {
				lines.push(`${p.name} | ${p.self_ms} | ${p.total_ms} | ${p.calls}`);
			}
		}
		if (roundDetail.harddels.length) {
			lines.push('', '### HardDeletes (top 10)', 'typepath | hd_ms | max_ms | destroy_ms | hds | failures | qdels');
			for (const hd of roundDetail.harddels.slice(0, 10)) {
				lines.push(
					`${hd.name} | ${hd.hard_delete_ms} | ${hd.hard_delete_max_ms} | ${hd.destroy_ms} | ${hd.hard_deletes} | ${hd.failures} | ${hd.qdels}`,
				);
			}
		}
		const spikes = roundDetail.snapshots.filter((snap) => snap.trigger_type === 2);
		if (spikes.length) {
			lines.push(
				'',
				'### Spike Snapshots (top 10)',
				'id | time | drift_ds | TD% | MC_ms | SendMaps_ms | Air_ms | Unacc_ms | players | timers | air_turfs | machines',
			);
			for (const sp of spikes.slice(0, 10)) {
				lines.push(
					`#${sp.id} | ${sp.recorded_at} | ${sp.drift_delta_ds} | ${sp.td} | ${sp.mc_total_ms} | ${sp.sendmaps_ms} | ${sp.air_ms} | ${sp.unaccounted_ms} | ${sp.players} | ${sp.timers_count} | ${sp.air_active_turfs} | ${sp.machines_processing}`,
				);
			}
		}
		if (roundDetail.events.length) {
			lines.push('', '### Round Events (top 10)', 'time | category | label | details');
			for (const ev of roundDetail.events.slice(0, 10)) {
				lines.push(`${ev.recorded_at} | ${ev.category} | ${ev.label} | ${ev.details || '-'}`);
			}
		}
	}

	if (snapshotDetail) {
		lines.push(
			'',
			`## Selected Snapshot #${snapshotDetail.id} (${snapshotDetail.recorded_at}, round #${snapshotDetail.round_id})`,
			`- TD=${snapshotDetail.td}% | drift=${snapshotDetail.drift_delta_ds}ds | players=${snapshotDetail.players} | MC=${snapshotDetail.mc_total_ms}ms | SendMaps=${snapshotDetail.sendmaps_ms}ms | Air=${snapshotDetail.air_ms}ms | Unacc=${snapshotDetail.unaccounted_ms}ms | harddels=${snapshotDetail.hard_deletes_delta} | runtimes=${snapshotDetail.runtimes_delta}`,
		);
		if (snapshotDetail.procs.length) {
			lines.push('', '### Snapshot Procs (top 15)', 'proc | self_ms | total_ms | over_ms | calls');
			for (const p of snapshotDetail.procs.slice(0, 15)) {
				lines.push(`${p.name} | ${p.self_ms} | ${p.total_ms} | ${p.over_ms} | ${p.calls}`);
			}
		}
		if (snapshotDetail.subsystems.length) {
			lines.push('', '### Snapshot Subsystems (top 10)', 'name | cost_ms | usage% | overrun% | slept | fires');
			for (const ss of snapshotDetail.subsystems.slice(0, 10)) {
				lines.push(`${ss.name} | ${ss.cost_ms} | ${ss.tick_usage} | ${ss.tick_overrun} | ${ss.slept_delta} | ${ss.fires_delta}`);
			}
		}
		if (snapshotDetail.sendmaps?.length) {
			lines.push('', '### Snapshot SendMaps (top 10)', 'phase | ms | calls');
			for (const sm of snapshotDetail.sendmaps.slice(0, 10)) {
				lines.push(`${sm.name} | ${sm.self_ms} | ${sm.calls}`);
			}
		}
	}

	if (culprits.length) {
		lines.push('', `## Loaded Culprits (${culpritsKind}, top 15)`);
		if (culpritsKind === 'procs') {
			for (const c of culprits.slice(0, 15) as CulpritProcItem[]) {
				lines.push(`${c.name} | sum_self=${c.sum_self_ms}ms | max=${c.max_self_ms}ms | over=${c.sum_over_ms}ms | rounds=${c.rounds} | worst=#${c.worst_round_id}`);
			}
		} else if (culpritsKind === 'subsystems') {
			for (const c of culprits.slice(0, 15) as CulpritSubsystemItem[]) {
				lines.push(`${c.name} | avg=${c.avg_cost_ms}ms | max=${c.max_cost_ms}ms | init=${c.avg_init_ms}ms | slept=${c.sum_slept} | rounds=${c.rounds} | worst=#${c.worst_round_id}`);
			}
		} else if (culpritsKind === 'harddels') {
			for (const c of culprits.slice(0, 15) as CulpritHarddelItem[]) {
				lines.push(`${c.name} | sum_hd=${c.sum_hd_ms}ms | max=${c.max_hd_ms}ms | hds=${c.sum_hds} | fails=${c.sum_failures} | worst=#${c.worst_round_id}`);
			}
		} else {
			for (const c of culprits.slice(0, 15) as CulpritSpikeItem[]) {
				lines.push(`#${c.round_id} (${c.map_name || 'n/a'}) ${c.recorded_at} | drift=${c.drift_delta_ds}ds | TD=${c.td}% | MC=${c.mc_total_ms}ms | SendMaps=${c.sendmaps_ms}ms | Unacc=${c.unaccounted_ms}ms | players=${c.players}`);
			}
		}
	}

	if (trends.length) {
		lines.push('', '## Recent Trends (last 12)', 'round | map | commit | players | TD_avg/p95/max | MC_ms/t | SendMaps_ms/t | Init_ms | spikes');
		for (const r of trends.slice(-12)) {
			lines.push(
				`#${r.round_id} | ${r.map_name || 'n/a'} | ${shortSha(r.master_commit)} | ${r.avg_players}/${r.peak_players} | ${r.avg_td}%/${r.p95_td ?? 0}%/${r.max_td}% | ${r.avg_mc_ms} | ${r.avg_sendmaps_ms} | ${r.init_total_ms} | ${r.spike_count}`,
			);
		}
	}

	if (commitCompare || commitsSummary.length || testmergesAb.length) {
		lines.push('', '## Commits & Testmerge A/B');
		if (commitCompare) {
			const a = commitCompare.summary_a;
			const b = commitCompare.summary_b;
			lines.push(
				`Compare ${shortSha(a.commit)} (${a.rounds}r) -> ${shortSha(b.commit)} (${b.rounds}r): TD ${a.avg_td}%->${b.avg_td}%, MC ${a.avg_mc_ms}->${b.avg_mc_ms}ms, SendMaps ${a.avg_sendmaps_ms}->${b.avg_sendmaps_ms}ms, Init ${a.avg_init_ms}->${b.avg_init_ms}ms`,
			);
			for (const p of commitCompare.procs.slice(0, 10)) {
				lines.push(`  proc ${p.name}: ${p.a_ms} -> ${p.b_ms} (${fmtSigned(p.delta_ms)}ms)`);
			}
		}
		for (const c of commitsSummary.slice(-10)) {
			lines.push(`commit ${shortSha(c.commit)} (${c.rounds}r): TD=${c.avg_td}% MC=${c.avg_mc_ms}ms SendMaps=${c.avg_sendmaps_ms}ms Init=${c.avg_init_ms}ms`);
		}
		for (const tm of testmergesAb.slice(0, 10)) {
			lines.push(`TM #${tm.pr_number} (${tm.pr_rounds}/${tm.base_rounds}r): TD=${fmtSigned(tm.delta_td, '%')} MC=${fmtSigned(tm.delta_mc_ms, 'ms')} Init=${fmtSigned(tm.delta_init_ms, 'ms')} ${tm.pr_title || ''}`.trim());
		}
	}

	lines.push(
		'',
		'## Suggested Investigation Steps',
		'1. Inspect the top procs/subsystems/SendMaps phases above in `code/controllers/subsystem/`, `code/modules/`, and `modular_bandastation/`.',
		'2. Focus on high `self_ms` callers, `Slept > 0` yielding hotpaths, `HardDeletes > 0` reference leaks (`Destroy()`), or SendMaps visual_contents/turf update hotspots.',
	);

	return lines.join('\n');
}
