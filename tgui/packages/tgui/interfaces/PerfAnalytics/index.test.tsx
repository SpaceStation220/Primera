import { afterEach, expect, it, setSystemTime, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';
import fixture from 'tgui-dev-server/preview/fixtures/perf-analytics.json';

import * as actions from '../../events/act';
import { gameDataAtom, resetStore, store } from '../../events/store';
import { PerfAnalytics } from './index';
import {
	buildAiDiagnosticPack,
	buildCommitsMarkdown,
	buildRoundMarkdown,
} from './markdown';

afterEach(resetStore);

function loadFixture(
	tab: 'trends' | 'round' | 'culprits' | 'commits' = 'trends',
	overrides: Record<string, unknown> = {},
) {
	store.set(gameDataAtom, {
		...fixture.static_data,
		...fixture.data,
		active_tab: tab,
		...overrides,
	});
}

it('renders trends tab and dispatches load_trends and load_round actions', () => {
	const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
	try {
		loadFixture('trends');
		render(<PerfAnalytics />);

		expect(
			screen.getByText('Динамика по раундам (клик по точке открывает раунд)'),
		).toBeTruthy();
		const roundCells = screen.getAllByText('#4510');
		expect(roundCells.length).toBeGreaterThan(0);

		fireEvent.click(screen.getByText('Применить'));
		expect(sendAct).toHaveBeenCalledWith(
			'load_trends',
			expect.objectContaining({
				map_name: 'all',
				player_bucket: 'all',
				clean_only: 0,
			}),
		);

		fireEvent.click(roundCells[roundCells.length - 1]);
		expect(sendAct).toHaveBeenCalledWith('load_round', { round_id: 4510 });
	} finally {
		sendAct.mockRestore();
	}
});

it('does not render numeric zero when DM passes 0 for loading, error, or current_round_id', () => {
	loadFixture('round', {
		loading: 0,
		error: 0,
		last_updated_at: '04:56:48',
		current_round_id: 0,
		trends: [],
	});
	const { container } = render(<PerfAnalytics />);

	expect(screen.getByText('Обновить')).toBeTruthy();
	expect(screen.queryByText('Справочник')).toBeNull();
	expect(container.textContent).not.toContain('04:56:480');
	expect(screen.getByText('04:56:48').parentElement?.textContent).toBe(
		'DB OK04:56:48ОбновитьОтчётДля ИИ',
	);
	expect(screen.getByText('Текущий раунд')).toBeTruthy();
});

it('triggers quick access buttons for today, spikes, and current round', () => {
	const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
	try {
		setSystemTime(new Date(2026, 11, 15, 12));
		loadFixture('trends', { current_round_id: 67 });
		render(<PerfAnalytics />);

		fireEvent.click(screen.getByText('За сегодня'));
		expect(sendAct).toHaveBeenCalledTimes(1);
		expect(sendAct).toHaveBeenCalledWith(
			'load_trends',
			expect.objectContaining({
				date_from: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/),
				date_to: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/),
			}),
		);

		fireEvent.click(screen.getByText('Резкие лаги'));
		expect(sendAct).toHaveBeenCalledTimes(2);
		expect(sendAct).toHaveBeenCalledWith(
			'load_culprits',
			expect.objectContaining({
				kind: 'spikes',
				date_from: '2026-12-15',
				date_to: '2026-12-15',
			}),
		);

		fireEvent.click(screen.getByText('Сейчас'));
		expect(sendAct).toHaveBeenCalledTimes(3);
		expect(sendAct).toHaveBeenCalledWith('load_round', { round_id: 67 });
	} finally {
		setSystemTime();
		sendAct.mockRestore();
	}
});

it('uses the week preset for culprits until an explicit period is chosen', () => {
	const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
	try {
		setSystemTime(new Date(2026, 11, 15, 12));
		loadFixture('trends', { culprits: [] });
		render(<PerfAnalytics />);

		fireEvent.click(screen.getByText('Топ подсистем'));
		expect(sendAct).toHaveBeenLastCalledWith(
			'load_culprits',
			expect.objectContaining({ kind: 'subsystems', date_from: '2026-12-08' }),
		);

		fireEvent.click(screen.getByText('10 раундов'));
		fireEvent.click(screen.getByText('Функции (проки)'));
		expect(sendAct).toHaveBeenLastCalledWith(
			'load_culprits',
			expect.objectContaining({ kind: 'procs', date_from: null, round_limit: 10 }),
		);

		fireEvent.click(screen.getByText('Фильтры'));
		fireEvent.change(screen.getByPlaceholderText('Раунд от'), {
			target: { value: '4480' },
		});
		fireEvent.click(screen.getByText('Резкие лаги'));
		expect(sendAct).toHaveBeenLastCalledWith(
			'load_culprits',
			expect.objectContaining({ round_from: '4480', date_from: null, round_limit: null }),
		);
	} finally {
		setSystemTime();
		sendAct.mockRestore();
	}
});

it('renders round deep-dive and loads snapshot details on row click', () => {
	const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
	try {
		loadFixture('round');
		render(<PerfAnalytics />);

		expect(screen.getByText('Раунд #4510 — BoxStation')).toBeTruthy();
		expect(screen.getByText('Срез #9002 (2026-12-14 20:54:12 · SPIKE)')).toBeTruthy();

		fireEvent.click(screen.getByText('Срезы (2)'));
		fireEvent.click(screen.getByText('#9001'));
		expect(sendAct).toHaveBeenCalledWith('load_snapshot', { snapshot_id: 9001 });
	} finally {
		sendAct.mockRestore();
	}
});

