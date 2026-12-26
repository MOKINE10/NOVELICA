@tool
class_name NovelicaInputPanel
extends "res://Runtime/Godot/UI/Kit/Panel.gd"
## A Panel which answers a Wait Input function: a button inside it with the
## action Submit gives the answer. It is open only while the story waits.
## Inputs inside it which have an Answer Name wait for that button, and their
## answers are given together, like those of a form.
const FormRules = preload("res://Core/Interaction/FormRules.gd")

signal submitted(value: Variant)

## The Panels directly below this one are pages, shown one at a time. Buttons
## with Next Page and Previous Page turn them. Everything else always stays.
@export var paged := false
## An element in this Panel, by its path, which is shown while a required
## answer is missing.
@export var missing_element := ""

var page := 0
var _timer: ProgressBar
var _waited := false

func _init() -> void: closable = false

func _validate_property(property: Dictionary) -> void:
	if property.name in ["start_open", "condition", "pauses_story", "closable", "close_after"]: property.usage = PROPERTY_USAGE_NONE

func _ready() -> void:
	super()
	if _timer != null: return
	_timer = ProgressBar.new()
	_timer.show_percentage = false
	_timer.max_value = 1.0
	_timer.step = 0.0
	_timer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_timer, false, INTERNAL_MODE_BACK)
	_timer.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_timer.offset_top = 4
	_timer.offset_bottom = 14
	Styles.of(self).dress(_timer, [design_name(), "timer"], self)
	_timer.hide()

func _begins_open() -> bool: return false
func _in_preview() -> bool: return _waited or _playing_segment() == null
func _closes() -> bool: return false

func is_open() -> bool: return _waited

func open() -> void:
	_waited = true
	if Engine.is_editor_hint(): return
	for input in _inputs(self): input.open_held()
	_tell_missing(false)
	if paged: _show_page(0, true)
	_by_player = true
	_show()

func close() -> void:
	if not _waited: return
	_waited = false
	_timer.hide()
	for input in _inputs(self): input.close_held()
	if not Engine.is_editor_hint() and is_inside_tree(): _leave(duration)

func submit(value: Variant) -> void:
	if _waited: submitted.emit(value)

func show_time(ratio: float) -> void:
	_timer.visible = ratio >= 0.0
	_timer.value = maxf(0.0, ratio)

# --- The answers of the elements inside

static func _inputs(parent: Node) -> Array:
	return parent.find_children("*", "Control", true, false).filter(func(node): return node.has_method("is_held") and node.is_held())

static func _questions(inputs: Array) -> Array: return inputs.map(func(input): return FormRules.QUESTION.merged(input.held_question(), true))

static func _values(inputs: Array) -> Dictionary:
	var result := {}
	for input in inputs: result[input.answer_name] = input.held_value()
	return result

static func _complete(parent: Node) -> bool:
	var inputs := _inputs(parent)
	return FormRules.missing({"questions": _questions(inputs)}, _values(inputs)).is_empty()

# All of them as one answer, as a form gives it.
func collected() -> Variant:
	var inputs := _inputs(self)
	return FormRules.answer([{"questions": _questions(inputs)}], _values(inputs))

# Asked before the answers are given. A page with a missing one comes back.
func ready_to_submit() -> bool:
	if not _waited: return false
	var complete := _complete(self)
	_tell_missing(not complete)
	if complete or not paged: return complete
	var all := pages()
	if _complete(all[page]):
		for i in all.size():
			if _complete(all[i]): continue
			_show_page(i)
			break
	return false

func current_value() -> Variant: return collected() if not _inputs(self).is_empty() and _complete(self) else null

func _tell_missing(value: bool) -> void:
	var element: Node = get_node_or_null(NodePath(missing_element)) if not missing_element.is_empty() else null
	if element is Control: element.visible = value

# --- Pages

func pages() -> Array: return get_children().filter(func(child): return child.has_method("open_by_player"))

# What conditions and texts inside can read.
func page_values() -> Dictionary: return {"page": page + 1, "pages": maxi(1, pages().size())} if paged else {}

func turn_page(by: int) -> void:
	if not _waited or not paged or pages().is_empty(): return
	# Going back never needs an answer.
	var complete: bool = by < 0 or _complete(pages()[page])
	_tell_missing(not complete)
	if complete: _show_page(clampi(page + by, 0, pages().size() - 1))

func _show_page(index: int, at_once := false) -> void:
	var all := pages()
	if index == page and not at_once: return
	page = index
	for i in all.size():
		var other: Control = all[i]
		other.is_page = true
		if i != index:
			if at_once or other.visible: other._leave(0.0 if at_once else other.duration)
			continue
		other._by_player = true
		other._show()
		if at_once: other._stop_motion()

# --- The editor

# The answers which its buttons can give.
func suggestions() -> Array:
	var result := []
	for node in find_children("*", "Control", true, false):
		if not node.has_method("submits"): continue
		for value in node.submits(): result.append({"text": node.text, "value": value})
	var questions := _questions(_inputs(self))
	if not questions.is_empty() and FormRules.validate([{"questions": questions}]).is_empty(): result.append({"text": "Sample", "value": FormRules.sample([{"questions": questions}])})
	return result

func _get_configuration_warnings() -> PackedStringArray:
	var questions := _questions(_inputs(self))
	var problem := FormRules.validate([{"questions": questions}]) if not questions.is_empty() else ""
	if not problem.is_empty(): return PackedStringArray([problem])
	var gives := find_children("*", "Control", true, false).any(func(node): return node.has_method("submits") and node.action == "Actions" and node.entries().any(func(item): return item.do == "Submit"))
	return PackedStringArray() if gives else PackedStringArray(["Add a Button with the action Submit below it."])
