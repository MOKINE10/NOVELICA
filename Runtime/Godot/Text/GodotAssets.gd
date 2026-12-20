@tool
extends RefCounted

const FOLDERS := {"Bg": "res://Resources/Assets/Bg/", "Img": "res://Resources/Assets/Image/",
	"Video": "res://Resources/Assets/Video/", "Scene": "res://Scenes/", "Font": "res://Resources/", "bg_mask": "res://Resources/"}
const TAGS := {"bg_image": "Bg", "bg_mask": "bg_mask", "image": "Img", "video": "Video", "font": "Font", "scene": "Scene"}

# Keep schema 1 scene references stable across the directory move.
const SCENE_PATHS := {
	"res://Scenes/Display/TextureDisplay.tscn": "res://Runtime/Godot/Display/TextureDisplay.tscn",
	"res://Scenes/Display/LabelDisplay.tscn": "res://Runtime/Godot/Display/LabelDisplay.tscn",
	"res://Scenes/Display/GeneralSample.tscn": "res://Resources/Assets/GeneralSample.tscn",
	"res://Examples/GeneralSample.tscn": "res://Resources/Assets/GeneralSample.tscn",
	"res://Scenes/Obj/NodeObj.tscn": "res://Runtime/Godot/Obj/NodeObj.tscn",
	"res://Scenes/Obj/NodeObjFg.tscn": "res://Runtime/Godot/Obj/NodeObjFg.tscn",
	"res://Scenes/UI/UILayer.tscn": "res://Runtime/Godot/UI/UILayer.tscn",
}

static func runtime_path(path: String) -> String:
	return SCENE_PATHS.get(path, path)

static func stored_path(path: String) -> String:
	var previous: Variant = SCENE_PATHS.find_key(path)
	return path if previous == null else previous

# Optional, local to a book import/export session. Never owns loaded resources.
var _paths := {}
var _ids := {}

func bind_asset(tag: String, asset_id: String, path: String) -> bool:
	if not FOLDERS.has(tag) or asset_id.is_empty() or asset_id == "@detail" or asset_id.begins_with("res://"):
		return false
	if not path.begins_with("res://") or "::" in path or not _allowed(tag, path): return false
	path = runtime_path(path)
	if not _paths.has(tag):
		_paths[tag] = {}
		_ids[tag] = {}
	if _paths[tag].has(asset_id): return _paths[tag][asset_id] == path
	if _ids[tag].has(path): return false
	_paths[tag][asset_id] = path
	_ids[tag][path] = asset_id
	return true

static func _allowed(tag: String, path: String) -> bool:
	return tag == "Scene" or path.simplify_path().begins_with("res://Resources/")

func resolve(ref: Dictionary) -> Dictionary:
	var tag: String = ref.tag
	var path: String = _paths.get(tag, {}).get(ref.asset_id, ref.asset_id)
	if not path.begins_with("res://"):
		path = FOLDERS[tag].path_join(path)
		# Schema 1 appends .png even for an extensionless Scene name.
		if path.get_extension().is_empty(): path += ".ogv" if tag == "Video" else ".png"
	if not _allowed(tag, path):
		return {"error": "Asset must be under Resources: " + path, "line": ref.line}
	return {"path": runtime_path(path)}

func stored(field: String, path: String, origin: String) -> Dictionary:
	if path.is_empty() or "::" in path:
		return {"source": "detail", "asset_id": "", "origin": origin}
	var tag: String = TAGS.get(field, "")
	return {"source": "id", "asset_id": _ids.get(tag, {}).get(path, stored_path(path)), "origin": origin}
