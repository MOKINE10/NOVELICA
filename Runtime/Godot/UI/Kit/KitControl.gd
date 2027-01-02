@tool
extends Control
# Shared layout and styling of the UI kit. Everything it builds is an internal
# child, which is neither saved nor offered as a UI Control target.

const GrabSlider = preload("res://Runtime/Godot/UI/GrabSlider.gd")
const FingerScroll = preload("res://Runtime/Godot/UI/Kit/FingerScroll.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const PartBox = preload("res://Runtime/Godot/UI/Kit/PartBox.gd")
const UiTexts = preload("res://Core/UI/UiTexts.gd")
const SeekKnob = preload("res://Runtime/Godot/UI/SeekKnob.gd")
const DialogueText = preload("res://Runtime/Godot/Display/DialogueText.gd")
const UiSound = preload("res://Runtime/Godot/Audio/UiSound.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")

const FIT := "Fit Node"
const DESIGN := "Design"

## Design takes the size from the design, and the node only says where the
## middle is. Fit Node fills the node, as in works made before the designs.
@export_enum("Design", "Fit Node") var sizing := FIT:
	set(value):
		_sizing_known = true
		sizing = value
		notify_property_list_changed()
		_changed()
# Godot leaves out of a scene what is as in the script, and there it is Fit Node. So
# an element which begins with Design says by this that it has been changed.
@export_storage var fits_node: bool:
	get: return _begins_designed and sizing == FIT
	set(value): if value: sizing = FIT
# Which of the styles it has. 0 is none, for those which can be without. Look in
# the Inspector shows it by its name.
@export_storage var design := 1:
	set(value):
		design = maxi(value, 1 if not can_be_none() else UiStyle.NONE)
		_changed()
# What this element has otherwise than its style, in the words of Style.json.
@export_storage var changes := {}:
	set(value):
		changes = value
		if not _repaint(): _changed()

## Played when a button of this element is pressed, instead of the sound of its design.
@export var press_sound: AudioStream
## Off, it is dimmed and does not react. Links and scripts can change it.
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready(): _update_enabled()
# What happens when this element tells something, as Links.gd describes.
@export_storage var events := {}

## Whether it is shown. The box in the Inspector says with what the game begins,
## and a script can read and change it at any time.
var is_shown: bool:
	get: return Shown.of(self)
	set(value): Shown.put(self, value)
signal shown_changed(value: bool)
signal hovered
signal unhovered

var _was_shown := true
# Hidden while its design was edited, so it is built again once it is seen.
var _stale := false
var _sizing_known := false
var _begins_designed := false
func begin_designed() -> void:
	_begins_designed = true
	sizing = DESIGN
var _outer: PartBox
var _measuring := false
var _body: PartBox
var _styles: Styles
var _frame := {}
# {control: [design, part]}
var _styled := {}
# {part: [w, h]} where another frame decides the size of this one.
var sized := {}
# The sound which the frame around this one gives it, as a place in Assets.
var given_sound := ""

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if _outer == null:
		_outer = PartBox.new()
		_outer.rules = {"direction": "column", "gap": 4}
		add_child(_outer, false, INTERNAL_MODE_BACK)
		_outer.minimum_size_changed.connect(_place)
		_body = PartBox.new()
		_body.set_meta(PartBox.RULES, {"grow": 1})
		_outer.add_child(_body)
		Styles.store().changed.connect(_restyle)
		if not Engine.is_editor_hint():
			mouse_entered.connect(func(): Links.tell(self, "hovered"))
			mouse_exited.connect(func(): Links.tell(self, "unhovered"))
	_rebuild()

# The name of this element in UiStyle.ELEMENTS.
func _element() -> String: return ""
func design_count() -> int: return UiStyle.DESIGNS.get(UiStyle.ELEMENTS.get(_element(), ""), 0)
func design_name() -> String: return UiStyle.ELEMENTS[_element()] + str(mini(design, design_count())) if design_count() > 0 else ""
func can_be_none() -> bool: return UiStyle.ELEMENTS.get(_element(), "") in UiStyle.CAN_BE_NONE
# Without a style it is as large as its node.
func _designed() -> bool: return design_count() > 0 and sizing == DESIGN and design != UiStyle.NONE
# A list shows its cards within the node, however many there are.
func _scrolls() -> bool: return false
# Settings of the node which count only while it fills its place.
func _fit_settings() -> Array: return []

# Whether it has something to press.
func _has_buttons() -> bool:
	return design_count() > 0 and UiStyle.PARTS[UiStyle.ELEMENTS[_element()]].values().any(func(kind): return kind in UiStyle.PRESSED)

# Whether the player can do anything with it.
func _takes_input() -> bool: return design_count() > 0 and _element() not in ["Gauge", "Toast", "Slides", "Page", "Log"]

func _validate_property(property: Dictionary) -> void:
	if property.name == "press_sound" and not _has_buttons() or property.name == "enabled" and not _takes_input(): property.usage = PROPERTY_USAGE_NONE
	elif property.name in ["sizing", "design", "changes"] and design_count() == 0: property.usage = PROPERTY_USAGE_NONE
	elif property.name == "sizing" and design == UiStyle.NONE: property.usage &= ~PROPERTY_USAGE_EDITOR
	elif property.name in _fit_settings() and _designed(): property.usage &= ~PROPERTY_USAGE_EDITOR

# In the middle of the node, or over all of it.
func _place() -> void:
	update_minimum_size()
	if _designed() and not _scrolls():
		_outer.set_anchors_and_offsets_preset(PRESET_CENTER)
		_outer.grow_horizontal = GROW_DIRECTION_BOTH
		_outer.grow_vertical = GROW_DIRECTION_BOTH
	else: _outer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

# A new text which wraps counts as very tall until it has its width. Godot keeps
# a size taken over in between when the frame then needs as much room as before,
# for example on the next page. So it is measured again once the width is known.
func _measure_later() -> void:
	if _measuring: return
	_measuring = true
	_measure.call_deferred()

func _measure() -> void:
	_measuring = false
	if not is_inside_tree(): return
	_place()
	# Any change of the direction makes Godot work out the size of the node.
	var grow := grow_vertical
	grow_vertical = GROW_DIRECTION_BOTH if grow != GROW_DIRECTION_BOTH else GROW_DIRECTION_END
	grow_vertical = grow

# Settings of the node which stand above the rules, while it fills its place.
func _adjust(_rules: Dictionary) -> void: pass
# The part which holds the others.
func _body_part() -> String: return "body"

func _get_minimum_size() -> Vector2:
	return _outer.get_combined_minimum_size() if _outer != null else Vector2.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible != _was_shown:
		_was_shown = visible
		if is_node_ready(): Links.tell(self, "shown_changed", visible)
	if what == NOTIFICATION_VISIBILITY_CHANGED and _stale and is_visible_in_tree(): _changed.call_deferred()
	if what == NOTIFICATION_THEME_CHANGED and _outer != null: _update_theme()
	# A node which the author has just added. Loaded ones already have an owner.
	elif what == NOTIFICATION_ENTER_TREE:
		if Engine.is_editor_hint() and not _sizing_known and design_count() > 0 and owner == null: sizing = DESIGN
		_sizing_known = true

func _restyle() -> void:
	if not Styles.concerns(design_name()): return
	_stale = not Styles.store().changing.is_empty() and not is_visible_in_tree()
	if not _stale: _changed()

func _changed() -> void:
	update_configuration_warnings()
	# The body is made in _ready.
	if is_node_ready() and _body != null: _rebuild()

# Frames whose parts take nothing but their Theme from a look.
const PAINTED := ["Button", "Toggle", "Choice", "Gauge"]
# Gives the parts another look without making them anew. The editor goes through
# its whole scene for every new part, which is felt while a value is dragged.
func _repaint() -> bool:
	if not is_node_ready() or _styles == null or _stale or UiStyle.ELEMENTS.get(_element(), "") not in PAINTED: return false
	var before := [_styles.design(design_name()), _text_seen(), _unseen()]
	var was := _styles
	_styles = Styles.of(self).with(design_name(), changes)
	if [_styles.design(design_name()), _text_seen(), _unseen()] != before:
		_styles = was
		return false
	_update_theme()
	_place()
	_measure_later()
	queue_redraw()
	return true

func _rebuild() -> void:
	_stale = false
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
		_styled.erase(child)
		for nested in child.find_children("*", "", true, false) + [child]:
			_styled.erase(nested)
			if nested is ScrollContainer: _styled.erase(nested.get_v_scroll_bar())
	_styles = Styles.of(self).with(design_name(), changes)
	_frame = {}
	if design_count() > 0:
		var parts := _styles.design(design_name())
		for part in sized: parts[part].size = sized[part]
		_frame = UiStyle.placed(parts, _designed(), _styles.data.fit_node.get(_element(), {}))
		if not _designed(): _adjust(_frame)
	_body.rules = _frame.get(_body_part(), {})
	_build()
	_update_theme()
	_place()
	_update_enabled()
	queue_redraw()

# Whether nothing of a button is seen: no style, and nothing added to it.
func _unseen() -> bool:
	if design != UiStyle.NONE or not can_be_none(): return false
	var look := _styles.look(design_name(), "button")
	return not _text_seen() and UiStyle.STATES.Button.all(func(state):
		var entry := Styles._state(look, state)
		var border: Array = Styles._sides(entry.get("border", 0))
		return not entry.has("image") and Styles._color(entry, "color", Color.TRANSPARENT).a == 0.0 and (border.max() == 0 or Styles._color(entry, "border_color", Color.TRANSPARENT).a == 0.0))

func _text_seen() -> bool:
	if design != UiStyle.NONE: return true
	var look := _styles.look(design_name(), "button")
	return UiStyle.STATES.Button.any(func(state): return Styles._color(Styles._state(look, state), "text_color", Styles._color(look, "text_color", Color.WHITE)).a > 0.0)

# Only the editor shows where such a button is.
func _draw() -> void:
	if not Engine.is_editor_hint() or _styles == null or not _unseen(): return
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 2.0)

