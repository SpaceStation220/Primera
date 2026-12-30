/**
 * Holds optional state specific to one ruleset execution.
 *
 * A [/datum/dynamic_purchase] creates a context only when its definition declares a context type.
 */
/datum/dynamic_context

/**
 * Keeps the chosen original across the clone recruitment poll.
 *
 * The weak reference allows the original to disappear during recruitment.
 */
/datum/dynamic_context/paradox_clone
	/// Weak reference to the character named in the clone poll.
	var/datum/weakref/target

/**
 * Stores the fugitive and hunter stories for one escape.
 *
 * The ruleset passes the chosen hunter story into its delayed callbacks.
 */
/datum/dynamic_context/fugitives
	/// Story that determines fugitive equipment and appearance.
	var/fugitive_backstory
	/// Hunter group to recruit when the pursuit starts.
	var/hunter_backstory

/**
 * Holds an optional pirate gang selection for one admin request.
 *
 * An unset pool leaves the choice to the normal gang pool.
 */
/datum/dynamic_context/pirates
	/// Private gang choices for this request, or null for the default pool.
	var/list/pirate_pool

/**
 * Coordinates the first hatch announcement for one group of eggs.
 *
 * Each purchase listens to its own founders, so independent outbreaks can announce separately.
 */
/datum/dynamic_context/spiders
	/// Spider ruleset that sends the delayed announcement.
	var/datum/dynamic_ruleset/midround/spiders/definition
	/// Whether a hatch has already triggered the warning timer.
	var/announcement_scheduled = FALSE

/**
 * Listen for a founder hatching from this egg.
 *
 * Each watched egg reports to the context for its own purchase.
 *
 * Arguments:
 * * egg - Founder egg created by the outbreak.
 * * ruleset - Shared definition of the requested role.
 */
/datum/dynamic_context/spiders/proc/watch(obj/egg, datum/dynamic_ruleset/midround/spiders/ruleset)
	definition = ruleset
	RegisterSignal(egg, COMSIG_GHOSTROLE_SPAWNED, PROC_REF(on_founder_hatched))

/**
 * Schedule the station warning on the first successful hatch.
 *
 * Later hatches unregister their listeners without scheduling another warning.
 *
 * Arguments:
 * * source - Egg that emitted the ghost role spawn signal.
 */
/datum/dynamic_context/spiders/proc/on_founder_hatched(datum/source)
	SIGNAL_HANDLER
	UnregisterSignal(source, COMSIG_GHOSTROLE_SPAWNED)
	if(announcement_scheduled)
		return
	announcement_scheduled = TRUE
	addtimer(CALLBACK(definition, TYPE_PROC_REF(/datum/dynamic_ruleset/midround/spiders, announce_spiders)), rand(240, 270) SECONDS)
