/// Optional byond-speedups native runtime patches controller (32-bit Linux only).
/// Initialized in /world/proc/Genesis() before Tracy and Debugger.
GLOBAL_REAL(ByondSpeedups, /datum/byond_speedups)

/datum/byond_speedups
	/// Whether byond_speedups_init() returned "SUCCESS".
	VAR_FINAL/enabled = FALSE
	/// Error message returned by byond_speedups_init(), if any.
	VAR_FINAL/error
	/// Raw string returned by the latest byond_speedups_init() call.
	VAR_FINAL/init_result
	/// Cooldown preventing back-to-back turf slot hash probe runs from admin verbs.
	COOLDOWN_DECLARE(probe_cooldown)

/datum/byond_speedups/New()
	if(!isnull(ByondSpeedups))
		CRASH("Attempted to initialize /datum/byond_speedups when global.ByondSpeedups is already set!")
	ByondSpeedups = src

/// Returns TRUE when running on Linux (non-OpenDream) and the library file is present.
/datum/byond_speedups/proc/is_available()
#ifndef OPENDREAM_REAL
	return world.system_type != MS_WINDOWS && fexists(BYOND_SPEEDUPS_DLL_PATH)
#else
	return FALSE
#endif

/// Loads and installs byond-speedups patches when running on Linux with the library present.
/datum/byond_speedups/proc/enable()
#ifndef OPENDREAM_REAL
	if(enabled)
		return TRUE
	if(!is_available())
		return FALSE

	var/result
	try
		result = call_ext(BYOND_SPEEDUPS_DLL_PATH, "byond_speedups_init")()
	catch(var/exception/err)
		enabled = FALSE
		init_result = null
		error = "[err]"
		SEND_TEXT(world.log, "Error initializing byond-speedups: [error]")
		return FALSE

	init_result = result
	if(result == "SUCCESS")
		enabled = TRUE
		error = null
		SEND_TEXT(world.log, "byond-speedups initialized successfully")
		return TRUE

	enabled = FALSE
	error = result
	SEND_TEXT(world.log, "Error initializing byond-speedups: [result]")
	return FALSE
#else
	return FALSE
#endif

/// Returns the single-line key=value statistics string from byond-speedups, or null if unavailable.
/datum/byond_speedups/proc/get_stats()
#ifndef OPENDREAM_REAL
	if(!is_available())
		return null
	try
		return call_ext(BYOND_SPEEDUPS_DLL_PATH, "byond_speedups_stats")()
	catch(var/exception/err)
		SEND_TEXT(world.log, "Error reading byond-speedups stats: [err]")
		return null
#else
	return null
#endif

/// Runs the turf slot hash probe and returns key=value metrics, or null if unavailable.
/datum/byond_speedups/proc/probe_turf_slots()
#ifndef OPENDREAM_REAL
	if(!is_available())
		return null
	try
		return call_ext(BYOND_SPEEDUPS_DLL_PATH, "byond_speedups_turf_slots")()
	catch(var/exception/err)
		SEND_TEXT(world.log, "Error probing byond-speedups turf slots: [err]")
		return null
#else
	return null
#endif

/datum/byond_speedups/vv_edit_var(var_name, var_value)
	return FALSE

/datum/byond_speedups/CanProcCall(procname)
	return FALSE
