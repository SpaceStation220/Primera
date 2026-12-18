/datum/config_entry/flag/perf_analytics_enabled
	protection = CONFIG_ENTRY_LOCKED

/datum/config_entry/number/perf_analytics_interval
	default = 120 SECONDS
	min_val = 30 SECONDS

/datum/config_entry/number/perf_analytics_profile_interval
	default = 300 SECONDS
	min_val = 60 SECONDS

/datum/config_entry/flag/perf_analytics_auto_profile
	default = TRUE

/datum/config_entry/number/perf_analytics_profile_pause_tidi
	default = 35
	min_val = 0

/datum/config_entry/number/perf_analytics_max_standby_queries
	default = 10
	min_val = 1

/datum/config_entry/number/perf_analytics_retention_days
	protection = CONFIG_ENTRY_LOCKED
	default = 30
	min_val = 0

/datum/config_entry/number/perf_analytics_spike_retention_days
	protection = CONFIG_ENTRY_LOCKED
	default = 180
	min_val = 0
