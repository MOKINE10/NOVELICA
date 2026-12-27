@tool
extends RefCounted
# The texts of the screens of a game, for the translation. A text is its own
# key, so that every place which says the same needs one translation.
const TEXTS := ["title", "description", "locked_description", "yes", "no", "close", "failed"]
# The settings of elements which hold a text, and those which hold several.
const ELEMENT_TEXTS := ["text", "question", "format", "at_once_text", "on_text", "off_text", "save_guide", "load_guide", "delete_guide", "auto_text", "empty_text",
	"overwrite_question", "load_question", "delete_question", "unknown"]
const ELEMENT_LISTS := ["names"]
# The lists of entries, and the texts of one entry.
const ENTRIES := {"pictures": ["label"], "items": ["name", "title", "category", "text"], "parts": ["text"], "slides": ["text"]}
# What a list of bookmarks does not show in one of its modes.
const UNUSED := {"Load": ["save_guide", "overwrite_question"], "Save": ["load_guide", "delete_guide", "auto_text", "load_question", "delete_question"]}
const LEAVE := "外部のページを開きますか？"

static func key(text: String) -> String: return "screen:" + text

static func _readable(text: String) -> bool:
	return RegEx.create_from_string("\\p{L}").search(text.replace("{value}", "")) != null

# Calls each with the place and the text of everything which the file says, and
# takes what it returns.
static func _walk(value: Variant, place: String, each: Callable) -> Variant:
	if value is Array:
		return range(value.size()).map(func(i):
			var item: Variant = value[i]
			var name: String = item.book if item is Dictionary and item.get("book") is String and not item.book.is_empty() else str(i + 1)
			return _walk(item, "%s/%s" % [place, name], each))
	if not value is Dictionary: return value
	var result := {}
	for part in value:
		var here: String = part if place.is_empty() else "%s/%s" % [place, part]
		if part == "elements": result[part] = _walk_elements(value[part], here, each)
		elif part == "events": result[part] = _walk_events(value[part], here, each)
		elif value[part] is String and part in TEXTS: result[part] = each.call(here, value[part])
		else: result[part] = _walk(value[part], here, each)
	return result

static func _walk_elements(list: Array, place: String, each: Callable) -> Array:
	return list.map(func(item):
		var result: Dictionary = item.duplicate(true)
		var here := "%s/%s" % [place, item.name]
		var settings: Dictionary = result.get("settings", {})
		var unused: Array = UNUSED.get(settings.get("mode"), []) if item.type == "BookmarkList" else []
		for key in settings:
			if key in unused: continue
			if key in ELEMENT_TEXTS and settings[key] is String: settings[key] = each.call("%s/%s" % [here, key], settings[key])
			elif key in ELEMENT_LISTS and settings[key] is Array: settings[key] = settings[key].map(func(text): return each.call("%s/%s" % [here, key], text))
			elif ENTRIES.has(key) and settings[key] is Array:
				for i in settings[key].size():
					var entry: Dictionary = settings[key][i]
					for part in ENTRIES[key]:
						if entry.get(part) is String: entry[part] = each.call("%s/%s/%d/%s" % [here, key, i + 1, part], entry[part])
					if entry.get("on_press") == "Open Link": each.call(here + "/question", LEAVE)
		if item.type == "LinkButton" and settings.get("question", "").is_empty(): each.call(here + "/question", LEAVE)
		if result.has("events"): result.events = _walk_events(result.events, here, each)
		if result.has("children"): result.children = _walk_elements(result.children, here, each)
		return result)

# What links write into elements or tell the player.
static func _walk_events(events: Dictionary, place: String, each: Callable) -> Dictionary:
	var result := events.duplicate(true)
	for event in result:
		for i in result[event].size():
			var link: Dictionary = result[event][i]
			if link.has("text"): link.text = each.call("%s/%s/%d/text" % [place, event, i + 1], link.text)
	return result

# data: as UiScreens gives it. The items are those of Core/Text/Localization.gd.
static func items(data: Dictionary) -> Array:
	var places := {}
	var add := func(place: String, text: String):
		if _readable(text): places.get_or_add(text, []).append(place)
		return text
	_walk(_shown(data), "", add)
	return places.keys().map(func(text): return {"key": key(text), "kind": "ui", "speaker": "", "source": text, "place": places[text][0],
		"places": places[text]})

static func _shown(data: Dictionary) -> Dictionary:
	return {"screens": data.screens, "books": data.books, "dialog": data.dialog}

# The same data in another language, for a preview.
static func replaced(data: Dictionary, entries: Dictionary) -> Dictionary:
	return data.merged(_walk(_shown(data), "", func(_place, text):
		var found: String = entries[key(text)].text if entries.has(key(text)) else ""
		return found if not found.strip_edges().is_empty() else text), true)
