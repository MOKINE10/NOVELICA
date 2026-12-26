@tool
extends Control
# The elements which an author has put on a screen of Screens.json, instead of
# the frame of that screen. They are built like those of UI.json.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const ICON_GAP := 16.0

var error := ""
# The first press only selects a button, the second one does what it says.
var press_twice := false
var icons := []
var icon_size := Vector2(96, 96)
var select_sound: AudioStream
var selected: Control
var _icon: TextureRect
# The press_sound which every button has of its own.
var _sounds := {}

# It takes every click, so that none reaches what lies below the screen.
func _init() -> void: mouse_filter = MOUSE_FILTER_STOP

# Panels and other elements are looked up from here.
func is_element_root() -> bool: return true

func build(list: Array) -> void:
	var elements := Elements.new()
	elements.build(self, list)
	error = elements.error

func _ready() -> void:
	Places.sort(self)
	if Engine.is_editor_hint() and get_tree().edited_scene_root == self: return
	if press_twice and not Engine.is_editor_hint(): _guard(self)
	# The sizes are known after the first layout.
	await get_tree().process_frame
	if is_inside_tree(): ScreenView.bind(self, Places.reference_of)

func _guard(parent: Node) -> void:
	for node in parent.get_children():
		if node.has_method("open_by_player"): continue
		if "allow" in node:
			_sounds[node] = node.press_sound
			node.press_sound = select_sound
			node.allow = _allow.bind(node)
		else: _guard(node)

func _allow(button: Control) -> bool:
	if button == selected: return true
	select(button)
	return false

func select(button: Control) -> void:
	if is_instance_valid(selected): selected.press_sound = select_sound
	if is_instance_valid(_icon): _icon.queue_free()
	_icon = null
	selected = button
	if button == null: return
	button.press_sound = _sounds.get(button)
	if icons.is_empty(): return
	_icon = TextureRect.new()
	_icon.texture = icons.pick_random()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(_icon, false, INTERNAL_MODE_BACK)
	_icon.size = icon_size
	_icon.position = Vector2(-icon_size.x - ICON_GAP, (button.size.y - icon_size.y) * 0.5)

# Everything is as at first when the screen opens again.
func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED or not is_node_ready() or Engine.is_editor_hint() or is_visible_in_tree(): return
	if selected != null: select(null)
	for node in find_children("*", "Control", true, false):
		if node.has_method("begin_again"): node.begin_again()
