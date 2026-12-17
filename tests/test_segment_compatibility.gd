extends SceneTree

const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Ui = preload("res://Runtime/Godot/UI/UiControl.gd")
const Fixture = "res://tests/fixtures/segment_playback_4_6_1.json"
var failures := 0

class Host extends Control:
	var ui: Node
	func get_ui_layer() -> Node: return ui

func _initialize() -> void: call_deferred("run")

func capture(steps: Array, same_initial: bool) -> Array:
	var host := Host.new()
	host.ui = load("res://Runtime/Godot/UI/UILayer.tscn").instantiate()
	host.ui.follow_text_window = false
	host.add_child(host.ui)
	root.add_child(host)
	var segment := Segment.new()
	segment.segment_id = "segment-fixture"
	var texture := ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	for i in 4:
		var block := Block.new()
		block.block_id = "block-%d" % i
		block.bg_image = texture if i < 2 else null
		block.bg_duration = 0.4 if i == 0 else (9.0 if i == 1 else 0.0)
		var entry := Entry.new()
		entry.display_name = "Main"
		entry.kind = "main_text"
		entry.layer = 20
		entry.offset = 0.2 if i == 2 else 0.0
		entry.fade_enabled = i == 2
		entry.fade_duration = 0.5
		entry.slide_enabled = i == 2
		entry.slide_from_x = -50.0
		entry.obj_pos_x = 50.0
		entry.slide_duration = 0.5
		entry.window_fade_enabled = i == 2
		entry.window_fade_duration = 0.5
		block.objects.assign([entry])
		if i == 2:
			var command := Ui.new()
			command.action = Ui.Action.FADE_OUT
			command.sync_text_window_appearance = true
			command.fade_duration = 0.3
			block.ui_controls.assign([command])
		segment.add_child(block)
	host.add_child(segment)
	segment.set_process(false)
	for i in 3: await process_frame
	var events: Array = []
	segment.block_started.connect(func(index: int, id: String): events.append(["block", index, id, segment.elapsed]))
	segment.segment_finished.connect(func(id: String): events.append(["finished", id, segment.elapsed]))
	for i in 4:
		var block = segment.get_blocks()[i]
		block.object_started.connect(func(index: int, at: float): events.append(["object", i, index, at, segment.elapsed, block.elapsed]))
	segment.play(texture if same_initial else null)
	var result: Array = []
	for step in steps:
		segment.advance(step)
		var children: Array = []
		for block in segment.get_blocks():
			var obj = block.get_object(0)
			if obj == null:
				children.append([block.visible, block.playing, block.elapsed, block.get_playback_duration()])
				continue
			var body = obj.get_node("VP/DrawRoot").get_child(0).text_root
			children.append([block.visible, block.playing, block.elapsed, block.get_playback_duration(),
				block.get_node("Bg").progress, obj.visible, body.modulate.a, obj.obj_pos_x])
		result.append([segment.current_index, segment.elapsed, segment.playing, segment.completed,
			events.duplicate(true), children, host.ui.seek_bar.visible, host.ui.seek_bar.modulate.a])
	host.free()
	await process_frame
	return result

func compare(a: Variant, b: Variant, at: String) -> void:
	if a is Array and b is Array:
		if a.size() != b.size():
			failures += 1
			push_error(at + ": different lengths")
			return
		for i in a.size(): compare(a[i], b[i], at + "/%d" % i)
	elif (a is int or a is float) and (b is int or b is float):
		if absf(float(a) - float(b)) > 0.0001:
			failures += 1
			push_error("%s: %s != %s" % [at, a, b])
	elif a != b:
		failures += 1
		push_error("%s: %s != %s" % [at, a, b])

func run() -> void:
	var states: Array = []
	for same in [false, true]:
		states.append(await capture([0.0, 0.15, 0.25, 0.2, 0.3, 0.2, 0.3, 0.0, 10.0], same))
		states.append(await capture([0.0, 0.75, 100.0], same))
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Segment/SegmentPlayback.gd"):
			push_error("Record only in the pre-Segment-Core baseline")
			quit(1)
			return
		var file := FileAccess.open(Fixture, FileAccess.WRITE)
		file.store_string(JSON.stringify(states, "\t") + "\n")
		print("Recorded pre-extraction Segment states")
	else:
		compare(states, JSON.parse_string(FileAccess.get_file_as_string(Fixture)), "Segment")
		print("Segment compatibility checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
