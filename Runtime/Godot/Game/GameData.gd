class_name NovelicaGameData
extends Node
## Optional runtime bridge. Add below a Player or Book. No storage or network.
signal event_ready(record: Dictionary)

@export var book_variables: PackedStringArray = []
@export var player_variables: PackedStringArray = []
@export var messages: PackedStringArray = []
## Select a Wait Input path for the whole answer or path.field for one field.
@export var inputs: PackedStringArray = []
@export var include_text := false
@export var enabled := false

var _player: NovelicaPlayer
var _book: NovelicaBook

func _enter_tree() -> void:
	var settings := NovelicaSettings.shared()
	settings.speed_changed.connect(_speed)
	settings.text_speed_changed.connect(_text_speed)
	_player = get_parent() as NovelicaPlayer
	if _player != null:
		_player.story_ready.connect(_bind)
		_player.screen_changed.connect(_screen)
		_bind(_player.book)
	else:
		_bind(get_parent() as NovelicaBook)
		if _book == null: push_warning("Game Data needs a NovelicaPlayer or NovelicaBook parent.")

func _exit_tree() -> void:
	var settings := NovelicaSettings.shared()
	settings.speed_changed.disconnect(_speed)
	settings.text_speed_changed.disconnect(_text_speed)
	_bind(null)
	if is_instance_valid(_player):
		_player.story_ready.disconnect(_bind)
		_player.screen_changed.disconnect(_screen)
	_player = null

func _bind(next: Node) -> void:
	if is_instance_valid(_book):
		_book.data_block_started.disconnect(_block)
		_book.data_input_submitted.disconnect(_input_value)
		_book.game_message.disconnect(_message)
		_book.paused_changed.disconnect(_pause)
		_book.book_finished.disconnect(_finish)
		_book.data_seek.disconnect(_seek)
	_book = next as NovelicaBook
	if _book == null: return
	_book.data_block_started.connect(_block)
	_book.data_input_submitted.connect(_input_value)
	_book.game_message.connect(_message)
	_book.paused_changed.connect(_pause)
	_book.book_finished.connect(_finish)
	_book.data_seek.connect(_seek)

func _active() -> bool:
	return is_instance_valid(_book) and (_player == null or _player.book == _book)

# NOVELICA variables are scalars. Never stringify arbitrary objects or resources.
func _selected(source: Dictionary, names: PackedStringArray) -> Dictionary:
	var result := {}
	for key in names:
		var value: Variant = source.get(key)
		if value is String or value is bool or value is int or (value is float and is_finite(value)):
			result[key] = value
	return result

func snapshot() -> Dictionary:
	if not enabled or not is_inside_tree(): return {}
	var data := {"version": 1, "unix_ms": int(Time.get_unix_time_from_system() * 1000),
		"platform": OS.get_name()}
	var settings := NovelicaSettings.shared()
	data.language = settings.language
	data.speed_level = settings.speed_level
	data.text_speed = settings.text_speed
	if _player != null:
		data.player_variables = _selected(_player.shared, player_variables)
		data.screen = _player.current_screen()
	if not _active(): return data
	data.book_id = _book.book_id
	data.variables = _selected(_book.variables, book_variables)
	data.paused = _book.paused
	var section := _book.get_current_section()
	if section == null: return data
	data.section_id = section.section_id
	var segment := section.get_shown_segment()
	if segment == null: return data
	data.segment_id = segment.segment_id
	data.rate = segment.current_rate()
	var block := segment.get_current_block()
	if block == null: return data
	data.block_id = block.block_id
	if include_text: data.texts = _book._texts(block)
	return data

func _publish(kind: String, details := {}) -> void:
	if not enabled or not event_ready.has_connections(): return
	var data := snapshot()
	data.event = kind
	data.details = details.duplicate(true)
	event_ready.emit(data)

func _block(segment: NovelicaSegment) -> void:
	if not enabled or not _active(): return
	var block := segment.get_current_block()
	if block != null: _publish("block_started", {"segment_id": segment.segment_id, "block_id": block.block_id})

func _message(message: String, payload: Dictionary) -> void:
	if _active() and message in messages: _publish("message", {"name": message, "payload": payload})

func _input_value(input_path: String, variable: String, value: Variant) -> void:
	if not enabled or not _active(): return
	if input_path not in inputs:
		if not value is Dictionary: return
		var fields := {}
		for key in value:
			if input_path + "." + key in inputs: fields[key] = value[key]
		if fields.is_empty(): return
		value = fields
	_publish("input_submitted", {"input": input_path, "variable": variable, "value": value})

func _speed(_level: int) -> void:
	_publish("speed_changed")

func _text_speed(_characters: float) -> void:
	_publish("text_speed_changed")

func _pause(paused: bool) -> void:
	if _active(): _publish("paused" if paused else "resumed")

func _screen(screen: String) -> void:
	_publish("screen_changed", {"screen": screen})

func _finish(id: String) -> void:
	if _active(): _publish("book_finished", {"book_id": id})

func _seek(segment_id: String) -> void:
	if _active(): _publish("seek", {"segment_id": segment_id})
