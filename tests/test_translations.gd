extends "res://tests/test_variables.gd"
const Inside = preload("res://tests/helpers/Inside.gd")
const Translations = preload("res://Runtime/Godot/Text/Translations.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const Csv = preload("res://Core/Text/CsvText.gd")
const Choice = preload("res://Runtime/Godot/UI/Kit/Choice.gd")
const Toggle = preload("res://Runtime/Godot/UI/Kit/ToggleInput.gd")

func ui(book: Book) -> Control:
	return book.get_ui_layer().get_node("Root")

func add_ui(book: Book, control: Control, title: String) -> Control:
	control.name = title
	ui(book).add_child(control)
	control.owner = book.get_ui_layer()
	return control

func table(items: Array, texts: Dictionary) -> Dictionary:
	var rows := [["Key", "Text"]]
	for item in items:
		if texts.has(item.source): rows.append([item.key, texts[item.source]])
	return Localization.new().update(items, {}, Csv.write(rows)).entries

func next(book: Book, index: int) -> void:
	for i in 40:
		if book.get_sections()[0].current_index == index: return
		book.advance(0.1)

func duration(book: Book) -> float:
	return book.get_sections()[0].get_segments()[0].get_blocks()[0].get_playback_duration()

func check_display() -> void:
	var book := fixture()
	var image := "res://Assets/Img/aka.png"
	var place := "Img/aka.png"
	var other := "res://Assets/Img/aka_black.png"
	var section: Section = book.get_sections()[0]
	for segment in section.get_segments():
		var block: Block = segment.get_blocks()[0]
		var entry_image := Entry.new()
		entry_image.kind = "image"
		entry_image.display_name = "Pic"
		entry_image.layer = 3
		entry_image.image = load(image)
		block.bg_image = load(image)
		var objects: Array[Entry] = block.objects.duplicate()
		objects.append(entry_image)
		block.objects = objects
	section.get_child(1).get_child(0).objects[0].speaker = "エーコ"
	root.add_child(book)
	book.set_process(false)
	var choice: Choice = add_ui(book, Choice.new(), "Choice")
	choice.options = "押す\nやめる | false\n三つ | 3"
	var toggle: Toggle = add_ui(book, Toggle.new(), "Toggle")
	toggle.toggles = "[x] かさ | umbrella\n本 | book"
	var label: Label = add_ui(book, Label.new(), "Title")
	label.text = "だいめい"
	var clock: Label = add_ui(book, Label.new(), "Clock")
	clock.text = "0:00"
	var notice: Label = add_ui(book, Label.new(), "Notice")
	notice.text = "おしらせ"
	book._ui_text.remember(ui(book))
	await process_frame
	await process_frame
	var items := Translations.items(book)
	var sources := items.map(func(item): return item.source)
	for source in ["エーコ", "{player}", "{Result}点。x^{2}", "押す", "やめる", "三つ", "かさ", "本", "だいめい", "決定", place]: check(source in sources, "Listed: " + source)
	check("0:00" not in sources and sources.count(place) == 1, "Leave out texts without words and repeated files")
	book.translations = {"en": table(items, {"エーコ": "Eiko", "{Result}点。x^{2}": "{Result} points. x^{2}", "押す": "Press", "三つ": "Three", "かさ": "Umbrella", "だいめい": "Title", "決定": "OK", "おしらせ": "News", place: "Img/aka_black.png"})}
	check(book.get_languages() == ["en"], "Languages")
	book.set_variable("player", "スウ")
	check(book.play(), "Play the original " + book.last_error)
	var plain := shown(book)
	var seconds := duration(book)
	var heard := []
	book.settings.language_changed.connect(func(value): heard.append(value))
	notice.text = "ゲームが書いた文"
	book.settings.language = "en"
	check(plain == ["スウ", "0点。x2", "0/100"] and shown(book) == ["スウ", "0 points. x2", "0/100"], "Change the text at once, keep the rest %s" % [shown(book)])
	check(book.playing and duration(book) == seconds and heard == ["en"], "The same time")
	var block = section.get_current_segment().get_current_block()
	check(Inside.content(Inside.objects(block)[2]).texture.resource_path == image, "The picture stays until the next Block")
	check(choice.options == "Press | \"押す\"\nやめる | false\nThree | 3" and Choice.Rules.options(choice.options).map(func(option): return option.value) == ["押す", false, 3], "Options keep their values " + choice.options)
	check(toggle.toggles == "[x] Umbrella | umbrella\n本 | book" and toggle.submit_text == "OK" and label.text == "Title" and notice.text == "ゲームが書いた文", "Other elements")
	next(book, 1)
	block = section.get_current_segment().get_current_block()
	check(shown(book)[0] == "Eiko" and Inside.content(Inside.objects(block)[2]).texture.resource_path == other and block.objects[2].image.resource_path == image, "Speaker and picture of the next Block")
	book.settings.language = "fr"
	check(shown(book)[0] == "エーコ" and label.text == "だいめい", "An unknown language shows the original")
	book.settings.language = ""
	check(choice.options == "押す\nやめる | false\n三つ | 3" and toggle.toggles == "[x] かさ | umbrella\n本 | book", "Back to the authored elements")
	next(book, 2)
	check(Inside.content(Inside.objects(section.get_current_segment().get_current_block())[2]).texture.resource_path == image, "Original picture")
	book.stop()
	book.translations.en["asset:" + place].text = "res://none.png"
	book.settings.language = "en"
	check(book.play() and Inside.content(Inside.objects(section.get_current_segment().get_current_block())[2]).texture.resource_path == image, "A missing file shows the original")
	var clip := Entry.new()
	clip.kind = "video"
	clip.display_name = "Clip"
	clip.layer = 4
	clip.video = load("res://Assets/Video/Motion.ogv")
	var with_video: Array[Entry] = [clip]
	section.get_child(0).get_child(0).objects = with_video + section.get_child(0).get_child(0).objects
	book.translations.en["asset:" + clip.video.resource_path] = {"text": "res://Assets/Video/MotionAudio.mp4", "source": clip.video.resource_path}
	check(book.play() and Inside.content(Inside.objects(section.get_current_segment().get_current_block())[0]).stream.resource_path.ends_with("MotionAudio.mp4"), "Another video")
	book.stop()
	# Played in either language, everything happens at the same time.
	var times := []
	for language in ["", "en"]:
		book.settings.language = language
		book.play()
		var steps := []
		for i in 100:
			steps.append([section.current_index, book.playing])
			book.advance(0.05)
		times.append(steps)
	check(times[0] == times[1], "Same timing")
	var io := Text.new()
	var files := io.export_files(book)
	check(io.error.is_empty() and not files["Main.txt"].contains("points") and not files["Book.json"].contains("points"), "The scenario stays as it is " + io.error)
	var copy = io.import_files(files)
	check(copy != null and copy.translations == book.translations and io.export_files(copy).get("Translations/en.json") == files["Translations/en.json"], "Round trip " + io.error)
	if copy != null: copy.free()
	files["Translations/en.json"] = "{"
	check(io.import_files(files) == null and io.error.contains("Translations/en.json"), "Report a broken file " + io.error)
	book.free()
	finished += 1

func read(path: String) -> String: return FileAccess.get_file_as_string(path)

func check_files() -> void:
	var folder := "res://.godot/translations_%d" % OS.get_process_id()
	var io := Text.new()
	var book := fixture()
	var tools := Translations.new()
	var save := func() -> String:
		var text := Text.new()
		text.save_book(book, folder)
		return text.error
	check(io.save_book(book, folder), "Save " + io.error)
	for code in ["", "../x", "english"]: check(tools.update(book, code, save).is_empty() and not tools.error.is_empty(), "Reject the code " + code)
	var report := tools.update(book, "en", save)
	var path := folder + "/Translations/en.csv"
	check(tools.error.is_empty() and report.untranslated == 7 and FileAccess.file_exists(folder + "/Translations/.gdignore"), "Write the first table %s %s" % [report, tools.error])
	check(FileAccess.get_file_as_bytes(path).slice(0, 3) == PackedByteArray([0xEF, 0xBB, 0xBF]), "Readable by Excel")
	var rows := Csv.new().parse(read(path))
	for row in rows:
		if row[3] == "{Result}点。x^{2}": row[4] = "Score {Result}"
	rows[2][4] = "A very long line of English text. ".repeat(40) + "{Results}"
	write(path, Csv.write(rows))
	report = tools.update(book, "en", save)
	check(report.translated == 3 and report.overflow.size() == 1 and report.notation == report.overflow, "Report long lines and wrong variables %s %s" % [report, tools.error])
	check(book.translations.en.size() == 3 and io.load_book(folder).translations == book.translations, "Saved with the Book " + io.error)
	var saved := read(path)
	var stored := read(folder + "/Translations/en.json")
	check(io.save_book(book, folder) and read(path) == saved and read(folder + "/Translations/en.json") == stored, "An ordinary save leaves the table alone " + io.error)
	# The scenario goes on while the table is out.
	book.get_sections()[0].get_child(1).get_child(0).objects[0].text = "かわった"
	book.get_sections()[0].get_child(2).get_child(0).objects.clear()
	report = tools.update(book, "en", save)
	check(report.review == 1 and report.removed == 1 and read(path).contains("削除済み") and read(path).contains("前の原文："), "Follow the scenario %s" % report)
	check(report.missing.is_empty(), "Every file is there: %s" % [report.missing])
	var before: Dictionary = book.translations
	saved = read(path)
	write(path, "Text\n")
	check(tools.update(book, "en", save).is_empty() and tools.error.contains("en.csv") and is_same(book.translations, before) and read(path) == "Text\n", "Change nothing after an error " + tools.error)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0x4B, 0x65, 0x79, 0x2C, 0x83, 0x58]))
	file.close()
	check(tools.update(book, "en", save).is_empty() and tools.error.contains("UTF-8"), "Reject Shift JIS " + tools.error)
	write(path, saved)
	var text := read(folder + "/Main.txt")
	write(folder + "/Main.txt", text + "\n")
	check(not tools.update(book, "en", save).is_empty() and read(folder + "/Main.txt") == text, "The Book in Godot wins " + tools.error)
	check(not tools.update(book, "ko", save).is_empty() and tools.update(book, "KO", save).is_empty(), "A second language " + tools.error)
	book.translations = {}
	check(io.save_book(book, folder) and not FileAccess.file_exists(folder + "/Translations/en.json") and FileAccess.file_exists(path), "Removing a language keeps its table " + io.error)
	report = tools.update(book, "en", save)
	check(report.translated + report.review == 2 and report.removed == 1, "The table brings it back %s" % report)
	# Another picture for a language has to be there.
	book.get_sections()[0].get_child(0).get_child(0).bg_image = load("res://Assets/Bg/genkan.png")
	tools.update(book, "en", save)
	for item in [["Assets/Img/aka.png", 0], ["none.png", 1]]:
		rows = Csv.new().parse(read(path))
		for row in rows:
			if row[0].begins_with("asset:"): row[4] = "res://" + item[0]
		write(path, Csv.write(rows))
		report = tools.update(book, "en", save)
		check(tools.error.is_empty() and report.missing.size() == item[1], "Look for the picture %s: %s %s" % [item[0], report.missing, tools.error])
	book.free()
	finished += 1

func run() -> void:
	await check_display()
	check_files()
	check(finished == 2, "Every check ran to its end")
	print("Translations ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
