@tool
extends RefCounted
# Reads Screens.json: which screens a game has and what they show. Which ones
# there can be, and where their buttons lead, is the same for every game. An
# author leaves out what is not needed. Plain data, without any class of an engine.

const Formula = preload("res://Core/Interaction/Formula.gd")

const ScreenFit = preload("res://Core/Layout/ScreenFit.gd")

const VERSION := 1
const PATH := "Screens.json"

# These are all screens there can be, besides any number of pages with own names.
const SCREENS := ["Startup", "Title", "Books", "Load", "Save", "Gallery", "Encyclopedia", "Config", "Menu", "Loading"]
const PAGE_KIND := "Page"
# A game always has these, also when the file does not mention them.
const NEEDED := ["Title", "Menu"]
# What the buttons of a screen can open or do, and every page. Start chooses a
# Book, or begins the only one.
const BUTTONS := {"Title": ["Start", "Load", "Gallery", "Encyclopedia", "Config", "Quit"], "Menu": ["Back", "Save", "Load", "Gallery", "Encyclopedia", "Config", "Title"]}
# Without a list of its own a screen has all of them but these. The pages come
# before this button of the title. The one after the story is not among them.
const NOT_USUAL := {"Title": [], "Menu": ["Gallery"]}
const PAGES_BEFORE := "Config"
# What the story can open with the Function Open Screen, besides the pages.
const FROM_STORY := ["Save", "Gallery", "Encyclopedia"]
# What an item of the gallery can open, besides the pages.
const FROM_GALLERY := ["Gallery", "Encyclopedia"]
const TEXTS := {"Title/Start": "はじめから", "Title/Load": "つづきから", "Title/Gallery": "ギャラリー", "Title/Encyclopedia": "図鑑", "Title/Config": "コンフィグ", "Title/Quit": "終了",
	"Menu/Back": "続ける", "Menu/Save": "セーブ", "Menu/Load": "ロード", "Menu/Gallery": "ギャラリー", "Menu/Encyclopedia": "図鑑", "Menu/Config": "コンフィグ", "Menu/Title": "タイトルへ"}
const CHOOSE_TEXT := "話を選ぶ"
const TITLE_QUESTION := "タイトルに戻りますか？"
# The buttons over the running story.
const STORY := {"Menu": "メニュー", "Hide": "隠す"}
const CORNERS := ["top_left", "top_right", "bottom_left", "bottom_right"]
# The settings of the player, in their order.
const ITEMS := {"Master": "全体", "BGM": "BGM", "Ambient": "環境音", "Voice": "声", "SE": "効果音", "Video": "動画",
	"TextSpeed": "文字の速さ", "Speed": "再生の速さ", "Language": "言語", "Quake": "本文の揺れ", "Fullscreen": "全画面", "UIScale": "文字とボタンの大きさ", "Reset": "初期設定に戻す"}
# A game shows these only when its file names them.
const EXTRA_ITEMS := ["UIScale"]
const LANGUAGES := [{"name": "日本語", "code": ""}, {"name": "English", "code": "en"}]
# Screens on which an author can put elements freely, besides the pages.
const FREE := ["Title", "Menu", "Books", "Load", "Save", "Config", "Loading"]
# Screens which can show the one below them.
const OVER := ["Menu", "Books", "Load", "Save", "Gallery", "Encyclopedia", "Config"]
const LOCKED := ["Disabled", "Hidden"]
# Unknown shows only that there is something.
const LOCKED_ITEMS := ["Unknown", "Disabled", "Hidden"]

