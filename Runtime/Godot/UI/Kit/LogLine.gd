@tool
extends Label
# A label which draws its text like the dialogue of the story, with its notation:
# readings, superscripts, colors and pictures. The look is that of the label.
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const DialogueText = preload("res://Runtime/Godot/Display/DialogueText.gd")

# [[joint, text, values]], the earliest first.
var parts := []
var names := {}
var _drawn: DialogueText
var _style := Entry.new()
var _waits := false

func _ready() -> void:
	resized.connect(_later)
	_later()

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready(): _later()

func _later() -> void:
	if _waits: return
	_waits = true
	_write.call_deferred()

func _write() -> void:
	_waits = false
	if not is_inside_tree() or size.x <= 0.0: return
	var box := get_theme_stylebox("normal")
	_style.font = Styles.unspaced(get_theme_font("font"))
	_style.letter_spacing = Styles.letter_spacing(get_theme_font("font"))
	_style.font_size = get_theme_font_size("font_size")
	_style.font_color = get_theme_color("font_color")
	_style.line_spacing = get_theme_constant("line_spacing")
	var outline := get_theme_constant("outline_size")
	_style.edge = outline > 0
	if outline > 0:
		_style.edge_size = maxi(1, roundi(outline / float(DialogueText.OUTLINE_UNIT)))
		_style.edge_color = get_theme_color("font_outline_color")
	_style.horizontal_alignment = horizontal_alignment
	if _drawn != null: _drawn.free()
	_drawn = DialogueText.new()
	_drawn.position = box.get_offset()
	_drawn.size = Vector2(maxf(1.0, size.x - box.get_minimum_size().x), 1.0)
	add_child(_drawn, false, INTERNAL_MODE_BACK)
	_drawn.configure("", _style, _style.font_size, true, {}, names)
	_drawn.show_parts(parts)
	var height := ceilf(_drawn.get_text_height())
	_drawn.size.y = height
	custom_minimum_size.y = height + box.get_minimum_size().y
