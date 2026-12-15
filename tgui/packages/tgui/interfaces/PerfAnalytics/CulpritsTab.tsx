import { useState } from 'react';
import { Box, Button, Section, Stack, Table } from 'tgui-core/components';

import {
	FilterBar,
	type SortDir,
	type SortState,
	SortableCell,
	sortByKey,
	toggleSort,
} from './shared';
import type {
	CulpritHarddelItem,
	CulpritItem,
	CulpritKind,
	CulpritProcItem,
	CulpritSpikeItem,
	CulpritSubsystemItem,
	FilterState,
} from './types';

const KIND_OPTIONS: { kind: CulpritKind; label: string; icon: string }[] = [
	{ kind: 'subsystems', label: 'Подсистемы', icon: 'cogs' },
	{ kind: 'procs', label: 'Функции (проки)', icon: 'code' },
	{ kind: 'harddels', label: 'Утечки (HardDel)', icon: 'trash' },
	{ kind: 'spikes', label: 'Резкие лаги (Спайки)', icon: 'bolt' },
];

const DEFAULT_SORTS: Record<CulpritKind, SortState> = {
	procs: { key: 'sum_self_ms', dir: 'desc' },
	subsystems: { key: 'avg_cost_ms', dir: 'desc' },
	harddels: { key: 'sum_hd_ms', dir: 'desc' },
	spikes: { key: 'drift_delta_ds', dir: 'desc' },
};

