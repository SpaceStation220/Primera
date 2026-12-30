import { useState } from 'react';
import { Box, Button, Dropdown, Input, Stack, Table, Tooltip } from 'tgui-core/components';

import type { FilterState, PlayerBucket } from './types';

export type SortDir = 'asc' | 'desc';

export type SortState = {
	key: string;
	dir: SortDir;
};

export function toggleSort(
	prev: SortState,
	key: string,
	defaultDir: SortDir = 'desc',
): SortState {
	if (prev.key === key) {
		return { key, dir: prev.dir === 'desc' ? 'asc' : 'desc' };
	}
	return { key, dir: defaultDir };
}

export function sortByKey<T>(
	rows: T[],
	sort: SortState,
	getValue: (row: T, key: string) => string | number | null | undefined,
): T[] {
	if (rows.length <= 1) {
		return rows;
	}
	const mult = sort.dir === 'asc' ? 1 : -1;
	return [...rows].sort((a, b) => {
		const va = getValue(a, sort.key);
		const vb = getValue(b, sort.key);
		const aNull = va === null || va === undefined;
		const bNull = vb === null || vb === undefined;
		if (aNull && bNull) {
			return 0;
		}
		if (aNull) {
			return 1;
		}
		if (bNull) {
			return -1;
		}
		if (typeof va === 'number' && typeof vb === 'number') {
			return (va - vb) * mult;
		}
		return String(va).localeCompare(String(vb)) * mult;
	});
}

export function SortableCell(props: {
	label: string;
	sortKey: string;
	sort: SortState;
	defaultDir?: SortDir;
	onSort: (key: string, defaultDir?: SortDir) => void;
}) {
	const { label, sortKey, sort, defaultDir = 'desc', onSort } = props;
	const active = sort.key === sortKey;
	const arrow = active ? (sort.dir === 'asc' ? ' ▲' : ' ▼') : '';
	return (
		<Table.Cell
			className={`PerfAnalytics__sortHeader${active ? ' PerfAnalytics__sortActive' : ''}`}
			onClick={() => onSort(sortKey, defaultDir)}
		>
			{label}
			{arrow}
		</Table.Cell>
	);
}

export function formatLocalDate(offsetDays = 0): string {
	const d = new Date();
	d.setDate(d.getDate() + offsetDays);
	const year = d.getFullYear();
	const month = String(d.getMonth() + 1).padStart(2, '0');
	const day = String(d.getDate()).padStart(2, '0');
	return `${year}-${month}-${day}`;
}

export function KpiCard(props: {
	label: string;
	value: string;
	sub?: string;
	color?: string;
	tooltip?: string;
}) {
	const { label, value, sub, color, tooltip } = props;
	const card = (
		<Box className="PerfAnalytics__kpiCard">
			<Box className="PerfAnalytics__kpiLabel">{label}</Box>
			<Box className="PerfAnalytics__kpiValue" color={color}>
				{value}
			</Box>
			{Boolean(sub) && <Box className="PerfAnalytics__kpiSub">{sub}</Box>}
		</Box>
	);
	return tooltip ? <Tooltip content={tooltip}>{card}</Tooltip> : card;
}

export function DeltaBadge(props: {
	value: number | null | undefined;
	unit?: string;
	lowerIsBetter?: boolean;
}) {
	const { value, unit = '', lowerIsBetter = true } = props;
	if (value === null || value === undefined) {
		return <span className="PerfAnalytics__badge PerfAnalytics__badge--neutral">n/a</span>;
	}
	const rounded = Number(value.toFixed(2));
	if (rounded === 0) {
		return <span className="PerfAnalytics__badge PerfAnalytics__badge--neutral">0{unit}</span>;
	}
	const isWorse = lowerIsBetter ? rounded > 0 : rounded < 0;
	const cls = isWorse ? 'PerfAnalytics__badge--bad' : 'PerfAnalytics__badge--good';
	const sign = rounded > 0 ? '+' : '';
	return (
		<span className={`PerfAnalytics__badge ${cls}`}>
			{sign}
			{rounded}
			{unit}
		</span>
	);
}

const BUCKET_OPTIONS: { value: PlayerBucket; label: string }[] = [
	{ value: 'all', label: 'Любой онлайн' },
	{ value: '0-40', label: '< 40 игроков' },
	{ value: '40-80', label: '40–80 игроков' },
	{ value: '80-120', label: '80–120 игроков' },
	{ value: '120+', label: '120+ игроков' },
];

