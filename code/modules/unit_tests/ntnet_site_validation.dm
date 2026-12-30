/// Reject malformed addresses and untrusted block payloads before storing a site.
/datum/unit_test/ntnet_site_validation/Run()
	TEST_ASSERT_EQUAL(SSmodular_computers.ntnet_site_address("NTNET://Orbita"), "orbita", "Address was not normalized.")
	TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_address("https://example.com"), "External URL was accepted.")
	TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_address("-orbita"), "Leading hyphen was accepted.")
	TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_address(list("orbita")), "Non-text address was accepted.")

	var/list/blocks = list(list("type" = "p", "text" = "Меню <b>текст</b>"), list("type" = "price", "text" = "Кофе\t5 кредитов"))
	var/list/snapshot = SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", blocks)
	TEST_ASSERT_NOTNULL(snapshot, "Valid Cyrillic page was rejected.")
	var/list/saved_blocks = snapshot["blocks"]
	var/list/first_block = saved_blocks[1]
	TEST_ASSERT_EQUAL(first_block["text"], "Меню <b>текст</b>", "Literal text was not preserved.")
	var/list/original_block = blocks[1]
	original_block["text"] = "Changed"
	TEST_ASSERT_EQUAL(first_block["text"], "Меню <b>текст</b>", "The stored snapshot aliases client data.")

	TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "invalid", blocks), "Unknown category was accepted.")
	TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", list(list("type" = "html", "text" = "<script>"))), "Unknown block type was accepted.")
	TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", list(list("type" = "price", "text" = "Invalid row"))), "Invalid price row was accepted.")
	var/list/too_many_blocks = list()
	for(var/index in 1 to 41)
		too_many_blocks += list(list("type" = "p", "text" = "test"))
	TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", too_many_blocks), "Block limit was not enforced.")

/// Published snapshots must retain their ordered JSON array and remain independent of the draft.
/datum/unit_test/ntnet_site_publication/Run()
	var/list/blocks = list(
		list("type" = "h1", "text" = "Меню"),
		list("type" = "list", "text" = "Бургер\nПицца"),
		list("type" = "price", "text" = "Бургер\t20\nПицца\t10"),
		list("type" = "hr", "text" = ""),
	)
	var/list/draft = SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", blocks)
	TEST_ASSERT_NOTNULL(draft, "Valid draft was rejected.")
	var/list/published = SSmodular_computers.ntnet_copy_site_snapshot(draft)
	var/list/published_blocks = published["blocks"]
	TEST_ASSERT_EQUAL(length(published_blocks), 4, "Publication lost blocks.")
	var/encoded_blocks = json_encode(published_blocks)
	TEST_ASSERT_EQUAL(copytext(encoded_blocks, 1, 2), "\[", "Published blocks must serialize as a JSON array.")
	var/list/decoded_blocks = json_decode(encoded_blocks)
	var/list/heading = decoded_blocks[1]
	var/list/menu = decoded_blocks[3]
	TEST_ASSERT_EQUAL(heading["type"], "h1", "Publication changed block order or type.")
	TEST_ASSERT_EQUAL(heading["text"], "Меню", "Publication lost heading text.")
	TEST_ASSERT_EQUAL(menu["text"], "Бургер\t20\nПицца\t10", "Publication lost price rows.")
	var/list/draft_blocks = draft["blocks"]
	var/list/draft_heading = draft_blocks[1]
	draft_heading["text"] = "Новое меню"
	draft_blocks.Cut()
	TEST_ASSERT_EQUAL(length(published_blocks), 4, "Publication aliases the draft block list.")
	var/list/published_heading = published_blocks[1]
	TEST_ASSERT_EQUAL(published_heading["text"], "Меню", "Publication aliases a draft block.")

