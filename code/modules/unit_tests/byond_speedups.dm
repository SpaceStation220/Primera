/// Verifies ByondSpeedups singleton lifecycle, access guards, and config TOML validity.
/datum/unit_test/byond_speedups

/datum/unit_test/byond_speedups/Run()
	TEST_ASSERT_NOTNULL(ByondSpeedups, "ByondSpeedups singleton was not initialized in Genesis()")
	TEST_ASSERT_EQUAL(ByondSpeedups.vv_edit_var("enabled", TRUE), FALSE, "ByondSpeedups must reject VV edits")
	TEST_ASSERT_EQUAL(ByondSpeedups.CanProcCall("enable"), FALSE, "ByondSpeedups must reject direct admin proccalls")

	if(ByondSpeedups.is_available())
		TEST_ASSERT(ByondSpeedups.enabled || !isnull(ByondSpeedups.error), "ByondSpeedups must report either enabled or an initialization error when available")
	else
		TEST_ASSERT(!ByondSpeedups.enabled, "ByondSpeedups cannot be enabled when library is unavailable")
		TEST_ASSERT_NULL(ByondSpeedups.error, "ByondSpeedups must not report an error when library is unavailable")
		TEST_ASSERT_NULL(ByondSpeedups.get_stats(), "get_stats() must return null when library is unavailable")
		TEST_ASSERT_NULL(ByondSpeedups.probe_turf_slots(), "probe_turf_slots() must return null when library is unavailable")

	if(fexists("config/byond-runtime.toml"))
		var/list/parsed = rustg_read_toml_file("config/byond-runtime.toml")
		TEST_ASSERT(islist(parsed), "config/byond-runtime.toml did not parse as a list")
		TEST_ASSERT("speedups" in parsed, "config/byond-runtime.toml is missing the \[speedups\] table")
