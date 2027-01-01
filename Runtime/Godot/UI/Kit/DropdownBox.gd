@tool
extends Button
# A button which offers a list and keeps what has been chosen. Drawn by one of
# the designs Dropdown1 to 4. The list lies over everything else of its layer.
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const FingerScroll = preload("res://Runtime/Godot/UI/Kit/FingerScroll.gd")
const PartBox = preload("res://Runtime/Godot/UI/Kit/PartBox.gd")
const ArrowMark = preload("res://Runtime/Godot/UI/Kit/ArrowMark.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const UiSound = preload("res://Runtime/Godot/Audio/UiSound.gd")
# The list takes at most this share of the screen before it scrolls.
const SHARE := 0.6

signal chosen(index: int)

var texts := []:
	set(value):
		texts = value
		_write()
var selected := -1:
	set(value):
		selected = value
		_write()
var placeholder := "":
	set(value):
		placeholder = value
		_write()
# What draws it: UiStyles, the name of the design, and whose Themes count.
var styles: RefCounted
var design_of := "Dropdown1"
var around: Control

# Between the text and the arrow.
const ARROW_GAP := 12
var _arrow: ArrowMark
var _shade: Control
# A form around it must not scroll to the entries of the list.
var _held: ScrollContainer

func _init() -> void:
	clip_text = true
	icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pressed.connect(open)
	FingerScroll.hand_on(self)

func _ready() -> void:
	_arrow = ArrowMark.new()
	var rules: Dictionary = styles.design(design_of).button
	_arrow.picture = Styles.asset(rules.get("arrow", "")) as Texture2D
	_arrow.height = rules.get("arrow_size", 0.0)
	add_child(_arrow, false, INTERNAL_MODE_BACK)
	_keep_room()

# An empty icon keeps the text away from the arrow.
func _keep_room() -> void:
	var wide := maxi(1, ceili(_arrow.measure().x) + ARROW_GAP)
	if icon != null and icon.get_width() == wide: return
	var empty := GradientTexture2D.new()
	empty.width = wide
	empty.height = 1
	empty.gradient = Gradient.new()
	empty.gradient.colors = PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT])
	icon = empty

func _write() -> void:
	text = str(texts[selected]) if selected >= 0 and selected < texts.size() else placeholder

func is_open() -> bool: return _shade != null

func open() -> void:
	if Engine.is_editor_hint() or _shade != null or texts.is_empty(): return
	var frame: Dictionary = styles.design(design_of)
	_shade = Control.new()
	_shade.top_level = true
	_shade.z_index = 100
	_shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			accept_event()
			close())
	add_child(_shade, false, INTERNAL_MODE_BACK)
	var parent := get_parent()
	while parent != null and not parent is ScrollContainer: parent = parent.get_parent()
	if parent != null and parent.follow_focus:
		_held = parent
		_held.follow_focus = false
	var room := ScreenView.room(self)
	_shade.global_position = Vector2.ZERO
	_shade.size = room
	var panel := PanelContainer.new()
	styles.dress(panel, frame.list.drawn, around)
	_shade.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var box := PartBox.new()
	box.rules = frame.list
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(box)
	var now: Button
	for i in texts.size():
		var item := Button.new()
		FingerScroll.hand_on(item)
		item.toggle_mode = true
		item.set_pressed_no_signal(i == selected)
		item.text = frame.item.marks[1 if i == selected else 0] + str(texts[i])
		item.clip_text = true
		styles.dress(item, frame.item.drawn, around)
		item.custom_minimum_size = Vector2(0, frame.item.size[1])
		item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		item.pressed.connect(func(): UiSound.play(UiSound.from(frame.item.get("sound", "")), get_tree()))
		item.pressed.connect(_choose.bind(i))
		box.add_child(item)
		if i == maxi(0, selected): now = item
	var place := get_global_rect()
	var edge: Vector2 = panel.get_theme_stylebox("panel").get_minimum_size()
	var wanted := minf(box.get_combined_minimum_size().y + edge.y, room.y * SHARE)
	var below := room.y - place.end.y - 8.0
	panel.size = Vector2(place.size.x, wanted)
	# Above the button where there is no room below it.
	panel.position = Vector2(place.position.x, place.end.y + 4.0 if below >= wanted or below >= place.position.y else maxf(8.0, place.position.y - wanted - 4.0))
	panel.size.y = minf(wanted, room.y - panel.position.y - 8.0)
	await get_tree().process_frame
	if is_instance_valid(now) and now.is_inside_tree(): now.grab_focus()

func _choose(index: int) -> void:
	selected = index
	close()
	chosen.emit(index)

func close() -> void:
	if _shade == null: return
	_shade.queue_free()
	_shade = null
	if is_instance_valid(_held): _held.follow_focus = true
	_held = null
	if focus_mode == FOCUS_ALL and is_visible_in_tree(): grab_focus()

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _arrow != null: _keep_room()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree(): close()

func _input(event: InputEvent) -> void:
	if _shade == null or not (event.is_action_pressed("ui_cancel") or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed): return
	close()
	get_viewport().set_input_as_handled()
