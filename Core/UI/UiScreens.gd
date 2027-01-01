@tool
extends RefCounted
# Reads Screens.json: the settings of a whole work, its Books and its screens.
# A screen is a list of elements, which UiFile checks. Plain data, without any
# class of an engine.

const Formula = preload("res://Core/Interaction/Formula.gd")
const ScreenFit = preload("res://Core/Layout/ScreenFit.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")

const VERSION := 3
const PATH := "Screens.json"
const Upgrade = preload("res://Core/UI/UiUpgrade.gd")

# What a screen with one of these names is for. Any other name is free.
#   Startup: comes first. Title: comes after it, and after the story.
#   Menu: opened during the story by the cancel key. Loading: while a Book loads.
const NAMED := ["Startup", "Title", "Menu", "Loading"]
# Those which the story cannot open with the Function Open Screen.
const NOT_FROM_STORY := ["Startup", "Title", "Books", "Load", "Config", "Menu", "Loading"]
const FORBIDDEN := [".", ":", "@", "/", "%", "\"", "|"]
# Screen is opened by a button. Story lies over the running story.
const ROLES := ["Screen", "Story"]
const LOCKED := ["Disabled", "Hidden"]
# What a right click does during the story. While a screen or a window is open, it
# always goes back. The cancel key opens the menu in any case.
const RIGHT_CLICK := ["Open Menu", "Hide Interface", "Nothing"]

const TOP := {"display": {}, "books": [], "ending_screen": "", "story_right_click": "Open Menu", "dialog": {}, "variables": [], "autosave": true, "transition": 0.6, "screens": {}}
const DIALOG := {"design": 1, "yes": "はい", "no": "いいえ", "close": "閉じる", "failed": "この場面を開けませんでした。"}
# What a screen has when the file leaves it out.
const SCREEN := {"role": "Screen", "over": false, "background": "", "music": "", "music_volume": 100, "press_twice": false, "icons": [], "icon_size": [96, 96], "select_sound": "", "events": {}, "elements": []}
# scene is only for Godot. Another runtime finds the work by the name in book.
const BOOK := {"book": "", "title": "", "description": "", "picture": "", "condition": "", "while_locked": "Disabled", "locked_description": "", "scene": ""}
# Texts which name a file in Assets.
const FILES := ["background", "music", "picture", "select_sound", "icons", "bars_image"]
# The same within the elements of a screen.
const ELEMENT_FILES := ["image", "font", "se", "press_sound", "sound", "arrow", "mark_images"]
const DESIGNS := 2
# The variables of the player, which every Book can share.
const VARIABLE := {"name": "", "type": "Number", "initial": 0}
const Variables = preload("res://Core/Interaction/Variables.gd")

var error := ""
# What still works, but leads nowhere, such as a button to a missing screen.
var warnings := []

