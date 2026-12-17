@tool
class_name NovelicaSection
extends Control

const CorePlayback = preload("res://Core/Section/SectionPlayback.gd")
const CoreModel = preload("res://Core/Section/SectionModel.gd")
const CoreData = preload("res://Runtime/Godot/Book/SectionCoreData.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const EditorPlayback = preload("res://Runtime/Godot/Book/EditorPlayback.gd")
signal configuration_changed
signal playback_changed
signal segment_started(index: int, segment_id: String)
signal section_finished(section_id: String)
signal playback_failed(message: String)

@export_storage var section_id: String = Crypto.new().generate_random_bytes(8).hex_encode()
@export var next_section_id: String = ""
@export var title: String = ""
@export_multiline var memo: String = ""
@export var autoplay := false
@export var auto_advance := true
@export var play_trigger := false
@export var reset_trigger := false
@export var next_trigger := false
var book_managed := false
var _initial_bg: Texture2D
var _previous_entries: Array = []
var playing := false
var completed := false
var current_index := -1
var elapsed := 0.0
var last_error := ""
var _segments: Array[Segment] = []
var _driving := false
var _queued := false
var _core_playback := CorePlayback.new()
var _bg: Texture2D

func _ready() -> void:
	book_managed = get_parent().has_method("get_current_section")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not child_order_changed.is_connected(_queue_sync):
		child_order_changed.connect(_queue_sync)
	_sync()
	if autoplay and not book_managed and not Engine.is_editor_hint(): call_deferred("play")

func get_segments() -> Array[Segment]:
	var result: Array[Segment] = []
	for child in get_children():
		if child is Segment: result.append(child)
	return result

func get_current_segment() -> Segment:
	if current_index >= 0 and current_index < _segments.size() and is_instance_valid(_segments[current_index]):
		return _segments[current_index]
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
	for segment in _segments:
		if is_instance_valid(segment):
			if segment.configuration_changed.is_connected(_edited): segment.configuration_changed.disconnect(_edited)
			segment.section_managed = segment.get_parent() == self
			if not segment.section_managed:
				segment.process_mode = Node.PROCESS_MODE_INHERIT
				segment.set_process(true)
	_segments = get_segments()
	for segment in _segments: segment.name = "_Segment_%d" % segment.get_instance_id()
	for i in _segments.size(): _segments[i].name = "Segment%d" % (i+1)
	for segment in _segments:
		segment.section_managed = true
		segment.configuration_changed.connect(_edited)
		segment.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not book_managed or (get_parent().is_node_ready() and get_parent().get_current_section() == self):
		preview_segment(0)
	else:
		_core_playback.select_preview(-1, _segments.size())
		_sync_playback_state()
		for segment in _segments: segment.hide()
	configuration_changed.emit()

func _edited() -> void:
	if _driving: return
	if playing or completed: stop()
	configuration_changed.emit()

func claim_segment(segment: Control) -> void:
	if _driving: return
	_claim_parent()
	stop()
	_core_playback.select_preview(_segments.find(segment), _segments.size(), false)
	_sync_playback_state()
	for child in _segments:
		child.visible = child == segment
	segment.process_mode = Node.PROCESS_MODE_INHERIT
	segment.set_process(true)

func validate() -> String:
	return CoreModel.validate(CoreData.capture(section_id, auto_advance, get_segments()))

func _sync_playback_state() -> void:
	playing = _core_playback.playing
	completed = _core_playback.completed
	current_index = _core_playback.current_index
	elapsed = _core_playback.elapsed

func _start_core(index: int, report_errors: bool) -> bool:
	var success := _core_playback.start(CoreData.capture(section_id, auto_advance, _segments), index)
	last_error = _core_playback.last_error
	_sync_playback_state()
	if not success:
		if report_errors:
			playback_failed.emit(last_error)
			playback_changed.emit()
		return false
	for segment in _segments: segment.hide()
	_drain_core()
	return true

func playback_entries() -> Array:
	var current := get_current_segment()
	return current.playback_entries() if current != null else _previous_entries

func play(previous_bg: Texture2D = null, previous_entries: Array = []) -> bool:
	if not EditorPlayback.allow(self, play.bind(previous_bg, previous_entries)): return false
	_claim_parent()
	_initial_bg = previous_bg
	_previous_entries = previous_entries
	if not is_inside_tree(): return false
	if _queued or _segments != get_segments(): _sync()
	stop()
	return _start_core(0, true)

func _drain_core() -> void:
	var generation := _core_playback.generation
	while generation == _core_playback.generation:
		var command := _core_playback.next_command()
		_sync_playback_state()
		if command.is_empty(): return
		match command.kind:
			"start_segment", "finished":
				var previous: Segment = _segments[command.previous_index] if command.previous_index >= 0 else null
				if command.kind == "start_segment" and not command.inherit_previous:
					var source: Dictionary = command.background_source
					_bg = _initial_bg
					if source.segment_index >= 0:
						var prior = _segments[source.segment_index].get_blocks()[source.block_index]
						_bg = prior.bg_image
						_previous_entries = prior.objects
				elif previous != null:
					_bg = previous.get_bg_image()
					_previous_entries = previous.playback_entries()
				if previous != null: previous.process_mode = Node.PROCESS_MODE_DISABLED
				if command.kind == "finished":
					section_finished.emit(command.section_id)
					playback_changed.emit()
					return
				var last_block := previous.get_current_block() if previous != null else null
				var textures: Array = last_block.character_textures() if last_block != null else []
				if previous != null: previous.hide()
				var segment := get_current_segment()
				if segment == null:
					stop()
					return
				segment.show()
				segment.process_mode = Node.PROCESS_MODE_INHERIT
				segment.set_process(false)
				_driving = true
				var success := segment.play(_bg, _previous_entries)
				textures.clear()
				_driving = false
				if generation != _core_playback.generation: return
				if not success:
					_core_playback.fail(segment.last_error)
					last_error = _core_playback.last_error
					_sync_playback_state()
					_stop_children()
					playback_changed.emit()
					playback_failed.emit(last_error)
					return
				_core_playback.acknowledge_start(command.token)
				segment_started.emit(command.index, command.segment_id)
				if generation != _core_playback.generation: return
				playback_changed.emit()
			"advance_segment":
				var segment := get_current_segment()
				if segment == null:
					stop()
					return
				var before := segment.elapsed
				segment.advance(command.delta)
				if generation != _core_playback.generation: return
				_core_playback.auto_advance = auto_advance
				_core_playback.acknowledge_advance(command.token, maxf(0.0, segment.elapsed - before), segment.playing, segment.completed)
				_sync_playback_state()
			"stopped":
				_stop_children()
				playback_changed.emit()
				return

func advance(delta: float) -> void:
	if _core_playback.begin_frame(delta): _drain_core()

func next_segment() -> void:
	var segment := get_current_segment()
	if _core_playback.request_next(segment != null and segment.completed): _drain_core()

func stop() -> void:
	_core_playback.stop()
	_sync_playback_state()
	_stop_children()
	playback_changed.emit()

func _stop_children() -> void:
	_driving = true
	for segment in _segments:
		if is_instance_valid(segment):
			segment.stop()
			segment.set_process(false)
			segment.process_mode = Node.PROCESS_MODE_DISABLED
	_driving = false

func preview_segment(index: int) -> void:
	_claim_parent()
	stop()
	_core_playback.select_preview(index, _segments.size())
	_sync_playback_state()
	_driving = true
	for i in _segments.size():
		_segments[i].visible = i == current_index
		if i == current_index:
			_segments[i].process_mode = Node.PROCESS_MODE_INHERIT
			_segments[i].set_process(true)
			_segments[i].reset_preview()
	_driving = false
	playback_changed.emit()

func reset_preview() -> void:
	preview_segment(0)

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
		next_segment()
	advance(delta)

func _exit_tree() -> void:
	request_ready()
	_core_playback.stop()
	_sync_playback_state()
	for segment in _segments:
		if is_instance_valid(segment) and segment.configuration_changed.is_connected(_edited):
			segment.configuration_changed.disconnect(_edited)

func _claim_parent() -> void:
	if book_managed and get_parent() != null and get_parent().has_method("claim_section"):
		get_parent().claim_section(self)

func get_bg_image() -> Texture2D:
	var current := get_current_segment()
	return current.get_bg_image() if current != null else _initial_bg

func seek_segment(index: int) -> bool:
	_claim_parent()
	if _queued or _segments != get_segments(): _sync()
	if index < 0 or index >= _segments.size(): return false
	stop()
	_previous_entries = []
	return _start_core(index, false)
