@tool
extends RefCounted
# Reads Screens.json and builds what a screen shows in another language or shape,
# for the preview in the editor. In the game the nodes of the screen are used.
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const ScreenElements = preload("res://Runtime/Godot/Game/ScreenElements.gd")
const STANDARD := "res://Assets/UI/Screens.json"
# Where the scene of a Book is looked for when the file does not name it.
const BOOK_SCENES := "res://Books/"

var error := ""
var warnings := []
var data := {}

func read(path: String) -> bool:
	if not FileAccess.file_exists(path): error = "%s: The file is missing" % path
	else: use(FileAccess.get_file_as_string(path), path)
	return error.is_empty()

func use(text: String, path: String) -> bool:
	var reader := UiScreens.new()
	data = reader.read(text)
	error = reader.error
	warnings = reader.warnings
	if error.is_empty():
		for file in UiScreens.files(data):
			if not ResourceLoader.exists(GodotAssets.runtime_path(file[1])):
				error = "%s: Missing asset: %s" % file
				break
	# A setting which no element has only shows when they are built.
	if error.is_empty():
		for name in data.screens:
			var built := _elements(name)
			if not built.error.is_empty(): error = "%s/elements/%s" % [name, built.error]
			built.free()
			if not error.is_empty(): break
	if not error.is_empty(): error = "%s: %s" % [path, error]
	return error.is_empty()

# The screens which the Function Open Screen can open.
func for_story() -> Array:
	return data.screens.keys().filter(func(name): return data.screens[name].role == "Screen" and name not in UiScreens.NOT_FROM_STORY)

static func asset(place: String) -> Resource:
	return load(GodotAssets.runtime_path(place)) if not place.is_empty() else null

# The contents of one screen.
func make(name: String) -> Control:
	var settings: Dictionary = data.screens[name]
	var result := Control.new()
	result.name = "Contents"
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not settings.background.is_empty():
		var picture := TextureRect.new()
		picture.texture = asset(settings.background) as Texture2D
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fill(result, picture)
	_fill(result, _elements(name))
	return result

func _elements(name: String) -> ScreenElements:
	var result := ScreenElements.new()
	result.build(data.screens[name].elements)
	return result

static func _fill(parent: Node, child: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
