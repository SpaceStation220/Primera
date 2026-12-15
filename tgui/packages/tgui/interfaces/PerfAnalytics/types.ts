export type PerfTabId = 'trends' | 'round' | 'culprits' | 'commits';

export type CulpritKind = 'procs' | 'subsystems' | 'harddels' | 'spikes';

export type PlayerBucket = 'all' | '0-40' | '40-80' | '80-120' | '120+';

export type CatalogCommit = {
	commit: string;
	last_seen: string;
	rounds: number;
};

export type CatalogTestmerge = {
	pr_number: number;
	pr_title: string | null;
	rounds: number;
};

export type PerfAnalyticsStaticData = {
	db_connected: boolean;
	analytics_enabled: boolean;
	current_round_id: number | null;
	maps: string[];
	commits: CatalogCommit[];
	testmerges: CatalogTestmerge[];
};

export type RoundTrendPoint = {
	round_id: number;
	started_at: string;
	duration_sec: number;
	map_name: string | null;
	master_commit: string | null;
	has_testmerges: boolean;
	testmerge_count: number;
	init_total_ms: number;
	snapshot_count: number;
	spike_count: number;
	avg_players: number;
	peak_players: number;
	avg_tidi: number;
	max_tidi: number;
	avg_maptick: number;
	max_maptick: number;
	avg_cpu: number;
	avg_sendmaps_ms: number;
	avg_air_ms: number;
	avg_mc_ms: number;
	avg_unaccounted_ms: number;
	hard_deletes_total: number;
	runtimes_total: number;
};

export type RoundSummary = {
	round_id: number;
	started_at: string;
	ended_at: string | null;
	duration_sec: number;
	map_name: string | null;
	end_state: string | null;
	mode_result: string | null;
	master_commit: string | null;
	head_commit: string | null;
	has_testmerges: boolean;
	testmerge_count: number;
	byond_version: string | null;
	init_total_ms: number;
	snapshot_count: number;
	spike_count: number;
	avg_players: number;
	peak_players: number;
	avg_tidi: number;
	max_tidi: number;
	avg_maptick: number;
	max_maptick: number;
	avg_cpu: number;
	avg_sendmaps_ms: number;
	avg_air_ms: number;
	avg_mc_ms: number;
	avg_unaccounted_ms: number;
	hard_deletes_total: number;
	runtimes_total: number;
	runtimes_skipped_total: number;
};

export type RoundTestmerge = {
	pr_number: number;
	pr_commit: string | null;
	pr_title: string | null;
	pr_author: string | null;
};

export type SnapshotPoint = {
	id: number;
	recorded_at: string;
	round_time_ds: number;
	trigger_type: number;
	drift_delta_ds: number;
	players: number;
	living_mobs: number;
	dead_mobs: number;
	tidi: number;
	tidi_avg: number;
	tickdrift: number;
	maptick: number;
	world_cpu: number;
	mc_total_ms: number;
	sendmaps_ms: number;
	air_ms: number;
	unaccounted_ms: number;
	timers_count: number;
	db_queries_delta: number;
	db_active: number;
	db_standby: number;
	hard_deletes_delta: number;
	gc_total_delta: number;
	runtimes_delta: number;
	runtimes_skipped_delta: number;
	machines_processing: number;
	air_active_turfs: number;
	air_excited_groups: number;
	air_hotspots: number;
	procs_ingested: boolean;
};

export type PerfEventRow = {
	id: number;
	recorded_at: string;
	round_time_ds: number;
	category: string;
	label: string;
	details: string | null;
};

export type RoundSubsystemRow = {
	name: string;
	init_ms: number;
	avg_cost_ms: number;
	max_cost_ms: number;
	avg_tick_usage: number;
	max_tick_overrun: number;
	slept_total: number;
	fires_total: number;
};

export type ProcRow = {
	name: string;
	self_ms: number;
	total_ms: number;
	real_ms: number;
	over_ms: number;
	calls: number;
};

export type HarddelRow = {
	name: string;
	qdels: number;
	failures: number;
	hard_deletes: number;
	destroy_ms: number;
	hard_delete_ms: number;
	hard_delete_max_ms: number;
	slept_destroy: number;
};

export type RoundDetail = {
	summary: RoundSummary;
	testmerges: RoundTestmerge[];
	snapshots: SnapshotPoint[];
	events: PerfEventRow[];
	subsystems: RoundSubsystemRow[];
	procs_round: ProcRow[];
	procs_init: ProcRow[];
	sendmaps?: ProcRow[];
	harddels: HarddelRow[];
};

export type SnapshotSubsystemRow = {
	name: string;
	cost_ms: number;
	tick_usage: number;
	tick_overrun: number;
	ticks: number;
	slept_delta: number;
	fires_delta: number;
};

