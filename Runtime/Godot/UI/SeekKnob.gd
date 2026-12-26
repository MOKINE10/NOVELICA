extends TextureRect
# The knob of the seek bar while the player holds it, drawn larger over the
# usual one. The bar itself does not change, so the way of the knob is the same.
const Model = preload("res://Core/UI/SeekPreview.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const SHRINK := 0.1

var _age := 0.0
var _zoom := 1.0
var _made := []

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	hide()

# The size of the knob now, as a factor.
func current() -> float: return _zoom if visible else 1.0

# styled: the design whose knob it is, or empty when a Theme draws the bar.
func follow(bar: HSlider, held: bool, zoom: float, count: int, styled: String, delta: float) -> void:
	if held:
		_age += delta
		_zoom = Model.knob_scale(zoom, _age)
	else:
		_age = 0.0
		_zoom = move_toward(_zoom, 1.0, (zoom - 1.0) * delta / SHRINK)
	visible = _zoom > 1.0 and bar.is_visible_in_tree() and count > 0
	if not visible: return
	var usual := bar.get_theme_icon("grabber")
	var key := [usual, zoom, styled]
	if key != _made:
		_made = key
		texture = _large(usual, zoom, styled)
	size = usual.get_size() * _zoom
	var lower := float(bar.get_theme_constant("grabber_offset"))
	var center := Vector2(Model.knob_center(bar.value, bar.size.x, usual.get_width(), count), bar.size.y * 0.5 + lower)
	position = bar.position + center - Vector2(size.x * 0.5, Model.knob_above(usual.get_height(), size.y, lower))
	modulate = bar.modulate

# Drawn anew at the full size, so that the edge stays sharp.
func _large(usual: Texture2D, zoom: float, styled: String) -> Texture2D:
	if styled.is_empty(): return usual
	var entry: Dictionary = Styles._state(Styles.of(self).look(styled, "bar"), "knob_hover").duplicate()
	if entry.has("image"): return Styles.knob(entry)
	entry.size = usual.get_width() * zoom
	entry.border = float(entry.get("border", 0)) * zoom
	return Styles.knob(entry)
