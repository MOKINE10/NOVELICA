@tool
extends RefCounted
# The texts inside lists of settings, such as the questions of a form, for the
# translation. A place is the way through the lists, with the name of an entry
# where it has one: pages/0/questions/age/label.
const Rules = preload("res://Core/Interaction/InputRules.gd")
const TEXTS := ["title", "text", "label", "placeholder"]
# What an action says is translated by itself.
const ACTIONS := "actions"
# Questions whose options have a key instead of a value.
const KEYED := ["Toggle", "Scene"]

static func _name_of(item: Dictionary, index: int) -> String:
	return item.name if item.get("name") is String and not item.name.is_empty() else str(index)

static func _lines(item: Dictionary) -> Array:
	return Rules.toggles(item.options) if item.get("type") in KEYED else Rules.options(item.options)

# One key for every line. Lines with the same value are counted: 0, 0#2, 0#3.
static func _keys(lines: Array) -> Array:
	var seen := {}
	return lines.map(func(line):
		var key := str(line.get("value", line.get("key", "")))
		seen[key] = seen.get(key, 0) + 1
		return key if seen[key] == 1 else "%s#%d" % [key, seen[key]])

# [[place, text]]
static func collect(place: String, data: Array) -> Array:
	var result := []
	for i in data.size():
		var item: Dictionary = data[i]
		var here := "%s/%s" % [place, _name_of(item, i)]
		for key in item:
			if key == ACTIONS: continue
			if item[key] is Array: result.append_array(collect(here + "/" + key, item[key]))
			elif key in TEXTS and item[key] is String and not item[key].is_empty(): result.append([here + "/" + key, item[key]])
			elif key == "options" and item[key] is String:
				var found := _lines(item)
				var keys := _keys(found)
				for n in found.size(): result.append(["%s/options/%s" % [here, keys[n]], found[n].text])
	return result

# texts: {place: text}. Values, keys and names stay as they are.
static func replaced(place: String, data: Array, texts: Dictionary) -> Array:
	return range(data.size()).map(func(i):
		var item: Dictionary = data[i].duplicate()
		var here := "%s/%s" % [place, _name_of(item, i)]
		for key in item:
			if key == ACTIONS: continue
			if item[key] is Array: item[key] = replaced(here + "/" + key, item[key], texts)
			elif key in TEXTS and item[key] is String: item[key] = texts.get(here + "/" + key, item[key])
			elif key == "options" and item[key] is String:
				var lines := PackedStringArray()
				var found := _lines(item)
				var keys := _keys(found)
				for n in found.size():
					var line: Dictionary = found[n]
					var text: String = texts.get("%s/options/%s" % [here, keys[n]], line.text).replace("\n", " ")
					if item.get("type") in KEYED: lines.append(("[x] " if line.on else "") + text + ("" if line.key.is_empty() else " | " + line.key))
					else: lines.append("%s | %s" % [text, "\"%s\"" % line.value if line.value is String else str(line.value)])
				item[key] = "\n".join(lines)
		return item)
