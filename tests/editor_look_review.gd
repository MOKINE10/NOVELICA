@tool
extends "res://tests/editor_block_review.gd"
# Look, the Inspector of the designs. Run only as a temporary plugin in an isolated project copy.
const Data = preload("res://addons/novelica_block/DesignData.gd")
const Links = preload("res://addons/novelica_block/DesignLinks.gd")
const Design = preload("res://addons/novelica_block/Design.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const LookPanel = "res://addons/novelica_block/LookPanel.gd"
const WORK := "res://Assets/Books/InputKitDemo"

func text(path: String) -> String: return FileAccess.get_file_as_string(path)
func panel() -> Control: return find_panel(EditorInterface.get_inspector(), LookPanel)
func undo_of(node: Node) -> UndoRedo:
	var manager := EditorInterface.get_editor_undo_redo()
	return manager.get_history_undo_redo(manager.get_object_history_id(node))

func select(node: Node) -> Control:
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)
	EditorInterface.edit_node(node)
	await settle(4)
	return panel()

func opened(frame: String, folder: String) -> Control:
	Links.open(frame, folder)
	await settle(6)
	return EditorInterface.get_edited_scene_root()

# Opens every section, which makes its rows.
func unfold(look: Control) -> void:
	while true:
		var closed := look.find_children("*", "FoldableContainer", true, false).filter(func(fold): return fold.folded)
		if closed.is_empty(): return
		for fold in closed: fold.expand()

func row(path: String) -> Control:
	unfold(panel())
	for item in panel()._rows:
		if item.get_meta("path") == path: return item
	check(false, "No row " + path)
	return null

# As the user does it, with the editor of the row.
func put(path: String, value: Variant) -> void:
	var item := row(path)
	if item == null: return
	if item is EditorProperty: item.property_changed.emit(path, value, "", false)
	else: item.changed.emit(value)
	await settle(2)

func save() -> void:
	EditorInterface.save_scene()
	await settle(3)