/// The extended block schema accepts old blocks and only the documented scalar options.
/datum/unit_test/ntnet_extended_blocks/Run()
	var/list/blocks = list(
		list("type" = "h1", "text" = "Меню", "align" = "center"),
		list("type" = "h2", "text" = "Адрес", "align" = "right"),
		list("type" = "p", "text" = "Текст"),
		list("type" = "list", "text" = "Первый\nВторой", "listStyle" = "number"),
		list("type" = "table", "text" = "Товар\tЦена\tОстаток\nКофе\t5\t", "header" = "hide"),
		list("type" = "info", "text" = "<b>Закрыто</b>", "variant" = "warning", "align" = "left"),
		list("type" = "quote", "text" = "Цитата", "author" = "Автор", "align" = "right"),
		list("type" = "spacer", "text" = "", "spacing" = "large"),
		list("type" = "price", "text" = "Пицца\t10"),
		list("type" = "hr", "text" = ""),
	)
	var/list/draft = SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", blocks)
	TEST_ASSERT_NOTNULL(draft, "Valid extended blocks were rejected.")
	var/list/saved = draft["blocks"]
	TEST_ASSERT_EQUAL(length(saved), length(blocks), "Extended snapshot lost blocks.")
	var/list/old_paragraph = saved[3]
	TEST_ASSERT_EQUAL(length(old_paragraph), 2, "Legacy block acquired unwanted metadata.")
	var/list/published = SSmodular_computers.ntnet_copy_site_snapshot(draft)
	var/list/public_blocks = published["blocks"]
	var/list/decoded = json_decode(json_encode(public_blocks))
	for(var/index = 1; index <= length(blocks); index++)
		var/list/original = blocks[index]
		var/list/result = decoded[index]
		TEST_ASSERT_EQUAL(length(result), length(original), "Publication changed fields at block [index].")
		for(var/field in original)
			TEST_ASSERT_EQUAL(result[field], original[field], "Publication lost [field] at block [index].")
	var/list/draft_quote = saved[7]
	draft_quote["author"] = "Другой автор"
	var/list/public_quote = public_blocks[7]
	TEST_ASSERT_EQUAL(public_quote["author"], "Автор", "Published quote aliases the draft.")

/// Unknown fields, invalid enums, malformed tables and oversized content must never enter storage.
/datum/unit_test/ntnet_extended_block_validation/Run()
	var/list/invalid_blocks = list(
		list("type" = "p", "text" = "test", "align" = "justify"),
		list("type" = "p", "text" = "test", "align" = list("left")),
		list("type" = "p", "text" = "test", "html" = "<b>"),
		list("type" = "hr", "text" = "", "align" = "left"),
		list("type" = "list", "text" = "test", "listStyle" = "roman"),
		list("type" = "table", "text" = "a\tb", "header" = 1),
		list("type" = "table", "text" = "a\tb\nc"),
		list("type" = "table", "text" = "a\tb\tc\td\te"),
		list("type" = "table", "text" = "a"),
		list("type" = "table", "text" = repeat_string(101, "x") + "\tb"),
		list("type" = "table", "text" = "a\tb" + repeat_string(21, "\nc\td")),
		list("type" = "info", "text" = "test", "variant" = "red"),
		list("type" = "quote", "text" = "test", "author" = "line\nbreak"),
		list("type" = "quote", "text" = "test", "author" = repeat_string(101, "x")),
		list("type" = "quote", "text" = repeat_string(1500, "x"), "author" = "a"),
		list("type" = "spacer", "text" = "", "spacing" = "100px"),
		list("type" = "price", "text" = "x\t2", "header" = "hide"),
	)
	for(var/index = 1; index <= length(invalid_blocks); index++)
		TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", list(invalid_blocks[index])), "Invalid extended block [index] was accepted.")
	var/list/blank_table = list(list("type" = "table", "text" = "A\tB\n\t"))
	TEST_ASSERT_NOTNULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", blank_table), "Blank table cells must remain valid.")
	var/list/large_page = list()
	for(var/index in 1 to 9)
		large_page += list(list("type" = "quote", "text" = repeat_string(1400, "x"), "author" = repeat_string(100, "x")))
	TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", large_page), "Page character limit was not enforced for extended blocks.")

