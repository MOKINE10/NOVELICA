@tool
class_name NovelicaSegment
extends Control

const CorePlayback = preload("res://Core/Segment/SegmentPlayback.gd")
const SectionModel = preload("res://Core/Section/SectionModel.gd")
const CoreModel = preload("res://Core/Segment/SegmentModel.gd")
const CoreData = preload("res://Runtime/Godot/Book/SegmentCoreData.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const EditorPlayback = preload("res://Runtime/Godot/Book/EditorPlayback.gd")

signal configuration_changed
signal playback_changed
signal block_started(index: int, block_id: String)
signal segment_finished(segment_id: String)
signal playback_failed(message: String)

@export_storage var segment_id: String = Crypto.new().generate_random_bytes(8).hex_encode()
@export var autoplay := false
@export var play_trigger := false
@export var reset_trigger := false

var section_managed := false
var completed := false
var _initial_bg: Texture2D
var _initial_entries: Array = []
var playing := false
var current_index := -1
var elapsed := 0.0
var last_error := ""
var _blocks: Array[Block] = []
var _updating := false
var _sync_queued := false
var _renaming := false
var _names_queued := false
var _core_playback := CorePlayback.new()

func _ready() -> void:
	section_managed = get_parent().has_method("get_current_segment")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not child_order_changed.is_connected(_queue_sync):
		child_order_changed.connect(_queue_sync)
	_sync_blocks()
	if autoplay and not section_managed and not Engine.is_editor_hint():
		call_deferred("play")

func get_blocks() -> Array[Block]:
	var result: Array[Block] = []
	for child in get_children():
		if child is Block:
			result.append(child)
	return result

func get_current_block() -> Block:
	if current_index >= 0 and current_index < _blocks.size() and is_instance_valid(_blocks[current_index]):
		return _blocks[current_index]
	return null

func _queue_sync() -> void:
	if not _sync_queued:
		_sync_queued = true
		call_deferred("_flush_sync")

func _flush_sync() -> void:
	if _sync_queued and is_inside_tree():
		_sync_blocks()

func _queue_names() -> void:
	if not _renaming and not _names_queued:
		_names_queued = true
		call_deferred("_refresh_names")

func _refresh_names() -> void:
	_names_queued = false
	if is_inside_tree():
		_renumber_blocks()
		configuration_changed.emit()

func _renumber_blocks() -> void:
	var blocks := get_blocks()
	_renaming = true
	# Vacate every old name first, so swaps cannot acquire Godot's numeric suffixes.
	for block in blocks:
		block.name = "_BlockRename_%d" % block.get_instance_id()
	for i in blocks.size():
		var desired := "Block%d" % (i + 1)
		# These names belong to Blocks; retain any auxiliary node under a distinct name.
		var occupied := get_node_or_null(NodePath(desired))
		if occupied != null:
			occupied.name = desired + "_Aux"
		blocks[i].name = desired
	_renaming = false

func _sync_blocks() -> void:
	_sync_queued = false
	stop()
	for block in _blocks:
		if is_instance_valid(block):
			if block.renamed.is_connected(_queue_names):
				block.renamed.disconnect(_queue_names)
			if block.configuration_changed.is_connected(_block_edited):
				block.configuration_changed.disconnect(_block_edited)
			block.segment_managed = block.get_parent() == self
			if not block.segment_managed:
				block.process_mode = Node.PROCESS_MODE_INHERIT
				block.set_process(true)
	_blocks = get_blocks()
	_renumber_blocks()
	for block in _blocks:
		block.renamed.connect(_queue_names)
		block.segment_managed = true
		block.configuration_changed.connect(_block_edited)
		block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Parent selection runs after child _ready(). Never preview the first
	# Block of every Segment on load, or steal focus on a hidden edit.
	if not section_managed or (get_parent().is_node_ready() and get_parent().get_current_segment() == self):
		preview_block(0)
	else:
		_core_playback.preview(-1, _blocks.size())
		_sync_playback_state()
		for block in _blocks: block.hide()
	configuration_changed.emit()

func _block_edited() -> void:
	if _updating:
		return
	if playing or completed: stop()
	configuration_changed.emit()

func validate() -> String:
	return CoreModel.validate(CoreData.capture(segment_id, get_blocks()))

func _sync_playback_state() -> void:
	playing = _core_playback.playing
	completed = _core_playback.completed
	current_index = _core_playback.current_index
	elapsed = _core_playback.elapsed

func preceding_entries(block: Block = null) -> Array:
	# A single Block or Segment preview starts from the preceding authored pose.
	var blocks := get_blocks()
	var index := blocks.find(block) if block != null else 0
	if index > 0: return blocks[index - 1].objects
	var section := get_parent()
	if section == null or not section.has_method("get_segments"): return []
	var segments: Array = section.get_segments()
	var counts := segments.map(func(segment): return segment.get_blocks().size())
	var source := SectionModel.preceding_block(counts, segments.find(self))
	if source.segment_index < 0: return []
	return segments[source.segment_index].get_blocks()[source.block_index].objects

func playback_entries() -> Array:
	var current := get_current_block()
	return current.playback_entries() if current != null else _initial_entries

func play(previous_bg: Texture2D = null, previous_entries: Variant = null) -> bool:
	if not EditorPlayback.allow(self, play.bind(previous_bg, previous_entries)): return false
	_claim_parent()
	_initial_bg = previous_bg
	_initial_entries = preceding_entries() if previous_entries == null else previous_entries
	if not is_inside_tree():
		return false
	if _sync_queued or _blocks != get_blocks():
		_sync_blocks()
	stop()
	var success := _core_playback.start(CoreData.capture(segment_id, _blocks))
	last_error = _core_playback.last_error
	_sync_playback_state()
	if not success:
		playback_failed.emit(last_error)
		playback_changed.emit()
		return false
	for block in _blocks:
		block.hide()
		block.set_process(false)
		block.process_mode = Node.PROCESS_MODE_DISABLED
	_drain_core()
	playback_changed.emit()
	return true

func _drain_core() -> void:
	var generation := _core_playback.generation
	while generation == _core_playback.generation:
		var command := _core_playback.next_command()
		_sync_playback_state()
		if command.is_empty(): return
		match command.kind:
			"start_block", "finished":
				var previous: Block = _blocks[command.previous_index] if command.previous_index >= 0 else null
				var previous_bg: Texture2D = previous.get_bg_image() if previous != null else _initial_bg
				if previous != null:
					previous.playing = false
					previous.process_mode = Node.PROCESS_MODE_DISABLED
				if command.kind == "finished":
					# Keep the last display visible, including zero-duration Blocks.
					segment_finished.emit(command.segment_id)
					playback_changed.emit()
					return
				var entries := previous.playback_entries() if previous != null else _initial_entries
				var textures: Array = previous.character_textures() if previous != null else []
				if previous != null: previous.hide()
				var block := get_current_block()
				if block == null:
					stop()
					return
				block.process_mode = Node.PROCESS_MODE_INHERIT
				block.set_process(false)
				block.show()
				_updating = true
				block.play(previous_bg, entries)
				textures.clear()
				_updating = false
				if generation != _core_playback.generation: return
				if not _core_playback.acknowledge(command.token, block.get_playback_duration()):
					stop()
					return
				block_started.emit(command.index, command.block_id)
				if generation != _core_playback.generation: return
				playback_changed.emit()
			"advance_block":
				var block := get_current_block()
				if block == null or not block.playing:
					stop()
					return
				block.advance(command.delta)
				if generation != _core_playback.generation: return
				_core_playback.acknowledge(command.token)
				_sync_playback_state()

func advance(delta: float) -> void:
	if _core_playback.begin_frame(delta):
		_drain_core()

func stop() -> void:
	_core_playback.stop()
	_sync_playback_state()
	for block in _blocks:
		if is_instance_valid(block):
			block.playing = false
			block.set_process(false)
			block.process_mode = Node.PROCESS_MODE_DISABLED
	playback_changed.emit()

func claim_block(block: Block) -> void:
	# Timeline and direct Block.play() select the target without first
	# constructing a preview which playback would immediately replace.
	if _updating: return
	if _sync_queued: _sync_blocks()
	_select_block(_blocks.find(block))
	playback_changed.emit()

func _select_block(index: int) -> void:
	_claim_parent()
	stop()
	_core_playback.preview(index, _blocks.size())
	_sync_playback_state()
	for i in _blocks.size():
		var block := _blocks[i]
		block.visible = i == current_index
		if i == current_index:
			block.process_mode = Node.PROCESS_MODE_INHERIT
			block.set_process(true)

func preview_block(index: int) -> void:
	_select_block(index)
	_updating = true
	var current := get_current_block()
	if current != null:
		current.reset_preview()
	_updating = false
	playback_changed.emit()

func reset_preview() -> void:
	preview_block(0)

func _process(delta: float) -> void:
	if reset_trigger:
		reset_trigger = false
		reset_preview()
	if play_trigger:
		play_trigger = false
		play()
		return
	advance(delta)

func _exit_tree() -> void:
	request_ready()
	_core_playback.stop()
	_sync_playback_state()
	for block in _blocks:
		if is_instance_valid(block) and block.renamed.is_connected(_queue_names):
			block.renamed.disconnect(_queue_names)
		if is_instance_valid(block) and block.configuration_changed.is_connected(_block_edited):
			block.configuration_changed.disconnect(_block_edited)

func _claim_parent() -> void:
	if section_managed and get_parent() != null and get_parent().has_method("claim_segment"):
		get_parent().claim_segment(self)

func get_bg_image() -> Texture2D:
	var current := get_current_block()
	return current.get_bg_image() if current != null else _initial_bg
