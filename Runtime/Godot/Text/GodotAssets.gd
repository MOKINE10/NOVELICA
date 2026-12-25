@tool
extends RefCounted
# Works keep the place of an asset as seen from the Assets folder, for example
# Bg/genkan.png. Inside Godot the same asset is res://Assets/Bg/genkan.png.

const ROOT := "res://Assets/"
const FOLDERS := {"Bg": ROOT + "Bg/", "Img": ROOT + "Img/", "Video": ROOT + "Video/",
	"Scene": "res://Scenes/", "Font": ROOT + "Font/", "bg_mask": ROOT}
const TAGS := {"bg_image": "Bg", "bg_mask": "bg_mask", "image": "Img", "video": "Video", "font": "Font", "scene": "Scene"}
# Settings which hold a place as text.
const PATH_FIELDS := ["asset_root_path", "asset_folder", "material"]

# Where assets were before the Assets folder. Older works still say so.
const FORMER_ROOT := "res://Resources/"
const FORMER_FOLDERS := ["", "Font/", "Others/", "UI/"]

# Keep schema 1 scene references stable across the directory move.
const SCENE_PATHS := {
	"res://Scenes/Display/TextureDisplay.tscn": "res://Runtime/Godot/Display/TextureDisplay.tscn",
	"res://Scenes/Display/LabelDisplay.tscn": "res://Runtime/Godot/Display/LabelDisplay.tscn",
	"res://Scenes/Display/GeneralSample.tscn": "res://Examples/GeneralSample.tscn",
	"res://Resources/Assets/GeneralSample.tscn": "res://Examples/GeneralSample.tscn",
	"res://Scenes/Obj/NodeObj.tscn": "res://Runtime/Godot/Obj/NodeObj.tscn",
	"res://Scenes/Obj/NodeObjFg.tscn": "res://Runtime/Godot/Obj/NodeObjFg.tscn",
	"res://Scenes/UI/UILayer.tscn": "res://Runtime/Godot/UI/UILayer.tscn",
	"res://Resources/CharacterSettings.tres": "res://Runtime/Godot/Character/CharacterSettings.tres",
}

static func _exists(path: String) -> bool:
	return ResourceLoader.exists(path) or DirAccess.dir_exists_absolute(path)

# From any place in the files of a work to the one in this project.
static func runtime_path(path: String) -> String:
	if path.is_empty(): return path
	return current_path(path) if path.contains("://") else ROOT + path

# For a setting inside Godot. Only a former place changes.
static func current_path(path: String) -> String:
	if SCENE_PATHS.has(path): return SCENE_PATHS[path]
	if not path.begins_with(FORMER_ROOT) or _exists(path): return path
	var rest := path.trim_prefix(FORMER_ROOT).replace("Assets/BasicImages/", "Assets/Img/").replace("Assets/Image/", "Assets/Img/")
	for folder in FORMER_FOLDERS:
		var moved: String = ROOT + (rest.trim_prefix("Assets/") if folder.is_empty() else folder + rest)
		if _exists(moved): return moved
	return path

# The place as works keep it. Only what belongs to Godot keeps a full path.
static func stored_path(path: String) -> String:
	path = runtime_path(path)
	if path.begins_with(ROOT) and path != ROOT: return path.trim_prefix(ROOT)
	var previous: Variant = SCENE_PATHS.find_key(path)
	return path if previous == null else previous

# Stored settings with the places in them brought up to date.
static func updated(value: Variant) -> Variant:
	if value is Array: return value.map(updated)
	if not value is Dictionary: return value
	var result := {}
	for key in value: result[key] = updated(value[key])
	if result.get("$type") is String and result["$type"] == "Asset" and result.get("path") is String: result.path = stored_path(result.path)
	return result

# Optional, local to a book import/export session. Never owns loaded resources.
var _paths := {}
var _ids := {}

func bind_asset(tag: String, asset_id: String, path: String) -> bool:
	if not FOLDERS.has(tag) or asset_id.is_empty() or asset_id == "@detail" or asset_id.begins_with("res://"):
		return false
	if not path.begins_with("res://") or "::" in path: return false
	path = runtime_path(path)
	if not _allowed(tag, path): return false
	if not _paths.has(tag):
		_paths[tag] = {}
		_ids[tag] = {}
	if _paths[tag].has(asset_id): return _paths[tag][asset_id] == path
	if _ids[tag].has(path): return false
	_paths[tag][asset_id] = path
	_ids[tag][path] = asset_id
	return true

# A project which still has the former folder can go on using it.
static func _allowed(tag: String, path: String) -> bool:
	var place := path.simplify_path()
	return tag == "Scene" or place.begins_with(ROOT) or place.begins_with(FORMER_ROOT)

func resolve(ref: Dictionary) -> Dictionary:
	var tag: String = ref.tag
	var path: String = _paths.get(tag, {}).get(ref.asset_id, ref.asset_id)
	if not path.begins_with("res://"):
		# Schema 1 appends .png even for an extensionless Scene name.
		if path.get_extension().is_empty(): path += ".ogv" if tag == "Video" else ".png"
		path = _find(tag, path)
	if not _allowed(tag, path):
		return {"error": "Asset must be under Assets: " + path, "line": ref.line}
	return {"path": runtime_path(path)}

# Bg/genkan.png is a place in Assets, genkan.png a short name in the folder of the tag.
static func _find(tag: String, path: String) -> String:
	var short: String = FOLDERS[tag].path_join(path)
	if tag == "Scene": return short
	if path.contains("/") and (ResourceLoader.exists(ROOT + path) or DirAccess.dir_exists_absolute(ROOT + path.get_slice("/", 0))) and not ResourceLoader.exists(short):
		return ROOT + path
	if tag in ["Font", "bg_mask"] and not ResourceLoader.exists(short):
		# These short names used to start at the former folder.
		var former := runtime_path(FORMER_ROOT + path)
		if ResourceLoader.exists(former): return former
	return short

func stored(field: String, path: String, origin: String) -> Dictionary:
	if path.is_empty() or "::" in path:
		return {"source": "detail", "asset_id": "", "origin": origin}
	var tag: String = TAGS.get(field, "")
	return {"source": "id", "asset_id": _ids.get(tag, {}).get(path, stored_path(path)), "origin": origin}
