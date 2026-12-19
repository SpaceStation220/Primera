import { useMemo, useState } from 'react';
import { Box, Button, Section, Stack, Table } from 'tgui-core/components';

import { LineChart } from './LineChart';
import {
	FilterBar,
	KpiCard,
	type SortDir,
	type SortState,
	SortableCell,
	sortByKey,
	toggleSort,
} from './shared';
import type { ChartMarker, ChartPoint, ChartSeries, FilterState, RoundTrendPoint } from './types';

const TREND_SERIES: ChartSeries[] = [
	{ key: 'avg_td', label: 'TD %', colorVar: 'var(--color-bad)', unit: '%', defaultVisible: true },
	{ key: 'p95_td', label: 'Просадки TD', colorVar: 'var(--color-average)', unit: '%', defaultVisible: false },
	{ key: 'avg_mc_ms', label: 'MC', colorVar: 'var(--color-primary)', unit: 'ms/t', defaultVisible: true },
	{ key: 'avg_sendmaps_ms', label: 'SendMaps', colorVar: 'var(--color-orange)', unit: 'ms/t', defaultVisible: true },
	{ key: 'avg_air_ms', label: 'Air', colorVar: 'var(--color-teal)', unit: 'ms/t', defaultVisible: false },
	{ key: 'avg_unaccounted_ms', label: 'Unaccounted', colorVar: 'hsl(from var(--color-violet) h s 74%)', unit: 'ms/t', defaultVisible: true },
	{ key: 'init_total_ms', label: 'Init', colorVar: 'var(--color-average)', unit: 'ms', defaultVisible: false },
	{ key: 'avg_players', label: 'Игроки', colorVar: 'var(--color-good)', unit: '', defaultVisible: false },
];

