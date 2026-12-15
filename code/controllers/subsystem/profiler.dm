SUBSYSTEM_DEF(profiler)
	name = "Profiler"
	init_stage = INITSTAGE_FIRST
	runlevels = RUNLEVELS_DEFAULT | RUNLEVEL_LOBBY
	wait = 300 SECONDS
	var/fetch_cost = 0
	var/write_cost = 0
	/// Whether DM proc profiling (world.Profile) is currently running.
	var/profiling_active = FALSE
	/// Monotonic dump sequence counter to prevent filename collisions within a 10s window.
	var/dump_seq = 0

/datum/controller/subsystem/profiler/stat_entry(msg)
	msg += "F:[round(fetch_cost,1)]ms"
	msg += "|W:[round(write_cost,1)]ms"
	return msg

/datum/controller/subsystem/profiler/Initialize()
	// OnConfigLoad runs before InitializeRound checks the database schema.
	can_fire = should_auto_profile()
	if(can_fire)
		StartProfiling()
	else
		StopProfiling() //Stop the early start profiler
	wait = CONFIG_GET(number/profiler_interval)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/profiler/OnConfigLoad()
	if(should_auto_profile())
		StartProfiling()
		can_fire = TRUE
	else
		StopProfiling()
		can_fire = FALSE

/datum/controller/subsystem/profiler/proc/should_auto_profile()
	return CONFIG_GET(flag/auto_profile) || (CONFIG_GET(flag/perf_analytics_auto_profile) && SSperf_analytics.can_collect())

/datum/controller/subsystem/profiler/fire()
	if(Master.init_stage_completed < INITSTAGE_MAX)
		return
	if(SSperf_analytics?.manages_profile_dumps())
		return
	DumpFile()

/datum/controller/subsystem/profiler/Shutdown()
	if(should_auto_profile() && profiling_active && !SSperf_analytics?.shutdown_profile_dumped)
		DumpFile(allow_yield = FALSE, trigger = "shutdown")
	return ..()

/datum/controller/subsystem/profiler/proc/StartProfiling()
	world.Profile(PROFILE_START)
	profiling_active = TRUE

/datum/controller/subsystem/profiler/proc/StopProfiling()
	world.Profile(PROFILE_STOP)
	profiling_active = FALSE

/datum/controller/subsystem/profiler/proc/DumpFile(allow_yield = TRUE, trigger = "periodic")
	if(!profiling_active)
		return null
	var/timer = TICK_USAGE_REAL
	var/current_profile_data = world.Profile(PROFILE_REFRESH, format = "json")
	var/current_sendmaps_data
	if(SStime_track?.initialized && SStime_track.can_fire)
		current_sendmaps_data = json_encode(SStime_track.consume_sendmaps_window())
	else
		current_sendmaps_data = world.Profile(PROFILE_REFRESH, type = "sendmaps", format = "json")
	fetch_cost = MC_AVERAGE(fetch_cost, TICK_DELTA_TO_MS(TICK_USAGE_REAL - timer))
	if(allow_yield)
		CHECK_TICK

	if(!length(current_profile_data)) //Would be nice to have explicit proc to check this
		stack_trace("Warning, profiling stopped manually before dump.")
	dump_seq++
	var/rel_prof_path = "profiler/profiler-[trigger]-[round(world.time * 0.1, 1)]-[dump_seq].json"
	var/prof_file = file("[GLOB.log_directory]/[rel_prof_path]")
	if(fexists(prof_file))
		fdel(prof_file)
	if(!length(current_sendmaps_data)) //Would be nice to have explicit proc to check this
		stack_trace("Warning, sendmaps profiling stopped manually before dump.")
	var/rel_sendmaps_path = "profiler/sendmaps-[trigger]-[round(world.time * 0.1, 1)]-[dump_seq].json"
	var/sendmaps_file = file("[GLOB.log_directory]/[rel_sendmaps_path]")
	if(fexists(sendmaps_file))
		fdel(sendmaps_file)

	timer = TICK_USAGE_REAL
	WRITE_FILE(prof_file, current_profile_data)
	WRITE_FILE(sendmaps_file, current_sendmaps_data)
	write_cost = MC_AVERAGE(write_cost, TICK_DELTA_TO_MS(TICK_USAGE_REAL - timer))
	return rel_prof_path

