@tool
extends RefCounted

const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
const Playback = preload("res://Core/Block/BlockPlayback.gd")
var entry_durations: Array[float] = []
var bg_duration := 0.0
var hold_start := 0.0
var duration := 0.0
var gaps: Array[Vector2] = []

# Convert the running Core snapshot or evaluate an editor preview (including drag).
func _init(entries: Array, bg_seconds: float, commands: Array, tail: float, changes: Dictionary = {}, clock: Playback = null, typing := {}) -> void:
	if clock == null:
		clock = Playback.new()
		clock.start(CoreData.block_data("", entries, bg_seconds, commands, tail, changes, typing))
	bg_duration = bg_seconds
	hold_start = clock.hold_start
	duration = clock.duration
	entry_durations.assign(clock.entry_durations)
	for gap in clock.gaps:
		gaps.append(Vector2(gap[0], gap[1]))
