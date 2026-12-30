SUBSYSTEM_DEF(perf_analytics)
	name = "Perf Analytics"
	init_stage = INITSTAGE_LAST
	dependencies = list(
		/datum/controller/subsystem/dbcore,
		/datum/controller/subsystem/mapping,
		/datum/controller/subsystem/time_track,
		/datum/controller/subsystem/profiler,
		/datum/controller/subsystem/init_profiler,
		/datum/controller/subsystem/garbage,
	)
	priority = FIRE_PRIORITY_SERVER_MAINT
	wait = 120 SECONDS
	ss_flags = SS_POST_FIRE_TIMING
	runlevels = RUNLEVEL_LOBBY | RUNLEVELS_DEFAULT

	/// Whether performance analytics collection is active this round.
	var/enabled = FALSE
	/// Re-entry guard for periodic fire() snapshots.
	var/writing_snapshot = FALSE
	/// Re-entry guard for async bootstrap_round_records() calls.
	var/bootstrapping_round = FALSE
	/// Whether round_meta.json has already been written for this round.
	var/meta_written = FALSE
	/// Whether the SSticker roundstart event hook has been registered.
	var/roundstart_hooked = FALSE
	/// Set to TRUE once Shutdown() has dumped the final profiler JSON.
	var/shutdown_profile_dumped = FALSE
	/// World time of the most recent periodic world.Profile() dump.
	var/last_profile_dump_time = 0
	/// Total number of periodic world.Profile() dumps triggered this round.
	var/profile_dump_count = 0
	/// Whether perf_round_summary has been inserted for this round.
	var/round_initialized_in_db = FALSE
	/// Cached symbol dictionary mapping "[kind]:[name]" -> database id.
	var/list/symbol_ids = list()

	/// Previous snapshot baselines for delta metrics.
	var/last_db_queries = 0
	var/last_hard_deletes = 0
	var/last_gc_total = 0
	var/last_runtimes = 0
	var/last_runtimes_skipped = 0
	var/list/last_ss_slept = list()
	var/list/last_ss_fires = list()

	/// Round-level accumulators (kept in O(1) memory without storing snapshot history).
	var/snapshot_count = 0
	var/spike_count = 0
	var/sum_players = 0
	var/peak_players = 0
	var/sum_td = 0
	var/max_td = 0
	var/sum_maptick = 0
	var/max_maptick = 0
	var/sum_cpu = 0
	var/sum_sendmaps_ms = 0
	var/sum_air_ms = 0
	var/sum_mc_ms = 0
	var/sum_unaccounted_ms = 0

	/// Fixed logarithmic TD (%) upper bounds for O(1)-memory 10-second percentile estimation.
	var/list/td_hist_bounds = list(
		0, 1, 2, 3, 5, 7, 10, 13, 17, 22, 28, 35, 45, 60, 80, 100,
		130, 170, 220, 300, 400, 600, 1000,
	)
	/// Per-bucket sample counts for 10-second TD readings (24 buckets including overflow).
	var/list/td_hist_counts = null
	/// Total number of 10-second TD samples recorded this round.
	var/td_hist_total = 0
	/// Running sum of 10-second TD samples for aliasing-free round average TD.
	var/td_10s_sum = 0

	/// Per-subsystem round accumulators keyed by subsystem symbol name.
	var/list/ss_cost_sum = list()
	var/list/ss_cost_max = list()
	var/list/ss_cost_samples = list()
	var/list/ss_tick_usage_sum = list()
	var/list/ss_overrun_max = list()

	/// Active Performance Analytics TGUI controllers keyed by viewer ckey.
	var/list/open_viewers = list()
	/// Short-lived query result cache keyed by query signature.
	var/list/query_cache = list()
	/// Cached regex for YYYY-MM-DD UI filter validation.
	var/regex/date_re
	/// Cached regex for Git SHA UI filter validation.
	var/regex/sha_re
	/// Number of events persisted during this round.
	var/events_recorded = 0
	/// Per-category world.time timestamps for event rate limiting.
	var/list/last_event_time = list()

/datum/controller/subsystem/perf_analytics/stat_entry(msg)
	if(!enabled)
		msg = CONFIG_GET(flag/perf_analytics_enabled) ? "WAITING" : "DISABLED"
	else
		msg = "Snaps:[snapshot_count]|Spikes:[spike_count]|Prof:[profile_dump_count]"
	return ..()

/** Snapshot retention requires both cascading foreign keys from the current schema. */
/datum/controller/subsystem/perf_analytics/proc/schema_ready()
	return SSdbcore.db_major_220 == DB_MAJOR_VERSION_220 && SSdbcore.db_minor_220 == DB_MINOR_VERSION_220

/** The profiler starts before this subsystem initializes, so it cannot rely on enabled yet. */
/datum/controller/subsystem/perf_analytics/proc/can_collect()
	return CONFIG_GET(flag/perf_analytics_enabled) && GLOB.round_id && SSdbcore.IsConnected() && schema_ready()

