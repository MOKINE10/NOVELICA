@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# What a gallery and an encyclopedia share: entries which can only be chosen once
# their condition is true. It reads the variables with Save In Shared.
const Formula = preload("res://Core/Interaction/Formula.gd")

## Unknown shows only that there is something.
@export_enum("Unknown", "Disabled", "Hidden") var while_locked := "Unknown":
	set(value):
		while_locked = value
		_changed()
## The name of a locked one with Unknown.
@export var unknown := "？？？":
	set(value):
		unknown = value
		_changed()

# The entries which the author has made, in their order.
var entries: Array:
	get: return _list().filter(func(item): return item != null)

var _formulas := {}
var _shown := []
var _seen := 0

func _list() -> Array: return []

func _init() -> void: begin_designed()
func _scrolls() -> bool: return true

# The editor shows every entry as it is once it can be chosen.
func is_open(i: int) -> bool:
	var condition: String = entries[i].condition
	var game := _find_game()
	if Engine.is_editor_hint() or game == null or condition.strip_edges().is_empty(): return true
	if not _formulas.has(condition): _formulas[condition] = Formula.new(condition)
	return _formulas[condition].matches(game.shared)

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "sizing": property.usage = PROPERTY_USAGE_NONE

# The entries are resources, which do not tell that they have changed.
func _state() -> int:
	return hash(entries.map(func(item): return item.get_property_list().filter(func(p): return p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return item.get(p.name))))

func _states() -> Array: return range(entries.size()).map(is_open)

# The numbers of the entries which are on the screen.
func _visible_entries() -> Array:
	return range(entries.size()).filter(func(i): return _shown[i] or while_locked != "Hidden")

func _name_of(i: int, text: String) -> String:
	return text if _shown[i] or while_locked != "Unknown" else unknown

func _process(_delta: float) -> void:
	if _states() != _shown or Engine.is_editor_hint() and _state() != _seen: _rebuild()
