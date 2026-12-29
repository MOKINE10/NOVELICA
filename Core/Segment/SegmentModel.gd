@tool
extends RefCounted

const Functions = preload("res://Core/Interaction/Functions.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const AudioPlan = preload("res://Core/Audio/AudioPlan.gd")

# Logical identity and order only; assets and scene ownership stay in the adapter.
static func validate(data: Dictionary) -> String:
	if data.segment_id.strip_edges().is_empty():
		return "Segment ID is empty."
	for phase in ["on_start", "on_end"]:
		var issue := Functions.validate(data.get(phase, []))
		if not issue.is_empty(): return phase + " / " + issue
	var ids := {}
	for block in data.blocks:
		if block.block_id.strip_edges().is_empty() or ids.has(block.block_id):
			return "Block ID is empty or duplicated: %s" % block.block_id
		ids[block.block_id] = true
		var labels := {}
		var layers := {}
		for entry in block.objects:
			if entry == null:
				return "Block %s contains an empty object entry." % block.block_id
			if entry.label.strip_edges().is_empty() or labels.has(entry.label):
				return "Block %s: object labels must be nonempty and unique." % block.block_id
			if entry.layer < 0 or layers.has(entry.layer):
				return "Block %s: Layers must be nonnegative and unique." % block.block_id
			if not entry.get("skip", "").strip_edges().is_empty():
				var problem := Formula.new(entry.skip).error
				if not problem.is_empty(): return "Block %s / %s / Skip: %s" % [block.block_id, entry.label, problem]
			labels[entry.label] = true
			layers[entry.layer] = true
	for op in data.get("audio_controls", []):
		var problem := AudioPlan.validate(op, ids)
		if not problem.is_empty(): return "Segment %s: %s" % [data.segment_id, problem]
		# An argument of a Functional Segment may have no initial sound.
		if op.action == "Play" and op.asset.is_empty(): continue
		if op.action == "Play" and data.get("audio_lengths", {}).get(op.asset, 0.0) <= 0.0:
			return "Missing or empty audio file: " + op.asset
		if op.action == "Play":
			problem = AudioPlan.loop_problem(op, data.audio_lengths[op.asset])
			if not problem.is_empty(): return "Segment %s: %s" % [data.segment_id, problem]
	return ""
