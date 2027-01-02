@tool
class_name NovelicaToast
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## The place where short messages appear and go again by themselves. They come
## from the Function or the action Show Toast.

@export_range(0.5, 20.0, 0.1, "or_greater", "suffix:s") var seconds := 3.0
@export_range(0.0, 2.0, 0.01, "suffix:s") var fade := 0.25
## The oldest one goes when there are more.
@export_range(1, 10) var most := 3

var _shown := []

func _init() -> void:
	begin_designed()
	mouse_filter = MOUSE_FILTER_IGNORE
func _element() -> String: return "Toast"
func _scrolls() -> bool: return true
func _body_part() -> String: return "toasts"
func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "sizing": property.usage &= ~PROPERTY_USAGE_EDITOR

func _build() -> void:
	var texts: Array = _shown.map(func(item): return [item.text, item.age])
	_shown.clear()
	if Engine.is_editor_hint(): _add("ここに知らせが出ます。")
	for item in texts: _add(item[0], item[1])

func show_toast(text: String) -> void:
	_add(text)
	while _shown.size() > most: _remove(_shown[0])
	_update_theme()

func _add(text: String, age := 0.0) -> void:
	var panel := PanelContainer.new()
	_part(panel, "toast")
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var box := PartBox.new()
	box.rules = _frame.toast
	panel.add_child(box)
	var label := _label(text, "text")
	label.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(label)
	_body.add_child(panel)
	if not Engine.is_editor_hint(): panel.modulate.a = 0.0
	_shown.append({"node": panel, "text": text, "age": age})

func _remove(item: Dictionary) -> void:
	_shown.erase(item)
	_styled.erase(item.node)
	for nested in item.node.find_children("*", "", true, false): _styled.erase(nested)
	_body.remove_child(item.node)
	item.node.queue_free()

func clear() -> void:
	for item in _shown.duplicate(): _remove(item)

func _process(delta: float) -> void:
	if Engine.is_editor_hint() and not Links.preview(self): return
	for item in _shown.duplicate():
		item.age += delta
		var left: float = seconds + 2.0 * fade - item.age
		item.node.modulate.a = 1.0 if fade <= 0.0 else clampf(minf(item.age, left) / fade, 0.0, 1.0)
		if left <= 0.0: _remove(item)
