@tool
class_name NovelicaBookList
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## The Books of the game with their picture, title and description. A press
## starts one from the beginning. Its contents are the Books of NovelicaGame.

@export_range(1, 6) var columns := 3:
	set(value):
		columns = value
		_changed()
@export var picture_height := 280.0:
	set(value):
		picture_height = value
		_changed()

var _cards: Array[Button] = []
var _shown := []

func _entries() -> Array:
	var game := _find_game()
	var books: Variant = game.get("books") if game != null else null
	return books.filter(func(entry): return entry != null) if books is Array else []

func _signature() -> Array:
	return _entries().map(func(entry): return [entry.title, entry.description, entry.picture, entry.while_locked, entry.locked_description, _open(entry)])

# The editor shows every Book as it is once it can be chosen.
func _open(entry: Resource) -> bool:
	var game := _find_game()
	return Engine.is_editor_hint() or game == null or entry.is_open(game.shared)

func _build() -> void:
	_cards.clear()
	_shown = _signature()
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_body.add_child(scroll)
	# Fewer Books than columns stay in the middle.
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.size_flags_horizontal = SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 32)
	flow.add_theme_constant_override("v_separation", 32)
	scroll.add_child(flow)
	var entries := _entries().filter(func(entry): return entry.while_locked != "Hidden" or _open(entry))
	for i in entries.size():
		var card := _card(entries[i])
		card.pressed.connect(_press.bind(entries[i]))
		_cards.append(card)
		flow.add_child(card)
	_fit()
	if not resized.is_connected(_fit): resized.connect(_fit)

func _card(entry: Resource) -> Button:
	var button := _button("", &"BookmarkCard")
	var open := _open(entry)
	button.disabled = not open
	button.focus_mode = _screen_focus()
	button.size_flags_horizontal = SIZE_FILL
	button.size_flags_vertical = SIZE_FILL
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 18)
	button.add_child(margin)
	if not open: margin.modulate.a = 0.4
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var picture := TextureRect.new()
	picture.texture = entry.picture
	picture.custom_minimum_size.y = picture_height
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.clip_contents = true
	column.add_child(picture)
	var title := _label(entry.title if not entry.title.is_empty() else entry.path().get_file().get_basename())
	_style(title, &"BookTitle")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	var description := Label.new()
	description.text = entry.description if open or entry.locked_description.is_empty() else entry.locked_description
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.visible = not description.text.is_empty()
	_style(description, &"BookmarkLabel")
	column.add_child(description)
	# Every press belongs to the card, which grows with its texts.
	for control in [margin, column, picture, title, description]: control.mouse_filter = MOUSE_FILTER_IGNORE
	margin.minimum_size_changed.connect(func(): button.custom_minimum_size.y = margin.get_combined_minimum_size().y)
	return button

func _fit() -> void:
	# The room for the scroll bar is always kept.
	for card in _cards: card.custom_minimum_size.x = maxf(100.0, floorf((size.x - 16.0 - 32.0 * (columns - 1)) / columns))

func _press(entry: Resource) -> void:
	var game := _find_game()
	if game != null and not Engine.is_editor_hint(): game.new_game(entry)

func _process(_delta: float) -> void:
	if _signature() != _shown: _rebuild()
