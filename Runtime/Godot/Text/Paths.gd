@tool
extends RefCounted
const SETTING := "novelica/text/script_root"
const DEFAULT_ROOT := "res://Assets/Books"
const ASSETS := "res://Assets/"
const UI_FILE := "UI.tscn"

static func register() -> void:
	if not ProjectSettings.has_setting(SETTING): ProjectSettings.set_setting(SETTING, DEFAULT_ROOT)
	ProjectSettings.set_initial_value(SETTING, DEFAULT_ROOT)
	ProjectSettings.add_property_info({"name":SETTING,"type":TYPE_STRING,"hint":PROPERTY_HINT_DIR,"hint_string":""})

static func root() -> String:
	return str(ProjectSettings.get_setting(SETTING, DEFAULT_ROOT)).trim_suffix("/")

# UI.tscn is a Godot scene, so it stays outside Assets: Assets/Books/Name has
# its UI in Books/Name. A Book kept elsewhere has all its files in one folder.
static func ui_folder(folder: String) -> String:
	return "res://" + folder.trim_prefix(ASSETS) if folder.begins_with(ASSETS) else folder

static func file_path(folder: String, file: String) -> String:
	return (ui_folder(folder) if file == UI_FILE else folder).path_join(file)

static func book_name(book: Node) -> String:
	var folder: String=book.text_subdirectory
	if folder.is_empty() and not book.text_data_directory.is_empty(): folder=book.text_data_directory.trim_suffix("/").get_file()
	if folder.is_empty():
		var initial := book.scene_file_path.get_file().get_basename()
		if initial.is_empty(): initial=str(book.name)
		folder=initial if valid_book_name(initial) else book.book_id
	return folder

static func valid_book_name(value: String) -> bool:
	if value.is_empty() or value!=value.strip_edges() or value.begins_with(".") or value.ends_with("."): return false
	if not value.is_valid_filename() or value.to_utf8_buffer().size()>255: return false
	for i in value.length():
		if value.unicode_at(i)<32: return false
	var stem := value.get_slice(".",0).to_upper()
	if stem in ["CON","PRN","AUX","NUL"]: return false
	return not (stem.length()==4 and stem.left(3) in ["COM","LPT"] and stem[3] in "123456789")

static func directory_for(book: Node) -> String:
	var folder := book_name(book)
	if folder.is_empty() or folder in [".",".."] or folder.contains("/") or folder.contains("\\") or folder.contains(":") or root().is_empty(): return ""
	return root().path_join(folder)

static func set_root(path: String) -> void:
	ProjectSettings.set_setting(SETTING, path)
	var error := ProjectSettings.save()
	if error!=OK: push_error("Cannot save NOVELICA Script Root: " + error_string(error))
