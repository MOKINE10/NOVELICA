@tool
extends "res://tests/editor_block_review.gd"
# The parts of the story in the editor: shown without a run, moved on the map,
# and saved with the Book.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const FILE := "res://Assets/Books/UiPartsDemo/UI.json"

func saved() -> Dictionary:
	var result := {}
	for item in JSON.parse_string(FileAccess.get_file_as_string(FILE)).elements: result[item.name] = item
	return result

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/UiPartsDemo.tscn")
	await settle(25)
	var book = EditorInterface.get_edited_scene_root()
	var ui: Control = book.get_ui_layer().ui_root
	check(not ui.get_node("Phone").visible and not ui.get_node("Survey").visible and ui.get_node("OpenPhone").visible, "At first the eyes show how the game begins")
	for child in ui.get_children(): child.visible = true
	await settle(3)
	check(ui.get_node("Phone").visible and ui.get_node("Survey").visible and ui.get_node("Quiz").visible, "And any of them can be opened together")
	check(ui.get_node("Quiz").find_children("*", "Button", true, false).size() == 6, "The first page: %d" % ui.get_node("Quiz").find_children("*", "Button", true, false).size())
	ui.get_node("Quiz").preview_page = 2
	await settle(3)
	check(ui.get_node("Quiz").find_children("*", "Label", true, false).any(func(l): return l.text == "一番小さい素数は？"), "Another page")
	# A question is a resource, which does not tell that it has changed.
	ui.get_node("Quiz").pages[1].questions[0].label = "変えた問題"
	await settle(3)
	check(ui.get_node("Quiz").find_children("*", "Label", true, false).any(func(l): return l.text == "変えた問題"), "Shows the change")
	var plugin: Node = null
	for node in get_tree().root.find_children("*", "EditorPlugin", true, false):
		if node.get_script() != null and node.get_script().resource_path == "res://addons/novelica_block/plugin.gd": plugin = node
	check(plugin != null, "The plugin")
	var map: Node = ui.get_node("Map")
	EditorInterface.edit_node(map)
	await settle(5)
	check(plugin._map == map, "The map is edited in the 2D view")
	var to_view: Transform2D = EditorInterface.get_editor_viewport_2d().get_global_canvas_transform()
	var area: Rect2 = map.map_rect()
	area.position += map._area.global_position
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true
	press.position = to_view * map._buttons[0].get_global_rect().get_center()
	check(plugin._forward_canvas_gui_input(press), "Takes the spot")
	var move := InputEventMouseMotion.new()
	move.position = to_view * (area.position + area.size * Vector2(0.5, 0.25))
	plugin._forward_canvas_gui_input(move)
	press = press.duplicate()
	press.pressed = false
	plugin._forward_canvas_gui_input(press)
	await settle(3)
	check(map.spots[0].position.distance_to(Vector2(0.5, 0.25)) < 0.005, "Moved: %s" % [map.spots[0].position])
	var history := EditorInterface.get_editor_undo_redo().get_history_undo_redo(EditorInterface.get_editor_undo_redo().get_object_history_id(map))
	history.undo()
	check(map.spots[0].position.is_equal_approx(Vector2(0.2, 0.35)), "Undo: %s" % [map.spots[0].position])
	history.redo()
	var inspector := EditorInterface.get_inspector()
	for item in ["OpenPhone", "Phone", "Ready", "Messages", "Survey", "Phone/Talk"]:
		EditorInterface.edit_node(ui.get_node(item))
		await settle(3)
	EditorInterface.edit_node(ui.get_node("Skip"))
	await settle(3)
	var picker: Node = find_property_editor(inspector, "segment")
	check(picker != null and picker._values.size() == 7 and picker.line.text.ends_with("Segment7"), "Segments to choose from: %s" % [picker.line.text if picker != null else "none"])
	EditorInterface.edit_node(ui.get_node("OpenPhone"))
	await settle(3)
	var events: Node = find_panel(inspector, "res://addons/novelica_block/EventsEditor.gd")
	check(events != null and events.find_children("*", "OptionButton", true, false)[0].text == "Phone", "Events in the Inspector")
	check(EditorInterface.save_scene() == OK, "Saves")
	await settle(10)
	var now := saved()
	check(now.Map.settings.spots[0].position[0] > 0.49 and now.Quiz.settings.pages[1].questions[0].label == "変えた問題", "In UI.json")
	check(not now.Phone.has("visible") and not now.Quiz.settings.has("preview_page"), "The preview is not saved")
	print("STORY PARTS REVIEW ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
