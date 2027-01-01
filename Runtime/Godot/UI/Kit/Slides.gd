@tool
class_name NovelicaSlides
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Logos and notices one after another, each fading in and out, and then another
## screen. A click or the confirm key goes to the next one.
const SlidePage = preload("res://Runtime/Godot/UI/Kit/SlidePage.gd")

@export var slides: Array[NovelicaSlide] = []:
	set(value):
		slides = value
		_changed()
@export_range(0.1, 60.0, 0.1, "or_greater", "suffix:s") var seconds := 2.0
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade := 0.4
## The node name of the screen which comes after the last one.
@export var next_screen := "Title"
## Which one is seen while editing. Not saved.
@export_range(1, 20) var preview_slide := 1:
	set(value):
		preview_slide = value
		if is_node_ready() and Engine.is_editor_hint(): _show(value - 1)

var _se_player: AudioStreamPlayer
var _se_started := false
var _items: Array[NovelicaSlide] = []
var _pages := []
var _index := -1
var _time := 0.0
var _seen := 0

func _body_part() -> String: return ""
func _scrolls() -> bool: return true

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "preview_slide": property.usage = PROPERTY_USAGE_EDITOR

func _ready() -> void:
	super()
	if not Engine.is_editor_hint(): mouse_filter = MOUSE_FILTER_STOP

func _build() -> void:
	_seen = _state()
	_pages.clear()
	_items.clear()
	var area := Control.new()
	area.set_meta(PartBox.RULES, {"grow": 1})
	area.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(area)
	for slide in slides:
		if slide == null: continue
		_items.append(slide)
		var page := SlidePage.new()
		page.text = slide.text
		page.picture = slide.picture
		page.picture_fit = slide.picture_fit
		page.design = slide.design
		area.add_child(page)
		page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_pages.append(page)
	# A layout rebuild must not restart the page or its sound.
	var elapsed := _time
	_show(clampi(preview_slide - 1, 0, maxi(0, _pages.size() - 1)) if Engine.is_editor_hint() else maxi(0, _index), false)
	_time = elapsed

# The slides are resources, which do not tell that they have changed.
func _state() -> int: return hash(slides.map(func(item): return [item.text, item.picture, item.picture_fit, item.design] if item != null else null))

func _show(index: int, restart := true) -> void:
	if restart:
		_se_started = false
		if _se_player != null: _se_player.stop()
	_index = index
	_time = 0.0
	for i in _pages.size():
		_pages[i].visible = i == index
		_pages[i].modulate.a = 0.0 if fade > 0.0 and not Engine.is_editor_hint() else 1.0

func _play_due_se() -> void:
	if _se_started or _index < 0 or _index >= _items.size(): return
	var slide := _items[_index]
	if slide.se == null or slide.se_offset > _time or slide.se_offset >= seconds: return
	_se_started = true
	if _se_player == null:
		_se_player = AudioStreamPlayer.new()
		_se_player.bus = UiSound.Mixer.bus("SE")
		add_child(_se_player, false, INTERNAL_MODE_BACK)
	# Disable imported loops without changing other users of this clip.
	var clip := slide.se
	if clip is AudioStreamWAV and clip.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		clip = clip.duplicate()
		clip.loop_mode = AudioStreamWAV.LOOP_DISABLED
	elif (clip is AudioStreamMP3 or clip is AudioStreamOggVorbis) and clip.loop:
		clip = clip.duplicate()
		clip.loop = false
	_se_player.stream = clip
	_se_player.volume_linear = slide.se_volume / 100.0
	_se_player.play()

# When the screen opens another time.
func begin_again() -> void: _show(0)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		if _state() != _seen: _changed()
		return
	if _index < 0 or not is_visible_in_tree(): return
	if _index >= _pages.size():
		if _index > _pages.size(): return
		_index += 1
		var game := _find_game()
		if game != null: game.go_to(next_screen)
		return
	_time += delta
	_play_due_se()
	if fade > 0.0: _pages[_index].modulate.a = clampf(minf(_time, seconds - _time) / fade, 0.0, 1.0)
	if _time >= seconds: _show(_index + 1)

func skip() -> void:
	if _index < _pages.size(): _show(_index + 1)

func _gui_input(event: InputEvent) -> void:
	if not Engine.is_editor_hint() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed: skip()

func _unhandled_input(event: InputEvent) -> void:
	if not Engine.is_editor_hint() and is_visible_in_tree() and event.is_action_pressed("ui_accept"): skip()
