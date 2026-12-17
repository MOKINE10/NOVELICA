extends SceneTree

const Layer = preload("res://Runtime/Godot/UI/UILayer.tscn")
const Command = preload("res://Runtime/Godot/UI/UiControl.gd")
const FIXTURE := "res://tests/fixtures/ui_state_4_6_1.json"
var results := {}
var ui: CanvasLayer
var group: Control
var child: Control

func _initialize() -> void:
	call_deferred("run")

func command(action: int, path: String, seconds := 1.0) -> Resource:
	var value := Command.new()
	value.target = 0 if path == "@all" else (1 if path == "@seek" else 2)
	value.target_path = NodePath(path)
	value.action = action
	value.fade_duration = seconds
	return value

func sample(label: String) -> void:
	var frame := []
	for node in [ui.ui_root, ui.seek_bar, group, child]:
		var c: Color = node.modulate
		frame.append([node.visible, node.is_visible_in_tree(), c.r, c.g, c.b, c.a])
	results[label] = frame

func run() -> void:
	ui = Layer.instantiate()
	root.add_child(ui)
	group = Control.new()
	group.name = "Buttons"
	ui.ui_root.add_child(group)
	child = Control.new()
	child.name = "決定"
	group.add_child(child)
	group.modulate = Color(0.25, 0.5, 0.75, 0.375)
	child.hide()
	child.modulate = Color(1.0, 0.75, 0.5, 0.125)
	ui.seek_bar.modulate = Color(0.1, 0.2, 0.3, 0.4)
	sample("initial")
	var fade := command(3, "@seek")
	ui.begin_command(fade)
	sample("begin")
	ui.step_command(fade, 0.25)
	sample("partial")
	var later := command(2, "./SeekBar")
	ui.begin_command(later)
	ui.step_command(later, 0.625)
	ui.step_command(fade, 1.0)
	sample("overlap")
	var hide := command(1, "SeekBar")
	ui.begin_command(hide)
	ui.step_command(later, 1.0)
	sample("hide_retains_alpha")
	var snapshot: Dictionary = ui.capture_state()
	ui.begin_command(command(0, "@seek"))
	ui.begin_command(command(0, "Buttons/決定"))
	var parent := command(3, "Buttons", 0.0)
	ui.begin_command(parent)
	sample("before_zero_step")
	ui.step_command(parent, 0.0)
	sample("parent_hidden")
	ui.restore_state(snapshot)
	ui.step_command(parent, 1.0)
	sample("restored")
	ui.reset_state()
	ui.step_command(later, 1.0)
	sample("reset")
	var root_fade := command(3, "@all")
	ui.begin_command(root_fade)
	ui.step_command(root_fade, 0.5)
	sample("root_half")
	ui.begin_command(command(1, "."))
	ui.step_command(root_fade, 1.0)
	sample("root_alias")
	ui.reset_state()
	for path in ["", "..", "/root", "Missing", "Buttons/Missing"]:
		ui.begin_command(command(1, path))
	sample("invalid")
	ui.begin_command(command(1, "Buttons/../SeekBar"))
	sample("relative_alias")
	ui.reset_state()
	ui.begin_command(command(0, "Buttons/決定"))
	var next: Dictionary = ui.capture_state()
	ui.begin_command(command(1, "Buttons"))
	ui.reset_state()
	ui.restore_state(next)
	sample("inherited")
	ui.reset_state()
	sample("reset_after_restore")
	ui.free()
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/UI/UiState.gd"):
			push_error("Record only in the pre-extraction copy")
			quit(1)
			return
		FileAccess.open(FIXTURE, FileAccess.WRITE).store_string(JSON.stringify(results, "\t") + "\n")
		print("Recorded UI states: ", results.size())
		quit(0)
		return
	var actual: Dictionary = JSON.parse_string(JSON.stringify(results))
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	for key in results:
		if actual[key] != expected.get(key): push_error("UI state differs: " + key)
	print("UI state compatibility checks: ", "PASS" if actual == expected else "FAIL")
	quit(0 if actual == expected else 1)
