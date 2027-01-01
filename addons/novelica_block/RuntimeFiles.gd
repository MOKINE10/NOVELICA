@tool
extends EditorExportPlugin
# JSON opened by path has no scene dependency. Add it even when a preset
# excludes the author's script directory, and skip the ordinary copy.
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Style = preload("res://Core/UI/UiStyle.gd")
var _added := {}

func _get_name() -> String:
	return "NovelicaRuntimeFiles"

func _export_begin(_features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
	_added.clear()
	_add_ui("res://Assets/UI")
	_add_styles(Paths.DEFAULT_ROOT)
	if Paths.root() != Paths.DEFAULT_ROOT:
		_add_styles(Paths.root())

func _add_ui(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder) or FileAccess.file_exists(folder.path_join(".gdignore")): return
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".json"): _include(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and not DirAccess.open(folder).is_link(child):
			_add_ui(folder.path_join(child))

func _add_styles(root: String) -> void:
	if not root.begins_with("res://") or not DirAccess.dir_exists_absolute(root): return
	for book in DirAccess.get_directories_at(root):
		var path := root.path_join(book).path_join(Style.PATH)
		if not book.begins_with(".") and FileAccess.file_exists(path): _include(path)

func _include(path: String) -> void:
	if _added.has(path): return
	var bytes := FileAccess.get_file_as_bytes(path)
	if FileAccess.get_open_error() != OK:
		push_error("Cannot read NOVELICA runtime file: " + path)
		return
	add_file(path, bytes, false)
	_added[path] = true

func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if _added.has(path):
		skip()

func _export_end() -> void:
	_added.clear()
