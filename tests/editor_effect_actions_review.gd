@tool
extends "res://tests/editor_block_review.gd"

const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Objects = "res://addons/novelica_block/InspectorObjects.gd"
const Actions = preload("res://addons/novelica_block/EffectActions.gd")

func rows(card: Control) -> Dictionary:
	var result := {}
	for group in card._body.get_children():
		if group.get_child_count() > 0 and group.get_child(-1) is Actions:
			var row = group.get_child(-1)
			result[row.effect] = row
	return result

func click_copy(row: Control) -> void:
	row.get_child(-2).pressed.emit()

func copy_to_main(source: Node, index: int, effect: String, target: Node) -> void:
	EditorInterface.edit_node(source)
	await settle(8)
	var list = find_panel(EditorInterface.get_inspector(), Objects)
	click_copy(rows(list.cards[index])[effect])
	EditorInterface.edit_node(target)
	await settle(8)
	list = find_panel(EditorInterface.get_inspector(), Objects)
	var groups := rows(list.cards[0])
	for key in groups:
		check(groups[key]._paste.disabled == (key != effect), "Only %s can paste after switching Blocks" % effect)
	groups[effect]._paste.pressed.emit()
	await settle()

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	Paths.set_root("/tmp/novelica-effect-actions-"+Crypto.new().generate_random_bytes(6).hex_encode())
	var book = EditorInterface.get_edited_scene_root()
	var source = book.get_node("Bell/Segment1/Block1")
	var target = book.get_node("Bell/Segment1/Block2")
	var character = source.objects[1]
	var main = source.objects[0]
	var dest = target.objects[0]
	var other = target.objects[1]
	character.obj_pos_x = 188.0
	character.obj_pos_y = -91.0
	character.obj_rotation = 16.0
	character.flip_h = true
	character.flip_v = true
	character.slide_from_x = -303.0
	character.slide_from_y = 85.0
	character.slide_from_scale = 1.6
	character.slide_from_rotation = -45.0
	character.slide_type = 3
	character.slide_duration = 4.1
	character.quake_enabled = true
	character.q_decay_enabled = false
	character.q_gain_y = 245.0
	character.q_frequency_x = 2.5
	character.q_duration_y = 0.8
	main.fade_in = false
	main.fade_type = 2
	main.fade_duration = 0.9
	main.window_fade_duration = 2.8
	main.window_fade_type = 1
	main.window_position = Vector2(45, 50)
	dest.offset = 0.4
	dest.q_jitter = true
	dest.q_jitter_amount = 3.0
	var placement: Vector2 = dest.window_position
	var text: String = dest.text
	var speaker: String = dest.speaker
	var original_x: float = dest.obj_pos_x
	EditorInterface.edit_node(source)
	await settle(10)
	var list = find_panel(EditorInterface.get_inspector(), Objects)
	var main_rows := rows(list.cards[0])
	var char_rows := rows(list.cards[1])
	check(main_rows.size() == 5 and char_rows.size() == 4 and not char_rows.has("Window Fade"), "Group footers correspond to the object type")
	if main_rows.size() != 5 or char_rows.size() != 4: get_tree().quit(1); return
	var undo: UndoRedo = list.history.get_history_undo_redo(list.history.get_object_history_id(source))
	var version := undo.get_version()
	for row in main_rows.values():
		check(row._paste.disabled, "No Paste before Copy")
	click_copy(char_rows.Slide)
	check(not main_rows.Slide._paste.disabled and main_rows.Fade._paste.disabled, "Copy activates only matching groups on other objects")
	check(main_rows.Slide._paste.tooltip_text.contains("Bell/Segment1/Block1"), "Paste identifies the source Block")
	click_copy(main_rows.Fade)
	check(main_rows.Slide._paste.disabled and char_rows.Slide._paste.disabled, "Fade replaces Slide on every card")
	check(not main_rows.Slide._paste.tooltip_text.contains("Block1"), "Previous source is cleared")
	main_rows.Slide._paste_settings()
	check(not main.slide_enabled, "A stale Paste cannot apply the old Slide")
	click_copy(char_rows.Slide)
	check(version == undo.get_version(), "Copy is editor-only")
	character.slide_from_x = 121.0
	EditorInterface.edit_node(target)
	await settle(10)
	list = find_panel(EditorInterface.get_inspector(), Objects)
	var card = list.cards[0]
	var dest_rows := rows(card)
	dest_rows.Slide._paste.pressed.emit()
	await settle()
	check(dest.slide_enabled and dest.slide_from_x == -303.0 and dest.slide_from_y == 85.0 and dest.slide_from_scale == 1.6 and dest.slide_from_rotation == -45.0 and dest.slide_type == 3 and dest.slide_duration == 4.1, "Slide takes a snapshot across Blocks and types")
	check(dest.obj_pos_x == original_x and dest.offset == 0.4 and dest.layer == 20 and dest.fade_in, "Slide preserves destination, timing, Layer and Fade")
	check(is_equal_approx(target.timeline_timing().hold_start, 4.5), "Timeline gets new duration")
	undo.undo()
	await settle()
	check(not dest.slide_enabled and dest.slide_from_x == 0.0, "One Undo restores entire Slide")
	undo.redo()
	await settle()
	check(dest.slide_enabled and dest.slide_from_x == -303.0, "Redo restores Slide")
	version = undo.get_version()
	dest_rows.Slide._paste.pressed.emit()
	check(version == undo.get_version(), "Pasting identical settings adds no history")
	await copy_to_main(source, 1, "Transform", target)
	for key in character.TRANSFORM_PROPERTIES:
		check(dest.get(key) == character.get(key), "Transform includes " + key)
	check(dest.slide_from_x == -303.0 and dest.layer == 20 and dest.offset == 0.4, "Transform is independent")
	await copy_to_main(source, 0, "Fade", target)
	check(not dest.fade_in and dest.fade_type == 2 and dest.fade_duration == 0.9 and not dest.window_fade_enabled, "Body Fade is separate")
	await copy_to_main(source, 0, "Window Fade", target)
	check(dest.window_fade_enabled and dest.window_fade_type == 1 and dest.window_fade_duration == 2.8 and dest.window_fade_in and not dest.fade_in, "Independent Window Fade")
	check(dest.window_position == placement and dest.text == text and dest.speaker == speaker, "Window Fade preserves window and content")
	await copy_to_main(source, 1, "Quake", target)
	list = find_panel(EditorInterface.get_inspector(), Objects)
	card = list.cards[0]
	check(dest.quake_enabled and not dest.q_decay_enabled and not dest.q_jitter and dest.q_gain_y == 245 and dest.q_frequency_x == 2.5 and dest.q_duration_y == 0.8,"Quake includes both axes")
	undo.undo()
	await settle()
	check(dest.q_decay_enabled and dest.q_jitter and dest.q_jitter_amount == 3.0 and not dest.quake_enabled, "Undo restores Jitter after Decay")
	undo.redo()
	await settle()
	check(not dest.q_decay_enabled and not dest.q_jitter and dest.quake_enabled, "Redo after Inspector rebuild")
	click_copy(rows(list.cards[1]).Quake)
	rows(card).Quake._paste.pressed.emit()
	await settle()
	check(dest.quake_enabled == other.quake_enabled and dest.q_decay_enabled == other.q_decay_enabled, "Disabled effect can be copied")
	undo.undo()
	await settle()
	check(dest.quake_enabled and not dest.q_decay_enabled, "Undo remains valid after clipboard replacement")
	click_copy(rows(card).Fade)
	undo.redo()
	await settle()
	check(not dest.quake_enabled and not rows(card).Fade._paste.disabled and rows(card).Quake._paste.disabled, "Redo keeps the latest clipboard intact")
	undo.undo()
	await settle()
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save Book and TXT")
	await settle()
	var io := Text.new()
	var restored = io.load_book(Paths.directory_for(book))
	check(restored != null, "TXT reads back: " + io.error)
	if restored != null:
		var result = restored.get_node("Bell").get_segments()[0].get_blocks()[1].objects[0]
		check(result.slide_from_x == -303.0 and result.obj_pos_x == 188.0 and result.quake_enabled and not result.fade_in and result.window_fade_enabled, "Values survive TXT")
		restored.free()
	print("Effect actions checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL",failures])
	get_tree().quit(0 if failures == 0 else 1)
