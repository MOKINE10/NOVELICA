@tool
class_name NovelicaInputPanel
extends "res://Runtime/Godot/UI/Kit/Panel.gd"
## A Panel which answers a Wait Input function: a button inside it whose event
## Pressed leads to Submit gives the answer. Wait Input shows it while the story waits.
## Inputs inside it which have an Answer Name wait for that button, and their
## answers are given together, like those of a form.
const FormRules = preload("res://Core/Interaction/FormRules.gd")

signal submitted(value: Variant)
## value is the number of the page, from 1.
signal page_changed(value: int)

## The Panels directly below this one are pages, shown one at a time. Links to
## Next Page and Previous Page turn them. Everything else always stays.
@export var paged := false
## An element in this Panel, by its path, which is shown while a required
## answer is missing.
@export var missing_element := ""

var page := 0
var _misses := false
var _timer: ProgressBar
## The answers so far, or null while one is missing.
var value: Variant:
	get: return current_value()

func _init() -> void: closable = false

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name in ["closable", "close_after"]: property.usage = PROPERTY_USAGE_NONE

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
	_dress()
	_timer.hide()
	if not Engine.is_editor_hint(): reset()

func _closes() -> bool: return false

# What is missing is no longer said once it has been entered.
func _process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint() and not Links.preview(self): return
	if _misses and _complete(pages()[page] if paged and not pages().is_empty() else self): _tell_missing(false)

func _dress() -> void:
	super()
	if _timer != null: _style().dress(_timer, [design_name(), "timer"], self)

# Empty again and on the first page.
func reset() -> void:
	for node in find_children("*", "Control", true, false):
		if node.has_method("is_held") and node.is_held() or node.has_method("empties_with_panel") and node.empties_with_panel(): node.reset()
	_tell_missing(false)
	if paged and is_inside_tree(): _show_page(0, true)

# The page may have been closed with everything else since the last time.
func _show() -> void:
	super()
	if paged: _show_page(page, true)

func begin_again() -> void:
	super()
	reset()

func submit(answer: Variant) -> void:
	if is_open(): Links.tell(self, "submitted", answer)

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
	if not is_open(): return false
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
	_misses = value
	var element: Node = get_node_or_null(NodePath(missing_element)) if not missing_element.is_empty() else null
	if element is Control and (not Engine.is_editor_hint() or is_ancestor_of(element)): element.visible = value

# --- Pages

func pages() -> Array: return get_children().filter(func(child): return child.has_method("open_by_player"))

# What conditions and texts inside can read.
func page_values() -> Dictionary: return {"page": page + 1, "pages": maxi(1, pages().size())} if paged else {}

func turn_page(by: int) -> void:
	if not is_open() or not paged or pages().is_empty(): return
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
	Links.tell(self, "page_changed", page + 1, at_once)

# When the elements around are as at first, but the page is another one.
func tell_again() -> void:
	if paged: Links.tell(self, "page_changed", page + 1, true)

# --- The editor

# The answers which its buttons can give.
func suggestions() -> Array:
	var result := []
	for node in find_children("*", "Control", true, false):
		if not node.has_method("submits"): continue
		for value in node.submits(): result.append({"text": "Button" if node.text.strip_edges().is_empty() else node.text, "value": value})
	var questions := _questions(_inputs(self))
	if not questions.is_empty() and FormRules.validate([{"questions": questions}]).is_empty(): result.append({"text": "Sample", "value": FormRules.sample([{"questions": questions}])})
	return result

func _get_configuration_warnings() -> PackedStringArray:
	var questions := _questions(_inputs(self))
	var problem := FormRules.validate([{"questions": questions}]) if not questions.is_empty() else ""
	if not problem.is_empty(): return PackedStringArray([problem])
	var gives := find_children("*", "Control", true, false).any(func(node): return "events" in node and node.events.values().any(func(list): return list.any(func(link): return link.do == "Submit")))
	return PackedStringArray() if gives else PackedStringArray(["Add a NovelicaButton below it, and choose Submit of this Panel under its event Pressed."])
