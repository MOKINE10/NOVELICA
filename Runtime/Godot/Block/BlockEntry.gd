@tool
class_name NovelicaBlockEntry
extends Resource

const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
const Effects = preload("res://Core/Effects/ObjectEffects.gd")

@export var display_name: String = "Object":
	set(value):
		display_name = value
		emit_changed()

## Editor layout only; for Main Text this affects the body, not the window/speaker.
## Playback always uses Start Offset and restores visibility.
@export var editor_visible: bool = true:
	set(value):
		editor_visible = value
		emit_changed()

@export_enum("general", "image", "sub_text", "main_text", "character", "video") var kind: String = "image":
	set(value):
		kind = value
		notify_property_list_changed()
		emit_changed()

@export var layer: int = 0:
	set(value):
		layer = value
		emit_changed()

@export_range(0.0, 120.0, 0.1, "or_greater") var offset: float = 0.0:
	set(value):
		offset = float(maxi(0, roundi(value * 10.0))) / 10.0 if is_finite(value) else 0.0
		emit_changed()

@export_group("Content")
@export var scene: PackedScene:
	set(value):
		scene = value
		emit_changed()

@export var capture_size: Vector2 = Vector2(500, 500):
	set(value):
		capture_size = value.max(Vector2.ONE)
		emit_changed()

@export var image: Texture2D:
	set(value):
		image = value
		emit_changed()

@export var video: VideoStream:
	set(value):
		video = value
		emit_changed()

@export_range(0.0, 3600.0, 0.001, "or_greater", "suffix:s") var video_duration: float:
	get: return CoreData.video_length(video)

@export var video_mute := false:
	set(value):
		video_mute = value
		emit_changed()

@export_group("Text")
@export_multiline var text: String = "Text":
	set(value):
		text = value
		emit_changed()

@export var speaker: String = "":
	set(value):
		speaker = value
		emit_changed()

@export_enum("Left:0", "Center:1", "Right:2") var horizontal_alignment: int = HORIZONTAL_ALIGNMENT_LEFT:
	set(value):
		horizontal_alignment = clampi(value, HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_RIGHT)
		emit_changed()

@export var font: Font:
	set(value):
		font = value
		emit_changed()

@export_range(1, 200, 1, "or_greater") var font_size: int = 40:
	set(value):
		font_size = maxi(1, value)
		emit_changed()

@export var font_color: Color = Color.WHITE:
	set(value):
		font_color = value
		emit_changed()

@export_group("Speaker")
@export var speaker_align_to_text: bool = false:
	set(value):
		speaker_align_to_text = value
		emit_changed()

@export_range(-1000, 1000, 1, "or_less", "or_greater") var speaker_offset_x: float = 0.0:
	set(value):
		speaker_offset_x = value
		emit_changed()

@export var speaker_text_visible: bool = true:
	set(value):
		speaker_text_visible = value
		emit_changed()

@export var speaker_image: Texture2D:
	set(value):
		speaker_image = value
		emit_changed()

@export_group("Character")
@export var character_id: String = "":
	set(value):
		character_id = value
		emit_changed()

@export var base_name: String = "[clear]":
	set(value):
		base_name = value
		emit_changed()

@export var expression_name: String = "[clear]":
	set(value):
		expression_name = value
		emit_changed()

@export var accessory_name: String = "[clear]":
	set(value):
		accessory_name = value
		emit_changed()

@export_dir var asset_root_path: String = "res://Resources/Assets/Fg/":
	set(value):
		asset_root_path = value
		emit_changed()

@export_group("Transform")
@export_range(-500, 500, 1) var obj_pos_x: float = 0.0:
	set(value):
		obj_pos_x = value
		emit_changed()

@export_range(-500, 500, 1) var obj_pos_y: float = 0.0:
	set(value):
		obj_pos_y = value
		emit_changed()

@export_range(0, 5.0, 0.01) var obj_scale: float = 1.0:
	set(value):
		obj_scale = value
		emit_changed()

@export_range(-180, 180, 1) var obj_rotation: float = 0.0:
	set(value):
		obj_rotation = value
		emit_changed()

@export var flip_h: bool = false:
	set(value):
		flip_h = value
		emit_changed()

@export var flip_v: bool = false:
	set(value):
		flip_v = value
		emit_changed()

@export_group("Fade")
@export var fade_enabled: bool = false:
	set(value):
		fade_enabled = value
		emit_changed()

@export_enum("LINEAR", "EASE_IN", "EASE_OUT", "EASE_IN_OUT") var fade_type: int = 0:
	set(value):
		fade_type = value
		emit_changed()

@export var fade_in: bool = true:
	set(value):
		fade_in = value
		emit_changed()

@export_range(0.1, 10.0, 0.1, "or_greater") var fade_duration: float = 1.0:
	set(value):
		fade_duration = maxf(0.0, value) if is_finite(value) else 0.0
		emit_changed()

@export_group("Slide")
@export var slide_enabled: bool = false:
	set(value):
		slide_enabled = value
		emit_changed()

@export_enum("LINEAR", "EASE_IN", "EASE_OUT", "EASE_IN_OUT") var slide_type: int = 0:
	set(value):
		slide_type = value
		emit_changed()

@export_range(-500, 500, 1) var slide_from_x: float = 0.0:
	set(value):
		slide_from_x = value
		emit_changed()

@export_range(-500, 500, 1) var slide_from_y: float = 0.0:
	set(value):
		slide_from_y = value
		emit_changed()

@export_range(0, 5.0, 0.01) var slide_from_scale: float = 1.0:
	set(value):
		slide_from_scale = value
		emit_changed()

@export_range(-180, 180, 1) var slide_from_rotation: float = 0.0:
	set(value):
		slide_from_rotation = value
		emit_changed()