export function TrendsTab(props: {
	trends: RoundTrendPoint[];
	filters: FilterState;
	maps: string[];
	loading: boolean;
	onFiltersChange: (next: FilterState) => void;
	onApply: (overrideFilters?: FilterState) => void;
	onOpenRound: (roundId: number) => void;
}) {
	const {
		trends,
		filters,
		maps,
		loading,
		onFiltersChange,
		onApply,
		onOpenRound,
	} = props;

	const kpis = useMemo(() => {
		if (!trends.length) {
			return null;
		}
		let totalWeight = 0;
		let sumTd = 0;
		let sumP95Td = 0;
		let sumMc = 0;
		let sumSendmaps = 0;
		let sumPlayers = 0;
		let maxTd = 0;
		let peakPlayers = 0;
		let totalSpikes = 0;
		for (const r of trends) {
			const w = Math.max(r.snapshot_count, 1);
			totalWeight += w;
			sumTd += r.avg_td * w;
			sumP95Td += (r.p95_td ?? 0) * w;
			sumMc += r.avg_mc_ms * w;
			sumSendmaps += r.avg_sendmaps_ms * w;
			sumPlayers += r.avg_players * w;
			if (r.max_td > maxTd) {
				maxTd = r.max_td;
			}
			if (r.peak_players > peakPlayers) {
				peakPlayers = r.peak_players;
			}
			totalSpikes += r.spike_count;
		}
		const denom = Math.max(totalWeight, 1);
		return {
			avgTd: sumTd / denom,
			p95Td: sumP95Td / denom,
			maxTd,
			avgMc: sumMc / denom,
			avgSendmaps: sumSendmaps / denom,
			avgPlayers: sumPlayers / denom,
			peakPlayers,
			totalSpikes,
		};
	}, [trends]);

	const { chartPoints, markers } = useMemo(() => {
		const pts: ChartPoint[] = [];
		const mrks: ChartMarker[] = [];
		let lastCommit: string | null = null;

		trends.forEach((r, idx) => {
			pts.push({
				id: r.round_id,
				xLabel: `#${r.round_id}`,
				subLabel: `${r.started_at} | ${r.map_name || 'n/a'} | ${r.master_commit ? r.master_commit.slice(0, 7) : 'no-sha'}${r.has_testmerges ? ` | TM:${r.testmerge_count}` : ''}`,
				values: {
					avg_td: r.avg_td,
					p95_td: r.p95_td ?? 0,
					avg_mc_ms: r.avg_mc_ms,
					avg_sendmaps_ms: r.avg_sendmaps_ms,
					avg_air_ms: r.avg_air_ms,
					avg_unaccounted_ms: r.avg_unaccounted_ms,
					init_total_ms: r.init_total_ms,
					avg_players: r.avg_players,
				},
			});
			if (r.master_commit && r.master_commit !== lastCommit) {
				if (lastCommit !== null) {
					mrks.push({
						index: idx,
						label: r.master_commit.slice(0, 7),
						colorVar: 'var(--color-label)',
					});
				}
				lastCommit = r.master_commit;
			}
		});
		return { chartPoints: pts, markers: mrks };
	}, [trends]);

	const [sort, setSort] = useState<SortState>({ key: 'round_id', dir: 'desc' });
	const [showAllRounds, setShowAllRounds] = useState(false);

	const onSort = (key: string, defaultDir?: SortDir) =>
		setSort((prev) => toggleSort(prev, key, defaultDir));

	const sortedRounds = useMemo(
		() =>
			sortByKey(trends, sort, (r: RoundTrendPoint, k) => {
				const v = r[k as keyof RoundTrendPoint];
				return typeof v === 'boolean' ? (v ? 1 : 0) : v;
			}),
		[trends, sort],
	);
	const visibleRounds = showAllRounds ? sortedRounds : sortedRounds.slice(0, 50);

	return (
		<Stack vertical g={1}>
			<Stack.Item>
				<Section title="Период и фильтры">
					<FilterBar
						filters={filters}
						maps={maps}
						loading={loading}
						onChange={onFiltersChange}
						onApply={onApply}
					/>
				</Section>
			</Stack.Item>

			{kpis && (
				<Stack.Item>
					<Box className="PerfAnalytics__kpiGrid">
						<KpiCard
							label="Раундов"
							value={String(trends.length)}
							sub={`Резких лагов: ${kpis.totalSpikes}`}
							tooltip="Количество раундов в выбранной выборке и суммарное число зафиксированных спайков."
						/>
						<KpiCard
							label="Лаги (TD)"
							value={`${kpis.avgTd.toFixed(1)}%`}
							sub={`В просадках: ${kpis.p95Td.toFixed(1)}% | Пик: ${kpis.maxTd.toFixed(1)}%`}
							color={kpis.p95Td > 35 || kpis.avgTd > 20 ? 'bad' : kpis.avgTd > 8 ? 'average' : 'good'}
							tooltip="Среднее замедление сервера; В просадках (P95) — уровень лагов в 5% худших моментов; Пик — максимальный одиночный замер. До 5% — отлично, просадки выше 35% — заметные лаги."
						/>
						<KpiCard
							label="Логика (MC)"
							value={`${kpis.avgMc.toFixed(1)} ms/t`}
							sub={`Сеть/карта: ${kpis.avgSendmaps.toFixed(1)} ms/t`}
							tooltip="Средняя потиковая нагрузка игровых подсистем (MC) и отправки карты игрокам (SendMaps) в миллисекундах на тик (бюджет 50 ms при 20 TPS)."
						/>
						<KpiCard
							label="Онлайн"
							value={kpis.avgPlayers.toFixed(1)}
							sub={`Пик: ${kpis.peakPlayers}`}
							tooltip="Среднее и максимальное число игроков в выборке."
						/>
					</Box>
				</Stack.Item>
			)}

			<Stack.Item>
				<LineChart
					title="Динамика по раундам (клик по точке открывает раунд)"
					points={chartPoints}
					series={TREND_SERIES}
					markers={markers}
					onSelectPoint={(pt) => {
						if (pt.id) {
							onOpenRound(pt.id);
						}
					}}
				/>
			</Stack.Item>

			<Stack.Item>
				<Section title={`Раунды (${trends.length})`}>
					{!sortedRounds.length ? (
						<Box color="label" p={1}>
							Нет записей за выбранный период. Выберите пресет выше («7 дней» или «Все (60)»).
						</Box>
					) : (
						<Table className="PerfAnalytics__table">
							<Table.Row header>
								<SortableCell label="Раунд" sortKey="round_id" sort={sort} onSort={onSort} />
								<SortableCell label="Начало" sortKey="started_at" sort={sort} onSort={onSort} />
								<SortableCell label="Карта" sortKey="map_name" sort={sort} defaultDir="asc" onSort={onSort} />
								<SortableCell label="Версия" sortKey="master_commit" sort={sort} defaultDir="asc" onSort={onSort} />
								<SortableCell label="Онлайн" sortKey="avg_players" sort={sort} onSort={onSort} />
								<SortableCell label="Лаги (ср. / прос. / пик)" sortKey="avg_td" sort={sort} onSort={onSort} />
								<SortableCell label="MC (ms/t)" sortKey="avg_mc_ms" sort={sort} onSort={onSort} />
								<SortableCell label="SendMaps (ms/t)" sortKey="avg_sendmaps_ms" sort={sort} onSort={onSort} />
								<SortableCell label="Скрытая (ms/t)" sortKey="avg_unaccounted_ms" sort={sort} onSort={onSort} />
								<SortableCell label="Запуск (Init)" sortKey="init_total_ms" sort={sort} onSort={onSort} />
								<SortableCell label="Спайки" sortKey="spike_count" sort={sort} onSort={onSort} />
								<Table.Cell />
							</Table.Row>
							{visibleRounds.map((r) => (
								<Table.Row
									key={r.round_id}
									className="PerfAnalytics__tableRow--clickable"
									onClick={() => onOpenRound(r.round_id)}
								>
									<Table.Cell className="PerfAnalytics__num">#{r.round_id}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{r.started_at}</Table.Cell>
									<Table.Cell>{r.map_name || 'n/a'}</Table.Cell>
									<Table.Cell className="PerfAnalytics__mono">
										{r.master_commit ? r.master_commit.slice(0, 7) : 'n/a'}
										{r.has_testmerges ? ` (+${r.testmerge_count} TM)` : ''}
									</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">
										{r.avg_players} / {r.peak_players}
									</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">
										{r.avg_td}% / {r.p95_td ?? 0}% / {r.max_td}%
									</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{r.avg_mc_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{r.avg_sendmaps_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{r.avg_unaccounted_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{r.init_total_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{r.spike_count}</Table.Cell>
									<Table.Cell>
										<Button
											icon="search"
											onClick={(e) => {
												e.stopPropagation();
												onOpenRound(r.round_id);
											}}
										>
											Открыть
										</Button>
									</Table.Cell>
								</Table.Row>
							))}
						</Table>
					)}
					{sortedRounds.length > 50 && (
						<Box mt={0.75}>
							<Button onClick={() => setShowAllRounds(!showAllRounds)}>
								{showAllRounds ? 'Свернуть до 50' : `Показать все (${sortedRounds.length})`}
							</Button>
						</Box>
					)}
				</Section>
			</Stack.Item>
		</Stack>
	);
}
