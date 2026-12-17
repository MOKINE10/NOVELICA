@tool
extends "res://tests/editor_block_review.gd"

# Enable as a temporary plugin in an isolated project copy only.
func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BlockDemo.tscn")
	await settle(20)
	var block = EditorInterface.get_edited_scene_root()
	if block == null or not block.has_method("play"):
		check(false, "Block scene must open")
		get_tree().quit(1)
		return
	var entry = load("res://Runtime/Godot/Block/BlockEntry.gd").new()
	entry.kind = "main_text"
	entry.display_name = "Main Text"
	entry.layer = 20
	entry.offset = 0.3
	entry.editor_visible = false
	entry.fade_enabled = true
	entry.fade_duration = 1.0
	entry.window_fade_enabled = true
	entry.window_fade_duration = 2.0
	entry.slide_enabled = true
	entry.slide_from_x = -100.0
	entry.obj_pos_x = 100.0
	entry.slide_duration = 1.0
	block.objects.assign([entry])
	block.rebuild_preview()
	EditorInterface.edit_node(block)
	await settle(10)
	var panel = find_panel(EditorInterface.get_base_control())
	check(panel != null and panel.block == block, "Timeline must bind the existing Block adapter")
	if panel == null:
		get_tree().quit(1)
		return
	check_hidden_layout(block)
	var cards = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	check(cards != null and cards.cards.size() == 1, "Inspector keeps the authoring Resource")
	panel.select_entry(0)
	panel._offset.value = 0.6
	await settle()
	check(entry.offset == 0.6, "Timeline edit updates the saved offset")
	var history: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	history.undo()
	await settle()
	check(entry.offset == 0.3, "Timeline Undo restores the authoring value")
	check(EditorInterface.save_scene() == OK, "Edited Block must save before preview")
	panel._play()
	block.set_process(false)
	check(block.playing and block._core_playback != null, "Editor playback must use Core")
	check(not block.get_object(0).visible, "Delayed entry waits in editor playback")
	block.advance(0.8)
	var obj = block.get_object(0)
	var display = obj.get_node("VP/DrawRoot").get_child(0)
	check(obj.visible and display.text_root.visible, "Playback restores the hidden body")
	check(is_equal_approx(display.text_root.modulate.a, 0.5) and is_equal_approx(obj.get_node("Output").modulate.a, 0.25), "Editor applies Core body/window alpha independently")
	check(is_zero_approx(obj.obj_pos_x) and entry.obj_pos_x == 100.0, "Core Slide must not mutate authoring state")
	check(obj.block_managed and obj._standalone == null, "Block preview must use only the Block clock")
	check(EditorInterface.save_scene() == OK, "Saving during playback must remain safe")
	var saved := FileAccess.get_file_as_string("res://Examples/BlockDemo.tscn")
	check(not saved.contains('name="Objects"') and not saved.contains('name="Output"') and not saved.contains("Core/Block"), "Runtime state and generated nodes must not serialize")
	block.advance(10.0)
	check(block.playing and obj.visible and obj.obj_pos_x == 100.0, "Standalone Block keeps final display")
	panel._reset()
	check(not block.playing and block._core_playback == null, "Reset discards Core runtime state")
	check_hidden_layout(block)
	obj = block.get_object(0)
	check(obj.get_node("Output").modulate.a == 1.0, "Reset restores preview alpha")
	if DisplayServer.get_name() != "headless":
		await settle(5)
		await RenderingServer.frame_post_draw
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("/tmp/novelica-core-editor.png")
	print("Core Block editor checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
