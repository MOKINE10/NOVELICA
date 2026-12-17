extends SceneTree

const State = preload("res://Core/UI/UiState.gd")
const Command = preload("res://Core/UI/UiCommand.gd")
const BlockPlayback = preload("res://Core/Block/BlockPlayback.gd")
const BookModel = preload("res://Core/Book/BookModel.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var defaults := {".": {"visible": true, "modulate": [0.25, 0.5, 0.75, 1.0]},
		"SeekBar": {"visible": false, "modulate": [1.0, 0.5, 0.25, 0.25]},
		"Buttons/決定": {"visible": true, "modulate": [1.0, 1.0, 1.0, 1.0]}}
	var state := State.new()
	state.sync(defaults)
	var fade := Command.capture(1, "ignored", 2, 1.0, false, "")
	var hide := Command.capture(2, "./SeekBar", 1, 0.0, false, "")
	var root_hide := Command.capture(0, "ignored", 1, 0.0, false, "")
	var custom := Command.capture(2, "Buttons/決定", 3, 0.0, false, "")
	check(root_hide.target_id == "." and Command.target_id(2, ".") == ".", "All UI and custom root share an ID")
	check(fade.target_id == hide.target_id and Command.target_id(2, "Buttons/../SeekBar") == "SeekBar", "Custom aliases share a single target")
	for path in ["", "/root", "..", "Buttons/../../Other", "Missing"]:
		check(state.begin(Command.capture(2, path, 0, 0.0, false, "")) == 0, "Ignore invalid or absent target " + path)
	var first := state.begin(fade)
	var second := state.begin(fade)
	check(not state.step("SeekBar", first, 1.0) and state.step("SeekBar", second, 0.375), "Identical commands have distinct owners")
	check(state.value("SeekBar").modulate == [1.0, 0.5, 0.25, 0.375], "Fade preserves RGB")
	state.begin(root_hide)
	check(not state.value(".").visible and state.value("SeekBar").visible, "Parent visibility remains local")
	check(state.authored() == defaults and state.step("SeekBar", second, 0.5), "Saving authored state leaves live fades running")
	state.begin(hide)
	check(not state.step("SeekBar", second, 1.0) and state.value("SeekBar").modulate[3] == 0.5, "Custom Hide cancels built-in Fade without changing alpha")
	state.mark_section()
	var inherited := state.capture()
	var stale := state.begin(fade)
	state.rewind_section()
	check(state.capture() == inherited and not state.step("SeekBar", stale, 1.0), "Seek cancels stale commands and restores inherited state")
	var zero := state.begin(custom)
	check(state.value(custom.target_id).visible and state.step(custom.target_id, zero, 0.0) and not state.value(custom.target_id).visible, "Zero-duration fade out finishes on its first step")
	state.rewind_section()
	check(state.capture() == inherited, "Repeated seeks use the original Section checkpoint")
	state.reset()
	check(state.capture() == defaults, "Reset restores the authored UI across Sections")
	var newer := state.begin(fade)
	check(newer != stale and not state.step("SeekBar", stale, 0.25), "Tokens survive reset without reuse")
	state.restore(inherited)
	inherited["."].visible = true
	var copy := state.capture()
	copy["SeekBar"].modulate[3] = 0.9
	check(not state.value(".").visible and state.value("SeekBar").modulate[3] == 0.5, "Snapshot boundaries do not alias")
	state.reset()
	check(state.capture() == defaults and defaults.SeekBar.modulate[3] == 0.25, "Restore also remembers defaults")
	var playback := BlockPlayback.new()
	playback.start({"block_id": "b", "objects": [], "bg_duration": 0.0, "ui_commands": [fade, hide]})
	fade.target_id = "."
	var frame := playback.advance(0.0)
	check(frame.ui[0].target_id == "SeekBar" and frame.ui[1].action == 1, "Playback freezes target and action")
	frame.ui[0].target_id = "."
	check(playback.advance(0.5).ui[0].target_id == "SeekBar", "Frame mutation cannot redirect commands")
	var commands := [hide.merged({"start_time": 0.5, "duration": 0.0}), null,
		custom.merged({"start_time": 0.0, "duration": 0.0})]
	var section := {"segments": [{"blocks": [{"ui_commands": commands}]}]}
	var seek := BookModel.seek_commands(section, 1)
	check(seek[0].target_id == "Buttons/決定" and seek[1].target_id == "SeekBar", "Seek carries ordered target IDs")
	for item in seek:
		var token := state.begin(item)
		state.step(item.target_id, token, item.duration)
	check(not state.value("Buttons/決定").visible and not state.value("SeekBar").visible, "Seek can restore prior commands with no resources")
	print("Core UI checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