/// The format mask and custom information title must survive publication as scalar data.
/datum/unit_test/ntnet_rich_text_publication/Run()
	var/list/blocks = list(
		list("type" = "p", "text" = "Я <b>", "format" = "1a048"),
		list("type" = "p", "text" = "Я🙂", "format" = "1f"),
		list("type" = "info", "text" = "Кофе", "align" = "center", "variant" = "warning", "infoTitle" = "Меню", "format" = "8888"),
		list("type" = "price", "text" = "Кофе\t5", "format" = "888800"),
		list("type" = "table", "text" = "A\tB\nC\tD", "format" = "1000802"),
		list("type" = "info", "text" = "Открыто", "variant" = "success"),
	)
	var/list/draft = SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", blocks)
	TEST_ASSERT_NOTNULL(draft, "Valid rich text blocks were rejected.")
	var/list/published = SSmodular_computers.ntnet_copy_site_snapshot(draft)
	var/list/public_blocks = published["blocks"]
	var/list/decoded = json_decode(json_encode(public_blocks))
	for(var/index = 1; index <= length(blocks); index++)
		var/list/original = blocks[index]
		var/list/result = decoded[index]
		TEST_ASSERT_EQUAL(length(result), length(original), "Publication changed fields at rich text block [index].")
		for(var/field in original)
			TEST_ASSERT_EQUAL(result[field], original[field], "Publication lost [field] at rich text block [index].")
	var/list/draft_blocks = draft["blocks"]
	var/list/draft_info = draft_blocks[3]
	draft_info["format"] = "1111"
	draft_info["infoTitle"] = "Новый заголовок"
	var/list/public_info = public_blocks[3]
	TEST_ASSERT_EQUAL(public_info["format"], "8888", "Publication aliases draft formatting.")
	TEST_ASSERT_EQUAL(public_info["infoTitle"], "Меню", "Publication aliases draft title.")

/// Reject invalid masks, unsupported block options, control characters and oversized titles.
/datum/unit_test/ntnet_rich_text_validation/Run()
	var/list/invalid_blocks = list(
		list("type" = "p", "text" = "Я", "format" = "11"),
		list("type" = "p", "text" = "abc", "format" = "11"),
		list("type" = "p", "text" = "a", "format" = "g"),
		list("type" = "p", "text" = "a", "format" = "F"),
		list("type" = "p", "text" = "a", "format" = "\n"),
		list("type" = "p", "text" = "a", "format" = list("1")),
		list("type" = "p", "text" = "a", "format" = 1),
		list("type" = "p", "text" = "a", "format" = ""),
		list("type" = "p", "text" = "a", "format" = repeat_string(1501, "1")),
		list("type" = "hr", "text" = "a", "format" = "1"),
		list("type" = "spacer", "text" = "a", "format" = "1"),
		list("type" = "p", "text" = "a", "infoTitle" = "Not an info block"),
		list("type" = "info", "text" = "a", "infoTitle" = "line\nbreak"),
		list("type" = "info", "text" = "a", "infoTitle" = repeat_string(101, "x")),
		list("type" = "info", "text" = repeat_string(1500, "x"), "infoTitle" = "a"),
	)
	for(var/index = 1; index <= length(invalid_blocks); index++)
		TEST_ASSERT_NULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", list(invalid_blocks[index])), "Invalid rich text block [index] was accepted.")
	var/list/valid_blocks = list(
		list("type" = "p", "text" = repeat_string(1500, "я"), "format" = repeat_string(1500, "f")),
		list("type" = "info", "text" = "", "infoTitle" = "Только заголовок"),
		list("type" = "info", "text" = "Без заголовка", "infoTitle" = ""),
	)
	TEST_ASSERT_NOTNULL(SSmodular_computers.ntnet_site_snapshot("Орбита", "Заведения", valid_blocks), "Valid maximum-length format or optional title was rejected.")

