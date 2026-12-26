@tool
extends Control
# The scene in which the elements of one screen are placed by hand. Saving it
# writes them to Screens.json, and opening it reads them from there. It is made
# by Open Layout in the scene Screens.
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const FOLDER := "res://Designs/Layouts/"

@export_storage var screen := "Title"
@export_storage var file := Builder.STANDARD

var problem := ""
# The elements as this scene has read or written them last.
var _known := []
var _loaded := false
var _background: Texture2D

static func scene_path(name_of: String) -> String: return FOLDER + name_of + ".tscn"

static func create(name_of: String, of_file := Builder.STANDARD) -> Control:
	var result: Control = load("res://addons/novelica_block/ScreenLayout.gd").new()
	result.name = name_of + "Layout"
	result.screen = name_of
	result.file = of_file
	result.size = Vector2(1920, 1080)
	return result

# The entry of a screen or a page in the file, or an empty one.
static func entry_of(data: Dictionary, name_of: String) -> Dictionary:
	if data.get("screens", {}).has(name_of): return data.screens[name_of]
	for page in data.get("pages", []):
		if page.get("name") == name_of: return page
	return {}

func is_element_root() -> bool: return true

func _ready() -> void:
	if not _loaded: load_file()

func _read() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	return data if data is Dictionary else {}

func load_file() -> void:
	var entry := entry_of(_read(), screen)
	_known = entry.get("elements", [])
	_loaded = not _known.is_empty()
	problem = "" if _loaded else "%s has no elements for %s. Turn on Free Layout in the scene Screens." % [file, screen]
	_background = Builder.asset(entry.get("background", "")) as Texture2D
	if _loaded:
		var elements := Elements.new()
		if Elements.plain(elements.export_screen(self)) != _known: elements.build(self, _known)
		if not elements.error.is_empty():
			problem = elements.error
			_loaded = false
		_own(self)
	update_configuration_warnings()
	queue_redraw()

func _own(parent: Node) -> void:
	for child in parent.get_children():
		if child.owner == null: child.owner = owner if owner != null else self
		_own(child)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#4a6076"))
	if _background != null: draw_texture_rect(_background, Rect2(Vector2.ZERO, size), false)

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray([problem]) if not problem.is_empty() else PackedStringArray()

func _notification(what: int) -> void:
	if what != NOTIFICATION_EDITOR_PRE_SAVE or not Engine.is_editor_hint(): return
	var failed := save_file()
	if failed.is_empty(): return
	push_error(failed)
	var editor := Engine.get_singleton("EditorInterface")
	if editor != null: editor.get_editor_toaster().push_toast(failed, 2)

# Writes the elements to Screens.json. Returns what went wrong, or an empty text.
func save_file() -> String:
	if not _loaded: return problem
	var data := _read()
	var entry := entry_of(data, screen)
	if entry.get("elements", []) != _known: return "%s was changed outside this scene. Close the scene without saving and open it again." % file
	var elements := Elements.new()
	var next: Array = Elements.plain(elements.export_screen(self))
	if not elements.only_godot.is_empty(): return "%s was not saved. Screens.json has no word for %s." % [screen, ", ".join(elements.only_godot)]
	if next.is_empty(): return "%s was not saved. Turn off Free Layout in the scene Screens to have the frame of NOVELICA again." % screen
	if next == _known: return ""
	entry.elements = next
	var text := UiScreens.write(data)
	var builder := Builder.new()
	if not builder.use(text, file): return "%s was not saved. %s" % [screen, builder.error]
	var target := FileAccess.open(file, FileAccess.WRITE)
	if target == null: return "Cannot write " + file
	target.store_string(text)
	target.close()
	_known = next
	return ""
