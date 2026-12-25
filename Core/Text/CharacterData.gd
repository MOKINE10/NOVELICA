@tool
extends RefCounted

const Catalog = preload("res://Core/Assets/CharacterCatalog.gd")
# The name of each type, and the one in older works.
const DATABASE := ["CharacterDatabase", "res://Character/CharacterDatabase.gd"]
const PROFILE := ["CharacterProfile", "res://Character/CharacterProfile.gd"]
const ROW := ["CharacterMaterial", "res://Character/CharacterMaterial.gd"]

# Read schema 1 data records as values. External .tres references require a
# host snapshot instead. Never instantiate a script named in the document.
static func parse(data: Variant) -> Dictionary:
	if data == null: return Catalog.build([])
	if _external(data): return {"external": true}
	var database: Variant = _properties(data, DATABASE)
	if database == null: return {"error": "Invalid character database."}
	var records: Variant = database.get("characters", [])
	if not records is Array: return {"error": "Expected array: characters"}
	var profiles := []
	for record in records:
		if _external(record): return {"external": true}
		if record == null:
			profiles.append(null)
			continue
		var fields: Variant = _properties(record, PROFILE)
		if fields == null: return {"error": "Invalid array item: characters"}
		var profile: Dictionary = fields.duplicate()
		for part in Catalog.PARTS:
			var records_for_part: Variant = fields.get(part, [])
			if not records_for_part is Array: return {"error": "Expected array: " + part}
			var rows := []
			for item in records_for_part:
				if _external(item): return {"external": true}
				var row: Variant = _properties(item, ROW)
				if row == null and item != null: return {"error": "Invalid array item: " + part}
				rows.append(row)
			profile[part] = rows
		profiles.append(profile)
	return Catalog.build(profiles)

static func _external(record: Variant) -> bool:
	return record is Dictionary and record.get("$type") == "Asset"

static func _properties(record: Variant, names: Array) -> Variant:
	if not record is Dictionary or record.get("$type") != "DataResource" or record.get("script") not in names: return null
	var fields: Variant = record.get("properties", {})
	return fields if fields is Dictionary else null