@export_range(0.1, 10.0, 0.1, "or_greater") var slide_duration: float = 1.0:
	set(value):
		slide_duration = maxf(0.0, value) if is_finite(value) else 0.0
		emit_changed()

@export_group("Quake")
@export var quake_enabled: bool = false:
	set(value):
		quake_enabled = value
		emit_changed()

@export var q_decay_enabled: bool = true:
	set(value):
		q_decay_enabled = value
		if not value:
			q_jitter = false
		notify_property_list_changed()
		emit_changed()

@export_range(0, 10.0, 0.1, "or_greater") var q_duration_x: float = 0.5:
	set(value):
		q_duration_x = maxf(0.0, value) if is_finite(value) else 0.0
		emit_changed()

@export_range(0, 10.0, 0.1, "or_greater") var q_duration_y: float = 0.5:
	set(value):
		q_duration_y = maxf(0.0, value) if is_finite(value) else 0.0
		emit_changed()

@export_range(0, 2000.0, 1) var q_gain_x: float = 10.0:
	set(value):
		q_gain_x = value
		emit_changed()

@export_range(0, 2000.0, 1) var q_gain_y: float = 10.0:
	set(value):
		q_gain_y = value
		emit_changed()

@export_range(0, 50.0, 0.1) var q_frequency_x: float = 5.0:
	set(value):
		q_frequency_x = value
		emit_changed()

@export_range(0, 50.0, 0.1) var q_frequency_y: float = 5.0:
	set(value):
		q_frequency_y = value
		emit_changed()

@export var q_jitter: bool = false:
	set(value):
		q_jitter = value and q_decay_enabled
		emit_changed()

@export_range(0, 10.0, 0.1) var q_jitter_amount: float = 1.0:
	set(value):
		q_jitter_amount = value
		emit_changed()

@export_group("Text Window")
@export var window_rect_visible: bool = true:
	set(value):
		window_rect_visible = value
		emit_changed()

@export var window_position: Vector2 = Vector2(240, 780):
	set(value):
		window_position = value
		emit_changed()

@export var window_size: Vector2 = Vector2(1440, 260):
	set(value):
		window_size = value.max(Vector2.ONE)
		emit_changed()

@export var window_image: Texture2D:
	set(value):
		window_image = value
		emit_changed()

@export var window_color: Color = Color(0.04, 0.06, 0.1, 0.9):
	set(value):
		window_color = value
		emit_changed()

@export var window_fade_enabled: bool = false:
	set(value):
		window_fade_enabled = value
		emit_changed()

@export_enum("LINEAR", "EASE_IN", "EASE_OUT", "EASE_IN_OUT") var window_fade_type: int = 0:
	set(value):
		window_fade_type = value
		emit_changed()

@export var window_fade_in: bool = true:
	set(value):
		window_fade_in = value
		emit_changed()

@export_range(0.1, 10.0, 0.1, "or_greater") var window_fade_duration: float = 1.0:
	set(value):
		window_fade_duration = maxf(0.0, value) if is_finite(value) else 0.0
		emit_changed()

const TRANSFORM_PROPERTIES := ["obj_pos_x", "obj_pos_y", "obj_scale", "obj_rotation", "flip_h", "flip_v"]
const ANIMATION_PROPERTIES := [
	"fade_type", "fade_in", "fade_duration",
	"slide_type", "slide_from_x", "slide_from_y", "slide_from_scale", "slide_from_rotation", "slide_duration",
	"q_duration_x", "q_duration_y", "q_gain_x", "q_gain_y", "q_frequency_x", "q_frequency_y",
	"q_decay_enabled", "q_jitter", "q_jitter_amount"
]

const EFFECT_PROPERTIES := TRANSFORM_PROPERTIES + ANIMATION_PROPERTIES
const PLAYBACK_PROPERTIES := [
	"offset", "fade_enabled", "slide_enabled", "quake_enabled",
	"window_fade_enabled", "window_fade_type", "window_fade_in", "window_fade_duration"
]

const TIMING_PROPERTIES := ANIMATION_PROPERTIES + PLAYBACK_PROPERTIES

func _init() -> void:
	resource_local_to_scene = true

func offset_ticks() -> int:
	return roundi(offset * 10.0)

func animation_duration() -> float:
	return Effects.duration(CoreData.entry_data(self))

func apply_to(obj: Control) -> void:
	for property in EFFECT_PROPERTIES:
		obj.set(property, get(property))
	if kind == "main_text":
		obj.configure_window_fade(self)

func _validate_property(property: Dictionary) -> void:
	var key: String = property.name
	# Retain legacy scene data; material assignments now belong to Character Settings.
	if key == "asset_root_path":
		property.usage &= ~PROPERTY_USAGE_EDITOR
		return
	if not q_decay_enabled and key in ["q_jitter", "q_jitter_amount"]:
		property.usage |= PROPERTY_USAGE_READ_ONLY
	var show := true
	if key in ["scene", "capture_size"]:
		show = kind == "general"
	elif key in ["video", "video_mute", "video_duration"]:
		show = kind == "video"
		if key == "video_duration":
			property.usage &= ~PROPERTY_USAGE_STORAGE
			property.usage |= PROPERTY_USAGE_READ_ONLY
	elif key == "image":
		show = kind == "image"
	elif key in ["text", "font", "font_size", "font_color"]:
		show = kind in ["sub_text", "main_text"]
	elif key == "horizontal_alignment" or key == "speaker" or key.begins_with("speaker_") or key.begins_with("window_"):
		show = kind == "main_text"
	elif key in ["character_id", "base_name", "expression_name", "accessory_name", "asset_root_path"]:
		show = kind == "character"
	if not show:
		property.usage &= ~PROPERTY_USAGE_EDITOR
