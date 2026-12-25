@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# What a gallery and an encyclopedia share: entries which can only be chosen once
# their condition is true. It reads the variables with Save In Shared.
const Formula = preload("res://Core/Interaction/Formula.gd")

# As in UiScreens, with pictures in place of their names.
var entries := []
var while_locked := "Disabled"
var unknown := ""

var _formulas := {}
var _shown := []

func _init() -> void: sizing = DESIGN
func _scrolls() -> bool: return true

# The editor shows every entry as it is once it can be chosen.
func is_open(i: int) -> bool:
	var condition: String = entries[i].condition
	var game := _find_game()
	if Engine.is_editor_hint() or game == null or condition.strip_edges().is_empty(): return true
	if not _formulas.has(condition): _formulas[condition] = Formula.new(condition)
	return _formulas[condition].matches(game.shared)

func _states() -> Array: return range(entries.size()).map(is_open)

# The numbers of the entries which are on the screen.
func _visible_entries() -> Array:
	return range(entries.size()).filter(func(i): return _shown[i] or while_locked != "Hidden")

func _name_of(i: int, text: String) -> String:
	return text if _shown[i] or while_locked != "Unknown" else unknown

func _process(_delta: float) -> void:
	if _states() != _shown: _rebuild()
