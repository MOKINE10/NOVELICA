@tool
extends RefCounted
# Shows the game in its window as Core/Layout/ScreenFit.gd says. There is one
# for the whole game. Until something has started it, a Book simply fills the
# node around it, as in the editor and inside another project.
const Fit = preload("res://Core/Layout/ScreenFit.gd")
const Place = preload("res://Core/Layout/ScreenPlace.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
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
var preview_name := ""
# The scale of the elements of the running Book, or 0.
var elements := 0.0
# The size for which the running Book is drawn, or ZERO for that of the game.
var story_size := Vector2.ZERO
# Where the Book lies in the area: its own area, and the units of the game for
# one of its own.
var story := {"area": Vector2.ZERO, "scale": 1.0, "position": Vector2.ZERO}
var _window: Window
var _busy := false
var _bars := []
var _bars_image: Texture2D
# The viewport of the bars holds the game as well.
var _around := false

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
	var settings := standard_display()
	# It has nothing around it which could have another size.
	if [book.screen_size.x, book.screen_size.y] != [int(settings.size[0]), int(settings.size[1])]:
		settings = Fit.usual([book.screen_size.x, book.screen_size.y]).merged({"fit": settings.fit, "pictures": settings.pictures, "ui_scale": settings.ui_scale, "bars": settings.bars, "bars_image": settings.bars_image, "bars_image_mode": settings.bars_image_mode, "bars_image_tint": settings.bars_image_tint}, true)
	start(book.get_tree().root, settings)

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
func story_scale() -> float: return elements if elements > 0.0 and _follows() else ui_scale()

var _resume_pending := false
var _resume_until := 0
var _layout_size := Vector2i.ZERO
var _layout_area := Vector2i.ZERO
var _layout_aspect := Window.CONTENT_SCALE_ASPECT_IGNORE

# UIKit can finish restoring the view after focus and resume notifications.
# Check only during restoration, and avoid rebuilding unchanged layouts.
func refresh_after_resume() -> void:
	if not active or not is_instance_valid(_window) or not _window.is_inside_tree(): return
	_resume_until = Time.get_ticks_msec() + 2000
	if _resume_pending: return
	_resume_pending = true
	var tree := _window.get_tree()
	var first := true
	var previous := Vector2i.ZERO
	await tree.process_frame
	while true:
		await tree.process_frame
		if not active or not is_instance_valid(_window) or not _window.is_inside_tree(): break
		if OS.get_name() == "iOS":
			var native := DisplayServer.window_get_size(_window.get_window_id())
			if native == previous and native.x > 0 and native.y > 0 and native != _window.size:
				_window.size = native
			previous = native
		if (first or _layout_size != _window.size
				or _window.content_scale_aspect != _layout_aspect
				or _window.content_scale_size != _layout_area):
			_update()
		first = false
		if Time.get_ticks_msec() >= _resume_until: break
	_resume_pending = false

func _update() -> void:
	if _busy or not is_instance_valid(_window) or _window.size.x <= 0 or _window.size.y <= 0: return
	_busy = true
	_layout_size = _window.size
	shown = Fit.layout([_layout_size.x, _layout_size.y], display)
	_layout_area = Vector2i(int(shown.area[0]), int(shown.area[1]))
	var whole: bool = shown.rect[2] == _window.size.x and shown.rect[3] == _window.size.y
	_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	# Without bars both are the same but for a fraction of a pixel.
	_layout_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE if whole else Window.CONTENT_SCALE_ASPECT_KEEP
	_window.content_scale_aspect = _layout_aspect
	_window.content_scale_size = _layout_area
	# Letters of larger texts are drawn at their full size, not enlarged.
	var larger := ui_scale()
	_window.oversampling_override = maxf(shown.scale[0], shown.scale[1]) * larger if larger > 1.0 else 0.0
	_draw_bars()
	_place_story()
	_busy = false
	changed.emit()

# The size for which the author draws the game.
func base() -> Vector2: return Vector2(display.size[0], display.size[1])
func story_base() -> Vector2: return story_size if story_size != Vector2.ZERO else base()

# A Book which is drawn for another size than the game is shown as in a window
# of the size of the game. ZERO: there is none, or it has the same size.
func fit_story(size: Vector2) -> void:
	size = Vector2.ZERO if size == base() else size
	if size == story_size: return
	story_size = size
	_place_story()
	changed.emit()

func _place_story() -> void:
	if shown.is_empty(): return
	story = {"area": _vector(shown.area), "scale": 1.0, "position": Vector2.ZERO}
	if story_size == Vector2.ZERO: return
	# Only a shape of its own can leave bars, so Responsive has no limits here.
	var place := Fit.layout(shown.area, display.merged({"size": _pair(story_size), "narrowest": [1, 100], "widest": [100, 1]}, true))
	story = {"area": _vector(place.area), "scale": minf(place.scale[0], place.scale[1]), "position": Vector2(place.rect[0], place.rect[1])}

# --- The bars, which lie outside of everything the game itself can draw on

func _clear_bars() -> void:
	if _around:
		_around = false
		if is_instance_valid(_window): RenderingServer.viewport_set_parent_viewport(_window.get_viewport_rid(), RID())
	for item in _bars: RenderingServer.free_rid(item)
	_bars.clear()

func _draw_bars() -> void:
	_clear_bars()
	var color := Color.html(display.bars)
	if DisplayServer.get_name() == "headless" or color == Color.BLACK and _bars_image == null: return
	var tint := Color.html(display.bars_image_tint)
	var all := Vector2(_window.size)
	var game := Rect2(shown.rect[0], shown.rect[1], shown.rect[2], shown.rect[3])
	var places := [Rect2(0, 0, all.x, game.position.y), Rect2(0, game.end.y, all.x, all.y - game.end.y), Rect2(0, 0, game.position.x, all.y), Rect2(game.end.x, 0, all.x - game.end.x, all.y)]
	places = places.filter(func(bar): return bar.size.x >= 1.0 and bar.size.y >= 1.0)
	# Compatibility (Android and browsers) clears the whole window for each viewport
	# which does not fill it. There one viewport shows the bars and the game on them.
	var together := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if together and not places.is_empty(): places = [Rect2(Vector2.ZERO, all)]
	for bar in places:
		var view := RenderingServer.viewport_create()
		var canvas := RenderingServer.canvas_create()
		var item := RenderingServer.canvas_item_create()
		RenderingServer.viewport_set_size(view, int(bar.size.x), int(bar.size.y))
		RenderingServer.viewport_set_disable_3d(view, true)
		RenderingServer.viewport_attach_canvas(view, canvas)
		RenderingServer.canvas_item_set_parent(item, canvas)
		RenderingServer.canvas_item_add_rect(item, Rect2(Vector2.ZERO, bar.size), color)
		if _bars_image != null and display.bars_image_mode == "Tile":
			# Each viewport clips the same window-sized pattern to its own bar.
			RenderingServer.canvas_item_set_default_texture_repeat(item, RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_ENABLED)
			RenderingServer.canvas_item_add_texture_rect(item, Rect2(-bar.position, all), _bars_image.get_rid(), true, tint)
		elif _bars_image != null:
			# One picture behind the whole window, of which the bars show their part.
			var size := _bars_image.get_size()
			size *= maxf(all.x / size.x, all.y / size.y)
			RenderingServer.canvas_item_add_texture_rect(item, Rect2((all - size) * 0.5 - bar.position, size), _bars_image.get_rid(), false, tint)
		if together:
			# Viewports are drawn before their parent, so the game comes first.
			var root := _window.get_viewport_rid()
			RenderingServer.viewport_set_parent_viewport(root, view)
			var picture := RenderingServer.canvas_item_create()
			RenderingServer.canvas_item_set_parent(picture, item)
			RenderingServer.canvas_item_set_default_texture_repeat(picture, RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_DISABLED)
			RenderingServer.canvas_item_add_texture_rect(picture, game, RenderingServer.viewport_get_texture(root))
			_bars.append(picture)
			_around = true
		RenderingServer.viewport_set_update_mode(view, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
		RenderingServer.viewport_set_active(view, true)
		RenderingServer.viewport_attach_to_screen(view, bar, _window.get_window_id())
		_bars.append_array([item, canvas, view])

# --- Places in the area

static func _pair(value: Vector2) -> Array: return [value.x, value.y]
static func _vector(value: Array) -> Vector2: return Vector2(value[0], value[1])

# Puts what a Block shows into its frame. size: that of the Block. whole: as for
# ScreenFit.pictures.
func place_pictures(node: Control, size: Vector2, whole := false) -> void:
	var outer := _outer(size)
	var frame := {"size": _pair(size), "scale": 1.0, "position": [0.0, 0.0]}
	if _follows(): frame = Fit.pictures(_pair(outer.area), display.fit, _pair(story_base()), display.pictures, whole)
	_place(node, _vector(frame.size), frame.scale * outer.scale, outer.position + _vector(frame.position) * outer.scale)

# The same for a text window with this place in the base.
func place_text(node: Control, size: Vector2, window: Rect2) -> void:
	var outer := _outer(size)
	var frame := Fit.texts(_pair(outer.area), story_scale(), _pair(window.size) if _follows() else [0.0, 0.0])
	_place(node, _vector(frame.size), frame.scale * outer.scale, outer.position)

# The place of a text window in the frame of place_text.
func text_window(window: Rect2, frame: Vector2, reference: String) -> Rect2:
	if not _follows(): return window
	var rect := Fit.moved([window.position.x, window.position.y, window.size.x, window.size.y], _pair(frame), reference, _pair(story_base()))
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
	return clampf(maxf(shown.scale[0], shown.scale[1]) * story.scale * node.scale.x, 0.25, 4.0)

func _follows() -> bool: return active or preview != Vector2.ZERO

# The previewed area as large as possible in the middle of the Block.
func _outer(size: Vector2) -> Dictionary:
	if preview == Vector2.ZERO or size.x <= 0.0 or size.y <= 0.0: return {"area": size, "scale": 1.0, "position": Vector2.ZERO}
	var scale := minf(size.x / preview.x, size.y / preview.y)
	return {"area": preview, "scale": scale, "position": (size - preview * scale) * 0.5}

func preview_rect(size: Vector2) -> Rect2:
	var outer := _outer(size)
	return Rect2(outer.position, outer.area * outer.scale)

func show_preview(area: Vector2, settings := {}, name_of := "") -> void:
	if not Engine.is_editor_hint(): return
	preview = area
	preview_name = name_of
	display = Fit.full(settings)
	changed.emit()

static func _place(node: Control, size: Vector2, scale: float, position: Vector2) -> void:
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.scale = Vector2(scale, scale)
	node.position = position
	node.size = size

# --- Texts and buttons over the story

# Enlarges everything in the layer. frame holds it and has the size of the screen.
# scale_of: Callable() -> how much, by default as much as the elements of the Book.
# in_story: whether it belongs to the Book, and not to the game around it.
func hold(layer: CanvasLayer, frame: Control, scale_of := Callable(), in_story := false) -> void:
	var update := func():
		if not is_instance_valid(layer) or not is_instance_valid(frame) or not frame.is_inside_tree(): return
		var scale: float = scale_of.call() if scale_of.is_valid() else story_scale()
		var fitted := in_story and story_size != Vector2.ZERO
		var whole: float = scale * story.scale if fitted else scale
		layer.transform = Transform2D(0.0, Vector2(whole, whole), 0.0, story.position if fitted else Vector2.ZERO)
		if scale == 1.0 and not fitted: frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		else:
			frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
			frame.position = Vector2.ZERO
			frame.size = (story.area if fitted else frame.get_viewport_rect().size) / scale
	var updates := [changed] if scale_of.is_valid() else [changed, elements_changed]
	for item in updates: item.connect(update)
	frame.tree_exiting.connect(func():
		for item in updates:
			if item.is_connected(update): item.disconnect(update), CONNECT_ONE_SHOT)
	update.call()

# The same for what lies directly on the layer. Its places are measured in a
# frame of the size of the screen, which is smaller by the scale.
func hold_elements(layer: CanvasLayer) -> void:
	var nodes := layer.get_children().filter(func(node): return node is Control)
	var usual := nodes.map(func(node): return [node.offset_left, node.offset_top, node.offset_right, node.offset_bottom])
	var update := func():
		if not is_instance_valid(layer) or not layer.is_inside_tree(): return
		var scale := story_scale()
		layer.transform = Transform2D(0.0, Vector2(scale, scale), 0.0, Vector2.ZERO)
		var less := layer.get_viewport().get_visible_rect().size * (1.0 / scale - 1.0)
		for i in nodes.size():
			var node: Variant = nodes[i]
			if not is_instance_valid(node): continue
			node.offset_left = usual[i][0] + less.x * node.anchor_left
			node.offset_top = usual[i][1] + less.y * node.anchor_top
			node.offset_right = usual[i][2] + less.x * node.anchor_right
			node.offset_bottom = usual[i][3] + less.y * node.anchor_bottom
	for item in [changed, elements_changed]:
		item.connect(update)
		layer.tree_exiting.connect(func(): if item.is_connected(update): item.disconnect(update), CONNECT_ONE_SHOT)
	update.call()

# The scale at which the bound elements have room beside each other. The text
# window and the buttons of the game over the story take the same.
func scale_for(bound: Array, area: Vector2) -> float:
	set_elements(Fit.roomy(bound.map(func(item): return item.rect), bound.map(func(item): return item.share), _pair(area), ui_scale(), _pair(story_base())))
	return elements

# 0 when there is no Book.
func set_elements(scale: float) -> void:
	if scale == elements: return
	elements = scale
	elements_changed.emit()

# The size of the screen in the units of a control, which its layer may enlarge.
static func room(control: Control) -> Vector2:
	return control.get_viewport_rect().size / control.get_canvas_transform().get_scale()

# The places of the elements in the base, for scale_for: [{"rect", "share"}]. What
# goes with the text window is from now on measured from the edge of the window.
#   window: as for ScreenFit.anchor. frame: the size of parent in the base.
static func bind(parent: Control, window := [], frame := Vector2(Fit.BASE[0], Fit.BASE[1])) -> Array:
	var result := []
	if parent is Container: return result
	for child in parent.get_children():
		if not child is Control or child.top_level: continue
		var rect := Places.rect_of(child, frame)
		if Places.from_of(child) == Fit.TEXT_WINDOW and not window.is_empty():
			var share := Fit.anchor(window[0], window[1], [], _pair(frame))
			Places.put(child, Place.anchor_of(Fit.REFERENCES.find_key(share)), rect, frame)
		var shares := Place.share(Places.anchor_of(child))
		if Places.lies_on_window(child): shares = Fit.anchor([rect.position.x, rect.position.y, rect.size.x, rect.size.y], Fit.TEXT_WINDOW if not window.is_empty() else Fit.AUTO, window, _pair(frame))
		if shares == [Place.STRETCH, Place.STRETCH] and Places.is_group(child):
			# Only what lies as if it were on the screen itself has room there.
			var nested := bind(child, window if rect == Rect2(Vector2.ZERO, frame) else [], rect.size)
			if rect == Rect2(Vector2.ZERO, frame): result.append_array(nested)
		else: result.append({"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y], "share": shares})
	return result
