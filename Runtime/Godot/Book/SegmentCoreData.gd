@tool
extends RefCounted

const AudioSession = preload("res://Runtime/Godot/Audio/AudioSession.gd")

static func for_segment(segment: Node) -> Dictionary:
	var data := capture(segment.segment_id, segment.get_blocks(), segment.audio_controls)
	for key in ["on_start", "on_end"]:
		if not segment.get(key).is_empty(): data[key] = segment.get(key).duplicate(true)
	if segment.advance_mode == "Click": data.click = true
	return data

static func capture(segment_id: String, blocks: Array, operations: Array = []) -> Dictionary:
	var result: Array = []
	for block in blocks:
		var objects: Array = []
		for entry in block.objects:
			var object: Variant = {"label": entry.display_name, "layer": entry.layer} if entry != null else null
			if entry != null and entry.kind == "video" and (entry.video != null or entry.skip == "Condition"):
				object.skip = {"On": "true", "Condition": entry.skip_condition}.get(entry.skip, "")
			objects.append(object)
		var item := {"block_id": block.block_id, "objects": objects}
		# Videos bring their own sound and picture, which play at the authored speed.
		if block.objects.any(func(entry): return entry != null and entry.kind == "video" and entry.video != null):
			item.fixed_speed = true
		if block.waits_for_click(): item.hold = true
		if block.reads_by_click(): item.read = true
		result.append(item)
	var data := {"segment_id": segment_id, "blocks": result}
	if not operations.is_empty():
		data.audio_controls = operations
		data.audio_lengths = AudioSession.lengths(operations)
	return data
