@tool
class_name NovelicaBook
extends Control

const CorePlayback = preload("res://Core/Book/BookPlayback.gd")
const CoreModel = preload("res://Core/Book/BookModel.gd")
const CoreData = preload("res://Runtime/Godot/Book/BookCoreData.gd")
const UILayerScene = preload("res://Runtime/Godot/UI/UILayer.tscn")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const CharacterDatabase = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const EditorPlayback = preload("res://Runtime/Godot/Book/EditorPlayback.gd")
const TextPaths = preload("res://Runtime/Godot/Text/Paths.gd")
const AudioSession = preload("res://Runtime/Godot/Audio/AudioSession.gd")
var audio_session: AudioSession
signal game_message(message: String, payload: Dictionary)
var variables := {}
var answers := {}
var _video_suspended := false

signal configuration_changed
signal window_defaults_changed
signal playback_changed
signal section_started(index: int, section_id: String)
signal book_finished(book_id: String)
signal playback_failed(message: String)

@export_storage var book_id: String = Crypto.new().generate_random_bytes(8).hex_encode()
@export var first_section_id: String = ""
@export var title: String = ""
@export_multiline var memo: String = ""
@export var autoplay := false
@export var auto_advance := true
@export var play_trigger := false
@export var reset_trigger := false
@export var next_trigger := false
@export_group("Text Sync")
@export_storage var text_data_directory := ""
@export_storage var text_subdirectory := ""
@export var sync_text_on_save := true
@export_storage var text_sync_hashes: Dictionary = {}
@export_storage var text_window_defaults: Dictionary = {}:
	set(value):
		text_window_defaults = value
		window_defaults_changed.emit()
@export var character_database: CharacterDatabase
@export_group("")
var text_sync_error := ""
var _ui_layer: CanvasLayer
var _initial_bg: Texture2D
var playing := false
var completed := false
var current_index := -1
var elapsed := 0.0
var last_error := ""
var _sections: Array[Section] = []
var _driving := false
var _queued := false
var _core_playback := CorePlayback.new()
var _bg: Texture2D

func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE and Engine.is_editor_hint() and sync_text_on_save:
		var sync = load("res://Runtime/Godot/Text/BookText.gd").new()
		var folder := TextPaths.directory_for(self)
		if folder.is_empty():
			text_sync_error = "Configure NOVELICA Script Root in Project Settings."
			return
		sync.save_book(self, folder)
		text_sync_error = sync.error
		if not text_sync_error.is_empty(): push_error(text_sync_error)

func _ready() -> void:
	_ensure_ui()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not child_order_changed.is_connected(_queue_sync):
		child_order_changed.connect(_queue_sync)
	_sync()
	if autoplay and not Engine.is_editor_hint(): call_deferred("play")

func get_sections() -> Array[Section]:
	var result: Array[Section] = []
	for child in get_children():
		if child is Section: result.append(child)
	return result

func get_current_section() -> Section:
	if current_index >= 0 and current_index < _sections.size() and is_instance_valid(_sections[current_index]):
		return _sections[current_index]
	return null

func _queue_sync() -> void:
	if audio_session != null and audio_session.changing_players: return
	if not _queued:
		_queued = true
		call_deferred("_flush_sync")

func _flush_sync() -> void:
	if _queued and is_inside_tree(): _sync()

func _sync() -> void:
	_queued = false
	stop()
	for section in _sections:
		if is_instance_valid(section):
			if section.configuration_changed.is_connected(_edited): section.configuration_changed.disconnect(_edited)
			section.book_managed = section.get_parent() == self
			if not section.book_managed:
				section.process_mode = Node.PROCESS_MODE_INHERIT
				section.set_process(true)
	_sections = get_sections()
	for section in _sections:
		section.book_managed = true
		section.configuration_changed.connect(_edited)
		section.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reset_preview()
	configuration_changed.emit()

func _edited() -> void:
	if _driving: return
	# A deferred edit in another branch must not stop a standalone preview.
	if playing or completed: stop()
	configuration_changed.emit()

func claim_section(section: Control) -> void:
	if _driving: return
	stop()
	_core_playback.select_preview(_sections.find(section), _sections.size(), false)
	_sync_playback_state()
	if is_instance_valid(_ui_layer): _ui_layer.mark_section()
	for child in _sections:
		child.visible = child == section
	section.process_mode = Node.PROCESS_MODE_INHERIT
	section.set_process(true)

func _capture_core(include_seek := false) -> Dictionary:
	return CoreData.capture(book_id, first_section_id, auto_advance, get_sections(), include_seek)

func validate() -> String:
	return CoreModel.validate(_capture_core())

