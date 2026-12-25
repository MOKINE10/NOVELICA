@tool
extends Resource

const Catalog = preload("res://Core/Assets/CharacterCatalog.gd")
const Profile = preload("res://Runtime/Godot/Character/CharacterProfile.gd")
const DEFAULT_PATH := "res://Runtime/Godot/Character/CharacterSettings.tres"
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")

@export_dir var asset_root_path := "res://Assets/Fg/":
	set(value):
		asset_root_path = GodotAssets.current_path(value).trim_suffix("/") + "/"
		emit_changed()
@export var characters: Array[Profile] = []:
	set(value):
		characters = value
		_refresh_profiles()

var _connected_profiles: Array[Resource] = []

static func project_database() -> Resource:
	return load(DEFAULT_PATH) if ResourceLoader.exists(DEFAULT_PATH) else null

static func for_node(node: Node) -> Resource:
	var current := node
	while current != null:
		if current.has_method("get_character_database"): return current.get_character_database()
		current = current.get_parent()
	return project_database()

# An exported game does not know the name EditorInterface and would reject the script.
static func editor_database() -> Resource:
	return for_node(Engine.get_singleton(&"EditorInterface").get_edited_scene_root()) if Engine.is_editor_hint() else project_database()

func _refresh_profiles() -> void:
	for profile in _connected_profiles:
		if profile.changed.is_connected(_on_profile_changed):
			profile.changed.disconnect(_on_profile_changed)
	_connected_profiles.clear()
	for profile in characters:
		if profile != null and not _connected_profiles.has(profile):
			_connected_profiles.append(profile)
			profile.changed.connect(_on_profile_changed)
	emit_changed()

func _on_profile_changed() -> void:
	emit_changed()

func core_catalog(strict := false) -> Dictionary:
	var profiles := []
	for profile in characters:
		profiles.append(profile.core_data() if profile != null else null)
	return Catalog.build(profiles, strict)

# Import checks every assigned resource, including currently inactive choices.
func material_paths() -> Array:
	var paths := {}
	for profile in characters:
		if profile == null: continue
		for part in Catalog.PARTS:
			for row in profile.get(part):
				if row != null and not row.material.is_empty(): paths[row.material] = true
	return paths.keys()

func find_character(id: String) -> Resource:
	for profile in characters:
		if profile != null and profile.character_id == id:
			return profile
	return null

## Auto-register folders and PNG basenames. Existing records remain authoritative.
func scanned_characters() -> Array[Profile]:
	var result: Array[Profile] = []
	result.assign(characters)
	var directory := DirAccess.open(asset_root_path)
	if directory == null:
		return result
	for folder in directory.get_directories():
		if folder.begins_with(".") or find_character(folder) != null:
			continue
		var profile := Profile.new()
		profile.character_id = folder
		profile.character_name = folder
		profile.asset_folder = asset_root_path.path_join(folder)
		for part in Profile.PARTS:
			profile.set(part, profile.scanned_rows(part))
		if not profile.base.is_empty():
			profile.base_name = profile.base[0].label_name
		result.append(profile)
	return result