const COMMON := {"title": "", "design": 1, "background": "", "music": "", "music_volume": 100}
# What a screen has besides, with the value it has when the file leaves it out.
const SETTINGS := {
	"Startup": {"slides": [], "seconds": 2, "fade": 0.4},
	"Title": {"buttons": [], "press_twice": false, "icons": [], "select_sound": ""},
	"Books": {"title": "話を選ぶ", "list_design": 1, "back": "戻る"},
	"Load": {"title": "ロード", "list_design": 1, "back": "戻る", "slots": 12, "guide": "読み込むデータを選んでください", "delete": "データを削除する"},
	"Save": {"title": "セーブ", "list_design": 1, "back": "戻る", "slots": 12, "guide": "保存する場所を選んでください"},
	"Gallery": {"title": "ギャラリー", "list_design": 1, "back": "戻る", "items": [], "while_locked": "Disabled", "unknown": "？？？"},
	"Encyclopedia": {"title": "図鑑", "list_design": 1, "back": "戻る", "entries": [], "while_locked": "Unknown", "unknown": "？？？"},
	"Config": {"title": "コンフィグ", "list_design": 1, "back": "戻る", "items": [], "languages": LANGUAGES},
	"Menu": {"design": 2, "buttons": []},
	"Loading": {"design": 2, "text": "読み込み中"},
}
const TOP := {"display": {}, "books": [], "pages": [], "ending_page": "", "story_buttons": {}, "dialog": {}, "autosave": true, "transition": 0.6, "screens": {}}
const DIALOG := {"design": 1, "yes": "はい", "no": "いいえ", "close": "閉じる", "failed": "この場面を開けませんでした。"}
const STORY_BUTTONS := {"design": 1, "corner": "top_left", "distance": [40, 30], "buttons": []}
# scene is only for Godot. Another runtime finds the work by the name in book.
const BOOK := {"book": "", "title": "", "description": "", "picture": "", "condition": "", "while_locked": "Disabled", "locked_description": "", "scene": ""}
const SLIDE := {"text": "", "picture": "", "design": 1}
# text comes first, then the parts, each with its picture above its text.
const PAGE := {"name": "", "title": "", "text": "", "parts": [], "design": 1, "list_design": 1, "back": "戻る", "background": "", "music": "", "music_volume": 100, "over": false, "elements": []}
const PART := {"picture": "", "text": ""}
# Without actions a press shows the picture of the item.
const ITEM := {"label": "", "picture": "", "condition": "", "actions": []}
const ENTRY := {"name": "", "title": "", "category": "", "picture": "", "text": "", "condition": ""}
const ACTIONS := {"ShowImage": "picture", "Open": "target", "OpenLink": "link"}
const UiActions = preload("res://Core/UI/UiActions.gd")
# Texts which name a file in Assets.
const FILES := ["background", "music", "picture", "select_sound", "icons", "bars_image"]
# The same within the elements of a screen.
const ELEMENT_FILES := ["image", "font", "press_sound", "sound"]
const UiFile = preload("res://Core/UI/UiFile.gd")
const DESIGNS := 2

var error := ""

static func initial(screen: String) -> Dictionary:
	var result := COMMON.merged(SETTINGS[screen], true).duplicate(true)
	if screen in OVER: result.over = false
	if screen in FREE: result.elements = []
	return result