func _sync_playback_state() -> void:
	playing = _core_playback.playing
	completed = _core_playback.completed
	current_index = _core_playback.current_index
	elapsed = _core_playback.elapsed

func play(previous_bg: Texture2D = null) -> bool:
	if not EditorPlayback.allow(self, play.bind(previous_bg)): return false
	_initial_bg = previous_bg
	if not is_inside_tree(): return false
	if _queued or _sections != get_sections(): _sync()
	stop()
	answers = {}
	for section in _sections: section.reset_routes()
	var success := _core_playback.start(_capture_core())
	last_error = _core_playback.last_error
	_sync_playback_state()
	if not success:
		playback_failed.emit(last_error)
		playback_changed.emit()
		return false
	if is_instance_valid(_ui_layer): _ui_layer.reset_state()
	_bg = _initial_bg
	for section in _sections: section.hide()
	_drain_core()
	return true

# Other Sections evaluate their Groups again when they are next entered.
func reroute(source: Section) -> void:
	if not playing: return
	for section in _sections:
		if section != source: section.reset_routes()

func _section_audio(section: Section) -> AudioSession:
	if audio_session == null and section.has_audio():
		audio_session = AudioSession.new(self)
	return audio_session

func _end_audio() -> void:
	if audio_session != null: audio_session.close()
	audio_session = null

func resolve_jump(target: String, priority: bool) -> Dictionary:
	var location := CoreModel.find_segment(_capture_core(), target)
	if location.is_empty(): return {}
	if _sections[location.section].routes.reveal(location.segment, priority, true) < 0: return {}
	location.same_section = location.section == current_index
	location.id = target
	return location

func _drain_core() -> void:
	var visited := {}
	while true:
		_dispatch()
		var section := get_current_section()
		if not playing or section == null or section.pending_jump.is_empty(): return
		var location := section.pending_jump
		var target: String = location.id
		if visited.has(target):
			_fail_core("Segment jump cycle without elapsed time.")
			return
		visited[target] = true
		var destination := _sections[location.section]
		var index := destination.routes.reveal(location.segment)
		if destination != section:
			section.hide()
			_ui_layer.reset_state()
			_ui_layer.mark_section()
			destination.clear_entry()
		if not _prepare_seek(location.section, index):
			_fail_core("Cannot jump to Segment: " + target)
			return

func _dispatch() -> void:
	var generation := _core_playback.generation
	while generation == _core_playback.generation:
		var command := _core_playback.next_command()
		_sync_playback_state()
		if command.is_empty(): return
		match command.kind:
			"start_section", "finished":
				var previous: Section = _sections[command.previous_index] if command.previous_index >= 0 else null
				if previous != null:
					_bg = previous.get_bg_image()
					previous.process_mode = Node.PROCESS_MODE_DISABLED
				if command.kind == "finished":
					_end_audio()
					book_finished.emit(command.book_id)
					playback_changed.emit()
					return
				var entries := previous.playback_entries() if previous != null else []
				var segment := previous.get_current_segment() if previous != null else null
				var last_block := segment.get_current_block() if segment != null else null
				var textures: Array = last_block.character_textures() if last_block != null else []
				if previous != null: previous.hide()
				var section := get_current_section()
				if section == null:
					stop()
					return
				section.show()
				if is_instance_valid(_ui_layer): _ui_layer.mark_section()
				section.process_mode = Node.PROCESS_MODE_INHERIT
				section.set_process(false)
				_driving = true
				var success := section.play(_bg, entries, _section_audio(section))
				textures.clear()
				_driving = false
				if generation != _core_playback.generation: return
				if not success:
					_fail_core(section.last_error)
					return
				_core_playback.acknowledge_start(command.token)
				section_started.emit(command.index, command.section_id)
				if generation != _core_playback.generation: return
				playback_changed.emit()
			"advance_section":
				var section := get_current_section()
				if section == null:
					stop()
					return
				var before := section.elapsed
				if section.pending_jump.is_empty(): section.advance(command.delta)
				if generation != _core_playback.generation: return
				if not section.last_error.is_empty():
					_fail_core(section.last_error)
					return
				_core_playback.auto_advance = auto_advance
				_core_playback.acknowledge_advance(command.token, maxf(0.0, section.elapsed - before), section.playing, section.completed)
				_sync_playback_state()
			"seek_segment":
				var section := get_current_section()
				if section == null:
					stop()
					return
				if is_instance_valid(_ui_layer):
					if section.routes.after_join(command.segment_index): _ui_layer.reset_state()
					else: _ui_layer.rewind_section()
					if generation != _core_playback.generation: return
					for item in command.ui_commands:
						var token: int = _ui_layer.begin_data(item)
						if generation != _core_playback.generation: return
						_ui_layer.step_data(item, token, item.duration)
						if generation != _core_playback.generation: return
				if generation != _core_playback.generation: return
				section.show()
				section.process_mode = Node.PROCESS_MODE_INHERIT
				section.set_process(false)
				_driving = true
				section.variables = variables
				section.answers = answers
				var success := section.seek_segment(command.segment_index, _section_audio(section))
				_driving = false
				if generation != _core_playback.generation: return
				_core_playback.acknowledge_seek(command.token, success, section.last_error)
				_sync_playback_state()
				playback_changed.emit()
			"failed":
				_fail_core(command.message)
				return
			"stopped":
				_stop_children()
				playback_changed.emit()
				return

