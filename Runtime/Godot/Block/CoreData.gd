@tool
extends RefCounted

const VideoFile = preload("res://Runtime/Godot/Display/VideoFile.gd")
const UiCommand = preload("res://Core/UI/UiCommand.gd")

# Authoring Resources and NodePaths stop at this boundary.
const EFFECT_PROPERTIES := [
	"kind", "fade_enabled", "slide_enabled", "quake_enabled",
	"obj_pos_x", "obj_pos_y", "obj_scale", "obj_rotation", "flip_h", "flip_v",
	"fade_type", "fade_in", "fade_duration",
	"slide_type", "slide_from_x", "slide_from_y", "slide_from_scale", "slide_from_rotation", "slide_duration",
	"q_duration_x", "q_duration_y", "q_gain_x", "q_gain_y", "q_frequency_x", "q_frequency_y",
	"q_decay_enabled", "q_jitter", "q_jitter_amount",
	"window_fade_enabled", "window_fade_in", "window_fade_duration", "window_fade_type"
]

# Avoid opening another decoder every time an Inspector or timeline refreshes.
static var _video_lengths := {}

static func video_length(stream: VideoStream) -> float:
	if stream == null: return 0.0
	var key := stream.get_instance_id()
	var modified := FileAccess.get_modified_time(stream.file) if Engine.is_editor_hint() and FileAccess.file_exists(stream.file) else 0
	var cached: Dictionary = _video_lengths.get(key, {})
	if cached.get("modified", -1) == modified: return cached.duration
	var probe := VideoStreamPlayer.new()
	probe.stream = VideoFile.playable(stream)
	var duration := probe.get_stream_length()
	probe.free()
	if not is_finite(duration) or duration <= 0.0: return 0.0
	_video_lengths[key] = {"duration": duration, "modified": modified}
	return duration

static func entry_data(entry: Resource) -> Dictionary:
	var data := {"label": entry.display_name, "offset": entry.offset, "layer": entry.layer}
	for key in EFFECT_PROPERTIES: data[key] = entry.get(key)
	if entry.kind == "video": data.video_duration = entry.video_duration
	return data

static func entries_data(entries: Array) -> Array:
	var result: Array = []
	for entry in entries: result.append(entry_data(entry) if entry != null else null)
	return result

static func command_data(command: Resource) -> Dictionary:
	return UiCommand.capture(command.target, str(command.target_path), command.action,
		command.fade_duration, command.sync_text_window_appearance, command.text_window_label)

static func block_data(block_id: String, entries: Array, bg_duration: float, commands: Array, wait := 0.0, changes: Dictionary = {}, typing := {}, shown := {}) -> Dictionary:
	var ui: Array = []
	for command in commands:
		if command != null: ui.append(command_data(command))
	var data := {"block_id": block_id, "objects": entries_data(entries),
		"bg_duration": bg_duration, "ui_commands": ui, "wait": wait, "changes": changes}
	if not typing.is_empty(): data.typing = typing
	if not shown.is_empty():
		data.shown = {}
		for i in shown: data.shown[i] = entry_data(shown[i])
	return data
