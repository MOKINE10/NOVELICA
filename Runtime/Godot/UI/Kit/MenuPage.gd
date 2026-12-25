@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# A whole screen of Screens.json with a title and its buttons below each other.
const MenuButtonPart = preload("res://Runtime/Godot/UI/Kit/MenuButton.gd")

# [{"open", "text", "question"}] as in UiScreens.
var buttons := []
var title := ""
var choose_book := false
# The first press only selects a button, the second one does what it says.
var press_twice := false
# One of these pictures, by chance, stands beside the selected button.
var icons := []
# Heard at the first press, instead of the sound of the button.
var select_sound: AudioStream

var selected: Control
var _icon: TextureRect

func _init() -> void: sizing = DESIGN
func _element() -> String: return "Menu"
func _scrolls() -> bool: return true
func _body_part() -> String: return ""

# True when the button may do what it says.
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
	button.press_sound = null
	if icons.is_empty(): return
	_icon = _picture(icons.pick_random(), "icon")
	button.add_child(_icon)
	_icon.size = _icon.custom_minimum_size
	_icon.position = Vector2(-_icon.size.x - ICON_GAP, (button.size.y - _icon.size.y) * 0.5)

const ICON_GAP := 16.0

func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready() and not is_visible_in_tree(): select(null)

func _build() -> void:
	selected = null
	var page := _page()
	var label := _label(title, "title")
	_show_part(label, not title.is_empty())
	page.add_child(label)
	var list := _box("buttons")
	page.add_child(list)
	for item in buttons:
		var button := _insert(MenuButtonPart.new(), "button", "button")
		button.name = item.open
		button.text = item.text
		button.question = item.get("question", "")
		match item.open:
			"Start": button.action = "Open Screen" if choose_book else "New Game"
			"Back", "Title", "Quit": button.action = item.open
			_: button.action = "Open Screen"
		if button.action == "Open Screen": button.screen = "Books" if item.open == "Start" else item.open
		button.needs_bookmark = item.open == "Load"
		if press_twice:
			button.press_sound = select_sound
			button.allow = _allow.bind(button)
		list.add_child(button)
