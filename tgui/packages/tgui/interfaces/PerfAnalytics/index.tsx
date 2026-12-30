import { useState } from 'react';
import {
	Box,
	Button,
	Icon,
	NoticeBox,
	Section,
	Stack,
	Tabs,
} from 'tgui-core/components';

import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { CommitsTab } from './CommitsTab';
import { CulpritsTab } from './CulpritsTab';
import {
	buildAiDiagnosticPack,
	buildCommitsMarkdown,
	buildCulpritsMarkdown,
	buildRoundMarkdown,
	buildTrendsMarkdown,
} from './markdown';
import { RoundTab } from './RoundTab';
import { formatLocalDate } from './shared';
import { TrendsTab } from './TrendsTab';
import type {
	CulpritKind,
	FilterState,
	PerfAnalyticsData,
	PerfAnalyticsStaticData,
	PerfTabId,
} from './types';

function toActionFilters(filters: FilterState) {
	return {
		round_from: filters.round_from || null,
		round_to: filters.round_to || null,
		date_from: filters.date_from || null,
		date_to: filters.date_to || null,
		map_name: filters.map_name,
		player_bucket: filters.player_bucket,
		clean_only: filters.clean_only ? 1 : 0,
		limit: filters.limit || 60,
	};
}

export function PerfAnalytics() {
	const { act, data } = useBackend<
		PerfAnalyticsData & PerfAnalyticsStaticData
	>();

	const {
		db_connected = true,
		analytics_enabled = true,
		current_round_id = null,
		maps = [],
		commits = [],
		loading = false,
		error = null,
		last_updated_at = null,
		active_tab = 'trends',
		trends = [],
		round_detail = null,
		snapshot_detail = null,
		culprits = [],
		culprits_kind = 'subsystems',
		commits_summary = [],
		commit_compare = null,
		testmerges_ab = [],
	} = data;

	const isDbConnected = Boolean(db_connected);
	const isAnalyticsEnabled = Boolean(analytics_enabled);
	const isLoading = Boolean(loading);

	const [filters, setFilters] = useState<FilterState>({
		round_from: '',
		round_to: '',
		date_from: '',
		date_to: '',
		map_name: 'all',
		player_bucket: 'all',
		clean_only: false,
		limit: '60',
	});

	const [commitFilters, setCommitFilters] = useState<FilterState>({
		round_from: '',
		round_to: '',
		date_from: '',
		date_to: '',
		map_name: 'all',
		player_bucket: 'all',
		clean_only: true,
		limit: '40',
	});

	const [culpritKind, setCulpritKind] = useState<CulpritKind>(
		culprits_kind || 'subsystems',
	);
	const [roundPreset, setRoundPreset] = useState(false);
	const [exportMode, setExportMode] = useState<'markdown' | 'ai'>('markdown');
	const [exportText, setExportText] = useState<string | null>(null);
	const [copyStatus, setCopyStatus] = useState<string | null>(null);
	const [tabOverride, setTabOverride] = useState<{
		fromBackend: PerfTabId;
		local: PerfTabId;
	} | null>(null);

	const currentTab =
		tabOverride && tabOverride.fromBackend === active_tab
			? tabOverride.local
			: active_tab;

	const loadFiltered = (
		tab: 'trends' | 'culprits',
		override?: FilterState,
		kind = culpritKind,
	) => {
		let next = override ?? filters;
		const hasRange =
			next.round_from || next.round_to || next.date_from || next.date_to;
		// FilterBar sends an override for presets. The initial limit of 60
		// alone does not mean the user chose the last 60 rounds.
		const byRounds = !hasRange && (!!override || roundPreset);
		setRoundPreset(byRounds);
		setTabOverride({ fromBackend: active_tab, local: tab });
		if (tab === 'trends') {
			act('load_trends', toActionFilters(next));
			return;
		}
		if (!hasRange && !byRounds) {
			next = { ...next, date_from: formatLocalDate(-7) };
			setFilters(next);
		}
		setCulpritKind(kind);
		act('load_culprits', {
			...toActionFilters(next),
			kind,
			round_limit: byRounds ? Number(next.limit) : null,
		});
	};

	const switchTab = (tab: PerfTabId) => {
		if (tab === 'culprits') {
			loadFiltered(tab);
			return;
		}
		setTabOverride({ fromBackend: active_tab, local: tab });
		if (tab === 'commits' && !commits_summary.length) {
			act('load_commits', toActionFilters(commitFilters));
		} else {
			act('set_tab', { tab });
		}
	};

	const handleOpenRound = (roundId: number) => {
		setTabOverride({ fromBackend: active_tab, local: 'round' });
		act('load_round', { round_id: roundId });
	};

	const activeRoundId =
		current_round_id ||
		(trends.length ? trends[trends.length - 1].round_id : null);

	const handleQuickToday = () => {
		const today = formatLocalDate(0);
		const next: FilterState = {
			...filters,
			round_from: '',
			round_to: '',
			date_from: today,
			date_to: today,
			limit: '120',
		};
		setFilters(next);
		loadFiltered('trends', next);
	};

	const handleQuickWeek = () => {
		const weekAgo = formatLocalDate(-7);
		const next: FilterState = {
			...filters,
			round_from: '',
			round_to: '',
			date_from: weekAgo,
			date_to: '',
			limit: '200',
		};
		setFilters(next);
		loadFiltered('trends', next);
	};

	const copyToClipboard = (text: string) => {
		setCopyStatus(null);
		if (typeof navigator !== 'undefined' && navigator.clipboard?.writeText) {
			navigator.clipboard
				.writeText(text)
				.then(() => setCopyStatus('Скопировано в буфер обмена'))
				.catch(() => setCopyStatus('Скопируйте текст вручную ниже'));
		}
	};

	const openExport = (mode: 'markdown' | 'ai') => {
		let text = '';
		if (mode === 'ai') {
			text = buildAiDiagnosticPack({
				activeTab: currentTab,
				filters,
				currentRoundId: current_round_id,
				trends,
				roundDetail: round_detail,
				snapshotDetail: snapshot_detail,
				culprits,
				culpritsKind: culprits_kind,
				commitsSummary: commits_summary,
				commitCompare: commit_compare,
				testmergesAb: testmerges_ab,
			});
		} else if (currentTab === 'trends') {
			text = buildTrendsMarkdown(trends, filters);
		} else if (currentTab === 'round') {
			text = buildRoundMarkdown(round_detail, snapshot_detail);
		} else if (currentTab === 'culprits') {
			text = buildCulpritsMarkdown(culprits, culpritKind, filters);
		} else {
			text = buildCommitsMarkdown(commits_summary, commit_compare, testmerges_ab);
		}
		setExportMode(mode);
		setExportText(text);
		copyToClipboard(text);
	};

	return (
		<Window title="Performance Analytics" width={1140} height={780}>
			<Window.Content scrollable>
				<Stack vertical g={1}>
					<Stack.Item>
						<Section>
							<Stack justify="space-between" align="center" wrap g={0.75}>
								<Stack.Item>
									<Tabs>
										<Tabs.Tab
											icon="chart-line"
											selected={currentTab === 'trends'}
											onClick={() => switchTab('trends')}
										>
											Обзор
										</Tabs.Tab>
										<Tabs.Tab
											icon="microscope"
											selected={currentTab === 'round'}
											onClick={() => switchTab('round')}
										>
											Разбор раунда
										</Tabs.Tab>
										<Tabs.Tab
											icon="exclamation-triangle"
											selected={currentTab === 'culprits'}
											onClick={() => switchTab('culprits')}
										>
											Что тормозит
										</Tabs.Tab>
										<Tabs.Tab
											icon="code-branch"
											selected={currentTab === 'commits'}
											onClick={() => switchTab('commits')}
										>
											Обновления и TM
										</Tabs.Tab>
									</Tabs>
								</Stack.Item>
								<Stack.Item>
									<Stack align="center" g={0.5}>
										<Stack.Item>
											<span
												className={`PerfAnalytics__badge ${isDbConnected ? 'PerfAnalytics__badge--good' : 'PerfAnalytics__badge--bad'}`}
											>
												{isDbConnected ? 'DB OK' : 'DB OFFLINE'}
											</span>
										</Stack.Item>
										{!isAnalyticsEnabled && (
											<Stack.Item>
												<span className="PerfAnalytics__badge PerfAnalytics__badge--average">
													Сбор выключен
												</span>
											</Stack.Item>
										)}
										{Boolean(last_updated_at) && (
											<Stack.Item color="label" className="PerfAnalytics__num">
												{last_updated_at}
											</Stack.Item>
										)}
										{isLoading && (
											<Stack.Item color="label">Загрузка...</Stack.Item>
										)}
										<Stack.Item>
											<Button
												icon="sync"
												disabled={isLoading}
												tooltip="Обновить данные и списки"
												onClick={() => act('refresh_catalog')}
											>
												Обновить
											</Button>
										</Stack.Item>
										<Stack.Item>
											<Button
												icon="file-export"
												tooltip="Скопировать текстовый отчёт (Markdown)"
												onClick={() => openExport('markdown')}
											>
												Отчёт
											</Button>
										</Stack.Item>
										<Stack.Item>
											<Button
												icon="terminal"
												tooltip="Сформировать и скопировать диагностический пакет для ИИ-агента"
												onClick={() => openExport('ai')}
											>
												Для ИИ
											</Button>
										</Stack.Item>
									</Stack>
								</Stack.Item>
							</Stack>
						</Section>
					</Stack.Item>

					<Stack.Item>
						<Section title="Быстрый доступ">
							<Box className="PerfAnalytics__quickGrid">
								<Button
									className="PerfAnalytics__quickBtn"
									color={currentTab === 'round' ? 'good' : undefined}
									disabled={isLoading}
									onClick={() => {
										if (activeRoundId) {
											handleOpenRound(activeRoundId);
										} else {
											switchTab('round');
										}
									}}
								>
									<Stack align="center" justify="center" g={0.75}>
										<Stack.Item>
											<Icon name="play-circle" size={1.5} />
										</Stack.Item>
										<Stack.Item>
											<Box className="PerfAnalytics__quickTitle">Сейчас</Box>
											<Box className="PerfAnalytics__quickSub">
												{activeRoundId ? `Раунд #${activeRoundId}` : 'Текущий раунд'}
											</Box>
										</Stack.Item>
									</Stack>
								</Button>

								<Button
									className="PerfAnalytics__quickBtn"
									disabled={isLoading}
									onClick={handleQuickToday}
								>
									<Stack align="center" justify="center" g={0.75}>
										<Stack.Item>
											<Icon name="calendar-day" size={1.5} />
										</Stack.Item>
										<Stack.Item>
											<Box className="PerfAnalytics__quickTitle">За сегодня</Box>
											<Box className="PerfAnalytics__quickSub">Раунды за 24 ч</Box>
										</Stack.Item>
									</Stack>
								</Button>

								<Button
									className="PerfAnalytics__quickBtn"
									disabled={isLoading}
									onClick={handleQuickWeek}
								>
									<Stack align="center" justify="center" g={0.75}>
										<Stack.Item>
											<Icon name="calendar-week" size={1.5} />
										</Stack.Item>
										<Stack.Item>
											<Box className="PerfAnalytics__quickTitle">За 7 дней</Box>
											<Box className="PerfAnalytics__quickSub">График недели</Box>
										</Stack.Item>
									</Stack>
								</Button>

								<Button
									className="PerfAnalytics__quickBtn"
									disabled={isLoading}
									onClick={() => loadFiltered('culprits', undefined, 'subsystems')}
								>
									<Stack align="center" justify="center" g={0.75}>
										<Stack.Item>
											<Icon name="tachometer-alt" size={1.5} />
										</Stack.Item>
										<Stack.Item>
											<Box className="PerfAnalytics__quickTitle">Что тормозит</Box>
											<Box className="PerfAnalytics__quickSub">Топ подсистем</Box>
										</Stack.Item>
									</Stack>
								</Button>

								<Button
									className="PerfAnalytics__quickBtn"
									disabled={isLoading}
									onClick={() => loadFiltered('culprits', undefined, 'spikes')}
								>
									<Stack align="center" justify="center" g={0.75}>
										<Stack.Item>
											<Icon name="bolt" size={1.5} />
										</Stack.Item>
										<Stack.Item>
											<Box className="PerfAnalytics__quickTitle">Резкие лаги</Box>
											<Box className="PerfAnalytics__quickSub">Всплески TD</Box>
										</Stack.Item>
									</Stack>
								</Button>
							</Box>
						</Section>
					</Stack.Item>

					{!isDbConnected && (
						<Stack.Item>
							<NoticeBox danger>
								База данных не подключена: историческая аналитика недоступна.
							</NoticeBox>
						</Stack.Item>
					)}

					{Boolean(error) && (
						<Stack.Item>
							<NoticeBox danger>{error}</NoticeBox>
						</Stack.Item>
					)}

					{exportText !== null && (
						<Stack.Item>
							<Section
								title={
									exportMode === 'ai'
										? 'Пакет для ИИ-агента (все загруженные данные)'
										: 'Текстовый отчёт (Markdown)'
								}
								buttons={
									<Stack align="center" g={0.5}>
										{Boolean(copyStatus) && (
											<Stack.Item color="good">{copyStatus}</Stack.Item>
										)}
										<Stack.Item>
											<Button
												selected={exportMode === 'markdown'}
												onClick={() => openExport('markdown')}
											>
												Markdown (вкладка)
											</Button>
										</Stack.Item>
										<Stack.Item>
											<Button
												selected={exportMode === 'ai'}
												onClick={() => openExport('ai')}
											>
												Пакет для ИИ
											</Button>
										</Stack.Item>
										<Stack.Item>
											<Button
												icon="copy"
												onClick={() => copyToClipboard(exportText)}
											>
												Копировать
											</Button>
										</Stack.Item>
										<Stack.Item>
											<Button
												icon="times"
												onClick={() => setExportText(null)}
											>
												Закрыть
											</Button>
										</Stack.Item>
									</Stack>
								}
							>
								<Box className="PerfAnalytics__markdownBox">{exportText}</Box>
							</Section>
						</Stack.Item>
					)}

					<Stack.Item>
						{currentTab === 'trends' && (
							<TrendsTab
								trends={trends}
								filters={filters}
								maps={maps}
								loading={isLoading}
								onFiltersChange={setFilters}
								onApply={(override) => loadFiltered('trends', override)}
								onOpenRound={handleOpenRound}
							/>
						)}

						{currentTab === 'round' && (
							<RoundTab
								roundDetail={round_detail}
								snapshotDetail={snapshot_detail}
								recentRounds={trends}
								currentRoundId={current_round_id}
								loading={isLoading}
								onLoadRound={handleOpenRound}
								onLoadSnapshot={(snapshotId) =>
									act('load_snapshot', { snapshot_id: snapshotId })
								}
							/>
						)}

						{currentTab === 'culprits' && (
							<CulpritsTab
								culprits={culprits}
								kind={culpritKind}
								dataKind={culprits_kind}
								filters={filters}
								maps={maps}
								loading={isLoading}
								onKindChange={setCulpritKind}
								onFiltersChange={setFilters}
								onApply={(kind, override) => loadFiltered('culprits', override, kind)}
								onOpenRound={handleOpenRound}
							/>
						)}

						{currentTab === 'commits' && (
							<CommitsTab
								commitsSummary={commits_summary}
								commitCompare={commit_compare}
								testmergesAb={testmerges_ab}
								catalogCommits={commits}
								filters={commitFilters}
								maps={maps}
								loading={isLoading}
								onFiltersChange={setCommitFilters}
								onLoadCommits={(override) =>
									act('load_commits', toActionFilters(override || commitFilters))
								}
								onCompareCommits={(commitA, commitB) =>
									act('compare_commits', {
										...toActionFilters(commitFilters),
										commit_a: commitA,
										commit_b: commitB,
									})
								}
								onLoadTestmerges={() =>
									act('load_testmerges', {
										...toActionFilters(commitFilters),
										clean_only: 0,
									})
								}
							/>
						)}
					</Stack.Item>
				</Stack>
			</Window.Content>
		</Window>
	);
}
