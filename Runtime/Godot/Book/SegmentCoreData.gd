@tool
extends RefCounted

const AudioSession = preload("res://Runtime/Godot/Audio/AudioSession.gd")

static func for_segment(segment: Node) -> Dictionary:
	var data := capture(segment.segment_id, segment.get_blocks(), segment.audio_controls)
	for key in ["on_start", "on_end"]:
		if not segment.get(key).is_empty(): data[key] = segment.get(key).duplicate(true)
	return data

static func capture(segment_id: String, blocks: Array, operations: Array = []) -> Dictionary:
	var result: Array = []
	for block in blocks:
		var objects: Array = []
		for entry in block.objects:
			objects.append({"label": entry.display_name, "layer": entry.layer} if entry != null else null)
		result.append({"block_id": block.block_id, "objects": objects})
	var data := {"segment_id": segment_id, "blocks": result}
	if not operations.is_empty():
		data.audio_controls = operations
		data.audio_lengths = AudioSession.lengths(operations)
	return data
