class_name NovelicaSlides
extends Control
## Shows its children one after another, each fading in and out, and then goes
## on to another screen. A click or the confirm key goes to the next one.

@export_range(0.1, 60.0, 0.1, "or_greater", "suffix:s") var seconds := 2.0
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade := 0.4
@export var next_screen := "Title"

var _index := -1
var _time := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	_show(0)

func _pages() -> Array:
	return get_children().filter(func(child): return child is Control)

func _show(index: int) -> void:
	_index = index
	_time = 0.0
	var pages := _pages()
	for i in pages.size():
		pages[i].visible = i == index
		pages[i].modulate.a = 0.0 if fade > 0.0 else 1.0
		# The click belongs to the slides, also on top of a picture.
		pages[i].mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var pages := _pages()
	if _index >= pages.size():
		var game := get_parent()
		while game != null and not game.has_method("open_screen"): game = game.get_parent()
		set_process(false)
		if game != null: game.go_to(next_screen)
		return
	_time += delta
	if fade > 0.0: pages[_index].modulate.a = clampf(minf(_time, seconds - _time) / fade, 0.0, 1.0)
	if _time >= seconds: _show(_index + 1)

func skip() -> void:
	if _index < _pages().size(): _show(_index + 1)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed: skip()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_accept"): skip()