export function FilterBar(props: {
	filters: FilterState;
	maps: string[];
	showRoundAndDates?: boolean;
	showLimit?: boolean;
	loading?: boolean;
	onChange: (next: FilterState) => void;
	onApply: (overrideFilters?: FilterState) => void;
}) {
	const {
		filters,
		maps,
		showRoundAndDates = true,
		showLimit = true,
		loading = false,
		onChange,
		onApply,
	} = props;

	const [expanded, setExpanded] = useState(false);

	const mapOptions = ['Все карты', ...maps];
	const selectedMapLabel =
		filters.map_name === 'all' ? 'Все карты' : filters.map_name;
	const selectedBucketLabel =
		BUCKET_OPTIONS.find((b) => b.value === filters.player_bucket)?.label ||
		'Любой онлайн';

	const activeCustomCount =
		(filters.map_name !== 'all' ? 1 : 0) +
		(filters.player_bucket !== 'all' ? 1 : 0) +
		(filters.clean_only ? 1 : 0) +
		(filters.round_from ? 1 : 0) +
		(filters.round_to ? 1 : 0) +
		(filters.date_from ? 1 : 0) +
		(filters.date_to ? 1 : 0);

	const applyPreset = (patch: Partial<FilterState>) => {
		const next: FilterState = {
			...filters,
			round_from: '',
			round_to: '',
			date_from: '',
			date_to: '',
			...patch,
		};
		onChange(next);
		onApply(next);
	};

	const today = formatLocalDate(0);
	const weekAgo = formatLocalDate(-7);
	const monthAgo = formatLocalDate(-30);

	return (
		<Stack vertical g={0.75}>
			<Stack.Item>
				<Stack align="center" wrap g={0.5}>
					{showRoundAndDates && (
						<>
							<Stack.Item>
								<Button
									disabled={loading}
									selected={!filters.date_from && !filters.date_to && filters.limit === '10'}
									onClick={() => applyPreset({ limit: '10' })}
								>
									10 раундов
								</Button>
							</Stack.Item>
							<Stack.Item>
								<Button
									disabled={loading}
									selected={!filters.date_from && !filters.date_to && filters.limit === '30'}
									onClick={() => applyPreset({ limit: '30' })}
								>
									30 раундов
								</Button>
							</Stack.Item>
							<Stack.Item>
								<Button
									disabled={loading}
									selected={filters.date_from === today && filters.date_to === today}
									onClick={() => applyPreset({ date_from: today, date_to: today, limit: '120' })}
								>
									Сегодня
								</Button>
							</Stack.Item>
							<Stack.Item>
								<Button
									disabled={loading}
									selected={filters.date_from === weekAgo && !filters.date_to}
									onClick={() => applyPreset({ date_from: weekAgo, limit: '200' })}
								>
									7 дней
								</Button>
							</Stack.Item>
							<Stack.Item>
								<Button
									disabled={loading}
									selected={filters.date_from === monthAgo && !filters.date_to}
									onClick={() => applyPreset({ date_from: monthAgo, limit: '200' })}
								>
									30 дней
								</Button>
							</Stack.Item>
							<Stack.Item>
								<Button
									disabled={loading}
									selected={!filters.date_from && !filters.date_to && !filters.round_from && !filters.round_to && filters.limit === '60'}
									onClick={() => applyPreset({ limit: '60' })}
								>
									Все (60)
								</Button>
							</Stack.Item>
						</>
					)}
					<Stack.Item>
						<Button
							icon="sliders-h"
							selected={expanded}
							onClick={() => setExpanded(!expanded)}
						>
							{activeCustomCount > 0 ? `Фильтры (${activeCustomCount})` : 'Фильтры'}
						</Button>
					</Stack.Item>
					<Stack.Item>
						<Button
							icon="filter"
							color="good"
							disabled={loading}
							onClick={() => onApply()}
						>
							Применить
						</Button>
					</Stack.Item>
				</Stack>
			</Stack.Item>

			{expanded && (
				<Stack.Item>
					<Box className="PerfAnalytics__filterPanel">
						<Stack align="center" wrap g={0.75}>
							{showRoundAndDates && (
								<>
									<Stack.Item>
										<Input
											width="6.5em"
											placeholder="Раунд от"
											value={filters.round_from}
											onChange={(val) => onChange({ ...filters, round_from: val })}
										/>
									</Stack.Item>
									<Stack.Item>
										<Input
											width="6.5em"
											placeholder="Раунд до"
											value={filters.round_to}
											onChange={(val) => onChange({ ...filters, round_to: val })}
										/>
									</Stack.Item>
									<Stack.Item>
										<Input
											width="10.2em"
											placeholder="От YYYY-MM-DD"
											value={filters.date_from}
											onChange={(val) => onChange({ ...filters, date_from: val })}
										/>
									</Stack.Item>
									<Stack.Item>
										<Input
											width="10.2em"
											placeholder="До YYYY-MM-DD"
											value={filters.date_to}
											onChange={(val) => onChange({ ...filters, date_to: val })}
										/>
									</Stack.Item>
								</>
							)}
							<Stack.Item>
								<Dropdown
									width="10.5em"
									options={mapOptions}
									selected={selectedMapLabel}
									displayText={selectedMapLabel}
									onSelected={(val) =>
										onChange({
											...filters,
											map_name: val === 'Все карты' ? 'all' : val,
										})
									}
								/>
							</Stack.Item>
							<Stack.Item>
								<Dropdown
									width="10.5em"
									options={BUCKET_OPTIONS.map((b) => b.label)}
									selected={selectedBucketLabel}
									displayText={selectedBucketLabel}
									onSelected={(label) => {
										const found = BUCKET_OPTIONS.find((b) => b.label === label);
										if (found) {
											onChange({ ...filters, player_bucket: found.value });
										}
									}}
								/>
							</Stack.Item>
							<Stack.Item>
								<Button.Checkbox
									checked={filters.clean_only}
									tooltip="Исключить раунды с тестовыми ПР (testmerges)"
									onClick={() =>
										onChange({ ...filters, clean_only: !filters.clean_only })
									}
								>
									Без тестмержей
								</Button.Checkbox>
							</Stack.Item>
							{showLimit && (
								<Stack.Item>
									<Input
										width="4.5em"
										placeholder="Лимит"
										value={filters.limit}
										onChange={(val) => onChange({ ...filters, limit: val })}
									/>
								</Stack.Item>
							)}
						</Stack>
					</Box>
				</Stack.Item>
			)}
		</Stack>
	);
}