it('sorts round subsystem rows when clicking column headers', () => {
	loadFixture('round');
	const { container } = render(<PerfAnalytics />);

	const getFirstRoundSubsystemName = () => {
		const tables = container.querySelectorAll('table');
		const roundTable = tables[tables.length - 1];
		const bodyRow = roundTable?.querySelectorAll('tr')[1];
		return bodyRow?.querySelector('td')?.textContent;
	};

	expect(getFirstRoundSubsystemName()).toBe('Atmospherics');

	fireEvent.click(screen.getByText('Avg Cost ms ▼'));
	expect(getFirstRoundSubsystemName()).toBe('Mobs');
});

it('renders culprits and commits tabs with commit compare and testmerge A/B', () => {
	const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
	try {
		loadFixture('culprits');
		const view = render(<PerfAnalytics />);
		expect(screen.getByText('/datum/gas_mixture/proc/react')).toBeTruthy();

		loadFixture('commits');
		view.rerender(<PerfAnalytics />);

		expect(screen.getByText('История версий (2)')).toBeTruthy();
		expect(screen.getByText('Влияние тестмержей (TM A/B) (1)')).toBeTruthy();
		expect(screen.getByText('Atmos pipe network cache')).toBeTruthy();

		const compareButtons = screen.getAllByText('Сравнить');
		fireEvent.click(compareButtons[compareButtons.length - 1]);
		expect(sendAct).toHaveBeenCalledWith(
			'compare_commits',
			expect.objectContaining({
				commit_a: '2222222bbbbbbb2222222bbbbbbb2222222bbbbb',
				commit_b: '1111111aaaaaaa1111111aaaaaaa1111111aaaaa',
			}),
		);
	} finally {
		sendAct.mockRestore();
	}
});

it('caps commit dropdowns at 20 items and filters commit history by SHA', () => {
	const manyCommits = Array.from({ length: 30 }, (_, idx) => {
		const prefix = String(idx).padStart(7, 'a');
		return {
			commit: `${prefix}000000000000000000000000000000000`,
			last_seen: '2026-12-15 04:00',
			rounds: idx + 1,
		};
	});
	loadFixture('commits', { commits: manyCommits });
	const { container } = render(<PerfAnalytics />);

	expect(
		screen.getByText(
			/В выпадающих списках показаны последние 20 из 32 коммитов/,
		),
	).toBeTruthy();

	const shaInput = screen.getByPlaceholderText('Фильтр SHA...');
	fireEvent.change(shaInput, { target: { value: '1111111' } });
	expect(screen.getByText('История версий (1)')).toBeTruthy();
	const historyTable = container.querySelector('table');
	expect(historyTable?.textContent).toContain('1111111');
	expect(historyTable?.textContent).not.toContain('2222222');
});

it('builds markdown reports for rounds and commits', () => {
	const roundMd = buildRoundMarkdown(
		fixture.data.round_detail as any,
		fixture.data.snapshot_detail as any,
	);
	expect(roundMd).toContain('### Round #4510 Performance Report');
	expect(roundMd).toContain('/datum/gas_mixture/proc/react');
	expect(roundMd).toContain('Выбранный срез #9002');

	const commitsMd = buildCommitsMarkdown(
		fixture.data.commits_summary as any,
		fixture.data.commit_compare as any,
		fixture.data.testmerges_ab as any,
	);
	expect(commitsMd).toContain('### Commits & Testmerge A/B Report');
	expect(commitsMd).toContain('#9104 Atmos pipe network cache');
});

it('renders SendMaps breakdown in RoundTab and supports AI diagnostic pack export', () => {
	loadFixture('round');
	const { container } = render(<PerfAnalytics />);

	expect(screen.getByText('Подфазы SendMaps в срезе (2)')).toBeTruthy();
	expect(screen.getByText('SendMaps (3)')).toBeTruthy();

	fireEvent.click(screen.getByText('SendMaps (3)'));
	expect(
		container.textContent?.includes('SendMaps: Per client: Map data: Look for movable changes'),
	).toBe(true);

	fireEvent.click(screen.getByText('Для ИИ'));
	expect(screen.getByText('Пакет для ИИ-агента (все загруженные данные)')).toBeTruthy();
	const exportBox = container.querySelector('.PerfAnalytics__markdownBox');
	expect(exportBox?.textContent).toContain('# BYOND/SS13 Performance Diagnostic Pack');
	expect(exportBox?.textContent).toContain('## Auto-Diagnosis Flags');
	expect(exportBox?.textContent).toContain('### SendMaps Phases');
	expect(exportBox?.textContent).toContain('### Snapshot SendMaps');
	expect(exportBox?.textContent).toContain('## Commits & Testmerge A/B');

	const roundMd = buildRoundMarkdown(
		fixture.data.round_detail as any,
		fixture.data.snapshot_detail as any,
	);
	expect(roundMd).toContain('#### Top-10 подфаз SendMaps');
	expect(roundMd).toContain('SendMaps: Per client: Map data: Send changed turfs');

	const pack = buildAiDiagnosticPack({
		activeTab: 'round',
		filters: {
			round_from: '',
			round_to: '',
			date_from: '',
			date_to: '',
			map_name: 'all',
			player_bucket: 'all',
			clean_only: false,
			limit: '60',
		},
		currentRoundId: 4512,
		trends: fixture.data.trends as any,
		roundDetail: fixture.data.round_detail as any,
		snapshotDetail: fixture.data.snapshot_detail as any,
		culprits: fixture.data.culprits as any,
		culpritsKind: 'procs',
		commitsSummary: fixture.data.commits_summary as any,
		commitCompare: fixture.data.commit_compare as any,
		testmergesAb: fixture.data.testmerges_ab as any,
	});
	expect(pack).toContain('HIGH_TD');
	expect(pack).toContain('HARDDEL_HOTSPOT');
});
