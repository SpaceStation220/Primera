/obj/item/paper/carbon
	name = "sheet of carbon"
	icon_state = "paper_stack"
	inhand_icon_state = "paper"
	show_written_words = FALSE
	var/copied = FALSE
	/// Instructions and feedback for the single tear-off copy.
	var/copy_hint = "Right-click to tear off the carbon-copy (you must use both hands)."
	var/copy_required_message = "Take off the carbon copy first."
	var/copy_missing_message = "There are no more carbon copies attached to this paper!"
	var/copy_removed_message = "You tear off the carbon-copy!"

/obj/item/paper/carbon/update_icon_state()
	if(copied)
		icon_state = "paper"
	else
		icon_state = "paper_stack"
	if(get_total_length())
		icon_state = "[icon_state]_words"
	return ..()

/obj/item/paper/carbon/examine()
	. = ..()
	if(copied)
		return
	. += span_notice(copy_hint)

/obj/item/paper/carbon/click_alt(mob/living/user)
	if(!copied)
		to_chat(user, span_notice(copy_required_message))
		return CLICK_ACTION_BLOCKING
	return CLICK_ACTION_SUCCESS

/obj/item/paper/carbon/proc/removecopy(mob/living/user)
	if(copied)
		to_chat(user, span_notice(copy_missing_message))
		return

	var/obj/item/paper/copy = copy(/obj/item/paper/carbon_copy, loc.drop_location(), FALSE)
	copy.name = carbon_copy_name(copy)
	to_chat(user, span_notice(copy_removed_message))
	copied = TRUE
	update_icon_state()
	user.put_in_hands(copy)

/// Default name of a torn-off copy. Special copies may use their own name.
/obj/item/paper/carbon/proc/carbon_copy_name(obj/item/paper/copy)
	return "\improper Copy - [name]"

/obj/item/paper/carbon/attack_hand_secondary(mob/user, list/modifiers)
	. = ..()
	if(. == SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN)
		return

	if(loc == user && user.is_holding(src))
		removecopy(user)
		return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/item/paper/carbon_copy
	icon_state = "cpaper"
