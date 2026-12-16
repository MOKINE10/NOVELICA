@tool
extends Resource

const Profile = preload("res://Runtime/Godot/Character/CharacterProfile.gd")
const DEFAULT_PATH := "res://Resources/CharacterSettings.tres"

@export_dir var asset_root_path := "res://Resources/Assets/Fg/":
	set(value):
		asset_root_path = value.trim_suffix("/") + "/"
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

static func editor_database() -> Resource:
	return for_node(EditorInterface.get_edited_scene_root()) if Engine.is_editor_hint() else project_database()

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
