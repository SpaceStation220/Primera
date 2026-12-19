/// Symbol dictionary kinds for perf_symbol_dict.
#define PERF_SYMBOL_SUBSYSTEM 1
#define PERF_SYMBOL_PROC 2
#define PERF_SYMBOL_QDEL 3
#define PERF_SYMBOL_SENDMAPS 4

/// Round proc aggregation phases for perf_round_procs.
#define PERF_PHASE_ROUND 1
#define PERF_PHASE_INIT 2
#define PERF_PHASE_SENDMAPS 3

/// Snapshot trigger types for perf_snapshot.
#define PERF_TRIGGER_PERIODIC 1
#define PERF_TRIGGER_SPIKE 2
#define PERF_TRIGGER_INIT 3
#define PERF_TRIGGER_SHUTDOWN 4

/// Standby DB query ceiling above which even spike snapshots with profile files are skipped.
#define PERF_SPIKE_MAX_STANDBY_QUERIES 100

/// Maximum number of top qdel/hard-delete types persisted at round shutdown.
#define PERF_HARDDEL_TOP_LIMIT 25

/// Maximum number of recorded events per round to prevent DB flooding.
#define PERF_MAX_EVENTS_PER_ROUND 200
/// Batch sizes for automatic 30-day DB pruning on round start.
#define PERF_PRUNE_SNAPSHOT_BATCH 500
#define PERF_PRUNE_EVENT_BATCH 1000

/// TGUI query cache and pagination bounds.
#define PERF_UI_CACHE_TTL (30 SECONDS)
#define PERF_UI_CACHE_MAX 32
#define PERF_UI_REFRESH_COOLDOWN (5 SECONDS)
#define PERF_UI_TRENDS_MAX_LIMIT 200
#define PERF_UI_SNAPSHOTS_MAX_LIMIT 300
#define PERF_UI_CULPRITS_LIMIT 40
#define PERF_UI_COMMITS_LIMIT 40
#define PERF_UI_COMPARE_SQL_LIMIT 200
#define PERF_UI_TESTMERGES_LIMIT 30
#define PERF_UI_TESTMERGE_COMMIT_LIMIT 60
