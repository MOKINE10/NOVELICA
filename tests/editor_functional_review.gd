@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
const Args = preload("res://addons/novelica_block/Arguments.gd")
const Actions = preload("res://addons/novelica_block/SectionActions.gd")
const AssetPicker = preload("res://addons/novelica_block/AssetPicker.gd")
const FUNCTIONS := "res://addons/novelica_block/Functions.gd"

func panel_of(target: Object, path: String) -> Node:
	EditorInterface.edit_node(target)
	await settle(12)
	return find_panel(EditorInterface.get_inspector(), path)

func picture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle(20)
	EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://%s.png" % name))

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(20)
	var book = EditorInterface.get_edited_scene_root()
	var intro = book.get_sections()[0].get_segments()[0]
	var controls = await panel_of(intro, FUNCTIONS)
	var undo: UndoRedo = controls.history.get_history_undo_redo(controls.history.get_object_history_id(intro))
	for action in Steps.MUSIC_STOPS:
		controls._add(Steps.DEFAULTS.keys().find(action), "on_start")
		await settle()
		check(intro.on_start == [Steps.create(action)], "Add " + action)
		controls._edit(1.0, "on_start", 0, "fade_duration")
		await settle()
		controls._edit("Log 1", "on_start", 0, "fade_curve")
		await settle()
		EditorInterface.get_inspector().ensure_control_visible(controls)
		controls._edit(true, "on_start", 0, "wait_for_completion")
		await settle()
		await picture(action.replace(" ", "-"))
		var copied = Actions.clone_segment(intro)
		check(copied.on_start == intro.on_start and copied.on_start[0].wait_for_completion and copied.on_start[0].fade_curve == "Log 1", "Copy " + action)
		copied.free()
		for i in 4: undo.undo()
		await settle()
		check(intro.on_start.is_empty(), "Undo " + action)
	# Fade
	controls._add(Steps.DEFAULTS.keys().find("Fade"), "on_end")
	controls._edit("Picture", "on_end", 0, "to")
	controls._edit("Bg/genkan.png", "on_end", 0, "picture")
	await settle()
	check(intro.on_end[0].to == "Picture" and Steps.validate(intro.on_end).is_empty(), "Edit a Fade")
	# Call Segment, and New
	controls._add(Steps.DEFAULTS.keys().find("Call Segment"), "on_end")
	await settle()
	check(not intro.on_end[1].call_id.is_empty(), "A call has an ID")
	controls._new_call("on_end", 1)
	await settle()
	var place = book.get_functional()
	check(place != null and place.owner == book and place.get_segments().size() == 1, "New makes the place and a Segment")
	var card = place.get_segments()[0]
	check(card.owner == book and card.get_blocks()[0].owner == book and str(card.name) == "Function1" and intro.on_end[1].segment == card.segment_id, "It is called")
	check(book.get_sections().size() == 2 or not place in book.get_sections(), "The story does not pass it")
	undo.undo()
	await settle()
	check(book.get_functional() == null and intro.on_end[1].segment.is_empty(), "Undo New")
	undo.redo()
	await settle()
	check(book.get_functional() == place and intro.on_end[1].segment == card.segment_id, "Redo New")
	# Arguments and links
	var arguments = await panel_of(card, "res://addons/novelica_block/Arguments.gd")
	check(arguments != null and place.visible and not book.get_sections()[0].visible, "The Functional Segment is shown while it is edited")
	if arguments == null:
		get_tree().quit(1)
		return
	var history: EditorUndoRedoManager = arguments.history
	var block = card.get_blocks()[0]
	block.bg_image = load("res://Assets/Bg/classroom1.png")
	block.objects = [Actions.Actions.new_entry(block, "main_text", "Main"), Actions.Actions.new_entry(block, "image", "Image")] as Array[NovelicaBlockEntry]
	block.objects[0].text = "{title}"
	Args.link(history, card, block, "bg_image", "")
	await settle()
	check(card.arguments.size() == 1 and card.arguments[0].value == "Bg/classroom1.png" and block.argument_links.bg_image == card.arguments[0].id, "A new argument has the value of the field")
	check(place.visible, "Still shown after an edit")
	Args.link(history, card, block.objects[1], "image", card.arguments[0].id)
	await settle()
	check(block.objects[1].image == block.bg_image, "Two fields of one argument")
	arguments.edit(0, "value", "Bg/genkan.png")
	arguments.edit(0, "name", "Picture1")
	await settle()
	check(block.bg_image.resource_path.ends_with("genkan.png") and block.objects[1].image == block.bg_image, "The initial value is seen in the linked fields")
	Args.change(history, card, card.arguments + [Args.create(card, "Text", "Hello")], "Add Argument")
	arguments.edit(1, "name", "title")
	await settle()
	check(card.arguments_problem().is_empty() and card.shown_variables().title == "Hello", "A text argument " + card.arguments_problem())
	check(Inside.content(block.get_object(0)).body.text == "Hello", "The text shows the initial value: " + Inside.content(block.get_object(0)).body.text)
	card.audio_controls = [Args.Segment.AudioSchedule.Plan.create("Voice", "Play").merged({"asset": "res://Assets/Audio/Chime.wav"}, true)]
	Args.link_sound(history, card, 0, "")
	await settle()
	check(card.audio_controls[0].argument == card.arguments[2].id and card.arguments[2].value == "Audio/Chime.wav", "A sound argument")
	arguments.edit(2, "value", "")
	await settle()
	check(card.audio_timeline().unset.size() == 1 and card.audio_timeline().errors.is_empty() and book.validate().is_empty(), "A sound without an initial value " + book.validate())
	await picture("functional-arguments")
	await panel_of(block, FUNCTIONS)
	var picker = EditorInterface.get_inspector().find_children("*", "EditorProperty", true, false).filter(func(node): return node is AssetPicker and node.get_edited_property() == &"bg_image").front()
	check(picker != null and picker._link.visible and picker._link.text == "⇐ Picture1" and picker._choose.disabled, "The link is seen beside the field")
	await picture("functional-block")
	# The values of a call
	controls = await panel_of(intro, FUNCTIONS)
	controls._give("on_end", 1, card.arguments[0].id, "Bg/classroom2.png")
	controls._give("on_end", 1, card.arguments[1].id, "Called")
	await settle()
	check(intro.on_end[1].arguments.size() == 2, "Give values")
	await picture("functional-call")
	# Preview With
	await panel_of(card, FUNCTIONS)
	var panel = find_panel(EditorInterface.get_base_control(), "res://addons/novelica_block/SegmentPlayback.gd")
	panel.bind_segment(card)
	panel._with.select(1)
	check(panel._with.visible and panel._with.item_count == 2, "Preview With lists the call")
	EditorInterface.save_scene()
	await settle(12)
	Inside.play_segment(panel)
	await settle(6)
	var copy = panel._copy
	check(panel.controller.current() == copy and not panel.controller.pause.disabled and not panel.controller.restart.disabled and panel.controller.next.disabled and not panel.controller.seek.editable, "Preview With controls the copy only")
	check(copy != null and copy.last_error.is_empty() and copy.is_visible_in_tree() and not card.visible, "Play the values of the call: %s, original visible %s" % [copy.last_error if copy != null else "-", card.visible])
	if copy != null: check(copy.get_blocks()[0].bg_image.resource_path.ends_with("classroom2.png") and copy.shown_variables().title == "Called" and block.bg_image.resource_path.ends_with("genkan.png"), "The original stays as it is: %s %s %s" % [copy.get_blocks()[0].bg_image, copy.shown_variables(), block.bg_image])
	await picture("functional-preview")
	Inside.stop_segment(panel)
	await settle()
	check(card.visible and panel._copy == null, "Stop shows the original again")
	# Copies
	var twice = Actions.clone_segment(intro)
	check(twice.on_end[1].call_id != intro.on_end[1].call_id and twice.on_end[1].arguments == intro.on_end[1].arguments, "A copied call is another one")
	twice.free()
	var plain = Actions.Actions.clone_block(block, 1)
	Actions.Actions.insert_block(intro, plain, 0, book)
	check(plain.argument_links.is_empty() and plain.objects[1].argument_links.is_empty() and plain.bg_image == block.bg_image, "A Block outside keeps only the values")
	Actions.Actions.remove_block(intro, plain)
	plain.free()
	await settle()
	# Files
	intro.on_start = [Steps.create("BGM Stop").merged({"fade_duration": 1.0, "fade_curve": "Log 1"}, true), Steps.create("Ambient Stop")]
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save " + book.text_sync_error)
	await settle(12)
	var io := Text.new()
	var loaded = io.load_book(book.text_data_directory)
	check(loaded != null, "Reload " + io.error)
	if loaded != null and loaded.get_functional() != null:
		var again = loaded.get_functional().get_segments()[0]
		check(again.arguments == card.arguments and again.get_blocks()[0].argument_links == block.argument_links and again.get_blocks()[0].objects[1].argument_links == block.objects[1].argument_links, "Saved arguments and links")
		check(loaded.get_sections()[0].get_segments()[0].on_start == intro.on_start, "Saved music stops")
		check(loaded.get_sections()[0].get_segments()[0].on_end == intro.on_end, "Saved call")
		loaded.free()
	# Deleting
	arguments = await panel_of(card, "res://addons/novelica_block/Arguments.gd")
	arguments.delete(0)
	await settle()
	check(block.argument_links.is_empty() and block.bg_image != null and intro.on_end[1].arguments.size() == 1, "Deleting leaves the plain value")
	undo.undo()
	await settle()
	check(block.argument_links.size() == 1 and block.objects[1].argument_links.size() == 1 and intro.on_end[1].arguments.size() == 2 and card.arguments.size() == 3, "Undo brings back everything")
	EditorInterface.edit_node(book.get_sections()[0].get_segments()[0])
	await settle()
	check(not place.visible and book.get_sections()[0].visible, "Back in the story")
	print("Functional editor ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
