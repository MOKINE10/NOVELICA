@tool
class_name NovelicaGroup
extends "res://Runtime/Godot/Book/Branch.gd"

var _numbering := false
var _has_label := false

## Optional text after the automatic Group number.
@export var label := "":
	get:
		# Legacy scenes may be exported before entering the SceneTree.
		return label if _has_label else label_from_name(name)
	set(value):
		_has_label = true
		label = value.strip_edges().validate_node_name()
		_changed()

func _ready() -> void:
	super._ready()
	if not _has_label:
		label = label_from_name(name)
	if not renamed.is_connected(_on_renamed): renamed.connect(_on_renamed)

static func label_from_name(value: String) -> String:
	var prefix := value.get_slice(" ", 0)
	if value == "Group" or value.begins_with("@"): return ""
	if prefix.begins_with("Group") and prefix.substr(5).is_valid_int():
		return value.substr(prefix.length()).strip_edges()
	return value

func _on_renamed() -> void:
	if not _numbering: label = label_from_name(name)

func set_numbered_name(value: String) -> void:
	_numbering = true
	name = value
	_numbering = false

@export_enum("Average", "Random", "Fixed") var seek_length_mode := "Average":
	set(value):
		seek_length_mode = value
		_changed()
@export_range(1, 100, 1, "or_greater") var fixed_length := 1:
	set(value):
		fixed_length = value
		_changed()

@export_group("Audio on Exit")
## Seconds to fade the playing track. Zero stops immediately.
@export_range(0, 10, 0.1, "or_greater", "suffix:s") var bgm_fade_out := 2.0:
	set(value):
		bgm_fade_out = maxf(0.0, value)
		_changed()
@export_range(0, 10, 0.1, "or_greater", "suffix:s") var ambient_fade_out := 2.0:
	set(value):
		ambient_fade_out = maxf(0.0, value)
		_changed()

func branch_kind() -> String:
	return "group"
