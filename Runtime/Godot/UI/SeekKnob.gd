extends TextureRect
# The knob of the seek bar, or of a slider, while the player holds it, drawn larger over the
# usual one. The bar itself does not change, so the way of the knob is the same.
const Model = preload("res://Core/UI/SeekPreview.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const SHRINK := 0.1

var _age := 0.0
var _zoom := 1.0
var _made := []
# Only as a part of a slider: [zoom, design and part, whose Themes count]
var _own := []
var _held := false

# Lets the knob of a slider grow while it is held.
static func attach(slider: HSlider, zoom: float, drawn: Array, around: Control) -> void:
	var knob := new()
	knob.name = "Knob"
	knob._own = [zoom, drawn, around]
	knob.z_index = 1
	slider.add_child(knob)
	slider.drag_started.connect(func(): knob._held = true)
	slider.drag_ended.connect(func(_changed): knob._held = false)

func _process(delta: float) -> void:
	if _own.is_empty() or not _held and not visible: return
	var slider: HSlider = get_parent()
	var ratio := (slider.value - slider.min_value) / maxf(0.0001, slider.max_value - slider.min_value)
	follow(slider, _held, _own[0], ratio, [] if Styles.is_themed(_own[2], _own[1]) else _own[1], delta)

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	hide()

# The size of the knob now, as a factor.
func current() -> float: return _zoom if visible else 1.0

# place: where the knob is, from 0 to 1, or less than 0 without one.
# styled: the design and the part whose knob it is, or empty when a Theme draws it.
func follow(bar: HSlider, held: bool, zoom: float, place: float, styled: Array, delta: float) -> void:
	if held:
		_age += delta
		_zoom = Model.knob_scale(zoom, _age)
	else:
		_age = 0.0
		_zoom = move_toward(_zoom, 1.0, (zoom - 1.0) * delta / SHRINK)
	visible = _zoom > 1.0 and bar.is_visible_in_tree() and place >= 0.0
	if not visible: return
	var usual := bar.get_theme_icon("grabber")
	var key := [usual, zoom, styled]
	if key != _made:
		_made = key
		texture = _large(usual, zoom, styled)
	size = usual.get_size() * _zoom
	var lower := float(bar.get_theme_constant("grabber_offset"))
	var center := Vector2(Model.knob_center(place, bar.size.x, usual.get_width(), 1), bar.size.y * 0.5 + lower)
	var inside := get_parent() == bar
	position = (Vector2.ZERO if inside else bar.position) + center - Vector2(size.x * 0.5, Model.knob_above(usual.get_height(), size.y, lower))
	if not inside: modulate = bar.modulate

# Drawn anew at the full size, so that the edge stays sharp.
func _large(usual: Texture2D, zoom: float, styled: Array) -> Texture2D:
	if styled.is_empty(): return usual
	var entry: Dictionary = Styles._state(Styles.of(self).look(styled[0], styled[1]), "knob_hover").duplicate()
	if entry.has("image"): return Styles.knob(entry)
	entry.size = usual.get_width() * zoom
	entry.border = float(entry.get("border", 0)) * zoom
	return Styles.knob(entry)
