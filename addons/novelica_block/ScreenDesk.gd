@tool
extends Node
# Shows the selected screen of a NovelicaPlayer in the 2D view, and hides the
# others while editing. A picture can show it in another language or in a window
# of another shape. None of this is saved.
const Player = preload("res://Runtime/Godot/Game/Player.gd")
const Screen = preload("res://Runtime/Godot/Game/Screen.gd")
const ScreenFile = preload("res://Runtime/Godot/Game/ScreenFile.gd")
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const ScreenFit = preload("res://Core/Layout/ScreenFit.gd")
const Translations = preload("res://Runtime/Godot/Text/ScreenTranslations.gd")
const ShownAlone = preload("res://Runtime/Godot/UI/ShownAlone.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
# Shapes of a window, longer side first.
const SHAPES := {"16:9": [16, 9], "16:10": [16, 10], "4:3": [4, 3], "21:9": [64, 27]}
const PAUSE := 0.25

signal changed

var player: Player
var screen: Screen
var language := "":
	set(value):
		language = value
		refresh()
# One of SHAPES, or empty for that of the game.
var shape := "":
	set(value):
		shape = value
		refresh()
var _picture: Control
var _seen := ""
var _wait := 0.0

# For the translation tools.
var file: String:
	get: return player._path() if is_instance_valid(player) else ""

func _ready() -> void:
	EditorInterface.get_selection().selection_changed.connect(look)
	Styles.store().changed.connect(refresh)

func refresh() -> void: _seen = ""

# The size of a window of this shape, for a game of this size.
static func window_of(name_of: String, size: Vector2) -> Array:
	var ratio: float = SHAPES[name_of][0] / float(SHAPES[name_of][1])
	if size.x < size.y: ratio = 1.0 / ratio
	return [roundf(size.y * ratio), size.y] if size.x >= size.y else [size.x, roundf(size.x / ratio)]

func look() -> void:
	var root := EditorInterface.get_edited_scene_root()
	var next: Player = root as Player
	if next != player:
		_close()
		player = next
		screen = null
		language = ""
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	if player == null:
		_look_at_book(nodes)
		return
	var found: Node = null
	for node in nodes:
		while node != null and node != player and not node is Screen: node = node.get_parent()
		if node is Screen and node.get_parent() == player: found = node
	if found == null and (not is_instance_valid(screen) or screen.get_parent() != player):
		found = player.get_node_or_null("Title")
		if found == null and not player._screens().is_empty(): found = player._screens()[0]
	if found != null: screen = found
	changed.emit()

func _look_at_book(nodes: Array) -> void:
	if nodes.size() != 1: return
	var node: Node = nodes[0]
	var above: Node = null
	while node != null and not node is NovelicaUILayer:
		if node.get_parent() != null and node.get_parent().name == "Root" and node.get_parent().get_parent() is NovelicaUILayer: above = node
		node = node.get_parent()
	var root := EditorInterface.get_edited_scene_root()
	if node == null:
		if root != null and root.has_method("get_ui_layer") and root.get_ui_layer() != null: ShownAlone.restore(root.get_ui_layer().get_node_or_null("Root"))
		return
	var parent: Node = node.get_node_or_null("Root")
	if parent == null: return
	var screens := ShownAlone.screens_of(parent)
	if above in screens: ShownAlone.only(parent, above, screens)
	else: ShownAlone.restore(parent)

func _process(delta: float) -> void:
	if not is_instance_valid(player) or EditorInterface.get_edited_scene_root() != player:
		if player != null or EditorInterface.get_edited_scene_root() is Player: look()
		if not is_instance_valid(player): return
	if not is_instance_valid(screen) or screen.get_parent() != player:
		screen = null
		look()
		if screen == null: return
	ShownAlone.only(player, screen, player._screens())
	_wait -= delta
	if _wait > 0.0 and not _seen.is_empty(): return
	_wait = PAUSE
	_show()

# The game as its nodes say now, or an empty dictionary.
func _plan() -> Dictionary:
	if not is_instance_valid(player): return {}
	var reader := UiScreens.new()
	return reader.resolve(ScreenFile.new().export(player))

func _show() -> void:
	# A conflict is about what the scene says, so look at that.
	var now := ScreenFile.new().export(player)
	var seen := JSON.stringify([now, str(screen.name), language, shape])
	if seen == _seen: return
	_close()
	_seen = seen
	if screen.role == "Screen": screen.show_background()
	var builder := Builder.new()
	builder.use(UiScreens.write(now), player._path())
	player.problem = builder.error
	player.warnings = builder.warnings
	# A button leads somewhere as soon as its screen is there, and the other way round.
	for item in player._screens():
		for node in item.find_children("*", "Control", true, false):
			if node.owner != null and "needs_bookmark" in node: node.update_configuration_warnings()
	if not builder.error.is_empty() or language.is_empty() and shape.is_empty(): return
	if not language.is_empty(): builder.data = Translations.ScreenTexts.replaced(builder.data, Translations.new().entries(file, language))
	var contents := builder.make(str(screen.name))
	var story: bool = screen.role == "Story"
	var display: Dictionary = builder.data.display
	var size := Vector2(player.screen_size)
	var window: Array = window_of(shape, size) if not shape.is_empty() else [size.x, size.y]
	var layout := ScreenFit.layout(window, display)
	var zoom := minf(size.x / window[0], size.y / window[1])
	var whole := Rect2((size - Vector2(window[0], window[1]) * zoom) * 0.5, Vector2(window[0], window[1]) * zoom)
	var game := Rect2(whole.position + Vector2(layout.rect[0], layout.rect[1]) * zoom, Vector2(layout.rect[2], layout.rect[3]) * zoom)
	_picture = Control.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item in [[Rect2(Vector2.ZERO, size), Color("#202428")], [whole, Color.html(display.bars)], [game, Color("#4a6076") if story or screen.over else Color.BLACK]]:
		var back := ColorRect.new()
		back.color = item[1]
		back.position = item[0].position
		back.size = item[0].size
		_picture.add_child(back)
	var frame := Control.new()
	frame.clip_contents = true
	frame.scale = Vector2(layout.scale[0], layout.scale[1]) * zoom * (display.ui_scale / 100.0 if story else 1.0)
	frame.position = game.position
	frame.size = game.size / frame.scale
	frame.add_child(contents)
	_picture.add_child(frame)
	_picture.size = size
	# This picture takes the place of the elements.
	screen.add_child(_picture, false, Node.INTERNAL_MODE_BACK)
	contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_elements(false)

func _draw_elements(value: bool) -> void:
	if not is_instance_valid(screen): return
	for node in screen.elements(): RenderingServer.canvas_item_set_visible(node.get_canvas_item(), value and node.visible)

func _close() -> void:
	_seen = ""
	if not is_instance_valid(_picture): return
	var parent := _picture.get_parent()
	if parent != null: parent.remove_child(_picture)
	_picture.queue_free()
	_picture = null
	if is_instance_valid(parent):
		for node in parent.elements(): RenderingServer.canvas_item_set_visible(node.get_canvas_item(), node.visible)

func _exit_tree() -> void:
	_close()
	if is_instance_valid(player): ShownAlone.restore(player)
