@tool
extends RefCounted

const Plan = preload("res://Core/Audio/AudioPlan.gd")
const State = preload("res://Core/Audio/AudioState.gd")
const Session = preload("res://Runtime/Godot/Audio/AudioSession.gd")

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
	var state := State.new()
	for segment in segments:
		if resets.has(plans.size()):
			bg = null
			entries = []
			initial = {}
		var plan := capture(segment, bg, entries, initial, serial)
		plans.append(plan)
		state.start(plan)
		state.advance_to(plan.duration)
		initial = state.persistent_tracks()
		serial = state.serial
		var blocks: Array = segment.get_blocks()
		if not blocks.is_empty():
			bg = blocks.back().bg_image
			entries = blocks.back().objects
	return plans