/// Activates round collection once DB and schema are ready, hooking roundstart and starting bootstrap.
/datum/controller/subsystem/perf_analytics/proc/activate_collection()
	enabled = TRUE
	can_fire = TRUE
	wait = CONFIG_GET(number/perf_analytics_interval)
	if(!last_profile_dump_time)
		last_profile_dump_time = world.time
	if(!meta_written)
		write_round_meta()
	if(!roundstart_hooked)
		roundstart_hooked = TRUE
		SSticker.OnRoundstart(CALLBACK(src, PROC_REF(on_round_start)))
	if(CONFIG_GET(flag/perf_analytics_auto_profile) && SSprofiler && !SSprofiler.profiling_active)
		SSprofiler.StartProfiling()
	if(!round_initialized_in_db && !bootstrapping_round)
		INVOKE_ASYNC(src, PROC_REF(bootstrap_round_records), TRUE)

/// Updates in-memory round peak metrics even when a DB write is skipped under load.
/datum/controller/subsystem/perf_analytics/proc/sample_in_memory_peaks()
	var/players = length(GLOB.clients)
	if(players > peak_players)
		peak_players = players
	var/td = SStime_track ? SStime_track.time_dilation_current : 0
	if(td > max_td)
		max_td = td
	var/maptick = MAPTICK_LAST_INTERNAL_TICK_USAGE
	if(maptick > max_maptick)
		max_maptick = maptick

/// Records a 10-second TD (%) sample from SStime_track into the O(1)-memory histogram.
/datum/controller/subsystem/perf_analytics/proc/record_td_sample(td_val)
	if(!CONFIG_GET(flag/perf_analytics_enabled))
		return
	var/val = max(0, td_val)
	if(!td_hist_counts)
		td_hist_counts = new /list(length(td_hist_bounds) + 1)
	var/bucket = length(td_hist_bounds) + 1
	for(var/i in 1 to length(td_hist_bounds))
		if(val <= td_hist_bounds[i])
			bucket = i
			break
	td_hist_counts[bucket] = (td_hist_counts[bucket] || 0) + 1
	td_hist_total++
	td_10s_sum += val
	if(val > max_td)
		max_td = val

/// Estimates a TD (%) percentile (0..1) from the logarithmic histogram via linear bucket interpolation.
/datum/controller/subsystem/perf_analytics/proc/compute_td_percentile(quantile)
	if(!td_hist_total || !td_hist_counts)
		return SStime_track ? SStime_track.time_dilation_avg : 0
	var/target = td_hist_total * quantile
	var/cum = 0
	var/num_bounds = length(td_hist_bounds)
	for(var/i in 1 to num_bounds)
		var/count = td_hist_counts[i] || 0
		if(!count)
			continue
		var/prev_cum = cum
		cum += count
		if(cum >= target)
			if(i == 1)
				return 0
			var/low = td_hist_bounds[i - 1]
			var/high = td_hist_bounds[i]
			var/frac = clamp((target - prev_cum) / count, 0, 1)
			return min(max_td, low + frac * (high - low))
	return max_td

/datum/controller/subsystem/perf_analytics/Initialize()
	if(!CONFIG_GET(flag/perf_analytics_enabled))
		can_fire = FALSE
		enabled = FALSE
		return SS_INIT_NO_NEED

	wait = CONFIG_GET(number/perf_analytics_interval)
	can_fire = TRUE
	if(!can_collect())
		enabled = FALSE
		return SS_INIT_SUCCESS

	activate_collection()
	return SS_INIT_SUCCESS

/datum/controller/subsystem/perf_analytics/OnConfigLoad()
	if(!CONFIG_GET(flag/perf_analytics_enabled))
		can_fire = FALSE
		enabled = FALSE
		return

	wait = CONFIG_GET(number/perf_analytics_interval)
	can_fire = TRUE
	if(!initialized)
		return
	if(can_collect())
		activate_collection()
	else
		enabled = FALSE

/// Returns TRUE when this subsystem is responsible for triggering profiler JSON dumps.
/datum/controller/subsystem/perf_analytics/proc/manages_profile_dumps()
	return enabled && CONFIG_GET(flag/perf_analytics_auto_profile) && SSprofiler?.profiling_active

/datum/controller/subsystem/perf_analytics/proc/write_round_meta()
	var/list/meta = list(
		"round_id" = text2num(GLOB.round_id),
		"map_name" = SSmapping.current_map?.map_name,
		"master_commit" = GLOB.revdata?.originmastercommit,
		"head_commit" = GLOB.revdata?.commit,
		"table_prefix" = CONFIG_GET(string/feedback_tableprefix),
	)
	var/meta_file = file("[GLOB.log_directory]/profiler/round_meta.json")
	if(fexists(meta_file))
		fdel(meta_file)
	WRITE_FILE(meta_file, json_encode(meta))
	meta_written = TRUE

/datum/controller/subsystem/perf_analytics/proc/on_round_start()
	record_event("lifecycle", "round_start", SSmapping.current_map?.map_name)

/datum/controller/subsystem/perf_analytics/proc/truncate_text(text_value, max_len)
	if(isnull(text_value))
		return null
	var/str = "[text_value]"
	if(length_char(str) <= max_len)
		return str
	return copytext_char(str, 1, max_len + 1)

