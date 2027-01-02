@tool
extends RefCounted
# Texts of the authored elements below UI/Root, and their translations.
const Rules = preload("res://Core/Interaction/InputRules.gd")
const FormRules = preload("res://Core/Interaction/FormRules.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const PROPERTIES := ["text", "label", "title", "format", "placeholder", "placeholder_text", "previous_text", "restart_text",
	"pause_text", "resume_text", "next_text", "submit_text", "back_text", "missing_text", "number_text", "unknown",
	"confirm_text", "yes_text", "no_text", "sent_text", "close_text", "cancel_text", "cancel_question", "empty_text"]
# Lists with one choice per line. Values and keys stay as they are.
const LISTS := {"options": "value", "toggles": "key", "buttons": "key"}
# Lists of plain texts. The place in the list belongs to the key.
const ROWS := ["names"]
# Lists of questions or places, whose element shows another language by itself.
const NESTED := ["pages", "spots"]
const LEAVE := preload("res://Core/UI/ScreenTexts.gd").LEAVE
const UiTexts = preload("res://Core/UI/UiTexts.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
var _shown := {}
# Texts with {variables}, as {"node", "text", "now"}.
var _filled := []
var _names := RegEx.create_from_string("\\{([^{}\\n]+)\\}")

static func _readable(value: Variant) -> bool:
	return value is String and RegEx.create_from_string("\\p{L}").search(value.replace("{value}", "")) != null

# A text which the player or a link writes, not the author.
static func _is_entered(node: Node, property: String) -> bool:
	return property == "text" and (node is LineEdit or node is TextEdit or "empty_text" in node)

static func _lines(property: String, source: String) -> Array:
	return Rules.options(source) if property == "options" else FormRules.places(source) if property == "buttons" else Rules.toggles(source)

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
			if not property in node or _is_entered(node, property): continue
			if node.has_method("hidden_texts") and property in node.hidden_texts(): continue
			var key := "ui:%s:%s" % [root.get_path_to(node), property]
			if _readable(node.get(property)): result.append({"key": key, "kind": "ui", "speaker": "", "source": node.get(property)})
		for property in ROWS:
			if not property in node or not node.get(property) is PackedStringArray: continue
			for i in node.get(property).size():
				if _readable(node.get(property)[i]): result.append({"key": "ui:%s:%s:%d" % [root.get_path_to(node), property, i], "kind": "ui", "speaker": "", "source": node.get(property)[i]})
		for property in NESTED:
			for item in _nested(root, node, property):
				if _readable(item[1]): result.append({"key": item[2], "kind": "ui", "speaker": "", "source": item[1]})
		for property in LISTS:
			if not property in node or not node.get(property) is String: continue
			for line in _lines(property, node.get(property)):
				var key := _list_key("ui:%s:%s" % [root.get_path_to(node), property], property, line)
				if _readable(line.text): result.append({"key": key, "kind": "ui", "speaker": "", "source": line.text})
	return result

# [[place, text, key]]
static func _nested(root: Node, node: Node, property: String) -> Array:
	if not property in node or not "translated" in node: return []
	var plain: Array = node.get(property).filter(func(item): return item != null).map(func(item): return item.plain())
	return UiTexts.collect(property, plain).map(func(item): return [item[0], item[1], "ui:%s:%s" % [root.get_path_to(node), item[0]]])

# {text: true} of the questions of the buttons and the texts of the links.
static func messages(root: Node) -> Dictionary:
	var result := {}
	for node in [root.get_parent()] + _nodes(root):
		if node == null: continue
		if "question" in node and node.question is String and not node.question.is_empty(): result[node.question] = true
		elif "link" in node and "question" in node: result[LEAVE] = true
		if not "events" in node: continue
		for event in node.events:
			for link in node.events[event]:
				if _readable(link.get("text")): result[link.text] = true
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
		for property in ROWS:
			if property in node and node.get(property) is PackedStringArray: _shown["%d:%s" % [node.get_instance_id(), property]] = {"source": node.get(property), "text": node.get(property)}
	_find_filled(root)

func _find_filled(root: Node) -> void:
	_filled = _nodes(root).filter(func(node): return node is Label and node.text.contains("{") and not _is_entered(node, "text")).map(func(node): return {"node": node, "text": node.text, "now": node.text, "pages": _pages_around(node)})

# The Input Panel whose page a text can name.
static func _pages_around(node: Node) -> Node:
	var parent := node.get_parent()
	while parent != null and not parent.has_method("page_values"): parent = parent.get_parent()
	return parent

# Writes the values into the texts. An unknown name stays as it is written, and
# so does a text which a script has replaced.
# translate: puts the text into the language of the player first.
func fill(variables: Dictionary, translate := Callable()) -> void:
	for item in _filled:
		if not is_instance_valid(item.node) or item.node.text != item.now: continue
		var known_values: Dictionary = variables if item.pages == null else variables.merged(item.pages.page_values(), true)
		var next := ""
		var from := 0
		var text: String = translate.call(item.text) if translate.is_valid() else item.text
		for found in _names.search_all(text):
			var known: bool = known_values.has(found.get_string(1))
			next += text.substr(from, found.get_start() - from) + (Inline.value_text(known_values[found.get_string(1)]) if known else found.get_string())
			from = found.get_end()
		next += text.substr(from)
		if next == item.now: continue
		item.now = next
		item.node.text = next

func apply(root: Node, entries: Dictionary) -> void:
	# The translation belongs to the text as it was written.
	for item in _filled:
		if is_instance_valid(item.node) and item.node.text == item.now: item.node.text = item.text
	for node in _nodes(root):
		for property in NESTED:
			var texts := {}
			for item in _nested(root, node, property):
				var text := Localization.text(entries, item[2], item[1])
				if text != item[1]: texts[item[0]] = text
			if "translated" in node and property in node and node.translated != texts: node.translated = texts
		for property in PROPERTIES + LISTS.keys():
			if not property in node or not node.get(property) is String or _is_entered(node, property): continue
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
		for property in ROWS:
			if not property in node or not node.get(property) is PackedStringArray: continue
			var id := "%d:%s" % [node.get_instance_id(), property]
			var value: PackedStringArray = node.get(property)
			if _shown.has(id) and _shown[id].text != value: continue
			var source: PackedStringArray = _shown[id].source if _shown.has(id) else value
			var next := source.duplicate()
			for i in next.size(): next[i] = Localization.text(entries, "ui:%s:%s:%d" % [root.get_path_to(node), property, i], source[i])
			if next != value: node.set(property, next)
			_shown[id] = {"source": source, "text": next}
	_find_filled(root)
