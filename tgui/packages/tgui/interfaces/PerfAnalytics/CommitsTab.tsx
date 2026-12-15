import { useMemo, useState } from 'react';
import { Box, Button, Dropdown, Input, Section, Stack, Table, Tabs } from 'tgui-core/components';

import { LineChart } from './LineChart';
import {
	DeltaBadge,
	FilterBar,
	type SortDir,
	type SortState,
	SortableCell,
	sortByKey,
	toggleSort,
} from './shared';
import type {
	CatalogCommit,
	ChartPoint,
	ChartSeries,
	CommitCompareResult,
	CommitDiffRow,
	CommitSummaryRow,
	FilterState,
	TestmergeABRow,
} from './types';

const COMMIT_SERIES: ChartSeries[] = [
	{ key: 'avg_tidi', label: 'TD %', colorVar: 'var(--color-bad)', unit: '%', defaultVisible: true },
	{ key: 'avg_mc_ms', label: 'MC', colorVar: 'var(--color-primary)', unit: 'ms', defaultVisible: true },
	{ key: 'avg_sendmaps_ms', label: 'SendMaps', colorVar: 'var(--color-orange)', unit: 'ms', defaultVisible: true },
	{ key: 'avg_air_ms', label: 'Air', colorVar: 'var(--color-teal)', unit: 'ms', defaultVisible: false },
	{ key: 'avg_unaccounted_ms', label: 'Unaccounted', colorVar: 'hsl(from var(--color-violet) h s 74%)', unit: 'ms', defaultVisible: false },
	{ key: 'avg_init_ms', label: 'Init', colorVar: 'var(--color-average)', unit: 'ms', defaultVisible: false },
];

type CompareSubTab = 'subsystems' | 'procs' | 'harddels';

const MAX_DROPDOWN_COMMITS = 20;
const MAX_COMMIT_ROWS = 50;

