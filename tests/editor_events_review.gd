@tool
extends "res://tests/editor_block_review.gd"
# Events in the Inspector, and what happens to them when nodes are renamed,
# moved and duplicated.
const Events = preload("res://addons/novelica_block/EventsEditor.gd")
const Core = preload("res://Core/UI/UiLinks.gd")

func editor_of(node: Node) -> Node:
	EditorInterface.edit_node(node)
	await settle(3)
	return find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/EventsEditor.gd")

func rename(node: Node, next: String) -> void:
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)
	await settle(2)
	var dock := EditorInterface.get_base_control().get_tree().root.find_children("*", "SceneTreeDock", true, false)[0]
	var tree: Tree = dock.find_children("*", "SceneTreeEditor", true, false)[0].find_children("*", "Tree", true, false)[0]
	tree.grab_focus()
	tree.edit_selected(true)
	await settle(2)
	for line in tree.find_children("*", "LineEdit", true, false) + tree.get_children(true).filter(func(child): return child is Popup).map(func(popup): return popup.find_children("*", "LineEdit", true, false)).reduce(func(all, some): return all + some, []):
		if line.text != str(node.name): continue
		line.text = next
		line.text_submitted.emit(next)
		break
	await settle(3)

func _run() -> void:
	EditorInterface.open_scene_from_path("res://Examples/UiPartsDemo.tscn")
	await settle(25)
	var book = EditorInterface.get_edited_scene_root()
	var layer: Node = book.get_ui_layer()
	var ui: Node = layer.ui_root
	var button: Node = ui.get_node("OpenPhone")
	var history := EditorInterface.get_editor_undo_redo().get_history_undo_redo(EditorInterface.get_editor_undo_redo().get_object_history_id(button))
	var events := await editor_of(button)
	check(events != null and events.find_children("*", "Label", true, false).any(func(label): return label.text == "Pressed"), "Events of a button")
	check(events.find_children("*", "Label", true, false).all(func(label): return not label.text.contains("Not finished")), "Every link is complete")
	var before: Dictionary = button.events.duplicate(true)
	events.add_link("pressed")
	await settle(2)
	check(button.events.pressed.size() == 3 and events.problem_of("pressed", button.events.pressed[2]).contains("Not finished"), "A new one does nothing yet")
	events.choose_target("pressed", 2, button.get_path_to(ui.get_node("Survey")))
	check("NextPage" in events._functions_of(ui.get_node("Survey")) and "SetValue" not in events._functions_of(ui.get_node("Survey")), "Functions of the target")
	events.choose_function("pressed", 2, "NextPage")
	await settle(2)
	check(button.events.pressed[2] == {"do": "NextPage", "target": ^"../Survey"} and events.problem_of("pressed", button.events.pressed[2]).is_empty(), "Chosen: %s" % [button.events.pressed[2]])
	events.set_field("pressed", 2, "when", "score +")
	check(not events.problem_of("pressed", button.events.pressed[2]).is_empty(), "A mistake is told")
	events.set_field("pressed", 2, "when", "")
	events.move_link("pressed", 2, 0)
	check(button.events.pressed[0].do == "NextPage" and not button.events.pressed[0].has("when"), "Moved")
	events.choose_target("pressed", 0, Events.VARIABLE)
	check(button.events.pressed[0].do == "SetVariable", "A variable")
	events.remove_link("pressed", 0)
	check(button.events == before, "Removed")
	while button.events == before and history.has_undo(): history.undo()
	check(button.events != before, "Undo")
	while history.has_redo(): history.redo()
	check(button.events == before, "Redo")
	events.add_link("hovered")
	await settle(2)
	check(events.find_children("*", "Label", true, false).any(func(label): return label.text == "Hovered"), "More events")
	events.remove_link("hovered", 0)
	for item in [layer, ui.get_node("Quiz"), ui.get_node("Phone"), ui.get_node("Survey")]: check(await editor_of(item) != null, "Events of " + str(item.name))
	check(await editor_of(ui.get_node("SeekBar")) == null, "The seek bar tells nothing")
	# A new name is followed from inside the UI and from the UI itself.
	await rename(ui.get_node("Phone"), "Mobile")
	check(ui.has_node("Mobile"), "Renamed")
	check(button.events.pressed[0].target == ^"../Mobile", "Follows the name: %s" % [button.events.pressed[0]])
	await rename(ui.get_node("Score"), "Points")
	check(layer.events.variables_changed.any(func(link): return link.target == ^"Root/Points"), "The UI follows as well: %s" % [layer.events])
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Saves: " + book.text_sync_error)
	await settle(10)
	var text := FileAccess.get_file_as_string("res://Assets/Books/UiPartsDemo/UI.json")
	check(text.contains('"target": "Mobile"') and text.contains('"target": "Points"') and not text.contains('"Phone"'), "In UI.json")
	# A copy of a window leads to its own elements.
	var copy: Node = ui.get_node("Ready").duplicate()
	copy.name = "Second"
	ui.add_child(copy)
	check(copy.get_node("Yes").get_node(copy.get_node("Yes").events.pressed[0].target) == copy, "A copy leads to itself")
	copy.free()
	# The variables of a player.
	EditorInterface.open_scene_from_path("res://Examples/GameDemo.tscn")
	await settle(20)
	var player = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(player)
	await settle(3)
	var table := find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/VariableTable.gd")
	check(table != null, "Variables of a player")
	table._add("count")
	await settle(3)
	check(player.variable_definitions == [{"name": "count", "type": "Number", "initial": 0, "save_in": "Shared"}] and table.find_children("*", "LineEdit", true, false).size() > 0, "Added: %s" % [player.variable_definitions])
	check(await editor_of(player.get_node("Title")) != null and await editor_of(player.get_node("Title/Start")) != null, "Events of a screen")
	check(EditorInterface.save_scene() == OK, "Saves the player")
	await settle(10)
	check(FileAccess.get_file_as_string("res://Assets/UI/GameDemo/GameDemo.json").contains('"variables"'), "In Screens.json")
	print("EVENTS REVIEW ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
