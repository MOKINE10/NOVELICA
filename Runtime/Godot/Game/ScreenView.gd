@tool
extends RefCounted
# Shows the game in its window as Core/Layout/ScreenFit.gd says. There is one
# for the whole game. Until something has started it, a Book simply fills the
# node around it, as in the editor and inside another project.
const Fit = preload("res://Core/Layout/ScreenFit.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const STANDARD := "res://Assets/UI/Screens.json"
const HOLDER := &"novelica_screen_view"

# Another area, or another size of the texts.
signal changed
# Another scale of the elements over the story.
signal elements_changed

var active := false
var display := Fit.DISPLAY.duplicate(true)
# As ScreenFit.layout.
var shown := {}
# In the editor, the area whose shape the Blocks show, or nothing.
var preview := Vector2.ZERO
# The scale of the elements of the running Book, or 0.
var elements := 0.0
var _window: Window
var _busy := false
var _bars := []
var _bars_image: Texture2D

static func shared() -> RefCounted:
	# Kept by the running game, as the settings of the player are.
	var game := Engine.get_main_loop()
	if not game.has_meta(HOLDER): game.set_meta(HOLDER, new())
	return game.get_meta(HOLDER)

# A Book which is started without a game around it, as for a test in the editor.
func start_alone(book: Node) -> void:
	var scene := book.get_tree().current_scene
	if active or scene == null or not (scene == book or scene.is_ancestor_of(book)): return
	var parent := book.get_parent()
	while parent != null:
		if parent.has_method("open_screen"): return
		parent = parent.get_parent()
	start(book.get_tree().root, standard_display())

# What Screens.json says, also where no game has read it.
static func standard_display() -> Dictionary:
	var data := UiScreens.new().read(FileAccess.get_file_as_string(STANDARD)) if FileAccess.file_exists(STANDARD) else {}
	return data.get("display", Fit.DISPLAY)

func start(window: Window, settings: Dictionary) -> void:
	if Engine.is_editor_hint(): return
	display = settings.duplicate(true)
	_bars_image = null
	if not display.bars_image.is_empty(): _bars_image = load(GodotAssets.runtime_path(display.bars_image)) as Texture2D
	active = true
	if _window != window:
		_window = window
		window.size_changed.connect(_update)
		window.tree_exiting.connect(_clear_bars)
		Settings.shared().ui_scale_changed.connect(func(_percent): _update())
	window.min_size = Vector2i(int(display.min_window[0]), int(display.min_window[1]))
	_update()

# How much larger the texts and the buttons over the story are.
func ui_scale() -> float:
	if preview != Vector2.ZERO: return display.ui_scale / 100.0
	if not active: return 1.0
	return display.ui_scale / 100.0 * Settings.shared().ui_scale / 100.0

# The same as far as the elements of the running Book leave room for it.
func story_scale() -> float: return elements if elements > 0.0 and active else ui_scale()

func _update() -> void:
	if _busy or not is_instance_valid(_window): return
	_busy = true
	shown = Fit.layout([_window.size.x, _window.size.y], display)
	var area := Vector2i(int(shown.area[0]), int(shown.area[1]))
	var whole: bool = shown.rect[2] == _window.size.x and shown.rect[3] == _window.size.y
	_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	# Without bars both are the same but for a fraction of a pixel.
	_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE if whole else Window.CONTENT_SCALE_ASPECT_KEEP
	_window.content_scale_size = area
	# Letters of larger texts are drawn at their full size, not enlarged.
	var larger := ui_scale()
	_window.oversampling_override = maxf(shown.scale[0], shown.scale[1]) * larger if larger > 1.0 else 0.0
	_draw_bars()
	_busy = false
	changed.emit()

# --- The bars, which lie outside of everything the game itself can draw on

func _clear_bars() -> void:
	for item in _bars: RenderingServer.free_rid(item)
	_bars.clear()

func _draw_bars() -> void:
	_clear_bars()
	var color := Color.html(display.bars)
	if DisplayServer.get_name() == "headless" or color == Color.BLACK and _bars_image == null: return
	var all := Vector2(_window.size)
	var game := Rect2(shown.rect[0], shown.rect[1], shown.rect[2], shown.rect[3])
	for bar in [Rect2(0, 0, all.x, game.position.y), Rect2(0, game.end.y, all.x, all.y - game.end.y), Rect2(0, 0, game.position.x, all.y), Rect2(game.end.x, 0, all.x - game.end.x, all.y)]:
		if bar.size.x < 1.0 or bar.size.y < 1.0: continue
		var view := RenderingServer.viewport_create()
		var canvas := RenderingServer.canvas_create()
		var item := RenderingServer.canvas_item_create()
		RenderingServer.viewport_set_size(view, int(bar.size.x), int(bar.size.y))
		RenderingServer.viewport_set_disable_3d(view, true)
		RenderingServer.viewport_attach_canvas(view, canvas)
		RenderingServer.canvas_item_set_parent(item, canvas)
		RenderingServer.canvas_item_add_rect(item, Rect2(Vector2.ZERO, bar.size), color)
		if _bars_image != null:
			# One picture behind the whole window, of which the bars show their part.
			var size := _bars_image.get_size()
			size *= maxf(all.x / size.x, all.y / size.y)
			RenderingServer.canvas_item_add_texture_rect(item, Rect2((all - size) * 0.5 - bar.position, size), _bars_image.get_rid())
		RenderingServer.viewport_set_update_mode(view, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
		RenderingServer.viewport_set_active(view, true)
		RenderingServer.viewport_attach_to_screen(view, bar, _window.get_window_id())
		_bars.append_array([item, canvas, view])

# --- Places in the area

static func _pair(value: Vector2) -> Array: return [value.x, value.y]
static func _vector(value: Array) -> Vector2: return Vector2(value[0], value[1])

# Puts what a Block shows into its frame. size: that of the Block.
func place_pictures(node: Control, size: Vector2) -> void:
	var outer := _outer(size)
	var frame := {"size": _pair(size), "scale": 1.0, "position": [0.0, 0.0]}
	if _follows(): frame = Fit.pictures(_pair(outer.area), display.fit)
	_place(node, _vector(frame.size), frame.scale * outer.scale, outer.position + _vector(frame.position) * outer.scale)

# The same for a text window with this place in the base.
func place_text(node: Control, size: Vector2, window: Rect2) -> void:
	var outer := _outer(size)
	var frame := Fit.texts(_pair(outer.area), story_scale(), _pair(window.size) if _follows() else [0.0, 0.0])
	_place(node, _vector(frame.size), frame.scale * outer.scale, outer.position)

# The place of a text window in the frame of place_text.
func text_window(window: Rect2, frame: Vector2, reference: String) -> Rect2:
	if not _follows(): return window
	var rect := Fit.moved([window.position.x, window.position.y, window.size.x, window.size.y], _pair(frame), reference)
	return Rect2(rect[0], rect[1], rect[2], rect[3])

# The same in the units of the area, for what lies beside it.
func text_window_in(area: Vector2, window: Rect2, reference: String) -> Rect2:
	if not _follows(): return window
	var frame := Fit.texts(_pair(area), story_scale(), _pair(window.size))
	var rect := text_window(window, _vector(frame.size), reference)
	return Rect2(rect.position * frame.scale, rect.size * frame.scale)

# Pixels of the window for one unit of a control which place_text has placed.
func sharpness(node: Control) -> float:
	if not active or not node.is_inside_tree() or node.get_viewport() != _window or shown.is_empty(): return 1.0
	return clampf(maxf(shown.scale[0], shown.scale[1]) * node.scale.x, 0.25, 4.0)

func _follows() -> bool: return active or preview != Vector2.ZERO

# The previewed area as large as possible in the middle of the Block.
func _outer(size: Vector2) -> Dictionary:
	if preview == Vector2.ZERO or size.x <= 0.0 or size.y <= 0.0: return {"area": size, "scale": 1.0, "position": Vector2.ZERO}
	var scale := minf(size.x / preview.x, size.y / preview.y)
	return {"area": preview, "scale": scale, "position": (size - preview * scale) * 0.5}

func preview_rect(size: Vector2) -> Rect2:
	var outer := _outer(size)
	return Rect2(outer.position, outer.area * outer.scale)

func show_preview(area: Vector2, settings := {}) -> void:
	if not Engine.is_editor_hint(): return
	preview = area
	display = Fit.DISPLAY.merged(settings, true)
	changed.emit()

static func _place(node: Control, size: Vector2, scale: float, position: Vector2) -> void:
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.scale = Vector2(scale, scale)
	node.position = position
	node.size = size

# --- Texts and buttons over the story

# Enlarges everything in the layer. frame holds it and has the size of the screen.
# scale_of: Callable() -> how much, by default as much as the elements of the Book.
func hold(layer: CanvasLayer, frame: Control, scale_of := Callable()) -> void:
	var update := func():
		if not is_instance_valid(layer) or not is_instance_valid(frame) or not frame.is_inside_tree(): return
		var scale: float = scale_of.call() if scale_of.is_valid() else story_scale()
		layer.transform = Transform2D(0.0, Vector2(scale, scale), 0.0, Vector2.ZERO)
		if scale == 1.0: frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		else:
			frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
			frame.position = Vector2.ZERO
			frame.size = frame.get_viewport_rect().size / scale
	var updates := [changed] if scale_of.is_valid() else [changed, elements_changed]
	for item in updates: item.connect(update)
	frame.tree_exiting.connect(func():
		for item in updates:
			if item.is_connected(update): item.disconnect(update), CONNECT_ONE_SHOT)
	update.call()

# The scale at which the bound elements have room beside each other. The text
# window and the buttons of the game over the story take the same.
func scale_for(bound: Array, area: Vector2) -> float:
	set_elements(Fit.roomy(bound.map(func(item): return item.rect), bound.map(func(item): return item.share), _pair(area), ui_scale()))
	return elements

# 0 when there is no Book.
func set_elements(scale: float) -> void:
	if scale == elements: return
	elements = scale
	elements_changed.emit()

# The size of the screen in the units of a control, which its layer may enlarge.
static func room(control: Control) -> Vector2:
	return control.get_viewport_rect().size / control.get_canvas_transform().get_scale()

# Measures the places of the elements from the edge which their design names, or
# from the nearest one. An element with Anchors of its own keeps them.
#   reference_of: Callable(control) -> one of ScreenFit.REFERENCES or AUTO.
# Returns [{"rect", "share"}] for scale_for.
static func bind(parent: Control, reference_of: Callable, window := [], base := Vector2(Fit.BASE[0], Fit.BASE[1])) -> Array:
	var result := []
	if parent is Container: return result
	var nodes := parent.get_children().filter(func(child): return child is Control and not child.top_level and range(4).all(func(side): return child.get_anchor(side) == 0.0))
	# As if the parent were the base, which it is on the whole screen.
	var ratio := Vector2(Fit.BASE[0], Fit.BASE[1]) / base
	var rects := nodes.map(func(child):
		var rect: Rect2 = child.get_rect()
		# A group without a size of its own is as large as what it holds.
		if rect.size == Vector2.ZERO:
			for nested in child.get_children():
				if nested is Control: rect = Rect2(child.position + nested.position, nested.size) if rect.size == Vector2.ZERO else rect.merge(Rect2(child.position + nested.position, nested.size))
		return [rect.position.x * ratio.x, rect.position.y * ratio.y, rect.size.x * ratio.x, rect.size.y * ratio.y])
	var shares := Fit.anchors(rects, nodes.map(reference_of), window)
	for i in nodes.size():
		var child: Control = nodes[i]
		var whole := Fit.spans(rects[i])
		if whole == [true, true] and child.get_class() == "Control" and (child.get_script() == null or child.has_method("is_group")): result.append_array(bind(child, reference_of, window, child.size))
		elif base == Vector2(Fit.BASE[0], Fit.BASE[1]): result.append({"rect": rects[i], "share": shares[i]})
		# Right and bottom first, which no anchor may lie beyond.
		for side in [SIDE_RIGHT, SIDE_BOTTOM, SIDE_LEFT, SIDE_TOP]:
			var axis: int = side % 2
			var to: float = (0.0 if side < 2 else 1.0) if whole[axis] else shares[i][axis]
			var offset: float = child.get_offset(side) - to * base[axis]
			child.set_anchor(side, to, true, false)
			child.set_offset(side, offset)
	return result
