@tool
extends RefCounted

const KINDS := {"Bg": "texture", "Img": "texture", "bg_mask": "texture", "Font": "font", "Scene": "scene", "Video": "video"}

# IDs are opaque and scoped by tag. Even a schema 1 path is just a token here.
static func from_tag(tag: String, asset_id: String, line: int, detail: Variant = null) -> Dictionary:
	if not KINDS.has(tag): return {"error": "Unknown asset tag: " + tag, "line": line}
	var ref := {"tag": tag, "line": line, "kind": KINDS[tag], "source": "id", "asset_id": asset_id}
	if asset_id.is_empty():
		ref.source = "empty"
	elif asset_id == "@detail":
		if detail == null:
			return {"error": "@detail requires an existing asset in Blocks.json.", "line": line}
		ref.source = "detail"
		ref.asset_id = detail.asset_id
	return ref

static func type_error(ref: Dictionary, actual: String) -> String:
	if ref.kind == actual: return ""
	match ref.tag:
		"Bg": return "Bg requires a texture."
		"bg_mask": return "Bg Mask requires a texture."
	return "Wrong asset type for " + ref.tag