/datum/controller/subsystem/perf_analytics/proc/bootstrap_round_records(async = TRUE)
	if(round_initialized_in_db || (async && bootstrapping_round) || !SSdbcore.IsConnected() || !GLOB.round_id)
		return
	if(async && SSdbcore.shutting_down)
		return
	bootstrapping_round = TRUE

	var/round_num = text2num(GLOB.round_id)
	var/list/testmerges = GLOB.revdata?.testmerge
	var/tm_count = length(testmerges)
	var/list/summary_rows = list(list(
		"round_id" = round_num,
		"map_name" = truncate_text(SSmapping.current_map?.map_name, 64),
		"master_commit" = truncate_text(GLOB.revdata?.originmastercommit, 40),
		"head_commit" = truncate_text(GLOB.revdata?.commit, 40),
		"has_testmerges" = tm_count > 0 ? 1 : 0,
		"testmerge_count" = tm_count,
		"byond_version" = truncate_text("[world.byond_version].[world.byond_build]", 16),
		"init_total_ms" = max(0, Master.total_init_time_ms),
	))
	try
		var/inserted = SSdbcore.MassInsert(
			format_table_name("perf_round_summary"),
			summary_rows,
			duplicate_key = TRUE,
			ignore_errors = TRUE,
			async = async,
			special_columns = list("started_at" = "NOW()"),
		)
		if(!inserted)
			bootstrapping_round = FALSE
			return
		round_initialized_in_db = TRUE

		if(tm_count > 0)
			var/list/tm_rows = list()
			for(var/datum/tgs_revision_information/test_merge/tm as anything in testmerges)
				tm_rows += list(list(
					"round_id" = round_num,
					"pr_number" = tm.number,
					"pr_commit" = truncate_text(tm.head_commit, 40),
					"pr_title" = truncate_text(tm.title, 255),
					"pr_author" = truncate_text(tm.author, 64),
				))
			SSdbcore.MassInsert(
				format_table_name("perf_round_testmerges"),
				tm_rows,
				duplicate_key = TRUE,
				ignore_errors = TRUE,
				async = async,
			)

		var/init_file = SSinit_profiler?.init_profile_written ? "init_profiler.json" : null
		capture_and_write_snapshot(PERF_TRIGGER_INIT, 0, init_file, async = async)
		if(async)
			prune_expired_data()
	catch(var/exception/err)
		stack_trace("Perf Analytics bootstrap failed: [err]")
	bootstrapping_round = FALSE

/datum/controller/subsystem/perf_analytics/fire(resumed = FALSE)
	if(!enabled)
		if(can_collect())
			activate_collection()
		return
	if(writing_snapshot || SSdbcore.shutting_down || !GLOB.round_id)
		return
	if(!SSdbcore.IsConnected() || length(SSdbcore.queries_standby) >= CONFIG_GET(number/perf_analytics_max_standby_queries))
		sample_in_memory_peaks()
		return

	writing_snapshot = TRUE
	INVOKE_ASYNC(src, PROC_REF(run_periodic_snapshot))

/datum/controller/subsystem/perf_analytics/proc/run_periodic_snapshot()
	try
		if(!round_initialized_in_db && !bootstrapping_round)
			bootstrap_round_records(async = TRUE)

		var/profile_file = null
		var/td_throttle = CONFIG_GET(number/perf_analytics_profile_pause_td)
		var/profile_interval = CONFIG_GET(number/perf_analytics_profile_interval)
		var/effective_interval = (td_throttle && SStime_track && SStime_track.time_dilation_avg >= td_throttle) ? (profile_interval * 2) : profile_interval
		var/profile_due = (world.time - last_profile_dump_time) >= effective_interval
		if(profile_due && manages_profile_dumps())
			profile_file = SSprofiler.DumpFile(allow_yield = TRUE, trigger = "periodic")
			if(profile_file)
				last_profile_dump_time = world.time
				profile_dump_count++

		if(enabled && SSdbcore.IsConnected() && !SSdbcore.shutting_down)
			capture_and_write_snapshot(PERF_TRIGGER_PERIODIC, 0, profile_file, async = TRUE)
	catch(var/exception/err)
		stack_trace("Perf Analytics snapshot failed: [err]")
	writing_snapshot = FALSE

/// Records a tickdrift spike snapshot and event without sleeping Master.Loop().
/datum/controller/subsystem/perf_analytics/proc/record_spike(drift_delta, profile_file = null)
	set waitfor = FALSE
	if(!enabled || !GLOB.round_id)
		return
	if(!SSdbcore.IsConnected() || SSdbcore.shutting_down)
		spike_count++
		sample_in_memory_peaks()
		return
	var/standby_count = length(SSdbcore.queries_standby)
	var/max_standby = CONFIG_GET(number/perf_analytics_max_standby_queries)
	var/spike_ceiling = max(max_standby, PERF_SPIKE_MAX_STANDBY_QUERIES)
	if((!profile_file && standby_count >= max_standby) || standby_count >= spike_ceiling)
		spike_count++
		sample_in_memory_peaks()
		return

	if(!round_initialized_in_db && !bootstrapping_round)
		bootstrap_round_records(async = TRUE)

	capture_and_write_snapshot(PERF_TRIGGER_SPIKE, drift_delta, profile_file, async = TRUE)
	record_event("spike", "tickdrift_spike", "drift=[round(drift_delta, 0.1)]ds")

