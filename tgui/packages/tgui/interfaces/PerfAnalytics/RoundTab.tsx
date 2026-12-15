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

const SNAPSHOT_SERIES: ChartSeries[] = [
	{ key: 'tidi', label: 'TD %', colorVar: 'var(--color-bad)', unit: '%', defaultVisible: true },
	{ key: 'mc_total_ms', label: 'MC', colorVar: 'var(--color-primary)', unit: 'ms', defaultVisible: true },
	{ key: 'sendmaps_ms', label: 'SendMaps', colorVar: 'var(--color-orange)', unit: 'ms', defaultVisible: true },
	{ key: 'air_ms', label: 'Air', colorVar: 'var(--color-teal)', unit: 'ms', defaultVisible: false },
	{ key: 'unaccounted_ms', label: 'Unaccounted', colorVar: 'hsl(from var(--color-violet) h s 74%)', unit: 'ms', defaultVisible: true },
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
	const [snapProcsSort, setSnapProcsSort] = useState<SortState>({ key: 'self_ms', dir: 'desc' });
	const [snapSsSort, setSnapSsSort] = useState<SortState>({ key: 'cost_ms', dir: 'desc' });
	const [snapSendmapsSort, setSnapSendmapsSort] = useState<SortState>({ key: 'self_ms', dir: 'desc' });
	const [ssSort, setSsSort] = useState<SortState>({ key: 'avg_cost_ms', dir: 'desc' });
	const [procSort, setProcSort] = useState<SortState>({ key: 'self_ms', dir: 'desc' });
	const [sendmapsSort, setSendmapsSort] = useState<SortState>({ key: 'self_ms', dir: 'desc' });
	const [hdSort, setHdSort] = useState<SortState>({ key: 'hard_delete_ms', dir: 'desc' });
	const [snapSort, setSnapSort] = useState<SortState>({ key: 'id', dir: 'asc' });
	const [eventSort, setEventSort] = useState<SortState>({ key: 'recorded_at', dir: 'asc' });

	const onSortSnapProcs = (key: string, defDir?: SortDir) =>
		setSnapProcsSort((prev) => toggleSort(prev, key, defDir));
	const onSortSnapSs = (key: string, defDir?: SortDir) =>
		setSnapSsSort((prev) => toggleSort(prev, key, defDir));
	const onSortSnapSendmaps = (key: string, defDir?: SortDir) =>
		setSnapSendmapsSort((prev) => toggleSort(prev, key, defDir));
	const onSortSs = (key: string, defDir?: SortDir) =>
		setSsSort((prev) => toggleSort(prev, key, defDir));
	const onSortProc = (key: string, defDir?: SortDir) =>
		setProcSort((prev) => toggleSort(prev, key, defDir));
	const onSortSendmaps = (key: string, defDir?: SortDir) =>
		setSendmapsSort((prev) => toggleSort(prev, key, defDir));
	const onSortHd = (key: string, defDir?: SortDir) =>
		setHdSort((prev) => toggleSort(prev, key, defDir));
	const onSortSnap = (key: string, defDir?: SortDir) =>
		setSnapSort((prev) => toggleSort(prev, key, defDir));
	const onSortEvent = (key: string, defDir?: SortDir) =>
		setEventSort((prev) => toggleSort(prev, key, defDir));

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
			subLabel: `${triggerLabel(s.trigger_type)} | t=${Math.round(s.round_time_ds / 600)}m | drift=${s.drift_delta_ds}ds | players=${s.players}`,
			values: {
				tidi: s.tidi,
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
												tooltip={`${r.started_at} · ${r.map_name || 'n/a'} · TD ${r.avg_tidi}%`}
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
									value={`${summary.avg_tidi}%`}
									sub={`Макс: ${summary.max_tidi}% | Спайки: ${summary.spike_count}`}
									color={summary.max_tidi > 40 ? 'bad' : summary.avg_tidi > 15 ? 'average' : 'good'}
								/>
								<KpiCard
									label="Логика (MC)"
									value={`${summary.avg_mc_ms} ms`}
									sub={`Сеть: ${summary.avg_sendmaps_ms} ms | Атмос: ${summary.avg_air_ms} ms`}
								/>
								<KpiCard
									label="Скрытая нагрузка"
									value={`${summary.avg_unaccounted_ms} ms`}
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
										TD: {snapshotDetail.tidi}% | Drift: {snapshotDetail.drift_delta_ds}ds | MC: {snapshotDetail.mc_total_ms}ms | Unacc: {snapshotDetail.unaccounted_ms}ms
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
													<SortableCell label="Proc" sortKey="name" sort={snapProcsSort} defaultDir="asc" onSort={onSortSnapProcs} />
													<SortableCell label="Self ms" sortKey="self_ms" sort={snapProcsSort} onSort={onSortSnapProcs} />
													<SortableCell label="Total ms" sortKey="total_ms" sort={snapProcsSort} onSort={onSortSnapProcs} />
													<SortableCell label="Calls" sortKey="calls" sort={snapProcsSort} onSort={onSortSnapProcs} />
												</Table.Row>
												{sortByKey(
													snapshotDetail.procs,
													snapProcsSort,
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
												<SortableCell label="Подсистема" sortKey="name" sort={snapSsSort} defaultDir="asc" onSort={onSortSnapSs} />
												<SortableCell label="Cost ms" sortKey="cost_ms" sort={snapSsSort} onSort={onSortSnapSs} />
												<SortableCell label="Usage %" sortKey="tick_usage" sort={snapSsSort} onSort={onSortSnapSs} />
												<SortableCell label="Overrun %" sortKey="tick_overrun" sort={snapSsSort} onSort={onSortSnapSs} />
												<SortableCell label="Slept" sortKey="slept_delta" sort={snapSsSort} onSort={onSortSnapSs} />
											</Table.Row>
											{sortByKey(
												snapshotDetail.subsystems,
												snapSsSort,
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
										<Table className="PerfAnalytics__table">
											<Table.Row header>
												<SortableCell label="Фаза SendMaps" sortKey="name" sort={snapSendmapsSort} defaultDir="asc" onSort={onSortSnapSendmaps} />
												<SortableCell label="Time ms" sortKey="self_ms" sort={snapSendmapsSort} onSort={onSortSnapSendmaps} />
												<SortableCell label="Calls" sortKey="calls" sort={snapSendmapsSort} onSort={onSortSnapSendmaps} />
											</Table.Row>
											{sortByKey(
												snapshotDetail.sendmaps || [],
												snapSendmapsSort,
												(p: ProcRow, k) => p[k as keyof ProcRow],
											)
												.slice(0, 15)
												.map((p) => (
													<Table.Row key={p.name}>
														<Table.Cell className="PerfAnalytics__mono">{p.name}</Table.Cell>
														<Table.Cell className="PerfAnalytics__num">{p.self_ms}</Table.Cell>
														<Table.Cell className="PerfAnalytics__num">{p.calls}</Table.Cell>
													</Table.Row>
												))}
										</Table>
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
									<Table className="PerfAnalytics__table">
										<Table.Row header>
											<SortableCell label="Фаза SendMaps" sortKey="name" sort={sendmapsSort} defaultDir="asc" onSort={onSortSendmaps} />
											<SortableCell label="Time ms" sortKey="self_ms" sort={sendmapsSort} onSort={onSortSendmaps} />
											<SortableCell label="Calls" sortKey="calls" sort={sendmapsSort} onSort={onSortSendmaps} />
										</Table.Row>
										{sortByKey(
											roundDetail.sendmaps || [],
											sendmapsSort,
											(p: ProcRow, k) => p[k as keyof ProcRow],
										).map((p) => (
											<Table.Row key={p.name}>
												<Table.Cell className="PerfAnalytics__mono">{p.name}</Table.Cell>
												<Table.Cell className="PerfAnalytics__num">{p.self_ms}</Table.Cell>
												<Table.Cell className="PerfAnalytics__num">{p.calls}</Table.Cell>
											</Table.Row>
										))}
									</Table>
								))}

							{(subTab === 'procs' || subTab === 'init_procs') && (
								<Table className="PerfAnalytics__table">
									<Table.Row header>
										<SortableCell label="Proc" sortKey="name" sort={procSort} defaultDir="asc" onSort={onSortProc} />
										<SortableCell label="Self ms" sortKey="self_ms" sort={procSort} onSort={onSortProc} />
										<SortableCell label="Total ms" sortKey="total_ms" sort={procSort} onSort={onSortProc} />
										<SortableCell label="Real ms" sortKey="real_ms" sort={procSort} onSort={onSortProc} />
										<SortableCell label="Over ms" sortKey="over_ms" sort={procSort} onSort={onSortProc} />
										<SortableCell label="Calls" sortKey="calls" sort={procSort} onSort={onSortProc} />
									</Table.Row>
									{sortByKey(
										subTab === 'procs' ? roundDetail.procs_round : roundDetail.procs_init,
										procSort,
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
											<SortableCell label="Подсистема" sortKey="name" sort={ssSort} defaultDir="asc" onSort={onSortSs} />
											<SortableCell label="Init ms" sortKey="init_ms" sort={ssSort} onSort={onSortSs} />
											<SortableCell label="Avg Cost ms" sortKey="avg_cost_ms" sort={ssSort} onSort={onSortSs} />
											<SortableCell label="Max Cost ms" sortKey="max_cost_ms" sort={ssSort} onSort={onSortSs} />
											<SortableCell label="Avg Usage %" sortKey="avg_tick_usage" sort={ssSort} onSort={onSortSs} />
											<SortableCell label="Max Overrun %" sortKey="max_tick_overrun" sort={ssSort} onSort={onSortSs} />
											<SortableCell label="Slept" sortKey="slept_total" sort={ssSort} onSort={onSortSs} />
											<SortableCell label="Fires" sortKey="fires_total" sort={ssSort} onSort={onSortSs} />
										</Table.Row>
										{(showAllRows
											? sortByKey(roundDetail.subsystems, ssSort, (ss: RoundSubsystemRow, k) => ss[k as keyof RoundSubsystemRow])
											: sortByKey(roundDetail.subsystems, ssSort, (ss: RoundSubsystemRow, k) => ss[k as keyof RoundSubsystemRow]).slice(0, 50)
										).map((ss) => (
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
										<SortableCell label="Typepath" sortKey="name" sort={hdSort} defaultDir="asc" onSort={onSortHd} />
										<SortableCell label="HardDel ms" sortKey="hard_delete_ms" sort={hdSort} onSort={onSortHd} />
										<SortableCell label="Max ms" sortKey="hard_delete_max_ms" sort={hdSort} onSort={onSortHd} />
										<SortableCell label="Destroy ms" sortKey="destroy_ms" sort={hdSort} onSort={onSortHd} />
										<SortableCell label="HardDels" sortKey="hard_deletes" sort={hdSort} onSort={onSortHd} />
										<SortableCell label="Failures" sortKey="failures" sort={hdSort} onSort={onSortHd} />
										<SortableCell label="QDELs" sortKey="qdels" sort={hdSort} onSort={onSortHd} />
									</Table.Row>
									{sortByKey(
										roundDetail.harddels,
										hdSort,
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
											<SortableCell label="ID" sortKey="id" sort={snapSort} defaultDir="asc" onSort={onSortSnap} />
											<SortableCell label="Время" sortKey="recorded_at" sort={snapSort} defaultDir="asc" onSort={onSortSnap} />
											<SortableCell label="Тип" sortKey="trigger_type" sort={snapSort} defaultDir="asc" onSort={onSortSnap} />
											<SortableCell label="Игроки" sortKey="players" sort={snapSort} onSort={onSortSnap} />
											<SortableCell label="TD %" sortKey="tidi" sort={snapSort} onSort={onSortSnap} />
											<SortableCell label="Drift ds" sortKey="drift_delta_ds" sort={snapSort} onSort={onSortSnap} />
											<SortableCell label="MC ms" sortKey="mc_total_ms" sort={snapSort} onSort={onSortSnap} />
											<SortableCell label="SendMaps" sortKey="sendmaps_ms" sort={snapSort} onSort={onSortSnap} />
											<SortableCell label="Unacc." sortKey="unaccounted_ms" sort={snapSort} onSort={onSortSnap} />
											<SortableCell label="Проки" sortKey="procs_ingested" sort={snapSort} onSort={onSortSnap} />
										</Table.Row>
										{(showAllRows
											? sortByKey(roundDetail.snapshots, snapSort, (s: SnapshotPoint, k) =>
													k === 'procs_ingested' ? (s.procs_ingested ? 1 : 0) : (s[k as keyof SnapshotPoint] as number | string),
												)
											: sortByKey(roundDetail.snapshots, snapSort, (s: SnapshotPoint, k) =>
													k === 'procs_ingested' ? (s.procs_ingested ? 1 : 0) : (s[k as keyof SnapshotPoint] as number | string),
												).slice(0, 50)
										).map((s) => (
											<Table.Row
												key={s.id}
												className={`PerfAnalytics__tableRow--clickable ${snapshotDetail?.id === s.id ? 'PerfAnalytics__tableRow--selected' : ''}`}
												onClick={() => onLoadSnapshot(s.id)}
											>
												<Table.Cell className="PerfAnalytics__num">#{s.id}</Table.Cell>
												<Table.Cell className="PerfAnalytics__num">{s.recorded_at}</Table.Cell>
												<Table.Cell>{triggerLabel(s.trigger_type)}</Table.Cell>
												<Table.Cell className="PerfAnalytics__num">{s.players}</Table.Cell>
												<Table.Cell className="PerfAnalytics__num">{s.tidi}</Table.Cell>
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
											<SortableCell label="Время" sortKey="recorded_at" sort={eventSort} defaultDir="asc" onSort={onSortEvent} />
											<SortableCell label="Категория" sortKey="category" sort={eventSort} defaultDir="asc" onSort={onSortEvent} />
											<SortableCell label="Событие" sortKey="label" sort={eventSort} defaultDir="asc" onSort={onSortEvent} />
											<Table.Cell>Детали</Table.Cell>
										</Table.Row>
										{(showAllRows
											? sortByKey(roundDetail.events, eventSort, (ev: PerfEventRow, k) => ev[k as keyof PerfEventRow])
											: sortByKey(roundDetail.events, eventSort, (ev: PerfEventRow, k) => ev[k as keyof PerfEventRow]).slice(0, 50)
										).map((ev) => (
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
