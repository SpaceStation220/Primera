import { useMemo, useState } from 'react';
import { Box, Button, Input, Section, Stack, Table, Tabs } from 'tgui-core/components';

import { LineChart } from './LineChart';
import {
	KpiCard,
	type SortDir,
	type SortState,
	SortableCell,
	sortByKey,
	toggleSort,
} from './shared';
import type {
	ChartMarker,
	ChartPoint,
	ChartSeries,
	HarddelRow,
	PerfEventRow,
	ProcRow,
	RoundDetail,
	RoundSubsystemRow,
	RoundTrendPoint,
	SnapshotDetail,
	SnapshotPoint,
	SnapshotSubsystemRow,
} from './types';

type RoundSubTab =
	| 'subsystems'
	| 'procs'
	| 'sendmaps'
	| 'init_procs'
	| 'harddels'
	| 'snapshots'
	| 'events';

type RoundSortTable =
	| 'snapProcs'
	| 'snapSs'
	| 'snapSendmaps'
	| 'ss'
	| 'proc'
	| 'sendmaps'
	| 'hd'
	| 'snap'
	| 'event';

const INITIAL_ROUND_SORTS: Record<RoundSortTable, SortState> = {
	snapProcs: { key: 'self_ms', dir: 'desc' },
	snapSs: { key: 'cost_ms', dir: 'desc' },
	snapSendmaps: { key: 'self_ms', dir: 'desc' },
	ss: { key: 'avg_cost_ms', dir: 'desc' },
	proc: { key: 'self_ms', dir: 'desc' },
	sendmaps: { key: 'self_ms', dir: 'desc' },
	hd: { key: 'hard_delete_ms', dir: 'desc' },
	snap: { key: 'id', dir: 'asc' },
	event: { key: 'recorded_at', dir: 'asc' },
};

function SendMapsTable(props: {
	rows: ProcRow[];
	sort: SortState;
	onSort: (key: string, defDir?: SortDir) => void;
	limit?: number;
}) {
	const { rows, sort, onSort, limit } = props;
	const sorted = sortByKey(rows, sort, (p: ProcRow, k) => p[k as keyof ProcRow]);
	const visible = limit ? sorted.slice(0, limit) : sorted;
	return (
		<Table className="PerfAnalytics__table">
			<Table.Row header>
				<SortableCell label="Фаза SendMaps" sortKey="name" sort={sort} defaultDir="asc" onSort={onSort} />
				<SortableCell label="Time ms" sortKey="self_ms" sort={sort} onSort={onSort} />
				<SortableCell label="Calls" sortKey="calls" sort={sort} onSort={onSort} />
			</Table.Row>
			{visible.map((p) => (
				<Table.Row key={p.name}>
					<Table.Cell className="PerfAnalytics__mono">{p.name}</Table.Cell>
					<Table.Cell className="PerfAnalytics__num">{p.self_ms}</Table.Cell>
					<Table.Cell className="PerfAnalytics__num">{p.calls}</Table.Cell>
				</Table.Row>
			))}
		</Table>
	);
}

const SNAPSHOT_SERIES: ChartSeries[] = [
	{ key: 'td', label: 'TD %', colorVar: 'var(--color-bad)', unit: '%', defaultVisible: true },
	{ key: 'mc_total_ms', label: 'MC', colorVar: 'var(--color-primary)', unit: 'ms/t', defaultVisible: true },
	{ key: 'sendmaps_ms', label: 'SendMaps', colorVar: 'var(--color-orange)', unit: 'ms/t', defaultVisible: true },
	{ key: 'air_ms', label: 'Air', colorVar: 'var(--color-teal)', unit: 'ms/t', defaultVisible: false },
	{ key: 'unaccounted_ms', label: 'Unaccounted', colorVar: 'hsl(from var(--color-violet) h s 74%)', unit: 'ms/t', defaultVisible: true },
	{ key: 'players', label: 'Игроки', colorVar: 'var(--color-good)', unit: '', defaultVisible: false },
];

function triggerLabel(triggerType: number): string {
	switch (triggerType) {
		case 2:
			return 'SPIKE';
		case 3:
			return 'INIT';
		case 4:
			return 'END';
		default:
			return 'TICK';
	}
}

