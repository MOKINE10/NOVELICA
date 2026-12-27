extends SceneTree
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Dialogue = preload("res://Runtime/Godot/Display/DialogueText.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
var failures := 0
var finished := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: call_deferred("run")

func entry(kind: String, text: String, layer: int) -> Entry:
	var result := Entry.new()
	result.kind = kind
	result.display_name = "Main" if kind == "main_text" else "Sub"
	result.layer = layer
	result.text = text
	if kind == "main_text": result.speaker = "{player}"
	return result

# Three Segments. The first asks the game for a score.
func fixture() -> Book:
	var book := Book.new()
	book.autoplay = false
	book.variable_definitions = [{"name":"Result","type":"Number","initial":0,"save_in":"Bookmark"}, {"name":"player","type":"Text","initial":"スウ","save_in":"System"}]
	var section := Section.new()
	section.name = "Main"
	book.add_child(section)
	book.first_section_id = section.section_id
	for i in 3:
		var segment := Segment.new()
		section.add_child(segment)
		var block := Block.new()
		block.wait = 0.5
		var objects: Array[Entry] = [entry("main_text", "{Result}点。x^{2}", 1), entry("sub_text", "{Result}/100", 2)]
		block.objects = objects
		segment.add_child(block)
	section.get_child(0).on_end = [{"action":"Send Message","message":"score","payload":"{}"}]
	section.get_child(1).on_start = [{"action":"Update Variable","variable":"count","operation":"Add","expression":"1","run_again":false}]
	return book

func shown(book: Book) -> Array:
	var block = book.get_sections()[0].get_current_segment().get_current_block()
	var main = block.get_object(0).find_children("*", "", true, false).filter(func(node): return node is Dialogue)
	var sub = block.get_object(1).find_children("*", "", true, false).filter(func(node): return node is Dialogue)
	return [main[0].text, main[1].text, sub[0].text]

func check_book() -> void:
	var book := fixture()
	var changes := []
	book.variable_changed.connect(func(name, value): changes.append([name, value]))
	book.game_message.connect(func(message, _payload):
		if message == "score": check(book.set_variable("Result", 85), "The game answers"))
	root.add_child(book)
	book.set_process(false)
	await process_frame
	await process_frame
	check(book.set_variable("player", "エーコ"), "Set before playing")
	check(book.play() and book.get_variable("Result") == 0, "Start with initial values")
	check(shown(book) == ["エーコ", "0点。x2", "0/100"], "Values in speaker, dialogue and Sub Text %s" % [shown(book)])
	book.set_variable("Result", 5)
	check(shown(book)[1] == "0点。x2", "The shown text does not change under the reader")
	book.advance(0.6)
	check(shown(book)[1] == "85点。x2" and book.evaluate("Result >= 70 and count == 1") == true, "The next Segment uses the score %s" % [shown(book)])
	check(changes == [["player","エーコ"], ["Result",0], ["Result",5], ["Result",85], ["count",1]], "Every change is reported once and in order %s" % [changes])
	book.advance(0.5)
	check(book.seek_segment(1) and book.variables.count == 1, "Rewinding does not count again")
	check(not book.set_variable("Result", "A") and book.get_variable("Result") == 85 and not book.last_error.is_empty(), "Reject a wrong type")
	var state: Dictionary = JSON.parse_string(JSON.stringify(book.capture_variables()))
	book.reset_variables()
	check(book.variables == {"Result":0, "player":"スウ"}, "Reset")
	check(book.restore_variables(state) and book.variables.Result == 85.0, "Restore from a save file")
	book.stop()
	check(book.restore_variables(state) and book.play() and book.variables.Result == 85.0, "Play on with a loaded state")
	check(book.play() and book.variables.Result == 0 and book.variables.player == "エーコ", "Playing again resets the score, but not the name")
	book.stop()
	book.variables = {}
	var section: Section = book.get_sections()[0]
	section.variables = {}
	section.get_child(2).variables = {}
	check(section.play() and section.variables.Result == 0, "A Section uses the list of its Book")
	section.variables.merge({"Result":3, "player":"A"}, true)
	check(section.play() and section.variables.Result == 0 and section.variables.player == "A", "It resets the same way")
	section.stop()
	section.variables.Result = 3
	section.keep_variables_once = true
	check(section.play() and section.variables.Result == 3, "Keep values entered for a test")
	check(section.play() and section.variables.Result == 0, "But only once")
	section.stop()
	check(section.get_child(2).play() and section.get_child(2).variables.player == "スウ", "So does a Segment")
	section.get_child(2).stop()
	book.variable_definitions = [{"name":"Result","type":"Number","initial":"x"}]
	check(not book.play() and book.last_error.contains("Result"), "Refuse a broken list")
	book.free()
	finished += 1

# Set Next Segment returns to the second Segment until it was played three times.
func check_loop() -> void:
	var book := fixture()
	var section: Section = book.get_sections()[0]
	section.get_child(1).on_end = [{"action":"Wait Until","expression":"count >= 3 or back"}, {"action":"Set Next Segment","segment_id":section.get_child(1).segment_id,"jump_priority":false,"fallback":""}]
	book.variables.back = true
	root.add_child(book)
	book.set_process(false)
	await process_frame
	await process_frame
	book.play()
	book.advance(0.6)
	check(book.variables.count == 1, "First round")
	book.advance(0.5)
	check(book.variables.count == 2, "An authored jump back counts again")
	book.seek_segment(1)
	check(book.variables.count == 2, "But not a rewind")
	book.free()
	finished += 1

func check_layout() -> void:
	var font := entry("main_text", "", 1)
	var plain := Dialogue.new()
	var raised := Dialogue.new()
	for item in [plain, raised]:
		item.size = Vector2(500, 400)
		root.add_child(item)
	var text := "長い行でも折り返しは崩れません。たとえば a%s+b%s のような式です。\n\n次の段落"
	plain.configure(text % ["", ""], font, 38, true)
	raised.configure(text % ["^{2}", "^{2}"], font, 38, true)
	check(raised.get_line_count() == plain.get_line_count() and raised.get_baseline(3) == plain.get_baseline(3), "Same lines and baselines")
	check(raised.text.contains("a2+b2") and raised.get_line_count() >= 4, "Shown text")
	plain.free()
	raised.free()
	finished += 1

func check_save() -> void:
	var io := Text.new()
	var book := fixture()
	var files := io.export_files(book)
	check(io.error.is_empty(), "Export " + io.error)
	var copy = io.import_files(files)
	check(copy != null and copy.variable_definitions == book.variable_definitions, "Keep the list " + io.error)
	check(copy != null and ["Book.json", "Variables.yaml"].all(func(file): return io.export_files(copy).get(file) == files[file]), "Stable Book.json and Variables.yaml")
	check(not files["Book.json"].contains("variable_"), "The list has its own file")
	check(copy != null and copy.get_sections()[0].get_segments()[1].on_start == book.get_sections()[0].get_segments()[1].on_start, "Keep the options of Update Variable")
	if copy != null: copy.free()
	book.variable_definitions = []
	check(not io.export_files(book).has("Variables.yaml"), "No file for an empty list")
	book.free()
	finished += 1

func write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func check_folder() -> void:
	var folder := "res://.godot/variables_%d" % OS.get_process_id()
	var path := folder + "/Variables.yaml"
	var io := Text.new()
	var book := fixture()
	var list: Array = book.variable_definitions
	book.variable_definitions = []
	check(io.save_book(book, folder) and not FileAccess.file_exists(path), "Save without variables " + io.error)
	write(path, "reset:\n  score: 0  # 点数\n")
	check(io.save_book(book, folder) and not FileAccess.file_exists(path) and FileAccess.get_file_as_string(Text.previous_folder(folder) + "/Variables.yaml").contains("点数"), "A replaced file is kept once " + io.error)
	write(path, "reset:\n  score: 0  # 点数\n")
	var loaded = io.load_book(folder)
	check(loaded != null and loaded.variable_definitions == [{"name":"score","type":"Number","initial":0,"save_in":"Bookmark"}], "Read a file written by hand " + io.error)
	loaded.variable_definitions = loaded.variable_definitions + list
	check(io.save_book(loaded, folder), "Save " + io.error)
	var text := FileAccess.get_file_as_string(path)
	check(text == "bookmark:\n  score: 0  # 点数\n  Result: 0\n\n# ゲーム全体で残す\nsystem:\n  player: \"スウ\"\n", "Keep the comment and add the rest " + text)
	check(io.save_book(loaded, folder) and FileAccess.get_file_as_string(path) == text, "Save again without a change " + io.error)
	write(path, text.replace("スウ\"", "スウ"))
	check(io.load_book(folder) == null and io.error.contains("Variables.yaml:7"), "Report the line " + io.error)
	write(path, text)
	io.error = ""
	loaded.variable_definitions = list
	check(io.save_book(loaded, folder) and not FileAccess.get_file_as_string(path).contains("score"), "Remove one variable " + io.error)
	loaded.variable_source = loaded.variable_source.replace("  # 点数", "")
	loaded.variable_definitions = []
	check(io.save_book(loaded, folder) and not FileAccess.file_exists(path), "Remove the file with the last variable " + io.error)
	book.free()
	loaded.free()
	finished += 1

func run() -> void:
	await check_book()
	await check_loop()
	check_layout()
	check_save()
	check_folder()
	check(finished == 5, "Every check ran to its end")
	print("Variables ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
