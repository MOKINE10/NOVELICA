@tool
class_name NovelicaToggle
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## One or more on/off buttons for the Wait Input function. One toggle without
## a key answers true or false. Keys add variables such as answer_key.

## One toggle per line, as "Text | key". Start a line with [x] to turn it on.
## Write \n where the text of a toggle goes on in the next line.
@export_multiline var toggles := "知っている":
	set(value):
		toggles = value
		_changed()
## Only for Fit Node. Otherwise the design says how the toggles are placed.
@export var vertical := false:
	set(value):
		vertical = value
		_changed()
@export var submit_text := "決定":
	set(value):
		submit_text = value
		_changed()

## value is the key of the toggle, or its text.
signal turned_on(value: String)
signal turned_off(value: String)

var _items: Array[Button] = []
var _states := []

func _element() -> String: return "Toggle"

func _body_part() -> String: return "options"
func _fit_settings() -> Array: return ["vertical"]

func _adjust(rules: Dictionary) -> void: rules.options.direction = "column" if vertical else "row"

func _build() -> void:
	_items.clear()
	for item in Rules.toggles(toggles):
		var button := _button("", "option")
		button.toggle_mode = true
		button.toggled.connect(func(on: bool): _mark_state(button, _frame.option, on, _broken(item.text)))
		_body.add_child(button)
		_items.append(button)
	var submit := _button(submit_text, "submit")
	submit.pressed.connect(func(): _send(current_value()))
	_body.add_child(submit)
	_reset()

func _reset() -> void:
	var found := Rules.toggles(toggles)
	for i in _items.size():
		_items[i].set_pressed_no_signal(found[i].on)
		_items[i].toggled.emit(found[i].on)

# One value for all of them, or for a single toggle.
func set_value(next: Variant) -> void:
	if not next is bool: push_warning("%s needs true or false." % name); return
	for item in _items:
		if item.button_pressed != next: item.button_pressed = next

func toggle_value() -> void:
	for item in _items: item.button_pressed = not item.button_pressed

func forget_told() -> void:
	super()
	_states = []

func _notice_value() -> void:
	super()
	var now := _items.map(func(item): return item.button_pressed)
	var before := _states
	_states = now
	if before.size() != now.size() or before == now: return
	var found := Rules.toggles(toggles)
	for i in now.size():
		if now[i] != before[i]: Links.tell(self, "turned_on" if now[i] else "turned_off", found[i].key if not found[i].key.is_empty() else found[i].text)

func _can_be_held() -> bool: return true
func held_question() -> Dictionary: return super().merged({"type": "Toggle", "options": toggles}, true)
func held_value() -> Variant: return _items.map(func(item): return item.button_pressed)
func current_value() -> Variant:
	return null if _items.is_empty() else Rules.toggle_answer(toggles, _items.map(func(item): return item.button_pressed))

func suggestions() -> Array:
	var count := _items.size()
	if count == 0: return []
	var states := [[], []]
	for i in count:
		states[0].append(true)
		states[1].append(false)
	var result := [{"text": "All on", "value": Rules.toggle_answer(toggles, states[0])}, {"text": "All off", "value": Rules.toggle_answer(toggles, states[1])}]
	if count > 1:
		for i in count:
			var one: Array = states[1].duplicate()
			one[i] = true
			result.append({"text": Rules.toggles(toggles)[i].text, "value": Rules.toggle_answer(toggles, one)})
	return result

func _focus_target() -> Control: return _items[0] if not _items.is_empty() else null
func _problem() -> String: return Rules.validate_toggles(toggles)