export function CommitsTab(props: {
	commitsSummary: CommitSummaryRow[];
	commitCompare: CommitCompareResult | null;
	testmergesAb: TestmergeABRow[];
	catalogCommits: CatalogCommit[];
	filters: FilterState;
	maps: string[];
	loading: boolean;
	onFiltersChange: (next: FilterState) => void;
	onLoadCommits: (overrideFilters?: FilterState) => void;
	onCompareCommits: (commitA: string, commitB: string) => void;
	onLoadTestmerges: () => void;
}) {
	const {
		commitsSummary,
		commitCompare,
		testmergesAb,
		catalogCommits,
		filters,
		maps,
		loading,
		onFiltersChange,
		onLoadCommits,
		onCompareCommits,
		onLoadTestmerges,
	} = props;

	const commitOptions = useMemo(() => {
		const seen = new Set<string>();
		const list: string[] = [];
		for (const c of catalogCommits) {
			if (c.commit && !seen.has(c.commit)) {
				seen.add(c.commit);
				list.push(c.commit);
			}
		}
		for (const c of [...commitsSummary].reverse()) {
			if (c.commit && !seen.has(c.commit)) {
				seen.add(c.commit);
				list.push(c.commit);
			}
		}
		return list;
	}, [catalogCommits, commitsSummary]);

	const [commitA, setCommitA] = useState<string>(() => commitOptions[1] || commitOptions[0] || '');
	const [commitB, setCommitB] = useState<string>(() => commitOptions[0] || '');
	const [compareTab, setCompareTab] = useState<CompareSubTab>('procs');
	const [commitQuery, setCommitQuery] = useState<string>('');
	const [showAllCommits, setShowAllCommits] = useState<boolean>(false);
	const [commitSort, setCommitSort] = useState<SortState>({ key: 'last_seen', dir: 'desc' });
	const [compareSort, setCompareSort] = useState<SortState>({ key: 'delta_ms', dir: 'desc' });
	const [tmSort, setTmSort] = useState<SortState>({ key: 'pr_number', dir: 'desc' });

	const onSortCommits = (key: string, defDir?: SortDir) =>
		setCommitSort((prev) => toggleSort(prev, key, defDir));
	const onSortCompare = (key: string, defDir?: SortDir) =>
		setCompareSort((prev) => toggleSort(prev, key, defDir));
	const onSortTm = (key: string, defDir?: SortDir) =>
		setTmSort((prev) => toggleSort(prev, key, defDir));

	const normalizedQuery = commitQuery.trim().toLowerCase();

	const filteredCommitOptions = useMemo(
		() =>
			normalizedQuery
				? commitOptions.filter((sha) => sha.toLowerCase().includes(normalizedQuery))
				: commitOptions,
		[commitOptions, normalizedQuery],
	);

	const dropdownCommitsA = useMemo(() => {
		const base = filteredCommitOptions.slice(0, MAX_DROPDOWN_COMMITS);
		if (commitA && !base.includes(commitA)) {
			return [commitA, ...base.slice(0, MAX_DROPDOWN_COMMITS - 1)];
		}
		return base;
	}, [filteredCommitOptions, commitA]);

	const dropdownCommitsB = useMemo(() => {
		const base = filteredCommitOptions.slice(0, MAX_DROPDOWN_COMMITS);
		if (commitB && !base.includes(commitB)) {
			return [commitB, ...base.slice(0, MAX_DROPDOWN_COMMITS - 1)];
		}
		return base;
	}, [filteredCommitOptions, commitB]);

	const chartPoints = useMemo<ChartPoint[]>(
		() =>
			commitsSummary.map((c) => ({
				xLabel: c.commit.slice(0, 7),
				subLabel: `${c.last_seen} | раундов: ${c.rounds} | онлайн: ${c.avg_players}`,
				values: {
					avg_tidi: c.avg_tidi,
					avg_mc_ms: c.avg_mc_ms,
					avg_sendmaps_ms: c.avg_sendmaps_ms,
					avg_air_ms: c.avg_air_ms,
					avg_unaccounted_ms: c.avg_unaccounted_ms,
					avg_init_ms: c.avg_init_ms,
				},
			})),
		[commitsSummary],
	);

	const newestFirstCommits = useMemo(() => {
		const base = normalizedQuery
			? commitsSummary.filter((c) => c.commit.toLowerCase().includes(normalizedQuery))
			: commitsSummary;
		return sortByKey(base, commitSort, (c: CommitSummaryRow, k) => c[k as keyof CommitSummaryRow]);
	}, [commitsSummary, normalizedQuery, commitSort]);

	const visibleCommits = useMemo(
		() => (showAllCommits ? newestFirstCommits : newestFirstCommits.slice(0, MAX_COMMIT_ROWS)),
		[newestFirstCommits, showAllCommits],
	);

	const formatCommitLabel = (sha: string): string => {
		if (!sha) {
			return 'Выберите коммит';
		}
		const match = catalogCommits.find((c) => c.commit === sha);
		if (!match) {
			return sha.slice(0, 7);
		}
		const shortDate = match.last_seen ? match.last_seen.slice(5, 10).replace('-', '.') : '';
		return shortDate
			? `${sha.slice(0, 7)} · ${shortDate} (${match.rounds}r)`
			: `${sha.slice(0, 7)} (${match.rounds}r)`;
	};

	const dropdownLabelsA = useMemo(
		() => dropdownCommitsA.map((sha) => formatCommitLabel(sha)),
		[dropdownCommitsA, catalogCommits],
	);

	const dropdownLabelsB = useMemo(
		() => dropdownCommitsB.map((sha) => formatCommitLabel(sha)),
		[dropdownCommitsB, catalogCommits],
	);

	return (
		<Stack vertical g={1}>
			<Stack.Item>
				<Section
					title="Обновления кода (по умолчанию без TM)"
					buttons={
						<Button icon="flask" disabled={loading} onClick={onLoadTestmerges}>
							Обновить TM A/B
						</Button>
					}
				>
					<FilterBar
						filters={filters}
						maps={maps}
						showRoundAndDates={false}
						showLimit={false}
						loading={loading}
						onChange={onFiltersChange}
						onApply={onLoadCommits}
					/>
				</Section>
			</Stack.Item>

			<Stack.Item>
				<LineChart
					title="Производительность по версиям (коммитам)"
					points={chartPoints}
					series={COMMIT_SERIES}
				/>
			</Stack.Item>

			<Stack.Item>
				<Section
					title={`История версий (${newestFirstCommits.length})`}
					buttons={
						<Input
							width="10em"
							placeholder="Фильтр SHA..."
							value={commitQuery}
							onChange={(val) => setCommitQuery(val)}
						/>
					}
				>
					{!newestFirstCommits.length ? (
						<Box color="label" p={1}>
							{normalizedQuery
								? 'Нет коммитов по фильтру SHA.'
								: 'Нет данных по коммитам. Нажмите «Применить».'}
						</Box>
					) : (
						<>
							<Table className="PerfAnalytics__table">
								<Table.Row header>
									<SortableCell label="Commit" sortKey="commit" sort={commitSort} defaultDir="asc" onSort={onSortCommits} />
									<SortableCell label="Раунды" sortKey="rounds" sort={commitSort} onSort={onSortCommits} />
									<SortableCell label="Онлайн" sortKey="avg_players" sort={commitSort} onSort={onSortCommits} />
									<SortableCell label="TD %" sortKey="avg_tidi" sort={commitSort} onSort={onSortCommits} />
									<SortableCell label="MC ms" sortKey="avg_mc_ms" sort={commitSort} onSort={onSortCommits} />
									<SortableCell label="SendMaps ms" sortKey="avg_sendmaps_ms" sort={commitSort} onSort={onSortCommits} />
									<SortableCell label="Init ms" sortKey="avg_init_ms" sort={commitSort} onSort={onSortCommits} />
									<SortableCell label="Спайки" sortKey="avg_spikes" sort={commitSort} onSort={onSortCommits} />
									<Table.Cell>Сравнить</Table.Cell>
								</Table.Row>
								{visibleCommits.map((c) => (
									<Table.Row key={c.commit}>
										<Table.Cell className="PerfAnalytics__mono">
											{c.commit.slice(0, 7)}
										</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{c.rounds}</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{c.avg_players}</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">
											{c.avg_tidi}% <DeltaBadge value={c.delta_tidi_pct} unit="%" />
										</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">
											{c.avg_mc_ms} <DeltaBadge value={c.delta_mc_pct} unit="%" />
										</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">
											{c.avg_sendmaps_ms} <DeltaBadge value={c.delta_sendmaps_pct} unit="%" />
										</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">
											{c.avg_init_ms} <DeltaBadge value={c.delta_init_pct} unit="%" />
										</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{c.avg_spikes}</Table.Cell>
										<Table.Cell>
											<Button
												mr={0.5}
												selected={commitA === c.commit}
												color={commitA === c.commit ? 'good' : undefined}
												onClick={() => setCommitA(c.commit)}
											>
												A
											</Button>
											<Button
												selected={commitB === c.commit}
												color={commitB === c.commit ? 'average' : undefined}
												onClick={() => setCommitB(c.commit)}
											>
												B
											</Button>
										</Table.Cell>
									</Table.Row>
								))}
							</Table>
							{newestFirstCommits.length > MAX_COMMIT_ROWS && (
								<Box mt={0.75}>
									<Button onClick={() => setShowAllCommits(!showAllCommits)}>
										{showAllCommits
											? `Свернуть до ${MAX_COMMIT_ROWS}`
											: `Показать все (${newestFirstCommits.length})`}
									</Button>
								</Box>
							)}
						</>
					)}
				</Section>
			</Stack.Item>

			<Stack.Item>
				<Section
					title="Сравнение обновлений: Commit A (было) vs Commit B (стало)"
					buttons={
						<Stack align="center" g={0.5}>
							<Stack.Item>
								<Dropdown
									width="14.5em"
									options={dropdownLabelsA}
									selected={formatCommitLabel(commitA)}
									displayText={formatCommitLabel(commitA)}
									onSelected={(label) => {
										const idx = dropdownLabelsA.indexOf(label);
										if (idx >= 0) {
											setCommitA(dropdownCommitsA[idx]);
										}
									}}
								/>
							</Stack.Item>
							<Stack.Item color="label">→</Stack.Item>
							<Stack.Item>
								<Dropdown
									width="14.5em"
									options={dropdownLabelsB}
									selected={formatCommitLabel(commitB)}
									displayText={formatCommitLabel(commitB)}
									onSelected={(label) => {
										const idx = dropdownLabelsB.indexOf(label);
										if (idx >= 0) {
											setCommitB(dropdownCommitsB[idx]);
										}
									}}
								/>
							</Stack.Item>
							<Stack.Item>
								<Button
									icon="balance-scale"
									color="good"
									disabled={loading || !commitA || !commitB}
									onClick={() => onCompareCommits(commitA, commitB)}
								>
									Сравнить
								</Button>
							</Stack.Item>
						</Stack>
					}
				>
					{filteredCommitOptions.length > MAX_DROPDOWN_COMMITS && (
						<Box color="label" mb={0.75} fontSize={0.9}>
							В выпадающих списках показаны последние {MAX_DROPDOWN_COMMITS} из {filteredCommitOptions.length} коммитов. Для более старых используйте «Фильтр SHA...» или кнопки A/B в таблице выше.
						</Box>
					)}
					{!commitCompare ? (
						<Box color="label" p={1}>
							Выберите два коммита и нажмите «Сравнить».
						</Box>
					) : (
						<Stack vertical g={1}>
							<Stack.Item>
								<Table className="PerfAnalytics__table">
									<Table.Row header>
										<Table.Cell>Метрика</Table.Cell>
										<Table.Cell>
											A ({commitCompare.summary_a.commit.slice(0, 7)}, {commitCompare.summary_a.rounds}r)
										</Table.Cell>
										<Table.Cell>
											B ({commitCompare.summary_b.commit.slice(0, 7)}, {commitCompare.summary_b.rounds}r)
										</Table.Cell>
										<Table.Cell>Дельта</Table.Cell>
									</Table.Row>
									<Table.Row>
										<Table.Cell>Средний онлайн</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_a.avg_players}</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_b.avg_players}</Table.Cell>
										<Table.Cell>
											<DeltaBadge
												value={commitCompare.summary_b.avg_players - commitCompare.summary_a.avg_players}
												lowerIsBetter={false}
											/>
										</Table.Cell>
									</Table.Row>
									<Table.Row>
										<Table.Cell>TD %</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_a.avg_tidi}%</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_b.avg_tidi}%</Table.Cell>
										<Table.Cell>
											<DeltaBadge
												value={commitCompare.summary_b.avg_tidi - commitCompare.summary_a.avg_tidi}
												unit="%"
											/>
										</Table.Cell>
									</Table.Row>
									<Table.Row>
										<Table.Cell>MC ms</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_a.avg_mc_ms}</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_b.avg_mc_ms}</Table.Cell>
										<Table.Cell>
											<DeltaBadge
												value={commitCompare.summary_b.avg_mc_ms - commitCompare.summary_a.avg_mc_ms}
												unit=" ms"
											/>
										</Table.Cell>
									</Table.Row>
									<Table.Row>
										<Table.Cell>SendMaps ms</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_a.avg_sendmaps_ms}</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_b.avg_sendmaps_ms}</Table.Cell>
										<Table.Cell>
											<DeltaBadge
												value={commitCompare.summary_b.avg_sendmaps_ms - commitCompare.summary_a.avg_sendmaps_ms}
												unit=" ms"
											/>
										</Table.Cell>
									</Table.Row>
									<Table.Row>
										<Table.Cell>Init ms</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_a.avg_init_ms}</Table.Cell>
										<Table.Cell className="PerfAnalytics__num">{commitCompare.summary_b.avg_init_ms}</Table.Cell>
										<Table.Cell>
											<DeltaBadge
												value={commitCompare.summary_b.avg_init_ms - commitCompare.summary_a.avg_init_ms}
												unit=" ms"
											/>
										</Table.Cell>
									</Table.Row>
								</Table>
							</Stack.Item>

							<Stack.Item>
								<Tabs>
									<Tabs.Tab selected={compareTab === 'procs'} onClick={() => setCompareTab('procs')}>
										Проки ({commitCompare.procs.length})
									</Tabs.Tab>
									<Tabs.Tab selected={compareTab === 'subsystems'} onClick={() => setCompareTab('subsystems')}>
										Подсистемы ({commitCompare.subsystems.length})
									</Tabs.Tab>
									<Tabs.Tab selected={compareTab === 'harddels'} onClick={() => setCompareTab('harddels')}>
										Hard-Deletes ({commitCompare.harddels.length})
									</Tabs.Tab>
								</Tabs>
								<Table className="PerfAnalytics__table">
									<Table.Row header>
										<SortableCell label="Символ" sortKey="name" sort={compareSort} defaultDir="asc" onSort={onSortCompare} />
										<SortableCell label="A (ms)" sortKey="a_ms" sort={compareSort} onSort={onSortCompare} />
										<SortableCell label="B (ms)" sortKey="b_ms" sort={compareSort} onSort={onSortCompare} />
										<SortableCell label="Дельта (ms)" sortKey="delta_ms" sort={compareSort} onSort={onSortCompare} />
										<SortableCell label="%" sortKey="delta_pct" sort={compareSort} onSort={onSortCompare} />
									</Table.Row>
									{sortByKey(
										compareTab === 'procs'
											? commitCompare.procs
											: compareTab === 'subsystems'
												? commitCompare.subsystems
												: commitCompare.harddels,
										compareSort,
										(row: CommitDiffRow, k) => row[k as keyof CommitDiffRow],
									).map((row) => (
										<Table.Row key={row.name}>
											<Table.Cell className="PerfAnalytics__mono">{row.name}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{row.a_ms}</Table.Cell>
											<Table.Cell className="PerfAnalytics__num">{row.b_ms}</Table.Cell>
											<Table.Cell>
												<DeltaBadge value={row.delta_ms} unit=" ms" />
											</Table.Cell>
											<Table.Cell>
												<DeltaBadge value={row.delta_pct} unit="%" />
											</Table.Cell>
										</Table.Row>
									))}
								</Table>
							</Stack.Item>
						</Stack>
					)}
				</Section>
			</Stack.Item>

			<Stack.Item>
				<Section title={`Влияние тестмержей (TM A/B) (${testmergesAb.length})`}>
					{!testmergesAb.length ? (
						<Box color="label" p={1}>
							Нажмите «Обновить TM A/B», чтобы оценить влияние testmerge PR против чистого master.
						</Box>
					) : (
						<Table className="PerfAnalytics__table">
							<Table.Row header>
								<SortableCell label="PR" sortKey="pr_number" sort={tmSort} onSort={onSortTm} />
								<SortableCell label="Раунды (TM/Base)" sortKey="pr_rounds" sort={tmSort} onSort={onSortTm} />
								<SortableCell label="Онлайн (TM/Base)" sortKey="pr_avg_players" sort={tmSort} onSort={onSortTm} />
								<SortableCell label="TD Δ" sortKey="delta_tidi" sort={tmSort} onSort={onSortTm} />
								<SortableCell label="MC Δ" sortKey="delta_mc_ms" sort={tmSort} onSort={onSortTm} />
								<SortableCell label="SendMaps Δ" sortKey="delta_sendmaps_ms" sort={tmSort} onSort={onSortTm} />
								<SortableCell label="Init Δ" sortKey="delta_init_ms" sort={tmSort} onSort={onSortTm} />
								<SortableCell label="HardDel Δ" sortKey="delta_harddels" sort={tmSort} onSort={onSortTm} />
							</Table.Row>
							{sortByKey(
								testmergesAb,
								tmSort,
								(tm: TestmergeABRow, k) => tm[k as keyof TestmergeABRow],
							).map((tm) => (
								<Table.Row key={tm.pr_number}>
									<Table.Cell>
										<Box as="span" bold mr={0.5}>
											#{tm.pr_number}
										</Box>
										{tm.pr_title || ''}
									</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">
										{tm.pr_rounds} / {tm.base_rounds}
									</Table.Cell>
									<Table.Cell className="PerfAnalytics__num">
										{tm.pr_avg_players} / {tm.base_avg_players ?? 'n/a'}
									</Table.Cell>
									<Table.Cell>
										<DeltaBadge value={tm.delta_tidi} unit="%" />
									</Table.Cell>
									<Table.Cell>
										<DeltaBadge value={tm.delta_mc_ms} unit=" ms" />
									</Table.Cell>
									<Table.Cell>
										<DeltaBadge value={tm.delta_sendmaps_ms} unit=" ms" />
									</Table.Cell>
									<Table.Cell>
										<DeltaBadge value={tm.delta_init_ms} unit=" ms" />
									</Table.Cell>
									<Table.Cell>
										<DeltaBadge value={tm.delta_harddels} />
									</Table.Cell>
								</Table.Row>
							))}
						</Table>
					)}
				</Section>
			</Stack.Item>
		</Stack>
	);
}
