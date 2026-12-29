@tool
extends Control
# The picture or colour with which Fade covers what is shown.

const Bg = preload("res://Runtime/Godot/Block/Bg.gd")
const Calls = preload("res://Runtime/Godot/Book/Calls.gd")
# {color: weak reference}, so that one colour is one picture as long as it is used.
static var _plain := {}
var _picture := Bg.new()
var _shown: Texture2D

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

static func plain(color: Color) -> Texture2D:
	color.a = 1.0
	var known: Texture2D = _plain[color].get_ref() if _plain.has(color) else null
	if known != null: return known
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	image.fill(color)
	var result := ImageTexture.create_from_image(image)
	_plain[color] = weakref(result)
	return result

# What is behind everything after a Fade. The next Block goes on from there.
static func target(step: Dictionary, current: Texture2D) -> Texture2D:
	match step.to:
		"Color": return plain(Color.html(step.color))
		"Picture": return Calls.picture(step.picture)
	return current

func begin(picture: Texture2D, fit: String) -> void:
	_picture.fit = fit
	_picture.configure(_shown if visible else null, picture, null, 1.0, false, 0.05)
	# Where a picture leaves a part of the screen free, the story behind it goes too.
	_picture.material.set_shader_parameter("ground", ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color", Color.BLACK))
	_shown = picture
	_picture.set_progress(0.0)
	show()

func progress(value: float) -> void:
	_picture.set_progress(value)
