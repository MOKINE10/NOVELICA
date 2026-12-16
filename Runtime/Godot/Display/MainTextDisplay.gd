@tool
extends Control

const DialogueText = preload("res://Runtime/Godot/Display/DialogueText.gd")

var text_root: Control
var window: Control
var body: DialogueText
var speaker: DialogueText
var speaker_image: TextureRect
var _entry: Resource
var _block_size := Vector2.ZERO
var _speaker_layout_queued := false

func _ready() -> void:
	_queue_speaker_layout()

func configure(entry: Resource) -> void:
	_entry = entry
	for child in get_children():
		remove_child(child)
		child.queue_free()
	size = entry.window_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = entry.window_color
	bg.visible = entry.window_rect_visible
	window = Control.new()
	window.name = "Window"
	window.position = entry.window_position
	window.size = entry.window_size
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(window)
	bg.name = "Bg"
	window.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var window_image := TextureRect.new()
	window_image.name = "Image"
	window_image.texture = entry.window_image
	window_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	window_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(window_image)
	window_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text_root = Control.new()
	text_root.name = "Text"
	text_root.position = entry.window_position
	text_root.size = entry.window_size
	text_root.pivot_offset = entry.window_size / 2.0
	text_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text_root)
	speaker_image = TextureRect.new()
	speaker_image.name = "SpeakerImage"
	speaker_image.texture = entry.speaker_image
	speaker_image.position = Vector2(28, 14)
	speaker_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(speaker_image)
	speaker = DialogueText.new()
	speaker.name = "Speaker"
	speaker.configure(entry.speaker, entry, maxi(16, roundi(entry.font_size * 0.8)))
	speaker.visible = entry.speaker_text_visible
	speaker.position = Vector2(28, 14)
	speaker.size = Vector2(maxf(1.0, size.x - 56), 48)
	window.add_child(speaker)
	body = DialogueText.new()
	body.name = "Body"
	body.position = Vector2(28, 68)
	body.size = Vector2(maxf(1.0, size.x - 56), maxf(1.0, size.y - 88))
	body.configure(entry.text, entry, entry.font_size, true)
	text_root.add_child(body)
	body.layout_changed.connect(_queue_speaker_layout)
	_queue_speaker_layout()

func set_dialogue_alpha(alpha: float) -> void:
	# Speaker stays anchored to the window while its opacity follows the dialogue.
	text_root.modulate.a = alpha
	speaker.modulate.a = alpha
	speaker_image.modulate.a = alpha

func set_block_size(value: Vector2) -> void:
	if _block_size != value:
		_block_size = value
		_queue_speaker_layout()

func _queue_speaker_layout() -> void:
	if _speaker_layout_queued or not is_inside_tree():
		return
	_speaker_layout_queued = true
	call_deferred("_update_speaker_layout")

func _update_speaker_layout() -> void:
	_speaker_layout_queued = false
	if not is_instance_valid(body) or not is_inside_tree():
		return
	var x := 28.0
	if _entry.speaker_align_to_text:
		# Use Godot's shaped first-line width (including wrapping), not string length.
		var start := body.position + body.get_line_start()
		# Use the saved destination layout. Animated NodeObj properties never feed back here.
		var signed_scale := Vector2(-_entry.obj_scale if _entry.flip_h else _entry.obj_scale, -_entry.obj_scale if _entry.flip_v else _entry.obj_scale)
		var transform := Transform2D(deg_to_rad(_entry.obj_rotation), signed_scale, 0.0, Vector2.ZERO)
		var origin: Vector2 = window.position + (window.size * _entry.obj_scale + _block_size) * Vector2(_entry.obj_pos_x, _entry.obj_pos_y) / 1000.0
		transform.origin = origin + text_root.pivot_offset - transform.basis_xform(text_root.pivot_offset)
		x = (transform * start).x - window.position.x
	x += _entry.speaker_offset_x
	speaker.position.x = x
	speaker_image.position.x = x