# The whole game as it is to be built, with every value which the file leaves out.
func read(text: String) -> Dictionary:
	error = ""
	var parser := JSON.new()
	if parser.parse(text) != OK: return _fail("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
	return resolve(parser.data)

func resolve(data: Variant) -> Dictionary:
	error = ""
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
	result.pages = _list(result.pages, PAGE, "pages")
	var pages := _page_names(result.pages)
	for i in result.books.size():
		var book: Dictionary = result.books[i]
		if book.book.is_empty() and book.scene.is_empty(): _fail("books/%d: book is missing" % (i + 1))
		if book.while_locked not in LOCKED: _fail("books/%d: while_locked must be one of %s" % [i + 1, ", ".join(LOCKED)])
	var given: Dictionary = result.screens
	result.screens = {}
	for name in given:
		if name not in SCREENS: return _fail("screens/%s: unknown screen. Known are %s" % [name, ", ".join(SCREENS)])
	for name in SCREENS:
		if not given.has(name) and name not in NEEDED and not (name == "Books" and result.books.size() > 1): continue
		var entry: Variant = given.get(name, {})
		if not entry is Dictionary: return _fail("screens/%s must be an object" % name)
		result.screens[name] = _filled(entry, initial(name), "screens/" + name)
	for page in result.pages:
		result.screens[page.name] = page
		page.kind = PAGE_KIND
		page.parts = _list(page.parts, PART, "pages/%s/parts" % page.name)
	result.pages = pages
	if not result.ending_page.is_empty() and result.ending_page not in pages: _fail("ending_page: there is no page " + result.ending_page)
	if not error.is_empty(): return {}
	if result.screens.has("Save") and not result.screens.has("Load"): return _fail("screens/Save: needs the screen Load, which opens what has been saved")
	# One Book is started without choosing.
	if result.books.size() < 2: result.screens.erase("Books")
	for name in SCREENS:
		if result.screens.has(name): _finish_screen(name, result, given.get(name, {}))
	for name in result.screens: _check_elements(name, result)
	result.story_buttons = _story(result.story_buttons)
	return result if error.is_empty() else {}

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
	var result := ScreenFit.DISPLAY.merged(data, true).duplicate(true)
	var problem := ScreenFit.problem(result)
	if not problem.is_empty(): _fail("display/" + problem)
	return result

func _check(value: Variant, like: Variant, key: String, place: String) -> void:
	if key.ends_with("design"):
		if not _is_number(value) or value != floorf(value) or value < 1 or value > DESIGNS: _fail("%s must be a whole number from 1 to %d" % [place, DESIGNS])
	elif key == "slots":
		if not _is_number(value) or value != floorf(value) or value < 1 or value > 100: _fail(place + " must be a whole number from 1 to 100")
	elif key == "distance":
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

# A page is named like a screen, so it cannot have the name of another one.
func _page_names(pages: Array) -> Array:
	var result := []
	var others: Array = SCREENS + BUTTONS.Title + BUTTONS.Menu + STORY.keys() + ["StoryButtons"]
	for i in pages.size():
		var name: Variant = pages[i].name
		if not name is String: return []
		if name.strip_edges() != name or name.is_empty() or Array(FORBIDDEN).any(func(sign): return name.contains(sign)): _fail("pages/%d: name is missing or has one of %s" % [i + 1, " ".join(FORBIDDEN)])
		elif name in others: _fail("pages/%d: %s is the name of a screen or a button" % [i + 1, name])
		elif name in result: _fail("pages/%d: %s is there twice" % [i + 1, name])
		result.append(name)
	return result

const FORBIDDEN := [".", ":", "@", "/", "%", "\"", "|"]

func _finish_screen(name: String, all: Dictionary, given: Dictionary) -> void:
	var screen: Dictionary = all.screens[name]
	var where := "screens/" + name
	match name:
		"Startup": screen.slides = _list(screen.slides, SLIDE, where + "/slides")
		"Title", "Menu":
			if not screen.get("icons", []).all(func(icon): return icon is String and not icon.is_empty()): _fail(where + "/icons must name pictures")
			screen.buttons = _buttons(name, screen.buttons if given.has("buttons") else _usual_buttons(name, all), all, where + "/buttons")
		"Gallery":
			_locked(screen, where)
			screen.items = _list(screen.items, ITEM, where + "/items")
			for i in screen.items.size(): _finish_item(screen.items[i], all, "%s/items/%d" % [where, i + 1])
		"Encyclopedia":
			_locked(screen, where)
			screen.entries = _list(screen.entries, ENTRY, where + "/entries")
			for i in screen.entries.size():
				if str(screen.entries[i].name).is_empty(): _fail("%s/entries/%d: name is missing" % [where, i + 1])
		"Config":
			screen.languages = _list(screen.languages, {"name": "", "code": ""}, where + "/languages")
			screen.items = _named(screen.items if given.has("items") else ITEMS.keys().filter(func(item): return item not in EXTRA_ITEMS), "item", ITEMS, where + "/items")

func _check_elements(name: String, all: Dictionary) -> void:
	if all.screens[name].get("elements", []).is_empty(): return
	var file := UiFile.new()
	file.check_screen(all.screens[name].elements, ("pages/%s/elements" if name in all.pages else "screens/%s/elements") % name, all.screens.keys())
	if not file.error.is_empty(): _fail(file.error)

# Elements with which an author can begin: the title and the buttons which the
# frame of the screen has.
static func starter(name: String, all: Dictionary) -> Array:
	var screen: Dictionary = all.screens[name]
	var result := [{"name": "Back", "type": "Box", "place": {"anchor": [0, 0, 1, 1], "offset": [0, 0, 0, 0]}, "settings": {"color": "#0d172beb"}}]
	if not screen.background.is_empty(): result = []
	if not screen.get("title", "").is_empty():
		result.append({"name": "Title", "type": "Text", "place": {"offset": [160, 120, 1760, 240]}, "settings": {"text": screen.title, "align": ["center", "center"], "font_size": 72, "color": "#ffffff"}})
	if name == "Books": result.append({"name": "List", "type": "BookList", "place": {"offset": [160, 260, 1760, 900]}, "settings": {"sizing": "Design"}})
	elif name in ["Load", "Save"]: result.append({"name": "List", "type": "BookmarkList", "place": {"offset": [100, 240, 1820, 900]}, "settings": {"sizing": "Design", "mode": name, "slots": screen.slots}})
	elif name == "Config": result.append_array(_setting_elements(screen))
	elif name in all.pages: result.append({"name": "Text", "type": "Text", "place": {"offset": [160, 260, 1760, 900]}, "settings": {"text": screen.text, "wrap": true, "font_size": 32, "color": "#ffffff"}})
	var buttons: Array = screen.get("buttons", [])
	if buttons.is_empty() and name != "Loading": buttons = [{"open": "Back", "text": screen.get("back", "戻る")}]
	for i in buttons.size():
		var open: String = buttons[i].open
		var action := {"do": "Open", "target": open}
		if open == "Start": action = {"do": "Open", "target": "Books"} if all.screens.has("Books") else {"do": "NewGame"}
		elif open in ["Back", "Title", "Quit"]: action = {"do": open}
		if not buttons[i].get("question", "").is_empty(): action.question = buttons[i].question
		var top := 1080.0 - 110.0 * (buttons.size() - i) - 30.0
		result.append({"name": open + "Button", "type": "Button", "place": {"offset": [700, top, 1220, top + 84]}, "settings": {"sizing": "Design", "text": buttons[i].text, "needs_bookmark": open == "Load"}, "actions": [action]})
	return result

const SETTING_ELEMENTS := {"TextSpeed": "TextSpeedSlider", "Speed": "SpeedSlider", "Language": "LanguageButtons", "Quake": "SettingToggle", "Fullscreen": "SettingToggle"}

static func _setting_elements(screen: Dictionary) -> Array:
	var result := []
	var items: Array = screen.items.filter(func(item): return item.item not in ["Reset", "UIScale"])
	for i in items.size():
		var left := 120.0 + 860.0 * (i / 6)
		var top := 250.0 + 110.0 * (i % 6)
		result.append({"name": items[i].item + "Name", "type": "Text", "place": {"offset": [left, top, left + 220, top + 80]}, "settings": {"text": items[i].text, "align": ["start", "center"], "font_size": 28, "color": "#ffffff"}})
		var settings := {}
		match items[i].item:
			"Language": settings.languages = "\n".join(screen.languages.map(func(entry): return "%s | %s" % [entry.name, entry.code]))
			"Quake": settings.setting = "Override"
			"Fullscreen", "TextSpeed", "Speed": pass
			_: settings.kind = items[i].item
		result.append({"name": items[i].item, "type": SETTING_ELEMENTS.get(items[i].item, "VolumeSlider"), "place": {"offset": [left + 240, top, left + 760, top + 80]}, "settings": settings})
	return result

func _locked(screen: Dictionary, where: String) -> void:
	if screen.while_locked not in LOCKED_ITEMS: _fail("%s/while_locked must be one of %s" % [where, ", ".join(LOCKED_ITEMS)])

func _finish_item(item: Dictionary, all: Dictionary, where: String) -> void:
	if not error.is_empty(): return
	if item.label.is_empty() and item.picture.is_empty(): _fail(where + ": needs a picture or a label"); return
	if item.actions.is_empty() and not item.picture.is_empty(): item.actions = [{"do": "ShowImage", "picture": item.picture}]
	if item.actions.size() != 1: _fail(where + "/actions needs one action"); return
	var action: Variant = item.actions[0]
	if not action is Dictionary or not ACTIONS.has(action.get("do")): _fail("%s/actions: do must be one of %s" % [where, ", ".join(ACTIONS.keys())]); return
	var key: String = ACTIONS[action.do]
	if action.size() != 2 or not action.get(key) is String or action[key].is_empty(): _fail("%s/actions: %s needs only %s" % [where, action.do, key]); return
	if action.do == "OpenLink" and not UiActions.validate([action]).is_empty(): _fail("%s/actions: %s" % [where, UiActions.validate([action])])
	if action.do == "Open" and not (action.target in all.pages or action.target in FROM_GALLERY and all.screens.has(action.target)): _fail("%s/actions: this game has no page or screen %s to open" % [where, action.target])

static func _usual_buttons(name: String, all: Dictionary) -> Array:
	var result: Array = BUTTONS[name].filter(func(button): return button not in NOT_USUAL[name])
	if name == "Title":
		var at := result.find(PAGES_BEFORE)
		for page in all.pages:
			if page == all.ending_page: continue
			result.insert(at, page)
			at += 1
	return result

# [{"open", "text", "question"}] without those whose screen this game leaves out.
func _buttons(name: String, wanted: Array, all: Dictionary, where: String) -> Array:
	var texts := {}
	for button in BUTTONS[name]: texts[button] = TEXTS["%s/%s" % [name, button]]
	for page in all.pages: texts[page] = all.screens[page].title if not all.screens[page].title.is_empty() else page
	if texts.has("Start") and all.screens.has("Books"): texts.Start = CHOOSE_TEXT
	var result := _named(wanted, "open", texts, where)
	if name == "Menu":
		for button in result: button.question = TITLE_QUESTION if button.open == "Title" else ""
	return result.filter(func(button): return button.open not in SCREENS or all.screens.has(button.open))

# Entries are the name alone, or {key: name, "text": ...}. No name comes twice.
func _named(entries: Array, key: String, texts: Dictionary, where: String) -> Array:
	var result := []
	var known := []
	for entry in entries:
		var item: Dictionary = {key: entry} if entry is String else entry if entry is Dictionary else {}
		var name: Variant = item.get(key)
		if not name is String or not texts.has(name): _fail("%s: unknown entry %s. Known are %s" % [where, name, ", ".join(texts.keys())]); return []
		if name in known: _fail("%s: %s is there twice" % [where, name]); return []
		for other in item:
			if other not in [key, "text"] or not item[other] is String: _fail("%s/%s: only %s and text can be given, as texts" % [where, name, key]); return []
		known.append(name)
		result.append({key: name, "text": item.get("text", texts[name])})
	return result

func _story(data: Dictionary) -> Dictionary:
	var result := _filled(data, STORY_BUTTONS, "story_buttons")
	if result.corner not in CORNERS: _fail("story_buttons/corner must be one of " + ", ".join(CORNERS))
	result.buttons = _named(result.buttons if data.has("buttons") else STORY.keys(), "open", STORY, "story_buttons/buttons")
	return result

# Every file in Assets which the game shows or plays, with its place in the data.
static func files(value: Variant, where := "", known := FILES) -> Array:
	var result := []
	if value is Array:
		for i in value.size(): result.append_array(files(value[i], "%s/%d" % [where, i + 1], known))
	elif value is Dictionary:
		for key in value:
			var place: String = key if where.is_empty() else "%s/%s" % [where, key]
			if key == "elements": known = FILES + ELEMENT_FILES
			if key in known and value[key] is String:
				if not value[key].is_empty(): result.append([place, value[key]])
			elif key in known and value[key] is Array:
				for file in value[key]:
					if not str(file).is_empty(): result.append([place, file])
			else: result.append_array(files(value[key], place, known))
	return result

static func write(data: Dictionary) -> String: return _write(data, "") + "\n"

static func _write(value: Variant, indent: String) -> String:
	if value is float and value == floorf(value): return str(int(value))
	var open: bool = value is Dictionary and value.values().any(func(item): return item is Dictionary or item is Array)
	open = open or value is Array and value.any(func(item): return item is Dictionary)
	var parts := []
	if value is Dictionary: parts = value.keys().map(func(key): return "%s: %s" % [JSON.stringify(key), _write(value[key], indent + "\t")])
	elif value is Array: parts = value.map(func(item): return _write(item, indent + "\t"))
	else: return JSON.stringify(value)
	var marks := "{}" if value is Dictionary else "[]"
	if not open or parts.is_empty(): return marks[0] + ", ".join(parts) + marks[1]
	return "%s\n%s\n%s%s" % [marks[0], ",\n".join(parts.map(func(part): return indent + "\t" + part)), indent, marks[1]]