# Without it neither the mouse nor a key reaches its parts.
func _update_enabled() -> void:
	_outer.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if enabled else MOUSE_BEHAVIOR_DISABLED
	_outer.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if enabled else FOCUS_BEHAVIOR_DISABLED
	_body.modulate.a = 1.0 if enabled else 0.4

func _build() -> void: pass

# Gives a control the rules and the look of a part of the frame.
func _part(control: Control, part: String) -> Control:
	var rules: Dictionary = _frame.get(part, {})
	control.set_meta(PartBox.RULES, rules)
	control.set_meta(PartBox.PART, part)
	if rules.has("min_size"): control.custom_minimum_size = Vector2(rules.min_size[0], rules.min_size[1])
	if rules.has("drawn"): _look(control, rules.drawn)
	if rules.get("hidden", false): control.hide()
	if control is HSlider and rules.get("knob_zoom", 1.0) > 1.0 and not Engine.is_editor_hint(): SeekKnob.attach(control, rules.knob_zoom, rules.drawn, self, _styles)
	if control is Label or control is Button: control.resized.connect(_measure_later)
	if control is BaseButton and not control.has_meta(&"sounds"):
		control.set_meta(&"sounds", true)
		control.connect(_sounds_on(), func(): _sound(part))
	return control

# The signal of a button at which it sounds.
func _sounds_on() -> StringName: return &"pressed"

