@tool
extends Control
# The scene in which the screens of a game are chosen. Saving the scene writes
# Screens.json, and opening it reads it from there. The scene itself only says
# which file that is.
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const BookEntry = preload("res://Runtime/Godot/Game/BookEntry.gd")
const Slide = preload("res://Runtime/Godot/Game/Slide.gd")
const GalleryItem = preload("res://Runtime/Godot/Game/GalleryItem.gd")
const EncyclopediaEntry = preload("res://Runtime/Godot/Game/EncyclopediaEntry.gd")
const PagePart = preload("res://Runtime/Godot/Game/PagePart.gd")
const Page = preload("res://Runtime/Godot/Game/Page.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const ScreenLayout = preload("res://addons/novelica_block/ScreenLayout.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Translations = preload("res://Runtime/Godot/Text/ScreenTranslations.gd")
const ScreenFit = preload("res://Core/Layout/ScreenFit.gd")
# Shapes of screens for the preview, with the size of such a window.
const SHAPES := {"16:9": [1920, 1080], "16:10": [1920, 1200], "4:3": [1440, 1080], "21:9": [2560, 1080]}
const STORY := "StoryButtons"
const NO_PAGE := "None"
# The resources of lists, as they are edited, and what the file has for them.
const RESOURCES := {"books": BookEntry, "slides": Slide, "gallery": GalleryItem, "encyclopedia": EncyclopediaEntry, "pages": Page, "parts": PagePart}
const DEFAULTS := {"books": UiScreens.BOOK, "slides": UiScreens.SLIDE, "gallery": UiScreens.ITEM, "encyclopedia": UiScreens.ENTRY, "pages": UiScreens.PAGE, "parts": UiScreens.PART}
# The lists of the screens, with their screen, their entry in it and their resource.
const LISTS := {"startup/slides": ["Startup", "slides", "slides", "NovelicaSlide"], "gallery/items": ["Gallery", "items", "gallery", "NovelicaGalleryItem"],
	"encyclopedia/entries": ["Encyclopedia", "entries", "encyclopedia", "NovelicaEncyclopediaEntry"]}

@export_storage var file := Builder.STANDARD

# What the file says, with only the entries it has.
var data := {}
# The name which the parts of the kit expect of a game. Nothing is played here.
var books: Array[BookEntry] = []
var bookmarks: Variant = null
var shared := {}
# Which screen is shown.
var shown := "Title"
var slide := 0
var shape := "16:9"
# The language of the preview, empty for the original.
var language := ""
var problem := ""

var pages: Array[Page] = []
var _lists := {}
var _loaded := false
var _text := ""
var _preview: Control
var _seen := ""
var _message: Label

func refresh() -> void: _seen = ""

func open_screen(_name: String) -> void: pass

func _ready() -> void:
	_message = Label.new()
	add_child(_message, false, INTERNAL_MODE_BACK)
	_message.position = Vector2(40, 40)
	_message.add_theme_font_size_override("font_size", 32)
	_message.z_index = 10
	Styles.store().changed.connect(func(): _seen = "")
	load_file()

func load_file() -> void:
	_text = FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
	var read: Variant = JSON.parse_string(_text) if not _text.is_empty() else {"ui_version": UiScreens.VERSION, "books": [], "screens": {"Load": {}, "Save": {}, "Config": {}}}
	var reader := UiScreens.new()
	reader.resolve(read)
	_loaded = reader.error.is_empty()
	problem = "" if _loaded else "%s: %s" % [file, reader.error]
	data = read if _loaded else {}
	books.assign(_resources("books", data.get("books", [])))
	pages.assign(_resources("pages", data.get("pages", [])))
	for path in LISTS: _lists[path] = _resources(LISTS[path][2], _screen(LISTS[path][0]).get(LISTS[path][1], []))
	_seen = ""
	notify_property_list_changed()

func _screen(name_of: String) -> Dictionary: return data.get("screens", {}).get(name_of, {})

# --- Lists of the file as resources and back

static func _resources(kind: String, entries: Array) -> Array:
	return entries.map(func(entry):
		var result: Resource = RESOURCES[kind].new()
		for key in entry:
			if key in UiScreens.FILES: result.set(key, Builder.asset(entry[key]))
			elif key == "parts": result.parts.assign(_resources("parts", entry.parts))
			elif key == "actions":
				for action in entry.actions:
					if action.get("do") == "Open":
						result.on_press = "Open Screen"
						result.screen = action.get("target", "")
					elif action.get("do") == "OpenLink":
						result.on_press = "Open Link"
						result.link = action.get("link", "")
					elif action.has("picture"): result.image = Builder.asset(action.picture) as Texture2D
			elif key == "scene": result.book_scene = entry.scene
			elif key == "book":
				if entry.get("scene", "").is_empty(): result.book_scene = Builder.BOOK_SCENES + entry.book + ".tscn"
			else: result.set(key, entry[key])
		return result)

func _entries(kind: String, resources: Array) -> Array:
	var defaults: Dictionary = DEFAULTS[kind]
	return resources.filter(func(item): return item != null).map(func(item):
		var entry := {}
		if kind == "books":
			var path: String = item.path()
			entry.book = _book_of(path)
			if path != Builder.BOOK_SCENES + entry.book + ".tscn": entry.scene = path
		for key in defaults:
			if key in ["book", "scene"]: continue
			var value: Variant = null
			if key in UiScreens.FILES: value = _place(item.get(key))
			elif key == "parts": value = _entries("parts", item.parts)
			elif key == "actions":
				value = []
				if item.on_press == "Open Screen": value = [{"do": "Open", "target": item.screen}]
				elif item.on_press == "Open Link": value = [{"do": "OpenLink", "link": item.link}]
				elif item.image != null: value = [{"do": "ShowImage", "picture": _place(item.image)}]
			else: value = item.get(key)
			if value != defaults[key]: entry[key] = value
		return entry)

# The name of a Book by its scene, remembered because opening a scene takes time.
static var _names := {}
static func _book_of(path: String) -> String:
	if path.is_empty() or not ResourceLoader.exists(path): return ""
	var time := FileAccess.get_modified_time(path)
	if _names.get(path, [0])[0] == time: return _names[path][1]
	var packed := load(path) as PackedScene
	if packed == null: return ""
	var root := packed.instantiate()
	var result := ""
	for node in [root] + root.find_children("*", "Control", true, false):
		if "text_data_directory" in node and node.has_method("restore_bookmark"):
			result = Paths.book_name(node)
			break
	root.free()
	_names[path] = [time, result]
	return result

func _place(asset: Resource) -> String:
	return GodotAssets.stored_path(asset.resource_path) if asset != null else ""

func _pages_named() -> Array:
	return pages.filter(func(page): return page != null and not page.name.is_empty()).map(func(page): return page.name)

# Everything as it would be written now.
func current() -> Dictionary:
	var result := {"ui_version": UiScreens.VERSION, "books": _entries("books", books)}
	for key in data:
		if key not in ["ui_version", "books", "pages"]: result[key] = data[key]
	if not pages.is_empty(): result.pages = _entries("pages", pages)
	for path in LISTS:
		var place: Array = LISTS[path]
		if not result.get("screens", {}).has(place[0]) or not _screen(place[0]).has(place[1]) and _lists[path].is_empty(): continue
		result = result.duplicate(true)
		result.screens[place[0]][place[1]] = _entries(place[2], _lists[path])
	for name_of in UiScreens.NEEDED + ["Books"]:
		if result.get("screens", {}).get(name_of) == {}:
			result = result.duplicate(true)
			result.screens.erase(name_of)
	return result

# --- The Inspector

# "Load | 続きから" for every entry, in its order.
static func _lines(entries: Array, key: String) -> PackedStringArray:
	return PackedStringArray(entries.map(func(item): return "%s | %s" % [item[key], item.text]))

func _plan() -> Dictionary: return UiScreens.new().resolve(current())

func _get_property_list() -> Array:
	var result := []
	if not _loaded: return result
	var add := func(path: String, type: int, hint := PROPERTY_HINT_NONE, text := ""): result.append({"name": path, "type": type, "hint": hint, "hint_string": text, "usage": PROPERTY_USAGE_EDITOR})
	var group := func(title: String, prefix: String): result.append({"name": title, "type": TYPE_NIL, "hint_string": prefix, "usage": PROPERTY_USAGE_GROUP})
	add.call("show_screen", TYPE_STRING, PROPERTY_HINT_ENUM, ",".join(UiScreens.SCREENS + [STORY] + _pages_named()))
	add.call("show_shape", TYPE_STRING, PROPERTY_HINT_ENUM, ",".join(SHAPES.keys()))
	if _can_be_free(shown):
		add.call("free_layout", TYPE_BOOL)
		if not _shown_entry().get("elements", []).is_empty(): add.call("open_layout", TYPE_CALLABLE, PROPERTY_HINT_TOOL_BUTTON, "Open Layout,Control")
	if shown == "Startup": add.call("show_page", TYPE_INT, PROPERTY_HINT_RANGE, "1,%d" % maxi(1, _lists["startup/slides"].size()))
	add.call("book_list", TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "%d/%d:NovelicaBookEntry" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE])
	add.call("page_list", TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "%d/%d:NovelicaPage" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE])
	for name_of in UiScreens.SCREENS:
		var prefix: String = name_of.to_lower() + "/"
		group.call(name_of, prefix)
		if name_of == "Books": pass
		elif name_of not in UiScreens.NEEDED:
			add.call(prefix + "used", TYPE_BOOL)
			if not data.get("screens", {}).has(name_of): continue
		var defaults := UiScreens.initial(name_of)
		for key in defaults:
			var path: String = prefix + key
			if key in ["icons", "select_sound"] and not _screen(name_of).get("press_twice", false): continue
			if name_of in ["Startup", "Loading"] and key == "title" or name_of == "Startup" and key == "design": continue
			if key == "elements": continue
			if LISTS.has(path):
				add.call(path, TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "%d/%d:%s" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, LISTS[path][3]])
				continue
			match key:
				"while_locked": add.call(path, TYPE_STRING, PROPERTY_HINT_ENUM, ",".join(UiScreens.LOCKED_ITEMS))
				"background": add.call(path, TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D")
				"icons": add.call(path, TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "%d/%d:Texture2D" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE])
				"press_twice", "over": add.call(path, TYPE_BOOL)
				"music", "select_sound": add.call(path, TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "AudioStream")
				"music_volume": add.call(path, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,100,1,suffix:%")
				"design", "list_design": add.call(path, TYPE_INT, PROPERTY_HINT_RANGE, "1,%d" % UiScreens.DESIGNS)
				"slots": add.call(path, TYPE_INT, PROPERTY_HINT_RANGE, "1,100")
				"seconds", "fade": add.call(path, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,60,0.1,suffix:s")
				"buttons", "items": add.call(path, TYPE_PACKED_STRING_ARRAY)
				"languages": add.call(path, TYPE_STRING, PROPERTY_HINT_MULTILINE_TEXT)
				_: add.call(path, TYPE_STRING)
	group.call("Story Buttons", "story_buttons/")
	add.call("story_buttons/buttons", TYPE_PACKED_STRING_ARRAY)
	add.call("story_buttons/design", TYPE_INT, PROPERTY_HINT_RANGE, "1,%d" % UiScreens.DESIGNS)
	add.call("story_buttons/corner", TYPE_STRING, PROPERTY_HINT_ENUM, ",".join(UiScreens.CORNERS))
	add.call("story_buttons/distance", TYPE_VECTOR2)
	group.call("Dialog", "dialog/")
	for key in UiScreens.DIALOG: add.call("dialog/" + key, TYPE_INT if key == "design" else TYPE_STRING, PROPERTY_HINT_RANGE if key == "design" else PROPERTY_HINT_NONE, "1,%d" % UiScreens.DESIGNS if key == "design" else "")
	group.call("Display", "display/")
	add.call("display/fit", TYPE_STRING, PROPERTY_HINT_ENUM, ",".join(ScreenFit.FITS))
	add.call("display/ui_scale", TYPE_FLOAT, PROPERTY_HINT_RANGE, "%d,%d,1,suffix:%%" % ScreenFit.AUTHOR)
	if _display("fit") == ScreenFit.RESPONSIVE:
		add.call("display/narrowest", TYPE_VECTOR2)
		add.call("display/widest", TYPE_VECTOR2)
	if _display("fit") in [ScreenFit.CONTAIN, ScreenFit.RESPONSIVE]:
		add.call("display/bars", TYPE_COLOR, PROPERTY_HINT_COLOR_NO_ALPHA)
		add.call("display/bars_image", TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D")
	add.call("display/min_window", TYPE_VECTOR2)
	group.call("Game", "game/")
	add.call("game/autosave", TYPE_BOOL)
	add.call("game/ending_page", TYPE_STRING, PROPERTY_HINT_ENUM, ",".join([NO_PAGE] + _pages_named()))
	add.call("game/transition", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,5,0.1,suffix:s")
	return result

# --- Screens whose elements the author places

func _page_named(name_of: String) -> Page:
	for page in pages:
		if page != null and page.name == name_of: return page
	return null

func _can_be_free(name_of: String) -> bool: return name_of in UiScreens.FREE and _plan().get("screens", {}).has(name_of) or _page_named(name_of) != null

# {"elements": ...} of the shown screen or page.
func _shown_entry() -> Dictionary:
	var page := _page_named(shown)
	return {"elements": page.elements} if page != null else _screen(shown)

var _unused_layouts := {}

func set_free(value: bool) -> void:
	var before: Array = _shown_entry().get("elements", [])
	if value != before.is_empty(): return
	var next := []
	if value: next = _unused_layouts.get(shown, JSON.parse_string(JSON.stringify(UiScreens.starter(shown, _plan()))))
	else: _unused_layouts[shown] = before
	var page := _page_named(shown)
	if page != null: page.elements = next
	elif value: _entry("", shown).elements = next
	else: _screen(shown).erase("elements")
	notify_property_list_changed()

# The scene in which the elements of the shown screen are placed.
func open_layout() -> void:
	var failed := save_file()
	if not failed.is_empty():
		push_error(failed)
		return
	var path := ScreenLayout.scene_path(shown)
	if not FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute(ScreenLayout.FOLDER)
		var root := ScreenLayout.create(shown, file)
		var packed := PackedScene.new()
		packed.pack(root)
		root.free()
		ResourceSaver.save(packed, path)
	var editor := Engine.get_singleton("EditorInterface")
	if editor == null: return
	editor.get_resource_filesystem().update_file(path)
	editor.open_scene_from_path(path)

static func _without_layouts(of: Dictionary) -> String:
	var result := of.duplicate(true)
	for entry in result.get("screens", {}).values() + result.get("pages", []): entry.erase("elements")
	return JSON.stringify(result)

# A layout scene has written its elements. Everything else stays as it is here.
func _take_layouts() -> void:
	if not _loaded or not FileAccess.file_exists(file): return
	var now := FileAccess.get_file_as_string(file)
	if now == _text: return
	var before: Variant = JSON.parse_string(_text)
	var next: Variant = JSON.parse_string(now)
	if not before is Dictionary or not next is Dictionary or _without_layouts(before) != _without_layouts(next) or JSON.stringify(before) == JSON.stringify(next): return
	_text = now
	for name_of in next.get("screens", {}):
		var elements: Array = next.screens[name_of].get("elements", [])
		if not elements.is_empty() and elements != before.screens[name_of].get("elements", []): _entry("", name_of).elements = elements
	for i in next.get("pages", []).size():
		var elements: Array = next.pages[i].get("elements", [])
		var page := _page_named(next.pages[i].name)
		if page != null and not elements.is_empty() and elements != before.pages[i].get("elements", []): page.elements = elements

var _read_at := 0

func _display(key: String) -> Variant: return data.get("display", {}).get(key, ScreenFit.DISPLAY[key])

# [the entry which holds a property, its key, its default], or nothing.
func _find(path: StringName) -> Array:
	var part := path.get_slice("/", 0)
	var key := path.get_slice("/", 1)
	if part == "game" and key in ["autosave", "transition", "ending_page"]: return [data, key, UiScreens.TOP[key]]
	if part == "display": return [data.get(part, {}), key, ScreenFit.DISPLAY[key]] if ScreenFit.DISPLAY.has(key) else []
	if part in ["dialog", "story_buttons"]:
		var defaults: Dictionary = UiScreens.DIALOG if part == "dialog" else UiScreens.STORY_BUTTONS
		return [data.get(part, {}), key, defaults[key]] if defaults.has(key) else []
	for name_of in UiScreens.SCREENS:
		if name_of.to_lower() == part and UiScreens.initial(name_of).has(key): return [_screen(name_of), key, UiScreens.initial(name_of)[key]]
	return []

func _get(property: StringName) -> Variant:
	if property == &"show_screen": return shown
	if property == &"show_page": return slide + 1
	if property == &"show_shape": return shape
	if property == &"free_layout": return not _shown_entry().get("elements", []).is_empty()
	if property == &"open_layout": return open_layout
	if property == &"book_list": return books
	if property == &"page_list": return pages
	if not str(property).contains("/") or not _loaded: return null
	if LISTS.has(str(property)): return _lists[str(property)]
	if property == &"game/ending_page": return data.get("ending_page", NO_PAGE)
	var part := property.get_slice("/", 0).capitalize()
	if property.get_slice("/", 1) == "used": return data.get("screens", {}).has(part)
	var found := _find(property)
	if found.is_empty(): return null
	var value: Variant = found[0].get(found[1], found[2])
	match found[1]:
		"background", "bars_image": return Builder.asset(value) as Texture2D
		"bars": return Color.html(value)
		"narrowest", "widest", "min_window": return Vector2(value[0], value[1])
		"music", "select_sound": return Builder.asset(value) as AudioStream
		"icons": return value.map(func(item): return Builder.asset(item))
		"distance": return Vector2(value[0], value[1])
		"languages": return "\n".join(value.map(func(item): return "%s | %s" % [item.get("name", ""), item.get("code", "")]))
		"buttons", "items": return _shown_lines(property)
	return int(value) if value is float and found[2] is int and found[1] != "music_volume" else value

func _shown_lines(property: StringName) -> PackedStringArray:
	var plan := _plan()
	if plan.is_empty():
		# With a mistake in the file, at least what it says.
		var raw: Array = _find(property)[0].get("items" if property == &"config/items" else "buttons", [])
		return PackedStringArray(raw.map(func(item): return item if item is String else "%s | %s" % [item.get("open", item.get("item", "")), item.get("text", "")]))
	if property == &"story_buttons/buttons": return _lines(plan.story_buttons.buttons, "open")
	if property == &"config/items": return _lines(plan.screens.Config.items, "item") if plan.screens.has("Config") else PackedStringArray()
	return _lines(plan.screens[property.get_slice("/", 0).capitalize()].buttons, "open")

func _set(property: StringName, value: Variant) -> bool:
	if property == &"show_screen":
		shown = value
		notify_property_list_changed()
		return true
	if property == &"show_page": slide = value - 1; return true
	if property == &"show_shape": shape = value; return true
	if property == &"free_layout": set_free(value); return true
	if property == &"book_list":
		books.assign(value)
		notify_property_list_changed()
		return true
	if property == &"page_list":
		pages.assign(value)
		notify_property_list_changed()
		return true
	if not str(property).contains("/") or not _loaded: return false
	if LISTS.has(str(property)):
		_lists[str(property)] = value.duplicate()
		notify_property_list_changed()
		return true
	if property == &"game/ending_page":
		if value == NO_PAGE: data.erase("ending_page")
		else: data.ending_page = value
		return true
	var part := property.get_slice("/", 0)
	var key := property.get_slice("/", 1)
	var name_of := part.capitalize()
	if key == "used":
		var screens: Dictionary = data.get_or_add("screens", {})
		# What has been set comes back while the scene is open.
		if value: screens[name_of] = _unused.get(name_of, {})
		elif screens.has(name_of):
			_unused[name_of] = screens[name_of]
			screens.erase(name_of)
		notify_property_list_changed()
		return true
	var found := _find(property)
	if found.is_empty(): return false
	var next: Variant = value
	if value is Resource or key in ["background", "music", "select_sound", "bars_image"]: next = _place(value)
	elif key == "icons": next = value.filter(func(item): return item != null).map(_place)
	elif value is Vector2: next = [value.x, value.y]
	elif value is Color: next = "#" + value.to_html(false)
	elif key == "languages":
		next = Array(value.split("\n", false)).map(func(line): return {"name": line.get_slice("|", 0).strip_edges(), "code": line.get_slice("|", 1).strip_edges() if line.contains("|") else ""})
	elif value is PackedStringArray: next = _read_lines(value, "item" if key == "items" else "open", property)
	var entry := _entry(part, name_of)
	if key in ["buttons", "items"]:
		# The usual list also takes in the buttons of screens which are used later.
		entry.erase(key)
		if _shown_lines(property) != value: entry[key] = next
	elif UiScreens.write({"value": next}) == UiScreens.write({"value": found[2]}): entry.erase(key)
	else: entry[key] = next
	if key in ["press_twice", "fit"]: notify_property_list_changed()
	return true

var _unused := {}

# The part of the file in which an entry is written.
func _entry(part: String, name_of: String) -> Dictionary:
	if part == "game": return data
	if part in ["display", "dialog", "story_buttons"]: return data.get_or_add(part, {})
	return data.get_or_add("screens", {}).get_or_add(name_of, {})

func _read_lines(lines: PackedStringArray, key: String, property: StringName) -> Array:
	var part := property.get_slice("/", 0).capitalize()
	return Array(lines).map(func(line):
		var name_of: String = line.get_slice("|", 0).strip_edges()
		var text: String = line.get_slice("|", 1).strip_edges() if line.contains("|") else ""
		var usual: String = UiScreens.ITEMS.get(name_of, "") if key == "item" else UiScreens.STORY.get(name_of, "") if property == &"story_buttons/buttons" else UiScreens.TEXTS.get("%s/%s" % [part, name_of], "")
		if name_of == "Start" and books.size() > 1: usual = UiScreens.CHOOSE_TEXT
		for page in pages:
			if page != null and page.name == name_of: usual = page.title if not page.title.is_empty() else name_of
		return name_of if text.is_empty() or text == usual else {key: name_of, "text": text})

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray([problem]) if not problem.is_empty() else PackedStringArray()

# --- The preview

func _process(_delta: float) -> void:
	if not _loaded:
		_message.text = problem
		return
	var time := FileAccess.get_modified_time(file)
	if time != _read_at:
		_read_at = time
		_take_layouts()
	# The entries of Books and slides change without a word, so look at them.
	var now := current()
	var seen := JSON.stringify([now, shown, slide, language, shape])
	if seen == _seen: return
	_seen = seen
	if is_instance_valid(_preview):
		remove_child(_preview)
		_preview.queue_free()
	_preview = null
	var builder := Builder.new()
	builder.use(UiScreens.write(now), file)
	problem = builder.error
	update_configuration_warnings()
	_message.text = problem
	if not problem.is_empty(): return
	if not language.is_empty(): builder.data = Translations.ScreenTexts.replaced(builder.data, Translations.new().entries(file, language))
	if shown == STORY: _preview = builder.story_buttons()
	elif builder.data.screens.has(shown): _preview = builder.make(shown, clampi(slide, 0, maxi(0, _lists["startup/slides"].size() - 1)))
	else:
		_message.text = "%s is not used in this game." % shown
		return
	# The window of the chosen shape, as large as it can be shown here.
	var window: Array = SHAPES[shape]
	var layout := ScreenFit.layout(window, builder.data.display)
	var zoom := minf(size.x / window[0], size.y / window[1])
	_window = Rect2((size - Vector2(window[0], window[1]) * zoom) * 0.5, Vector2(window[0], window[1]) * zoom)
	_game = Rect2(_window.position + Vector2(layout.rect[0], layout.rect[1]) * zoom, Vector2(layout.rect[2], layout.rect[3]) * zoom)
	_bars = [Color.html(builder.data.display.bars), Builder.asset(builder.data.display.bars_image)]
	var frame := Control.new()
	var scale_of := Vector2(layout.scale[0], layout.scale[1]) * zoom
	if shown == STORY: scale_of *= builder.data.display.ui_scale / 100.0
	frame.scale = scale_of
	frame.position = _game.position
	frame.size = _game.size / scale_of
	frame.clip_contents = true
	frame.add_child(_preview)
	_preview = frame
	add_child(frame, false, INTERNAL_MODE_FRONT)
	if shown != STORY: frame.get_child(0).set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	queue_redraw()

var _window := Rect2(0, 0, 1920, 1080)
var _game := _window
var _bars := [Color.BLACK, null]

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#202428"))
	draw_rect(_window, _bars[0])
	if _bars[1] != null:
		var picture: Vector2 = _bars[1].get_size()
		var part := _window.size / maxf(_window.size.x / picture.x, _window.size.y / picture.y)
		draw_texture_rect_region(_bars[1], _window, Rect2((picture - part) * 0.5, part))
	draw_rect(_game, Color("#4a6076") if shown == STORY else Color.BLACK)

# --- Saving

func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE and Engine.is_editor_hint():
		var failed := save_file()
		if failed.is_empty(): return
		push_error(failed)
		var editor := Engine.get_singleton("EditorInterface")
		if editor != null: editor.get_editor_toaster().push_toast(failed, 2)

# Writes Screens.json. Returns what went wrong, or an empty text.
func save_file() -> String:
	if not _loaded: return problem
	_take_layouts()
	var before := FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
	if before != _text: return "%s was changed outside this scene. Close the scene without saving and open it again." % file
	var now := current()
	for key in ["display", "dialog", "story_buttons"]:
		if now.has(key) and now[key].is_empty(): now.erase(key)
	for entry in now.books:
		if entry.book.is_empty(): return "Screens.json was not saved. Choose the scene of every Book."
	for place in UiScreens.files(now):
		if place[1].contains("://"): return "Screens.json was not saved. Put the file into the Assets folder first: %s" % place[1]
	var next := UiScreens.write(now)
	var builder := Builder.new()
	if not builder.use(next, file): return "Screens.json was not saved. " + builder.error
	# Only the form differs, not what it says.
	if not before.is_empty() and JSON.stringify(JSON.parse_string(before)) == JSON.stringify(JSON.parse_string(next)): return ""
	var target := FileAccess.open(file, FileAccess.WRITE)
	if target == null: return "Cannot write " + file
	target.store_string(next)
	target.close()
	_text = next
	return ""
