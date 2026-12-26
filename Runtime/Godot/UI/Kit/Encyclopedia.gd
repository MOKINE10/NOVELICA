@tool
class_name NovelicaEncyclopedia
extends "res://Runtime/Godot/UI/Kit/LockedList.gd"
## An index on one side and what has been chosen in it on the other.
const KeyScroll = preload("res://Runtime/Godot/UI/Kit/KeyScroll.gd")

@export var items: Array[NovelicaEncyclopediaEntry] = []:
	set(value):
		items = value
		_changed()

var chosen := -1

var _buttons := {}
var _page_scroll: ScrollContainer
var _text: PartBox

func _list() -> Array: return items
func _element() -> String: return "Encyclopedia"

func _build() -> void:
	_buttons.clear()
	_seen = _state()
	_shown = _states()
	var side := PanelContainer.new()
	_part(side, "index")
	_body.add_child(side)
	var index_scroll := ScrollContainer.new()
	var index := _scrolled(index_scroll, "index")
	side.add_child(index_scroll)
	var category := ""
	for i in _visible_entries():
		var entry: NovelicaEncyclopediaEntry = entries[i]
		if entry.category != category:
			category = entry.category
			var heading := _label(category, "category")
			_show_part(heading, not category.is_empty())
			index.add_child(heading)
		index.add_child(_index_button(i))
	var panel := PanelContainer.new()
	_part(panel, "page")
	_body.add_child(panel)
	_page_scroll = KeyScroll.new()
	_text = _scrolled(_page_scroll, "page")
	panel.add_child(_page_scroll)
	var open := _visible_entries().filter(func(i): return _shown[i])
	choose(chosen if chosen in open else open[0] if not open.is_empty() else -1)

func _index_button(i: int) -> Button:
	var button := _button("", "entry")
	button.toggle_mode = true
	button.disabled = not _shown[i]
	button.focus_mode = _screen_focus()
	button.pressed.connect(choose.bind(i))
	_buttons[i] = button
	return button

# Shows an entry. -1 leaves the page empty.
func choose(i: int) -> void:
	chosen = i
	for other in _buttons:
		_buttons[other].set_pressed_no_signal(other == i)
		_buttons[other].text = _frame.entry.marks[1 if other == i else 0] + _said(_name_of(other, entries[other].name))
	for child in _text.get_children():
		_text.remove_child(child)
		_styled.erase(child)
		child.queue_free()
	_page_scroll.scroll_vertical = 0
	if i < 0: return
	var entry: NovelicaEncyclopediaEntry = entries[i]
	var title := _long_text(entry.title if not entry.title.is_empty() else entry.name, "title")
	_text.add_child(title)
	if entry.picture != null: _text.add_child(_picture(entry.picture))
	if not entry.text.is_empty(): _text.add_child(_long_text(entry.text))
	_update_theme()
