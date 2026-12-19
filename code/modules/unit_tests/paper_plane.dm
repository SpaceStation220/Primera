/// Both parts of a carbon sheet should fold independently once separated.
/datum/unit_test/carbon_paper_plane/Run()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/paper/carbon/sheet = allocate(/obj/item/paper/carbon)
	TEST_ASSERT(user.put_in_active_hand(sheet), "Could not hold the carbon sheet.")
	TEST_ASSERT(!findtext(jointext(sheet.examine(user), " "), "Alt + ЛКМ"), "The intact sheet advertised folding.")
	user.base_click_alt(sheet)
	TEST_ASSERT(user.is_holding(sheet) && !sheet.copied, "Folding should leave an intact carbon sheet alone.")

	sheet.attack_hand_secondary(user, list())
	var/obj/item/paper/carbon_copy/duplicate = locate() in user
	TEST_ASSERT_NOTNULL(duplicate, "Tearing the sheet did not produce a copy.")
	allocated += duplicate
	for(var/obj/item/paper/part as anything in list(sheet, duplicate))
		TEST_ASSERT(findtext(jointext(part.examine(user), " "), "Alt + ЛКМ"), "Missing folding hint for [part.type].")
		user.base_click_alt(part)
		var/obj/item/paperplane/plane = part.loc
		TEST_ASSERT(istype(plane) && user.is_holding(plane), "Alt-click failed to fold [part.type].")
		plane.attack_self(user)
		TEST_ASSERT(user.is_holding(part), "Unfolding did not return the same [part.type].")
	TEST_ASSERT(sheet.copied, "Unfolding restored a spent carbon copy.")
