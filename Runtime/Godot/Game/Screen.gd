@tool
class_name NovelicaScreen
extends CanvasLayer
## One screen of a NovelicaPlayer, such as the title or the settings. It stands
## directly below the player, and its node name is the name which buttons open.
## What lies below this node is what the screen shows.

const UiScreens = preload("res://Core/UI/UiScreens.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Legacy = preload("res://Runtime/Godot/UI/Legacy.gd")
const UiText = preload("res://Runtime/Godot/UI/UiText.gd")
const ICON_GAP := 16.0

## Screen is opened by a button. Story lies over the running story while no
## screen is open, for example with a menu button.
@export_enum("Screen", "Story") var role := "Screen":
	set(value):
		role = value
		notify_property_list_changed()
## Shows the screen or the story below it, for example behind a half transparent color.
@export var over := false
@export var background: Texture2D:
	set(value):
		background = value
		if is_instance_valid(_picture): _picture.texture = value
## Played while this screen is open, also under screens opened from it.
@export var music: AudioStream
@export_range(0.0, 100.0, 1.0, "suffix:%") var music_volume := 100.0
## The first press only selects a button, the second one does what it says.
@export var press_twice := false:
	set(value):
		press_twice = value
		notify_property_list_changed()
## One of them appears beside the selected button.
@export var icons: Array[Texture2D] = []
@export var icon_size := Vector2(96, 96)
## Heard at the first press, instead of the sound of the button.
@export var select_sound: AudioStream

## Whether this screen is open. A script opens and closes it with this.
var is_shown: bool:
	get: return visible
	set(value):
		var player := get_parent()
		if value == visible or Engine.is_editor_hint(): return
		if role == "Story" or player == null or not player.has_method("open_screen"): push_warning("%s is shown together with the story." % name)
		elif value: player.open_screen(str(name))
		elif player.current_screen() == str(name): player.back()

signal opened
signal closed
## Any variable which all Books share has another value now.
signal variables_changed

# What happens when this screen tells something, as Links.gd describes.
@export_storage var events := {}
# {element: {property: value}} before links have changed it, until it closes.
var firsts := {}
var variable_link := Links.Pending.new()
var _variables: Variant
# The texts with {variables}, once the screen has been opened.
var _texts: UiText

# What Screens.json has no word for, after the last save.
var only_godot := PackedStringArray():
	set(value):
		only_godot = value
		update_configuration_warnings()
var selected: Control
var _icon: TextureRect
# The press_sound which every button has of its own.
var _sounds := {}
var _picture: TextureRect

func is_screen() -> bool: return true
# Panels and other elements are looked up from here.
func is_element_root() -> bool: return true

func elements() -> Array: return get_children().filter(func(child): return child is Control)

func _validate_property(property: Dictionary) -> void:
	if property.name in ["icons", "icon_size", "select_sound"] and not press_twice or property.name != "role" and role == "Story" and property.name in ["over", "background", "music", "music_volume", "press_twice"]: property.usage &= ~PROPERTY_USAGE_EDITOR

func _get_configuration_warnings() -> PackedStringArray:
	var result := PackedStringArray()
	if not only_godot.is_empty(): result.append("Only in Godot. Another runtime does not show: " + ", ".join(only_godot))
	if get_parent() != null and not get_parent().has_method("open_screen"): result.append("A screen belongs directly below a NovelicaPlayer.")
	return result

func _enter_tree() -> void: Legacy.upgrade(self, self, true)

func _ready() -> void:
	if not Engine.is_editor_hint(): visibility_changed.connect(_hidden)

# Behind the elements: the picture, and what takes the clicks, so that none
# reaches what lies below the screen.
func begin() -> void:
	show_background()
	var catcher := Control.new()
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_put_behind(catcher)
	if press_twice: _guard(self)

func show_background() -> void:
	if is_instance_valid(_picture): return
	_picture = TextureRect.new()
	_picture.texture = background
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Below a CanvasLayer the order of the nodes is not enough while editing: what
	# comes later into the scene is drawn above the others.
	_picture.z_index = -1
	_put_behind(_picture)

func _put_behind(control: Control) -> void:
	add_child(control, false, INTERNAL_MODE_FRONT)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# beneath: seen behind another screen, without taking any input.
func set_open(value: bool, beneath := false) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if value and not beneath else Node.PROCESS_MODE_DISABLED
	for child in get_children(true):
		if not child is Control: continue
		child.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if beneath else Control.FOCUS_BEHAVIOR_INHERITED
		child.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if beneath else Control.MOUSE_BEHAVIOR_INHERITED
	if visible == value: return
	visible = value
	if value:
		if _texts == null:
			_texts = UiText.new()
			_texts._find_filled(self)
		_variables = null
		variable_link = Links.Pending.new()
		Links.tell(self, "opened", null, true)
		_tell_variables()
		Links.settle(self)
		_fill_texts()
	else:
		Links.tell(self, "closed", null, true)
		Links.restore(self)

func _tell_variables() -> void:
	var now := Actions.values(self)
	if _variables == now: return
	var first := _variables == null
	_variables = now.duplicate(true)
	Links.report(variable_link, now, Links.tell.bind(self, "variables_changed", null, first))

func _process(_delta: float) -> void:
	if not visible or Engine.is_editor_hint(): return
	_tell_variables()
	_fill_texts()

func _fill_texts() -> void:
	if _texts != null: _texts.fill(Actions.values(self), func(text): return TranslationServer.translate(text))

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
	var known := icons.filter(func(item): return item != null)
	if known.is_empty(): return
	_icon = TextureRect.new()
	_icon.texture = known.pick_random()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(_icon, false, INTERNAL_MODE_BACK)
	_icon.size = icon_size
	_icon.position = Vector2(-icon_size.x - ICON_GAP, (button.size.y - icon_size.y) * 0.5)

# Everything is as at first when the screen opens again.
func _hidden() -> void:
	if visible: return
	if selected != null: select(null)
	for node in find_children("*", "Control", true, false):
		if node.has_method("begin_again"): node.begin_again()
