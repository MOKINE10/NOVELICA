@tool
class_name NovelicaFreeMap
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## Buttons at any place of a picture. As the input of Wait Input the chosen one
## gives the answer.
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")

@export var background: Texture2D:
	set(value):
		background = value
		_changed()
## Contain shows the whole picture, Cover fills the place with it.
@export_enum("Contain", "Cover") var fit := "Contain":
	set(value):
		fit = value
		_changed()
@export var spots: Array[NovelicaMapSpot] = []
## How a spot looks until its condition is true.
@export_enum("Unknown", "Disabled", "Hidden") var while_locked := "Hidden":
	set(value):
		while_locked = value
		_changed()
@export var unknown := "？？？":
	set(value):
		unknown = value
		_changed()
# Shown before anybody asks for it, as start_open of the others.
@export_storage var always_shown := false

## value is that of the spot. Also for one which does not answer.
signal spot_pressed(value: Variant)

var translated := {}:
	set(value):
		translated = value
		_changed()
var _data := []
var _shown := []
var _buttons := {}
var _seen := 0
var _area: Control

func _init() -> void: begin_designed()
func _element() -> String: return "FreeMap"
func _scrolls() -> bool: return true
func starts_by() -> StringName: return &"always_shown"
func _body_part() -> String: return ""
func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "sizing": property.usage &= ~PROPERTY_USAGE_EDITOR

func data() -> Array: return _localized("spots", NovelicaMapSpot.plain_list(spots), translated)

func shown_spots() -> Array: return spots.filter(func(item): return item != null)

func _states() -> Array:
	return _data.map(func(spot): return Engine.is_editor_hint() and not Links.preview(self) or Actions.allowed(spot, self))

func _build() -> void:
	_data = data()
	_shown = _states()
	_buttons.clear()
	_area = Control.new()
	_area.set_meta(PartBox.RULES, {"grow": 1})
	_area.clip_contents = fit == "Cover"
	_area.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(_area)
	if background != null:
		var picture := TextureRect.new()
		picture.texture = background
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if fit == "Cover" else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_area.add_child(picture)
		picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in _data.size():
		if not _shown[i] and while_locked == "Hidden": continue
		var button := _spot(i)
		_buttons[i] = button
		_area.add_child(button)
	_area.resized.connect(_arrange)
	_arrange.call_deferred()

func _spot(i: int) -> Button:
	var spot: Dictionary = _data[i]
	var hidden: bool = not _shown[i] and while_locked == "Unknown"
	var button := _button("", "card")
	button.disabled = not _shown[i]
	button.pressed.connect(press.bind(i))
	var content := PartBox.new()
	content.rules = _card_rules().merged({"align": ["stretch", "center"]}, true)
	button.add_child(content)
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if not _shown[i]: content.modulate.a = 0.4
	if spot.picture != null and not hidden: content.add_child(_picture(spot.picture))
	var label := _label(unknown if hidden else spot.label, "label")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = MOUSE_FILTER_IGNORE
	_show_part(label, not label.text.is_empty())
	content.add_child(label)
	content.minimum_size_changed.connect(_arrange.call_deferred)
	return button

# Where the picture lies within the map.
func map_rect() -> Rect2:
	var room := _area.size
	if background == null or room.x <= 0.0 or room.y <= 0.0: return Rect2(Vector2.ZERO, room)
	var picture := background.get_size()
	var ratios := room / picture
	var shown := picture * (maxf(ratios.x, ratios.y) if fit == "Cover" else minf(ratios.x, ratios.y))
	return Rect2((room - shown) / 2.0, shown)

func _arrange() -> void:
	if not is_instance_valid(_area): return
	var place := map_rect()
	for i in _buttons:
		var button: Button = _buttons[i]
		var least: Array = _frame.card.get("min_size", [0, 0])
		button.size = Vector2(least[0], maxf(least[1], button.get_child(0).get_combined_minimum_size().y))
		button.position = (place.position + place.size * _data[i].position - button.size / 2.0).round()

func press(i: int) -> void:
	var spot: Dictionary = _data[i]
	if Engine.is_editor_hint() and not Links.preview(self) or not _shown[i]: return
	Links.tell(self, "spot_pressed", _answer(i))
	if spot.answers and is_inside_tree(): _send(_answer(i))

# The answer is the same in every language.
func _answer(i: int) -> Variant: return answer_of(NovelicaMapSpot.plain_list(spots)[i])

static func answer_of(spot: Dictionary) -> Variant:
	return Rules.literal(spot.value) if not spot.value.strip_edges().is_empty() else spot.label

func suggestions() -> Array:
	var options := []
	var preview := Links.preview(self)
	for i in _data.size():
		if not _data[i].answers or preview and not _shown[i]: continue
		var option := {"text": _data[i].label, "value": _answer(i)}
		if preview: option.spot = i
		options.append(option)
	return options

func _process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint() and not Links.preview(self):
		var now := hash(data())
		if now != _seen:
			_seen = now
			_changed()
		return
	if _states() != _shown: _rebuild()

# The spot below a place on the canvas, or -1. For the editor.
func spot_at(point: Vector2) -> int:
	var keys := _buttons.keys()
	keys.reverse()
	for i in keys:
		if _buttons[i].get_global_rect().has_point(point): return i
	return -1

func share_at(point: Vector2) -> Vector2:
	var place := map_rect()
	return ((point - _area.global_position - place.position) / place.size).clamp(Vector2.ZERO, Vector2.ONE).snapped(Vector2(0.001, 0.001))

func _focus_target() -> Control:
	for i in _buttons:
		if not _buttons[i].disabled: return _buttons[i]
	return null

func _problem() -> String:
	var seen := {}
	for spot in _data:
		if spot.label.is_empty() and spot.picture == null: return "A spot needs a label or a picture."
		if not spot.answers: continue
		var answer: Variant = answer_of(spot)
		if str(answer).is_empty(): return "A spot without a label needs a value."
		if seen.has(var_to_str(answer)): return "Two spots answer with " + str(answer)
		seen[var_to_str(answer)] = true
	return "Add at least one spot." if _data.is_empty() else ""
