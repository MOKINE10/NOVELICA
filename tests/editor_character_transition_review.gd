@tool
extends "res://tests/editor_block_review.gd"
# Run only as an EditorPlugin in a temporary project copy.
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	Paths.set_root("/tmp/novelica-transition-review-"+Crypto.new().generate_random_bytes(6).hex_encode())
	var book = EditorInterface.get_edited_scene_root()
	var previous = book.get_node("Bell/Segment1/Block2")
	var block = book.get_node("Bell/Segment2/Block1")
	var old = previous.objects[2]
	var item = block.objects[2]
	old.expression_name = "su_defo"
	item.expression_name = "su_smile"
	item.offset = 0.3
	item.slide_enabled = false
	item.fade_enabled = false
	item.quake_enabled = false
	EditorInterface.edit_node(block)
	await settle(10)
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save test scene and TXT")
	await settle(10)
	var panel = find_panel(EditorInterface.get_base_control())
	panel.select_entry(2)
	await settle()
	check(panel._selection_label.text.contains("0.3s") and is_equal_approx(panel.canvas.entry_span(2),0.3), "Label and bar round the transition to 0.3s")
	check(is_equal_approx(panel.canvas._timing.entry_durations[2],0.25), "Playback timing stays exact")
	panel._play()
	block.set_process(false)
	check(block.playing and block.has_node("Objects/Previous_2"), "Play previews the previous Segment pose")
	if block.has_node("Objects/Previous_2"):
		var under = block.get_node("Objects/Previous_2")
		var current = block.get_object(2)
		check(under.owner == null and not current.visible and under.visible, "Temporary pose alone before offset")
		block.advance(0.4)
		check(is_equal_approx(current.get_node("Output").modulate.a,0.5) and under.get_node("Output").modulate.a == 1.0,"First phase")
		block.advance(0.05)
		check(is_equal_approx(current.get_node("Output").modulate.a,0.75) and is_equal_approx(under.get_node("Output").modulate.a,1.0),"Fade Out starts at 0.15s")
		block.advance(0.05)
		check(is_equal_approx(current.get_node("Output").modulate.a,1.0) and is_equal_approx(under.get_node("Output").modulate.a,0.5),"Fade Out continues after Fade In")
		panel._reset()
		await settle()
		check(not block.has_node("Objects/Previous_2") and not block.playing, "Reset clears preview")
		check(not item.fade_enabled and item.offset == 0.3, "Playback leaves settings intact")
	print("Character transition editor checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