# The whole game as it is to be built, with every value which the file leaves out.
func read(text: String) -> Dictionary:
	error = ""
	var parser := JSON.new()
	if parser.parse(text) != OK: return _fail("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
	return resolve(parser.data)

func resolve(data: Variant) -> Dictionary:
	error = ""
	warnings = []
	if not data is Dictionary: return _fail("Expected an object")
	var version: Variant = data.get("ui_version")
	if not (version is float or version is int) or version < 1: return _fail("ui_version is missing")
	if version > VERSION: return _fail("Needs a newer NOVELICA (ui_version %d)" % version)
	var rest: Dictionary = data.duplicate()
	rest.erase("ui_version")
	var result := _filled(rest, TOP, "")
	if not error.is_empty(): return {}
	result.display = _display(result.display)
	result.dialog = _filled(result.dialog, DIALOG, "dialog")
	result.books = _list(result.books, BOOK, "books")
	for i in result.books.size():
		var book: Dictionary = result.books[i]
		if book.book.is_empty() and book.scene.is_empty(): _fail("books/%d: book is missing" % (i + 1))
		if book.while_locked not in LOCKED: _fail("books/%d: while_locked must be one of %s" % [i + 1, ", ".join(LOCKED)])
	if result.story_right_click not in RIGHT_CLICK: _fail("story_right_click must be one of " + ", ".join(RIGHT_CLICK))
	result.variables = _variables(result.variables)
	for name in result.screens:
		if not valid_name(name): return _fail("screens/%s: a name must not be empty or have one of %s" % [name, " ".join(FORBIDDEN)])
		result.screens[name] = _filled(result.screens[name], SCREEN, "screens/" + name)
	if not error.is_empty(): return {}
	var opens: Array = result.screens.keys().filter(func(name): return result.screens[name].role == "Screen")
	if version < 2:
		for name in result.screens: _upgrade(name, result.screens[name])
	if version < 3:
		for name in result.screens: Upgrade.areas(result.screens[name].elements)
	for name in result.screens: _finish_screen(name, result.screens[name], opens)
	if not result.ending_screen.is_empty() and result.ending_screen not in opens: warnings.append("ending_screen: there is no screen " + result.ending_screen)
	return result if error.is_empty() else {}

# With save_in, as Variables.gd has them.
func _variables(list: Array) -> Array:
	for item in list:
		if not item is Dictionary or item.keys().any(func(key): return not VARIABLE.has(key)): _fail("variables: an entry has name, type and initial"); return []
	var result := Variables.normalized(list.map(func(item): return item.merged({"save_in": "Shared"})))
	var problem := Variables.validate(result)
	if not problem.is_empty(): _fail("variables: " + problem)
	return result

func _upgrade(name: String, screen: Dictionary) -> void:
	var upgrade := Upgrade.new()
	screen.elements = upgrade.elements(screen.elements, true)
	screen.events = screen.events.merged(upgrade.events, true)
	for item in upgrade.lost: warnings.append("screens/%s/elements/%s has no place in this version" % [name, item])

static func valid_name(name: String) -> bool:
	return not name.is_empty() and name.strip_edges() == name and not FORBIDDEN.any(func(sign): return name.contains(sign))

func _finish_screen(name: String, screen: Dictionary, opens: Array) -> void:
	var where := "screens/" + name
	if screen.role not in ROLES: _fail("%s/role must be one of %s" % [where, ", ".join(ROLES)])
	if not screen.icons.all(func(icon): return icon is String and not icon.is_empty()): _fail(where + "/icons must name pictures")
	var file := UiFile.new()
	file.check_screen(screen.elements, where + "/elements", opens, screen.events)
	if not file.error.is_empty(): _fail(file.error)
	warnings.append_array(file.warnings)

func _fail(message: String) -> Dictionary:
	if error.is_empty(): error = message
	return {}

# All entries of defaults, with those of the file in their place.
func _filled(data: Variant, defaults: Dictionary, where: String) -> Dictionary:
	var result := defaults.duplicate(true)
	if not data is Dictionary: _fail(where + " must be an object"); return result
	for key in data:
		var place: String = key if where.is_empty() else "%s/%s" % [where, key]
		if not defaults.has(key): _fail("%s: unknown entry. Known are %s" % [place, ", ".join(defaults.keys())]); return result
		_check(data[key], defaults[key], key, place)
		result[key] = data[key]
	return result

# How the game fits into its window. The words are those of ScreenFit.
func _display(data: Dictionary) -> Dictionary:
	for key in data:
		if not ScreenFit.DISPLAY.has(key): _fail("display/%s: unknown entry. Known are %s" % [key, ", ".join(ScreenFit.DISPLAY.keys())])
	var result := ScreenFit.full(data)
	var problem := ScreenFit.problem(result)
	if not problem.is_empty(): _fail("display/" + problem)
	return result

func _check(value: Variant, like: Variant, key: String, place: String) -> void:
	if key == "design":
		if not _is_number(value) or value != floorf(value) or value < 1 or value > DESIGNS: _fail("%s must be a whole number from 1 to %d" % [place, DESIGNS])
	elif key == "icon_size":
		if not value is Array or value.size() != 2 or not value.all(_is_number): _fail(place + " needs 2 numbers")
	elif _is_number(like):
		if not _is_number(value) or value < 0: _fail(place + " must be a number from 0")
	elif typeof(value) != typeof(like):
		_fail("%s must be %s" % [place, {TYPE_STRING: "a text", TYPE_BOOL: "true or false", TYPE_ARRAY: "a list"}.get(typeof(like), "an object")])

static func _is_number(value: Variant) -> bool: return value is float or value is int

func _list(value: Array, defaults: Dictionary, where: String) -> Array:
	return range(value.size()).map(func(i):
		var entry := _filled(value[i], defaults, "%s/%d" % [where, i + 1])
		if entry.get("condition") is String and not entry.condition.strip_edges().is_empty():
			var problem := Formula.new(entry.condition).error
			if not problem.is_empty(): _fail("%s/%d/condition: %s" % [where, i + 1, problem])
		return entry)

# Every file in Assets which the game shows or plays, with its place in the data.
static func files(value: Variant, where := "", known := FILES) -> Array:
	var result := []
	if value is Array:
		for i in value.size(): result.append_array(files(value[i], "%s/%d" % [where, i + 1], known))
	elif value is Dictionary:
		for key in value:
			var place: String = key if where.is_empty() else "%s/%s" % [where, key]
			if key in ["elements", "events"]: known = FILES + ELEMENT_FILES
			if key in known and value[key] is String:
				if not value[key].is_empty(): result.append([place, value[key]])
			elif key in known and value[key] is Array:
				for file in value[key]:
					if not str(file).is_empty(): result.append([place, file])
			else: result.append_array(files(value[key], place, known))
	return result

# What a file needs to have for these screens. Older ones can read all below 3.
static func version_for(screens: Dictionary) -> int:
	return maxi(2, screens.values().map(func(screen): return UiFile.version_for(screen.get("elements", []))).max()) if not screens.is_empty() else 2

static func write(data: Dictionary) -> String: return _write(data, "") + "\n"

static func _write(value: Variant, indent: String) -> String:
	if value is float and value == floorf(value): return str(int(value))
	# Short lists of numbers and texts do not take lines of their own.
	var open: bool = value is Dictionary and value.values().any(func(item): return item is Dictionary or item is Array and item.any(func(part): return part is Dictionary))
	open = open or value is Array and value.any(func(item): return item is Dictionary)
	var parts := []
	if value is Dictionary: parts = value.keys().map(func(key): return "%s: %s" % [JSON.stringify(key), _write(value[key], indent + "\t")])
	elif value is Array: parts = value.map(func(item): return _write(item, indent + "\t"))
	else: return JSON.stringify(value)
	var marks := "{}" if value is Dictionary else "[]"
	if not open or parts.is_empty(): return marks[0] + ", ".join(parts) + marks[1]
	return "%s\n%s\n%s%s" % [marks[0], ",\n".join(parts.map(func(part): return indent + "\t" + part)), indent, marks[1]]