func _run() -> void:
	await check_all()
	await check_slider()
	await check_states()
	await check_element()
	print("LOOK REVIEW ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)

# Every design has its rows, and showing them changes nothing.
func check_all() -> void:
	var before := text(Styles.STANDARD)
	var scene := Node.new()
	add_child(scene)
	for name in Data.UiStyle.names():
		var design := Design.hidden_in(scene, name, "")
		check(Design.hidden_in(scene, name, "") == design, "Only one of each")
		check(design.is_ready_to_edit() and not design.is_edited(), "Loaded " + name)
		var look: Control = load(LookPanel).new()
		look.history = EditorInterface.get_editor_undo_redo()
		look.setup(design)
		add_child(look)
		await settle(1)
		unfold(look)
		var paths: Array = look._rows.map(func(item): return item.get_meta("path"))
		check(not paths.is_empty(), "Rows of " + name)
		for part in design._nodes:
			for state in design.look.states(part):
				check("look/%s/%s/%s" % [part, state, "fill_with"] in paths or "look/%s/%s/same" % [part, state] in paths, "%s %s %s" % [name, part, state])
		for rule in design.rule_list(): check(rule.name in paths, "%s %s" % [name, rule.name])
		check(not design.is_edited() and design.save_design().is_empty(), "Unchanged " + name)
		look.free()
	check(text(Styles.STANDARD) == before, "Style.json stays")
	scene.free()

func check_slider() -> void:
	var root: Control = await opened("SeekBar1", "")
	await select(root)
	check(panel() != null and row("look/bar/all/thickness") != null, "Look of the seek bar")
	check(root.get_property_list().filter(func(p): return p.name.begins_with("knob") or p.name == "preview/gap").all(func(p): return not p.usage & PROPERTY_USAGE_EDITOR), "Nothing twice")
	var was: Dictionary = Styles.standard().data.designs.SeekBar1.bar.look.duplicate(true)
	await put("look/bar/all/thickness", 20.0)
	await put("look/bar/all/offset", 5)
	await put("look/bar/knob/size", 40.0)
	check(root.part_node("bar").get_theme_stylebox("slider").get_margin(SIDE_TOP) == 10 and root.part_node("bar").get_theme_constant("grabber_offset") == 5, "The nodes have it")
	undo_of(root).undo()
	await settle(2)
	check(root.knobs.knob.size == was.knob.size and root.part_node("bar").get_theme_constant("grabber_offset") == 5, "Undo of the last")
	undo_of(root).redo()
	await put("look/bar/track/fill_with", 1)
	check(row("look/bar/track/image") != null and root.part_node("bar").get_theme_stylebox("slider") is StyleBoxFlat, "Waits for an image")
	await put("look/bar/track/image", load("res://Assets/UI/BarBg.png"))
	await put("look/bar/track/slice", [3.0, 4.0, 5.0, 6.0])
	await save()
	var bar: Dictionary = Styles.standard().data.designs.SeekBar1.bar.look
	check(Data.same(bar.padding, [4, 10, 4, 10]) and bar.knob_offset == 5 and bar.knob.size == 40 and bar.track.image == "UI/BarBg.png" and Data.same(bar.track.slice, [3, 4, 5, 6]), "Saved: %s" % [bar])
	# With a color again, and with the image again.
	await put("look/bar/track/fill_with", 0)
	check(root.part_node("bar").get_theme_stylebox("slider").bg_color.is_equal_approx(Color.html(was.track.color)), "The color from before")
	await put("look/bar/track/fill_with", 1)
	check(root.part_node("bar").get_theme_stylebox("slider").texture.resource_path.ends_with("BarBg.png"), "The image from before")
	# Only the part which is selected.
	await select(root.part_node("bar"))
	check(panel() != null and panel()._rows.all(func(item): return item.get_meta("path").contains("bar/")), "Look of one part")
	# Theme Overrides are the same values.
	root.part_node("bar").add_theme_constant_override("grabber_offset", -3)
	await get_tree().create_timer(0.4).timeout
	check(row("look/bar/all/offset").get_edited_object().get("look/bar/all/offset") == -3, "Theme Overrides")
	await save()

func check_states() -> void:
	var root: Control = await opened("Button2", "")
	await select(root)
	var button: Button = root.part_node("button")
	await put("look/button/hover/same", true) if not root.look.value("button", "hover", "same") else null
	check(row("look/button/hover/same") != null and root.look.value("button", "hover", "same"), "Same as Normal")
	await put("look/button/normal/color", Color("#102030"))
	check(button.get_theme_stylebox("hover").bg_color == Color("#102030") and button.get_theme_stylebox("pressed").bg_color != Color("#102030"), "Follows Normal")
	await save()
	check(not Styles.standard().data.designs.Button2.button.look.has("hover") and Styles.standard().theme.get_stylebox("hover", "LookButton2Button").bg_color == Color("#102030"), "Not written, but drawn")
	await put("look/button/hover/same", false)
	await put("look/button/hover/color", Color("#405060"))
	await put("look/button/normal/radius", [1.0, 2.0, 3.0, 4.0])
	await put("look/button/all/padding", [5.0, 6.0, 7.0, 8.0])
	await put("look/button/all/outline", 1.5)
	await put("look/button/all/align", 0)
	await put("look/button/all/size", Vector2(410, 90))
	await put("button/sound", load("res://Assets/Audio/Tap.wav"))
	await save()
	var saved: Dictionary = Styles.standard().data.designs.Button2.button
	check(saved.look.hover.color == "#405060" and saved.look.normal.color == "#102030" and Data.same(saved.look.normal.radius, [1, 2, 3, 4]) and Data.same(saved.look.padding, [5, 6, 7, 8]) and saved.look.outline == 1.5 and saved.look.text_align == "start" and Data.same(saved.size, [410, 90]) and saved.sound == "Audio/Tap.wav", "Saved: %s" % [saved])
	# The rules which place the parts.
	root = await opened("BookList1", "")
	await select(root)
	await put("cards/gap", Vector2(11, 12))
	undo_of(root).undo()
	check(root.get("cards/gap") != Vector2(11, 12), "Undo of a rule")
	undo_of(root).redo()
	await save()
	check(Data.same(Styles.standard().data.designs.BookList1.cards.gap, [11, 12]), "Rule")

func check_element() -> void:
	var file := WORK + "/Style.json"
	var before := text(file)
	var shared := text(Styles.STANDARD)
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(8)
	var book := EditorInterface.get_edited_scene_root()
	var ui := book.get_node("UI")
	var bar: HSlider = ui.get_node("Root/SeekBar")
	await select(bar)
	check(panel() != null and panel().design.hidden_one and panel().design.folder() == WORK, "Look of the seek bar itself")
	await put("look/bar/all/thickness", 30.0)
	await settle(3)
	check(bar.get_theme_stylebox("slider").get_margin(SIDE_TOP) == 15 and text(file) == before, "Shown before it is saved")
	undo_of(book).undo()
	await settle(3)
	check(bar.get_theme_stylebox("slider").get_margin(SIDE_TOP) != 15 and Styles.store().drafts.is_empty(), "Undo")
	undo_of(book).redo()
	await settle(3)
	# Given up with the scene.
	EditorInterface.close_scene()
	await settle(8)
	check(Styles.store().drafts.is_empty() and text(file) == before, "Closing without saving")
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(8)
	book = EditorInterface.get_edited_scene_root()
	bar = book.get_node("UI/Root/SeekBar")
	check(bar.get_theme_stylebox("slider").get_margin(SIDE_TOP) != 15, "As before")
	await select(bar)
	await put("look/bar/all/thickness", 30.0)
	await save()
	check(Data.same(JSON.parse_string(text(file)).designs.SeekBar1.bar.look.padding, [0, 15, 0, 15]) and text(Styles.STANDARD) == shared and Styles.store().drafts.is_empty(), "Saved with the scene, only for the Book: %s" % [JSON.stringify(JSON.parse_string(text(file)).designs.SeekBar1)])
	check(bar.get_theme_stylebox("slider").get_margin(SIDE_TOP) == 15 and not text("res://Examples/InputKitDemo.tscn").contains("Design.gd"), "The scene does not keep the design")
	# Its design scene shows what is not saved yet, and saves it with its own changes.
	await put("look/bar/all/thickness", 40.0)
	var root: Control = await opened("SeekBar1", WORK)
	check(root.part_node("bar").get_theme_stylebox("slider").get_margin(SIDE_TOP) == 20, "The design scene has it too")
	await select(root)
	await put("look/bar/all/offset", 7)
	await save()
	var own: Dictionary = JSON.parse_string(text(file)).designs.SeekBar1.bar.look
	check(Data.same(own.padding, [0, 20, 0, 20]) and own.knob_offset == 7 and Styles.store().drafts.is_empty(), "Both are saved: %s" % [own])
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(8)
	book = EditorInterface.get_edited_scene_root()
	bar = book.get_node("UI/Root/SeekBar")
	check(bar.get_theme_constant("grabber_offset") == 7, "The element follows")
	before = text(file)
	await save()
	check(text(file) == before, "Nothing older is written")
	# A button, and the line of the seek bar.
	var button := NovelicaPressButton.new()
	book.get_node("UI/Root").add_child(button)
	button.owner = book
	await select(button)
	await put("look/button/all/font_size", 51)
	await settle(3)
	check(button._button_node.get_theme_font_size("font_size") == 51 if "_button_node" in button else true, "Button")
	# Only what uses the design is made anew, and what is hidden once it is seen.
	var other := NovelicaPressButton.new()
	other.design = 2
	book.get_node("UI/Root").add_child(other)
	var unseen := NovelicaPressButton.new()
	book.get_node("UI/Root").add_child(unseen)
	unseen.hide()
	await settle(3)
	var parts := func(node): return node._body.get_children().map(func(child): return child.get_instance_id())
	var before_other: Array = parts.call(other)
	var before_unseen: Array = parts.call(unseen)
	await put("look/button/all/font_size", 52)
	await settle(3)
	check(parts.call(other) == before_other and parts.call(unseen) == before_unseen, "Others stay")
	unseen.show()
	await settle(3)
	check(parts.call(unseen) != before_unseen and unseen.find_children("*", "Button", true, false)[0].get_theme_font_size("font_size") == 52, "Made anew when it is seen")
	# The part which is replaced says the same as reading everything again.
	var looks := func():
		var theme: Theme = Styles.at(WORK).theme
		return Array(theme.get_type_list()).map(func(type): return [type, theme.get_font_size("font_size", type), Array(theme.get_stylebox_list(type)).map(func(item): return Data.new().box(theme.get_stylebox(item, type), ""))])
	var quick: String = str(looks.call())
	Styles.renew()
	check(str(looks.call()) == quick, "Same as read again")
	other.free()
	unseen.free()
	undo_of(book).undo()
	undo_of(book).undo()
	var Line = load("res://addons/novelica_block/SeekLine.gd")
	for pair in [[15.0, 21.0, 4.5], [30.0, 21.0, 15.0], [15.0, 12.0, 7.5]]:
		check(is_equal_approx(Line.line_of(pair[0], pair[1]), pair[2]) and is_equal_approx(Line.height_for(pair[2], pair[1]), pair[0]), "Line %s" % [pair])
	await select(book.get_node("UI"))
	check(find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/SeekLine.gd") != null, "Line Above Window")
