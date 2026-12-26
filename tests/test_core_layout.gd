extends SceneTree

const Objects = preload("res://Core/Layout/ObjectLayout.gd")
const Text = preload("res://Core/Layout/TextLayout.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func plain(value: Variant) -> bool:
	if value is Dictionary:
		for key in value:
			if not key is String or not plain(value[key]): return false
		return true
	if value is Array:
		for item in value:
			if not plain(item): return false
		return true
	return value is int or value is float or value is bool

func _initialize() -> void:
	var dims := Objects.render_size([0.0, 0.0])
	check(dims.content == [1, 1] and dims.surface == [2, 2] and dims.pivot == [0.0, 0.0], "Empty capture remains valid")
	dims = Objects.render_size([1.0, 21.25])
	check(dims.content == [1, 22] and dims.surface == [2, 22] and dims.pivot == [0.5, 10.625], "Padding never moves the natural pivot")
	check(Objects.block_capture([0.0, 600.0]) == [1.0, 600.0], "Main text captures the whole Block")
	check(Objects.layer_bounds([]) == [0.0, 0.0], "No layers")
	check(Objects.layer_bounds([[1, 1], [200, 64], [180, 120]]) == [200.0, 120.0], "Enclose every layer, including a larger expression or accessory")
	var state := {"obj_pos_x": 100.0, "obj_pos_y": -250.0, "obj_scale": 1.5, "obj_rotation": 90.0,
		"flip_h": true, "flip_v": false, "quake_x": 3.0, "quake_y": -2.5}
	var original := state.duplicate(true)
	var obj := Objects.placement(state, [800, 400], [200, 120])
	check(obj.base == [410.0, -5.0] and obj.position == [413.0, -7.5], "Center, scaled displacement, then quake")
	check(obj.scale == [1.5, 1.5] and obj.flip_h and not obj.flip_v and is_equal_approx(obj.rotation, PI / 2), "Ordinary image uses a texture flip")
	var body := Objects.placement(state, [800, 400], [200, 120], [50, 80])
	check(body.base == [160.0, -65.0] and body.position == [163.0, -67.5], "Body starts from the fixed window")
	check(body.scale == [-1.5, 1.5] and not body.flip_h and not body.flip_v, "Text uses signed scale only")
	check(state == original and plain(obj) and plain(body) and plain(dims), "Only immutable inputs and value outputs")
	var regions := Text.regions([400, 180], 23)
	check(regions.pivot == [200.0, 90.0] and regions.body_position == [28.0, 68.0] and regions.body_size == [344.0, 92.0], "Window layout")
	check(regions.speaker_position == [28.0, 14.0] and regions.speaker_size == [344.0, 48.0] and regions.speaker_font_size == 18, "Speaker bounds and rounded font size")
	var wide := Text.regions([400, 180], 23, [157.0, 20.0, 40.0, 10.0])
	check(wide.speaker_position == [157.0, 20.0] and wide.body_position == [157.0, 74.0] and wide.body_size == [203.0, 96.0], "Padding of its own")
	var small := Text.regions([30, 50], 8)
	check(small.body_size == [1.0, 1.0] and small.speaker_font_size == 16, "Small-window limits")
	var saved := {"speaker_align_to_text": true, "speaker_offset_x": 5.0, "horizontal_alignment": 0,
		"obj_pos_x": 0.0, "obj_pos_y": 0.0, "obj_scale": 1.0, "obj_rotation": 0.0, "flip_h": false, "flip_v": false}
	var line := {"width": 344.0, "style_width": 14.0, "left": 6.0, "x": 28.0, "y": 68.0, "first_width": 90.0}
	for i in 3:
		saved.horizontal_alignment = i
		check(Text.speaker_x(saved, [800, 400], [400, 180], line) == 39.0 + 120 * i, "Align by measured width and theme margins")
	line.first_width = 500.0
	check(Text.speaker_x(saved, [800, 400], [400, 180], line) == 39.0, "An overflowing line has no spare space")
	saved.flip_v = true
	saved.obj_rotation = 90.0
	saved.obj_pos_x = 100.0
	saved.quake_x = 120.0
	check(is_equal_approx(Text.speaker_x(saved, [800, 400], [400, 180], line), 303.0), "Project the saved baseline around center, ignoring quake")
	saved.speaker_align_to_text = false
	check(Text.speaker_x(saved, [800, 400], [400, 180], {}) == 33.0, "Fixed speaker needs no shaped metrics")
	check(Text.seek_bar(12.0, 80.0, 400.0, 24.0) == {"position": [12.0, 56.0], "size": [400.0, 24.0]}, "Seek bar follows the transformed window")
	print("Core layout checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
