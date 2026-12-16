@tool
extends RefCounted

# Keep schema 1 scene references stable across the directory move.
const SCENE_PATHS := {
	"res://Scenes/Display/TextureDisplay.tscn": "res://Runtime/Godot/Display/TextureDisplay.tscn",
	"res://Scenes/Display/LabelDisplay.tscn": "res://Runtime/Godot/Display/LabelDisplay.tscn",
	"res://Scenes/Display/GeneralSample.tscn": "res://Examples/GeneralSample.tscn",
	"res://Scenes/Obj/NodeObj.tscn": "res://Runtime/Godot/Obj/NodeObj.tscn",
	"res://Scenes/Obj/NodeObjFg.tscn": "res://Runtime/Godot/Obj/NodeObjFg.tscn",
	"res://Scenes/UI/UILayer.tscn": "res://Runtime/Godot/UI/UILayer.tscn",
}

static func runtime_path(path: String) -> String:
	return SCENE_PATHS.get(path, path)

static func stored_path(path: String) -> String:
	var previous: Variant = SCENE_PATHS.find_key(path)
	return path if previous == null else previous