export function RoundTab(props: {
	roundDetail: RoundDetail | null;
	snapshotDetail: SnapshotDetail | null;
	recentRounds: RoundTrendPoint[];
	currentRoundId: number | null;
	loading: boolean;
	onLoadRound: (roundId: number) => void;
	onLoadSnapshot: (snapshotId: number) => void;
}) {
	const {
		roundDetail,
		snapshotDetail,
		recentRounds,
		currentRoundId,
		loading,
		onLoadRound,
		onLoadSnapshot,
	} = props;

	const [roundInput, setRoundInput] = useState<string>(() =>
		roundDetail
			? String(roundDetail.summary.round_id)
			: currentRoundId
				? String(currentRoundId)
				: '',
	);
	const [subTab, setSubTab] = useState<RoundSubTab>('subsystems');
	const [showAllRows, setShowAllRows] = useState<boolean>(false);
	const [sorts, setSorts] = useState<Record<RoundSortTable, SortState>>(INITIAL_ROUND_SORTS);

	const onSort = (table: RoundSortTable) => (key: string, defDir?: SortDir) =>
		setSorts((prev) => ({ ...prev, [table]: toggleSort(prev[table], key, defDir) }));

	const quickRounds = useMemo(
		() => [...recentRounds].reverse().slice(0, 6),
		[recentRounds],
	);

	const { chartPoints, markers, selectedIdx } = useMemo(() => {
		if (!roundDetail) {
			return { chartPoints: [], markers: [], selectedIdx: null };
		}
		const snaps = roundDetail.snapshots;
		const pts: ChartPoint[] = snaps.map((s) => ({
			id: s.id,
			xLabel: s.recorded_at,
			xValue: s.round_time_ds,
			subLabel: `${triggerLabel(s.trigger_type)} | t=${Math.round(s.round_time_ds / 600)}m | drift=${s.drift_delta_ds}ds | players=${s.players}`,
			values: {
				td: s.td,
				mc_total_ms: s.mc_total_ms,
				sendmaps_ms: s.sendmaps_ms,
				air_ms: s.air_ms,
				unaccounted_ms: s.unaccounted_ms,
				players: s.players,
			},
		}));

		const mrks: ChartMarker[] = [];
		snaps.forEach((s, idx) => {
			if (s.trigger_type === 2) {
				mrks.push({
					index: idx,
					label: `SPK +${s.drift_delta_ds}ds`,
					colorVar: 'var(--color-bad)',
					priority: 2,
				});
			}
		});

		for (const ev of roundDetail.events) {
			if (ev.category === 'spike' || !snaps.length) {
				continue;
			}
			let bestIdx = 0;
			let bestDist = Math.abs(snaps[0].round_time_ds - ev.round_time_ds);
			for (let i = 1; i < snaps.length; i++) {
				const dist = Math.abs(snaps[i].round_time_ds - ev.round_time_ds);
				if (dist < bestDist) {
					bestDist = dist;
					bestIdx = i;
				}
			}
			mrks.push({
				index: bestIdx,
				label: ev.label,
				colorVar: 'var(--color-average)',
				priority: 1,
			});
		}

		const selIdx = snapshotDetail
			? snaps.findIndex((s) => s.id === snapshotDetail.id)
			: -1;

		return {
			chartPoints: pts,
			markers: mrks,
			selectedIdx: selIdx >= 0 ? selIdx : null,
		};
	}, [roundDetail, snapshotDetail]);

	const summary = roundDetail?.summary;

	return (
		<Stack vertical g={1}>
			<Stack.Item>
				<Section title="Быстрый выбор раунда">
					<Stack align="center" justify="space-between" wrap g={0.75}>
						<Stack.Item>
							<Stack align="center" wrap g={0.5}>
								{Boolean(currentRoundId) && (
									<Stack.Item>
										<Button
											icon="play-circle"
											color={summary?.round_id === currentRoundId ? 'good' : undefined}
											disabled={loading}
											onClick={() => {
												if (currentRoundId) {
													setRoundInput(String(currentRoundId));
													onLoadRound(currentRoundId);
												}
											}}
										>
											Сейчас (#{currentRoundId})
										</Button>
									</Stack.Item>
								)}
								{quickRounds
									.filter((r) => r.round_id !== currentRoundId)
									.map((r) => (
										<Stack.Item key={r.round_id}>
											<Button
												selected={summary?.round_id === r.round_id}
												disabled={loading}
												tooltip={`${r.started_at} · ${r.map_name || 'n/a'} · TD ${r.avg_td}%`}
												onClick={() => {
													setRoundInput(String(r.round_id));
													onLoadRound(r.round_id);
												}}
											>
												#{r.round_id}
											</Button>
										</Stack.Item>
									))}
							</Stack>
						</Stack.Item>
						<Stack.Item>
							<Stack align="center" g={0.5}>
								<Stack.Item>
									<Input
										width="7.5em"
										placeholder="Другой ID"
										value={roundInput}
										onChange={(val) => setRoundInput(val)}
									/>
								</Stack.Item>
								<Stack.Item>
									<Button
										icon="search"
										color="good"
										disabled={loading}
										onClick={() => {
											const num = Number.parseInt(roundInput, 10);
											if (num > 0) {
												onLoadRound(num);
											}
										}}
									>
										Открыть
									</Button>
								</Stack.Item>
							</Stack>
						</Stack.Item>
					</Stack>
				</Section>
			</Stack.Item>

			{!summary ? (
				<Stack.Item>
					<Section>
						<Box color="label" p={2} textAlign="center">
							Нажмите на один из последних раундов выше или выберите раунд во вкладке «Обзор».
						</Box>
					</Section>
				</Stack.Item>
			) : (
				<>
					<Stack.Item>
						<Section
							title={`Раунд #${summary.round_id} — ${summary.map_name || 'n/a'}`}
							buttons={
								<Box className="PerfAnalytics__mono" color="label">
									{summary.master_commit ? summary.master_commit.slice(0, 7) : 'no-sha'}
									{summary.byond_version ? ` | BYOND ${summary.byond_version}` : ''}
									{summary.end_state ? ` | ${summary.end_state}` : ''}
								</Box>
							}
						>
							{roundDetail.testmerges.length > 0 && (
								<Box mb={1}>
									<Box as="span" color="label" mr={1}>
										Testmerges:
									</Box>
									{roundDetail.testmerges.map((tm) => (
										<span
											key={tm.pr_number}
											className="PerfAnalytics__badge PerfAnalytics__badge--average"
											style={{ marginRight: '0.4em' }}
										>
											#{tm.pr_number} {tm.pr_title || ''}
										</span>
									))}
								</Box>
							)}
							<Box className="PerfAnalytics__kpiGrid">
								<KpiCard
									label="Онлайн"
									value={`${summary.avg_players}`}
									sub={`Пик: ${summary.peak_players}`}
								/>
								<KpiCard
									label="Лаги (TD)"
									value={`${summary.avg_td}%`}
									sub={`Обычно: ${summary.p50_td}% | Просадки: ${summary.p95_td}% | Пик: ${summary.max_td}% | Спайки: ${summary.spike_count}`}
									color={summary.p95_td > 35 || summary.max_td > 50 ? 'bad' : summary.avg_td > 15 ? 'average' : 'good'}
									tooltip="Среднее за раунд; Обычно (P50) — типичный фоновый уровень; Просадки (P95) — уровень в 5% худших моментов; Пик — максимальный одиночный замер."
								/>
								<KpiCard
									label="Логика (MC)"
									value={`${summary.avg_mc_ms} ms/t`}
									sub={`Сеть: ${summary.avg_sendmaps_ms} ms/t | Атмос: ${summary.avg_air_ms} ms/t`}
								/>
								<KpiCard
									label="Скрытая нагрузка"
									value={`${summary.avg_unaccounted_ms} ms/t`}
									sub={`Запуск (Init): ${summary.init_total_ms} ms`}
								/>
								<KpiCard
									label="Утечки (HardDel)"
									value={`${summary.hard_deletes_total}`}
									sub={`Ошибки: ${summary.runtimes_total} (skip: ${summary.runtimes_skipped_total})`}
								/>
							</Box>
						</Section>
					</Stack.Item>

					<Stack.Item>
						<LineChart
							title="Таймлайн раунда (клик по точке — детали среза)"
							points={chartPoints}
							series={SNAPSHOT_SERIES}
							markers={markers}
							selectedIndex={selectedIdx}
							onSelectPoint={(pt) => {
								if (pt.id) {
									onLoadSnapshot(pt.id);
								}
							}}
						/>
					</Stack.Item>

					{Boolean(snapshotDetail) && snapshotDetail && (
						<Stack.Item>
							<Section
								title={`Срез #${snapshotDetail.id} (${snapshotDetail.recorded_at} · ${triggerLabel(snapshotDetail.trigger_type)})`}
								buttons={
									<Box className="PerfAnalytics__num">
										TD: {snapshotDetail.td}% | Drift: {snapshotDetail.drift_delta_ds}ds | MC: {snapshotDetail.mc_total_ms}ms | Unacc: {snapshotDetail.unaccounted_ms}ms
									</Box>
								}
							>
								<Stack g={1} align="flex-start">
									<Stack.Item grow={1} basis={0}>
										<Box bold mb={0.5} color="label">
											Top проков среза ({snapshotDetail.procs_ingested ? snapshotDetail.procs.length : 'ожидает ингеста'})
										</Box>
										{!snapshotDetail.procs.length ? (
											<Box color="label">
												{snapshotDetail.procs_ingested
													? 'Нет проков выше порога в этом срезе.'
													: 'Проки ещё не загружены внешним ингестором.'}
											</Box>
										) : (
											<Table className="PerfAnalytics__table">
												<Table.Row header>
													<SortableCell label="Proc" sortKey="name" sort={sorts.snapProcs} defaultDir="asc" onSort={onSort('snapProcs')} />
													<SortableCell label="Self ms" sortKey="self_ms" sort={sorts.snapProcs} onSort={onSort('snapProcs')} />
													<SortableCell label="Total ms" sortKey="total_ms" sort={sorts.snapProcs} onSort={onSort('snapProcs')} />
													<SortableCell label="Calls" sortKey="calls" sort={sorts.snapProcs} onSort={onSort('snapProcs')} />
												</Table.Row>
												{sortByKey(
													snapshotDetail.procs,
													sorts.snapProcs,
													(p: ProcRow, k) => p[k as keyof ProcRow],
												)
													.slice(0, 15)
													.map((p) => (
														<Table.Row key={p.name}>
															<Table.Cell className="PerfAnalytics__mono">{p.name}</Table.Cell>
															<Table.Cell className="PerfAnalytics__num">{p.self_ms}</Table.Cell>
															<Table.Cell className="PerfAnalytics__num">{p.total_ms}</Table.Cell>
															<Table.Cell className="PerfAnalytics__num">{p.calls}</Table.Cell>
														</Table.Row>
													))}
											</Table>
										)}
									</Stack.Item>
									<Stack.Item grow={1} basis={0}>
										<Box bold mb={0.5} color="label">
											Подсистемы в момент среза ({snapshotDetail.subsystems.length})
										</Box>
										<Table className="PerfAnalytics__table">
											<Table.Row header>
												<SortableCell label="Подсистема" sortKey="name" sort={sorts.snapSs} defaultDir="asc" onSort={onSort('snapSs')} />
												<SortableCell label="Cost ms" sortKey="cost_ms" sort={sorts.snapSs} onSort={onSort('snapSs')} />
												<SortableCell label="Usage %" sortKey="tick_usage" sort={sorts.snapSs} onSort={onSort('snapSs')} />
												<SortableCell label="Overrun %" sortKey="tick_overrun" sort={sorts.snapSs} onSort={onSort('snapSs')} />
												<SortableCell label="Slept" sortKey="slept_delta" sort={sorts.snapSs} onSort={onSort('snapSs')} />
											</Table.Row>
											{sortByKey(
												snapshotDetail.subsystems,
												sorts.snapSs,
												(ss: SnapshotSubsystemRow, k) => ss[k as keyof SnapshotSubsystemRow],
											)
												.slice(0, 15)
												.map((ss) => (
													<Table.Row key={ss.name}>
														<Table.Cell>{ss.name}</Table.Cell>
														<Table.Cell className="PerfAnalytics__num">{ss.cost_ms}</Table.Cell>
														<Table.Cell className="PerfAnalytics__num">{ss.tick_usage}</Table.Cell>
														<Table.Cell className="PerfAnalytics__num">{ss.tick_overrun}</Table.Cell>
														<Table.Cell className="PerfAnalytics__num">{ss.slept_delta}</Table.Cell>
													</Table.Row>
												))}
										</Table>
									</Stack.Item>
								</Stack>
								{(snapshotDetail.sendmaps?.length ?? 0) > 0 && (
									<Box mt={1}>
										<Box bold mb={0.5} color="label">
											Подфазы SendMaps в срезе ({snapshotDetail.sendmaps?.length || 0})
										</Box>
										<SendMapsTable
											rows={snapshotDetail.sendmaps || []}
											sort={sorts.snapSendmaps}
											onSort={onSort('snapSendmaps')}
											limit={15}
										/>
									</Box>
								)}
							</Section>
						</Stack.Item>
					)}

					<Stack.Item>
						<Section>
							<Tabs>
								<Tabs.Tab selected={subTab === 'subsystems'} onClick={() => setSubTab('subsystems')}>
									Подсистемы ({roundDetail.subsystems.length})
								</Tabs.Tab>
								<Tabs.Tab selected={subTab === 'procs'} onClick={() => setSubTab('procs')}>
									Функции (проки) ({roundDetail.procs_round.length})
								</Tabs.Tab>
								<Tabs.Tab selected={subTab === 'sendmaps'} onClick={() => setSubTab('sendmaps')}>
									SendMaps ({roundDetail.sendmaps?.length || 0})
								</Tabs.Tab>
								<Tabs.Tab selected={subTab === 'init_procs'} onClick={() => setSubTab('init_procs')}>
									Запуск (Init) ({roundDetail.procs_init.length})
								</Tabs.Tab>
								<Tabs.Tab selected={subTab === 'harddels'} onClick={() => setSubTab('harddels')}>
									Утечки (HardDel) ({roundDetail.harddels.length})
								</Tabs.Tab>
								<Tabs.Tab selected={subTab === 'snapshots'} onClick={() => setSubTab('snapshots')}>
									Срезы ({roundDetail.snapshots.length})
								</Tabs.Tab>
								<Tabs.Tab selected={subTab === 'events'} onClick={() => setSubTab('events')}>
									События ({roundDetail.events.length})
								</Tabs.Tab>
							</Tabs>

							{subTab === 'sendmaps' &&
								(!(roundDetail.sendmaps?.length ?? 0) ? (
									<Box color="label" p={1}>
										Нет данных SendMaps для этого раунда (требуется ingest sendmaps-*.json).
									</Box>
								) : (
									<SendMapsTable
										rows={roundDetail.sendmaps || []}
										sort={sorts.sendmaps}
										onSort={onSort('sendmaps')}
									/>
								))}

							{(subTab === 'procs' || subTab === 'init_procs') && (
								<Table className="PerfAnalytics__table">
									<Table.Row header>
										<SortableCell label="Proc" sortKey="name" sort={sorts.proc} defaultDir="asc" onSort={onSort('proc')} />
										<SortableCell label="Self ms" sortKey="self_ms" sort={sorts.proc} onSort={onSort('proc')} />
										<SortableCell label="Total ms" sortKey="total_ms" sort={sorts.proc} onSort={onSort('proc')} />
										<SortableCell label="Real ms" sortKey="real_ms" sort={sorts.proc} onSort={onSort('proc')} />
										<SortableCell label="Over ms" sortKey="over_ms" sort={sorts.proc} onSort={onSort('proc')} />
										<SortableCell label="Calls" sortKey="calls" sort={sorts.proc} onSort={onSort('proc')} />
									</Table.Row>
									{sortByKey(
										subTab === 'procs' ? roundDetail.procs_round : roundDetail.procs_init,
										sorts.proc,
										(p: ProcRow, k) => p[k as keyof ProcRow],
									).map((p) => (
										<Table.Row key={p.name}>
											<Table.Cell className="PerfAnalytics__mono">{p.name}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{p.self_ms}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{p.total_ms}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{p.real_ms}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{p.over_ms}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{p.calls}</Table.Cell>
										</Table.Row>
									))}
								</Table>
							)}

							{subTab === 'subsystems' && (
								<>
									<Table className="PerfAnalytics__table">
										<Table.Row header>
											<SortableCell label="Подсистема" sortKey="name" sort={sorts.ss} defaultDir="asc" onSort={onSort('ss')} />
											<SortableCell label="Init ms" sortKey="init_ms" sort={sorts.ss} onSort={onSort('ss')} />
											<SortableCell label="Avg Cost ms" sortKey="avg_cost_ms" sort={sorts.ss} onSort={onSort('ss')} />
											<SortableCell label="Max Cost ms" sortKey="max_cost_ms" sort={sorts.ss} onSort={onSort('ss')} />
											<SortableCell label="Avg Usage %" sortKey="avg_tick_usage" sort={sorts.ss} onSort={onSort('ss')} />
											<SortableCell label="Max Overrun %" sortKey="max_tick_overrun" sort={sorts.ss} onSort={onSort('ss')} />
											<SortableCell label="Slept" sortKey="slept_total" sort={sorts.ss} onSort={onSort('ss')} />
											<SortableCell label="Fires" sortKey="fires_total" sort={sorts.ss} onSort={onSort('ss')} />
										</Table.Row>
										{sortByKey(
											roundDetail.subsystems,
											sorts.ss,
											(ss: RoundSubsystemRow, k) => ss[k as keyof RoundSubsystemRow],
										)
											.slice(0, showAllRows ? undefined : 50)
											.map((ss) => (
												<Table.Row key={ss.name}>
													<Table.Cell>{ss.name}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{ss.init_ms}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{ss.avg_cost_ms}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{ss.max_cost_ms}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{ss.avg_tick_usage}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{ss.max_tick_overrun}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{ss.slept_total}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{ss.fires_total}</Table.Cell>
												</Table.Row>
											))}
									</Table>
									{roundDetail.subsystems.length > 50 && (
										<Box mt={0.75}>
											<Button onClick={() => setShowAllRows(!showAllRows)}>
												{showAllRows ? 'Свернуть до 50' : `Показать все (${roundDetail.subsystems.length})`}
											</Button>
										</Box>
									)}
								</>
							)}

							{subTab === 'harddels' && (
								<Table className="PerfAnalytics__table">
									<Table.Row header>
										<SortableCell label="Typepath" sortKey="name" sort={sorts.hd} defaultDir="asc" onSort={onSort('hd')} />
										<SortableCell label="HardDel ms" sortKey="hard_delete_ms" sort={sorts.hd} onSort={onSort('hd')} />
										<SortableCell label="Max ms" sortKey="hard_delete_max_ms" sort={sorts.hd} onSort={onSort('hd')} />
										<SortableCell label="Destroy ms" sortKey="destroy_ms" sort={sorts.hd} onSort={onSort('hd')} />
										<SortableCell label="HardDels" sortKey="hard_deletes" sort={sorts.hd} onSort={onSort('hd')} />
										<SortableCell label="Failures" sortKey="failures" sort={sorts.hd} onSort={onSort('hd')} />
										<SortableCell label="QDELs" sortKey="qdels" sort={sorts.hd} onSort={onSort('hd')} />
									</Table.Row>
									{sortByKey(
										roundDetail.harddels,
										sorts.hd,
										(hd: HarddelRow, k) => hd[k as keyof HarddelRow],
									).map((hd) => (
										<Table.Row key={hd.name}>
											<Table.Cell className="PerfAnalytics__mono">{hd.name}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{hd.hard_delete_ms}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{hd.hard_delete_max_ms}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{hd.destroy_ms}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{hd.hard_deletes}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{hd.failures}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{hd.qdels}</Table.Cell>
										</Table.Row>
									))}
								</Table>
							)}

							{subTab === 'snapshots' && (
								<>
									<Table className="PerfAnalytics__table">
										<Table.Row header>
											<SortableCell label="ID" sortKey="id" sort={sorts.snap} defaultDir="asc" onSort={onSort('snap')} />
											<SortableCell label="Время" sortKey="recorded_at" sort={sorts.snap} defaultDir="asc" onSort={onSort('snap')} />
											<SortableCell label="Тип" sortKey="trigger_type" sort={sorts.snap} defaultDir="asc" onSort={onSort('snap')} />
											<SortableCell label="Игроки" sortKey="players" sort={sorts.snap} onSort={onSort('snap')} />
											<SortableCell label="TD %" sortKey="td" sort={sorts.snap} onSort={onSort('snap')} />
											<SortableCell label="Drift ds" sortKey="drift_delta_ds" sort={sorts.snap} onSort={onSort('snap')} />
											<SortableCell label="MC ms" sortKey="mc_total_ms" sort={sorts.snap} onSort={onSort('snap')} />
											<SortableCell label="SendMaps" sortKey="sendmaps_ms" sort={sorts.snap} onSort={onSort('snap')} />
											<SortableCell label="Unacc." sortKey="unaccounted_ms" sort={sorts.snap} onSort={onSort('snap')} />
											<SortableCell label="Проки" sortKey="procs_ingested" sort={sorts.snap} onSort={onSort('snap')} />
										</Table.Row>
										{sortByKey(roundDetail.snapshots, sorts.snap, (s: SnapshotPoint, k) =>
											k === 'procs_ingested' ? (s.procs_ingested ? 1 : 0) : (s[k as keyof SnapshotPoint] as number | string),
										)
											.slice(0, showAllRows ? undefined : 50)
											.map((s) => (
												<Table.Row
													key={s.id}
													className={`PerfAnalytics__tableRow--clickable ${snapshotDetail?.id === s.id ? 'PerfAnalytics__tableRow--selected' : ''}`}
													onClick={() => onLoadSnapshot(s.id)}
												>
													<Table.Cell className="PerfAnalytics__num">#{s.id}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{s.recorded_at}</Table.Cell>
													<Table.Cell>{triggerLabel(s.trigger_type)}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{s.players}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{s.td}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{s.drift_delta_ds}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{s.mc_total_ms}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{s.sendmaps_ms}</Table.Cell>
													<Table.Cell className="PerfAnalytics__num">{s.unaccounted_ms}</Table.Cell>
													<Table.Cell>{s.procs_ingested ? 'OK' : '—'}</Table.Cell>
												</Table.Row>
											))}
									</Table>
									{roundDetail.snapshots.length > 50 && (
										<Box mt={0.75}>
											<Button onClick={() => setShowAllRows(!showAllRows)}>
												{showAllRows ? 'Свернуть до 50' : `Показать все (${roundDetail.snapshots.length})`}
											</Button>
										</Box>
									)}
								</>
							)}

							{subTab === 'events' && (
								<>
									<Table className="PerfAnalytics__table">
										<Table.Row header>
											<SortableCell label="Время" sortKey="recorded_at" sort={sorts.event} defaultDir="asc" onSort={onSort('event')} />
											<SortableCell label="Категория" sortKey="category" sort={sorts.event} defaultDir="asc" onSort={onSort('event')} />
											<SortableCell label="Событие" sortKey="label" sort={sorts.event} defaultDir="asc" onSort={onSort('event')} />
											<Table.Cell>Детали</Table.Cell>
										</Table.Row>
										{sortByKey(
											roundDetail.events,
											sorts.event,
											(ev: PerfEventRow, k) => ev[k as keyof PerfEventRow],
										)
											.slice(0, showAllRows ? undefined : 50)
											.map((ev) => (
												<Table.Row key={ev.id}>
													<Table.Cell className="PerfAnalytics__num">{ev.recorded_at}</Table.Cell>
													<Table.Cell>{ev.category}</Table.Cell>
													<Table.Cell className="PerfAnalytics__mono">{ev.label}</Table.Cell>
													<Table.Cell>{ev.details || '—'}</Table.Cell>
												</Table.Row>
											))}
									</Table>
									{roundDetail.events.length > 50 && (
										<Box mt={0.75}>
											<Button onClick={() => setShowAllRows(!showAllRows)}>
												{showAllRows ? 'Свернуть до 50' : `Показать все (${roundDetail.events.length})`}
											</Button>
										</Box>
									)}
								</>
							)}
						</Section>
					</Stack.Item>
				</>
			)}
		</Stack>
	);
}
