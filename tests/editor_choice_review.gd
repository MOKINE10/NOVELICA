@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")

func _run() -> void:
	await settle(20)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(20)
	var book = EditorInterface.get_edited_scene_root()
	var intro = book.get_sections()[0].get_segments()[0]
	var ui: Control = book.get_ui_layer().ui_root
	EditorInterface.edit_node(intro)
	await settle(12)
	var controls = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/Functions.gd")
	controls._add(Steps.DEFAULTS.keys().find("Wait Input"), "on_start")
	await settle()
	check(intro.on_start[0].input.is_empty() and not intro.play(), "Require an input")
	controls._new_input("Choice", "on_start", 0)
	await settle()
	var choice = ui.get_node_or_null("Choice")
	check(choice != null and choice.owner == book and intro.on_start[0].input == "Choice", "New Choice is linked")
	check(choice.visible and not choice.is_shown, "Seen while it is made, and hidden in the game")
	var undo: UndoRedo = controls.history.get_history_undo_redo(controls.history.get_object_history_id(intro))
	undo.undo()
	await settle()
	check(not ui.has_node("Choice") and intro.on_start[0].input.is_empty(), "Undo New Choice")
	undo.redo()
	await settle()
	check(ui.has_node("Choice") and choice.owner == book, "Redo New Choice")
	controls._edit(false, "on_start", 0, "save_answer")
	controls._edit("choice", "on_start", 0, "variable")
	await settle()
	if DisplayServer.get_name() != "headless":
		await settle(20)
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("res://.godot/choice-inspector.png")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save scene and TXT " + book.text_sync_error)
	await settle(12)
	var io := Text.new()
	var loaded = io.load_book(book.text_data_directory)
	check(loaded != null, "Reload " + io.error)
	if loaded != null:
		check(loaded.get_sections()[0].get_segments()[0].on_start == intro.on_start, "Saved Wait Input")
		check(loaded.get_node("UI/Root/Choice").options == choice.options, "Saved Choice")
		loaded.free()
	var panel = find_panel(EditorInterface.get_base_control(), "res://addons/novelica_block/SegmentPlayback.gd")
	Inside.play_segment(panel)
	await settle(10)
	check(intro.waiting.get("action") == "Wait Input" and panel.controller.answers.visible and intro.input_control().is_open(), "Preview waits for the input")
	panel.controller.refresh()
	check(panel.controller._choices.get_child_count() == 3, "List options in the Controller")
	if DisplayServer.get_name() != "headless":
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("res://.godot/choice-preview.png")
	panel.controller._choices.get_child(0).pressed.emit()
	await settle(6)
	check(intro.variables.choice == true and intro.current_index >= 0, "Answer from the Controller")
	check(not book.get_ui_layer().ui_root.get_node("Choice").visible, "Hidden during playback")
	Inside.stop_segment(panel)
	await settle()
	check(choice.visible and choice.modulate.a == 1.0, "The eye is as before after Stop")
	# Every other kind can be created, linked, saved and answered from the Controller.
	for kind in ["PressButton", "Slider", "Toggle", "TextInput"]:
		EditorInterface.edit_node(intro)
		await settle(8)
		controls = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/Functions.gd")
		controls._new_input(kind, "on_start", 0)
		await settle()
		var control = ui.get_node_or_null(kind)
		check(control != null and intro.on_start[0].input == kind and control.visible, "New " + kind)
		if control == null: continue
		# Unsaved changes would open the save prompt instead of playing.
		EditorInterface.save_scene()
		await settle(12)
		Inside.play_segment(panel)
		await settle(6)
		panel.controller.refresh()
		var controller = panel.controller
		check(intro.input_control().is_open() and controller.answers.visible, "Preview " + kind)
		if kind in ["TextInput", "Slider"]:
			check(controller.field.is_visible_in_tree(), "Field for " + kind)
			controller.field.text = "藍" if kind == "TextInput" else "23"
			controller.submit.pressed.emit()
		else:
			check(controller._choices.get_child_count() == control.suggestions().size() + 1, "Suggestions " + kind)
			controller._choices.get_child(0).pressed.emit()
		await settle(6)
		check(intro.current_index >= 0 and intro.variables.has("choice"), "Answer " + kind)
		Inside.stop_segment(panel)
		await settle()
	controls._edit(2.5, "on_start", 0, "time_limit")
	await settle()
	check(intro.on_start[0].time_limit == 2.5, "Edit Time Limit")
	if DisplayServer.get_name() != "headless":
		await settle(20)
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("res://.godot/kit-inspector.png")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save every input " + book.text_sync_error)
	print("Choice editor ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
