@tool
extends HBoxContainer
# Chooses a picture or a sound, kept as its place in Assets.

const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Session = preload("res://Runtime/Godot/Audio/AudioSession.gd")
const KINDS := {"Picture": ["res://Assets/Bg", "*.png, *.jpg, *.jpeg, *.webp ; Picture"], "Sound": ["res://Assets/Audio", "*.wav, *.ogg, *.mp3 ; Audio"]}
var button := Button.new()
var _kind := ""
var _path := ""
var _changed: Callable

func setup(kind: String, value: String, changed: Callable) -> void:
	_kind = kind
	_path = GodotAssets.runtime_path(value)
	_changed = changed
	button.text = "Choose…" if value.is_empty() else value.get_file()
	if kind == "Sound" and not value.is_empty():
		var stream := Session.source(_path)
		button.text += "   ·   (Missing)" if stream == null else "   ·   %.2f s" % stream.get_length()
	elif not value.is_empty() and not ResourceLoader.exists(_path): button.text += "   ·   (Missing)"
	button.tooltip_text = value
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(_browse)
	add_child(button)
	var clear := Button.new()
	clear.text = "×"
	clear.tooltip_text = "Clear"
	clear.disabled = value.is_empty()
	clear.pressed.connect(func(): changed.call(""))
	add_child(clear)

func _browse() -> void:
	var picker := FileDialog.new()
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_RESOURCES
	picker.root_subfolder = "res://Assets"
	picker.filters = PackedStringArray([KINDS[_kind][1]])
	picker.current_dir = _path.get_base_dir() if not _path.is_empty() else KINDS[_kind][0]
	picker.file_selected.connect(choose)
	picker.visibility_changed.connect(func():
		if not picker.visible: picker.queue_free())
	add_child(picker)
	picker.popup_centered_ratio(0.65)

func choose(path: String) -> void: _changed.call(GodotAssets.stored_path(path))
