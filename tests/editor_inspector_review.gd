@tool
extends "res://tests/editor_block_review.gd"
# How the Inspector of an element is ordered, and the list of all elements. Run
# only as a temporary plugin in an isolated project copy.
const TOOLS := "res://addons/novelica_block/"
const NewUi = preload("res://addons/novelica_block/NewUi.gd")
const OpacityEditor = preload("res://addons/novelica_block/OpacityEditor.gd")
const ElementLook = preload("res://addons/novelica_block/ElementLook.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Names = preload("res://addons/novelica_block/ElementNames.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
var manager := EditorInterface.get_editor_undo_redo()

func inspector() -> Node: return EditorInterface.get_inspector()
func tool(name_of: String) -> Node: return find_panel(inspector(), TOOLS + name_of + ".gd")
func undo(node: Node) -> UndoRedo: return manager.get_history_undo_redo(manager.get_object_history_id(node))
func select(node: Node) -> void:
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)
	EditorInterface.edit_node(node)
	await settle(20)

# The label of every row of Godot itself, wherever it stands.
func rows() -> Array: return inspector().find_children("*", "EditorProperty", true, false).filter(func(row): return row.is_visible_in_tree())
func labels() -> Array: return rows().map(func(row): return row.label)
func panels(name_of: String) -> Array: return inspector().find_children("*", "VBoxContainer", true, false).filter(func(node): return node.get_script() != null and node.get_script().resource_path == TOOLS + name_of + ".gd")
func row_in(name_of: String, property: String) -> EditorProperty:
	for panel in panels(name_of):
		if panel.row_of(property) != null: return panel.row_of(property)
	return null
func top(node: Control) -> float: return node.global_position.y

