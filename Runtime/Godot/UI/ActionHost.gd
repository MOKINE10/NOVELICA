extends Node
# Asks and shows pictures for the actions of a Book which is played without a
# NovelicaPlayer around it.
const Windows = preload("res://Runtime/Godot/UI/Windows.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")

var _window: CanvasLayer

static func of(layer: Node) -> Node:
	var result: Node = layer.get_node_or_null("NovelicaActionHost")
	if result == null:
		result = new()
		result.name = "NovelicaActionHost"
		layer.add_child(result, false, INTERNAL_MODE_BACK)
	return result

func has_dialog() -> bool: return _window != null

func say(message: String, close := "") -> void: _open(message, [[close if not close.is_empty() else "閉じる", Callable()]])

func ask(question: String, action: Callable, yes := "", no := "") -> void:
	_open(question, [[yes if not yes.is_empty() else "はい", action], [no if not no.is_empty() else "いいえ", Callable()]])

func _open(message: String, buttons: Array) -> void:
	_close()
	_window = Windows.question(Styles.standard(), 1, get_parent().ui_root, message, buttons, _close)
	add_child(_window)

func show_image(picture: Texture2D) -> void:
	_close()
	_window = Windows.picture(picture, _close)
	add_child(_window)

func _close() -> void:
	if _window != null: _window.queue_free()
	_window = null

func _input(event: InputEvent) -> void:
	if _window == null or not (event.is_action_pressed("ui_cancel") or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed): return
	_close()
	get_viewport().set_input_as_handled()