/// Records a lightweight performance marker event for the current round.
/datum/controller/subsystem/perf_analytics/proc/record_event(category, label, details = null)
	set waitfor = FALSE
	if(!enabled || !GLOB.round_id)
		return
	if(events_recorded >= PERF_MAX_EVENTS_PER_ROUND)
		return
	if(category != "lifecycle")
		var/cooldown = 1 SECONDS
		if(category == "explosion")
			cooldown = 3 SECONDS
		else if(category == "spike")
			cooldown = 5 SECONDS
		var/last_at = last_event_time[category]
		if(!isnull(last_at) && (world.time - last_at) < cooldown)
			return
	if(SSdbcore.shutting_down || length(SSdbcore.queries_standby) >= CONFIG_GET(number/perf_analytics_max_standby_queries) || !SSdbcore.IsConnected())
		return
	events_recorded++
	last_event_time[category] = world.time
	SSdbcore.FireAndForget(
		"INSERT INTO [format_table_name("perf_events")] (round_id, recorded_at, round_time_ds, category, label, details) VALUES (:round_id, NOW(), :round_time_ds, :category, :label, :details)",
		list(
			"round_id" = text2num(GLOB.round_id),
			"round_time_ds" = max(0, round(world.time)),
			"category" = truncate_text(category, 32),
			"label" = truncate_text(label, 128),
			"details" = truncate_text(details, 255),
		),
	)

