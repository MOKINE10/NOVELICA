@tool
extends "res://tests/editor_stable_save_review.gd"
# Run only on a disposable project. Every comparison includes all Book files.

var book
var panel
var pad
var first: Dictionary
var scene: String
var folder: String
var settings_file: String

func saved_settings() -> String:
	var path: String = pad.Settings.PATH
	return FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""

func open_demo(demo: String) -> void:
	scene = "res://Examples/%s.tscn" % demo
	folder = "res://Assets/Books/" + demo
	EditorInterface.open_scene_from_path(scene)
	await settle(25)
	book = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(book)
	await settle(10)
	for node in EditorInterface.get_base_control().find_children("*", "VBoxContainer", true, false):
		if node.has_method("_play_segment") and node.book_mode: panel = node
	panel.bind_segment(book)
	pad = panel.controller

func saved_work() -> Dictionary:
	var result := contents(scene, folder)
	var ui := "res://Books/" + folder.get_file() + "/UI.tscn"
	if FileAccess.file_exists(ui): result[ui] = FileAccess.get_file_as_string(ui)
	return result

func baseline() -> void:
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Baseline " + scene)
	await settle(10)
	first = saved_work()
	settings_file = saved_settings()

func compare_files(stage: String) -> void:
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), stage)
	await settle(8)
	same(first, saved_work(), scene + " " + stage)
	check(saved_settings() == settings_file, "Player settings " + stage)

func play_book() -> void:
	Inside.play_segment(panel)
	book.set_process(false)
	await settle()
	check(book.playing and pad.visible and pad.target == book, "Controller opens " + scene + book.last_error)

func _run() -> void:
	await settle(30)
	for demo in ["InputKitDemo", "InteractionDemo", "FunctionalDemo"]:
		await open_demo(demo)
		await baseline()
		await play_book()
		var inputs := []
		var clicks := 0
		var calls := {}
		for i in 600:
			if not book.playing: break
			pad.refresh()
			if pad.answers.visible:
				var control = pad.current().input_control()
				inputs.append(control.name)
				if inputs.size() == 1:
					pad.pause.pressed.emit()
					check(book.paused and pad.submit.disabled, "Pause protects answers")
					await compare_files("Paused at input")
					pad.pause.pressed.emit()
				if control is NovelicaTextInput or control is NovelicaSlider:
					pad.field.text = "藍" if control is NovelicaTextInput else "73"
					pad.submit.pressed.emit()
				elif control.name == &"Taps":
					pad._custom.pressed.emit()
					pad.field.text = "7"
					pad.submit.pressed.emit()
				else:
					pad._choices.get_child(0).pressed.emit()
			elif pad.click.visible:
				clicks += 1
				if not pad.current().call_step.is_empty(): calls[pad.current().call_step.call_id] = true
				pad.click.pressed.emit()
			book.advance(0.2)
			if i % 10 == 0: await settle(1)
		await settle()
		print(demo, " answers ", inputs, " clicks ", clicks)
		check(book.completed and not pad.visible, "Complete " + demo + " " + book.last_error)
		if demo == "InputKitDemo":
			check(inputs == [&"Name", &"Season", &"Energy", &"Items", &"Charge", &"Taps", &"Finish"], "All inputs")
			check(book.variables.get("name") == "藍" and book.variables.get("taps") == 7, "Field and Custom values")
		elif demo == "InteractionDemo": check(inputs == [&"Choice"] and clicks > 0 and book.variables.get("skip") == true, "Choice and click")
		else: check(calls.size() == 2, "Two calls")
		await compare_files("Complete")
		Inside.stop_segment(panel)
		await compare_files("Stopped")
	await preview_with()
	await local_routes()
	await navigation()
	print("Controller editor PASS" if failures == 0 else "Controller editor FAIL")
	get_tree().quit(failures)

