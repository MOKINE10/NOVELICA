@tool
class_name NovelicaSection
extends Control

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
var _generation := 0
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
		current_index = -1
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
	current_index = _segments.find(segment)
	for child in _segments:
		child.visible = child == segment
	segment.process_mode = Node.PROCESS_MODE_INHERIT
	segment.set_process(true)

func validate() -> String:
	var ids := {}
	var block_ids := {}
	for segment in get_segments():
		if ids.has(segment.segment_id): return "Duplicate Segment ID: " + segment.segment_id
		ids[segment.segment_id] = true
		var error := segment.validate()
		if not error.is_empty(): return error
		for block in segment.get_blocks():
			if block_ids.has(block.block_id): return "Duplicate Block ID: " + block.block_id
			block_ids[block.block_id] = true
	return ""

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
	last_error = validate()
	if not last_error.is_empty():
		playback_failed.emit(last_error)
		playback_changed.emit()
		return false
	elapsed = 0.0
	current_index = -1
	_bg = _initial_bg
	playing = true
	for segment in _segments:
		segment.hide()
	_start_next()
	advance(0.0)
	return true

func _start_next(use_previous_bg := true) -> void:
	var previous := get_current_segment()
	if previous != null:
		if use_previous_bg:
			_bg = previous.get_bg_image()
			_previous_entries = previous.playback_entries()
		previous.process_mode = Node.PROCESS_MODE_DISABLED
	if current_index + 1 >= _segments.size():
		playing = false
		completed = true
		section_finished.emit(section_id)
		playback_changed.emit()
		return
	var last_block := previous.get_current_block() if previous != null else null
	var textures: Array = last_block.character_textures() if last_block != null else []
	if previous != null: previous.hide()
	current_index += 1
	var segment := get_current_segment()
	segment.show()
	segment.process_mode = Node.PROCESS_MODE_INHERIT
	segment.set_process(false)
	_driving = true
	var success := segment.play(_bg, _previous_entries)
	textures.clear()
	_driving = false
	if not success:
		last_error = segment.last_error
		stop()
		playback_failed.emit(last_error)
		return
	segment_started.emit(current_index, segment.segment_id)
	playback_changed.emit()

func advance(delta: float) -> void:
	if not playing or not is_finite(delta) or delta < 0.0: return
	var remaining := delta
	var generation := _generation
	while playing and generation == _generation:
		var segment := get_current_segment()
		if segment == null:
			stop()
			return
		var before := segment.elapsed
		segment.advance(remaining)
		if generation != _generation: return
		var consumed := maxf(0.0, segment.elapsed - before)
		elapsed += consumed
		remaining = maxf(0.0, remaining - consumed)
		if segment.playing: return
		if not segment.completed:
			stop()
			return
		if not auto_advance: return
		_start_next()

func next_segment() -> void:
	var segment := get_current_segment()
	if playing and segment != null and segment.completed:
		_start_next()
		advance(0.0)

func stop() -> void:
	_generation += 1
	playing = false
	completed = false
	_driving = true
	for segment in _segments:
		if is_instance_valid(segment):
			segment.stop()
			segment.set_process(false)
			segment.process_mode = Node.PROCESS_MODE_DISABLED
	_driving = false
	playback_changed.emit()

func preview_segment(index: int) -> void:
	_claim_parent()
	stop()
	elapsed = 0.0
	current_index = index if index >= 0 and index < _segments.size() else -1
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
	_generation += 1
	playing = false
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
	last_error=validate()
	if not last_error.is_empty(): return false
	_bg=_initial_bg
	_previous_entries = []
	for i in index:
		for block in _segments[i].get_blocks():
			_bg = block.bg_image
			_previous_entries = block.objects
	elapsed=0.0
	current_index=index-1
	playing=true
	for segment in _segments: segment.hide()
	_start_next(false)
	advance(0.0)
	return true
