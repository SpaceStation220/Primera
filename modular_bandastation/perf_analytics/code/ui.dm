#define PERF_SCHEMA_REQUIRED "Для Performance Analytics нужна схема БД BandaStation версии [DB_MAJOR_VERSION_220].[DB_MINOR_VERSION_220]. Примените миграции из SQL/bandastation/database_changelog.md."

ADMIN_VERB(perf_analytics_ui, R_SERVER|R_DEBUG, "Performance Analytics", "Open the Performance Analytics suite.", ADMIN_CATEGORY_DEBUG)
	if(SSdbcore.IsConnected() && !SSperf_analytics.schema_ready())
		to_chat(user, span_warning(PERF_SCHEMA_REQUIRED))
		return
	var/datum/perf_analytics_ui/viewer = SSperf_analytics.open_viewers[user.ckey]
	if(!istype(viewer) || QDELETED(viewer))
		viewer = new /datum/perf_analytics_ui(user.ckey)
		SSperf_analytics.open_viewers[user.ckey] = viewer
	viewer.ui_interact(user.mob)

/proc/cmp_perf_delta_abs_dsc(list/A, list/B)
	return abs(B["delta_ms"]) - abs(A["delta_ms"])

/// Per-admin controller datum for the Performance Analytics TGUI window.
/datum/perf_analytics_ui
	/// Ckey of the admin who opened this UI controller.
	var/owner_ckey
	/// TRUE while an asynchronous SQL query batch is in progress.
	var/loading = FALSE
	/// Last query or validation error message displayed in the UI.
	var/error_message = null
	/// Formatted server timestamp of the most recent completed data refresh.
	var/last_updated_at = null
	/// Currently selected top-level tab identifier.
	var/active_tab = "trends"

	/// Cached lists of maps and commits used to populate filter controls.
	var/list/catalog = list()
	/// Loaded round-level trend rows for the overview chart and table.
	var/list/trends = list()
	/// Loaded breakdown payload for the currently selected round.
	var/list/round_detail = null
	/// Loaded breakdown payload for the currently selected snapshot.
	var/list/snapshot_detail = null
	/// Loaded ranking rows for the active culprits category.
	var/list/culprits = list()
	/// Active culprits category ("procs", "subsystems", "harddels", or "spikes").
	var/culprits_kind = "subsystems"
	/// Loaded per-commit summary rows for the commits timeline and table.
	var/list/commits_summary = list()
	/// Loaded Commit A vs Commit B diff payload.
	var/list/commit_compare = null
	/// Loaded Testmerge PR A/B comparison rows.
	var/list/testmerges_ab = list()

	/// Most recent filter parameters used on the trends tab.
	var/list/last_trends_params = list("limit" = 60)
	/// Round ID most recently opened on the round inspection tab.
	var/last_round_id = null
	/// Most recent filter parameters used on the culprits tab.
	var/list/last_culprits_params = list("kind" = "subsystems")
	/// Most recent filter parameters used on the commits tab.
	var/list/last_commits_params = list("clean_only" = TRUE, "limit" = 40)
	/// World time of the last full cache-clearing catalog refresh.
	var/last_refresh_time = 0

/datum/perf_analytics_ui/New(ckey)
	. = ..()
	owner_ckey = ckey

/datum/perf_analytics_ui/Destroy()
	SStgui.close_uis(src)
	if(owner_ckey && SSperf_analytics?.open_viewers[owner_ckey] == src)
		SSperf_analytics.open_viewers -= owner_ckey
	return ..()

/datum/perf_analytics_ui/ui_state(mob/user)
	return ADMIN_STATE(R_SERVER|R_DEBUG)

/// Async queries and delayed full updates can outlive the viewer's admin rights.
/datum/perf_analytics_ui/proc/can_view(client/viewer)
	return !QDELETED(src) && viewer?.ckey == owner_ckey && check_rights_for(viewer, R_SERVER|R_DEBUG)

/datum/perf_analytics_ui/ui_status(mob/user, datum/ui_state/state)
	if(!can_view(user?.client))
		return UI_CLOSE
	return ..()

/datum/perf_analytics_ui/ui_interact(mob/user, datum/tgui/ui)
	ui ||= SStgui.get_open_ui(user, src)
	if(ui)
		SStgui.try_update_ui(user, src, ui)
		return
	ui = new(user, src, "PerfAnalytics")
	ui.set_autoupdate(FALSE)
	if(!ui.open())
		qdel(ui)
		if(!LAZYLEN(open_uis))
			qdel(src)
		return
	INVOKE_ASYNC(src, PROC_REF(load_initial_data))

/datum/perf_analytics_ui/ui_close(mob/user)
	var/valid_found = FALSE
	for(var/datum/tgui/open_ui as anything in open_uis)
		if(open_ui.user == user)
			continue
		valid_found = TRUE
		break
	if(!valid_found)
		qdel(src)
	return ..()

/datum/perf_analytics_ui/ui_static_data(mob/user)
	if(!can_view(user?.client))
		return list()
	var/list/data = list()
	data["db_connected"] = SSdbcore.IsConnected()
	data["analytics_enabled"] = SSperf_analytics.enabled
	data["current_round_id"] = GLOB.round_id ? text2num(GLOB.round_id) : null
	data["maps"] = catalog["maps"] || list()
	data["commits"] = catalog["commits"] || list()
	return data

/datum/perf_analytics_ui/ui_data(mob/user)
	if(!can_view(user?.client))
		return list()
	var/list/data = list()
	data["loading"] = loading
	data["error"] = error_message
	data["last_updated_at"] = last_updated_at
	data["active_tab"] = active_tab
	data["trends"] = trends
	data["round_detail"] = round_detail
	data["snapshot_detail"] = snapshot_detail
	data["culprits"] = culprits
	data["culprits_kind"] = culprits_kind
	data["commits_summary"] = commits_summary
	data["commit_compare"] = commit_compare
	data["testmerges_ab"] = testmerges_ab
	return data

/datum/perf_analytics_ui/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(!can_view(ui.user?.client) || !islist(params))
		return TRUE

	switch(action)
		if("set_tab")
			var/next_tab = params["tab"]
			if(next_tab in list("trends", "round", "culprits", "commits"))
				active_tab = next_tab
			return TRUE
		if("refresh_catalog")
			if(!loading)
				INVOKE_ASYNC(src, PROC_REF(execute_action), "refresh_catalog", params.Copy())
			return TRUE
		if("load_trends", "load_round", "load_snapshot", "load_culprits", "load_commits", "compare_commits", "load_testmerges")
			if(!loading)
				INVOKE_ASYNC(src, PROC_REF(execute_action), action, params.Copy())
			return TRUE
	return FALSE

/datum/perf_analytics_ui/proc/load_initial_data()
	if(QDELETED(src) || loading || !SSdbcore.IsConnected())
		return
	loading = TRUE
	error_message = null
	SStgui.update_uis(src)
	try
		fetch_catalog()
		update_static_data_for_all_viewers()
		fetch_trends(last_trends_params)
		if(GLOB.round_id)
			last_round_id = text2num(GLOB.round_id)
			fetch_round(last_round_id, quiet = TRUE)
		last_updated_at = time2text(world.realtime, "hh:mm:ss")
	catch(var/exception/err)
		error_message = "Unexpected error: [err]"
	loading = FALSE
	if(!QDELETED(src))
		SStgui.update_uis(src)

/datum/perf_analytics_ui/proc/execute_action(action, list/params)
	if(QDELETED(src))
		return
	loading = TRUE
	error_message = null
	SStgui.update_uis(src)
	try
		switch(action)
			if("refresh_catalog")
				var/can_clear = (world.time - last_refresh_time) >= PERF_UI_REFRESH_COOLDOWN
				if(can_clear)
					last_refresh_time = world.time
					SSperf_analytics.query_cache.Cut()
				fetch_catalog(force = can_clear)
				update_static_data_for_all_viewers()
				if(active_tab == "trends")
					fetch_trends(last_trends_params)
				else if(active_tab == "round" && last_round_id)
					fetch_round(last_round_id)
				else if(active_tab == "culprits")
					fetch_culprits(last_culprits_params)
				else if(active_tab == "commits")
					fetch_commits(last_commits_params)
			if("load_trends")
				active_tab = "trends"
				last_trends_params = params
				fetch_trends(params)
			if("load_round")
				var/rid = text2num(params["round_id"])
				if(!rid || rid <= 0)
					error_message = "Invalid round_id."
				else
					active_tab = "round"
					last_round_id = rid
					fetch_round(rid)
			if("load_snapshot")
				var/sid = text2num(params["snapshot_id"])
				if(!sid || sid <= 0)
					error_message = "Invalid snapshot_id."
				else
					fetch_snapshot(sid)
			if("load_culprits")
				active_tab = "culprits"
				last_culprits_params = params
				fetch_culprits(params)
			if("load_commits")
				active_tab = "commits"
				last_commits_params = params
				fetch_commits(params)
			if("compare_commits")
				fetch_commit_compare(params)
			if("load_testmerges")
				fetch_testmerges(params)
		last_updated_at = time2text(world.realtime, "hh:mm:ss")
	catch(var/exception/err)
		error_message = "Query error: [err]"
	loading = FALSE
	if(!QDELETED(src))
		SStgui.update_uis(src)

