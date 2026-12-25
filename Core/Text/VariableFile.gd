@tool
extends RefCounted

# Variables.yaml: groups of "name: initial value". Only this small part of
# YAML is read. The type of a variable follows from its value.
const Variables = preload("res://Core/Interaction/Variables.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const PATH := "Variables.yaml"
# In the order in which a new file lists them. The value is Save In.
const GROUPS := {"bookmark": "Bookmark", "system": "System", "shared": "Shared"}
# Names in older files. They change when the list is next edited.
const FORMER := {"reset": "bookmark", "keep": "system"}
const HEADINGS := {"bookmark": "# ブックマークごとに残す。はじめからで初期値に戻る", "system": "# ゲーム全体で残す", "shared": "# ゲームのすべてのBookで共有する"}
const NUMBER := "^[-+]?([0-9]+(\\.[0-9]*)?|\\.[0-9]+)([eE][-+]?[0-9]+)?$"

var error := ""

# Lines before an entry belong to it, so comments move and stay with their entry.
# {"lead": lines, "groups": [{"name", "lead", "line", "indent", "entries"}]}
var _tail := []

func _fail(line: int, message: String) -> void:
	if error.is_empty(): error = "%s:%d: %s" % [PATH, line, message]

func parse(text: String) -> Array:
	var items := []
	for group in _read(text):
		for entry in group.entries: items.append(entry.item)
	return Variables.normalized(items) if error.is_empty() else []

func _read(text: String) -> Array:
	error = ""
	var groups := []
	var pending := []
	var names := {}
	var lines := text.trim_prefix("\uFEFF").replace("\r\n", "\n").split("\n")
	if not lines.is_empty() and lines[-1].is_empty(): lines.remove_at(lines.size() - 1)
	for i in lines.size():
		var line := lines[i]
		var number := i + 1
		var content := line.strip_edges()
		if content.is_empty() or content.begins_with("#"):
			pending.append(line)
			continue
		var indent := line.length() - line.lstrip(" ").length()
		if line.substr(indent, 1) in ["\t", "　"]:
			_fail(number, "Indent with half-width spaces.")
			return []
		var colon := content.find(":")
		if colon < 0:
			_fail(number, "Use a half-width colon, as in \"score: 0\"." if content.contains("：") else "Expected \"name: value\".")
			return []
		var name := content.left(colon).strip_edges()
		var rest := content.substr(colon + 1)
		if indent == 0:
			name = FORMER.get(name, name)
			if not GROUPS.has(name):
				_fail(number, "Expected \"bookmark:\", \"system:\" or \"shared:\". Indent variables with two spaces.")
				return []
			if groups.any(func(group): return group.name == name):
				_fail(number, "\"%s:\" is listed twice." % name)
				return []
			if not rest.strip_edges().is_empty() and not (rest.begins_with(" ") and rest.strip_edges().begins_with("#")):
				_fail(number, "Put each variable on its own line below \"%s:\"." % name)
				return []
			groups.append({"name": name, "lead": pending, "line": line, "indent": "  ", "entries": []})
		else:
			if groups.is_empty():
				_fail(number, "Write \"bookmark:\", \"system:\" or \"shared:\" above the variables.")
				return []
			var group: Dictionary = groups[-1]
			if group.entries.is_empty(): group.indent = " ".repeat(indent)
			elif group.indent.length() != indent:
				_fail(number, "Use the same indent for every variable of a group.")
				return []
			if not Formula.valid_name(name):
				_fail(number, "Invalid variable name: " + name)
				return []
			if names.has(name):
				_fail(number, "Variable is listed twice: " + name)
				return []
			names[name] = true
			if not rest.is_empty() and rest[0] != " ":
				_fail(number, "Add a space after the colon.")
				return []
			var value := _value(rest, number)
			if not error.is_empty(): return []
			var type: String = {TYPE_STRING: "Text", TYPE_BOOL: "Bool"}.get(typeof(value.value), "Number")
			group.entries.append({"lead": pending, "line": line, "comment": value.comment,
				"item": {"name": name, "type": type, "initial": value.value, "save_in": GROUPS[group.name]}})
		pending = []
	_tail = pending
	return groups

# Splits a value from the comment behind it.
func _value(source: String, line: int) -> Dictionary:
	var text := source.strip_edges()
	if text.is_empty() or text.begins_with("#"):
		_fail(line, "Add an initial value, such as 0, false or \"\".")
		return {}
	var comment := ""
	if text[0] in ["\"", "'"]:
		var quote := text[0]
		var end := 1
		while end < text.length():
			if quote == "\"" and text[end] == "\\": end += 1
			elif text[end] == quote:
				if quote == "'" and text.substr(end + 1, 1) == "'": end += 1
				else: break
			end += 1
		var after := text.substr(end + 1)
		comment = after.strip_edges()
		if end >= text.length() or (not comment.is_empty() and not (after.begins_with(" ") and comment.begins_with("#"))):
			_fail(line, "Close the text with %s at the end." % quote)
			return {}
		var body := text.substr(1, end - 1)
		if quote == "'": return {"value": body.replace("''", "'"), "comment": comment}
		var json := JSON.new()
		if json.parse("\"" + body.replace("\t", "\\t") + "\"") != OK or not json.data is String:
			_fail(line, "Unknown \\ in the text. Write \\\\ for the character itself.")
			return {}
		return {"value": json.data, "comment": comment}
	var mark := text.find(" #")
	if mark >= 0:
		comment = text.substr(mark).strip_edges()
		text = text.left(mark).strip_edges()
	if text in ["true", "false"]: return {"value": text == "true", "comment": comment}
	if RegEx.create_from_string(NUMBER).search(text) != null:
		if text.is_valid_int(): return {"value": text.to_int(), "comment": comment}
		if is_finite(text.to_float()): return {"value": text.to_float(), "comment": comment}
	# Everything else that YAML reads in its own way needs quotes.
	if text[0] in "[]{},&*!|>%@`?-=~" or text.contains(": ") or text.ends_with(":") or text.to_lower() in ["true", "false", "null", "yes", "no", "on", "off", ".nan", ".inf", "+.inf"]:
		_fail(line, "Put the text in quotes, as in \"%s\"." % text.replace("\"", ""))
		return {}
	return {"value": text, "comment": comment}

static func _line(indent: String, item: Dictionary, comment := "") -> String:
	var value: Variant = item.initial
	# JSON strings are also YAML strings.
	var text := JSON.stringify(value) if value is String else str(value)
	return "%s%s: %s%s" % [indent, item.name, text, "" if comment.is_empty() else "  " + comment]

# The former text keeps its comments, blank lines, groups and spelling. Empty
# when a Book has no variables, so that it does not need the file.
func write(items: Array, former := "") -> String:
	var groups := _read(former)
	if not error.is_empty():
		# A broken text is never imported. Start again rather than lose the list.
		error = ""
		groups = []
		_tail = []
	var before := []
	for group in groups:
		for entry in group.entries: before.append(entry.item)
	items = Variables.normalized(items)
	if not former.is_empty() and Variables.normalized(before) == items: return former
	for name in GROUPS:
		var wanted := items.filter(func(item): return item.save_in == GROUPS[name])
		var found := groups.filter(func(group): return group.name == name)
		if found.is_empty() and not wanted.is_empty():
			var lead := [HEADINGS[name]]
			# The end of the file may hold a remark on what stands above it.
			if not groups.is_empty(): lead = _tail + ([""] if _tail.is_empty() or not _tail[-1].is_empty() else []) + lead
			elif not _tail.is_empty(): lead = _tail + lead
			_tail = []
			groups.append({"name": name, "lead": lead, "line": name + ":", "indent": "  ", "entries": []})
	var comments := {}
	for group in groups:
		for entry in group.entries: comments[entry.item.name] = entry.comment
	var result := []
	# Remarks above a removed entry often describe the ones below it as well.
	var orphans := []
	for group in groups:
		result.append_array(orphans + group.lead)
		orphans = []
		for name in FORMER:
			if group.line.begins_with(name): group.line = FORMER[name] + group.line.substr(name.length())
		result.append(group.line)
		var wanted := items.filter(func(item): return item.save_in == GROUPS[group.name])
		var used := {}
		var matches := []
		for i in wanted.size():
			var at := -1
			for j in group.entries.size():
				if group.entries[j].item.name == wanted[i].name: at = j
			# Same place, but both names are new to each other: it was renamed.
			if at < 0 and not comments.has(wanted[i].name) and i < group.entries.size():
				var name: String = group.entries[i].item.name
				if not items.any(func(item): return item.name == name): at = i
			if at >= 0: used[at] = true
			matches.append(at)
		var next := 0
		for i in wanted.size():
			var at: int = matches[i]
			while next < group.entries.size() and not used.has(next):
				orphans.append_array(group.entries[next].lead)
				next += 1
			result.append_array(orphans)
			orphans = []
			if at < 0:
				result.append(_line(group.indent, wanted[i], comments.get(wanted[i].name, "")))
				continue
			var entry: Dictionary = group.entries[at]
			result.append_array(entry.lead)
			var same: bool = Variables.normalized([entry.item]) == [wanted[i]]
			result.append(entry.line if same else _line(group.indent, wanted[i], entry.comment))
			if at == next: next += 1
		while next < group.entries.size():
			if not used.has(next): orphans.append_array(group.entries[next].lead)
			next += 1
	result.append_array(orphans + _tail)
	if items.is_empty() and not result.any(func(line): return line.strip_edges().begins_with("#") and line not in HEADINGS.values()): return ""
	return "\n".join(result) + "\n"
