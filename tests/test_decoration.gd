extends "res://tests/test_variables.gd"
const Inside = preload("res://tests/helpers/Inside.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const STAR := "res://Assets/Bg/genkan.png"
const NEW := ["bold", "italic", "edge", "edge_color", "edge_size", "shadow", "shadow_color", "shadow_offset", "line_spacing", "letter_spacing", "ruby_size"]

func label(source: String, changes := {}, wide := 600.0, names := {}) -> Dialogue:
	var entry := Entry.new()
	entry.kind = "main_text"
	for key in changes: entry.set(key, changes[key])
	var result := Dialogue.new()
	result.size = Vector2(wide, 400)
	result.configure(source, entry, 40, true, {}, names)
	root.add_child(result)
	return result

func baselines(source: String, changes := {}, wide := 600.0) -> Array:
	var shown := label(source, changes, wide)
	var result := range(shown.get_line_count()).map(func(line): return shown.get_baseline(line))
	shown.free()
	return result

func check_layout() -> void:
	var plain := baselines("あ\nい\nう")
	for source in ["[b]あ[/b]\n[i]い[/i]\n[s]う[/s]", "[u]あ[/u]\n[red]い[/red]\n[edge]う[/edge]", "[shadow]あ[/shadow]\n[size=50%]い[/size]\nう_{1}^{2}"]:
		check(baselines(source) == plain, "The same lines for " + source.c_escape() + str(baselines(source)))
	var ruby := baselines("あ\n[ruby=い]い[/ruby]\nう")
	check(ruby[0] == plain[0] and ruby[1] > plain[1] and is_equal_approx(ruby[2] - ruby[1], plain[2] - plain[1]), "Only the line with a reading moves %s" % [ruby])
	check(baselines("[dot]あ[/dot]")[0] > plain[0] or baselines("[dot]あ[/dot]")[0] == plain[0], "Dots")
	var big := baselines("あ\n[size=200%]い[/size]\nう")
	check(big[1] > plain[1] and big[2] - big[1] > plain[2] - plain[1], "Large characters need room above and below %s" % [big])
	check(is_equal_approx(baselines("あ\nい", {"line_spacing": 10.0})[1], plain[1] + 10), "Line Spacing")
	var spaced := label("ああああ", {"letter_spacing": 5})
	check(spaced.first_line_width() == 175.0, "Letter Spacing %s" % spaced.first_line_width())
	spaced.free()
	# A text on its own has room for what reaches over its letters.
	var alone := func(changes: Dictionary) -> Vector2:
		var entry := Entry.new()
		entry.kind = "text"
		for key in changes: entry.set(key, changes[key])
		var result := Dialogue.new()
		result.configure("あい", entry, 40, false, {}, {}, true)
		var size: Vector2 = result.custom_minimum_size
		result.free()
		return size
	var bare: Vector2 = alone.call({})
	check(bare.x == 80.0 and alone.call({"edge": true, "edge_size": 6}) == bare + Vector2(12, 12), "Room for an edge: %s %s" % [bare, alone.call({"edge": true, "edge_size": 6})])
	# Four characters fit. A pair with a reading is not divided.
	var pair := label("ああ[ruby=かんじ]漢字[/ruby]", {}, 130)
	check(Inside.paragraphs(pair)[0].get_line_range(0) == Vector2i(0, 2) and pair.text == "ああ漢字", "Keep a word together")
	pair.free()
	var long := label("[ruby=うけたまわ]承[/ruby]る")
	check(long.first_line_width() == 140.0, "Spread below a long reading %s" % long.first_line_width())
	long.free()
	# Also at the end of the text, or of a line, the reading fits its characters.
	for source in ["[ruby=うけたまわ]承[/ruby]", "ああ[ruby=うけたまわ]承[/ruby]", "[ruby=うけたまわ]承[/ruby][ruby=うけたまわ]承[/ruby]"]:
		var last := label(source, {}, 210 if source.begins_with("ああ") else 120)
		for i in last.get_line_count(): check(Inside.paragraphs(last)[0].get_line_width(i) in [80.0, 100.0, 180.0], "%s line %d is %s wide" % [source, i, Inside.paragraphs(last)[0].get_line_width(i)])
		last.free()
	var image := label("あ[img=star]い", {}, 600, {"images": {"star": load(STAR)}})
	var texture: Texture2D = load(STAR)
	check(absf(image.first_line_width() - 80 - 40.0 * texture.get_width() / texture.get_height()) < 1.0 and image.text == "あい", "Picture %s" % image.first_line_width())
	image.free()
	var bold := label("[b=off]あ[/b]い", {"bold": true})
	check(bold._spans[0][0].face == bold.font and bold._spans[0][1].face.variation_embolden > 0, "Switch the setting of the whole text off")
	bold.free()
	check(label("あ").clip_contents and not label("[edge]あ[/edge]").clip_contents, "Edges are not cut")
	finished += 1

# A loaded Book writes what it was loaded from.
func stable(io: RefCounted, book: Node) -> bool:
	var files: Dictionary = io.export_files(book)
	var again: Node = io.import_files(files)
	if again == null: return false
	var second: Dictionary = io.export_files(again)
	again.free()
	files.erase("UI.tscn")
	second.erase("UI.tscn")
	return files == second

func check_book() -> void:
	var book := fixture()
	var io := Text.new()
	var files := io.export_files(book)
	check(NEW.all(func(key): return not files["Direction/Blocks.json"].contains("\"%s\"" % key) and not files["Database/Windows.json"].contains("\"%s\"" % key)) and not files["Book.json"].contains("text_"), "Unused settings are not saved " + io.error)
	var block: Block = book.get_sections()[0].get_segments()[0].get_blocks()[0]
	var entry: Entry = block.objects[0]
	entry.speaker = "[theme]ス[/theme]"
	entry.text = "[b]一[/b]\n[/W]\n[ruby=かん]漢[/ruby][img=star]"
	var changes := {"bold": true, "edge": true, "edge_color": Color.RED, "edge_size": 5, "shadow": true, "shadow_offset": Vector2(4, 6), "line_spacing": 12.0, "letter_spacing": 2, "ruby_size": 40}
	for key in changes: entry.set(key, changes[key])
	book.text_colors = {"theme": Color(0, 1, 0)}
	book.text_images = {"star": load(STAR)}
	book.text_fonts = {"other": load("res://Assets/Font/mplus-1c-regular.ttf")}
	files = io.export_files(book)
	check(io.error.is_empty() and not files["Direction/Blocks.json"].contains("\"italic\""), "Save " + io.error)
	var copy: Node = io.import_files(files)
	check(copy != null, "Load " + io.error)
	if copy != null:
		var loaded: Entry = copy.get_sections()[0].get_segments()[0].get_blocks()[0].objects[0]
		check(loaded.text == entry.text and loaded.speaker == entry.speaker and changes.keys().all(func(key): return loaded.get(key) == changes[key]) and not loaded.italic, "Settings %s" % [changes.keys().map(func(key): return loaded.get(key))])
		check(copy.text_names() == book.text_names(), "Names")
		check(stable(io, copy), "The same files again " + io.error)
		copy.free()
	# Registered for a window, and switched off by one text.
	var windows := {}
	for name in book.text_window_defaults: windows[name] = book.text_window_defaults[name].duplicate()
	windows.get_or_add(entry.display_name, JSON.parse_string(files["Database/Windows.json"])[entry.display_name]).bold = true
	book.text_window_defaults = windows
	entry.bold = false
	files = io.export_files(book)
	copy = io.import_files(files)
	check(copy != null and not copy.get_sections()[0].get_segments()[0].get_blocks()[0].objects[0].bold and stable(io, copy), "Differs from its window " + io.error)
	if copy != null: copy.free()
	root.add_child(book)
	book.set_process(false)
	await process_frame
	check(book.play(), "Play " + book.last_error)
	block = book.get_current_section().get_current_segment().get_current_block()
	var main = Inside.content(Inside.objects(block)[0])
	check(main.speaker.text == "ス" and main.speaker._look(main.speaker._spans[0][0]).color == Color(0, 1, 0), "Palette")
	book.text_colors = {"theme": Color(0, 0, 1)}
	check(main.speaker._look(main.speaker._spans[0][0]).color == Color(0, 0, 1) and book.playing, "Another palette while playing")
	book.free()
	finished += 1

func count(image: Image, color: Color) -> int:
	var found := 0
	for y in range(0, image.get_height()):
		for x in range(0, image.get_width()):
			var pixel := image.get_pixel(x, y)
			if absf(pixel.r - color.r) + absf(pixel.g - color.g) + absf(pixel.b - color.b) < 0.1: found += 1
	return found

# Needs a real renderer; headless runs only build the layout.
func check_pixels() -> void:
	if DisplayServer.get_name() != "headless":
		var viewport := SubViewport.new()
		viewport.size = Vector2i(500, 120)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var expected := {"[color=#ff0000]あ[/color]い": [Color.RED, 100], "[edge=#ff0000]あ[/edge]": [Color.RED, 100], "[shadow=#ff0000]あ[/shadow]": [Color.RED, 60],
			"[color=#ff0000][u] a [/u][/color]": [Color.RED, 20], "[color=#ff0000][dot]あ[/dot][/color]": [Color.RED, 100], "[color=#ff0000][ruby=ああ]　[/ruby][/color]": [Color.RED, 40]}
		for source in expected:
			var shown := label(source)
			shown.reparent(viewport)
			shown.position = Vector2(20, 10)
			for i in 3: await process_frame
			var found := count(viewport.get_texture().get_image(), expected[source][0])
			check(found >= expected[source][1], "%s draws %d pixels" % [source, found])
			shown.free()
		viewport.free()
	finished += 1

func run() -> void:
	check_layout()
	await check_book()
	await check_pixels()
	check(finished == 3, "Every check ran to its end")
	print("Decoration ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
