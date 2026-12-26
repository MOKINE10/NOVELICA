@tool
class_name NovelicaGallery
extends "res://Runtime/Godot/UI/Kit/LockedList.gd"
## Buttons with a picture, a text or both. A press shows a large picture, opens
## another screen or a page in the browser.

const Actions = preload("res://Runtime/Godot/UI/Actions.gd")

@export var pictures: Array[NovelicaGalleryItem] = []:
	set(value):
		pictures = value
		_changed()

var _cards := {}
var _grid: PartBox

func _list() -> Array: return pictures
func _element() -> String: return "Gallery"
func _body_part() -> String: return ""

func _build() -> void:
	_cards.clear()
	_seen = _state()
	_shown = _states()
	var scroll := ScrollContainer.new()
	_grid = _scrolled(scroll, "cards")
	_body.add_child(scroll)
	for i in _visible_entries():
		var card := _card(i)
		_cards[i] = card
		_grid.add_child(card)
	_fit()
	if not resized.is_connected(_fit): resized.connect(_fit)

func _card(i: int) -> Button:
	var entry: NovelicaGalleryItem = entries[i]
	var button := _button("", "card")
	button.disabled = not _shown[i]
	button.focus_mode = _screen_focus()
	button.pressed.connect(press.bind(i))
	var content := PartBox.new()
	content.rules = _card_rules()
	button.add_child(content)
	if not _shown[i]: content.modulate.a = 0.4
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var hidden: bool = not _shown[i] and while_locked == "Unknown"
	if entry.picture != null:
		var picture := _picture(entry.picture if not hidden else null)
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.clip_contents = true
		content.add_child(picture)
	var text := _name_of(i, entry.label)
	var label := _label(text, "label")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = MOUSE_FILTER_IGNORE
	_show_part(label, not text.is_empty())
	# Alone it stands in the middle of the card.
	if entry.picture == null: label.set_meta(PartBox.RULES, {"grow": 1})
	content.add_child(label)
	var least: Array = _frame.card.get("min_size", [0, 0])
	content.minimum_size_changed.connect(func(): button.custom_minimum_size.y = maxf(least[1], content.get_combined_minimum_size().y))
	return button

func press(i: int) -> void:
	var game := _find_game()
	if game == null or Engine.is_editor_hint() or not _shown[i]: return
	var entry: NovelicaGalleryItem = entries[i]
	match entry.on_press:
		"Show Image": game.show_image(entry.image if entry.image != null else entry.picture)
		"Open Screen": game.open_screen(entry.screen)
		"Open Link": Actions.run([{"do": "OpenLink", "link": entry.link}], self)

func _fit() -> void:
	# The room for the scroll bar is always kept.
	if is_instance_valid(_grid): _grid.fixed_width = minf(size.x - 16.0, _cards_width())
