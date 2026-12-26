@tool
extends ConfirmationDialog
# Makes the first scene of a work: a NovelicaPlayer with a screen size and the
# screens with which it begins.
const Player = preload("res://Runtime/Godot/Game/Player.gd")
const ScreenFile = preload("res://Runtime/Godot/Game/ScreenFile.gd")
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const ScreenSize = preload("res://addons/novelica_block/ScreenSize.gd")
const Templates = preload("res://Core/UI/ScreenTemplates.gd")
const NewScreen = preload("res://addons/novelica_block/NewScreen.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const TEMPLATES := {"Usual Screens": ["Startup", "Title", "Load", "Save", "Config", "Menu", "Loading", "StoryButtons"], "Only Title and Menu": ["Title", "Menu", "StoryButtons"], "None": []}

var _name: LineEdit
var _template: OptionButton
var _size := []
var _message: Label

func _init() -> void:
	title = "New NOVELICA Player"
	ok_button_text = "Create"

func _ready() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	add_child(box)
	_name = LineEdit.new()
	_name.text = "Main"
	_name.text_changed.connect(func(_text): _check())
	register_text_enter(_name)
	_size = ScreenSize.picker(Vector2i(1920, 1080), func(): pass)
	_template = OptionButton.new()
	for name_of in TEMPLATES: _template.add_item(name_of)
	for item in [["Name", _name], ["Screen Size", _size[0]], ["Screens", _template]]:
		var label := Label.new()
		label.text = item[0]
		box.add_child(label)
		box.add_child(item[1])
	_message = Label.new()
	box.add_child(_message)
	confirmed.connect(func():
		var path := make(_name.text, chosen(), _template.get_item_text(_template.selected))
		if not path.is_empty():
			EditorInterface.get_resource_filesystem().update_file(path)
			EditorInterface.open_scene_from_path(path)
			EditorInterface.set_main_screen_editor("2D")
		queue_free())
	canceled.connect(queue_free)
	_check()

func chosen() -> Vector2i: return Vector2i(int(_size[1].value), int(_size[2].value))

func _check() -> void:
	var problem := "Enter a name." if _name.text.strip_edges().is_empty() or not _name.text.is_valid_filename() or _name.text.validate_node_name() != _name.text else "" if not FileAccess.file_exists(path_of(_name.text)) else "%s is already there." % path_of(_name.text)
	get_ok_button().disabled = not problem.is_empty()
	_message.text = problem

static func path_of(name_of: String) -> String: return "res://%s.tscn" % name_of

# Returns the path of the scene, or an empty text.
static func make(name_of: String, size: Vector2i, template: String) -> String:
	var player := Player.new()
	player.name = name_of
	player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.screens_file = Builder.STANDARD if not FileAccess.file_exists(Builder.STANDARD) else "%s/%s.json" % [Builder.STANDARD.get_base_dir(), name_of]
	if FileAccess.file_exists(player.screens_file):
		push_error("%s is already there." % player.screens_file)
		player.free()
		return ""
	var templates := Templates.new()
	templates.size = [size.x, size.y]
	templates.font = NewScreen.font_of(Styles.standard())
	var file := ScreenFile.new()
	var ok := file.apply(player, JSON.stringify({"ui_version": UiScreens.VERSION, "display": {"size": [size.x, size.y]}, "books": [], "screens": templates.several(TEMPLATES[template])}))
	var text := file.text_of(player) if ok else ""
	if text.is_empty():
		push_error(file.error)
		player.free()
		return ""
	DirAccess.make_dir_recursive_absolute(player.screens_file.get_base_dir())
	var target := FileAccess.open(player.screens_file, FileAccess.WRITE)
	target.store_string(text)
	target.close()
	player.synced = text.md5_text()
	player.own_all()
	player.use_size(size)
	var packed := PackedScene.new()
	packed.pack(player)
	player.free()
	var path := path_of(name_of)
	return path if ResourceSaver.save(packed, path) == OK else ""