/** Only the game enforces retention. InnoDB removes both sets of details with their snapshot. */
/datum/controller/subsystem/perf_analytics/proc/prune_expired_data()
	if(!enabled || !can_collect() || SSdbcore.shutting_down)
		return
	var/retention_days = CONFIG_GET(number/perf_analytics_retention_days)
	if(!retention_days || length(SSdbcore.queries_standby) >= CONFIG_GET(number/perf_analytics_max_standby_queries))
		return

	var/spike_days = CONFIG_GET(number/perf_analytics_spike_retention_days)
	var/list/snapshot_args = list("days" = retention_days)
	var/spike_clause = ""
	if(spike_days)
		spike_clause = "OR (trigger_type = [PERF_TRIGGER_SPIKE] AND recorded_at < NOW() - INTERVAL :spike_days DAY)"
		snapshot_args["spike_days"] = spike_days

	SSdbcore.FireAndForget({"
		DELETE FROM [format_table_name("perf_snapshot")]
		WHERE (trigger_type IN ([PERF_TRIGGER_PERIODIC], [PERF_TRIGGER_INIT], [PERF_TRIGGER_SHUTDOWN])
			AND recorded_at < NOW() - INTERVAL :days DAY)
		[spike_clause]
		ORDER BY recorded_at LIMIT [PERF_PRUNE_SNAPSHOT_BATCH]
	"}, snapshot_args)
	SSdbcore.FireAndForget({"
		DELETE FROM [format_table_name("perf_events")]
		WHERE recorded_at < NOW() - INTERVAL :days DAY
		ORDER BY recorded_at LIMIT [PERF_PRUNE_EVENT_BATCH]
	"}, list("days" = retention_days))

/// Ensures symbol IDs exist in perf_symbol_dict and caches them in symbol_ids.
/datum/controller/subsystem/perf_analytics/proc/ensure_symbol_ids(kind, list/names, async = TRUE)
	if(!length(names) || !SSdbcore.IsConnected())
		return
	var/list/missing_rows = list()
	var/list/missing_names = list()
	for(var/name in names)
		var/clean_name = truncate_text(name, 255)
		var/cache_key = "[kind]:[clean_name]"
		if(isnull(symbol_ids[cache_key]))
			missing_names += clean_name
			missing_rows += list(list(
				"kind" = kind,
				"name" = clean_name,
			))

	if(!length(missing_rows))
		return
	if(async && SSdbcore.shutting_down)
		return

	SSdbcore.MassInsert(
		format_table_name("perf_symbol_dict"),
		missing_rows,
		ignore_errors = TRUE,
		async = async,
	)
	if(async && SSdbcore.shutting_down)
		return

	var/list/placeholders = list()
	var/list/query_args = list("kind" = kind)
	var/idx = 0
	for(var/sym_name in missing_names)
		idx++
		var/param_key = "n[idx]"
		placeholders += ":[param_key]"
		query_args[param_key] = sym_name

	var/datum/db_query/query_symbols = SSdbcore.NewQuery(
		"SELECT id, name FROM [format_table_name("perf_symbol_dict")] WHERE kind = :kind AND name IN ([placeholders.Join(", ")])",
		query_args,
		allow_during_shutdown = !async,
	)
	if(!query_symbols)
		return
	if(query_symbols.Execute(async = async))
		while(query_symbols.NextRow())
			var/sym_id = text2num(query_symbols.item[1])
			var/sym_name = query_symbols.item[2]
			symbol_ids["[kind]:[sym_name]"] = sym_id
	qdel(query_symbols)

/datum/controller/subsystem/perf_analytics/proc/capture_and_write_snapshot(trigger_type, drift_delta = 0, profile_file = null, async = TRUE)
	if(!SSdbcore.IsConnected() || !GLOB.round_id)
		return
	if(async && SSdbcore.shutting_down)
		return

	// Capture all game state synchronously before any DB yield.
	var/round_num = text2num(GLOB.round_id)
	var/round_time_ds = max(0, round(world.time))
	var/players = length(GLOB.clients)
	var/living_mobs = length(GLOB.alive_mob_list)
	var/dead_mobs = length(GLOB.dead_mob_list)
	var/td = SStime_track ? SStime_track.time_dilation_current : 0
	var/td_avg = SStime_track ? SStime_track.time_dilation_avg : 0
	var/tickdrift = Master.tickdrift
	var/maptick = MAPTICK_LAST_INTERNAL_TICK_USAGE
	var/world_cpu = world.cpu
	var/sendmaps_ms = SStime_track ? SStime_track.last_sendmaps_ms : 0
	var/air_ms = (SSair && SSair.can_fire) ? (SSair.cost * (world.tick_lag / max(SSair.wait, world.tick_lag))) : 0
	var/timers_count = SStimer ? length(SStimer.timer_id_dict) : 0
	var/machines_processing = SSmachines ? (length(SSmachines.processing) + length(SSmachines.processing_early) + length(SSmachines.processing_late)) : 0
	var/air_active_turfs = SSair ? length(SSair.active_turfs) : 0
	var/air_excited_groups = SSair ? length(SSair.excited_groups) : 0
	var/air_hotspots = SSair ? length(SSair.hotspots) : 0
	var/db_active = length(SSdbcore.queries_active)
	var/db_standby = length(SSdbcore.queries_standby)

	var/cur_db_queries = SSdbcore.total_queries_count
	var/db_queries_delta = max(0, cur_db_queries - last_db_queries)
	last_db_queries = cur_db_queries

	var/cur_hard_deletes = SSgarbage ? SSgarbage.totaldels : 0
	var/hard_deletes_delta = max(0, cur_hard_deletes - last_hard_deletes)
	last_hard_deletes = cur_hard_deletes

	var/cur_gc_total = SSgarbage ? SSgarbage.totalgcs : 0
	var/gc_total_delta = max(0, cur_gc_total - last_gc_total)
	last_gc_total = cur_gc_total

	var/cur_runtimes = GLOB.total_runtimes
	var/runtimes_delta = max(0, cur_runtimes - last_runtimes)
	last_runtimes = cur_runtimes

	var/cur_runtimes_skipped = GLOB.total_runtimes_skipped
	var/runtimes_skipped_delta = max(0, cur_runtimes_skipped - last_runtimes_skipped)
	last_runtimes_skipped = cur_runtimes_skipped

	var/mc_per_tick_ms = 0
	var/list/ss_entries = list()
	var/list/ss_names = list()
	var/list/ss_seen = list()
	var/track_round_ss = (trigger_type == PERF_TRIGGER_PERIODIC || trigger_type == PERF_TRIGGER_SPIKE)
	for(var/datum/controller/subsystem/subsystem as anything in Master.subsystems)
		var/ss_name = truncate_text(subsystem.name || "[subsystem.type]", 255)
		var/prev_slept = last_ss_slept[ss_name] || 0
		var/slept_delta = max(0, subsystem.slept_count - prev_slept)
		last_ss_slept[ss_name] = subsystem.slept_count

		var/prev_fires = last_ss_fires[ss_name] || 0
		var/fires_delta = max(0, subsystem.times_fired - prev_fires)
		last_ss_fires[ss_name] = subsystem.times_fired

		if(subsystem.ss_flags & SS_NO_FIRE)
			continue

		if(subsystem.can_fire)
			var/ss_wait = max(subsystem.wait, world.tick_lag)
			mc_per_tick_ms += subsystem.cost * (world.tick_lag / ss_wait)

		if(track_round_ss)
			ss_cost_sum[ss_name] += subsystem.cost
			ss_cost_samples[ss_name] += 1
			if(subsystem.cost > (ss_cost_max[ss_name] || 0))
				ss_cost_max[ss_name] = subsystem.cost
			ss_tick_usage_sum[ss_name] += subsystem.tick_usage
			if(subsystem.tick_overrun > (ss_overrun_max[ss_name] || 0))
				ss_overrun_max[ss_name] = subsystem.tick_overrun

		if((subsystem.cost > 0 || subsystem.tick_overrun > 0 || slept_delta > 0 || fires_delta > 0) && !ss_seen[ss_name])
			ss_seen[ss_name] = TRUE
			ss_names += ss_name
			ss_entries += list(list(
				"name" = ss_name,
				"cost_ms" = subsystem.cost,
				"tick_usage" = subsystem.tick_usage,
				"tick_overrun" = subsystem.tick_overrun,
				"ticks" = subsystem.ticks,
				"slept_delta" = slept_delta,
				"fires_delta" = fires_delta,
			))

	var/mc_total_ms = mc_per_tick_ms
	var/unaccounted_ms = max(0, TICK_DELTA_TO_MS(world_cpu) - TICK_DELTA_TO_MS(maptick) - mc_per_tick_ms)

	if(track_round_ss)
		snapshot_count++
		if(trigger_type == PERF_TRIGGER_SPIKE)
			spike_count++
		sum_players += players
		if(players > peak_players)
			peak_players = players
		sum_td += td
		if(td > max_td)
			max_td = td
		sum_maptick += maptick
		if(maptick > max_maptick)
			max_maptick = maptick
		sum_cpu += world_cpu
		sum_sendmaps_ms += sendmaps_ms
		sum_air_ms += air_ms
		sum_mc_ms += mc_total_ms
		sum_unaccounted_ms += unaccounted_ms

	ensure_symbol_ids(PERF_SYMBOL_SUBSYSTEM, ss_names, async = async)
	if(async && SSdbcore.shutting_down)
		return

	var/datum/db_query/query_snapshot = SSdbcore.NewQuery({"
		INSERT INTO [format_table_name("perf_snapshot")] (
			round_id, recorded_at, round_time_ds, trigger_type, drift_delta_ds,
			players, living_mobs, dead_mobs, td, td_avg, tickdrift, maptick, world_cpu,
			mc_total_ms, sendmaps_ms, air_ms, unaccounted_ms, timers_count,
			db_queries_delta, db_active, db_standby,
			hard_deletes_delta, gc_total_delta, runtimes_delta, runtimes_skipped_delta,
			machines_processing, air_active_turfs, air_excited_groups, air_hotspots,
			profile_file, procs_ingested
		) VALUES (
			:round_id, NOW(), :round_time_ds, :trigger_type, :drift_delta_ds,
			:players, :living_mobs, :dead_mobs, :td, :td_avg, :tickdrift, :maptick, :world_cpu,
			:mc_total_ms, :sendmaps_ms, :air_ms, :unaccounted_ms, :timers_count,
			:db_queries_delta, :db_active, :db_standby,
			:hard_deletes_delta, :gc_total_delta, :runtimes_delta, :runtimes_skipped_delta,
			:machines_processing, :air_active_turfs, :air_excited_groups, :air_hotspots,
			:profile_file, 0
		)
	"}, list(
		"round_id" = round_num,
		"round_time_ds" = round_time_ds,
		"trigger_type" = trigger_type,
		"drift_delta_ds" = drift_delta,
		"players" = players,
		"living_mobs" = living_mobs,
		"dead_mobs" = dead_mobs,
		"td" = td,
		"td_avg" = td_avg,
		"tickdrift" = tickdrift,
		"maptick" = maptick,
		"world_cpu" = world_cpu,
		"mc_total_ms" = mc_total_ms,
		"sendmaps_ms" = sendmaps_ms,
		"air_ms" = air_ms,
		"unaccounted_ms" = unaccounted_ms,
		"timers_count" = timers_count,
		"db_queries_delta" = db_queries_delta,
		"db_active" = db_active,
		"db_standby" = db_standby,
		"hard_deletes_delta" = hard_deletes_delta,
		"gc_total_delta" = gc_total_delta,
		"runtimes_delta" = runtimes_delta,
		"runtimes_skipped_delta" = runtimes_skipped_delta,
		"machines_processing" = machines_processing,
		"air_active_turfs" = air_active_turfs,
		"air_excited_groups" = air_excited_groups,
		"air_hotspots" = air_hotspots,
		"profile_file" = truncate_text(profile_file, 255),
	), allow_during_shutdown = !async)
	if(!query_snapshot)
		return
	var/ok = query_snapshot.Execute(async = async)
	var/snapshot_id = query_snapshot.last_insert_id
	qdel(query_snapshot)

	if(!ok || !snapshot_id || !length(ss_entries))
		return
	if(async && SSdbcore.shutting_down)
		return

	var/list/ss_rows = list()
	for(var/list/entry in ss_entries)
		var/sym_id = symbol_ids["[PERF_SYMBOL_SUBSYSTEM]:[entry["name"]]"]
		if(!sym_id)
			continue
		ss_rows += list(list(
			"snapshot_id" = snapshot_id,
			"symbol_id" = sym_id,
			"cost_ms" = entry["cost_ms"],
			"tick_usage" = entry["tick_usage"],
			"tick_overrun" = entry["tick_overrun"],
			"ticks" = entry["ticks"],
			"slept_delta" = entry["slept_delta"],
			"fires_delta" = entry["fires_delta"],
		))
	if(length(ss_rows))
		SSdbcore.MassInsert(
			format_table_name("perf_snapshot_subsystems"),
			ss_rows,
			duplicate_key = TRUE,
			ignore_errors = TRUE,
			async = async,
		)

	if(track_round_ss && !(async && SSdbcore.shutting_down))
		write_round_summary_metrics(ended = FALSE, async = async)
		if(snapshot_count == 1 || (snapshot_count % 5) == 0)
			write_round_subsystems_summary(async = async)
			write_round_harddels_summary(async = async)

/datum/controller/subsystem/perf_analytics/Shutdown()
	if(!enabled || !SSdbcore.IsConnected() || SSdbcore.shutting_down || !GLOB.round_id)
		return ..()

	if(!round_initialized_in_db)
		bootstrap_round_records(async = FALSE)

	var/profile_file = null
	if(manages_profile_dumps())
		profile_file = SSprofiler.DumpFile(allow_yield = FALSE, trigger = "shutdown")
		shutdown_profile_dumped = TRUE

	capture_and_write_snapshot(PERF_TRIGGER_SHUTDOWN, 0, profile_file, async = FALSE)
	write_round_subsystems_summary(async = FALSE)
	write_round_harddels_summary(async = FALSE)
	write_round_summary_metrics(ended = TRUE, async = FALSE)
	return ..()

/datum/controller/subsystem/perf_analytics/proc/write_round_subsystems_summary(async = FALSE)
	if(async && SSdbcore.shutting_down)
		return
	var/round_num = text2num(GLOB.round_id)
	var/list/ss_names = list()
	var/list/ss_seen = list()
	for(var/datum/controller/subsystem/subsystem as anything in Master.subsystems)
		var/ss_name = truncate_text(subsystem.name || "[subsystem.type]", 255)
		if(ss_seen[ss_name])
			continue
		ss_seen[ss_name] = subsystem
		ss_names += ss_name

	if(!length(ss_names))
		return

	ensure_symbol_ids(PERF_SYMBOL_SUBSYSTEM, ss_names, async = async)
	if(async && SSdbcore.shutting_down)
		return
	var/list/rows = list()
	for(var/ss_name in ss_seen)
		var/sym_id = symbol_ids["[PERF_SYMBOL_SUBSYSTEM]:[ss_name]"]
		if(!sym_id)
			continue
		var/datum/controller/subsystem/subsystem = ss_seen[ss_name]
		var/samples = ss_cost_samples[ss_name] || 0
		var/avg_cost = samples > 0 ? (ss_cost_sum[ss_name] / samples) : subsystem.cost
		var/avg_usage = samples > 0 ? (ss_tick_usage_sum[ss_name] / samples) : subsystem.tick_usage
		var/max_cost = ss_cost_max[ss_name] || subsystem.cost
		var/max_overrun = ss_overrun_max[ss_name] || subsystem.tick_overrun
		rows += list(list(
			"round_id" = round_num,
			"symbol_id" = sym_id,
			"init_ms" = subsystem.init_time_ms,
			"avg_cost_ms" = avg_cost,
			"max_cost_ms" = max_cost,
			"avg_tick_usage" = avg_usage,
			"max_tick_overrun" = max_overrun,
			"slept_total" = subsystem.slept_count,
			"fires_total" = subsystem.times_fired,
		))
	if(length(rows))
		SSdbcore.MassInsert(
			format_table_name("perf_round_subsystems"),
			rows,
			duplicate_key = TRUE,
			ignore_errors = TRUE,
			async = async,
		)

/datum/controller/subsystem/perf_analytics/proc/write_round_harddels_summary(async = FALSE)
	if(async && SSdbcore.shutting_down)
		return
	if(!SSgarbage || !length(SSgarbage.items))
		return

	var/list/snapshot_items = SSgarbage.items.Copy()
	var/list/top_items = list()
	var/datum/qdel_item/worst_item = null
	var/worst_path = null
	for(var/path in snapshot_items)
		var/datum/qdel_item/item = snapshot_items[path]
		if(!item || (item.hard_delete_time <= 0 && item.destroy_time <= 0 && item.failures <= 0 && item.hard_deletes <= 0))
			if(async)
				CHECK_TICK
			continue
		if(length(top_items) < PERF_HARDDEL_TOP_LIMIT)
			top_items[path] = item
			if(!worst_item || cmp_qdel_item_time(item, worst_item) > 0)
				worst_item = item
				worst_path = path
		else if(cmp_qdel_item_time(item, worst_item) < 0)
			top_items -= worst_path
			top_items[path] = item
			worst_item = null
			worst_path = null
			for(var/cand_path in top_items)
				var/datum/qdel_item/cand = top_items[cand_path]
				if(!worst_item || cmp_qdel_item_time(cand, worst_item) > 0)
					worst_item = cand
					worst_path = cand_path
		if(async)
			CHECK_TICK

	if(!length(top_items) || (async && SSdbcore.shutting_down))
		return
	sortTim(top_items, GLOBAL_PROC_REF(cmp_qdel_item_time), TRUE)

	var/list/hd_names = list()
	var/list/hd_by_name = list()
	for(var/path in top_items)
		var/datum/qdel_item/item = top_items[path]
		var/hd_name = truncate_text(path, 255)
		if(hd_by_name[hd_name])
			continue
		hd_by_name[hd_name] = item
		hd_names += hd_name

	if(!length(hd_names))
		return

	ensure_symbol_ids(PERF_SYMBOL_QDEL, hd_names, async = async)
	if(async && SSdbcore.shutting_down)
		return
	var/round_num = text2num(GLOB.round_id)
	var/list/rows = list()
	for(var/hd_name in hd_by_name)
		var/sym_id = symbol_ids["[PERF_SYMBOL_QDEL]:[hd_name]"]
		if(!sym_id)
			continue
		var/datum/qdel_item/item = hd_by_name[hd_name]
		rows += list(list(
			"round_id" = round_num,
			"symbol_id" = sym_id,
			"qdels" = item.qdels,
			"failures" = item.failures,
			"hard_deletes" = item.hard_deletes,
			"destroy_ms" = item.destroy_time,
			"hard_delete_ms" = item.hard_delete_time,
			"hard_delete_max_ms" = item.hard_delete_max,
			"slept_destroy" = item.slept_destroy,
		))
	if(length(rows))
		SSdbcore.MassInsert(
			format_table_name("perf_round_harddels"),
			rows,
			duplicate_key = TRUE,
			ignore_errors = TRUE,
			async = async,
		)

/datum/controller/subsystem/perf_analytics/proc/write_round_summary_metrics(ended = FALSE, async = TRUE)
	if(async && SSdbcore.shutting_down)
		return
	var/avg_players = snapshot_count > 0 ? (sum_players / snapshot_count) : length(GLOB.clients)
	var/avg_td = td_hist_total > 0 ? (td_10s_sum / td_hist_total) : (snapshot_count > 0 ? (sum_td / snapshot_count) : (SStime_track ? SStime_track.time_dilation_avg : 0))
	var/p50_td = compute_td_percentile(0.50)
	var/p95_td = compute_td_percentile(0.95)
	var/avg_maptick = snapshot_count > 0 ? (sum_maptick / snapshot_count) : MAPTICK_LAST_INTERNAL_TICK_USAGE
	var/avg_cpu = snapshot_count > 0 ? (sum_cpu / snapshot_count) : world.cpu
	var/avg_sendmaps_ms = snapshot_count > 0 ? (sum_sendmaps_ms / snapshot_count) : (SStime_track ? SStime_track.last_sendmaps_ms : 0)
	var/avg_air_ms = snapshot_count > 0 ? (sum_air_ms / snapshot_count) : ((SSair && SSair.can_fire) ? (SSair.cost * (world.tick_lag / max(SSair.wait, world.tick_lag))) : 0)
	var/avg_mc_ms = snapshot_count > 0 ? (sum_mc_ms / snapshot_count) : 0
	var/avg_unaccounted_ms = snapshot_count > 0 ? (sum_unaccounted_ms / snapshot_count) : 0

	var/end_columns = ended ? "ended_at = NOW(), end_state = :end_state, mode_result = :mode_result," : ""
	var/list/query_args = list(
		"duration_sec" = max(0, round(world.time * 0.1)),
		"init_total_ms" = max(0, Master.total_init_time_ms),
		"snapshot_count" = snapshot_count,
		"spike_count" = spike_count,
		"avg_players" = avg_players,
		"peak_players" = peak_players,
		"avg_td" = avg_td,
		"p50_td" = p50_td,
		"p95_td" = p95_td,
		"max_td" = max_td,
		"avg_maptick" = avg_maptick,
		"max_maptick" = max_maptick,
		"avg_cpu" = avg_cpu,
		"avg_sendmaps_ms" = avg_sendmaps_ms,
		"avg_air_ms" = avg_air_ms,
		"avg_mc_ms" = avg_mc_ms,
		"avg_unaccounted_ms" = avg_unaccounted_ms,
		"hard_deletes_total" = SSgarbage ? SSgarbage.totaldels : 0,
		"runtimes_total" = GLOB.total_runtimes,
		"runtimes_skipped_total" = GLOB.total_runtimes_skipped,
		"round_id" = text2num(GLOB.round_id),
	)
	if(ended)
		query_args["end_state"] = truncate_text(SSticker?.end_state, 64)
		query_args["mode_result"] = truncate_text(SSticker?.mode_result, 64)

	var/datum/db_query/query_update = SSdbcore.NewQuery({"
		UPDATE [format_table_name("perf_round_summary")]
		SET
			[end_columns]
			duration_sec = :duration_sec,
			init_total_ms = :init_total_ms,
			snapshot_count = :snapshot_count,
			spike_count = :spike_count,
			avg_players = :avg_players,
			peak_players = :peak_players,
			avg_td = :avg_td,
			p50_td = :p50_td,
			p95_td = :p95_td,
			max_td = :max_td,
			avg_maptick = :avg_maptick,
			max_maptick = :max_maptick,
			avg_cpu = :avg_cpu,
			avg_sendmaps_ms = :avg_sendmaps_ms,
			avg_air_ms = :avg_air_ms,
			avg_mc_ms = :avg_mc_ms,
			avg_unaccounted_ms = :avg_unaccounted_ms,
			hard_deletes_total = :hard_deletes_total,
			runtimes_total = :runtimes_total,
			runtimes_skipped_total = :runtimes_skipped_total
		WHERE round_id = :round_id
	"}, query_args, allow_during_shutdown = !async)
	if(!query_update)
		return
	query_update.Execute(async = async)
	qdel(query_update)

/// Returns a cached UI query payload if fresh, or null.
/datum/controller/subsystem/perf_analytics/proc/get_cached_result(cache_key)
	var/list/entry = query_cache[cache_key]
	if(!entry)
		return null
	if(world.time > entry["expires"])
		query_cache -= cache_key
		return null
	return entry["value"]

/// Stores a UI query payload in the bounded TTL cache.
/datum/controller/subsystem/perf_analytics/proc/set_cached_result(cache_key, value, ttl = PERF_UI_CACHE_TTL)
	if(!cache_key)
		return
	if(length(query_cache) >= PERF_UI_CACHE_MAX && isnull(query_cache[cache_key]))
		var/oldest_key = query_cache[1]
		query_cache -= oldest_key
	query_cache[cache_key] = list(
		"expires" = world.time + ttl,
		"value" = value,
	)