func _sound(part: String) -> void:
	if Engine.is_editor_hint() or not is_inside_tree(): return
	var place: String = given_sound if not given_sound.is_empty() else _frame.get(part, {}).get("sound", "")
	UiSound.play(press_sound if press_sound != null else UiSound.from(place), get_tree())

func _box(part: String) -> PartBox:
	var box := PartBox.new()
	box.rules = _frame.get(part, {})
	_part(box, part)
	return box

# The contents of a card keep the inner distance of its look.
func _card_rules() -> Dictionary:
	return _frame.card.merged({"padding": _styles.look(design_name(), "card").get("padding", 0)})

# All columns of cards side by side, or no limit while the node is filled.
func _cards_width() -> float:
	if not _designed(): return INF
	var gap: Array = PartBox.Layout.pair(_frame.cards.get("gap", 0))
	return _frame.cards.columns * (_frame.card.size[0] + gap[0]) - gap[0]

# Style.json can leave out a part which would be shown now.
func _show_part(control: Control, shown: bool) -> void:
	control.visible = shown and not control.get_meta(PartBox.RULES, {}).get("hidden", false)

func _look(control: Control, drawn: Array) -> void: _styled[control] = drawn

# Prefer an inherited Theme which styles this part, otherwise use Style.json.
func _update_theme() -> void:
	if _styles == null: return
	for control in _styled: _styles.dress(control, _styled[control], self)
	# Themes made before Style.json also set the distance of the parts.
	if has_theme_constant("separation", &"InputList"):
		_body.rules = _body.rules.merged({"gap": get_theme_constant("separation", &"InputList")}, true)