export type SnapshotDetail = {
	id: number;
	round_id: number;
	recorded_at: string;
	round_time_ds: number;
	trigger_type: number;
	drift_delta_ds: number;
	players: number;
	tidi: number;
	maptick: number;
	world_cpu: number;
	mc_total_ms: number;
	sendmaps_ms: number;
	air_ms: number;
	unaccounted_ms: number;
	hard_deletes_delta: number;
	runtimes_delta: number;
	procs_ingested: boolean;
	subsystems: SnapshotSubsystemRow[];
	procs: ProcRow[];
	sendmaps?: ProcRow[];
};

export type CulpritProcItem = {
	name: string;
	sum_self_ms: number;
	sum_total_ms: number;
	sum_over_ms: number;
	sum_calls: number;
	rounds: number;
	max_self_ms: number;
	worst_round_id: number;
};

export type CulpritSubsystemItem = {
	name: string;
	avg_cost_ms: number;
	max_cost_ms: number;
	avg_init_ms: number;
	sum_slept: number;
	rounds: number;
	worst_round_id: number;
};

export type CulpritHarddelItem = {
	name: string;
	sum_hd_ms: number;
	max_hd_ms: number;
	sum_hds: number;
	sum_failures: number;
	sum_destroy_ms: number;
	rounds: number;
	worst_round_id: number;
};

export type CulpritSpikeItem = {
	snapshot_id: number;
	round_id: number;
	recorded_at: string;
	round_time_ds: number;
	drift_delta_ds: number;
	tidi: number;
	mc_total_ms: number;
	sendmaps_ms: number;
	air_ms: number;
	unaccounted_ms: number;
	players: number;
	map_name: string | null;
};

export type CulpritItem =
	| CulpritProcItem
	| CulpritSubsystemItem
	| CulpritHarddelItem
	| CulpritSpikeItem;

export type CommitSummaryRow = {
	commit: string;
	first_seen: string;
	last_seen: string;
	rounds: number;
	avg_players: number;
	avg_tidi: number;
	avg_mc_ms: number;
	avg_sendmaps_ms: number;
	avg_air_ms: number;
	avg_unaccounted_ms: number;
	avg_init_ms: number;
	avg_spikes: number;
	avg_harddels: number;
	delta_tidi_pct: number;
	delta_mc_pct: number;
	delta_sendmaps_pct: number;
	delta_init_pct: number;
};

export type CommitSummaryBrief = {
	commit: string;
	rounds: number;
	avg_players: number;
	avg_tidi: number;
	avg_mc_ms: number;
	avg_sendmaps_ms: number;
	avg_air_ms: number;
	avg_unaccounted_ms: number;
	avg_init_ms: number;
	avg_spikes: number;
	avg_harddels: number;
};

export type CommitDiffRow = {
	name: string;
	a_ms: number;
	b_ms: number;
	delta_ms: number;
	delta_pct: number;
	a_extra: number;
	b_extra: number;
};

export type CommitCompareResult = {
	summary_a: CommitSummaryBrief;
	summary_b: CommitSummaryBrief;
	subsystems: CommitDiffRow[];
	procs: CommitDiffRow[];
	harddels: CommitDiffRow[];
};

export type TestmergeABRow = {
	pr_number: number;
	pr_title: string | null;
	pr_rounds: number;
	base_rounds: number;
	pr_avg_players: number;
	base_avg_players: number | null;
	pr_avg_tidi: number;
	delta_tidi: number | null;
	pr_avg_mc_ms: number;
	delta_mc_ms: number | null;
	pr_avg_sendmaps_ms: number;
	delta_sendmaps_ms: number | null;
	pr_avg_init_ms: number;
	delta_init_ms: number | null;
	pr_avg_harddels: number;
	delta_harddels: number | null;
};

export type PerfAnalyticsData = {
	loading: boolean;
	error: string | null;
	last_updated_at: string | null;
	active_tab: PerfTabId;
	trends: RoundTrendPoint[];
	round_detail: RoundDetail | null;
	snapshot_detail: SnapshotDetail | null;
	culprits: CulpritItem[];
	culprits_kind: CulpritKind;
	commits_summary: CommitSummaryRow[];
	commit_compare: CommitCompareResult | null;
	testmerges_ab: TestmergeABRow[];
};

export type ChartSeries = {
	key: string;
	label: string;
	colorVar: string;
	unit: string;
	defaultVisible?: boolean;
};

export type ChartPoint = {
	id?: number;
	xLabel: string;
	subLabel?: string;
	values: Record<string, number>;
};

export type ChartMarker = {
	index: number;
	label: string;
	colorVar: string;
};

export type FilterState = {
	round_from: string;
	round_to: string;
	date_from: string;
	date_to: string;
	map_name: string;
	player_bucket: PlayerBucket;
	clean_only: boolean;
	limit: string;
};
