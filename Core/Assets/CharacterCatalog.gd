@tool
extends RefCounted

const Formula = preload("res://Core/Interaction/Formula.gd")

const PARTS := ["base", "ex", "ac"]
const FIELDS := {"base": "base_name", "ex": "expression_name", "ac": "accessory_name"}
const CLEAR := "[clear]"

static func defaults(profile: Dictionary) -> Dictionary:
	var values := {"character_id": profile.get("character_id", "")}
	for field in FIELDS.values(): values[field] = profile.get(field, CLEAR)
	values["obj_pos_x"] = 0.0
	values["obj_pos_y"] = profile.get("obj_pos_y", 0.0)
	values["obj_scale"] = profile.get("obj_scale", 1.0)
	values["obj_rotation"] = profile.get("obj_rotation", 0.0)
	return values

static func labels(rows: Array) -> Array:
	var result := [CLEAR]
	for row in rows:
		if row == null: continue
		var label: String = row.get("label_name", "")
		if not label.is_empty() and not result.has(label): result.append(label)
	return result

static var _formulas := {}

static func _formula(condition: String) -> Formula:
	if not _formulas.has(condition): _formulas[condition] = Formula.new(condition)
	return _formulas[condition]

static func condition_error(condition: String) -> String:
	return "" if condition.strip_edges().is_empty() else _formula(condition).error

# The index is valid for this profile snapshot only. The host owns the actual
# material, including an explicitly empty one on the first matching row.
# Conditions read the variables as those of Routes do. A broken one never matches.
static func material_index(rows: Array, label: String, variables := {}) -> int:
	if label == CLEAR or label.is_empty(): return -1
	for index in rows.size():
		var row: Variant = rows[index]
		if row == null or row.get("label_name", "") != label: continue
		var condition: String = row.get("condition", "")
		if condition.strip_edges().is_empty() or _formula(condition).matches(variables): return index
	return -1

# The variables which decide between the rows of the selected labels.
static func names(rows: Dictionary, selection: Dictionary) -> Array:
	var result := []
	for part in PARTS:
		for row in rows.get(part, []):
			if row != null and row.get("label_name", "") == selection[FIELDS[part]] and not row.get("condition", "").strip_edges().is_empty(): result.append_array(_formula(row.condition).names())
	return result

static func layers(rows: Dictionary, selection: Dictionary, variables := {}) -> Dictionary:
	var indices := {}
	for part in PARTS:
		indices[part] = material_index(rows.get(part, []), selection[FIELDS[part]], variables)
	return indices

static func entry_error(entry: Dictionary, profile: Dictionary) -> String:
	if entry.kind != "character" or entry.character_id.is_empty(): return ""
	if profile.is_empty(): return "Unknown Character ID: " + entry.character_id
	for part in PARTS:
		var label: String = entry[FIELDS[part]]
		if label not in profile[part]: return "Unknown material label: " + label
	return ""

# Editing may temporarily leave incomplete rows or duplicate IDs. Only import
# rejects them. The first profile with each ID wins in editor previews.
static func build(profiles: Array, strict := true) -> Dictionary:
	var characters := {}
	for profile in profiles:
		if profile == null:
			if strict: return {"error": "Invalid or duplicate Character ID."}
			continue
		if not profile is Dictionary: return {"error": "Invalid character database."}
		for key in ["character_id", "character_name", "asset_folder", "base_name", "expression_name", "accessory_name"]:
			if not profile.get(key, "") is String: return {"error": "Invalid property type: " + key}
		for key in ["obj_pos_y", "obj_scale", "obj_rotation"]:
			if typeof(profile.get(key, 0)) not in [TYPE_FLOAT, TYPE_INT]: return {"error": "Invalid property type: " + key}
		var id: String = profile.get("character_id", "")
		if strict and (id.is_empty() or characters.has(id)):
			return {"error": "Invalid or duplicate Character ID."}
		if characters.has(id): continue
		var character := {"defaults": defaults(profile), "rows": {}, "character_name": profile.get("character_name", "")}
		for part in PARTS:
			var rows: Variant = profile.get(part, [])
			if not rows is Array: return {"error": "Expected array: " + part}
			var choices := []
			for row in rows:
				if row == null:
					if strict: return {"error": "Empty material label: " + id}
					choices.append(null)
					continue
				if not row is Dictionary: return {"error": "Invalid array item: " + part}
				for key in ["label_name", "condition", "material"]:
					if not row.get(key, "") is String: return {"error": "Invalid property type: " + key}
				if strict and row.get("label_name", "").is_empty(): return {"error": "Empty material label: " + id}
				choices.append({"label_name": row.get("label_name", ""), "condition": row.get("condition", "")})
			character.rows[part] = choices
			character[part] = labels(choices)
		characters[id] = character
	return {"characters": characters}
