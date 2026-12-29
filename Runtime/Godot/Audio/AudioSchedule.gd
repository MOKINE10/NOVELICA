@tool
extends RefCounted

const Steps = preload("res://Core/Interaction/Functions.gd")
const Plan = preload("res://Core/Audio/AudioPlan.gd")
const State = preload("res://Core/Audio/AudioState.gd")
const Session = preload("res://Runtime/Godot/Audio/AudioSession.gd")
const Cover = preload("res://Runtime/Godot/Book/Cover.gd")

# Capture timing with the same inherited Bg, poses, UI and waits as Block.play.
static func capture(segment: Node, bg: Texture2D, entries: Array, initial: Dictionary, serial: int) -> Dictionary:
	var blocks := []
	for block in segment.get_blocks():
		var timing = block.sequence_timing(bg, entries)
		blocks.append({"id": block.block_id, "hold_start": timing.hold_start, "wait": block.playback_wait()})
		if block.waits_for_click(): blocks.back().click = true
		bg = block.bg_image
		entries = block.objects
	return Plan.build(blocks, segment.audio_controls, Session.lengths(segment.audio_controls), initial, serial)

# Reconstruct the head without instantiating skipped scenes or playing their sounds.
static func section_plans(segments: Array, bg: Texture2D, entries: Array, initial: Dictionary, serial: int, resets := {}) -> Array:
	var plans := []
	for segment in segments:
		if resets.has(plans.size()):
			bg = null
			entries = []
			initial = {}
		var at := {"bg": bg, "entries": entries, "initial": initial, "serial": serial}
		# Simulation starts from this route's entry, never a previous route's live clock.
		var state := State.new()
		state.tracks = initial.duplicate(true)
		state.serial = serial
		plans.append(_whole(segment, at, state))
		bg = at.bg
		entries = at.entries
		initial = at.initial
		serial = at.serial
	return plans

# The Segment with those which it calls. The plans of these are kept as "calls".
static func _whole(segment: Node, at: Dictionary, state: State) -> Dictionary:
	var calls := {}
	# The first Block starts after On Start. Seeking to the Segment must still
	# allow a wait before its Stop, with the incoming music audible.
	var entry := {"initial": at.initial, "serial": at.serial, "events": [], "duration": 0.0}
	var prepare: bool = segment.on_start.any(func(op): return op is Dictionary and op.get("action") in Steps.MUSIC_STOPS)
	prepare = prepare or at.initial.values().any(func(track): return track.has("function_stop"))
	_steps(segment, "on_start", at, state, calls)
	var plan := capture(segment, at.bg, at.entries, at.initial, at.serial)
	if prepare: plan.function_entry = entry
	state.start(plan)
	state.advance_to(plan.duration)
	at.initial = state.persistent_tracks()
	at.serial = state.serial
	var blocks: Array = segment.get_blocks()
	if not blocks.is_empty():
		at.bg = blocks.back().bg_image
		at.entries = blocks.back().objects
	_steps(segment, "on_end", at, state, calls)
	if not calls.is_empty(): plan.calls = calls
	return plan

static func _steps(segment: Node, key: String, at: Dictionary, state: State, calls: Dictionary) -> void:
	for step in segment.get(key):
		if not step is Dictionary: continue
		if step.get("action") == "Fade": at.merge({"bg": Cover.target(step, at.bg), "entries": []}, true)
		if step.get("action") in Steps.MUSIC_STOPS:
			if Steps.validate([step]).is_empty():
				state.stop_music(step)
				state.advance_functions(state.stop_wait(step))
			at.initial = state.persistent_tracks()
		elif step.get("action") in ["Fade", "Wait Timer"]:
			var seconds: Variant = step.get("duration" if step.action == "Fade" else "seconds")
			if (seconds is float or seconds is int) and state.advance_functions(seconds):
				at.initial = state.persistent_tracks()
		elif step.get("action") == "Call Segment":
			var other: Node = segment.called(step)
			if other != null: calls[step.call_id] = _whole(other, at, state)
