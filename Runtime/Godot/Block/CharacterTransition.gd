@tool
extends RefCounted

const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Transition = preload("res://Core/Block/CharacterTransition.gd")
const Catalog = preload("res://Core/Assets/CharacterCatalog.gd")
const DURATION := Transition.DURATION
# Meta of a shown entry: {part: path}, as its conditions were when it began.
const PICTURES := &"pictures"

# The host resolves aliases to the same material identity. No texture is loaded.
static func capture(entries: Array, database: Resource, variables := {}) -> Array:
	var result := []
	for entry in entries:
		if entry == null or entry.kind != "character":
			result.append(null)
			continue
		var pose := []
		for key in Entry.TRANSFORM_PROPERTIES: pose.append(entry.get(key))
		var profile: Resource = database.find_character(entry.character_id) if database != null else null
		var materials: Array = [entry.asset_root_path] if database == null else []
		for part in Catalog.PARTS:
			var key: String = Catalog.FIELDS[part]
			if profile == null: materials.append(entry.get(key))
			elif entry.has_meta(PICTURES): materials.append(entry.get_meta(PICTURES)[part])
			else: materials.append(profile.resolve_material(part, entry.get(key), variables))
		result.append({"label": entry.display_name, "character_id": entry.character_id,
			"fade_enabled": entry.fade_enabled, "fade_in": entry.fade_in, "pose": pose, "materials": materials})
	return result

static func changes(entries: Array, previous: Array, database: Resource, variables := {}) -> Dictionary:
	if previous.is_empty(): return {}
	return Transition.changes(capture(entries, database, variables), capture(previous, database, variables))