func _run() -> void:
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(10)
	var book: Control = EditorInterface.get_edited_scene_root()
	var ui: Node = book.get_ui_layer()
	var root: Node = ui.get_node("Root")
	await check_list(ui, root)
	await check_seek_bar(ui, root)
	await check_order(root)
	await check_sound(root)
	await check_kinds(root)
	await check_screens()
	print("INSPECTOR REVIEW ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)

func check_list(ui: Node, root: Node) -> void:
	await select(ui)
	var list := tool("ElementList")
	check(list != null, "The list of the UI")
	if list == null: return
	check(tool("ElementTitle") != null and tool("ElementTitle").label.text == "NOVELICA UI", "The UI says what it is")
	var items: Array = list._items(list.tree.get_root())
	check(items.size() == list.placed(root).size() and items.any(func(item): return item.get_text(0) == "SeekBar"), "All of them: %d" % items.size())
	check(items.any(func(item): return item.get_text(1) == "PressButton"), "Kinds as the author knows them")
	check(labels().filter(func(label): return label.contains("Seek") or label == "Follow Text Window").is_empty(), "Nothing of the seek bar at the UI: %s" % [labels()])
	var item: TreeItem = items.filter(func(one): return one.get_text(0) == "SeekBar")[0]
	var bar: Control = root.get_node("SeekBar")
	var was: bool = list.Shown.authored(bar)
	check(item.is_checked(2) == was, "Is Shown as it is")
	list.ShownEditor.put(bar, not was, manager)
	list.refresh()
	check(list._items(list.tree.get_root()).filter(func(one): return one.get_text(0) == "SeekBar")[0].is_checked(2) != was, "And as it has become")
	undo(bar).undo()
	list.refresh()
	check(list.Shown.authored(bar) == was, "Undone")
	OpacityEditor.put(bar, 40.0, manager)
	check(is_equal_approx(bar.modulate.a, 0.4) and bar.get_meta("novelica_opacity") == 40.0, "Opacity of the element")
	undo(bar).undo()
	check(bar.modulate.a == 1.0 and not bar.has_meta("novelica_opacity"), "Opacity undone")
	list.open(list._items(list.tree.get_root()).filter(func(one): return one.get_text(0) == "SeekBar")[0])
	await settle(20)
	check(inspector().get_edited_object() == bar, "Leads to the element")
	check(tool("OpacityEditor") != null and tool("OpacityEditor").spin.value == 100.0, "Opacity of every element")

func check_seek_bar(ui: Node, root: Node) -> void:
	await select(root.get_node("SeekBar"))
	for property in ["follow_text_window", "text_window_label", "seek_bar_height", "seek_preview", "seek_number_place", "seek_picture_place", "seek_preview_width", "seek_knob_zoom", "seek_grab_height"]:
		check(row_in("PropertyRows", property) != null, "At the seek bar: " + property)
	var zoom := row_in("PropertyRows", "seek_knob_zoom")
	if zoom == null: return
	check(zoom.label == "Zoom While Held", "One name for the same thing")
	zoom.property_changed.emit("seek_knob_zoom", 1.5, "", false)
	check(ui.seek_knob_zoom == 1.5, "Kept by the UI")
	undo(ui).undo()
	check(ui.seek_knob_zoom == 1.0, "Undone")

func check_order(root: Node) -> void:
	for kind in ["ClickMark", "SpeedSlider", "Button", "Panel", "Choice", "Toast"]:
		var node := NewUi.create(root, kind, "Order" + kind, manager)
		await select(node)
		await settle(10)
		var places := [tool("ShownEditor"), tool("EventsEditor"), tool("PlaceEditor"), tool("ElementLook")]
		if kind == "ClickMark": places = [tool("ShownEditor"), tool("PlaceEditor"), panels("PropertyRows")[0]]
		check(not places.has(null), "%s has all of them: %s" % [kind, places])
		if places.has(null): continue
		var title := tool("ElementTitle")
		check(title != null and title.label.text == "NOVELICA UI - " + kind and top(title) < top(places[0]) and not title.tooltip_text.is_empty(), "%s says what it is" % kind)
		for i in range(1, places.size()): check(top(places[i - 1]) < top(places[i]), "%s: order of %d" % [kind, i])
		var headings := inspector().find_children("*", "EditorInspectorCategory", true, false).filter(func(heading): return heading.is_visible_in_tree())
		check(not headings.is_empty() and top(headings[0]) > top(places[-1]), "%s: those of Godot below: %s" % [kind, headings.map(top)])
		check(not labels().has("Press Sound") or tool("PressSound") != null, "One Press Sound: " + kind)
		check(rows().filter(func(row): return row.get_edited_property() == "sizing").size() == (1 if kind not in ["ClickMark", "Panel", "Toast"] else 0), "One Sizing: " + kind)
		var wanted: String = {"Toast": "Fade Duration", "Panel": "Motion Duration", "SpeedSlider": "Knob Icon"}.get(kind, "")
		check(wanted.is_empty() or labels().count(wanted) == 1, "%s once at %s: %s" % [wanted, kind, labels()])
		undo(node).undo()
		await settle(3)

func check_sound(root: Node) -> void:
	var node := NewUi.create(root, "Button", "Loud", manager)
	await select(node)
	var line := tool("PressSound")
	check(line != null and line.row != null and not line._back.visible, "The sound of the style")
	if line == null: return
	var sound: AudioStream = load("res://Assets/Audio/Chime.wav") if ResourceLoader.exists("res://Assets/Audio/Chime.wav") else AudioStreamWAV.new()
	line.row.property_changed.emit("press_sound", sound, "", false)
	check(node.press_sound == sound and line._back.visible, "Its own")
	line._back.pressed.emit()
	check(node.press_sound == null and not line._back.visible, "As in the style again")
	var sizing: EditorProperty = row_in("PropertyRows", "sizing")
	check(sizing != null and sizing.choose.get_item_text(sizing.choose.selected) == "Style", "Sizing by the style")
	if sizing != null:
		sizing.choose.item_selected.emit(1)
		await settle(3)
		check(node.sizing == "Fit Node", "Fit Node")

# Every kind can be added, saved and read again.
func check_kinds(root: Node) -> void:
	for name_of in Names.ABOUT:
		for locale in ["en", "ja_JP"]:
			Names.language = locale
			check(not Names.about(name_of).is_empty() and (Names.about(name_of) == Names.ABOUT[name_of][1]) == (locale == "ja_JP"), "%s in %s" % [name_of, locale])
	Names.language = ""
	var made := []
	for group in NewUi.GROUPS:
		for kind in NewUi.GROUPS[group]: check(Names.ABOUT.has(kind), "Says what it is for: " + kind)
		for kind in NewUi.kinds_in(group, root): made.append(NewUi.create(root, kind, "Made" + kind, manager))
	check(not made.has(null) and made.size() == 46, "All kinds for a story: %d" % made.size())
	var exporter := Elements.new()
	var written: Array = exporter.export_elements(root.get_parent())
	check(exporter.error.is_empty(), exporter.error)
	for node in made:
		var kind := str(node.name).trim_prefix("Made")
		check(written.any(func(item): return item.name == str(node.name) and item.type == NewUi.TYPES.get(kind, kind)), "Written: " + kind)
	var data := UiFile.new()
	data.read(UiFile.write(written))
	check(data.error.is_empty(), "Read: " + data.error)

func check_screens() -> void:
	EditorInterface.open_scene_from_path("res://Examples/GameDemo.tscn")
	await settle(30)
	var player := EditorInterface.get_edited_scene_root()
	var screen: Node = player._screens()[1]
	await select(screen)
	var list := tool("ElementList")
	check(list != null and list._items(list.tree.get_root()).size() == list.placed(screen).size(), "The list of a screen")
	var kinds := []
	for group in NewUi.GROUPS: kinds.append_array(NewUi.kinds_in(group, screen))
	check("Gallery" in kinds and "Encyclopedia" in kinds and not "StoryPanel" in kinds and not "SegmentButton" in kinds, "Kinds for a screen: %s" % [kinds])
	for kind in kinds: check(NewUi.create(screen, kind, "Made" + kind, manager) != null, "On a screen: " + kind)
	await settle(5)
	list.refresh()
	check(list.placed(screen).size() == list._drawn.size(), "New ones are listed")
	EditorInterface.inspect_object(NovelicaSlide.new())
	await settle(10)
	check(labels().has("Style") and not labels().has("Design"), "Style of a slide: %s" % [labels()])
	await select(player)
	for section in inspector().find_children("*", "EditorInspectorSection", true, false): section.unfold()
	await settle(10)
	check(labels().has("Dialog Style") and not labels().has("Dialog Design"), "Style of the windows which ask: %s" % [labels()])
