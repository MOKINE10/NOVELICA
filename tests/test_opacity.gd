extends SceneTree
# The Opacity of an object and of an element of a UI is multiplied with every
# fade, and neither the story nor a bookmark knows of it.
const Inside = preload("res://tests/helpers/Inside.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Parser = preload("res://Core/Text/ScenarioParser.gd")
const Opacity = preload("res://Runtime/Godot/UI/Opacity.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	check_text()
	check_objects()
	await check_ui()
	check_file()
	if DisplayServer.get_name() != "headless": await check_drawn()
	print("Opacity ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func picture(opacity: float, color := Color.WHITE) -> Entry:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(color)
	var entry := Entry.new()
	entry.kind = "image"
	entry.display_name = "P"
	entry.image = ImageTexture.create_from_image(image)
	entry.obj_opacity = opacity
	return entry

# --- The files

func check_text() -> void:
	var io := Text.new()
	var sample = load("res://Examples/BookDemo.tscn").instantiate()
	var files := io.export_files(sample)
	check(not files["Bell.txt"].contains("[OP]") and not files["Direction/Blocks.json"].contains("obj_opacity") and not files["Database/Windows.json"].contains("obj_opacity"), "Nothing is written at 100 %")
	var block = sample.get_node("Bell/Segment1/Block1")
	var entry := Entry.new()
	entry.kind = "sub_text"
	entry.display_name = "Faint"
	entry.layer = 40
	entry.obj_opacity = 35.3
	block.objects.append(entry)
	var texts: Array = block.objects.filter(func(item): return item.kind == "main_text")
	if not texts.is_empty(): texts[0].obj_opacity = 50.0
	files = io.export_files(sample)
	check(io.error.is_empty() and files["Bell.txt"].contains("[OP]35.3"), "Written in TXT " + io.error)
	var copy = io.import_files(files)
	check(copy != null, "Read again " + io.error)
	if copy != null:
		var objects: Array = copy.get_sections()[1].get_segments()[0].get_blocks()[0].objects
		check(is_equal_approx(objects.filter(func(item): return item.display_name == "Faint")[0].obj_opacity, 35.3), "The same opacity")
		if not texts.is_empty(): check(objects.filter(func(item): return item.kind == "main_text")[0].obj_opacity == 50.0, "And of a window")
		check(io.export_files(copy)["Bell.txt"] == files["Bell.txt"], "Written the same again")
		# TXT alone says it: without the tag it is 100 % again.
		files["Bell.txt"] = files["Bell.txt"].replace(" [OP]35.3", "")
		var without = io.import_files(files)
		check(without != null and without.get_sections()[1].get_segments()[0].get_blocks()[0].objects.filter(func(item): return item.display_name == "Faint")[0].obj_opacity == 100.0, "Full without the tag " + io.error)
		if without != null: without.free()
		copy.free()
	sample.free()
	for wrong in ["-1", "101", "half"]:
		var parser := Parser.new()
		parser.parse("[Segment s]\n[Block b]\n[O A] [Type]Img [OP]%s\n" % wrong, "a.txt")
		check(not parser.error.is_empty(), "Reject " + wrong)

# --- In a Block

func strength(obj: Control) -> float:
	var output: Control = obj.get_node("Output")
	return output.modulate.a * output.self_modulate.a

func add_block(segment: Node, entry: Entry) -> Block:
	var block := Block.new()
	block.wait = 2.0
	block.objects.assign([entry])
	segment.add_child(block)
	return block

func check_objects() -> void:
	var segment := Segment.new()
	segment.size = Vector2(400, 400)
	root.add_child(segment)
	var entry := picture(40.0)
	entry.fade_enabled = true
	entry.fade_in = true
	entry.fade_duration = 1.0
	var block := add_block(segment, entry)
	segment.play()
	check(strength(block.get_object(0)) == 0.0, "A Fade begins at nothing")
	segment.advance(0.5)
	check(is_equal_approx(strength(block.get_object(0)), 0.2), "Multiplied with the Fade: %s" % strength(block.get_object(0)))
	segment.advance(1.0)
	check(is_equal_approx(strength(block.get_object(0)), 0.4), "Ends at its opacity")
	segment.stop()
	segment.free()
	# The change of a character, and a window which fades.
	segment = Segment.new()
	segment.size = Vector2(400, 400)
	root.add_child(segment)
	var faint := character(50.0)
	add_block(segment, faint)
	var second := add_block(segment, character(100.0))
	segment.play()
	segment.advance(2.0)
	segment.advance(0.05)
	var old: Control = second.get_node_or_null("Objects/Previous_0")
	check(old != null, "A change of the opacity alone is smooth")
	if old != null:
		check(is_equal_approx(strength(old), old.get_node("Output").modulate.a * 0.5) and is_equal_approx(strength(second.get_object(0)), second.get_object(0).get_node("Output").modulate.a), "Each with its own")
	segment.free()
	var window := Entry.new()
	window.kind = "main_text"
	window.display_name = "Main"
	window.text = "text"
	window.obj_opacity = 50.0
	window.window_fade_enabled = true
	window.window_fade_duration = 1.0
	segment = Segment.new()
	segment.size = Vector2(1920, 1080)
	root.add_child(segment)
	block = add_block(segment, window)
	segment.play()
	segment.advance(0.5)
	check(is_equal_approx(strength(block.get_object(0)), 0.25), "Multiplied with the Window Fade: %s" % strength(block.get_object(0)))
	segment.free()

func character(opacity: float) -> Entry:
	var entry := Entry.new()
	entry.kind = "character"
	entry.display_name = "Su"
	entry.character_id = "su"
	entry.base_name = "su"
	entry.obj_opacity = opacity
	return entry

# --- In a UI

func check_ui() -> void:
	var book := Book.new()
	book.size = Vector2(1920, 1080)
	var section := Section.new()
	section.name = "One"
	book.add_child(section)
	book.first_section_id = section.section_id
	for i in 2:
		var segment := Segment.new()
		segment.name = "S%d" % i
		segment.segment_id = "s%d" % i
		section.add_child(segment)
		add_block(segment, picture(100.0))
	root.add_child(book)
	await process_frame
	var ui: Node = book.get_node("UI")
	var box := ColorRect.new()
	box.name = "Box"
	ui.ui_root.add_child(box)
	var panel := NovelicaPanel.new()
	panel.name = "Panel"
	panel.motion = "Fade"
	panel.duration = 0.1
	ui.ui_root.add_child(panel)
	Opacity.put(box, 40.0)
	Opacity.put(panel, 50.0)
	Opacity.put(ui.seek_bar, 30.0)
	await process_frame
	book.play()
	check(ui.capture_state().Box.modulate[3] == 1.0 and is_equal_approx(box.modulate.a, 0.4), "The story does not know of it: %s" % [ui.capture_state().Box])
	var token: int = ui.begin_data({"target_id": "Box", "action": 2, "fade_duration": 1.0})
	check(box.modulate.a == 0.0, "A fade begins at nothing")
	ui.step_data({"target_id": "Box", "action": 2, "fade_duration": 1.0}, token, 0.5)
	check(is_equal_approx(box.modulate.a, 0.2) and is_equal_approx(ui.capture_state().Box.modulate[3], 0.5), "Half of it: %s" % box.modulate.a)
	var middle: Dictionary = ui.capture_state()
	ui.step_data({"target_id": "Box", "action": 2, "fade_duration": 1.0}, token, 1.0)
	check(is_equal_approx(box.modulate.a, 0.4), "Ends at its opacity")
	# A bookmark holds the value of the story, whatever the author sets later.
	Opacity.put(box, 80.0)
	check(is_equal_approx(box.modulate.a, 0.8), "Set while it is shown")
	ui.restore_state(middle)
	check(is_equal_approx(box.modulate.a, 0.4), "Half of the new one: %s" % box.modulate.a)
	ui.reset_state()
	check(is_equal_approx(box.modulate.a, 0.8), "Back at the beginning: %s" % box.modulate.a)
	for i in 50: ui.restore_state(ui.capture_state())
	check(is_equal_approx(box.modulate.a, 0.8) and is_equal_approx(ui.seek_bar.modulate.a, 0.3), "Does not drift: %s" % box.modulate.a)
	ui.set_shown("Box", false)
	ui.set_shown("Box", true)
	check(is_equal_approx(box.modulate.a, 0.8), "Shown by a script")
	panel.appear(true)
	check(panel.modulate.a == 0.0, "A window fades in")
	await create_timer(0.3).timeout
	check(is_equal_approx(panel.modulate.a, 0.5) and ui.capture_state().Panel.modulate[3] == 1.0, "Up to its opacity: %s" % panel.modulate.a)
	panel.appear(false)
	await create_timer(0.3).timeout
	check(not panel.visible and is_equal_approx(panel.modulate.a, 0.5), "And is ready for the next time")
	Opacity.put(box, 0.0)
	check(box.modulate.a == 0.0 and ui.capture_state().Box.modulate[3] == 1.0, "Nothing to be seen")
	Opacity.put(box, 100.0)
	check(box.modulate.a == 1.0 and not box.has_meta(Opacity.KEY), "Without a trace at 100 %")
	book.free()

func check_file() -> void:
	var file := UiFile.new()
	for bad in ['"half"', "-1", "101", "null"]:
		file.read('{"ui_version": 2, "elements": [{"name": "A", "type": "Box", "opacity": %s}]}' % bad)
		check(file.error.contains("opacity"), "Reject %s: %s" % [bad, file.error])
	var elements := Elements.new()
	var place := Control.new()
	var wanted := [{"name": "A", "type": "Box", "opacity": 35.3, "children": []}, {"name": "B", "type": "Panel", "opacity": 50}, {"name": "C", "type": "Custom", "opacity": 20}, {"name": "D", "type": "Text"}]
	check(elements.build(place, wanted), "Build: " + elements.error)
	check(is_equal_approx(place.get_node("A").modulate.a, 0.353) and is_equal_approx(place.get_node("B").modulate.a, 0.5) and is_equal_approx(place.get_node("C").modulate.a, 0.2), "Drawn so")
	var written := elements.export_screen(place)
	check(written.map(func(item): return item.get("opacity")) == [35.3, 50.0, 20.0, null], "Written: %s" % [written.map(func(item): return item.get("opacity"))])
	check(not Array(elements.only_godot).any(func(item): return item.contains("modulate") or item.contains("opacity")), "Another runtime can read it: %s" % [elements.only_godot])
	place.get_node("A").modulate = Color(1.0, 0.0, 0.0, 0.353)
	elements.export_screen(place)
	check(Array(elements.only_godot).any(func(item): return item.contains("modulate")), "Another color is still told")
	check(elements.build(place, [{"name": "A", "type": "Box"}]) and place.get_node("A").modulate.a == 1.0, "Full without the entry")
	place.free()

# --- As it is drawn

func drawn_at(where: Vector2i) -> Color:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_pixelv(where)

func check_drawn() -> void:
	root.content_scale_size = Vector2i.ZERO
	RenderingServer.set_default_clear_color(Color.BLACK)
	var segment := Segment.new()
	segment.size = Vector2(400, 400)
	root.add_child(segment)
	var block := add_block(segment, picture(35.3))
	segment.play()
	segment.advance(0.1)
	var color: Color = await drawn_at(Vector2i(200, 200))
	check(absf(color.r - 0.353) < 0.01 and absf(color.b - 0.353) < 0.01, "A picture over black: %s" % color)
	check(block.playing, "Plays")
	segment.free()
	var group := Control.new()
	var box := ColorRect.new()
	box.size = Vector2(400, 400)
	group.add_child(box)
	root.add_child(group)
	Opacity.put(group, 50.0)
	color = await drawn_at(Vector2i(200, 200))
	check(absf(color.r - 0.5) < 0.01, "All that is in an element: %s" % color)
	group.free()
