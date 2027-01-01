@tool
extends EditorProperty

const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
const ASSETS := "res://Assets"
const BG := ASSETS + "/Bg"
const FG := ASSETS + "/Fg"
const VIDEO_FORMATS := ["ogv", "mp4", "webm"]
const VIDEOS := ASSETS + "/Video"
const IMAGES := ASSETS + "/Img"

var root_path := ASSETS
var resource_type := "Texture2D"
var directory_mode := false
var dialog: FileDialog
const Arguments = preload("res://addons/novelica_block/Arguments.gd")
# The Block of an Entry, for the link to an argument.
var block: Control
var history: EditorUndoRedoManager
var _link: MenuButton
var _choose: Button
var _clear: Button
var _error: Label

static func create_for(property: String) -> EditorProperty:
	var picker = load("res://addons/novelica_block/AssetPicker.gd").new()
	match property:
		"bg_image":
			picker.root_path = BG
		"video":
			picker.root_path = VIDEOS
			picker.resource_type = "VideoStream"
		"image":
			picker.root_path = IMAGES
		"bg_mask", "speaker_image", "window_image":
			pass
		"font":
			picker.resource_type = "Font"
		"scene":
			# Scenes belong to Godot and stay outside Assets.
			picker.root_path = "res://"
			picker.resource_type = "PackedScene"
		"asset_root_path":
			picker.root_path = FG
			picker.directory_mode = true
		_:
			picker.free()
			return null
	return picker

static func is_within(path: String, folder: String) -> bool:
	var clean := path.simplify_path().trim_suffix("/")
	var root := folder.simplify_path().trim_suffix("/")
	return clean == root or clean.begins_with(root + "/")

func _ready() -> void:
	var box := VBoxContainer.new()
	add_child(box)
	set_bottom_editor(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	_choose = Button.new()
	_choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choose.clip_text = true
	_choose.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_choose.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_choose.pressed.connect(_browse)
	_choose.set_drag_forwarding(Callable(), _can_drop_data, _drop_data)
	row.add_child(_choose)
	add_focusable(_choose)
	_clear = Button.new()
	_clear.text = "×"
	_clear.tooltip_text = "Clear"
	_clear.visible = not directory_mode
	_clear.pressed.connect(func(): _commit(null))
	row.add_child(_clear)
	_link = MenuButton.new()
	_link.hide()
	_link.get_popup().index_pressed.connect(_choose_link)
	row.add_child(_link)
	_error = Label.new()
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.visible = false
	box.add_child(_error)
	dialog = FileDialog.new()
	dialog.access = FileDialog.ACCESS_RESOURCES
	dialog.use_native_dialog = false
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR if directory_mode else FileDialog.FILE_MODE_OPEN_FILE
	dialog.root_subfolder = root_path
	dialog.current_dir = root_path
	dialog.favorites_enabled = false
	dialog.recent_list_enabled = false
	dialog.deleting_enabled = false
	dialog.folder_creation_enabled = false
	if not directory_mode:
		var patterns := PackedStringArray()
		for extension in ResourceLoader.get_recognized_extensions_for_type(resource_type):
			if resource_type == "VideoStream" and extension not in VIDEO_FORMATS: continue
			patterns.append("*." + extension)
		dialog.add_filter(",".join(patterns), resource_type)
	dialog.file_selected.connect(_select_path)
	dialog.dir_selected.connect(_select_path)
	add_child(dialog)
	_update_property()

func _update_property() -> void:
	if _choose == null or get_edited_object() == null:
		return
	var value = get_edited_object().get(get_edited_property())
	var path: String = value if directory_mode else (value.resource_path if value is Resource else "")
	_choose.text = path.trim_suffix("/").get_file() if not path.is_empty() else ("Embedded Resource" if value is Resource else "Choose…")
	_choose.tooltip_text = (path + "\n" if not path.is_empty() else "") + "Browse: " + root_path
	_clear.disabled = value == null
	_show_link()

func _segment() -> Control:
	var object := get_edited_object()
	return Arguments.owner_of(object as Node if object is Node else block) if history != null and get_edited_property() in Arguments.PICTURES else null

func _show_link() -> void:
	var target := _segment()
	var id: String = get_edited_object().argument_links.get(get_edited_property(), "") if target != null else ""
	Arguments.fill_link(_link, target, "Picture", id)
	_choose.disabled = not id.is_empty()
	if not id.is_empty(): _clear.disabled = true

func _choose_link(index: int) -> void:
	Arguments.link(history, _segment(), get_edited_object(), get_edited_property(), _link.get_popup().get_item_metadata(index))
	_update_property()

func _browse() -> void:
	_error.hide()
	var value = get_edited_object().get(get_edited_property())
	var path: String = value if directory_mode else (value.resource_path if value is Resource else "")
	dialog.current_dir = root_path
	if is_within(path, root_path) and not path.contains("::"):
		dialog.current_dir = path if directory_mode else path.get_base_dir()
	dialog.popup_centered_ratio(0.7)

func _select_path(path: String) -> bool:
	path = path.simplify_path()
	if not is_within(path, root_path):
		return _reject("Choose a file inside " + root_path)
	if directory_mode:
		if not DirAccess.dir_exists_absolute(path):
			return _reject("Folder not found")
		_commit(path.trim_suffix("/") + "/")
		return true
	if resource_type == "VideoStream" and path.get_extension().to_lower() not in VIDEO_FORMATS:
		return _reject("Choose an OGV, MP4 or WebM video.")
	if not ResourceLoader.exists(path):
		return _reject("Resource not found")
	var resource = load(path)
	if resource == null or not resource.is_class(resource_type):
		return _reject("Choose a " + resource_type + " resource")
	if resource_type == "VideoStream" and CoreData.video_length(resource) <= 0.0:
		return _reject("Cannot decode video. Use WebM (VP9 + Opus), Ogg Theora or MP4 (H.264 + AAC).")
	_commit(resource)
	return true

func _commit(value: Variant) -> void:
	_error.hide()
	emit_changed(get_edited_property(), value)
	_update_property()

func _reject(message: String) -> bool:
	_error.text = message
	_error.show()
	return false

func _drop_path(data: Variant) -> String:
	if _choose.disabled: return ""
	if not data is Dictionary:
		return ""
	if data.get("type") == "files" and data.get("files", []).size() == 1:
		return data.files[0]
	if data.get("type") == "resource" and data.get("resource") is Resource:
		return data.resource.resource_path
	return ""

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	var path := _drop_path(data)
	if not is_within(path, root_path):
		return false
	if directory_mode:
		return DirAccess.dir_exists_absolute(path)
	if resource_type == "VideoStream" and path.get_extension().to_lower() not in VIDEO_FORMATS: return false
	if not ResourceLoader.exists(path):
		return false
	var resource = load(path)
	return resource != null and resource.is_class(resource_type)

func _drop_data(_position: Vector2, data: Variant) -> void:
	_select_path(_drop_path(data))
