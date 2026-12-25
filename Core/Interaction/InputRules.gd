@tool
extends RefCounted
# Values and text formats shared by every input. No nodes or engine input here.

static func literal(value: String) -> Variant:
	value = value.strip_edges()
	if value in ["true", "false"]: return value == "true"
	if value.is_valid_int(): return value.to_int()
	if value.is_valid_float(): return value.to_float()
	if value.length() >= 2 and value.begins_with('"') and value.ends_with('"'): return value.substr(1, value.length() - 2)
	return value

static func scalar(value: Variant) -> bool:
	return typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_STRING] or (value is float and is_finite(value))

# An answer is one scalar, or a set of named scalars such as several toggles.
static func valid_answer(value: Variant) -> bool:
	if not value is Dictionary: return scalar(value)
	for key in value:
		if not key is String or not ("a_" + key).is_valid_ascii_identifier() or not scalar(value[key]): return false
	return not value.is_empty()

static func same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b

# Named scalars become variable_key. The variable itself counts the true ones.
static func store(variables: Dictionary, variable: String, answer: Variant) -> void:
	if not answer is Dictionary:
		variables[variable] = answer
		return
	var count := 0
	for key in answer:
		variables[variable + "_" + key] = answer[key]
		if answer[key] is bool and answer[key]: count += 1
	variables[variable] = count

static func _split(line: String) -> Array:
	var at := line.rfind("|")
	return [line.strip_edges(), null] if at < 0 else [line.left(at).strip_edges(), line.substr(at + 1).strip_edges()]

# One option per line: "Text" or "Text | Value". The value is what conditions
# compare with. Unquoted true, false and numbers keep their own types.
static func options(source: String) -> Array:
	var result := []
	for line in source.split("\n"):
		if line.strip_edges().is_empty(): continue
		var parts := _split(line)
		result.append({"text": parts[0], "value": parts[0] if parts[1] == null else literal(parts[1])})
	return result

# Options of a form may share a value, such as the points for a wrong answer.
static func validate_options(source: String, shared := false) -> String:
	var found := options(source)
	if found.is_empty(): return "Add at least one option."
	var seen := {}
	for option in found:
		if option.text.is_empty(): return "An option has no text."
		if option.value is String and option.value.is_empty(): return "Missing value: " + option.text
		var key := var_to_str(option.value)
		if seen.has(key) and not shared: return "Duplicate value: " + str(option.value)
		seen[key] = true
	return ""

# One toggle per line: "Text | key". A leading [x] turns it on at first.
static func toggles(source: String) -> Array:
	var result := []
	for line in source.split("\n"):
		line = line.strip_edges()
		if line.is_empty(): continue
		var on := line.to_lower().begins_with("[x]")
		if on or line.begins_with("[ ]"): line = line.substr(3)
		var parts := _split(line)
		result.append({"text": parts[0], "key": "" if parts[1] == null else parts[1], "on": on})
	return result

static func validate_toggles(source: String) -> String:
	var found := toggles(source)
	if found.is_empty(): return "Add at least one toggle."
	var seen := {}
	for item in found:
		if item.text.is_empty(): return "A toggle has no text."
		if found.size() == 1 and item.key.is_empty(): continue
		if not ("a_" + item.key).is_valid_ascii_identifier() or item.key.is_empty(): return "Add a key in ASCII letters: " + item.text
		if seen.has(item.key): return "Duplicate key: " + item.key
		seen[item.key] = true
	return ""

# A single toggle without a key answers with one boolean.
static func toggle_answer(source: String, states: Array) -> Variant:
	var found := toggles(source)
	if found.size() == 1 and found[0].key.is_empty(): return states[0]
	var result := {}
	for i in found.size(): result[found[i].key] = states[i]
	return result

# Whole numbers stay integers, so they read naturally in text and conditions.
static func number(value: float) -> Variant:
	value = snappedf(value, 0.000001)
	return int(value) if value == floorf(value) and absf(value) < 1e15 else value

# Null means the text is not an acceptable answer yet.
static func text_answer(source: String, numeric: bool, allow_empty: bool) -> Variant:
	var text := source.strip_edges()
	if text.is_empty(): return "" if allow_empty and not numeric else null
	if not numeric: return text
	var ascii := ""
	for character in text:
		var code := character.unicode_at(0)
		# Japanese input methods often leave full-width digits and signs.
		if code >= 0xFF01 and code <= 0xFF5E: code -= 0xFEE0
		elif code == 0x2212: code = 0x2D
		ascii += char(code)
	return number(ascii.to_float()) if ascii.is_valid_float() and is_finite(ascii.to_float()) else null

static func ratio(value: Variant, low: float, high: float) -> float:
	if value is bool: value = 1.0 if value else 0.0
	if not (value is int or value is float) or high <= low: return 0.0
	return clampf((value - low) / (high - low), 0.0, 1.0)
