@tool
class_name NovelicaForm
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## Several questions on one or more pages, for the Wait Input function. All
## answers are given together when the last page is left.
const FormRules = preload("res://Core/Interaction/FormRules.gd")
const DropdownBox = preload("res://Runtime/Godot/UI/Kit/DropdownBox.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Pictures = preload("res://Runtime/Godot/UI/SeekPictures.gd")
const KeyScroll = preload("res://Runtime/Godot/UI/Kit/KeyScroll.gd")

@export var pages: Array[NovelicaFormPage] = []
@export var back_text := "戻る":
	set(value):
		back_text = value
		_changed()
@export var next_text := "次へ":
	set(value):
		next_text = value
		_changed()
@export var submit_text := "決定":
	set(value):
		submit_text = value
		_changed()
## Shown when a required question has no answer yet.
@export var missing_text := "未入力の項目があります。":
	set(value):
		missing_text = value
		_changed()
## Shown when only a number is missing, because the text in its field is none.
@export var number_text := "数字で入力してください。":
	set(value):
		number_text = value
		_changed()
## Shows the number of the page when there are several.
@export var show_progress := true:
	set(value):
		show_progress = value
		_changed()
@export_group("Confirmation")
## Asked before the answers are given. No keeps the form open with everything
## in it. Empty gives them at once.
@export var confirm_text := "":
	set(value):
		confirm_text = value
		notify_property_list_changed()
@export var yes_text := "はい"
@export var no_text := "修正する"
## Shown after the answers have been given. Empty shows nothing.
@export var sent_text := "":
	set(value):
		sent_text = value
		notify_property_list_changed()
@export var close_text := "OK"
@export_group("Cancel")
## A button which leaves the form without answers, also with required questions
## still open. The variable with _cancelled tells which way was taken. Empty
## has no such button.
@export var cancel_text := "":
	set(value):
		cancel_text = value
		notify_property_list_changed()
		_changed()
## Asked before leaving. Empty leaves at once.
@export var cancel_question := ""
@export_group("")
## The page which the editor shows.
@export_range(1, 30) var preview_page := 1:
	set(value):
		preview_page = value
		if Engine.is_editor_hint(): _changed()

var values := {}
var page := 0
var _data := []
var _seen := 0
var _missing: Label
var _labels := {}
var _fields := {}
var _scroll: ScrollContainer
# Which option has been chosen. Several may have the same value, such as points.
var _picked := {}
# [{"q", "scenes", "slider", "picture", "text", "number"}] of the questions of the type Scene.
var _views := []
var _pictures: Pictures
var _asking := false
var _first: Control
# {place in the lists: text} for another language.
var translated := {}:
	set(value):
		translated = value
		_changed()

func _init() -> void: sizing = DESIGN
func _element() -> String: return "Form"
func _scrolls() -> bool: return true
func _body_part() -> String: return ""
func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name in hidden_texts(): property.usage &= ~PROPERTY_USAGE_EDITOR
	if property.name == "sizing": property.usage &= ~PROPERTY_USAGE_EDITOR
	elif property.name == "preview_page": property.usage = PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_SCRIPT_VARIABLE

# Texts which are never shown with these settings.
func hidden_texts() -> Array:
	return (["yes_text", "no_text"] if confirm_text.is_empty() else []) + (["close_text"] if sent_text.is_empty() else []) + (["cancel_question"] if cancel_text.is_empty() else [])

func data() -> Array: return _localized("pages", NovelicaFormPage.plain_list(pages), translated)

func _build() -> void:
	_data = data()
	_labels.clear()
	_fields.clear()
	_views.clear()
	_first = null
	if Engine.is_editor_hint(): page = clampi(preview_page - 1, 0, maxi(0, _data.size() - 1))
	page = clampi(page, 0, maxi(0, _data.size() - 1))
	var panel := PanelContainer.new()
	_part(panel, "form")
	_body.add_child(panel)
	var column := PartBox.new()
	column.rules = _frame.form
	panel.add_child(column)
	if _data.is_empty(): return
	var now: Dictionary = _data[page]
	if not now.title.is_empty(): column.add_child(_long(now.title, "title"))
	var scroll := KeyScroll.new()
	var list := _scrolled(scroll, "questions")
	column.add_child(scroll)
	_scroll = scroll
	if not now.text.is_empty(): list.add_child(_long(now.text, "text"))
	if now.picture != null: list.add_child(_picture(now.picture))
	for q in now.questions:
		if not values.has(q.name): values[q.name] = FormRules.initial(q)
		list.add_child(_question(q))
	_missing = _label(missing_text, "missing")
	column.add_child(_missing)
	_missing.modulate.a = 0.0
	var row := _box("buttons")
	column.add_child(row)
	if not cancel_text.is_empty():
		var leave := _button(cancel_text, "cancel")
		leave.pressed.connect(_cancel)
		row.add_child(leave)
	var several := _data.size() > 1
	if several:
		var back := _button(back_text, "back")
		back.pressed.connect(_turn.bind(-1))
		# The place stays, so that the other button does not move.
		if page == 0:
			back.modulate.a = 0.0
			back.disabled = true
			back.focus_mode = FOCUS_NONE
		row.add_child(back)
		if show_progress: row.add_child(_label("%d / %d" % [page + 1, _data.size()], "progress"))
	var next := _button(next_text if page < _data.size() - 1 else submit_text, "next")
	next.pressed.connect(_turn.bind(1))
	row.add_child(next)
	if _first == null: _first = next

func _long(text: String, part: String) -> Label:
	var align: Variant = _styles.look(design_name(), part).get("text_align")
	var label := _long_text(text, part)
	if align != null: label.horizontal_alignment = Styles.ALIGNS.find(align)
	return label

func _question(q: Dictionary) -> Control:
	var box := _box("question")
	if not q.label.is_empty():
		var label := _long(q.label, "label")
		_labels[q.name] = label
		box.add_child(label)
	var control: Control
	match q.type:
		"Choice", "Toggle": control = _options(q)
		"Dropdown":
			var found := Rules.options(q.options)
			control = _dropdown(found.map(func(item): return item.text), q.placeholder, "dropdown", _borrowed("dropdown"))
			control.selected = _choice(q.name, found)
			control.chosen.connect(func(i): _pick(q.name, i, found[i].value))
		"Text":
			control = _text_field(q.placeholder, q.lines, q.max_length, q.numeric, "field" if q.lines <= 1 else "lines")
			control.text = str(values[q.name])
			_fields[q.name] = control
			control.text_changed.connect(func(_text = ""): _set_value(q.name, control.text))
		"Slider":
			control = _box("control")
			var shown := _label("", "value")
			var slider := HSlider.new()
			slider.min_value = q.min_value
			slider.max_value = maxf(q.min_value, q.max_value)
			slider.step = q.step
			_part(slider, "slider")
			slider.set_value_no_signal(values[q.name])
			shown.text = str(Rules.number(slider.value))
			slider.value_changed.connect(func(value):
				shown.text = str(Rules.number(value))
				_set_value(q.name, Rules.number(value)))
			control.add_child(shown)
			control.add_child(slider)
		"Scene": control = _scene(q)
	if _first == null and q.type == "Scene": _first = _views.back().slider
	if _first == null: _first = control if control.focus_mode == FOCUS_ALL else control.get_child(control.get_child_count() - 1 if q.type == "Slider" else 0)
	box.add_child(control)
	return box

# A slider over the scenes of the story, with the picture and the first text of
# the shown one, and buttons which take its number.
func _scene(q: Dictionary) -> Control:
	var box := _box("scene")
	var book := _find_book() if not Engine.is_editor_hint() else null
	var view := {"q": q, "scenes": book.scenes(q.sections) if book != null else [], "shown": -1}
	view.picture = _picture(null)
	box.add_child(view.picture)
	view.text = _long("", "text")
	view.text.max_lines_visible = SCENE_LINES
	view.text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(view.text)
	var row := _box("control")
	box.add_child(row)
	view.number = _label("", "value")
	row.add_child(view.number)
	view.slider = HSlider.new()
	view.slider.min_value = 1
	view.slider.max_value = maxi(2, view.scenes.size())
	view.slider.editable = view.scenes.size() > 1
	_part(view.slider, "slider")
	# Long like a seek bar, because there are many scenes.
	view.slider.set_meta(PartBox.RULES, view.slider.get_meta(PartBox.RULES).merged({"grow": 1}, true))
	view.slider.set_value_no_signal(_picked.get(q.name, 1))
	view.slider.value_changed.connect(func(value):
		_picked[q.name] = int(value)
		_show_scene(view))
	row.add_child(view.slider)
	var ranks := _box("ranks")
	box.add_child(ranks)
	var found := FormRules.places(q.options)
	for i in found.size():
		var button := _button("", "rank")
		var write := func(): button.text = found[i].text + ("" if values[q.name][i] == null else "　%d" % values[q.name][i])
		button.disabled = view.scenes.is_empty() and not Engine.is_editor_hint()
		button.pressed.connect(func():
			var next: Array = values[q.name].duplicate()
			var number := int(view.slider.value)
			# A second press takes it back.
			next[i] = null if next[i] == number else number
			_set_value(q.name, next)
			write.call())
		write.call()
		ranks.add_child(button)
	_views.append(view)
	_show_scene(view)
	return box

const SCENE_LINES := 2

func _show_scene(view: Dictionary) -> void:
	var index := int(view.slider.value) - 1
	view.number.text = str(index + 1)
	if index >= view.scenes.size():
		if Engine.is_editor_hint(): view.text.text = "章の名前\n場面の最初の文章"
		return
	var info: Dictionary = _find_book().describe_segment(view.scenes[index])
	view.text.text = "\n".join([info.chapter, info.text].filter(func(text): return not text.is_empty()))
	view.shown = index
	_draw_scene(view)

# The pictures are drawn one after another, so they come a little later.
func _draw_scene(view: Dictionary) -> void:
	# The room for every text is kept, so that nothing moves with the slider.
	var height: float = view.text.get_line_height() * SCENE_LINES
	if view.text.custom_minimum_size.y != height: view.text.custom_minimum_size.y = height
	if view.shown < 0: return
	var book := _find_book()
	var segment: Node = view.scenes[view.shown]
	if book == null or not is_instance_valid(segment): return
	if segment.seek_preview == "Image":
		view.picture.texture = book.localized_asset(segment.seek_image) if segment.seek_image != null else null
		return
	if segment.seek_preview == "None":
		view.picture.texture = null
		return
	if _pictures == null:
		_pictures = Pictures.new()
		add_child(_pictures, false, INTERNAL_MODE_BACK)
		_pictures.refresh(book)
	view.picture.texture = _pictures.picture(segment)
	if view.picture.texture != null: return
	var least: Array = _frame.picture.get("min_size", [0, 320])
	var area: Vector2 = book.size.max(Vector2.ONE)
	_pictures.want([segment], Pictures.frame(book, maxf(160.0, least[1] * area.x / area.y)))

func _options(q: Dictionary) -> Control:
	var box := _box("options")
	var marks: Array = _styles.data.designs[_borrowed("option")].option.marks
	var single: bool = q.type == "Choice"
	var found := Rules.options(q.options) if single else Rules.toggles(q.options)
	var buttons := []
	var write := func():
		var chosen := _choice(q.name, found) if single else -1
		for i in found.size():
			var on: bool = i == chosen if single else values[q.name][i]
			buttons[i].set_pressed_no_signal(on)
			buttons[i].text = marks[1 if on else 0] + found[i].text
	for i in found.size():
		var button := _button("", "option")
		button.toggle_mode = true
		buttons.append(button)
		button.pressed.connect(func():
			if single: _pick(q.name, i, found[i].value)
			else:
				var states: Array = values[q.name].duplicate()
				states[i] = not states[i]
				_set_value(q.name, states)
			write.call())
		box.add_child(button)
	write.call()
	return box

func _pick(question: String, index: int, value: Variant) -> void:
	_picked[question] = index
	_set_value(question, value)

func _choice(question: String, found: Array) -> int:
	var value: Variant = values[question]
	if value == null: return -1
	var picked: int = _picked.get(question, -1)
	if picked >= 0 and picked < found.size() and Rules.same(found[picked].value, value): return picked
	for i in found.size():
		if Rules.same(found[i].value, value): return i
	return -1

func _borrowed(part: String) -> String: return _frame[part].drawn[0]

func _set_value(question: String, value: Variant) -> void:
	values[question] = value
	if _missing.modulate.a > 0.0: _mark()

# Tells which questions are still open. True when none is.
func _mark() -> bool:
	var open := FormRules.missing(_data[page], values)
	_missing.modulate.a = 0.0 if open.is_empty() else 1.0
	_missing.text = number_text if not open.is_empty() and open.all(func(question): return _fields.has(question) and not _fields[question].text.strip_edges().is_empty()) else missing_text
	for question in _labels:
		if question in open: _labels[question].add_theme_color_override("font_color", _missing.get_theme_color("font_color"))
		else: _labels[question].remove_theme_color_override("font_color")
	return open.is_empty()

func _notice_texts() -> void:
	for question in _fields: _notice_text(_fields[question], str(values[question]))

func _tick(_delta: float) -> void:
	_notice_texts()
	for view in _views: _draw_scene(view)

# Brings the first question which is still open into view.
func _show_open() -> void:
	var open := FormRules.missing(_data[page], values)
	for i in _data[page].questions.size():
		if _data[page].questions[i].name not in open: continue
		var list := _scroll.get_child(0)
		var box: Control = list.get_child(list.get_child_count() - _data[page].questions.size() + i)
		var top := int(box.position.y)
		_scroll.scroll_vertical = mini(top, maxi(_scroll.scroll_vertical, ceili(box.position.y + box.size.y - _scroll.size.y)))
		return

func _turn(offset: int) -> void:
	if not _open or _asking: return
	# Going back never needs an answer.
	_notice_texts()
	if offset > 0 and not _mark():
		_show_open()
		return
	if page + offset >= _data.size():
		_submit()
		return
	page = maxi(0, page + offset)
	_rebuild()

func _submit() -> void:
	var answer: Variant = current_value()
	if await _agreed(confirm_text, yes_text, no_text):
		if not sent_text.is_empty():
			_asking = true
			await Actions.tell(sent_text, self, close_text)
			_asking = false
		_send(answer)

func _cancel() -> void:
	if _open and not _asking and await _agreed(cancel_question): _send({FormRules.CANCELLED: true})

# The form stays as it is behind the window.
func _agreed(question: String, yes := "", no := "") -> bool:
	if question.is_empty(): return true
	_asking = true
	var result: bool = await Actions._confirmed(question, self, yes, no)
	_asking = false
	return result and is_inside_tree()

func _reset() -> void:
	# Another language or other variables may have come since the last time.
	if _pictures != null: _pictures.queue_free()
	_pictures = null
	_asking = false
	values = {}
	_picked = {}
	page = 0
	_rebuild()

func current_value() -> Variant:
	return FormRules.answer(_data, values, not cancel_text.is_empty()) if not _data.is_empty() and _data.all(func(item): return FormRules.missing(item, values).is_empty()) else null

func suggestions() -> Array:
	return [] if not _problem().is_empty() else [{"text": "Sample", "value": FormRules.sample(_data, not cancel_text.is_empty())}] + ([] if cancel_text.is_empty() else [{"text": cancel_text, "value": {FormRules.CANCELLED: true}}])

func _process(delta: float) -> void:
	super(delta)
	if not Engine.is_editor_hint(): return
	# The questions are resources, which do not tell that they have changed.
	var now := hash(data())
	if now != _seen:
		_seen = now
		_changed()

func _focus_target() -> Control: return _first
func _problem() -> String: return FormRules.validate(NovelicaFormPage.plain_list(pages), not cancel_text.is_empty())
