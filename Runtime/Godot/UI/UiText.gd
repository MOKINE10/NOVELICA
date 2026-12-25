@tool
extends RefCounted
# Texts of the authored elements below UILayer/Root, and their translations.
const Rules = preload("res://Core/Interaction/InputRules.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const PROPERTIES := ["text", "label", "title", "format", "placeholder", "placeholder_text", "previous_text", "restart_text",
	"pause_text", "resume_text", "next_text", "submit_text"]
# Lists with one choice per line. Values and keys stay as they are.
const LISTS := {"options": "value", "toggles": "key"}
var _shown := {}

static func _readable(value: Variant) -> bool:
	return value is String and RegEx.create_from_string("\\p{L}").search(value.replace("{value}", "")) != null

static func _lines(property: String, source: String) -> Array:
	return Rules.options(source) if property == "options" else Rules.toggles(source)

static func _nodes(root: Node) -> Array:
	var result := []
	for child in root.get_children():
		# Nodes made by a script while playing belong to the script.
		if child.owner == null: continue
		result.append(child)
		result.append_array(_nodes(child))
	return result

static func _list_key(key: String, property: String, line: Dictionary) -> String:
	return "%s:%s" % [key, str(line[LISTS[property]])]

static func items(root: Node) -> Array:
	var result := []
	for node in _nodes(root):
		for property in PROPERTIES:
			if not property in node or (property == "text" and (node is LineEdit or node is TextEdit)): continue
			var key := "ui:%s:%s" % [root.get_path_to(node), property]
			if _readable(node.get(property)): result.append({"key": key, "kind": "ui", "speaker": "", "source": node.get(property)})
		for property in LISTS:
			if not property in node or not node.get(property) is String: continue
			for line in _lines(property, node.get(property)):
				var key := _list_key("ui:%s:%s" % [root.get_path_to(node), property], property, line)
				if _readable(line.text): result.append({"key": key, "kind": "ui", "speaker": "", "source": line.text})
	return result

static func _translated(property: String, key: String, source: String, entries: Dictionary) -> String:
	if not LISTS.has(property): return Localization.text(entries, key, source)
	var lines := []
	for line in _lines(property, source):
		var text := Localization.text(entries, _list_key(key, property, line), line.text).replace("\n", " ")
		if property == "options": lines.append("%s | %s" % [text, "\"%s\"" % line.value if line.value is String else str(line.value)])
		else: lines.append(("[x] " if line.on else "") + text + ("" if line.key.is_empty() else " | " + line.key))
	return "\n".join(lines)

# Taken before a game script can write into the elements.
func remember(root: Node) -> void:
	for node in _nodes(root):
		for property in PROPERTIES + LISTS.keys():
			if property in node and node.get(property) is String: _shown["%d:%s" % [node.get_instance_id(), property]] = {"source": node.get(property), "text": node.get(property)}

func apply(root: Node, entries: Dictionary) -> void:
	for node in _nodes(root):
		for property in PROPERTIES + LISTS.keys():
			if not property in node or not node.get(property) is String or (property == "text" and (node is LineEdit or node is TextEdit)): continue
			var key := "ui:%s:%s" % [root.get_path_to(node), property]
			var id := "%d:%s" % [node.get_instance_id(), property]
			var value: String = node.get(property)
			# A text which the game has replaced since then is left alone.
			if _shown.has(id) and _shown[id].text != value: continue
			var source: String = _shown[id].source if _shown.has(id) else value
			var next := source if entries.is_empty() else _translated(property, key, source, entries)
			if LISTS.has(property) and _lines(property, source).all(func(line): return Localization.text(entries, _list_key(key, property, line), line.text) == line.text): next = source
			if next != value: node.set(property, next)
			_shown[id] = {"source": source, "text": next}
