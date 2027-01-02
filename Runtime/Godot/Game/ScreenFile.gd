@tool
extends RefCounted
# Carries a NovelicaPlayer over to Screens.json and back: its settings, its
# Books and its screens with their elements.
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const ScreenFit = preload("res://Core/Layout/ScreenFit.gd")
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const Screen = preload("res://Runtime/Godot/Game/Screen.gd")
const BookEntry = preload("res://Runtime/Godot/Game/BookEntry.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const NEW := {"ui_version": UiScreens.VERSION, "books": [], "screens": {}}

var error := ""
# {name of a screen: what only Godot has there}, after an export.
var only_godot := {}

# --- From the file into the nodes

# Makes the player agree with the text. Screens and Books which are not in it go,
# and so do elements, but nothing which only Godot knows on a screen that stays.
func apply(player: Node, text: String) -> bool:
	error = ""
	# Nothing is touched when a part of it cannot be built.
	var builder := Builder.new()
	if not builder.use(text if not text.strip_edges().is_empty() else JSON.stringify(NEW), UiScreens.PATH):
		error = builder.error
		return false
	var plan := builder.data
	_apply_settings(player, plan)
	for child in player.get_children():
		if child is BookEntry or child is Screen and not plan.screens.has(str(child.name)):
			player.remove_child(child)
			child.queue_free()
	for name in plan.screens:
		var screen: Node = player.get_node_or_null(NodePath(name))
		if screen == null:
			screen = Screen.new()
			screen.name = name
			player.add_child(screen)
		if screen is Screen: apply_entry(screen, plan.screens[name])
		if not error.is_empty(): return false
	for item in plan.books: player.add_child(book_node(item), true)
	return true

static func book_node(item: Dictionary) -> BookEntry:
	var entry := BookEntry.new()
	entry.name = item.book if not item.book.is_empty() else item.scene.get_file().get_basename()
	entry.book_scene = item.scene if not item.scene.is_empty() else Builder.BOOK_SCENES + item.book + ".tscn"
	for key in ["title", "description", "condition", "while_locked", "locked_description"]: entry.set(key, item[key])
	entry.picture = Builder.asset(item.picture) as Texture2D
	return entry

static func _apply_settings(player: Node, plan: Dictionary) -> void:
	var display: Dictionary = plan.display
	player.screen_size = Vector2i(int(display.size[0]), int(display.size[1]))
	player.fit = display.fit
	player.pictures = display.pictures
	player.ui_scale = display.ui_scale
	for key in ["narrowest", "widest", "min_window"]: player.set(key, Vector2(display[key][0], display[key][1]))
	player.bars = Color.html(display.bars)
	player.bars_image_tint = Color.html(display.bars_image_tint)
	player.bars_image_mode = display.bars_image_mode
	player.bars_image = Builder.asset(display.bars_image) as Texture2D
	player.autosave = plan.autosave
	player.variable_definitions = plan.variables
	player.transition = plan.transition
	player.ending_screen = plan.ending_screen
	player.story_right_click = plan.story_right_click
	player.dialog_design = int(plan.dialog.design)
	for key in ["yes", "no", "close", "failed"]: player.set(key + "_text", plan.dialog[key])

# entry: with every value which the file leaves out, as UiScreens gives it.
func apply_entry(screen: Screen, entry: Dictionary) -> void:
	for key in UiScreens.SCREEN:
		var value: Variant = entry[key]
		match key:
			"elements", "events": pass
			"icons":
				var icons: Array[Texture2D] = []
				icons.assign(value.map(func(item): return Builder.asset(item) as Texture2D))
				screen.icons = icons
			"icon_size": screen.icon_size = Vector2(value[0], value[1])
			_: screen.set(key, Builder.asset(value) if key in UiScreens.FILES else value)
	var elements := Elements.new()
	if Elements.plain(elements.export_screen(screen)) != Elements.plain(entry.elements): elements.build(screen, entry.elements)
	elements.apply_events(screen, "", entry.events)
	if not elements.error.is_empty(): error = "%s/elements/%s" % [screen.name, elements.error]

# --- From the nodes into the file

# Everything as it would be written now, without what has its usual value.
func export(player: Node) -> Dictionary:
	only_godot = {}
	var result := {"ui_version": UiScreens.VERSION}
	var display := _display(player)
	if not display.is_empty(): result.display = display
	result.books = player.get_children().filter(func(child): return child is BookEntry).map(_book)
	for key in ["ending_screen", "story_right_click", "autosave", "transition"]:
		if player.get(key) != UiScreens.TOP[key]: result[key] = player.get(key)
	var dialog := _changed({"design": player.dialog_design, "yes": player.yes_text, "no": player.no_text, "close": player.close_text, "failed": player.failed_text}, UiScreens.DIALOG)
	if not dialog.is_empty(): result.dialog = dialog
	if not player.variable_definitions.is_empty(): result.variables = player.variable_definitions.map(func(item): return {"name": item.name, "type": item.type, "initial": item.initial})
	result.screens = {}
	for child in player.get_children():
		if child is Screen: result.screens[str(child.name)] = export_entry(child)
	result.ui_version = UiScreens.version_for(result.screens)
	return result

static func _display(player: Node) -> Dictionary:
	var now := {"size": [player.screen_size.x, player.screen_size.y], "fit": player.fit, "pictures": player.pictures, "ui_scale": player.ui_scale, "bars": "#" + player.bars.to_html(false), "bars_image": place_of(player.bars_image), "bars_image_mode": player.bars_image_mode, "bars_image_tint": "#" + player.bars_image_tint.to_html()}
	for key in ["narrowest", "widest", "min_window"]: now[key] = [player.get(key).x, player.get(key).y]
	var result := _changed(now, ScreenFit.usual(now.size))
	if now.size != ScreenFit.DISPLAY.size: result = {"size": now.size}.merged(result)
	return result

static func _changed(now: Dictionary, usual: Dictionary) -> Dictionary:
	var result := {}
	for key in usual:
		if now.has(key) and not _same(now[key], usual[key]): result[key] = now[key]
	return result

static func _same(a: Variant, b: Variant) -> bool: return UiScreens.write({"value": a}) == UiScreens.write({"value": b})

static func place_of(asset: Resource) -> String:
	return GodotAssets.stored_path(asset.resource_path) if asset != null else ""

func export_entry(screen: Screen) -> Dictionary:
	var result := {}
	for key in UiScreens.SCREEN:
		if key in ["elements", "events"]: continue
		var value: Variant = screen.get(key)
		if key == "icons": value = value.filter(func(item): return item != null).map(place_of)
		elif key == "icon_size": value = [value.x, value.y]
		elif key in UiScreens.FILES: value = place_of(value)
		if not _same(value, UiScreens.SCREEN[key]): result[key] = value
	var elements := Elements.new()
	var events := elements.export_events(screen, "")
	if not events.is_empty(): result.events = events
	var list: Array = Elements.plain(elements.export_screen(screen))
	if not elements.only_godot.is_empty(): only_godot[str(screen.name)] = elements.only_godot
	if not list.is_empty(): result.elements = list
	return result

static func _book(item: BookEntry) -> Dictionary:
	var path := item.path()
	var found := look_at_book(path)
	if Engine.is_editor_hint() and item.book_size != found[1]: item.book_size = found[1]
	var entry := {"book": found[0]}
	if path != Builder.BOOK_SCENES + entry.book + ".tscn": entry.scene = path
	for key in UiScreens.BOOK:
		if key in ["book", "scene"]: continue
		var value: Variant = place_of(item.picture) if key == "picture" else item.get(key)
		if value != UiScreens.BOOK[key]: entry[key] = value
	return entry

# The name of a Book by its scene, remembered because opening a scene takes time.
static var _names := {}
static func book_of(path: String) -> String: return look_at_book(path)[0]

# [name, size]
static func look_at_book(path: String) -> Array:
	if path.is_empty() or not ResourceLoader.exists(path): return ["", Vector2i.ZERO]
	var time := FileAccess.get_modified_time(path)
	if _names.get(path, [0])[0] == time: return _names[path][1]
	var packed := load(path) as PackedScene
	if packed == null: return ["", Vector2i.ZERO]
	var root := packed.instantiate()
	var result := ["", Vector2i.ZERO]
	for node in [root] + root.find_children("*", "Control", true, false):
		if "text_data_directory" in node and node.has_method("restore_bookmark"):
			result = [Paths.book_name(node), node.screen_size]
			break
	root.free()
	_names[path] = [time, result]
	return result

# The entries in the order in which the file had them.
static func ordered(now: Variant, before: Variant) -> Variant:
	if now is Array and before is Array: return range(now.size()).map(func(i): return ordered(now[i], before[i]) if i < before.size() else now[i])
	if not now is Dictionary or not before is Dictionary: return now
	var result := {}
	for key in before:
		if now.has(key): result[key] = ordered(now[key], before[key])
	for key in now:
		if not result.has(key): result[key] = now[key]
	return result

# Whether two texts of the file say the same.
static func same(a: String, b: String) -> bool:
	return JSON.stringify(_all(a), "", true) == JSON.stringify(_all(b), "", true)

static func version_of(text: String) -> int:
	var data: Variant = JSON.parse_string(text)
	return int(data.get("ui_version", 0)) if data is Dictionary else 0

static func _all(text: String) -> Dictionary:
	return JSON.parse_string(JSON.stringify(UiScreens.new().read(text)))

# What the last text_of has found, as UiScreens.warnings.
var warnings := []

# What is written for the player, or an empty text and an error.
func text_of(player: Node, before := "") -> String:
	error = ""
	var now := export(player)
	for entry in now.books:
		if entry.book.is_empty():
			error = "Choose the scene of every Book."
			return ""
	for place in UiScreens.files(now):
		if place[1].contains("://"):
			error = "Put the file into the Assets folder first: " + place[1]
			return ""
	var known: Variant = JSON.parse_string(before) if not before.is_empty() else null
	var text := UiScreens.write(ordered(now, known))
	var builder := Builder.new()
	if not builder.use(text, UiScreens.PATH): error = builder.error
	warnings = builder.warnings
	return text if error.is_empty() else ""