/datum/perf_analytics_ui/proc/run_query_rows(sql, list/arguments = null)
	if(!can_view(GLOB.directory[owner_ckey]))
		return null
	if(!SSdbcore.IsConnected() || SSdbcore.shutting_down)
		error_message = "Database is not connected."
		return null
	if(!SSperf_analytics.schema_ready())
		error_message = PERF_SCHEMA_REQUIRED
		return null
	if(length(SSdbcore.queries_standby) >= CONFIG_GET(number/perf_analytics_max_standby_queries))
		error_message = "База данных перегружена (очередь запросов заполнена). Повторите попытку позже."
		return null
	var/datum/db_query/query = SSdbcore.NewQuery(sql, arguments)
	if(!query)
		return null
	if(!query.Execute())
		error_message = "Ошибка запроса. Подробности в журнале SQL сервера."
		qdel(query)
		return null
	if(!can_view(GLOB.directory[owner_ckey]))
		qdel(query)
		return null
	var/list/rows = list()
	while(query.NextRow())
		rows += list(query.item.Copy())
	qdel(query)
	return rows

#undef PERF_SCHEMA_REQUIRED

/datum/perf_analytics_ui/proc/sanitize_date(value)
	if(!istext(value) || !length(value))
		return null
	if(!SSperf_analytics.date_re)
		SSperf_analytics.date_re = regex(@"^\d{4}-\d{2}-\d{2}$")
	if(!SSperf_analytics.date_re.Find(value))
		return null
	return value

/datum/perf_analytics_ui/proc/sanitize_commit(value)
	if(!istext(value) || !length(value))
		return null
	if(!SSperf_analytics.sha_re)
		SSperf_analytics.sha_re = regex(@"^[0-9a-fA-F]{4,40}$")
	if(!SSperf_analytics.sha_re.Find(value))
		return null
	return LOWER_TEXT(value)

/datum/perf_analytics_ui/proc/build_player_bucket_sql(bucket, alias_prefix = "")
	switch(bucket)
		if("0-40")
			return "[alias_prefix]avg_players < 40"
		if("40-80")
			return "[alias_prefix]avg_players >= 40 AND [alias_prefix]avg_players < 80"
		if("80-120")
			return "[alias_prefix]avg_players >= 80 AND [alias_prefix]avg_players < 120"
		if("120+")
			return "[alias_prefix]avg_players >= 120"
	return null

/// Normalizes incoming TGUI round filter parameters for SQL queries and cache keys.
/datum/perf_analytics_ui/proc/parse_round_filters(list/params, default_clean = FALSE)
	var/raw_from = text2num(params["round_from"])
	var/raw_to = text2num(params["round_to"])
	var/raw_map = params["map_name"]
	var/raw_bucket = params["player_bucket"]
	return list(
		"round_from" = (raw_from && raw_from > 0) ? round(raw_from) : null,
		"round_to" = (raw_to && raw_to > 0) ? round(raw_to) : null,
		"date_from" = sanitize_date(params["date_from"]),
		"date_to" = sanitize_date(params["date_to"]),
		"map_name" = (istext(raw_map) && length(raw_map) && raw_map != "all") ? copytext_char(raw_map, 1, 65) : null,
		"clean_only" = isnull(params["clean_only"]) ? default_clean : !!text2num("[params["clean_only"]]"),
		"player_bucket" = (raw_bucket in list("0-40", "40-80", "80-120", "120+")) ? raw_bucket : null,
	)

/datum/perf_analytics_ui/proc/build_round_where(list/params, alias_prefix = "", default_clean = FALSE)
	var/list/parsed = parse_round_filters(params, default_clean)
	var/list/clauses = list()
	var/list/query_args = list()

	if(parsed["round_from"])
		clauses += "[alias_prefix]round_id >= :round_from"
		query_args["round_from"] = parsed["round_from"]

	if(parsed["round_to"])
		clauses += "[alias_prefix]round_id <= :round_to"
		query_args["round_to"] = parsed["round_to"]

	if(parsed["date_from"])
		clauses += "[alias_prefix]started_at >= CONCAT(:date_from, ' 00:00:00')"
		query_args["date_from"] = parsed["date_from"]

	if(parsed["date_to"])
		clauses += "[alias_prefix]started_at <= CONCAT(:date_to, ' 23:59:59')"
		query_args["date_to"] = parsed["date_to"]

	if(parsed["map_name"])
		clauses += "[alias_prefix]map_name = :map_name"
		query_args["map_name"] = parsed["map_name"]

	if(parsed["clean_only"])
		clauses += "[alias_prefix]has_testmerges = 0"

	var/bucket_sql = build_player_bucket_sql(parsed["player_bucket"], alias_prefix)
	if(bucket_sql)
		clauses += bucket_sql

	return list("clauses" = clauses, "args" = query_args)

/datum/perf_analytics_ui/proc/build_filter_cache_key(prefix, list/params, default_clean = FALSE, extra = "")
	var/list/parsed = parse_round_filters(params, default_clean)
	var/list/parts = list(
		prefix,
		parsed["round_from"] || "",
		parsed["round_to"] || "",
		parsed["date_from"] || "",
		parsed["date_to"] || "",
		parsed["map_name"] || "all",
		parsed["clean_only"] ? 1 : 0,
		parsed["player_bucket"] || "all",
		extra,
	)
	return parts.Join(":")

/datum/perf_analytics_ui/proc/fetch_catalog(force = FALSE)
	if(!force)
		var/list/cached = SSperf_analytics.get_cached_result("catalog")
		if(cached)
			catalog = cached
			return

	var/t_summary = format_table_name("perf_round_summary")

	var/list/map_rows = run_query_rows("SELECT DISTINCT map_name FROM [t_summary] WHERE map_name IS NOT NULL AND map_name != '' ORDER BY map_name ASC LIMIT 50")
	if(isnull(map_rows))
		return
	var/list/maps = list()
	for(var/list/row in map_rows)
		maps += row[1]

	var/list/commit_rows = run_query_rows("SELECT master_commit, DATE_FORMAT(MAX(started_at), '%Y-%m-%d %H:%i') AS last_seen, COUNT(*) AS rounds FROM [t_summary] WHERE master_commit IS NOT NULL AND master_commit != '' GROUP BY master_commit ORDER BY MAX(started_at) DESC LIMIT 50")
	if(isnull(commit_rows))
		return
	var/list/commits = list()
	for(var/list/row in commit_rows)
		commits += list(list(
			"commit" = row[1],
			"last_seen" = row[2],
			"rounds" = text2num(row[3]) || 0,
		))

	catalog = list(
		"maps" = maps,
		"commits" = commits,
	)
	SSperf_analytics.set_cached_result("catalog", catalog, 60 SECONDS)

