@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# A whole screen of Screens.json with a title, a list and the buttons below it.
const MenuButtonPart = preload("res://Runtime/Godot/UI/Kit/MenuButton.gd")

var title := ""
# Makes the list. A page which builds itself again needs a new one.
var make_content: Callable
# {name: [text, action, question]}
var buttons := {}

var content: Control
var _delete: Control

func _init() -> void: sizing = DESIGN
func _element() -> String: return "Screen"
func _scrolls() -> bool: return true
func _body_part() -> String: return ""

func _build() -> void:
	var page := _page()
	var label := _label(title, "title")
	_show_part(label, not title.is_empty())
	page.add_child(label)
	var place := _box("content")
	page.add_child(place)
	if make_content.is_valid():
		content = make_content.call()
		content.name = "List"
		content.set_meta(PartBox.RULES, {"grow": 1})
		place.add_child(content)
	var row := _box("buttons")
	page.add_child(row)
	for key in buttons:
		var button := _insert(MenuButtonPart.new(), "button", "button")
		button.name = key
		button.text = buttons[key][0]
		button.action = buttons[key][1]
		button.question = buttons[key][2]
		row.add_child(button)
		if button.action == "Delete Mode": _delete = button

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_delete): return
	# Only outside the story, and without leaving a gap.
	var game := _find_game()
	_delete.visible = game != null and not game.in_story()
