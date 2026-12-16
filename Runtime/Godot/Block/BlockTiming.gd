@tool
extends RefCounted

const Transition = preload("res://Runtime/Godot/Block/CharacterTransition.gd")
var entry_durations: Array[float] = []
var bg_duration := 0.0
var hold_start := 0.0
var duration := 0.0
# Start and end of idle spans, in Block seconds. The final hold has its own row.
var gaps: Array[Vector2] = []

func _init(entries: Array, bg_seconds: float, commands: Array, tail: float, changes: Dictionary = {}) -> void:
	bg_duration = bg_seconds
	hold_start = bg_duration
	var spans: Array[Vector2] = []
	for i in entries.size():
		var entry = entries[i]
		var span: float = entry.animation_duration() if entry != null else 0.0
		if changes.has(i):
			span = maxf(span, Transition.DURATION)
		entry_durations.append(span)
		if entry == null: continue
		var end: float = entry.offset + span
		hold_start = maxf(hold_start, end)
		spans.append(Vector2(entry.offset, end))
	for command in commands:
		if command == null: continue
		var at: float = command.start_time(entries)
		if at < 0.0: continue
		var end: float = at + command.duration()
		hold_start = maxf(hold_start, end)
		spans.append(Vector2(at, end))
	duration = hold_start + tail

	# Merge overlapping effects so an idle row alone never creates a gap.
	spans.sort()
	var covered := bg_duration
	for span in spans:
		if span.x > covered + 0.000001:
			gaps.append(Vector2(covered, span.x))
		covered = maxf(covered, span.y)