/datum/perf_analytics_ui/proc/fetch_trends(list/params)
	var/limit = clamp(round(text2num(params["limit"]) || 60), 1, PERF_UI_TRENDS_MAX_LIMIT)
	var/cache_key = build_filter_cache_key("trends", params, FALSE, "[limit]")
	var/list/cached = SSperf_analytics.get_cached_result(cache_key)
	if(cached)
		trends = cached
		return

	var/list/filter_info = build_round_where(params)
	var/list/clauses = filter_info["clauses"]
	var/list/query_args = filter_info["args"]
	query_args["limit"] = limit
	var/where_sql = length(clauses) ? "WHERE [clauses.Join(" AND ")]" : ""

	var/t_summary = format_table_name("perf_round_summary")
	var/list/rows = run_query_rows({"
		SELECT round_id, DATE_FORMAT(started_at, '%Y-%m-%d %H:%i'), duration_sec, map_name,
			master_commit, has_testmerges, testmerge_count, init_total_ms, snapshot_count, spike_count,
			avg_players, peak_players, avg_td, p50_td, p95_td, max_td, avg_maptick, max_maptick, avg_cpu,
			avg_sendmaps_ms, avg_air_ms, avg_mc_ms, avg_unaccounted_ms, hard_deletes_total, runtimes_total
		FROM [t_summary]
		[where_sql]
		ORDER BY round_id DESC
		LIMIT :limit
	"}, query_args)
	if(isnull(rows))
		return

	var/list/points = list()
	for(var/i in length(rows) to 1 step -1)
		var/list/row = rows[i]
		points += list(list(
			"round_id" = text2num(row[1]) || 0,
			"started_at" = row[2],
			"duration_sec" = text2num(row[3]) || 0,
			"map_name" = row[4],
			"master_commit" = row[5],
			"has_testmerges" = !!text2num(row[6]),
			"testmerge_count" = text2num(row[7]) || 0,
			"init_total_ms" = text2num(row[8]) || 0,
			"snapshot_count" = text2num(row[9]) || 0,
			"spike_count" = text2num(row[10]) || 0,
			"avg_players" = round(text2num(row[11]) || 0, 0.1),
			"peak_players" = text2num(row[12]) || 0,
			"avg_td" = round(text2num(row[13]) || 0, 0.01),
			"p50_td" = round(text2num(row[14]) || 0, 0.01),
			"p95_td" = round(text2num(row[15]) || 0, 0.01),
			"max_td" = round(text2num(row[16]) || 0, 0.01),
			"avg_maptick" = round(text2num(row[17]) || 0, 0.01),
			"max_maptick" = round(text2num(row[18]) || 0, 0.01),
			"avg_cpu" = round(text2num(row[19]) || 0, 0.01),
			"avg_sendmaps_ms" = round(text2num(row[20]) || 0, 0.01),
			"avg_air_ms" = round(text2num(row[21]) || 0, 0.01),
			"avg_mc_ms" = round(text2num(row[22]) || 0, 0.01),
			"avg_unaccounted_ms" = round(text2num(row[23]) || 0, 0.01),
			"hard_deletes_total" = text2num(row[24]) || 0,
			"runtimes_total" = text2num(row[25]) || 0,
		))

	trends = points
	SSperf_analytics.set_cached_result(cache_key, points)

/datum/perf_analytics_ui/proc/fetch_round(round_id, quiet = FALSE)
	var/t_summary = format_table_name("perf_round_summary")
	var/t_tm = format_table_name("perf_round_testmerges")
	var/t_snap = format_table_name("perf_snapshot")
	var/t_events = format_table_name("perf_events")
	var/t_rss = format_table_name("perf_round_subsystems")
	var/t_rprocs = format_table_name("perf_round_procs")
	var/t_rhd = format_table_name("perf_round_harddels")
	var/t_dict = format_table_name("perf_symbol_dict")

	var/list/summary_rows = run_query_rows({"
		SELECT round_id, DATE_FORMAT(started_at, '%Y-%m-%d %H:%i:%s'), DATE_FORMAT(ended_at, '%Y-%m-%d %H:%i:%s'),
			duration_sec, map_name, end_state, mode_result, master_commit, head_commit,
			has_testmerges, testmerge_count, byond_version, init_total_ms, snapshot_count, spike_count,
			avg_players, peak_players, avg_td, p50_td, p95_td, max_td, avg_maptick, max_maptick, avg_cpu,
			avg_sendmaps_ms, avg_air_ms, avg_mc_ms, avg_unaccounted_ms,
			hard_deletes_total, runtimes_total, runtimes_skipped_total
		FROM [t_summary]
		WHERE round_id = :round_id
		LIMIT 1
	"}, list("round_id" = round_id))
	if(isnull(summary_rows))
		return
	if(!length(summary_rows))
		round_detail = null
		snapshot_detail = null
		if(!quiet)
			error_message = "No performance summary found for round #[round_id]."
		return

	var/list/sr = summary_rows[1]
	var/list/summary = list(
		"round_id" = text2num(sr[1]) || 0,
		"started_at" = sr[2],
		"ended_at" = sr[3],
		"duration_sec" = text2num(sr[4]) || 0,
		"map_name" = sr[5],
		"end_state" = sr[6],
		"mode_result" = sr[7],
		"master_commit" = sr[8],
		"head_commit" = sr[9],
		"has_testmerges" = !!text2num(sr[10]),
		"testmerge_count" = text2num(sr[11]) || 0,
		"byond_version" = sr[12],
		"init_total_ms" = text2num(sr[13]) || 0,
		"snapshot_count" = text2num(sr[14]) || 0,
		"spike_count" = text2num(sr[15]) || 0,
		"avg_players" = round(text2num(sr[16]) || 0, 0.1),
		"peak_players" = text2num(sr[17]) || 0,
		"avg_td" = round(text2num(sr[18]) || 0, 0.01),
		"p50_td" = round(text2num(sr[19]) || 0, 0.01),
		"p95_td" = round(text2num(sr[20]) || 0, 0.01),
		"max_td" = round(text2num(sr[21]) || 0, 0.01),
		"avg_maptick" = round(text2num(sr[22]) || 0, 0.01),
		"max_maptick" = round(text2num(sr[23]) || 0, 0.01),
		"avg_cpu" = round(text2num(sr[24]) || 0, 0.01),
		"avg_sendmaps_ms" = round(text2num(sr[25]) || 0, 0.01),
		"avg_air_ms" = round(text2num(sr[26]) || 0, 0.01),
		"avg_mc_ms" = round(text2num(sr[27]) || 0, 0.01),
		"avg_unaccounted_ms" = round(text2num(sr[28]) || 0, 0.01),
		"hard_deletes_total" = text2num(sr[29]) || 0,
		"runtimes_total" = text2num(sr[30]) || 0,
		"runtimes_skipped_total" = text2num(sr[31]) || 0,
	)

	var/list/tm_rows = run_query_rows(
		"SELECT pr_number, pr_commit, pr_title, pr_author FROM [t_tm] WHERE round_id = :round_id ORDER BY pr_number ASC",
		list("round_id" = round_id),
	)
	if(isnull(tm_rows))
		return
	var/list/tms = list()
	for(var/list/row in tm_rows)
		tms += list(list(
			"pr_number" = text2num(row[1]) || 0,
			"pr_commit" = row[2],
			"pr_title" = row[3],
			"pr_author" = row[4],
		))

	var/list/snap_rows = run_query_rows({"
		SELECT id, DATE_FORMAT(recorded_at, '%H:%i:%s'), round_time_ds, trigger_type, drift_delta_ds,
			players, living_mobs, dead_mobs, td, td_avg, tickdrift, maptick, world_cpu,
			mc_total_ms, sendmaps_ms, air_ms, unaccounted_ms, timers_count, db_queries_delta,
			db_active, db_standby, hard_deletes_delta, gc_total_delta, runtimes_delta,
			runtimes_skipped_delta, machines_processing, air_active_turfs, air_excited_groups,
			air_hotspots, procs_ingested
		FROM [t_snap]
		WHERE round_id = :round_id
		ORDER BY id ASC
		LIMIT :limit
	"}, list("round_id" = round_id, "limit" = PERF_UI_SNAPSHOTS_MAX_LIMIT))
	if(isnull(snap_rows))
		return
	var/list/snapshots = list()
	for(var/list/row in snap_rows)
		snapshots += list(list(
			"id" = text2num(row[1]) || 0,
			"recorded_at" = row[2],
			"round_time_ds" = text2num(row[3]) || 0,
			"trigger_type" = text2num(row[4]) || PERF_TRIGGER_PERIODIC,
			"drift_delta_ds" = round(text2num(row[5]) || 0, 0.1),
			"players" = text2num(row[6]) || 0,
			"living_mobs" = text2num(row[7]) || 0,
			"dead_mobs" = text2num(row[8]) || 0,
			"td" = round(text2num(row[9]) || 0, 0.01),
			"td_avg" = round(text2num(row[10]) || 0, 0.01),
			"tickdrift" = round(text2num(row[11]) || 0, 0.1),
			"maptick" = round(text2num(row[12]) || 0, 0.01),
			"world_cpu" = round(text2num(row[13]) || 0, 0.01),
			"mc_total_ms" = round(text2num(row[14]) || 0, 0.01),
			"sendmaps_ms" = round(text2num(row[15]) || 0, 0.01),
			"air_ms" = round(text2num(row[16]) || 0, 0.01),
			"unaccounted_ms" = round(text2num(row[17]) || 0, 0.01),
			"timers_count" = text2num(row[18]) || 0,
			"db_queries_delta" = text2num(row[19]) || 0,
			"db_active" = text2num(row[20]) || 0,
			"db_standby" = text2num(row[21]) || 0,
			"hard_deletes_delta" = text2num(row[22]) || 0,
			"gc_total_delta" = text2num(row[23]) || 0,
			"runtimes_delta" = text2num(row[24]) || 0,
			"runtimes_skipped_delta" = text2num(row[25]) || 0,
			"machines_processing" = text2num(row[26]) || 0,
			"air_active_turfs" = text2num(row[27]) || 0,
			"air_excited_groups" = text2num(row[28]) || 0,
			"air_hotspots" = text2num(row[29]) || 0,
			"procs_ingested" = !!text2num(row[30]),
		))

	var/list/event_rows = run_query_rows(
		"SELECT id, DATE_FORMAT(recorded_at, '%H:%i:%s'), round_time_ds, category, label, details FROM [t_events] WHERE round_id = :round_id ORDER BY id ASC LIMIT 200",
		list("round_id" = round_id),
	)
	if(isnull(event_rows))
		return
	var/list/events = list()
	for(var/list/row in event_rows)
		events += list(list(
			"id" = text2num(row[1]) || 0,
			"recorded_at" = row[2],
			"round_time_ds" = text2num(row[3]) || 0,
			"category" = row[4],
			"label" = row[5],
			"details" = row[6],
		))

	var/list/ss_rows = run_query_rows({"
		SELECT d.name, rs.init_ms, rs.avg_cost_ms, rs.max_cost_ms, rs.avg_tick_usage,
			rs.max_tick_overrun, rs.slept_total, rs.fires_total
		FROM [t_rss] rs
		INNER JOIN [t_dict] d ON d.id = rs.symbol_id
		WHERE rs.round_id = :round_id
		ORDER BY rs.avg_cost_ms DESC, rs.init_ms DESC
	"}, list("round_id" = round_id))
	if(isnull(ss_rows))
		return
	if(!length(ss_rows))
		var/t_ss = format_table_name("perf_snapshot_subsystems")
		ss_rows = run_query_rows({"
			SELECT d.name, 0, AVG(ss.cost_ms), MAX(ss.cost_ms), AVG(ss.tick_usage),
				MAX(ss.tick_overrun), SUM(ss.slept_delta) + 0e0, SUM(ss.fires_delta) + 0e0
			FROM [t_ss] ss
			INNER JOIN [t_snap] s ON s.id = ss.snapshot_id
			INNER JOIN [t_dict] d ON d.id = ss.symbol_id
			WHERE s.round_id = :round_id
			GROUP BY d.id, d.name
			ORDER BY AVG(ss.cost_ms) DESC
		"}, list("round_id" = round_id))
		if(isnull(ss_rows))
			return
	var/list/subsystems = list()
	for(var/list/row in ss_rows)
		subsystems += list(list(
			"name" = row[1],
			"init_ms" = round(text2num(row[2]) || 0, 0.1),
			"avg_cost_ms" = round(text2num(row[3]) || 0, 0.01),
			"max_cost_ms" = round(text2num(row[4]) || 0, 0.01),
			"avg_tick_usage" = round(text2num(row[5]) || 0, 0.01),
			"max_tick_overrun" = round(text2num(row[6]) || 0, 0.01),
			"slept_total" = text2num(row[7]) || 0,
			"fires_total" = text2num(row[8]) || 0,
		))

	var/list/procs_round = fetch_round_procs_phase(t_rprocs, t_dict, round_id, PERF_PHASE_ROUND, 40)
	if(isnull(procs_round))
		return
	var/list/procs_init = fetch_round_procs_phase(t_rprocs, t_dict, round_id, PERF_PHASE_INIT, 20)
	if(isnull(procs_init))
		return
	var/list/sendmaps_round = fetch_round_procs_phase(t_rprocs, t_dict, round_id, PERF_PHASE_SENDMAPS, 25)
	if(isnull(sendmaps_round))
		return

	var/list/hd_rows = run_query_rows({"
		SELECT d.name, rh.qdels, rh.failures, rh.hard_deletes, rh.destroy_ms,
			rh.hard_delete_ms, rh.hard_delete_max_ms, rh.slept_destroy
		FROM [t_rhd] rh
		INNER JOIN [t_dict] d ON d.id = rh.symbol_id
		WHERE rh.round_id = :round_id
		ORDER BY rh.hard_delete_ms DESC, rh.destroy_ms DESC
		LIMIT 25
	"}, list("round_id" = round_id))
	if(isnull(hd_rows))
		return
	var/list/harddels = list()
	for(var/list/row in hd_rows)
		harddels += list(list(
			"name" = row[1],
			"qdels" = text2num(row[2]) || 0,
			"failures" = text2num(row[3]) || 0,
			"hard_deletes" = text2num(row[4]) || 0,
			"destroy_ms" = round(text2num(row[5]) || 0, 0.01),
			"hard_delete_ms" = round(text2num(row[6]) || 0, 0.01),
			"hard_delete_max_ms" = round(text2num(row[7]) || 0, 0.01),
			"slept_destroy" = text2num(row[8]) || 0,
		))

	snapshot_detail = null
	round_detail = list(
		"summary" = summary,
		"testmerges" = tms,
		"snapshots" = snapshots,
		"events" = events,
		"subsystems" = subsystems,
		"procs_round" = procs_round,
		"procs_init" = procs_init,
		"sendmaps" = sendmaps_round,
		"harddels" = harddels,
	)

/datum/perf_analytics_ui/proc/fetch_round_procs_phase(t_rprocs, t_dict, round_id, phase, limit)
	var/list/rows = run_query_rows({"
		SELECT d.name, rp.self_ms, rp.total_ms, rp.real_ms, rp.over_ms, rp.calls
		FROM [t_rprocs] rp
		INNER JOIN [t_dict] d ON d.id = rp.symbol_id
		WHERE rp.round_id = :round_id AND rp.phase = :phase
		ORDER BY rp.self_ms DESC
		LIMIT :limit
	"}, list("round_id" = round_id, "phase" = phase, "limit" = limit))
	if(isnull(rows))
		return null
	var/list/procs = list()
	for(var/list/row in rows)
		procs += list(list(
			"name" = row[1],
			"self_ms" = round(text2num(row[2]) || 0, 0.01),
			"total_ms" = round(text2num(row[3]) || 0, 0.01),
			"real_ms" = round(text2num(row[4]) || 0, 0.01),
			"over_ms" = round(text2num(row[5]) || 0, 0.01),
			"calls" = text2num(row[6]) || 0,
		))
	return procs

/datum/perf_analytics_ui/proc/fetch_snapshot(snapshot_id)
	var/t_snap = format_table_name("perf_snapshot")
	var/t_ss = format_table_name("perf_snapshot_subsystems")
	var/t_sp = format_table_name("perf_snapshot_procs")
	var/t_dict = format_table_name("perf_symbol_dict")

	var/list/hdr_rows = run_query_rows({"
		SELECT id, round_id, DATE_FORMAT(recorded_at, '%Y-%m-%d %H:%i:%s'), round_time_ds,
			trigger_type, drift_delta_ds, players, td, maptick, world_cpu,
			mc_total_ms, sendmaps_ms, air_ms, unaccounted_ms, hard_deletes_delta,
			runtimes_delta, procs_ingested
		FROM [t_snap]
		WHERE id = :snapshot_id
		LIMIT 1
	"}, list("snapshot_id" = snapshot_id))
	if(isnull(hdr_rows))
		return
	if(!length(hdr_rows))
		snapshot_detail = null
		error_message = "Snapshot #[snapshot_id] not found."
		return

	var/list/hr = hdr_rows[1]
	var/list/ss_rows = run_query_rows({"
		SELECT d.name, ss.cost_ms, ss.tick_usage, ss.tick_overrun, ss.ticks, ss.slept_delta, ss.fires_delta
		FROM [t_ss] ss
		INNER JOIN [t_dict] d ON d.id = ss.symbol_id
		WHERE ss.snapshot_id = :snapshot_id
		ORDER BY ss.cost_ms DESC
		LIMIT 40
	"}, list("snapshot_id" = snapshot_id))
	if(isnull(ss_rows))
		return
	var/list/subsystems = list()
	for(var/list/row in ss_rows)
		subsystems += list(list(
			"name" = row[1],
			"cost_ms" = round(text2num(row[2]) || 0, 0.01),
			"tick_usage" = round(text2num(row[3]) || 0, 0.01),
			"tick_overrun" = round(text2num(row[4]) || 0, 0.01),
			"ticks" = round(text2num(row[5]) || 0, 0.1),
			"slept_delta" = text2num(row[6]) || 0,
			"fires_delta" = text2num(row[7]) || 0,
		))

	var/list/procs = fetch_snapshot_procs_by_kind(t_sp, t_dict, snapshot_id, PERF_SYMBOL_PROC, 40)
	if(isnull(procs))
		return
	var/list/sendmaps = fetch_snapshot_procs_by_kind(t_sp, t_dict, snapshot_id, PERF_SYMBOL_SENDMAPS, 25)
	if(isnull(sendmaps))
		return

	snapshot_detail = list(
		"id" = text2num(hr[1]) || 0,
		"round_id" = text2num(hr[2]) || 0,
		"recorded_at" = hr[3],
		"round_time_ds" = text2num(hr[4]) || 0,
		"trigger_type" = text2num(hr[5]) || PERF_TRIGGER_PERIODIC,
		"drift_delta_ds" = round(text2num(hr[6]) || 0, 0.1),
		"players" = text2num(hr[7]) || 0,
		"td" = round(text2num(hr[8]) || 0, 0.01),
		"maptick" = round(text2num(hr[9]) || 0, 0.01),
		"world_cpu" = round(text2num(hr[10]) || 0, 0.01),
		"mc_total_ms" = round(text2num(hr[11]) || 0, 0.01),
		"sendmaps_ms" = round(text2num(hr[12]) || 0, 0.01),
		"air_ms" = round(text2num(hr[13]) || 0, 0.01),
		"unaccounted_ms" = round(text2num(hr[14]) || 0, 0.01),
		"hard_deletes_delta" = text2num(hr[15]) || 0,
		"runtimes_delta" = text2num(hr[16]) || 0,
		"procs_ingested" = !!text2num(hr[17]),
		"subsystems" = subsystems,
		"procs" = procs,
		"sendmaps" = sendmaps,
	)

/datum/perf_analytics_ui/proc/fetch_snapshot_procs_by_kind(t_sp, t_dict, snapshot_id, sym_kind, limit)
	var/list/rows = run_query_rows({"
		SELECT d.name, sp.self_ms, sp.total_ms, sp.real_ms, sp.over_ms, sp.calls
		FROM [t_sp] sp
		INNER JOIN [t_dict] d ON d.id = sp.symbol_id
		WHERE sp.snapshot_id = :snapshot_id AND d.kind = :sym_kind
		ORDER BY sp.self_ms DESC
		LIMIT :limit
	"}, list("snapshot_id" = snapshot_id, "sym_kind" = sym_kind, "limit" = limit))
	if(isnull(rows))
		return null
	var/list/items = list()
	for(var/list/row in rows)
		items += list(list(
			"name" = row[1],
			"self_ms" = round(text2num(row[2]) || 0, 0.01),
			"total_ms" = round(text2num(row[3]) || 0, 0.01),
			"real_ms" = round(text2num(row[4]) || 0, 0.01),
			"over_ms" = round(text2num(row[5]) || 0, 0.01),
			"calls" = text2num(row[6]) || 0,
		))
	return items

/datum/perf_analytics_ui/proc/fetch_culprits(list/params)
	var/kind = params["kind"]
	if(!(kind in list("procs", "subsystems", "harddels", "spikes")))
		kind = "procs"
	culprits_kind = kind

	var/round_limit = params["round_limit"]
	var/norm_round_limit = (round_limit in list(10, 30, 60)) ? round_limit : 0
	var/cache_key = build_filter_cache_key("culprits", params, FALSE, "[kind]:[norm_round_limit]")
	var/list/cached = SSperf_analytics.get_cached_result(cache_key)
	if(cached)
		culprits = cached
		return

	var/list/filter_info = build_round_where(params, "r.")
	var/list/clauses = filter_info["clauses"]
	var/list/query_args = filter_info["args"]
	query_args["limit"] = PERF_UI_CULPRITS_LIMIT

	var/t_summary = format_table_name("perf_round_summary")
	if(!query_args["round_from"] && !query_args["round_to"] && !query_args["date_from"] && !query_args["date_to"])
		if(norm_round_limit)
			// Limit matching rounds before aggregation. The outer LIMIT only caps the ranked results.
			var/preset_where = length(clauses) ? "WHERE [clauses.Join(" AND ")]" : ""
			t_summary = "(SELECT r.round_id, r.map_name, r.snapshot_count FROM [t_summary] r [preset_where] ORDER BY r.round_id DESC LIMIT :round_limit)"
			query_args["round_limit"] = norm_round_limit
			clauses.Cut()
		else
			clauses += "r.started_at >= CURRENT_DATE - INTERVAL 7 DAY"
	var/t_dict = format_table_name("perf_symbol_dict")
	var/list/items = list()

	switch(kind)
		if("procs")
			var/t_rprocs = format_table_name("perf_round_procs")
			var/extra_where = length(clauses) ? "AND [clauses.Join(" AND ")]" : ""
			var/list/rows = run_query_rows({"
				SELECT d.name, SUM(rp.self_ms) AS sum_self, SUM(rp.total_ms) AS sum_total,
					SUM(rp.over_ms) AS sum_over, SUM(rp.calls) + 0e0 AS sum_calls,
					COUNT(DISTINCT rp.round_id) AS rounds, MAX(rp.self_ms) AS max_self,
					CAST(SUBSTRING_INDEX(GROUP_CONCAT(rp.round_id ORDER BY rp.self_ms DESC), ',', 1) AS UNSIGNED) AS worst_round_id
				FROM [t_rprocs] rp
				INNER JOIN [t_summary] r ON r.round_id = rp.round_id
				INNER JOIN [t_dict] d ON d.id = rp.symbol_id
				WHERE rp.phase = [PERF_PHASE_ROUND] [extra_where]
				GROUP BY d.id, d.name
				ORDER BY sum_self DESC
				LIMIT :limit
			"}, query_args)
			if(isnull(rows))
				return
			for(var/list/row in rows)
				items += list(list(
					"name" = row[1],
					"sum_self_ms" = round(text2num(row[2]) || 0, 0.01),
					"sum_total_ms" = round(text2num(row[3]) || 0, 0.01),
					"sum_over_ms" = round(text2num(row[4]) || 0, 0.01),
					"sum_calls" = text2num(row[5]) || 0,
					"rounds" = text2num(row[6]) || 0,
					"max_self_ms" = round(text2num(row[7]) || 0, 0.01),
					"worst_round_id" = text2num(row[8]) || 0,
				))
		if("subsystems")
			var/t_rss = format_table_name("perf_round_subsystems")
			var/where_sql = length(clauses) ? "WHERE [clauses.Join(" AND ")]" : ""
			var/list/rows = run_query_rows({"
				SELECT d.name,
					SUM(rs.avg_cost_ms * GREATEST(r.snapshot_count, 1)) / GREATEST(SUM(GREATEST(r.snapshot_count, 1)), 1) AS avg_cost,
					MAX(rs.max_cost_ms) AS max_cost,
					AVG(rs.init_ms) AS avg_init, SUM(rs.slept_total) + 0e0 AS sum_slept,
					COUNT(DISTINCT rs.round_id) AS rounds,
					CAST(SUBSTRING_INDEX(GROUP_CONCAT(rs.round_id ORDER BY rs.max_cost_ms DESC), ',', 1) AS UNSIGNED) AS worst_round_id
				FROM [t_rss] rs
				INNER JOIN [t_summary] r ON r.round_id = rs.round_id
				INNER JOIN [t_dict] d ON d.id = rs.symbol_id
				[where_sql]
				GROUP BY d.id, d.name
				ORDER BY avg_cost DESC
				LIMIT :limit
			"}, query_args)
			if(isnull(rows))
				return
			for(var/list/row in rows)
				items += list(list(
					"name" = row[1],
					"avg_cost_ms" = round(text2num(row[2]) || 0, 0.01),
					"max_cost_ms" = round(text2num(row[3]) || 0, 0.01),
					"avg_init_ms" = round(text2num(row[4]) || 0, 0.1),
					"sum_slept" = text2num(row[5]) || 0,
					"rounds" = text2num(row[6]) || 0,
					"worst_round_id" = text2num(row[7]) || 0,
				))
		if("harddels")
			var/t_rhd = format_table_name("perf_round_harddels")
			var/where_sql = length(clauses) ? "WHERE [clauses.Join(" AND ")]" : ""
			var/list/rows = run_query_rows({"
				SELECT d.name, SUM(rh.hard_delete_ms) AS sum_hd_ms, MAX(rh.hard_delete_max_ms) AS max_hd_ms,
					SUM(rh.hard_deletes) + 0e0 AS sum_hds, SUM(rh.failures) + 0e0 AS sum_failures,
					SUM(rh.destroy_ms) AS sum_destroy_ms, COUNT(DISTINCT rh.round_id) AS rounds,
					CAST(SUBSTRING_INDEX(GROUP_CONCAT(rh.round_id ORDER BY rh.hard_delete_ms DESC), ',', 1) AS UNSIGNED) AS worst_round_id
				FROM [t_rhd] rh
				INNER JOIN [t_summary] r ON r.round_id = rh.round_id
				INNER JOIN [t_dict] d ON d.id = rh.symbol_id
				[where_sql]
				GROUP BY d.id, d.name
				ORDER BY sum_hd_ms DESC
				LIMIT :limit
			"}, query_args)
			if(isnull(rows))
				return
			for(var/list/row in rows)
				items += list(list(
					"name" = row[1],
					"sum_hd_ms" = round(text2num(row[2]) || 0, 0.01),
					"max_hd_ms" = round(text2num(row[3]) || 0, 0.01),
					"sum_hds" = text2num(row[4]) || 0,
					"sum_failures" = text2num(row[5]) || 0,
					"sum_destroy_ms" = round(text2num(row[6]) || 0, 0.01),
					"rounds" = text2num(row[7]) || 0,
					"worst_round_id" = text2num(row[8]) || 0,
				))
		if("spikes")
			var/t_snap = format_table_name("perf_snapshot")
			var/extra_where = length(clauses) ? "AND [clauses.Join(" AND ")]" : ""
			var/list/rows = run_query_rows({"
				SELECT s.id, s.round_id, DATE_FORMAT(s.recorded_at, '%Y-%m-%d %H:%i:%s'),
					s.round_time_ds, s.drift_delta_ds, s.td, s.mc_total_ms,
					s.sendmaps_ms, s.air_ms, s.unaccounted_ms, s.players, r.map_name
				FROM [t_snap] s
				INNER JOIN [t_summary] r ON r.round_id = s.round_id
				WHERE s.trigger_type = [PERF_TRIGGER_SPIKE] [extra_where]
				ORDER BY s.drift_delta_ds DESC, s.td DESC
				LIMIT :limit
			"}, query_args)
			if(isnull(rows))
				return
			for(var/list/row in rows)
				items += list(list(
					"snapshot_id" = text2num(row[1]) || 0,
					"round_id" = text2num(row[2]) || 0,
					"recorded_at" = row[3],
					"round_time_ds" = text2num(row[4]) || 0,
					"drift_delta_ds" = round(text2num(row[5]) || 0, 0.1),
					"td" = round(text2num(row[6]) || 0, 0.01),
					"mc_total_ms" = round(text2num(row[7]) || 0, 0.01),
					"sendmaps_ms" = round(text2num(row[8]) || 0, 0.01),
					"air_ms" = round(text2num(row[9]) || 0, 0.01),
					"unaccounted_ms" = round(text2num(row[10]) || 0, 0.01),
					"players" = text2num(row[11]) || 0,
					"map_name" = row[12],
				))

	culprits = items
	SSperf_analytics.set_cached_result(cache_key, items)

/datum/perf_analytics_ui/proc/calc_pct_delta(prev_val, cur_val)
	if(!prev_val || prev_val <= 0)
		return 0
	return round(((cur_val - prev_val) / prev_val) * 100, 0.1)

/datum/perf_analytics_ui/proc/fetch_commits(list/params)
	var/limit = clamp(round(text2num(params["limit"]) || PERF_UI_COMMITS_LIMIT), 1, PERF_UI_COMMITS_LIMIT)
	var/cache_key = build_filter_cache_key("commits", params, TRUE, "[limit]")
	var/list/cached = SSperf_analytics.get_cached_result(cache_key)
	if(cached)
		commits_summary = cached
		return

	var/list/filter_info = build_round_where(params, "", default_clean = TRUE)
	var/list/clauses = filter_info["clauses"]
	var/list/query_args = filter_info["args"]
	query_args["limit"] = limit
	var/extra_where = length(clauses) ? "AND [clauses.Join(" AND ")]" : ""

	var/t_summary = format_table_name("perf_round_summary")
	var/list/rows = run_query_rows({"
		SELECT master_commit, DATE_FORMAT(MIN(started_at), '%Y-%m-%d %H:%i'),
			DATE_FORMAT(MAX(started_at), '%Y-%m-%d %H:%i'), COUNT(*) AS rounds,
			SUM(avg_players * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_td * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_mc_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_sendmaps_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_air_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_unaccounted_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			AVG(init_total_ms) + 0e0,
			SUM(spike_count) * 3600.0 / GREATEST(SUM(GREATEST(duration_sec, 60)), 60),
			SUM(hard_deletes_total) * 3600.0 / GREATEST(SUM(GREATEST(duration_sec, 60)), 60)
		FROM [t_summary]
		WHERE master_commit IS NOT NULL AND master_commit != '' [extra_where]
		GROUP BY master_commit
		ORDER BY MAX(started_at) DESC
		LIMIT :limit
	"}, query_args)
	if(isnull(rows))
		return

	var/list/result = list()
	var/list/prev_item = null
	for(var/i in length(rows) to 1 step -1)
		var/list/row = rows[i]
		var/avg_td = round(text2num(row[6]) || 0, 0.01)
		var/avg_mc = round(text2num(row[7]) || 0, 0.01)
		var/avg_sendmaps = round(text2num(row[8]) || 0, 0.01)
		var/avg_init = round(text2num(row[11]) || 0, 0.1)
		var/list/item = list(
			"commit" = row[1],
			"first_seen" = row[2],
			"last_seen" = row[3],
			"rounds" = text2num(row[4]) || 0,
			"avg_players" = round(text2num(row[5]) || 0, 0.1),
			"avg_td" = avg_td,
			"avg_mc_ms" = avg_mc,
			"avg_sendmaps_ms" = avg_sendmaps,
			"avg_air_ms" = round(text2num(row[9]) || 0, 0.01),
			"avg_unaccounted_ms" = round(text2num(row[10]) || 0, 0.01),
			"avg_init_ms" = avg_init,
			"avg_spikes" = round(text2num(row[12]) || 0, 0.01),
			"avg_harddels" = round(text2num(row[13]) || 0, 0.1),
			"delta_td_pct" = prev_item ? calc_pct_delta(prev_item["avg_td"], avg_td) : 0,
			"delta_mc_pct" = prev_item ? calc_pct_delta(prev_item["avg_mc_ms"], avg_mc) : 0,
			"delta_sendmaps_pct" = prev_item ? calc_pct_delta(prev_item["avg_sendmaps_ms"], avg_sendmaps) : 0,
			"delta_init_pct" = prev_item ? calc_pct_delta(prev_item["avg_init_ms"], avg_init) : 0,
		)
		result += list(item)
		prev_item = item

	commits_summary = result
	SSperf_analytics.set_cached_result(cache_key, result)

/datum/perf_analytics_ui/proc/fetch_single_commit_summary(commit_sha, list/params)
	var/list/filter_info = build_round_where(params, "", default_clean = TRUE)
	var/list/clauses = filter_info["clauses"]
	var/list/query_args = filter_info["args"]
	query_args["commit_sha"] = commit_sha
	var/extra_where = length(clauses) ? "AND [clauses.Join(" AND ")]" : ""
	var/t_summary = format_table_name("perf_round_summary")

	var/list/rows = run_query_rows({"
		SELECT COUNT(*),
			SUM(avg_players * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_td * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_mc_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_sendmaps_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_air_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			SUM(avg_unaccounted_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
			AVG(init_total_ms) + 0e0,
			SUM(spike_count) * 3600.0 / GREATEST(SUM(GREATEST(duration_sec, 60)), 60),
			SUM(hard_deletes_total) * 3600.0 / GREATEST(SUM(GREATEST(duration_sec, 60)), 60)
		FROM [t_summary]
		WHERE master_commit = :commit_sha [extra_where]
	"}, query_args)
	if(isnull(rows) || !length(rows))
		return null
	var/list/row = rows[1]
	return list(
		"commit" = commit_sha,
		"rounds" = text2num(row[1]) || 0,
		"avg_players" = round(text2num(row[2]) || 0, 0.1),
		"avg_td" = round(text2num(row[3]) || 0, 0.01),
		"avg_mc_ms" = round(text2num(row[4]) || 0, 0.01),
		"avg_sendmaps_ms" = round(text2num(row[5]) || 0, 0.01),
		"avg_air_ms" = round(text2num(row[6]) || 0, 0.01),
		"avg_unaccounted_ms" = round(text2num(row[7]) || 0, 0.01),
		"avg_init_ms" = round(text2num(row[8]) || 0, 0.1),
		"avg_spikes" = round(text2num(row[9]) || 0, 0.01),
		"avg_harddels" = round(text2num(row[10]) || 0, 0.1),
	)

/datum/perf_analytics_ui/proc/build_commit_diff_list(list/rows_a, list/rows_b, max_items)
	var/list/map_a = list()
	var/list/map_b = list()
	var/list/all_names = list()
	for(var/list/row in rows_a)
		var/name = row[1]
		map_a[name] = row
		all_names |= name
	for(var/list/row in rows_b)
		var/name = row[1]
		map_b[name] = row
		all_names |= name

	var/list/diff_rows = list()
	for(var/name in all_names)
		var/list/ra = map_a[name]
		var/list/rb = map_b[name]
		var/val_a = ra ? (text2num(ra[2]) || 0) : 0
		var/val_b = rb ? (text2num(rb[2]) || 0) : 0
		var/extra_a = ra && length(ra) >= 3 ? (text2num(ra[3]) || 0) : 0
		var/extra_b = rb && length(rb) >= 3 ? (text2num(rb[3]) || 0) : 0
		var/delta_ms = round(val_b - val_a, 0.01)
		diff_rows += list(list(
			"name" = name,
			"a_ms" = round(val_a, 0.01),
			"b_ms" = round(val_b, 0.01),
			"delta_ms" = delta_ms,
			"delta_pct" = calc_pct_delta(val_a, val_b),
			"a_extra" = round(extra_a, 0.1),
			"b_extra" = round(extra_b, 0.1),
		))

	sortTim(diff_rows, GLOBAL_PROC_REF(cmp_perf_delta_abs_dsc))
	if(length(diff_rows) > max_items)
		diff_rows.Cut(max_items + 1)
	return diff_rows

/datum/perf_analytics_ui/proc/fetch_commit_compare(list/params)
	var/commit_a = sanitize_commit(params["commit_a"])
	var/commit_b = sanitize_commit(params["commit_b"])
	if(!commit_a || !commit_b)
		error_message = "Select both Commit A and Commit B."
		return

	var/cache_key = build_filter_cache_key("cmp", params, TRUE, "[commit_a]:[commit_b]")
	var/list/cached = SSperf_analytics.get_cached_result(cache_key)
	if(cached)
		commit_compare = cached
		return

	var/list/summary_a = fetch_single_commit_summary(commit_a, params)
	if(isnull(summary_a))
		return
	var/list/summary_b = fetch_single_commit_summary(commit_b, params)
	if(isnull(summary_b))
		return

	var/list/filter_info = build_round_where(params, "r.", default_clean = TRUE)
	var/list/clauses = filter_info["clauses"]
	var/list/base_args = filter_info["args"]
	var/extra_where = length(clauses) ? "AND [clauses.Join(" AND ")]" : ""

	var/t_summary = format_table_name("perf_round_summary")
	var/t_dict = format_table_name("perf_symbol_dict")
	var/t_rss = format_table_name("perf_round_subsystems")
	var/t_rprocs = format_table_name("perf_round_procs")
	var/t_rhd = format_table_name("perf_round_harddels")

	var/list/args_a = base_args.Copy()
	args_a["commit_sha"] = commit_a
	var/list/args_b = base_args.Copy()
	args_b["commit_sha"] = commit_b

	var/ss_sql = {"
		SELECT d.name,
			SUM(rs.avg_cost_ms * GREATEST(r.snapshot_count, 1)) / GREATEST(SUM(GREATEST(r.snapshot_count, 1)), 1) AS avg_cost,
			AVG(rs.init_ms)
		FROM [t_rss] rs
		INNER JOIN [t_summary] r ON r.round_id = rs.round_id
		INNER JOIN [t_dict] d ON d.id = rs.symbol_id
		WHERE r.master_commit = :commit_sha [extra_where]
		GROUP BY d.id, d.name
		ORDER BY avg_cost DESC
		LIMIT [PERF_UI_COMPARE_SQL_LIMIT]
	"}
	var/list/ss_a = run_query_rows(ss_sql, args_a)
	var/list/ss_b = run_query_rows(ss_sql, args_b)
	if(isnull(ss_a) || isnull(ss_b))
		return

	var/proc_sql = {"
		SELECT d.name,
			SUM(rp.self_ms) * 60.0 / GREATEST(SUM(GREATEST(r.duration_sec, 60)), 60) AS rate_self,
			SUM(rp.total_ms) * 60.0 / GREATEST(SUM(GREATEST(r.duration_sec, 60)), 60)
		FROM [t_rprocs] rp
		INNER JOIN [t_summary] r ON r.round_id = rp.round_id
		INNER JOIN [t_dict] d ON d.id = rp.symbol_id
		WHERE rp.phase = [PERF_PHASE_ROUND] AND r.master_commit = :commit_sha [extra_where]
		GROUP BY d.id, d.name
		ORDER BY rate_self DESC
		LIMIT [PERF_UI_COMPARE_SQL_LIMIT]
	"}
	var/list/procs_a = run_query_rows(proc_sql, args_a)
	var/list/procs_b = run_query_rows(proc_sql, args_b)
	if(isnull(procs_a) || isnull(procs_b))
		return

	var/hd_sql = {"
		SELECT d.name,
			SUM(rh.hard_delete_ms) * 60.0 / GREATEST(SUM(GREATEST(r.duration_sec, 60)), 60) AS rate_hd,
			SUM(rh.hard_deletes) * 3600.0 / GREATEST(SUM(GREATEST(r.duration_sec, 60)), 60)
		FROM [t_rhd] rh
		INNER JOIN [t_summary] r ON r.round_id = rh.round_id
		INNER JOIN [t_dict] d ON d.id = rh.symbol_id
		WHERE r.master_commit = :commit_sha [extra_where]
		GROUP BY d.id, d.name
		ORDER BY rate_hd DESC
		LIMIT [PERF_UI_COMPARE_SQL_LIMIT]
	"}
	var/list/hd_a = run_query_rows(hd_sql, args_a)
	var/list/hd_b = run_query_rows(hd_sql, args_b)
	if(isnull(hd_a) || isnull(hd_b))
		return

	commit_compare = list(
		"summary_a" = summary_a,
		"summary_b" = summary_b,
		"subsystems" = build_commit_diff_list(ss_a, ss_b, 30),
		"procs" = build_commit_diff_list(procs_a, procs_b, 30),
		"harddels" = build_commit_diff_list(hd_a, hd_b, 20),
	)
	SSperf_analytics.set_cached_result(cache_key, commit_compare)

/datum/perf_analytics_ui/proc/fetch_testmerges(list/params)
	var/cache_key = build_filter_cache_key("testmerges", params, FALSE)
	var/list/cached = SSperf_analytics.get_cached_result(cache_key)
	if(cached)
		testmerges_ab = cached
		return

	var/list/filter_info = build_round_where(params, "r.", default_clean = FALSE)
	var/list/clauses = filter_info["clauses"]
	var/list/query_args = filter_info["args"]
	var/list/commit_args = query_args.Copy()
	query_args["limit"] = PERF_UI_TESTMERGES_LIMIT
	var/where_sql = length(clauses) ? "WHERE [clauses.Join(" AND ")]" : ""

	var/t_tm = format_table_name("perf_round_testmerges")
	var/t_summary = format_table_name("perf_round_summary")

	var/list/pr_rows = run_query_rows({"
		SELECT tm.pr_number, MAX(tm.pr_title), COUNT(DISTINCT tm.round_id) AS pr_rounds,
			SUM(r.avg_players * GREATEST(r.snapshot_count, 1)) / GREATEST(SUM(GREATEST(r.snapshot_count, 1)), 1),
			SUM(r.avg_td * GREATEST(r.snapshot_count, 1)) / GREATEST(SUM(GREATEST(r.snapshot_count, 1)), 1),
			SUM(r.avg_mc_ms * GREATEST(r.snapshot_count, 1)) / GREATEST(SUM(GREATEST(r.snapshot_count, 1)), 1),
			SUM(r.avg_sendmaps_ms * GREATEST(r.snapshot_count, 1)) / GREATEST(SUM(GREATEST(r.snapshot_count, 1)), 1),
			AVG(r.init_total_ms) + 0e0,
			SUM(r.hard_deletes_total) * 3600.0 / GREATEST(SUM(GREATEST(r.duration_sec, 60)), 60),
			MAX(tm.round_id) AS last_round_id
		FROM [t_tm] tm
		INNER JOIN [t_summary] r ON r.round_id = tm.round_id
		[where_sql]
		GROUP BY tm.pr_number
		ORDER BY last_round_id DESC
		LIMIT :limit
	"}, query_args)
	if(isnull(pr_rows))
		return

	var/list/pr_commits = list()
	var/list/needed_commits = list()
	var/list/seen_commits = list()
	if(length(pr_rows))
		var/list/pr_placeholders = list()
		var/pr_idx = 0
		for(var/list/row in pr_rows)
			var/pr_num = text2num(row[1]) || 0
			if(!pr_num || pr_commits["[pr_num]"])
				continue
			pr_commits["[pr_num]"] = list()
			pr_idx++
			var/pr_key = "pr[pr_idx]"
			pr_placeholders += ":[pr_key]"
			commit_args[pr_key] = pr_num
		if(length(pr_placeholders))
			var/extra_where = length(clauses) ? "AND [clauses.Join(" AND ")]" : ""
			var/list/commit_rows = run_query_rows({"
				SELECT DISTINCT tm.pr_number, r.master_commit
				FROM [t_tm] tm
				INNER JOIN [t_summary] r ON r.round_id = tm.round_id
				WHERE tm.pr_number IN ([pr_placeholders.Join(", ")])
					AND r.master_commit IS NOT NULL AND r.master_commit != ''
					[extra_where]
			"}, commit_args)
			if(isnull(commit_rows))
				return
			for(var/list/crow in commit_rows)
				var/pr_key = "[text2num(crow[1]) || 0]"
				var/clean_sha = sanitize_commit(crow[2])
				if(!clean_sha || isnull(pr_commits[pr_key]))
					continue
				var/list/sha_list = pr_commits[pr_key]
				sha_list |= clean_sha
				if(!seen_commits[clean_sha] && length(needed_commits) < PERF_UI_TESTMERGE_COMMIT_LIMIT)
					seen_commits[clean_sha] = TRUE
					needed_commits += clean_sha

	var/list/baseline_by_commit = list()
	if(length(needed_commits))
		var/list/base_params = params.Copy()
		base_params["clean_only"] = 1
		var/list/base_filter = build_round_where(base_params, "", default_clean = TRUE)
		var/list/base_clauses = base_filter["clauses"]
		var/list/base_args = base_filter["args"]
		var/base_where = length(base_clauses) ? "AND [base_clauses.Join(" AND ")]" : ""

		var/list/commit_placeholders = list()
		var/c_idx = 0
		for(var/clean_sha in needed_commits)
			c_idx++
			var/c_key = "mc[c_idx]"
			commit_placeholders += ":[c_key]"
			base_args[c_key] = clean_sha

		var/list/base_rows = run_query_rows({"
			SELECT master_commit, COUNT(*) AS rounds,
				SUM(GREATEST(snapshot_count, 1)) + 0e0 AS snap_weight,
				SUM(avg_players * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
				SUM(avg_td * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
				SUM(avg_mc_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
				SUM(avg_sendmaps_ms * GREATEST(snapshot_count, 1)) / GREATEST(SUM(GREATEST(snapshot_count, 1)), 1),
				AVG(init_total_ms) + 0e0,
				SUM(hard_deletes_total) * 3600.0 / GREATEST(SUM(GREATEST(duration_sec, 60)), 60),
				SUM(GREATEST(duration_sec, 60)) + 0e0 AS dur_weight
			FROM [t_summary]
			WHERE master_commit IN ([commit_placeholders.Join(", ")]) [base_where]
			GROUP BY master_commit
		"}, base_args)
		if(isnull(base_rows))
			return

		for(var/list/row in base_rows)
			baseline_by_commit[row[1]] = list(
				"rounds" = text2num(row[2]) || 0,
				"weight" = text2num(row[3]) || 1,
				"avg_players" = text2num(row[4]) || 0,
				"avg_td" = text2num(row[5]) || 0,
				"avg_mc_ms" = text2num(row[6]) || 0,
				"avg_sendmaps_ms" = text2num(row[7]) || 0,
				"avg_init_ms" = text2num(row[8]) || 0,
				"avg_harddels" = text2num(row[9]) || 0,
				"dur_weight" = text2num(row[10]) || 60,
			)

	var/list/result = list()
	for(var/list/row in pr_rows)
		var/pr_num = text2num(row[1]) || 0
		var/list/row_commits = pr_commits["[pr_num]"]
		var/base_rounds = 0
		var/base_weight = 0
		var/base_dur_weight = 0
		var/sum_base_players = 0
		var/sum_base_td = 0
		var/sum_base_mc = 0
		var/sum_base_sendmaps = 0
		var/sum_base_init = 0
		var/sum_base_hd = 0
		if(length(row_commits))
			for(var/sha in row_commits)
				var/list/base = baseline_by_commit[sha]
				if(!base || !base["rounds"])
					continue
				var/r_cnt = base["rounds"]
				var/w = base["weight"]
				var/dw = base["dur_weight"]
				base_rounds += r_cnt
				base_weight += w
				base_dur_weight += dw
				sum_base_players += base["avg_players"] * w
				sum_base_td += base["avg_td"] * w
				sum_base_mc += base["avg_mc_ms"] * w
				sum_base_sendmaps += base["avg_sendmaps_ms"] * w
				sum_base_init += base["avg_init_ms"] * r_cnt
				sum_base_hd += base["avg_harddels"] * dw

		var/pr_td = round(text2num(row[5]) || 0, 0.01)
		var/pr_mc = round(text2num(row[6]) || 0, 0.01)
		var/pr_sendmaps = round(text2num(row[7]) || 0, 0.01)
		var/pr_init = round(text2num(row[8]) || 0, 0.1)
		var/pr_hd = round(text2num(row[9]) || 0, 0.1)

		var/base_players = base_weight > 0 ? round(sum_base_players / base_weight, 0.1) : null
		var/base_td = base_weight > 0 ? (sum_base_td / base_weight) : null
		var/base_mc = base_weight > 0 ? (sum_base_mc / base_weight) : null
		var/base_sendmaps = base_weight > 0 ? (sum_base_sendmaps / base_weight) : null
		var/base_init = base_rounds > 0 ? (sum_base_init / base_rounds) : null
		var/base_hd = base_dur_weight > 0 ? (sum_base_hd / base_dur_weight) : null

		result += list(list(
			"pr_number" = text2num(row[1]) || 0,
			"pr_title" = row[2],
			"pr_rounds" = text2num(row[3]) || 0,
			"base_rounds" = base_rounds,
			"pr_avg_players" = round(text2num(row[4]) || 0, 0.1),
			"base_avg_players" = base_players,
			"pr_avg_td" = pr_td,
			"delta_td" = isnull(base_td) ? null : round(pr_td - base_td, 0.01),
			"pr_avg_mc_ms" = pr_mc,
			"delta_mc_ms" = isnull(base_mc) ? null : round(pr_mc - base_mc, 0.01),
			"pr_avg_sendmaps_ms" = pr_sendmaps,
			"delta_sendmaps_ms" = isnull(base_sendmaps) ? null : round(pr_sendmaps - base_sendmaps, 0.01),
			"pr_avg_init_ms" = pr_init,
			"delta_init_ms" = isnull(base_init) ? null : round(pr_init - base_init, 0.1),
			"pr_avg_harddels" = pr_hd,
			"delta_harddels" = isnull(base_hd) ? null : round(pr_hd - base_hd, 0.1),
		))

	testmerges_ab = result
	SSperf_analytics.set_cached_result(cache_key, result)
