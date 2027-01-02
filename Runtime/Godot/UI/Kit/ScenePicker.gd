@tool
class_name NovelicaScenePicker
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## Lets the player pick scenes of the story with a slider, and a button for each
## place takes the number of the shown one. It belongs into an Input Panel. Without
## buttons it is only the slider, whose value is the number of the shown scene.
const FormRules = preload("res://Core/Interaction/FormRules.gd")
const SceneShow = preload("res://Runtime/Godot/UI/Kit/SceneShow.gd")
const Pictures = preload("res://Runtime/Godot/UI/SeekPictures.gd")

## One button per line, as "Text" or "Text | key", such as "1st". Empty leaves only
## the slider, and links take the number of the scene from it.
@export_multiline var buttons := "1位\n2位\n3位":
	set(value):
		buttons = value
		_changed()
## The names of the Sections whose Segments are offered, one per line. Empty offers
## all of the Book. Those from the running one on are left out.
@export_multiline var sections := ""
## The first text of the scene, or all of its texts one after another.
@export_enum("First", "All") var shown_text := "First":
	set(value):
		shown_text = value
		_changed()
## Room for the text. A longer one ends with an ellipsis.
@export_range(1, 20) var lines := 3:
	set(value):
		lines = value
		_changed()

var _pictures: Pictures
var _view := {}
var _picked := []
var _ranks := []
# The scene of the slider without buttons, kept when it is built again.
var _number := 1

func _init() -> void: begin_designed()
func _element() -> String: return "ScenePicker"
func _can_be_held() -> bool: return true
func has_buttons() -> bool: return not FormRules.places(buttons).is_empty()

func _build() -> void:
	var book := _find_book() if not Engine.is_editor_hint() or Links.preview(self) and is_visible_in_tree() else null
	_view = {"scenes": book.scenes(sections) if book != null else [], "shown": -1, "whole": shown_text == "All"}
	_view.chapter = _long_text("", "chapter")
	_body.add_child(_view.chapter)
	var panel := PanelContainer.new()
	_part(panel, "view")
	_body.add_child(panel)
	var row := PartBox.new()
	row.rules = _frame.view
	panel.add_child(row)
	_view.picture = _picture(null)
	row.add_child(_view.picture)
	_view.text = _long_text("", "text")
	_view.text.max_lines_visible = lines
	_view.text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_view.text)
	for part in ["chapter", "text"]:
		var align: Variant = _styles.look(design_name(), part).get("text_align")
		if align != null: _view[part].horizontal_alignment = Styles.ALIGNS.find(align)
	var control := _box("control")
	_body.add_child(control)
	_view.number = _label("", "value")
	control.add_child(_view.number)
	_view.slider = GrabSlider.make()
	_view.slider.min_value = 1
	_view.slider.max_value = maxi(2, _view.scenes.size())
	_view.slider.editable = _view.scenes.size() > 1
	_part(_view.slider, "slider")
	if not has_buttons(): _view.slider.value = clampi(_number, 1, maxi(1, _view.scenes.size()))
	_view.slider.value_changed.connect(func(value):
		_number = int(value)
		SceneShow.show(self, _view, lines, _least()))
	control.add_child(_view.slider)
	_ranks.clear()
	var found := FormRules.places(buttons)
	if _picked.size() != found.size(): _picked = found.map(func(_item): return null)
	var places: Control = _box("ranks") if not found.is_empty() else null
	if places != null: _body.add_child(places)
	for i in found.size():
		var button := _button("", "rank")
		button.disabled = _view.scenes.is_empty() and not Engine.is_editor_hint()
		button.pressed.connect(_take.bind(i))
		places.add_child(button)
		_ranks.append(button)
	_write()
	SceneShow.show(self, _view, lines, _least())

func _least() -> Array: return _frame.picture.get("min_size", [480, 270])

# A second press takes it back.
func _take(i: int) -> void:
	var number := int(_view.slider.value)
	_picked[i] = null if _picked[i] == number else number
	_write()

func _write() -> void:
	var found := FormRules.places(buttons)
	for i in _ranks.size(): _ranks[i].text = found[i].text + ("" if _picked[i] == null else "　%d" % _picked[i])

# The player has read more since the last time.
func _came() -> void: _rebuild()

func _reset() -> void:
	# Another language or other variables may have come since the last time.
	if _pictures != null: _pictures.queue_free()
	_pictures = null
	_picked = []
	_number = 1
	_rebuild()

# The live panel can be built several Sections before its page opens.
var _preview_open := false

func _preview_tick(delta: float) -> void:
	if not _preview_open:
		_preview_open = true
		_came()
	_tick(delta)

func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree(): _preview_open = false

func _tick(_delta: float) -> void: SceneShow.draw(self, _view, lines, _least())
func held_question() -> Dictionary: return super().merged({"type": "Scene", "options": buttons} if has_buttons() else {"type": FormRules.VALUE}, true)
func held_value() -> Variant: return _picked if has_buttons() else current_value()
# Also when it only shows something.
func empties_with_panel() -> bool: return not has_buttons()

# The buttons have the answers, where there are some.
func current_value() -> Variant:
	return null if has_buttons() or _view.get("scenes", []).is_empty() else int(_view.slider.value)

func set_value(next: Variant) -> void:
	if not (next is float or next is int): push_warning("%s needs the number of a scene." % name)
	elif not _view.get("scenes", []).is_empty(): _view.slider.value = clampi(roundi(next), 1, _view.scenes.size())

func _focus_target() -> Control: return _view.get("slider")
func _problem() -> String:
	if not has_buttons(): return ""
	var problem := FormRules.validate_places(buttons)
	return problem if not problem.is_empty() else "" if is_held() else "Put it into an Input Panel and enter an Answer Name."
