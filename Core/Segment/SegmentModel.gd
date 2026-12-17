@tool
extends RefCounted

# Logical identity and order only; assets and scene ownership stay in the adapter.
static func validate(data: Dictionary) -> String:
	if data.segment_id.strip_edges().is_empty():
		return "Segment ID is empty."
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
			labels[entry.label] = true
			layers[entry.layer] = true
	return ""
