@tool
extends "res://tests/editor_block_review.gd"

# Run in an isolated project. Only Godot's editor frames advance this test.
func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://tests/fixtures/NodeObj.tscn")
	await settle(25)
	var obj = EditorInterface.get_edited_scene_root().get_node("Bg/NodeObj")
	EditorInterface.edit_node(obj)
	await settle(8)
	var output: TextureRect = obj.get_node("Output")
	obj.stop_effects()
	obj.fade_in = false
	obj.fade_duration = 2.0
	obj.fade_type = 0
	obj.slide_from_x = -100.0
	obj.obj_pos_x = 100.0
	obj.slide_type = 0
	obj.slide_duration = 2.0
	obj.q_duration_x = 1.5
	obj.q_duration_y = 1.5
	obj.q_jitter = false
	obj.fade_trigger = true
	obj.slide_trigger = true
	obj.quake_trigger = true
	await settle(4)
	check(not obj.fade_trigger and not obj.slide_trigger and not obj.quake_trigger, "Inspector triggers consumed once")
	check(Inside.sliding(obj) and Inside.quaking(obj) and obj.obj_pos_x > -100.0 and obj.obj_pos_x < 100.0, "Real frames advance slide and shake")
	check(is_equal_approx(output.modulate.a, (100.0 - obj.obj_pos_x) / 200.0), "Fade and slide share the same frame delta")
	var before: float = obj.obj_pos_x
	obj.fade_in = true
	obj.fade_duration = 0.5
	obj.fade_trigger = true
	await settle(3)
	check(obj.obj_pos_x > before and not obj.fade_trigger, "Independent fade restart during slide")
	await get_tree().create_timer(2.1).timeout
	check(output.modulate.a == 1.0 and obj.obj_pos_x == 100.0, "Standalone effects finish in the editor")
	check(not Inside.sliding(obj) and not Inside.quaking(obj) and Inside.quake_offset(obj) == Vector2.ZERO, "Editor settles without residual motion")
	obj.slide_trigger = true
	await settle(3)
	obj.stop_effects()
	var stopped: float = obj.obj_pos_x
	await settle(4)
	check(obj.obj_pos_x == stopped and obj._standalone == null, "Stop cancels all future writes")
	print("Standalone editor checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
