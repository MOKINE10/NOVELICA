@tool
extends RefCounted

# The variables of one Book: which exist, their types and their current values.
# Hosts read and write here. Everything passed in or out is plain data.
const Formula = preload("res://Core/Interaction/Formula.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
const TYPES := {"Number": 0, "Text": "", "Bool": false}
# Bookmark: starts with the initial value and belongs to one run through the
# story. System: one value for the whole game, which no run takes back. Shared:
# as System, but the same for every Book of a game which lists the name.
const PLACES := ["Bookmark", "System", "Shared"]
const OPERATIONS := ["Set", "Add", "Subtract", "Multiply", "Divide"]

# Shared by reference with Sections, Segments and the game.
var values := {}
var definitions := []
var error := ""
var _seen := {}

static func define(name: String, type := "Number") -> Dictionary:
	return {"name": name, "type": type, "initial": TYPES[type], "save_in": "Bookmark"}

static func fits(type: String, value: Variant) -> bool:
	match type:
		"Number": return value is int or (value is float and is_finite(value))
		"Text": return value is String
		"Bool": return value is bool
	return false

static func validate(items: Array) -> String:
	var names := {}
	for item in items:
		if not item is Dictionary or not item.get("name") is String or not item.get("type") is String or item.size() != 4 or item.get("save_in") not in PLACES or not TYPES.has(item.type):
			return "Invalid variable definition."
		if not Formula.valid_name(item.name): return "Invalid variable name: " + item.name
		if names.has(item.name): return "Variable is listed twice: " + item.name
		if not fits(item.type, item.get("initial")): return "Initial Value of %s must be a %s." % [item.name, item.type]
		names[item.name] = true
	return ""

static func types(items: Array) -> Dictionary:
	var result := {}
	for item in _usable(items): result[item.name] = item.type
	return result

static func initial(items: Array) -> Dictionary:
	var result := {}
	for item in _usable(items): result[item.name] = item.initial
	return result

# A list which is being edited may be incomplete. Playback calls validate().
static func _usable(items: Array) -> Array:
	return items.filter(func(item): return validate([item]).is_empty())

# Whole initial values are integers. Bookmark variables come first, as in the
# file. Older lists have "reset" in place of Save In.
static func normalized(items: Array) -> Array:
	var places := {}
	for place in PLACES: places[place] = []
	for item in items.duplicate(true):
		if item is Dictionary:
			if item.get("initial") is float and is_finite(item.initial): item.initial = Rules.number(item.initial)
			if not item.has("save_in"): item.save_in = "System" if is_same(item.get("reset"), false) else "Bookmark"
			item.erase("reset")
		places[item.save_in if item is Dictionary and item.save_in in PLACES else "Bookmark"].append(item)
	return places.Bookmark + places.System + places.Shared

# Variables outside the list have no type and accept every scalar.
static func problem(known: Dictionary, name: String, value: Variant) -> String:
	if not Formula.valid_name(name): return "Invalid variable name: " + name
	if known.has(name) and not fits(known[name], value): return "%s is a %s and cannot become %s." % [name, known[name], JSON.stringify(value)]
	if not Rules.scalar(value): return "%s must be a number, text or a bool." % name
	return ""

# Null when the operation has no result, such as a division by zero.
static func combine(operation: String, current: Variant, value: Variant) -> Variant:
	if operation == "Set": return value
	if operation == "Add" and value is String and (current == null or current is String): return ("" if current == null else current) + value
	if current == null: current = 0
	if not fits("Number", current) or not fits("Number", value): return null
	match operation:
		"Add": return current + value
		"Subtract": return current - value
		"Multiply": return current * value
		"Divide": return null if value == 0 else current / value
	return null

# {name: true} of the variables which outlive one run through the story.
static func system(items: Array) -> Dictionary:
	var result := {}
	for item in _usable(items):
		if item.save_in != "Bookmark": result[item.name] = true
	return result

static func shared(items: Array) -> Dictionary:
	var result := {}
	for item in _usable(items):
		if item.save_in == "Shared": result[item.name] = true
	return result

# Moves the values of one Book to those of all Books. A value never changes its
# type here, so that a Book which lists it differently cannot break the others.
# Returns the names which were left out.
static func share(everyone: Dictionary, values: Dictionary, names: Dictionary) -> Array:
	var refused := []
	for name in names:
		if not values.has(name): continue
		if everyone.has(name) and not TYPES.keys().any(func(type): return fits(type, everyone[name]) and fits(type, values[name])): refused.append(name)
		else: everyone[name] = values[name]
		values.erase(name)
	return refused

# Adds what is missing. A fresh start also returns the Bookmark variables.
func begin(fresh := false) -> void:
	start(values, definitions, fresh)

static func start(state: Dictionary, items: Array, fresh: bool) -> void:
	state.merge(initial(items))
	if fresh: state.merge(initial(items.filter(func(item): return item is Dictionary and item.get("save_in") == "Bookmark")), true)

# The values for a bookmark, or those which outlive it.
func capture_part(whole_game: bool) -> Dictionary:
	var names := system(definitions)
	var result := {}
	for name in values:
		if names.has(name) == whole_game: result[name] = values[name]
	return result

# Replaces only that part. Values which no longer fit an updated work are left
# out, and the initial values take their place.
func restore_part(whole_game: bool, state: Dictionary) -> void:
	var names := system(definitions)
	var known := types(definitions)
	for name in values.keys():
		if names.has(name) == whole_game: values.erase(name)
	for name in state:
		if names.has(name) == whole_game and problem(known, str(name), state[name]).is_empty(): values[str(name)] = state[name]
	begin()

func reset() -> void:
	values.clear()
	begin()

func set_value(name: String, value: Variant) -> bool:
	error = problem(types(definitions), name, value)
	if error.is_empty(): values[name] = value
	return error.is_empty()

func evaluate(expression: String) -> Variant:
	var formula := Formula.new(expression)
	error = formula.error
	var result: Variant = formula.evaluate(values)
	if error.is_empty() and result == null: error = "Cannot evaluate " + expression
	return result

func capture() -> Dictionary:
	return values.duplicate(true)

# All or nothing, so that a damaged save cannot leave a mixture behind.
func restore(state: Dictionary) -> bool:
	var known := types(definitions)
	for name in state:
		# dictionary.name = value may leave a StringName as the key.
		error = problem(known, String(name), state[name]) if name is String or name is StringName else "Invalid variable name."
		if not error.is_empty(): return false
	error = ""
	values.clear()
	values.merge(state)
	begin()
	return true

# What changed since the last call, no matter who wrote it. Null means removed.
func take_changes() -> Dictionary:
	var result := {}
	for name in values:
		if not _seen.has(name) or not Rules.same(_seen[name], values[name]): result[name] = values[name]
	for name in _seen:
		if not values.has(name): result[name] = null
	if not result.is_empty(): _seen = values.duplicate(true)
	return result
