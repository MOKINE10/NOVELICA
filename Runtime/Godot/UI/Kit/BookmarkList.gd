@tool
class_name NovelicaBookmarkList
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## The bookmarks of the player with their picture, chapter, text and time.
## The whole card is pressed, to save there or to load it. A menu button with
## the action Delete Mode lets the player pick bookmarks to delete instead.

const AUTO := "auto"

@export_enum("Save", "Load") var mode := "Load":
	set(value):
		mode = value
		notify_property_list_changed()
		_changed()
@export_range(1, 100) var slots := 12:
	set(value):
		slots = value
		_changed()
@export_range(1, 6) var columns := 4:
	set(value):
		columns = value
		_changed()
## The slot which the game writes by itself. It can only be loaded.
@export var show_auto := true:
	set(value):
		show_auto = value
		_changed()
@export_group("Texts")
@export var save_guide := "保存する場所を選んでください":
	set(value):
		save_guide = value
		_changed()
@export var load_guide := "読み込むデータを選んでください":
	set(value):
		load_guide = value
		_changed()
@export var delete_guide := "削除するデータを選んでください":
	set(value):
		delete_guide = value
		_changed()
@export var auto_text := "自動":
	set(value):
		auto_text = value
		_changed()
@export var empty_text := "まだありません":
	set(value):
		empty_text = value
		_changed()
@export_group("Questions")
@export var overwrite_question := "上書きしますか？"
## Asked only while a story is running.
@export var load_question := "今の場面を離れて読み込みますか？"
@export var delete_question := "このデータを削除しますか？\n元には戻せません。"

# Pressing a card deletes it. Only outside the story, and never kept.
var deleting := false:
	set(value):
		value = value and can_delete()
		if deleting == value: return
		deleting = value
		_update()

# {slot: {"button", "content", "title", "name", "chapter", "time", "text", "picture"}}
var _cards := {}
var _guide: Label
var _game: Node

func _validate_property(property: Dictionary) -> void:
	var hidden := ["show_auto", "auto_text", "load_guide", "delete_guide", "load_question", "delete_question"] if mode == "Save" else ["save_guide", "overwrite_question"]
	if property.name in hidden: property.usage &= ~PROPERTY_USAGE_EDITOR

func _build() -> void:
	_cards.clear()
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 16)
	_body.add_child(column)
	_guide = _label(save_guide if mode == "Save" else load_guide)
	column.add_child(_guide)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)
	if show_auto and mode == "Load": grid.add_child(_card(AUTO, auto_text))
	for i in slots: grid.add_child(_card(str(i + 1), str(i + 1)))
	if Engine.is_editor_hint(): return
	_game = _find_game()
	if _game == null: return
	if _game.bookmarks != null: _connect()
	elif not _game.ready.is_connected(_connect): _game.ready.connect(_connect, CONNECT_ONE_SHOT)

func _connect() -> void:
	if not _game.bookmarks.changed.is_connected(_update): _game.bookmarks.changed.connect(_update)
	if not visibility_changed.is_connected(_update): visibility_changed.connect(_update)
	_update()

func _card(slot: String, title: String) -> Control:
	var button := _button("", &"BookmarkCard")
	button.focus_mode = _screen_focus()
	button.pressed.connect(_press.bind(slot))
	button.custom_minimum_size.y = 166
	button.size_flags_vertical = SIZE_FILL
	var margin := MarginContainer.new()
	for side in ["left", "right"]: margin.add_theme_constant_override("margin_" + side, 14)
	for side in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 10)
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	margin.add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(192, 108)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(picture)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(texts)
	var card := {"button": button, "content": margin, "title": title, "picture": picture}
	for key in ["name", "chapter", "time"]:
		card[key] = _line()
		texts.add_child(card[key])
	card.name.text = title
	card.text = _line()
	column.add_child(card.text)
	# Every press belongs to the card.
	for control in [margin, column, row, picture, texts]: control.mouse_filter = MOUSE_FILTER_IGNORE
	_cards[slot] = card
	return button

func _line() -> Label:
	var label := Label.new()
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	_style(label, &"BookmarkLabel")
	return label

func can_delete() -> bool:
	return mode == "Load" and _game != null and _game.bookmarks != null and not _game.in_story() and not _game.bookmarks.newest().is_empty()

func _update() -> void:
	if _game == null or _game.bookmarks == null: return
	# Closing the screen, or deleting the last one, ends it as well.
	if deleting and not (is_visible_in_tree() and can_delete()):
		deleting = false
		return
	if not is_visible_in_tree(): return
	_guide.text = delete_guide if deleting else save_guide if mode == "Save" else load_guide
	for slot in _cards:
		var card: Dictionary = _cards[slot]
		var known: bool = _game.bookmarks.has(slot)
		var info: Dictionary = _game.bookmarks.info(slot)
		card.name.text = tr(card.title) + ("  " + tr(info.book) if known and not info.book.is_empty() else "")
		card.chapter.text = info.chapter if known else ""
		card.time.text = _time(info.saved_at) if known else ""
		card.text.text = ("%s「%s」" % [info.speaker, info.text] if not info.speaker.is_empty() else info.text) if known else tr(empty_text)
		# The whole line, which can be longer than the card.
		card.button.tooltip_text = card.text.text if known else ""
		card.picture.texture = _game.bookmarks.picture(slot) if known else null
		card.picture.visible = known
		card.button.disabled = not (_game.in_story() if mode == "Save" else known)
		card.content.modulate.a = 0.4 if card.button.disabled else 1.0
		_style(card.button, &"BookmarkDeleteCard" if deleting else &"BookmarkCard")
	_update_theme()

static func _time(seconds: float) -> String:
	var zone: Dictionary = Time.get_time_zone_from_system()
	return Time.get_datetime_string_from_unix_time(int(seconds) + zone.bias * 60, true).replace("-", "/").left(16)

func _press(slot: String) -> void:
	if _game == null: return
	if deleting: _game.ask(delete_question, func(): _game.bookmarks.remove(slot))
	elif mode == "Load": _game.ask(load_question if _game.in_story() else "", func(): _game.load_bookmark(slot))
	else: _game.ask(overwrite_question if _game.bookmarks.has(slot) else "", func():
		if not _game.save_bookmark(slot): _game.say(_game.failed_text))

# Escape and the right click leave the deletion first, then the screen.
func _unhandled_input(event: InputEvent) -> void:
	if not deleting or _game.has_dialog(): return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
		deleting = false
		get_viewport().set_input_as_handled()
