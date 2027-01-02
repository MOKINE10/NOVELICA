@tool
extends Node
# While the 2D view shows a Book on a screen of another shape, a copy of its UI
# lies where the game would put it, and the UI itself is not drawn. The copy only
# repeats what the UI shows. Nothing of it is saved.
const Copy = preload("res://addons/novelica_block/ControllerUI.gd")
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const PAUSE := 0.3

# What a layer asks the scope of a copy. This one never plays.
var playing := false
var variables := {}
var _copy: Copy
# The next one, until its elements have their places.
var _next: Copy
var _frames := 0
var _old := false
var _wait := 0.0

func _ready() -> void:
	Styles.store().changed.connect(renew)

# After any change of the scene. A large UI takes a moment, so wait for a pause.
func renew() -> void:
	_old = true
	_wait = PAUSE

func _process(delta: float) -> void:
	var book := EditorInterface.get_edited_scene_root()
	var layer: Node = book.get_ui_layer() if book != null and book.has_method("get_ui_layer") else null
	if ScreenView.shared().preview == Vector2.ZERO or not layer is NovelicaUI or not layer.is_node_ready(): layer = null
	if _copy != null and (not is_instance_valid(_copy.original) or _copy.original != layer): close()
	# The Controller shows a copy of its own.
	if layer == null or layer.preview_scope != null: return
	_wait -= delta
	if _next == null and (_copy == null or _old and _wait <= 0.0):
		_old = false
		_frames = 0
		_next = Copy.new()
		_next.make(book, self)
		if _copy != null: _next.live.ui_root.modulate.a = 0.0
	if _next != null:
		_frames += 1
		_repeat(_next)
		if _frames > 2: _change()
	if _copy != null: _repeat(_copy)

func _change() -> void:
	var before := _copy
	_copy = _next
	_next = null
	if before != null: _remove(before)
	_copy.live.ui_root.modulate.a = 1.0
	# The one before has taken its scale with it.
	_copy.live.follow_preview()

func _repeat(copy: Copy) -> void:
	copy.live.visible = copy.original.visible
	copy.live.ui_root.visible = copy.original.ui_root.visible
	for i in copy.parts.size():
		var from: Variant = copy.sources[i]
		var to: Variant = copy.parts[i]
		if not is_instance_valid(from) or not is_instance_valid(to): continue
		if to.visible != from.visible: to.visible = from.visible
		if to.modulate != from.modulate: to.modulate = from.modulate
	var bar: HSlider = copy.original.seek_bar
	var shown: HSlider = copy.live.seek_bar
	if is_instance_valid(bar) and is_instance_valid(shown):
		shown.editable = bar.editable
		shown.max_value = bar.max_value
		shown.set_value_no_signal(bar.value)
	copy.live._follow_current()

func _remove(copy: Copy) -> void:
	if not is_instance_valid(copy.live): return
	var parent: Node = copy.live.get_parent()
	if parent != null: parent.remove_child(copy.live)
	copy.live.queue_free()
	copy.live = null

func close() -> void:
	for copy in [_next, _copy]:
		if copy == null: continue
		_remove(copy)
		if not is_instance_valid(copy.original): continue
		var book: Variant = copy.original.book
		var layer: Variant = book.get_ui_layer() if is_instance_valid(book) else null
		# The Controller has hidden it as well, and has a copy with a scale of its own.
		if is_instance_valid(layer) and layer != copy.original: layer.follow_preview()
		else: copy.show_original()
	_next = null
	_copy = null

func _exit_tree() -> void: close()
