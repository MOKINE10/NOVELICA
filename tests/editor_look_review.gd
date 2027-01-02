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
	await check_log()
	await check_element()
	await check_vertical()
	print("LOOK REVIEW ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)

# The scroll bar of the Log, and the room between letters and lines.
func check_log() -> void:
	var root: Control = await opened("Log1", WORK)
	await select(root)
	check(row("look/scroll_bar/all/width") != null and panel().design.look.value("scroll_bar", "all", "width") == 8.0, "The usual width")
	await put("look/scroll_bar/all/width", 30.0)
	await put("look/scroll_bar/track/color", Color("#ffffff96"))
	await put("look/scroll_bar/handle_hover/same", true)
	await put("look/scroll_bar/handle/color", Color("#ff0000"))
	await put("look/text/all/letter_spacing", 3)
	await put("look/text/all/line_spacing", 9)
	await put("body/vertical", 2)
	await save()
	var saved: Dictionary = JSON.parse_string(text(WORK + "/Style.json")).designs.Log1
	check(Data.same(saved.scroll_bar.min_size, [30, 0]) and saved.scroll_bar.look.track.color == "#ffffff96" and saved.scroll_bar.look.handle.color == "#ff0000" and saved.scroll_bar.look.handle_hover.color == "#ff0000" and not saved.scroll_bar.look.has("handle_pressed"), "Scroll bar in Style.json %s" % [saved.scroll_bar])
	check(saved.text.look.keys() == ["letter_spacing", "line_spacing"] and saved.text.look.letter_spacing == 3 and saved.text.look.line_spacing == 9 and saved.body.align == ["stretch", "end"] and not saved.has("speaker"), "Text in Style.json %s" % [saved])
	check(root.look.value("text", "all", "font").resource_path.ends_with(".otf") and root.look.value("text", "all", "letter_spacing") == 3, "The font stays the file")
	await put("look/text/all/letter_spacing", 0)
	check(not root.part_node("text").get_theme_font("font") is FontVariation, "No room of its own")
	undo_of(root).undo()
	await settle(2)
	check(root.look.value("text", "all", "letter_spacing") == 3, "Undo")

# Where a text stands, in the style and for one element alone.
func check_vertical() -> void:
	var root: Control = await opened("Page1", WORK)
	await select(root)
	check(root.look.value("text", "all", "vertical_align") == 0 and row("look/text/all/vertical_align") != null, "As usual")
	await put("look/text/all/vertical_align", 3)
	check(root.part_node("text").vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM and root.is_edited(), "Seen at once")
	undo_of(root).undo()
	await settle(2)
	check(root.look.value("text", "all", "vertical_align") == 0 and not root.is_edited(), "Undo")
	undo_of(root).redo()
	await settle(2)
	await save()
	check(JSON.parse_string(text(WORK + "/Style.json")).designs.Page1.text.look == {"vertical_align": "end"}, "Only what is chosen: %s" % [JSON.parse_string(text(WORK + "/Style.json")).designs.Page1])
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(8)
	var ui := EditorInterface.get_edited_scene_root().get_node("UI")
	var picker: Control = add(ui.get_node("Root"), NovelicaScenePicker.new())
	await settle(3)
	await select(picker)
	await put("look/text/all/vertical_align", 2)
	check(picker.changes == {"text": {"look": {"vertical_align": "center"}}} and picker._view.text.vertical_alignment == VERTICAL_ALIGNMENT_CENTER, "For one element: %s" % [picker.changes])
	await put("look/text/all/vertical_align", 0)
	check(picker._view.text.vertical_alignment == VERTICAL_ALIGNMENT_TOP, "As usual for one element: %s" % [picker.changes])

# Every design has its rows, and showing them changes nothing.
func check_all() -> void:
	var before := text(Styles.STANDARD)
	var scene := Node.new()
	add_child(scene)
	for name in Data.UiStyle.names():
		var design := Design.create(name)
		scene.add_child(design)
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

func element_look() -> Control: return find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/ElementLook.gd")

# The edited scene, opened again as it was saved.
func again() -> Node:
	EditorInterface.close_scene()
	await settle(8)
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(8)
	return EditorInterface.get_edited_scene_root()

func add(ui_root: Node, node: Control) -> Control:
	node.name = "Added%d" % ui_root.get_child_count()
	ui_root.add_child(node)
	node.owner = ui_root.owner if ui_root.owner != null else EditorInterface.get_edited_scene_root()
	return node

func check_element() -> void:
	var style := WORK + "/Style.json"
	var before := text(style)
	var shared := text(Styles.STANDARD)
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(8)
	var book := EditorInterface.get_edited_scene_root()
	var ui := book.get_node("UI")
	# The seek bar keeps its changes at the UI.
	await select(ui.get_node("Root/SeekBar"))
	var bar: HSlider = ui.get_node("Root/SeekBar")
	check(panel() != null and panel().design.element.holder == ui and panel().design.folder() == WORK, "Look of the seek bar itself")
	await put("look/bar/all/thickness", 30.0)
	check(bar.get_theme_stylebox("slider").get_margin(SIDE_TOP) == 15 and Data.same(ui.seek_bar_changes.bar.look.padding, [0, 15, 0, 15]) and ui.seek_bar_changes.bar.look.size() == 1, "Only what is changed: %s" % [ui.seek_bar_changes])
	undo_of(book).undo()
	await settle(3)
	check(bar.get_theme_stylebox("slider").get_margin(SIDE_TOP) != 15 and ui.seek_bar_changes.is_empty(), "Undo")
	undo_of(book).redo()
	await settle(3)
	# Two buttons with the same style.
	var ui_root := ui.get_node("Root")
	var one: Control = add(ui_root, NovelicaButton.new())
	var other: Control = add(ui_root, NovelicaButton.new())
	await select(one)
	var plain: int = Inside.button(other).get_theme_font_size("font_size")
	check(element_look()._apply.disabled and element_look()._revert.disabled, "Nothing to apply yet")
	await put("look/button/all/font_size", 51)
	await put("look/button/normal/color", Color("#123456"))
	check(Inside.button(one).get_theme_font_size("font_size") == 51 and Inside.button(other).get_theme_font_size("font_size") == plain, "Only this one")
	check(one.changes.button.look.font_size == 51 and one.changes.button.look.normal == {"color": "#123456"} and one.changes.size() == 1, "Changes: %s" % [one.changes])
	# A larger text needs more room, but the size is not what was changed.
	await put("look/button/all/font_size", 180)
	check(not one.changes.button.has("size"), "No size of its own: %s" % [one.changes])
	await put("look/button/all/size", Vector2(700, 260))
	check(Data.same(one.changes.button.size, [700, 260]) and Inside.button(one).size.x == 700, "Until it is changed")
	undo_of(book).undo()
	undo_of(book).undo()
	await settle(3)
	var kept: Dictionary = one.changes
	var marks := func(path): return row(path).get_meta("marks")[1].visible
	check(marks.call("look/button/all/font_size") and marks.call("look/button/normal/color") and not marks.call("look/button/all/outline"), "Marks")
	# States which say only a part do not move with Normal unless they are the same.
	for state in ["hover", "pressed", "focus", "disabled"]:
		check(Data.same(Data.new().box(Inside.button(one).get_theme_stylebox(state), "").color, Data.new().box(panel().design.part_node("button").get_theme_stylebox(state), "").color), "What Look shows is drawn: " + state)
	# A single value, and all of them.
	panel().revert("look/button/normal/color", "Color")
	await settle(3)
	check(one.changes.button.look.has("font_size") and Inside.button(one).get_theme_stylebox("normal").bg_color == Inside.button(other).get_theme_stylebox("normal").bg_color and not marks.call("look/button/normal/color"), "One value as in the style: %s" % [one.changes])
	undo_of(book).undo()
	await settle(3)
	# The marks are renewed every quarter of a second.
	for wait in 60:
		if marks.call("look/button/normal/color"): break
		await EditorInterface.get_base_control().get_tree().create_timer(0.05).timeout
	check(one.changes == kept and marks.call("look/button/normal/color") and panel().design.look.value("button", "normal", "color") == Color("#123456"), "Undo of that")
	element_look()._revert.pressed.emit()
	await settle(3)
	check(one.changes.is_empty() and Inside.button(one).get_theme_font_size("font_size") == plain, "Revert All")
	undo_of(book).undo()
	await settle(3)
	# Drawn for an image and back.
	await put("look/button/normal/fill_with", 1)
	await put("look/button/normal/image", load("res://Assets/UI/BarBg.png"))
	check(Inside.button(one).get_theme_stylebox("normal") is StyleBoxTexture and one.changes.button.look.normal.image == "UI/BarBg.png", "Image: %s" % [one.changes])
	panel().revert("look/button/normal/image", "Image")
	await settle(3)
	check(Inside.button(one).get_theme_stylebox("normal") is StyleBoxFlat and panel().design.look.value("button", "normal", "fill_with") == 0, "And no image: %s" % [one.changes])
	# Without a style it stays as large as it was.
	var place: Rect2 = other.get_rect()
	await select(other)
	var choose: OptionButton = element_look()._choose
	check(choose.item_count == 5 and choose.get_item_text(0) == "None", "Styles to choose")
	choose.item_selected.emit(0)
	await settle(4)
	check(other.design == 0 and other._unseen() and other.get_rect().is_equal_approx(place) and place.size.x > 100, "None: %s %s" % [other.get_rect(), place])
	check(element_look()._apply.disabled and panel() != null and panel().design.design == "Button0", "Look of None")
	await put("look/button/normal/color", Color("#00ff0080"))
	check(not other._unseen() and other.changes == {"button": {"look": {"normal": {"color": "#00ff0080"}}}}, "A color without a style: %s" % [other.changes])
	undo_of(book).undo()
	undo_of(book).undo()
	await settle(4)
	check(other.design == 1 and other.get_rect().is_equal_approx(place) and element_look()._shown == "Button1", "With its style again")
	check(text(style) == before and text(Styles.STANDARD) == shared, "No style is written")
	# The scene keeps all of it.
	await save()
	var names := [str(one.name), str(other.name)]
	kept = one.changes
	check(not text("res://Examples/InputKitDemo.tscn").contains("Design.gd"), "The scene does not keep the design")
	book = await again()
	ui_root = book.get_node("UI/Root")
	one = ui_root.get_node(names[0])
	other = ui_root.get_node(names[1])
	check(one.changes == kept and Inside.button(one).get_theme_font_size("font_size") == 51 and ui_root.get_node("SeekBar").get_theme_stylebox("slider").get_margin(SIDE_TOP) == 15, "Opened again")
	# Into the style, for all which have it.
	await select(one)
	element_look()._apply.pressed.emit()
	await settle(4)
	check(one.changes.is_empty() and Inside.button(one).get_theme_font_size("font_size") == 51 and Inside.button(other).get_theme_font_size("font_size") == 51, "Applied to the style")
	check(JSON.parse_string(text(style)).designs.Button1.button.look.font_size == 51 and text(Styles.STANDARD) == shared, "Only of the Book")
	undo_of(book).undo()
	await settle(4)
	check(one.changes == kept and Inside.button(other).get_theme_font_size("font_size") == plain and JSON.stringify(JSON.parse_string(text(style)), "", true) == JSON.stringify(JSON.parse_string(before), "", true), "Undo writes the style back")
	# The style changes below the changes.
	var root: Control = await opened("Button1", WORK)
	await select(root)
	await put("look/button/all/font_size", 33)
	await put("look/button/all/outline", 2.0)
	await save()
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(8)
	book = EditorInterface.get_edited_scene_root()
	ui_root = book.get_node("UI/Root")
	one = ui_root.get_node(names[0])
	other = ui_root.get_node(names[1])
	check(Inside.button(one).get_theme_font_size("font_size") == 51 and Inside.button(other).get_theme_font_size("font_size") == 33 and Inside.button(one).get_theme_constant("outline_size") == 8, "The rest follows the style")
	# Text, Image and Box.
	var label: Label = add(ui_root, Label.new())
	await select(label)
	var basic := find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/BasicLook.gd")
	check(basic != null and basic._rows.size() == 7, "Look of a text")
	if basic != null:
		var size_row: Control = basic._rows[1]
		size_row.property_changed.emit(size_row.get_meta("path"), 77, "", false)
		await settle(2)
		check(label.get_theme_font_size("font_size") == 77 and size_row.get_meta("back").visible, "Its size")
		size_row.get_meta("back").pressed.emit()
		await settle(2)
		check(not label.has_theme_font_size_override("font_size") and not size_row.get_meta("back").visible, "And from the Theme again")
	for node in [TextureRect.new(), ColorRect.new()]:
		add(ui_root, node)
		await select(node)
		check(find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/BasicLook.gd") != null, "Look of " + node.get_class())
	var Line = load("res://addons/novelica_block/SeekLine.gd")
	for pair in [[15.0, 21.0, 4.5], [30.0, 21.0, 15.0], [15.0, 12.0, 7.5]]:
		check(is_equal_approx(Line.line_of(pair[0], pair[1]), pair[2]) and is_equal_approx(Line.height_for(pair[2], pair[1]), pair[0]), "Line %s" % [pair])
	await select(ui_root.get_node("SeekBar"))
	check(find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/SeekLine.gd") != null, "Line Above Window")
