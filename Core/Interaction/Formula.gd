@tool
extends RefCounted

# Tokenize a small, side-effect-free language. Only literals, variable reads
# operators and the functions below reach Expression. No method calls,
# subscripts or other global APIs.
const TOKEN := r'^\s*("(?:[^"\\]|\\.)*"|(?:\d+(?:\.\d+)?)(?:[Ee][+-]?\d+)?|[a-zA-Z_]\w*|==|!=|<=|>=|&&|\|\||[-+*/%!<>(),])'
# Least and most arguments.
const FUNCTIONS := {"min": [2, 9], "max": [2, 9], "clamp": [3, 3], "round": [1, 1], "floor": [1, 1], "ceil": [1, 1], "abs": [1, 1]}
var _program := Expression.new()
var _names := PackedStringArray()
var error := ""

static func valid_name(key: String) -> bool:
	return key.is_valid_ascii_identifier() and key not in ["true", "false", "null", "and", "or", "not"]

func _init(source: String) -> void:
	var lexer := RegEx.create_from_string(TOKEN)
	var tokens := PackedStringArray()
	var inputs := PackedStringArray()
	var operand := true
	# One [function, number of arguments] for every open parenthesis.
	var open := []
	var function := ""
	var rest := source.strip_edges()
	error = "Invalid expression: " + source
	while not rest.is_empty():
		var found := lexer.search(rest)
		if found == null: return
		rest = rest.substr(found.get_end())
		var part := found.get_string(1)
		if part == "(":
			if not operand: return
			open.append([function, 1])
			function = ""
		elif part == ")":
			if operand or open.is_empty(): return
			var call: Array = open.pop_back()
			if FUNCTIONS.has(call[0]) and (call[1] < FUNCTIONS[call[0]][0] or call[1] > FUNCTIONS[call[0]][1]): return
		elif part == ",":
			if operand or open.is_empty() or open.back()[0].is_empty(): return
			open.back()[1] += 1
			operand = true
		elif operand and FUNCTIONS.has(part) and rest.strip_edges(true, false).begins_with("("):
			# The same word without a parenthesis is still a variable.
			function = part
		elif operand:
			if part not in ["-", "+", "!", "not"]:
				if part.begins_with('"'):
					var json := JSON.new()
					if json.parse(part) != OK or not json.data is String: return
					# Bind strings as data, never splice quoted text into the program.
					part = _input("", json.data, inputs)
				elif valid_name(part):
					part = _input(part, null, inputs)
				elif not part.is_valid_float() and part not in ["true", "false", "null"]:
					return
				operand = false
		else:
			if part not in ["+", "-", "*", "/", "%", "==", "!=", "<", "<=", ">", ">=", "and", "or", "&&", "||"]: return
			operand = true
		tokens.append(part)
	if operand or not open.is_empty(): return
	if _program.parse(" ".join(tokens), inputs) == OK: error = ""

var _values := []

func _input(key: String, literal: Variant, inputs: PackedStringArray) -> String:
	var symbol := "v%d" % inputs.size()
	inputs.append(symbol)
	_names.append(key)
	_values.append(literal)
	return symbol

# The variables which this expression reads.
func names() -> Array:
	return Array(_names).filter(func(name): return not name.is_empty())

func evaluate(variables: Dictionary) -> Variant:
	if not error.is_empty(): return null
	for i in _names.size():
		if _names[i].is_empty(): continue
		var value: Variant = variables.get(_names[i], false)
		if typeof(value) not in [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]: return null
		_values[i] = value
	var result: Variant = _program.execute(_values, null, false, true)
	if _program.has_execute_failed(): return null
	return result

func matches(variables: Dictionary) -> bool:
	var result: Variant = evaluate(variables)
	return result is bool and result
