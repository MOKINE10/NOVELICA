@tool
extends RefCounted

static func capture(segment_id: String, blocks: Array) -> Dictionary:
	var result: Array = []
	for block in blocks:
		var objects: Array = []
		for entry in block.objects:
			objects.append({"label": entry.display_name, "layer": entry.layer} if entry != null else null)
		result.append({"block_id": block.block_id, "objects": objects})
	return {"segment_id": segment_id, "blocks": result}
