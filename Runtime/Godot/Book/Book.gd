@tool
class_name NovelicaBook
extends Control

const UILayerScene = preload("res://Runtime/Godot/UI/UILayer.tscn")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const CharacterDatabase = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const EditorPlayback = preload("res://Runtime/Godot/Book/EditorPlayback.gd")
const TextPaths = preload("res://Runtime/Godot/Text/Paths.gd")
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
var _section_ui_state := {}
var _routes := {}
var _initial_bg: Texture2D
var playing := false
var completed := false
var current_index := -1
var elapsed := 0.0
var last_error := ""
var _sections: Array[Section] = []
var _driving := false
var _queued := false
var _generation := 0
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
	current_index = _sections.find(section)
	if is_instance_valid(_ui_layer): _section_ui_state = _ui_layer.capture_state()
	for child in _sections:
		child.visible = child == section
	section.process_mode = Node.PROCESS_MODE_INHERIT
	section.set_process(true)

func validate() -> String:
	var ids := {}
	for section in get_sections():
		if section.section_id.is_empty() or ids.has(section.section_id): return "Section IDs must be nonempty and unique."
		ids[section.section_id] = section
		var error := section.validate()
		if not error.is_empty(): return error
	if not ids.is_empty() and not ids.has(first_section_id): return "Select a valid First Section."
	for section in get_sections():
		if not section.next_section_id.is_empty() and not ids.has(section.next_section_id): return "Missing Next Section for " + str(section.name)
	return ""

func play(previous_bg: Texture2D = null) -> bool:
	if not EditorPlayback.allow(self, play.bind(previous_bg)): return false
	_initial_bg = previous_bg
	if not is_inside_tree(): return false
	if _queued or _sections != get_sections(): _sync()
	stop()
	last_error = validate()
	if not last_error.is_empty():
		playback_failed.emit(last_error)
		playback_changed.emit()
		return false
	if is_instance_valid(_ui_layer): _ui_layer.reset_state()
	_routes.clear()
	for section in _sections: _routes[section.section_id] = section.next_section_id
	elapsed = 0.0
	current_index = -1
	_bg = _initial_bg
	playing = true
	for section in _sections:
		section.hide()
	_start_next()
	advance(0.0)
	return true

func _start_next() -> void:
	var previous := get_current_section()
	if previous != null:
		_bg = previous.get_bg_image()
		previous.process_mode = Node.PROCESS_MODE_DISABLED
	var target: String = _routes.get(previous.section_id, "") if previous != null else first_section_id
	if target.is_empty() or _sections.is_empty():
		playing = false
		completed = true
		book_finished.emit(book_id)
		playback_changed.emit()
		return
	var entries := previous.playback_entries() if previous != null else []
	var segment := previous.get_current_segment() if previous != null else null
	var last_block := segment.get_current_block() if segment != null else null
	var textures: Array = last_block.character_textures() if last_block != null else []
	if previous != null: previous.hide()
	current_index = -1
	for i in _sections.size():
		if _sections[i].section_id == target:
			current_index = i
			break
	if current_index < 0:
		last_error = "Missing Section: " + target
		stop()
		playback_failed.emit(last_error)
		return
	var section := get_current_section()
	section.show()
	if is_instance_valid(_ui_layer): _section_ui_state = _ui_layer.capture_state()
	section.process_mode = Node.PROCESS_MODE_INHERIT
	section.set_process(false)
	_driving = true
	var success := section.play(_bg, entries)
	textures.clear()
	_driving = false
	if not success:
		last_error = section.last_error
		stop()
		playback_failed.emit(last_error)
		return
	section_started.emit(current_index, section.section_id)
	playback_changed.emit()

func advance(delta: float) -> void:
	if not playing or not is_finite(delta) or delta < 0.0: return
	var remaining := delta
	var generation := _generation
	var visited := {}
	while playing and generation == _generation:
		var section := get_current_section()
		if section == null:
			stop()
			return
		if visited.has(section.section_id) and visited[section.section_id] == remaining:
			last_error = "Section cycle without elapsed time."
			stop()
			playback_failed.emit(last_error)
			return
		visited[section.section_id] = remaining
		var before := section.elapsed
		section.advance(remaining)
		if generation != _generation: return
		var consumed := maxf(0.0, section.elapsed - before)
		elapsed += consumed
		remaining = maxf(0.0, remaining - consumed)
		if section.playing: return
		if not section.completed:
			stop()
			return
		if not auto_advance: return
		_start_next()

func next_section() -> void:
	var section := get_current_section()
	if playing and section != null and section.completed:
		_start_next()
		advance(0.0)

func stop() -> void:
	_generation += 1
	playing = false
	completed = false
	_driving = true
	for section in _sections:
		if is_instance_valid(section):
			section.stop()
			section.set_process(false)
			section.process_mode = Node.PROCESS_MODE_DISABLED
	_driving = false
	playback_changed.emit()

func preview_section(index: int) -> void:
	stop()
	elapsed = 0.0
	current_index = index if index >= 0 and index < _sections.size() else -1
	if is_instance_valid(_ui_layer): _section_ui_state = _ui_layer.capture_state()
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
	if is_instance_valid(_ui_layer): _ui_layer.reset_state()
	var index := 0
	for i in _sections.size():
		if _sections[i].section_id == first_section_id:
			index = i
			break
	preview_section(index)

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
	if is_instance_valid(_ui_layer) and _ui_layer.is_seeking(): return
	advance(delta)

func _exit_tree() -> void:
	request_ready()
	_generation += 1
	playing = false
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
	if section == null or index < 0 or index >= section.get_segments().size(): return false
	var error := validate()
	if not error.is_empty():
		last_error=error
		playback_failed.emit(error)
		return false
	stop()
	_routes.clear()
	for item in _sections: _routes[item.section_id]=item.next_section_id
	if is_instance_valid(_ui_layer):
		_ui_layer.reset_state()
		_ui_layer.restore_state(_section_ui_state)
		# Reconstruct preceding UI commands in this Section without replaying animation.
		for i in index:
			for block in section.get_segments()[i].get_blocks():
				for command in preload("res://Runtime/Godot/UI/UiControl.gd").ordered(block.ui_controls, block.objects):
					if command == null or command.start_time(block.objects)<0: continue
					_ui_layer.begin_command(command)
					_ui_layer.step_command(command,command.duration())
	section.show()
	section.process_mode=Node.PROCESS_MODE_INHERIT
	section.set_process(false)
	_driving=true
	var success := section.seek_segment(index)
	_driving=false
	playing=success
	elapsed=0.0
	playback_changed.emit()
	return success