/// The upload buffer never exposes an incomplete document to the site validator.
/datum/unit_test/ntnet_site_upload/Run()
	var/datum/ntnet_site_upload/upload = new
	var/list/blocks = list()
	for(var/index in 1 to 8)
		blocks += list(list("type" = "p", "text" = repeat_string(1500, "я"), "format" = repeat_string(1500, "f")))
	var/list/document = list("title" = "Орбита", "category" = "Заведения", "blocks" = blocks)
	var/source = json_encode(document)
	var/list/parts = list()
	// Split at Unicode character boundaries, as the client does.
	for(var/index = 1; index <= length_char(source); index += 1000)
		parts += copytext_char(source, index, index + 1000)
	upload.count = length(parts)
	TEST_ASSERT_NULL(upload.decode_document(), "An empty upload was decoded.")
	for(var/index in 1 to length(parts))
		TEST_ASSERT(upload.accept_part(index - 1, parts[index]), "Valid part was rejected.")
		TEST_ASSERT(upload.accept_part(index - 1, parts[index]), "Identical duplicate was rejected.")
		TEST_ASSERT_EQUAL(upload.next, index, "Duplicate advanced the upload.")
		if(index < length(parts))
			TEST_ASSERT_NULL(upload.decode_document(), "Incomplete document was decoded.")
	var/list/decoded = upload.decode_document()
	TEST_ASSERT_NOTNULL(decoded, "Complete long document was rejected.")
	var/list/snapshot = SSmodular_computers.ntnet_site_snapshot(decoded["title"], decoded["category"], decoded["blocks"])
	TEST_ASSERT_NOTNULL(snapshot, "Valid 12000-character page was rejected after upload.")
	var/list/published = SSmodular_computers.ntnet_copy_site_snapshot(snapshot)
	TEST_ASSERT_EQUAL(json_encode(published), json_encode(document), "Upload lost content or formatting.")
	qdel(upload)

/// Malformed, cancelled and excessive transfers cannot yield a writable document.
/datum/unit_test/ntnet_site_upload_invalid/Run()
	var/datum/ntnet_site_upload/upload = new
	upload.count = 2
	TEST_ASSERT(!upload.accept_part(1, "x"), "Out-of-order part was accepted.")
	TEST_ASSERT_NULL(upload.decode_document(), "Out-of-order upload was decoded.")
	qdel(upload)
	upload = new
	upload.count = 2
	TEST_ASSERT(upload.accept_part(0, "x"), "Initial part was rejected.")
	TEST_ASSERT(!upload.accept_part(0, "y"), "Conflicting duplicate was accepted.")
	TEST_ASSERT_EQUAL(length(upload.parts), 0, "Rejected transfer retained its buffer.")
	qdel(upload)
	upload = new
	upload.count = 1
	TEST_ASSERT(!upload.accept_part(0, repeat_string(8193, "x")), "Oversized part was accepted.")
	qdel(upload)
	upload = new
	upload.count = 64
	for(var/index in 0 to 14)
		TEST_ASSERT(upload.accept_part(index, repeat_string(8192, "x")), "Valid-size part was rejected.")
	TEST_ASSERT(!upload.accept_part(15, repeat_string(8192, "x")), "Total byte limit was not enforced.")
	qdel(upload)
	upload = new
	upload.count = 1
	TEST_ASSERT(upload.accept_part(0, "not JSON"), "Staging failed before JSON validation.")
	TEST_ASSERT_NULL(upload.decode_document(), "Malformed JSON was decoded.")
	upload.fail("Cancelled")
	TEST_ASSERT_NULL(upload.decode_document(), "Cancelled transfer was decoded.")
	TEST_ASSERT_EQUAL(length(upload.parts), 0, "Cancelled transfer retained its buffer.")
	qdel(upload)
