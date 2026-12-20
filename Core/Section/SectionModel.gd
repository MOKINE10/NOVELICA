@tool
extends RefCounted

const SegmentModel = preload("res://Core/Segment/SegmentModel.gd")

static func validate(data: Dictionary) -> String:
	# Section identity/routing is still validated by Book, as before extraction.
	if not data.get("route_error", "").is_empty(): return data.route_error
	var ids := {}
	var block_ids := {}
	for segment in data.segments:
		if ids.has(segment.segment_id): return "Duplicate Segment ID: " + segment.segment_id
		ids[segment.segment_id] = true
		var error := SegmentModel.validate(segment)
		if not error.is_empty(): return error
		for block in segment.blocks:
			if block_ids.has(block.block_id): return "Duplicate Block ID: " + block.block_id
			block_ids[block.block_id] = true
	return ""

# Both character previews and background inheritance use the last authored
# Block, skipping empty Segments but never skipping a Block with empty content.
static func preceding_block(counts: Array, index: int) -> Dictionary:
	for i in range(index - 1, -1, -1):
		if counts[i] > 0: return {"segment_index": i, "block_index": counts[i] - 1}
	return {"segment_index": -1, "block_index": -1}

static func background_before(data: Dictionary, index: int) -> Dictionary:
	var result := preceding_block(data.segments.map(func(segment): return segment.blocks.size()), index)
	if result.segment_index < data.get("head", 0): return {"segment_index": -1, "block_index": -1}
	return result
