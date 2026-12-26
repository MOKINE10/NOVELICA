@tool
extends RefCounted
# Builds the screens which Screens.json describes, for the game and for the
# preview in the editor.
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const ScreenTexts = preload("res://Core/UI/ScreenTexts.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const BookEntry = preload("res://Runtime/Godot/Game/BookEntry.gd")
const MenuPage = preload("res://Runtime/Godot/UI/Kit/MenuPage.gd")
const ScreenPage = preload("res://Runtime/Godot/UI/Kit/ScreenPage.gd")
const SettingsList = preload("res://Runtime/Godot/UI/Kit/SettingsList.gd")
const SlidePage = preload("res://Runtime/Godot/UI/Kit/SlidePage.gd")
const StoryButtons = preload("res://Runtime/Godot/UI/Kit/StoryButtons.gd")
const BookList = preload("res://Runtime/Godot/UI/Kit/BookList.gd")
const BookmarkList = preload("res://Runtime/Godot/UI/Kit/BookmarkList.gd")
const ScreenElements = preload("res://Runtime/Godot/Game/ScreenElements.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const PageText = preload("res://Runtime/Godot/UI/Kit/PageText.gd")
const Gallery = preload("res://Runtime/Godot/UI/Kit/Gallery.gd")
const Encyclopedia = preload("res://Runtime/Godot/UI/Kit/Encyclopedia.gd")
const STANDARD := "res://Assets/UI/Screens.json"
# Where the scene of a Book is looked for when the file does not name it.
const BOOK_SCENES := "res://Books/"

var error := ""
var data := {}

func read(path: String) -> bool:
	if not FileAccess.file_exists(path): error = "%s: The file is missing" % path
	else: use(FileAccess.get_file_as_string(path), path)
	return error.is_empty()

func use(text: String, path: String) -> bool:
	var reader := UiScreens.new()
	data = reader.read(text)
	error = reader.error
	if error.is_empty():
		for file in UiScreens.files(data):
			if not ResourceLoader.exists(GodotAssets.runtime_path(file[1])):
				error = "%s: Missing asset: %s" % file
				break
	# A setting which no element has only shows when they are built.
	if error.is_empty():
		for name in data.screens:
			if data.screens[name].get("elements", []).is_empty(): continue
			var built := _elements(name)
			if not built.error.is_empty(): error = "%s/elements/%s" % [name, built.error]
			built.free()
			if not error.is_empty(): break
	if not error.is_empty(): error = "%s: %s" % [path, error]
	return error.is_empty()

static func asset(place: String) -> Resource:
	return load(GodotAssets.runtime_path(place)) if not place.is_empty() else null

func books() -> Array[BookEntry]:
	var result: Array[BookEntry] = []
	for item in data.books:
		var entry := BookEntry.new()
		entry.book_scene = item.scene if not item.scene.is_empty() else BOOK_SCENES + item.book + ".tscn"
		for key in ["title", "description", "condition", "while_locked", "locked_description"]: entry.set(key, item[key])
		entry.picture = asset(item.picture) as Texture2D
		result.append(entry)
	return result

# The contents of one screen. slide: which page of Startup, or all of them in turn.
func make(name: String, slide := -1) -> Control:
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
	if not settings.get("elements", []).is_empty():
		var elements := _elements(name)
		elements.name = "Elements"
		_fill(result, elements)
		return result
	match name:
		"Title", "Menu":
			var page := MenuPage.new()
			page.title = settings.title
			page.buttons = settings.buttons
			page.choose_book = data.screens.has("Books")
			page.press_twice = settings.get("press_twice", false)
			page.icons = settings.get("icons", []).map(asset)
			page.select_sound = asset(settings.get("select_sound", "")) as AudioStream
			_page(result, page, settings.design)
		"Loading": _page(result, _slide({"text": settings.text, "picture": ""}), settings.design)
		"Startup":
			var pages: Array = settings.slides
			if slide >= 0:
				if slide < pages.size(): _page(result, _slide(pages[slide]), pages[slide].design)
			else:
				var slides: Control = load("res://Runtime/Godot/UI/Kit/Slides.gd").new()
				slides.name = "Slides"
				slides.seconds = maxf(0.1, settings.seconds)
				slides.fade = settings.fade
				for page in pages:
					var shown := _slide(page)
					shown.design = int(page.design)
					_fill(slides, shown)
				_fill(result, slides)
		_:
			var page := ScreenPage.new()
			page.title = settings.title
			page.make_content = _list.bind(name, settings)
			if name == "Load" and not settings.delete.is_empty(): page.buttons.Delete = [settings.delete, "Delete Mode", ""]
			if name == "Config":
				for item in settings.items:
					if item.item == "Reset": page.buttons.Reset = [item.text, "Reset Settings", ScreenTexts.RESET]
			page.buttons.Back = [settings.back, "Back", ""]
			_page(result, page, settings.design)
	return result

func _elements(name: String) -> ScreenElements:
	var settings: Dictionary = data.screens[name]
	var result := ScreenElements.new()
	result.press_twice = settings.get("press_twice", false)
	result.icons = settings.get("icons", []).map(asset)
	result.select_sound = asset(settings.get("select_sound", "")) as AudioStream
	var size_of: Array = Styles.standard().design("Menu%d" % settings.design).icon.min_size
	result.icon_size = Vector2(size_of[0], size_of[1])
	result.build(settings.elements)
	return result

func story_buttons() -> Control:
	var settings: Dictionary = data.story_buttons
	var result := StoryButtons.new()
	result.name = "Buttons"
	result.buttons = settings.buttons
	result.design = int(settings.design)
	var right: bool = settings.corner.ends_with("right")
	var bottom: bool = settings.corner.begins_with("bottom")
	result.set_anchors_preset({"top_left": Control.PRESET_TOP_LEFT, "top_right": Control.PRESET_TOP_RIGHT, "bottom_left": Control.PRESET_BOTTOM_LEFT, "bottom_right": Control.PRESET_BOTTOM_RIGHT}[settings.corner])
	result.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	result.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	var x: float = -settings.distance[0] if right else settings.distance[0]
	var y: float = -settings.distance[1] if bottom else settings.distance[1]
	result.offset_left = x
	result.offset_right = x
	result.offset_top = y
	result.offset_bottom = y
	return result

func _slide(page: Dictionary) -> Control:
	var result := SlidePage.new()
	result.text = page.text
	result.picture = asset(page.picture) as Texture2D
	return result

func _list(name: String, settings: Dictionary) -> Control:
	var list: Control
	match settings.get("kind", name):
		UiScreens.PAGE_KIND:
			list = PageText.new()
			list.parts = [{"text": settings.text, "picture": null}] + settings.parts.map(_with_picture)
		"Gallery":
			list = Gallery.new()
			list.entries = settings.items.map(_with_picture)
			for item in list.entries: item.actions = item.actions.map(_with_picture)
		"Encyclopedia":
			list = Encyclopedia.new()
			list.entries = settings.entries.map(_with_picture)
		"Books": list = BookList.new()
		"Config":
			list = SettingsList.new()
			list.items = settings.items.filter(func(item): return item.item != "Reset")
			list.languages = settings.languages
		_:
			list = BookmarkList.new()
			list.mode = name
			list.slots = int(settings.slots)
			list.set("save_guide" if name == "Save" else "load_guide", settings.guide)
	if name in ["Gallery", "Encyclopedia"]:
		list.while_locked = settings.while_locked
		list.unknown = settings.unknown
	list.sizing = "Design"
	list.design = int(settings.list_design)
	return list

func _with_picture(entry: Dictionary) -> Dictionary:
	return entry.merged({"picture": asset(entry.picture) as Texture2D}, true) if entry.has("picture") else entry.duplicate()

func _page(parent: Control, page: Control, design: float) -> void:
	page.name = "Page"
	page.design = int(design)
	_fill(parent, page)

static func _fill(parent: Node, child: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