func preview_with() -> void:
	var card = book.get_functional().get_segments()[0]
	EditorInterface.edit_node(card)
	await settle()
	var local = find_panel(get_tree().root, "res://addons/novelica_block/plugin.gd").segment_panel
	local._with.select(1)
	Inside.play_segment(local)
	await settle()
	check(local._copy != null and pad.target == local._copy and pad.current() == local._copy, "Preview With")
	var call = local._copy.call_step.duplicate(true)
	pad.pause.pressed.emit()
	await compare_files("Preview With")
	pad.restart.pressed.emit()
	await settle()
	check(is_instance_valid(local._copy) and pad.current() == local._copy and local._copy.call_step == call and pad.pause.text == "Pause", "Restart Preview With keeps arguments")
	Inside.stop_segment(local)
	await settle()
	await compare_files("Stopped Preview With")

func navigation() -> void:
	await open_demo("BookDemo")
	var section = book.get_node("Bell")
	var start = section.get_segments()[0]
	start.on_start = [{"action":"Wait Button", "button":"ui_accept"}]
	book.translations = {"en": {}}
	await baseline()
	book.play_trigger = true
	await settle()
	check(book.playing and pad.preview != null and book.get_ui_layer() == pad.preview.live, "Inspector preview")
	book.set_process(false)
	var settings = pad.settings
	var saved := [settings.speed_level, settings.text_speed, settings.language]
	pad.speed.item_selected.emit(0)
	pad.typing.value = 23
	pad.language.item_selected.emit(1)
	check(settings.language == "en" and settings.text_speed == 23 and settings.speed_level == -settings.Speed.LIMIT, "Temporary settings")
	pad.dismiss()
	check(book.playing and not pad.visible, "Close")
	panel._controller_button.pressed.emit()
	check(pad.visible and pad.click.visible and pad.click.text.contains("ui_accept"), "Reopen at Wait Button")
	pad.click.pressed.emit()
	book.advance(0.1)
	check(start.waiting.is_empty(), "Wait Button")
	pad._key.text = "trial"
	pad._value.text = "42"
	pad._set_variable()
	check(book.variables.get("trial") == 42, "Edit variable")
	await compare_files("Temporary settings")
	pad.next.pressed.emit()
	pad.refresh()
	check(pad.current() == section.get_segments()[1], "Next")
	pad.previous.pressed.emit()
	pad.refresh()
	check(pad.current() == start, "Previous")
	pad.restart.pressed.emit()
	pad.refresh()
	check(pad.current() == start and pad.click.visible, "Restart")
	pad.seek.drag_started.emit()
	pad.seek.value = 1
	pad.seek.drag_ended.emit(true)
	check(pad.current() == section.get_segments()[1], "Seek")
	pad._stop()
	await settle()
	check(not pad.visible and saved == [settings.speed_level, settings.text_speed, settings.language], "Stop restores settings")
	await compare_files("Stop after seek")

func local_routes() -> void:
	await open_demo("InteractionDemo")
	await baseline()
	var section = book.get_sections()[0]
	var items = section.get_segments()
	var local = find_panel(get_tree().root, "res://addons/novelica_block/plugin.gd").segment_panel
	EditorInterface.edit_node(items[1])
	await settle()
	Inside.play_segment(local)
	await settle()
	check(pad.next.disabled and pad.seek.max_value == 8, "Unresolved Group stays locked")
	pad.seek.value = 4
	pad._seek()
	await settle()
	check(pad.current() == items[1] and pad.seek.value == 1, "Locked seek returns")
	pad._stop()
	var stay = items[4]
	EditorInterface.edit_node(stay)
	await settle()
	Inside.play_segment(local)
	await settle()
	check(pad.seek.max_value == 4 and pad.seek.value == 2, "Selected Route excludes its sibling")
	check(book.get_ui_layer().seek_bar.value == 2, "Preview UI has the same position")
	pad.previous.pressed.emit()
	await settle()
	check(pad.current() == items[1], "Move back from a Route")
	pad.next.pressed.emit()
	await settle()
	check(pad.current() == stay, "Move back into the same Route")
	pad.next.pressed.emit()
	await settle()
	check(pad.current() == items.back() and pad.next.disabled, "Route rejoins")
	await compare_files("Local route")
	pad._stop()
	await compare_files("Local route stopped")
