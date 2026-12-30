// Config values, don't change these randomly
/// Configuring "roundstart" type rulesets
#define ROUNDSTART "roundstart"
/// Configuring "light midround" type rulesets
#define LIGHT_MIDROUND "light_midround"
/// Configuring "heavy midround" type rulesets
#define HEAVY_MIDROUND "heavy_midround"
/// Configuring "latejoin" type rulesets
#define LATEJOIN "latejoin"

// Budget pools use stable balance keys independent of ruleset scheduling categories.
/// Opening points for purchases prepared before job distribution.
#define DYNAMIC_BUDGET_ROUNDSTART "roundstart"
/// Accrued points shared by light and heavy midround purchases.
#define DYNAMIC_BUDGET_MIDROUND "midround"
/// Arrival points and roundstart rollover, also available for midround shortfalls.
#define DYNAMIC_BUDGET_LATEJOIN "latejoin"

/// A defeated wizard supplies news when no team has a result.
#define DYNAMIC_RESULT_WIZARD 1
/// A cult's outcome takes precedence over individual defeats.
#define DYNAMIC_RESULT_CULT 2
/// Nuclear operations take precedence over other Dynamic outcomes.
#define DYNAMIC_RESULT_NUCLEAR 3

/// Round time threshold for which a ruleset type will be selected
#define TIME_THRESHOLD "time_threshold"
/// Lower end for cooldown duration for a ruleset type
#define EXECUTION_COOLDOWN_LOW "execution_cooldown_low"
/// Upper end for cooldown duration for a ruleset type
#define EXECUTION_COOLDOWN_HIGH "execution_cooldown_high"

// Tiers, don't change these randomly
/// Tier 0, no antags at all
#define DYNAMIC_TIER_GREEN 0
/// Tier 1, low amount of antags
#define DYNAMIC_TIER_LOW 1
/// Tier 2, medium amount of antags
#define DYNAMIC_TIER_LOWMEDIUM 2
/// Tier 3, high amount of antags
#define DYNAMIC_TIER_MEDIUMHIGH 3
/// Tier 4, maximum amount of antags
#define DYNAMIC_TIER_HIGH 4

// Ruleset flags
/// Ruleset denotes that it involves an outside force spawning in to attack the station
#define RULESET_INVADER (1<<0)
/// Multiple high impact rulesets cannot be selected unless we're at the highest tier
#define RULESET_HIGH_IMPACT (1<<1)
/// Ruleset can be configured by admins (implements /proc/configure_ruleset)
/// Only implemented for midrounds currently
#define RULESET_ADMIN_CONFIGURABLE (1<<2)
/// Applied to rulesets which intentionally share a pref_flag with another rulesets
/// Denotes multiple rulesets which abide by the same preference, but are each a variation of some base ruleset
#define RULESET_VARIATION (1<<3)
/// Individual roundstart role eligible for the shared mass purchase draw.
#define RULESET_MASS_PURCHASABLE (1<<4)
/// Administrators may grant this roundstart role to an existing crew member during play.
#define RULESET_LIVE_RECRUITMENT (1<<5)

/// Href for cancelling midround rulesets before execution
#define MIDROUND_CANCEL_HREF(purchase) "(<a href='byond://?src=[REF(src)];admin_cancel_midround=[REF(purchase)]'>CANCEL</a>)"
/// Href for rerolling midround rulesets before execution
#define MIDROUND_REROLL_HREF(purchase, rulesets) "[length(rulesets) > 1 \
	? "(<a href='byond://?src=[REF(src)];admin_reroll=[REF(purchase)]'>SOMETHING ELSE</a>)" \
	: "([span_tooltip("There are no more rulesets to pick from!", "NOTHING ELSE")])"\
]"

/// Value returned when an administrator cancels purchase configuration.
#define RULESET_CONFIG_CANCEL "Cancel"

/// Used to easily get a config entry for a dynamic ruleset or tier
#define GET_DYNAMIC_CONFIG(some_typepath, var_name) SSdynamic.get_config_value(some_typepath, NAMEOF(some_typepath, ##var_name), some_typepath::##var_name)

/// Delivery failed without leaving a live deployment.
#define DYNAMIC_REFUND 0
/// Delivery met the strategy's requirements.
#define DYNAMIC_COMMIT 1
/// A partial team could not be safely rolled back.
#define DYNAMIC_COMMIT_DEGRADED 2

/// The attempt is waiting for selection, scheduling or funding.
#define PURCHASE_PENDING "pending"
/// Candidate collection and reservation are underway.
#define PURCHASE_PREPARING "preparing"
/// The roster is reserved and waiting for execution.
#define PURCHASE_PREPARED "prepared"
/// Final validation and role delivery are underway.
#define PURCHASE_EXECUTING "executing"
/// Delivery has committed and the final charge has been settled.
#define PURCHASE_COMPLETED "completed"
/// The attempt ended without a charge and released its reservation.
#define PURCHASE_CANCELLED "cancelled"
