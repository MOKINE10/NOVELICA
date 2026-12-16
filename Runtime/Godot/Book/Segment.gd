@tool
class_name NovelicaSegment
extends Control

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
# Changes to the playback generation cancel reentrant advancement from signal handlers.
var _generation := 0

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
		current_index = -1
		for block in _blocks: block.hide()
	configuration_changed.emit()

func _block_edited() -> void:
	if _updating:
		return
	if playing or completed: stop()
	configuration_changed.emit()

func validate() -> String:
	if segment_id.strip_edges().is_empty():
		return "Segment ID is empty."
	var ids := {}
	for block in get_blocks():
		if block.block_id.strip_edges().is_empty() or ids.has(block.block_id):
			return "Block ID is empty or duplicated: %s" % block.block_id
		ids[block.block_id] = true
		var labels := {}
		var layers := {}
		for entry in block.objects:
			if entry == null:
				return "Block %s contains an empty object entry." % block.block_id
			if entry.display_name.strip_edges().is_empty() or labels.has(entry.display_name):
				return "Block %s: object labels must be nonempty and unique." % block.block_id
			labels[entry.display_name] = true
			if entry.layer < 0 or layers.has(entry.layer):
				return "Block %s: Layers must be nonnegative and unique." % block.block_id
			layers[entry.layer] = true
	return ""

func preceding_entries(block: Block = null) -> Array:
	# A single Block or Segment preview starts from the preceding authored pose.
	var blocks := get_blocks()
	var index := blocks.find(block) if block != null else 0
	if index > 0: return blocks[index - 1].objects
	var section := get_parent()
	if section == null or not section.has_method("get_segments"): return []
	var segments: Array = section.get_segments()
	for i in range(segments.find(self) - 1, -1, -1):
		blocks = segments[i].get_blocks()
		if not blocks.is_empty(): return blocks.back().objects
	return []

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
	last_error = validate()
	if not last_error.is_empty():
		playback_failed.emit(last_error)
		playback_changed.emit()
		return false
	_generation += 1
	var generation := _generation
	elapsed = 0.0
	current_index = -1
	playing = true
	for block in _blocks:
		block.hide()
		block.set_process(false)
		block.process_mode = Node.PROCESS_MODE_DISABLED
	_start_next_block()
	if generation == _generation:
		advance(0.0)
	playback_changed.emit()
	return true

func _start_next_block() -> void:
	var previous := get_current_block()
	var previous_bg: Texture2D = previous.get_bg_image() if previous != null else _initial_bg
	if previous != null:
		previous.playing = false
		previous.process_mode = Node.PROCESS_MODE_DISABLED
	if current_index + 1 >= _blocks.size():
		playing = false
		# Keep the final image; completion is a notification for the future Book runner.
		completed = true
		segment_finished.emit(segment_id)
		playback_changed.emit()
		return
	var entries := previous.playback_entries() if previous != null else _initial_entries
	var textures: Array = previous.character_textures() if previous != null else []
	if previous != null:
		previous.hide()
	current_index += 1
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
	block_started.emit(current_index, block.block_id)
	playback_changed.emit()

func advance(delta: float) -> void:
	if not playing or not is_finite(delta) or delta < 0.0:
		return
	var remaining := delta
	var generation := _generation
	# Each iteration consumes one Block at most. Zero-duration Blocks cannot loop forever.
	while playing and generation == _generation:
		var block := get_current_block()
		if block == null or not block.playing:
			stop()
			return
		var until_end := maxf(0.0, block.get_playback_duration() - block.elapsed)
		var reaches_end := remaining + 0.000000001 >= until_end
		var step := until_end if reaches_end else remaining
		block.advance(step)
		if generation != _generation:
			return
		elapsed += step
		remaining = maxf(0.0, remaining - step)
		if not reaches_end:
			return
		_start_next_block()

func stop() -> void:
	completed = false
	_generation += 1
	playing = false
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
	elapsed = 0.0
	current_index = index if index >= 0 and index < _blocks.size() else -1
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
	_generation += 1
	playing = false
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