func _button(text: String, part := "button") -> Button:
	var button := Button.new()
	# A text which is not seen would still need its room.
	button.text = text if _text_seen() else ""
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _unseen(): button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	FingerScroll.hand_on(button)
	_part(button, part)
	return button

# The text of a button which can be on, with the mark or the picture of its state.
static func _mark_state(button: Button, rules: Dictionary, on: bool, text: String) -> void:
	var state := 1 if on else 0
	var next: String = rules.marks[state] + text
	if button.text != next: button.text = next
	if not rules.has("mark_images"): return
	var picture := Styles.asset(rules.mark_images[state]) as Texture2D
	if button.icon != picture: button.icon = picture
	button.add_theme_constant_override("icon_max_width", int(rules.get("mark_size", 0)))

# In a list with one entry per line, \n breaks the text of an entry.
static func _broken(text: String) -> String: return text.replace("\\n", "\n")

func _label(text := "", part := "value") -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_part(label, part)
	return label

func _bar(part := "bar") -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	_part(bar, part)
	return bar

# A picture which is shown whole.
func _picture(texture: Texture2D, part := "picture") -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	_part(picture, part)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	return picture

func _long_text(text: String, part := "text") -> Label:
	var label := _label(text, part)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

# The box of a part inside a scroll area which takes all the room.
func _scrolled(scroll: ScrollContainer, part: String) -> PartBox:
	scroll.set_meta(PartBox.RULES, {"grow": 1})
	scroll.set_meta(PartBox.PART, part)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var box := PartBox.new()
	box.rules = _frame.get(part, {})
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box

# A button which offers a list. part gives its size, drawn_by its design.
func _dropdown(texts: Array, placeholder: String, part: String, drawn_by: String) -> Button:
	var result: Button = load("res://Runtime/Godot/UI/Kit/DropdownBox.gd").new()
	result.styles = _styles
	result.design_of = drawn_by
	result.around = self
	result.placeholder = placeholder
	result.texts = texts
	result.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_part(result, part)
	return result

# A field with one line, or a larger one with several.
func _text_field(placeholder: String, lines: int, max_length: int, numeric: bool, part: String) -> Control:
	var result: Control
	if lines <= 1:
		result = LineEdit.new()
		result.max_length = max_length
		result.keep_editing_on_text_submit = true
		if numeric: result.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	else:
		result = TextEdit.new()
		result.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		if max_length > 0: result.text_changed.connect(func():
			if result.text.length() <= max_length or result.has_ime_text(): return
			var caret := [result.get_caret_line(), result.get_caret_column()]
			result.text = result.text.left(max_length)
			result.set_caret_line(caret[0])
			result.set_caret_column(caret[1]))
	result.placeholder_text = placeholder
	_part(result, part)
	if _frame.get(part, {}).get("placeholder_italic", false): result.draw.connect(_lean.bind(result), CONNECT_DEFERRED)
	return result

