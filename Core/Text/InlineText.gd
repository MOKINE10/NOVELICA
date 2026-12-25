@tool
extends RefCounted

# The notation inside dialogue, speaker names and Sub Text:
#   {score}            the current value of a variable
#   x^{2}  H_{2}O      superscript and subscript, which may contain variables
#   [b]...[/b]         a decoration of one part; see SWITCHES and VALUES
#   [red]...[/red]     a color of the palette
#   [img=name]         a small picture
#   [speed=50%]...[/speed]   a share of the text speed; [nowait]...[/nowait] at once
#   [click]            waits for a click before the rest of the text
#   \{  \[b]           a plain brace, a plain tag
# Anything else stays as written: an unknown name, a tag which is never closed.
const Formula = preload("res://Core/Interaction/Formula.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
# Also take "off", which switches the setting of the whole text off.
const SWITCHES := {"b": "bold", "i": "italic", "s": "strike", "u": "underline", "dot": "dot", "edge": "edge", "shadow": "shadow", "nowait": "nowait"}
const VALUES := ["size", "font", "color", "ruby", "img", "speed"]
const CLICK := "click"
# Names for every Book. Its own palette comes first.
const COLORS := {"white": "#ffffff", "black": "#000000", "gray": "#9aa0a6", "red": "#ff5c5c", "orange": "#ff9f43", "yellow": "#ffe066",
	"green": "#63d471", "cyan": "#5fd7e8", "blue": "#5b9dff", "purple": "#b98cff", "pink": "#ff8fc4"}
const SIZE_MIN := 10.0
const SIZE_MAX := 1000.0

static func value_text(value: Variant) -> String:
	return str(Rules.number(value)) if value is float and is_finite(value) else str(value)

# Runs of {"text", "sup"} and, only where they are used:
#   sub, bold, italic, strike, underline, dot    true or false
#   edge, shadow    true, false or a color
#   size    a share of the font size
#   font, color, image    a name; a color may also be "#rrggbb"
#   ruby, ruby_id    the reading, and which runs share it
#   speed, nowait    how fast it is typed
#   click    no text, only the place to wait
# names holds the "colors", "fonts" and "images" of the Book. Neighbours always
# differ in style, so an undecorated text is one run and is shaped as a whole.
static func parse(source: String, variables: Dictionary, names := {}) -> Array:
	var runs := []
	_read(source, variables, {"sup": false}, runs, {}, names)
	return runs

static func plain(source: String, variables: Dictionary, names := {}) -> String:
	return "".join(parse(source, variables, names).map(func(run): return run.text))

# Every variable written in braces, known or not.
static func names(source: String) -> Array:
	var found := {}
	_read(source, {}, {"sup": false}, [], found, {})
	return found.keys()

# A name which [name] can use without being mistaken for something else.
static func valid_name(name: String) -> bool:
	return RegEx.create_from_string("^[^\\s\\[\\]{}=/\\\\\"#][^\\[\\]{}=/\\\\\"\\n]*$").search(name) != null and name == name.strip_edges() and not SWITCHES.has(name) and name not in VALUES and name != CLICK

# Whether a scenario line in the short form is dialogue although it starts
# with a bracket. The palette is unknown there, so a color must be closed.
static func opens_text(line: String) -> bool:
	var end := line.find("]")
	if not line.begins_with("[") or end < 0: return false
	var name := line.substr(1, end - 1).get_slice("=", 0)
	if name == "img": return line[4] == "=" and end > 5
	if line.begins_with("[click]"): return true
	if line.substr(end + 1).strip_edges().is_empty(): return false
	return SWITCHES.has(name) or name in VALUES or (valid_name(name) and line.find("[/%s]" % name, end) > 0)

static func _push(runs: Array, text: String, style: Dictionary) -> void:
	if text.is_empty(): return
	if not runs.is_empty():
		var last: Dictionary = runs.back().duplicate()
		last.erase("text")
		if last == style:
			runs.back().text += text
			return
	runs.append(style.merged({"text": text}))

static func _read(source: String, variables: Dictionary, style: Dictionary, runs: Array, found: Dictionary, names: Dictionary) -> void:
	var at := 0
	var start := 0
	while at < source.length():
		var mark := source[at]
		var next := source.substr(at + 1, 1)
		if mark == "\\" and (next == "{" or next == "[" and not _tag(source, at + 1, names).is_empty()):
			_push(runs, source.substr(start, at - start) + next, style)
			at += 2
			start = at
			continue
		if mark in ["^", "_"] and next == "{" and not style.sup and not style.has("sub"):
			var end := _close(source, at + 1)
			if end > at + 2:
				_push(runs, source.substr(start, at - start), style)
				var small := style.duplicate()
				small["sup" if mark == "^" else "sub"] = true
				_read(source.substr(at + 2, end - at - 2), variables, small, runs, found, names)
				at = end + 1
				start = at
				continue
		elif mark == "{":
			var end := source.find("}", at)
			var name := source.substr(at + 1, end - at - 1) if end > 0 else ""
			if Formula.valid_name(name):
				found[name] = true
				if variables.has(name):
					# A value is never read as notation again.
					_push(runs, source.substr(start, at - start) + value_text(variables[name]), style)
					start = end + 1
				at = end + 1
				continue
		elif mark == "[":
			var tag := _tag(source, at, names)
			var close: int = -1 if tag.is_empty() or tag.key in ["image", CLICK] else _close_tag(source, tag, names)
			if not tag.is_empty() and (tag.key in ["image", CLICK] or close >= 0):
				_push(runs, source.substr(start, at - start), style)
				if tag.key in ["image", CLICK]:
					runs.append(style.merged({"text": "", tag.key: tag.value}))
					at = tag.end
				else:
					var inner := style.duplicate()
					inner[tag.key] = tag.value
					if tag.key == "ruby":
						var reading := []
						_read(tag.value, variables, {"sup": false}, reading, found, {})
						inner.ruby = "".join(reading.map(func(run): return run.text))
						inner.ruby_id = runs.size()
					_read(source.substr(tag.end, close - tag.end), variables, inner, runs, found, names)
					at = close + tag.name.length() + 3
				start = at
				continue
		at += 1
	_push(runs, source.substr(start), style)

static func _color(name: String, names: Dictionary) -> bool:
	return names.get("colors", {}).has(name) or COLORS.has(name) or name.begins_with("#") and Color.html_is_valid(name)

# {"name", "key", "value", "end"} of an opening tag, or nothing.
static func _tag(source: String, at: int, names: Dictionary) -> Dictionary:
	var end := source.find("]", at)
	if end < 0: return {}
	var content := source.substr(at + 1, end - at - 1)
	if content.is_empty() or content.contains("\n") or content.contains("["): return {}
	var equals := content.find("=")
	var name := content if equals < 0 else content.left(equals)
	var value := "" if equals < 0 else content.substr(equals + 1).strip_edges()
	if value.length() > 1 and value.begins_with("\"") and value.ends_with("\""): value = value.substr(1, value.length() - 2)
	var result := {"name": name, "key": SWITCHES.get(name, name), "value": value, "end": end + 1}
	if equals < 0:
		if SWITCHES.has(name) or name == CLICK: result.value = true
		elif name not in VALUES and _color(name, names) and not name.begins_with("#"): result.merge({"key": "color", "value": name}, true)
		else: return {}
		return result
	if SWITCHES.has(name):
		if value == "off": result.value = false
		elif name not in ["edge", "shadow"] or not _color(value, names): return {}
		return result
	match name:
		"size", "speed":
			var share := value.trim_suffix("%")
			if not share.is_valid_float() or not (share.to_float() >= SIZE_MIN and share.to_float() <= SIZE_MAX): return {}
			result.value = share.to_float() / 100.0
		"font": if not names.get("fonts", {}).has(value): return {}
		"color": if not _color(value, names): return {}
		"ruby": if value.is_empty(): return {}
		"img":
			if not names.get("images", {}).has(value): return {}
			result.key = "image"
		_: return {}
	return result

# Where the tag is closed, skipping pairs of the same name inside it.
static func _close_tag(source: String, tag: Dictionary, names: Dictionary) -> int:
	var depth := 1
	var at: int = tag.end
	var closing := "[/%s]" % tag.name
	while true:
		at = source.find("[", at)
		if at < 0: return -1
		if source.substr(at, closing.length()) == closing:
			depth -= 1
			if depth == 0: return at
		elif source[at - 1] != "\\":
			var other := _tag(source, at, names)
			if not other.is_empty() and other.name == tag.name: depth += 1
		at += 1
	return -1

# The matching brace on the same line, or -1.
static func _close(source: String, open: int) -> int:
	var depth := 0
	var at := open
	while at < source.length():
		match source[at]:
			"\n": return -1
			"\\":
				if source.substr(at + 1, 1) == "{": at += 1
			"{": depth += 1
			"}":
				depth -= 1
				if depth == 0: return at
		at += 1
	return -1
