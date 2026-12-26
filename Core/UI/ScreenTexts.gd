@tool
extends RefCounted
# The texts of the screens of a game, for the translation. A text is its own
# key, so that every place which says the same needs one translation.
const TEXTS := ["title", "description", "locked_description", "text", "label", "category", "back", "guide", "delete", "unknown", "question", "yes", "no", "close", "failed"]
# The settings of elements which hold a text, and those which hold several.
const ELEMENT_TEXTS := ["text", "active_text", "format", "at_once_text", "on_text", "off_text", "save_guide", "load_guide", "delete_guide", "auto_text", "empty_text",
	"overwrite_question", "load_question", "delete_question"]
const ELEMENT_LISTS := ["names"]
const LEAVE := "外部のページを開きますか？"
const RESET := "すべての設定を初めの状態に戻しますか？"
# What the parts of a screen say by themselves.
const WORDS := {
	"Load": ["自動", "まだありません", "今の場面を離れて読み込みますか？"],
	"Load/delete": ["削除するデータを選んでください", "このデータを削除しますか？\n元には戻せません。", "削除をやめる"],
	"Save": ["まだありません", "上書きしますか？"],
	"TextSpeed": ["{value} 文字/秒", "一度に表示"],
	"Speed": ["鬼おそ", "おそい", "おそめ", "ふつう", "はやめ", "はやい", "鬼はや"],
	"Quake": ["オン", "オフ"], "Fullscreen": ["オン", "オフ"], "Reset": [RESET],
}

static func key(text: String) -> String: return "screen:" + text

static func _readable(text: String) -> bool:
	return RegEx.create_from_string("\\p{L}").search(text.replace("{value}", "")) != null

# Calls each with the place and the text of everything which the file says, and
# takes what it returns.
static func _walk(value: Variant, place: String, each: Callable) -> Variant:
	if value is Array:
		return range(value.size()).map(func(i):
			var item: Variant = value[i]
			var name: String = str(i + 1)
			if item is Dictionary:
				for id in ["open", "item", "name", "book"]:
					if item.get(id) is String and not item[id].is_empty():
						name = item[id]
						break
			return _walk(item, "%s/%s" % [place, name], each))
	if not value is Dictionary: return value
	var result := {}
	for part in value:
		var here: String = part if place.is_empty() else "%s/%s" % [place, part]
		# A language is always named in itself, and actions show no text.
		if part in ["languages", "actions"]: result[part] = value[part]
		elif part == "elements": result[part] = _walk_elements(value[part], here, each)
		elif value[part] is String and (part in TEXTS or part == "name" and place.begins_with("screens/Encyclopedia/")): result[part] = each.call(here, value[part])
		else: result[part] = _walk(value[part], here, each)
	return result

static func _walk_elements(list: Array, place: String, each: Callable) -> Array:
	return list.map(func(item):
		var result: Dictionary = item.duplicate(true)
		var here := "%s/%s" % [place, item.name]
		var settings: Dictionary = result.get("settings", {})
		for key in settings:
			if key in ELEMENT_TEXTS and settings[key] is String: settings[key] = each.call("%s/%s" % [here, key], settings[key])
			elif key in ELEMENT_LISTS and settings[key] is Array: settings[key] = settings[key].map(func(text): return each.call("%s/%s" % [here, key], text))
		for action in result.get("actions", []):
			if not action.get("question", "").is_empty(): action.question = each.call(here + "/question", action.question)
			elif action.do == "OpenLink": each.call(here + "/question", LEAVE)
		if result.has("children"): result.children = _walk_elements(result.children, here, each)
		return result)

# data: as UiScreens gives it. The items are those of Core/Text/Localization.gd.
static func items(data: Dictionary) -> Array:
	var places := {}
	var add := func(place: String, text: String):
		if _readable(text): places.get_or_add(text, []).append(place)
		return text
	_walk(_shown(data), "", add)
	for screen in ["Load", "Save"]:
		if data.screens.has(screen):
			for text in WORDS[screen]: add.call("parts/" + screen, text)
	if data.screens.has("Load") and not data.screens.Load.delete.is_empty():
		for text in WORDS["Load/delete"]: add.call("parts/Load", text)
	if data.screens.has("Config"):
		for setting in data.screens.Config.items:
			for text in WORDS.get(setting.item, []): add.call("parts/Config", text)
	if data.screens.has("Gallery") and data.screens.Gallery.items.any(func(item): return item.actions.any(func(action): return action.do == "OpenLink")): add.call("parts/Gallery", LEAVE)
	return places.keys().map(func(text): return {"key": key(text), "kind": "ui", "speaker": "", "source": text, "place": places[text][0],
		# What a part says never changes, so it does not take over another text.
		"places": places[text].filter(func(place): return not place.begins_with("parts/"))})

static func _shown(data: Dictionary) -> Dictionary:
	return {"screens": data.screens, "books": data.books, "story_buttons": data.story_buttons, "dialog": data.dialog}

# The same data in another language, for a preview.
static func replaced(data: Dictionary, entries: Dictionary) -> Dictionary:
	return data.merged(_walk(_shown(data), "", func(_place, text):
		var found: String = entries[key(text)].text if entries.has(key(text)) else ""
		return found if not found.strip_edges().is_empty() else text), true)
