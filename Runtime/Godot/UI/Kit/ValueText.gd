@tool
class_name NovelicaValueText
extends Label
## Shows a value which a link has given to it, and keeps it. With an Answer Name it
## is one of the answers of the Input Panel around it.
# A text like any other, so its look is that of the node. What it has in common with
# the inputs is as in InputControl.gd.
const Rules = preload("res://Core/Interaction/InputRules.gd")
const FormRules = preload("res://Core/Interaction/FormRules.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")

## value is what it has now, or null without one.
signal value_changed(value: Variant)

## Inside an Input Panel: the value is stored as variable_name, together with the
## answers of the others. Empty only shows it.
@export var answer_name := "":
	set(next):
		answer_name = next
		notify_property_list_changed()
## The answers cannot be given while this one has no value.
@export var required := true
## How the value is written. {value} stands for it.
@export var format := "{value}":
	set(next):
		format = next
		_write()
## Shown while there is no value.
@export var empty_text := "":
	set(next):
		empty_text = next
		_write()
# What happens when it tells something, as Links.gd describes.
@export_storage var events := {}

## The value now, or null without one: a number, a text, or true and false.
var value: Variant:
	get: return _value
	set(next): set_value(next)
## Whether it is shown. The box in the Inspector says with what the game begins,
## and a script can read and change it at any time.
var is_shown: bool:
	get: return Shown.of(self)
	set(next): Shown.put(self, next)

var _value: Variant
var _told: Variant
var _tells := false
var value_link := Links.Pending.new()

func _validate_property(property: Dictionary) -> void:
	# Written from the value, never by the author.
	if property.name == "text": property.usage = PROPERTY_USAGE_NONE
	elif property.name == "required" and answer_name.is_empty(): property.usage &= ~PROPERTY_USAGE_EDITOR

func _ready() -> void: _write()

func current_value() -> Variant: return _value

func set_value(next: Variant) -> void:
	if typeof(next) not in [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]:
		push_warning("%s takes a number, a text, or true and false." % name)
		return
	_value = Rules.number(next) if next is float and is_finite(next) else next
	_write()

func add_value(by: Variant) -> void:
	var now: Variant = 0 if _value == null else _value
	if [by, now].all(func(item): return item is int or item is float): set_value(now + by)
	else: push_warning("%s can only add numbers." % name)

# Without a value again.
func reset() -> void:
	_value = null
	_write()
	Links.remember(value_link, null)

# As when the screen around it was opened for the first time.
func begin_again() -> void:
	reset()
	forget_told()

# The editor shows how it is written, except while the work plays there.
func _write() -> void:
	if Engine.is_editor_hint() and not (is_inside_tree() and Links.preview(self)): text = format
	else: text = empty_text if _value == null else format.replace("{value}", Inline.value_text(_value))

# --- As one of several inputs of an Input Panel

func is_held() -> bool:
	if answer_name.is_empty(): return false
	var parent := get_parent()
	while parent != null and not parent.has_method("collected"): parent = parent.get_parent()
	return parent != null

func held_question() -> Dictionary: return {"name": answer_name, "required": required, "type": FormRules.VALUE}
func held_value() -> Variant: return _value
# Emptied with the Panel, also when it only shows something.
func empties_with_panel() -> bool: return true

# --- What it tells, once in a frame, whoever has changed it

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and not Links.preview(self): return
	if value_link.depth > 0: Links.report(value_link, _value, _notice_value)
	else: _notice_value()

func _notice_value() -> void:
	if _tells and Rules.same(_told, _value): return
	var first := not _tells
	_told = _value
	_tells = true
	if not first: Links.tell(self, "value_changed", _value)

func forget_told() -> void: _tells = false

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if answer_name.is_empty() or is_held() else PackedStringArray(["Its Answer Name is only used in an Input Panel."])