# Godot draws the text of a field and its placeholder with one font. It would not
# draw again what changes while it draws, so this comes right after it.
static func _lean(field: Variant) -> void:
	if not is_instance_valid(field): return
	var wanted: bool = field.text.is_empty() and not field.has_ime_text()
	if wanted == field.has_theme_font_override("font"): return
	if not wanted:
		field.remove_theme_font_override("font")
		return
	var face := FontVariation.new()
	var upright: Font = field.get_theme_font("font")
	face.base_font = Styles.unspaced(upright)
	face.spacing_glyph = Styles.letter_spacing(upright)
	face.variation_transform = Transform2D(Vector2(1, DialogueText.SLANT), Vector2(0, 1), Vector2.ZERO)
	field.add_theme_font_override("font", face)

# Godot puts a composed text into the field without text_changed when the player
# clicks elsewhere before confirming it. Tells about a text which is not known.
static func _notice_text(field: Control, known: String) -> void:
	if field.text == known or field.has_ime_text(): return
	if field is LineEdit: field.text_changed.emit(field.text)
	else: field.text_changed.emit()

# A text which is put together with others. The game knows its translation, a Book
# has already written its own into the element.
func _said(text: String) -> String: return tr(text) if not Engine.is_editor_hint() and not text.is_empty() else text

# Lists of the settings as plain data, with their texts in the shown language.
static func _localized(place: String, data: Array, texts: Dictionary) -> Array:
	return UiTexts.replaced(place, data, texts) if not texts.is_empty() else data

# The NovelicaPlayer around this part, or null.
func _find_game() -> Node:
	var parent := get_parent()
	while parent != null and not parent.has_method("open_screen"): parent = parent.get_parent()
	return parent

# The box in which a frame over the whole screen keeps its parts.
func _page(blocks_clicks := true) -> PartBox:
	var panel := PanelContainer.new()
	panel.set_meta(PartBox.RULES, {"grow": 1})
	panel.mouse_filter = MOUSE_FILTER_STOP if blocks_clicks else MOUSE_FILTER_IGNORE
	_look(panel, _frame.page.drawn)
	_body.add_child(panel)
	var page := PartBox.new()
	page.rules = _frame.page
	panel.add_child(page)
	return page

# A control of the kit inside this one, with the size and the design of a part.
func _insert(control: Control, part: String, own_part: String) -> Control:
	var rules: Dictionary = _frame[part]
	control.sizing = DESIGN
	control.design = int(rules.get("design", 1))
	control.sized = {own_part: rules.size}
	control.given_sound = rules.get("sound", "")
	control.set_meta(PartBox.RULES, {"align_self": "center"})
	control.set_meta(PartBox.PART, part)
	control.visible = not rules.get("hidden", false)
	return control

# During the story the confirm key must read on instead of pressing a button.
func _screen_focus() -> FocusMode:
	var parent := get_parent()
	while parent != null and not parent.has_method("is_screen"):
		# An open Panel stands above the story.
		if parent.has_method("takes_focus"): return FOCUS_ALL
		parent = parent.get_parent()
	return FOCUS_ALL if parent != null and parent.role == "Screen" else FOCUS_NONE

func _find_book() -> Node:
	var layer := get_parent()
	while layer != null and not layer.has_method("capture_state"): layer = layer.get_parent()
	return layer.book if layer != null and is_instance_valid(layer.book) else null

# The Book, Section or Segment being played, including editor previews.
func _playing_segment() -> Node:
	var book := _find_book()
	var section = book.get_current_section() if book != null else null
	var segment = section.get_shown_segment() if section != null else null
	return segment if segment != null and (book.playing or section.playing or segment.playing) else null