export function CulpritsTab(props: {
	culprits: CulpritItem[];
	kind: CulpritKind;
	dataKind: CulpritKind;
	filters: FilterState;
	maps: string[];
	loading: boolean;
	onKindChange: (kind: CulpritKind) => void;
	onFiltersChange: (next: FilterState) => void;
	onApply: (kindOverride?: CulpritKind, filtersOverride?: FilterState) => void;
	onOpenRound: (roundId: number) => void;
}) {
	const {
		culprits,
		kind,
		dataKind,
		filters,
		maps,
		loading,
		onKindChange,
		onFiltersChange,
		onApply,
		onOpenRound,
	} = props;

	const renderKind = dataKind;
	const [sorts, setSorts] = useState<Record<CulpritKind, SortState>>(DEFAULT_SORTS);
	const activeSort = sorts[renderKind];
	const onSort = (key: string, defaultDir?: SortDir) =>
		setSorts((prev) => ({
			...prev,
			[renderKind]: toggleSort(prev[renderKind], key, defaultDir),
		}));

	return (
		<Stack vertical g={1}>
			<Stack.Item>
				<Section
					title="Что тормозит сервер"
					buttons={
						<Stack g={0.5} wrap>
							{KIND_OPTIONS.map((opt) => (
								<Stack.Item key={opt.kind}>
									<Button
										icon={opt.icon}
										selected={kind === opt.kind}
										disabled={loading}
										onClick={() => {
											onKindChange(opt.kind);
											onApply(opt.kind);
										}}
									>
										{opt.label}
									</Button>
								</Stack.Item>
							))}
						</Stack>
					}
				>
					<FilterBar
						filters={filters}
						maps={maps}
						showLimit={false}
						loading={loading}
						onChange={onFiltersChange}
						onApply={(override) => onApply(undefined, override)}
					/>
				</Section>
			</Stack.Item>

			<Stack.Item>
				<Section title={`Результаты (${culprits.length})`}>
					{!culprits.length ? (
						<Box color="label" p={1}>
							{renderKind === 'procs'
								? 'Нет данных по прокам за выбранный период. Подробный разбор функций появляется после импорта JSON внешним скриптом (tools/perf_ingestor/ingest.py).'
								: 'Нет данных за выбранный период. Нажмите один из быстрых периодов выше («7 дней» или «Все (60)»).'}
						</Box>
					) : renderKind === 'procs' ? (
						<Table className="PerfAnalytics__table">
							<Table.Row header>
								<SortableCell label="Proc" sortKey="name" sort={activeSort} defaultDir="asc" onSort={onSort} />
								<SortableCell label="Sum Self ms" sortKey="sum_self_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Max Self ms" sortKey="max_self_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Sum Total ms" sortKey="sum_total_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Sum Over ms" sortKey="sum_over_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Calls" sortKey="sum_calls" sort={activeSort} onSort={onSort} />
								<SortableCell label="Раунды" sortKey="rounds" sort={activeSort} onSort={onSort} />
								<SortableCell label="Худший раунд" sortKey="worst_round_id" sort={activeSort} onSort={onSort} />
							</Table.Row>
							{sortByKey(
								culprits as CulpritProcItem[],
								activeSort,
								(item: CulpritProcItem, k) => item[k as keyof CulpritProcItem],
							).map((item, idx) => (
								<Table.Row key={`${item.name}-${idx}`}>
									<Table.Cell className="PerfAnalytics__mono">{item.name}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_self_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.max_self_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_total_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_over_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_calls}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.rounds}</Table.Cell>
									<Table.Cell>
										<Button onClick={() => onOpenRound(item.worst_round_id)}>
											#{item.worst_round_id}
										</Button>
									</Table.Cell>
								</Table.Row>
							))}
						</Table>
					) : renderKind === 'subsystems' ? (
						<Table className="PerfAnalytics__table">
							<Table.Row header>
								<SortableCell label="Подсистема" sortKey="name" sort={activeSort} defaultDir="asc" onSort={onSort} />
								<SortableCell label="Avg Cost ms" sortKey="avg_cost_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Max Cost ms" sortKey="max_cost_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Avg Init ms" sortKey="avg_init_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Sum Slept" sortKey="sum_slept" sort={activeSort} onSort={onSort} />
								<SortableCell label="Раунды" sortKey="rounds" sort={activeSort} onSort={onSort} />
								<SortableCell label="Худший раунд" sortKey="worst_round_id" sort={activeSort} onSort={onSort} />
							</Table.Row>
							{sortByKey(
								culprits as CulpritSubsystemItem[],
								activeSort,
								(item: CulpritSubsystemItem, k) => item[k as keyof CulpritSubsystemItem],
							).map((item, idx) => (
								<Table.Row key={`${item.name}-${idx}`}>
									<Table.Cell>{item.name}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.avg_cost_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.max_cost_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.avg_init_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_slept}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.rounds}</Table.Cell>
									<Table.Cell>
										<Button onClick={() => onOpenRound(item.worst_round_id)}>
											#{item.worst_round_id}
										</Button>
									</Table.Cell>
								</Table.Row>
							))}
						</Table>
					) : renderKind === 'harddels' ? (
						<Table className="PerfAnalytics__table">
							<Table.Row header>
								<SortableCell label="Typepath" sortKey="name" sort={activeSort} defaultDir="asc" onSort={onSort} />
								<SortableCell label="Sum HardDel ms" sortKey="sum_hd_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Max ms" sortKey="max_hd_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Destroy ms" sortKey="sum_destroy_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="HardDels" sortKey="sum_hds" sort={activeSort} onSort={onSort} />
								<SortableCell label="Failures" sortKey="sum_failures" sort={activeSort} onSort={onSort} />
								<SortableCell label="Раунды" sortKey="rounds" sort={activeSort} onSort={onSort} />
								<SortableCell label="Худший раунд" sortKey="worst_round_id" sort={activeSort} onSort={onSort} />
							</Table.Row>
							{sortByKey(
								culprits as CulpritHarddelItem[],
								activeSort,
								(item: CulpritHarddelItem, k) => item[k as keyof CulpritHarddelItem],
							).map((item, idx) => (
								<Table.Row key={`${item.name}-${idx}`}>
									<Table.Cell className="PerfAnalytics__mono">{item.name}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_hd_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.max_hd_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_destroy_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_hds}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sum_failures}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.rounds}</Table.Cell>
									<Table.Cell>
										<Button onClick={() => onOpenRound(item.worst_round_id)}>
											#{item.worst_round_id}
										</Button>
									</Table.Cell>
								</Table.Row>
							))}
						</Table>
					) : (
						<Table className="PerfAnalytics__table">
							<Table.Row header>
								<SortableCell label="Раунд" sortKey="round_id" sort={activeSort} onSort={onSort} />
								<SortableCell label="Карта" sortKey="map_name" sort={activeSort} defaultDir="asc" onSort={onSort} />
								<SortableCell label="Время" sortKey="recorded_at" sort={activeSort} onSort={onSort} />
								<SortableCell label="Drift ds" sortKey="drift_delta_ds" sort={activeSort} onSort={onSort} />
								<SortableCell label="TD %" sortKey="tidi" sort={activeSort} onSort={onSort} />
								<SortableCell label="MC ms" sortKey="mc_total_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="SendMaps" sortKey="sendmaps_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Air ms" sortKey="air_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Unacc." sortKey="unaccounted_ms" sort={activeSort} onSort={onSort} />
								<SortableCell label="Игроки" sortKey="players" sort={activeSort} onSort={onSort} />
							</Table.Row>
							{sortByKey(
								culprits as CulpritSpikeItem[],
								activeSort,
								(item: CulpritSpikeItem, k) => item[k as keyof CulpritSpikeItem],
							).map((item, idx) => (
								<Table.Row
									key={`${item.snapshot_id ?? 'spike'}-${idx}`}
									className="PerfAnalytics__tableRow--clickable"
									onClick={() => onOpenRound(item.round_id)}
								>
									<Table.Cell className="PerfAnalytics__num">#{item.round_id}</Table.Cell>
									<Table.Cell>{item.map_name || 'n/a'}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.recorded_at}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.drift_delta_ds}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.tidi}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.mc_total_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.sendmaps_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.air_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.unaccounted_ms}</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">{item.players}</Table.Cell>
								</Table.Row>
							))}
						</Table>
					)}
				</Section>
			</Stack.Item>
		</Stack>
	);
}
