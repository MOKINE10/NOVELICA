@tool
extends Control

const DialogueText = preload("res://Runtime/Godot/Display/DialogueText.gd")
const Layout = preload("res://Core/Layout/TextLayout.gd")
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")

var text_root: Control
var window: Control
var body: DialogueText
var speaker: DialogueText
var speaker_image: TextureRect
# The place in the window of the author, and on this screen.
var _entry: Resource
var _destination := {}
var _block_size := Vector2.ZERO
var _speaker_layout_queued := false
var _only_added := false

func _ready() -> void:
	_queue_speaker_layout()

# before and joint keep the text of earlier Blocks; see DialogueText.
func configure(entry: Resource, variables := {}, names := {}, before := [], joint := "") -> void:
	_entry = entry
	_only_added = not before.is_empty() and entry.fade_in
	_destination = LayoutData.transform_data(entry)
	_destination["speaker_align_to_text"] = entry.speaker_align_to_text
	_destination["horizontal_alignment"] = entry.horizontal_alignment
	_destination["padding_left"] = entry.window_padding_left
	_destination["speaker_offset_x"] = entry.speaker_offset_x
	var regions := Layout.regions(LayoutData.pair(entry.window_size), entry.font_size, entry.window_padding(), entry.speaker_font_size, entry.speaker_gap)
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
	text_root.pivot_offset = LayoutData.vector(regions.pivot)
	text_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text_root)
	speaker_image = TextureRect.new()
	speaker_image.name = "SpeakerImage"
	speaker_image.texture = entry.speaker_image
	speaker_image.position = LayoutData.vector(regions.speaker_position)
	speaker_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(speaker_image)
	speaker = DialogueText.new()
	speaker.name = "Speaker"
	speaker.configure(entry.speaker, entry, regions.speaker_font_size, false, variables, names)
	speaker.visible = entry.speaker_text_visible
	speaker.position = LayoutData.vector(regions.speaker_position)
	speaker.size = LayoutData.vector(regions.speaker_size)
	window.add_child(speaker)
	body = DialogueText.new()
	body.name = "Body"
	body.position = LayoutData.vector(regions.body_position)
	body.size = LayoutData.vector(regions.body_size)
	body.configure(entry.text, entry, entry.font_size, true, variables, names)
	body.continue_from(before, joint)
	text_root.add_child(body)
	body.layout_changed.connect(_queue_speaker_layout)
	_queue_speaker_layout()

func set_dialogue_alpha(alpha: float) -> void:
	# A continued text does not disappear only to fade in again.
	if _only_added:
		body.fade_added(alpha)
		return
	# Speaker stays anchored to the window while its opacity follows the dialogue.
	text_root.modulate.a = alpha
	speaker.modulate.a = alpha
	speaker_image.modulate.a = alpha

# Puts the window where it belongs in a frame of this size.
func place(frame: Vector2) -> void:
	var view := ScreenView.shared()
	var rect: Rect2 = view.text_window(Rect2(_entry.window_position, _entry.window_size), frame, _entry.window_reference.to_snake_case())
	window.position = rect.position
	if window.size == rect.size: return
	var regions := Layout.regions(LayoutData.pair(rect.size), _entry.font_size, _entry.window_padding(), _entry.speaker_font_size, _entry.speaker_gap)
	window.size = rect.size
	text_root.size = rect.size
	text_root.pivot_offset = LayoutData.vector(regions.pivot)
	body.size = LayoutData.vector(regions.body_size)
	speaker.size = LayoutData.vector(regions.speaker_size)
	_queue_speaker_layout()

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
	var line := {}
	if _destination.speaker_align_to_text:
		line = {"x": body.position.x, "y": body.position.y, "width": body.size.x,
			"left": 0.0, "style_width": 0.0, "first_width": body.first_line_width()}
	var x := Layout.speaker_x(_destination, LayoutData.pair(_block_size), LayoutData.pair(window.size), line)
	window.get_node("Speaker").position.x = x
	window.get_node("SpeakerImage").position.x = x
