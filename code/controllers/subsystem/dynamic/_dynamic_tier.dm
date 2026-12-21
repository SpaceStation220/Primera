/**
 * Defines the population threshold, budget and scheduling policy for one tier.
 *
 * Dynamic selects an eligible tier by weight unless an administrator supplies one. Settings in the matching TOML
 * section override its defaults.
 */
/datum/dynamic_tier
	/// Tier number - A number which determines the severity of the tier - the higher the number, the more antags
	var/tier = -1
	/// Points per full-value player before the opening split.
	var/budget_multiplier = 0
	/// Number of players funding the budget at full value. Zero disables the soft cap.
	var/population_soft_cap = 60
	/// Fraction of the normal contribution from each player above the soft cap.
	var/population_soft_cap_multiplier = 0.5
	/// Fraction of opening points reserved for roundstart. Latejoin receives the remainder.
	var/roundstart_share = 0
	/// Base points per living station crew member per minute before the multiplier and staffing adjustments.
	var/midround_rate = 0
	/// The human readable name of the tier
	var/name
	/// Tag the tier uses for configuring.
	/// Don't change this unless you know what you're doing.
	var/config_tag
	/// The chance this tier will be selected from all tiers
	/// Keep all tiers added up to 100 weight, keeps things readable
	var/weight = 0
	/// This tier will not be selected if the population is below this number
	var/min_pop = 0

	/// String which is sent to the players reporting which tier is active
	var/advisory_report

	/// Timing and cooldowns for post-start purchases.
	var/list/ruleset_type_settings = list(
		LIGHT_MIDROUND = list(
			TIME_THRESHOLD = 30 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		HEAVY_MIDROUND = list(
			TIME_THRESHOLD = 60 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		LATEJOIN = list(
			TIME_THRESHOLD = 0 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
	)

/**
 * Initialize a tier from its named configuration section.
 *
 * Missing settings retain the tier's compiled defaults.
 *
 * Arguments:
 * * dynamic_config - Parsed Dynamic configuration keyed by config tag.
 */
/datum/dynamic_tier/New(list/dynamic_config)
	for(var/new_var in dynamic_config?[config_tag])
		if(!(new_var in vars))
			continue
		set_config_value(new_var, dynamic_config[config_tag][new_var])

/**
 * Apply a tier setting and report whether it was accepted.
 *
 * Validates the budget settings and converts timing settings from minutes to deciseconds.
 *
 * Arguments:
 * * new_var - Configuration field to update.
 * * new_val - Value read from the corresponding TOML section.
 */
/datum/dynamic_tier/proc/set_config_value(new_var, new_val)
	switch(new_var)
		if(NAMEOF(src, tier), NAMEOF(src, config_tag), NAMEOF(src, vars))
			return FALSE

		if(NAMEOF(src, population_soft_cap))
			if(!isnum(new_val) || new_val < 0 || new_val != round(new_val))
				return FALSE

		if(NAMEOF(src, roundstart_share), NAMEOF(src, population_soft_cap_multiplier))
			if(!isnum(new_val) || new_val < 0 || new_val > 1)
				return FALSE

		if(NAMEOF(src, budget_multiplier), NAMEOF(src, midround_rate))
			if(!isnum(new_val) || new_val < 0)
				return FALSE

		if(NAMEOF(src, ruleset_type_settings))
			for(var/category in ruleset_type_settings)
				for(var/rule in new_val[category])
					if(rule in list(TIME_THRESHOLD, EXECUTION_COOLDOWN_LOW, EXECUTION_COOLDOWN_HIGH))
						ruleset_type_settings[category][rule] = new_val[category][rule] * 1 MINUTES
			return TRUE

	vars[new_var] = new_val
	return TRUE

/**
 * Scale only the players above this tier's soft cap for budget calculations.
 *
 * Arguments:
 * * player_count - Unique contributors for opening and latejoin points, or living station crew for income.
 */
/datum/dynamic_tier/proc/budget_population(player_count)
	if(!population_soft_cap || player_count <= population_soft_cap)
		return player_count

	return population_soft_cap + (player_count - population_soft_cap) * population_soft_cap_multiplier

/**
 * Return the value of adding or removing the last contributor at a given population.
 *
 * Arguments:
 * * contributors - Count including the entering or departing character.
 */
/datum/dynamic_tier/proc/contribution_points(contributors)
	return (budget_population(contributors) - budget_population(contributors - 1)) * budget_multiplier

/**
 * Preserve the tier number during admin variable edits.
 *
 * Other edits use the standard variable editor.
 *
 * Arguments:
 * * var_name - Name of the field being inspected.
 * * var_value - Proposed value from View Variables.
 */
/datum/dynamic_tier/vv_edit_var(var_name, var_value)
	switch(var_name)
		if(NAMEOF(src, tier))
			return FALSE

	return ..()

/**
 * Greenshift scheduling and budget defaults.
 *
 * The default budget multiplier is 0.
 */
/datum/dynamic_tier/greenshift
	tier = DYNAMIC_TIER_GREEN
	config_tag = "Greenshift"
	budget_multiplier = 0
	name = "Greenshift"
	weight = 2

	advisory_report = "Advisory Level: <b>Green Star</b></center><BR>\
		Your sector's advisory level is Green Star. \
		Surveillance information shows no credible threats to Nanotrasen assets within the Spinward Sector at this time. \
		As always, the Department advises maintaining vigilance against potential threats, regardless of a lack of known threats."

/**
 * Low Chaos scheduling and budget defaults.
 *
 * The default budget multiplier is 1.
 */
/datum/dynamic_tier/low
	tier = DYNAMIC_TIER_LOW
	config_tag = "Low Chaos"
	budget_multiplier = 1
	roundstart_share = 0.6
	midround_rate = 0.009
	name = "Low Chaos"
	weight = 8

	advisory_report = "Advisory Level: <b>Yellow Star</b></center><BR>\
		Your sector's advisory level is Yellow Star. \
		Surveillance shows a credible risk of enemy attack against our assets in the Spinward Sector. \
		We advise a heightened level of security alongside maintaining vigilance against potential threats."

	ruleset_type_settings = list(
		LIGHT_MIDROUND = list(
			TIME_THRESHOLD = 30 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		HEAVY_MIDROUND = list(
			TIME_THRESHOLD = 60 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		LATEJOIN = list(
			TIME_THRESHOLD = 5 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
	)

/**
 * Low-Medium Chaos scheduling and budget defaults.
 *
 * The default budget multiplier is 1.25.
 */
/datum/dynamic_tier/lowmedium
	tier = DYNAMIC_TIER_LOWMEDIUM
	config_tag = "Low-Medium Chaos"
	budget_multiplier = 1.25
	roundstart_share = 0.7
	midround_rate = 0.01
	name = "Low-Medium Chaos"
	weight = 46

	advisory_report = "Advisory Level: <b>Red Star</b></center><BR>\
		Your sector's advisory level is Red Star. \
		The Department of Intelligence has decrypted Cybersun communications suggesting a high likelihood of attacks \
		on Nanotrasen assets within the Spinward Sector. \
		Stations in the region are advised to remain highly vigilant for signs of enemy activity and to be on high alert."

	ruleset_type_settings = list(
		LIGHT_MIDROUND = list(
			TIME_THRESHOLD = 30 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		HEAVY_MIDROUND = list(
			TIME_THRESHOLD = 60 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		LATEJOIN = list(
			TIME_THRESHOLD = 5 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
	)

/**
 * Medium-High Chaos scheduling and budget defaults.
 *
 * The default budget multiplier is 1.5.
 */
/datum/dynamic_tier/mediumhigh
	tier = DYNAMIC_TIER_MEDIUMHIGH
	config_tag = "Medium-High Chaos"
	budget_multiplier = 1.5
	roundstart_share = 0.8
	midround_rate = 0.011
	name = "Medium-High Chaos"
	weight = 36

	advisory_report = "Advisory Level: <b>Black Orbit</b></center><BR>\
		Your sector's advisory level is Black Orbit. \
		Your sector's local communications network is currently undergoing a blackout, \
		and we are therefore unable to accurately judge enemy movements within the region. \
		However, information passed to us by GDI suggests a high amount of enemy activity in the sector, \
		indicative of an impending attack. Remain on high alert and vigilant against any other potential threats."

	ruleset_type_settings = list(
		LIGHT_MIDROUND = list(
			TIME_THRESHOLD = 30 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		HEAVY_MIDROUND = list(
			TIME_THRESHOLD = 60 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		LATEJOIN = list(
			TIME_THRESHOLD = 5 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
	)

/**
 * High Chaos scheduling and budget defaults.
 *
 * The default budget multiplier is 1.75.
 */
/datum/dynamic_tier/high
	tier = DYNAMIC_TIER_HIGH
	config_tag = "High Chaos"
	budget_multiplier = 1.75
	roundstart_share = 1
	midround_rate = 0.012
	name = "High Chaos"
	weight = 10

	min_pop = 25

	advisory_report = "Advisory Level: <b>Midnight Sun</b></center><BR>\
		Your sector's advisory level is Midnight Sun. \
		Credible information passed to us by GDI suggests that the Syndicate \
		is preparing to mount a major concerted offensive on Nanotrasen assets in the Spinward Sector to cripple our foothold there. \
		All stations should remain on high alert and prepared to defend themselves."

	ruleset_type_settings = list(
		LIGHT_MIDROUND = list(
			TIME_THRESHOLD = 20 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		HEAVY_MIDROUND = list(
			TIME_THRESHOLD = 30 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
		LATEJOIN = list(
			TIME_THRESHOLD = 5 MINUTES,
			EXECUTION_COOLDOWN_LOW = 10 MINUTES,
			EXECUTION_COOLDOWN_HIGH = 20 MINUTES,
		),
	)
