extends TextureRect
# The knob of the seek bar, or of a slider, while the player holds it, drawn larger in place
# of the usual one. That one only turns transparent, so the way of the knob is the same.
const Model = preload("res://Core/UI/SeekPreview.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const SHRINK := 0.1
const ICONS := ["grabber", "grabber_highlight", "grabber_disabled"]

var _age := 0.0
var _zoom := 1.0
var _made := []
# The usual knob while it is hidden, and the icons which the slider had of its own.
var _usual: Texture2D
var _icons := {}
# Where the look of the knob comes from.
var styles: RefCounted
# Only as a part of a slider: [zoom, design and part, whose Themes count]
var _own := []
var _held := false

# Lets the knob of a slider grow while it is held.
static func attach(slider: HSlider, zoom: float, drawn: Array, around: Control, from: RefCounted) -> void:
	var knob := new()
	knob.styles = from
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
	follow(slider, _held, _own[0], ratio, [] if styles.leaves(_own[2], _own[1]) else _own[1], delta)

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
	if not visible:
		_restore(bar)
		return
	if _usual == null: _hide_usual(bar)
	var usual := _usual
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

# Otherwise it would show through a knob which is not opaque.
func _hide_usual(bar: HSlider) -> void:
	_usual = bar.get_theme_icon("grabber")
	for item in ICONS:
		if bar.has_theme_icon_override(item): _icons[item] = bar.get_theme_icon(item)
	var empty := ImageTexture.create_from_image(Image.create_empty(maxi(1, _usual.get_width()), maxi(1, _usual.get_height()), false, Image.FORMAT_RGBA8))
	# The line of the seek bar is placed by it.
	if _usual.has_meta("height_before"): empty.set_meta("height_before", _usual.get_meta("height_before"))
	for item in ICONS: bar.add_theme_icon_override(item, empty)

func _restore(bar: HSlider) -> void:
	if _usual == null: return
	for item in ICONS:
		if _icons.has(item): bar.add_theme_icon_override(item, _icons[item])
		else: bar.remove_theme_icon_override(item)
	_usual = null
	_icons = {}

# Drawn anew at the full size, so that the edge stays sharp.
func _large(usual: Texture2D, zoom: float, styled: Array) -> Texture2D:
	if styled.is_empty(): return usual
	var entry: Dictionary = Styles._state(styles.look(styled[0], styled[1]), "knob_hover").duplicate()
	if entry.has("image"): return Styles.knob(entry)
	entry.size = usual.get_width() * zoom
	entry.border = float(entry.get("border", 0)) * zoom
	return Styles.knob(entry)