func _fail_core(message: String) -> void:
	_core_playback.fail(message)
	last_error = message
	_sync_playback_state()
	_stop_children()
	playback_changed.emit()
	playback_failed.emit(message)

func advance(delta: float) -> void:
	if _core_playback.begin_frame(delta): _drain_core()

func next_section() -> void:
	var section := get_current_section()
	if _core_playback.request_next(section != null and section.completed): _drain_core()

func stop() -> void:
	_core_playback.stop()
	_sync_playback_state()
	_stop_children()
	playback_changed.emit()

func _stop_children() -> void:
	_end_audio()
	_driving = true
	for section in _sections:
		if is_instance_valid(section):
			section.stop()
			section.set_process(false)
			section.process_mode = Node.PROCESS_MODE_DISABLED
	_driving = false

func preview_section(index: int) -> void:
	stop()
	_core_playback.select_preview(index, _sections.size())
	_sync_playback_state()
	if is_instance_valid(_ui_layer): _ui_layer.mark_section()
	_driving = true
	for i in _sections.size():
		_sections[i].visible = i == current_index
		if i == current_index:
			_sections[i].process_mode = Node.PROCESS_MODE_INHERIT
			_sections[i].set_process(true)
			_sections[i].reset_preview()
	_driving = false
	playback_changed.emit()

func reset_preview() -> void:
	for section in _sections: section.reset_routes()
	if is_instance_valid(_ui_layer): _ui_layer.reset_state()
	preview_section(CoreModel.preview_index(_capture_core()))

func _process(delta: float) -> void:
	if reset_trigger:
		reset_trigger = false
		reset_preview()
	if play_trigger:
		play_trigger = false
		play()
		return
	if next_trigger:
		next_trigger = false
		next_section()
	# Keep the Section and slider range stable while the user chooses a destination.
	var seeking: bool = is_instance_valid(_ui_layer) and _ui_layer.is_seeking()
	if audio_session != null: audio_session.pause(seeking)
	if seeking != _video_suspended:
		_video_suspended = seeking
		var section := get_current_section()
		var segment := section.get_current_segment() if section != null else null
		var block := segment.get_current_block() if segment != null else null
		if block != null and block.playing: block.pause_videos(seeking)
	if seeking: return
	advance(delta)

func _exit_tree() -> void:
	_end_audio()
	request_ready()
	_core_playback.stop()
	_sync_playback_state()
	for section in _sections:
		if is_instance_valid(section) and section.configuration_changed.is_connected(_edited):
			section.configuration_changed.disconnect(_edited)

func get_bg_image() -> Texture2D:
	var current := get_current_section()
	return current.get_bg_image() if current != null else _initial_bg

func _ensure_ui() -> void:
	_ui_layer=get_node_or_null("UILayer") as CanvasLayer
	if _ui_layer == null:
		_ui_layer=UILayerScene.instantiate()
		add_child(_ui_layer)
		if Engine.is_editor_hint():
			var scene_root := EditorInterface.get_edited_scene_root()
			if scene_root == self or (scene_root != null and scene_root.is_ancestor_of(self)):
				_ui_layer.owner=scene_root
	_ui_layer.book=self

func get_ui_layer() -> CanvasLayer:
	return _ui_layer

func get_character_database() -> Resource:
	return character_database if character_database != null else CharacterDatabase.project_database()

func seek_segment(index: int) -> bool:
	if not EditorPlayback.allow(self, seek_segment.bind(index)): return false
	var section := get_current_section()
	if section == null: return false
	index = section.routes.at_position(index)
	if not section.routes.can_seek(index): return false
	var error := validate()
	if not error.is_empty():
		last_error=error
		playback_failed.emit(error)
		return false
	if not _prepare_seek(current_index, index): return false
	_drain_core()
	return playing

func _prepare_seek(section_index: int, index: int) -> bool:
	stop()
	var data := _capture_core(true)
	data.sections[section_index].head = _sections[section_index].routes.head(index)
	var success := _core_playback.start_seek(data, section_index, index)
	_sync_playback_state()
	return success
