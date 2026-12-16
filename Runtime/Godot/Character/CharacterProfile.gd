@tool
extends Resource

const MaterialRow = preload("res://Runtime/Godot/Character/CharacterMaterial.gd")
const PARTS := ["base", "ex", "ac"]

## Stable key used by Block entries. Display names can be changed independently.
@export var character_id := "":
	set(value):
		character_id = value
		emit_changed()
@export var character_name := "":
	set(value):
		character_name = value
		emit_changed()
@export_dir var asset_folder := "":
	set(value):
		asset_folder = value
		emit_changed()

@export_group("Defaults")
@export_range(0, 5, 0.01, "or_greater") var obj_scale := 1.0:
	set(value):
		obj_scale = value
		emit_changed()
@export_range(-180, 180, 1) var obj_rotation := 0.0:
	set(value):
		obj_rotation = value
		emit_changed()
@export_range(-500, 500, 1) var obj_pos_y := 0.0:
	set(value):
		obj_pos_y = value
		emit_changed()
@export var base_name := "[clear]":
	set(value):
		base_name = value
		emit_changed()
@export var expression_name := "[clear]":
	set(value):
		expression_name = value
		emit_changed()
@export var accessory_name := "[clear]":
	set(value):
		accessory_name = value
		emit_changed()

@export_group("Materials")
@export var base: Array[MaterialRow] = []:
	set(value):
		base = value
		_refresh_rows()
@export var ex: Array[MaterialRow] = []:
	set(value):
		ex = value
		_refresh_rows()
@export var ac: Array[MaterialRow] = []:
	set(value):
		ac = value
		_refresh_rows()

var _connected_rows: Array[Resource] = []

func _refresh_rows() -> void:
	for row in _connected_rows:
		if row.changed.is_connected(_on_row_changed):
			row.changed.disconnect(_on_row_changed)
	_connected_rows.clear()
	for part in PARTS:
		for row in get(part):
			if row != null and not _connected_rows.has(row):
				_connected_rows.append(row)
				row.changed.connect(_on_row_changed)
	emit_changed()

func _on_row_changed() -> void:
	emit_changed()

func labels(part: String) -> PackedStringArray:
	var result := PackedStringArray(["[clear]"])
	if part not in PARTS:
		return result
	for row in get(part):
		if row != null and not row.label_name.is_empty() and not result.has(row.label_name):
			result.append(row.label_name)
	return result

func resolve_material(part: String, label_name: String) -> String:
	if part not in PARTS or label_name == "[clear]" or label_name.is_empty():
		return ""
	for row in get(part):
		if row == null or row.label_name != label_name:
			continue
		# Condition syntax and game state are intentionally not defined yet.
		# Never execute the stored string. Only unconditional rows are eligible.
		if row.condition.strip_edges().is_empty():
			return row.material
	return ""

func default_properties() -> Dictionary:
	return {"character_id": character_id, "base_name": base_name,
		"expression_name": expression_name, "accessory_name": accessory_name,
		"obj_pos_x": 0.0, "obj_pos_y": obj_pos_y, "obj_scale": obj_scale, "obj_rotation": obj_rotation}

## Returns new arrays; never overwrites labels, conditions, order or existing defaults.
func scanned_rows(part: String) -> Array[MaterialRow]:
	var result: Array[MaterialRow] = []
	result.assign(get(part))
	var known := {}
	for row in result:
		if row != null:
			known[row.material] = true
	var folder := asset_folder.path_join(part)
	var directory := DirAccess.open(folder)
	if directory == null:
		return result
	var files := Array(directory.get_files())
	files.sort_custom(func(a: String, b: String): return a.naturalnocasecmp_to(b) < 0)
	for file: String in files:
		if file.begins_with(".") or not file.ends_with(".png"):
			continue
		var path := folder.path_join(file)
		if known.has(path):
			continue
		var row := MaterialRow.new()
		row.label_name = file.get_basename()
		row.material = path
		result.append(row)
	return result
