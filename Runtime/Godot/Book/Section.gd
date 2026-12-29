@tool
class_name NovelicaSection
extends Control

const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
const Routes = preload("res://Core/Interaction/Routes.gd")
var routes := Routes.new()
const Variables = preload("res://Core/Interaction/Variables.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
var variables := {}
var keep_variables_once := false
var answers := {}
var _authored: Array[Segment] = []
var pending_jump := {}
signal game_message(message: String, payload: Dictionary)

const CorePlayback = preload("res://Core/Section/SectionPlayback.gd")
const CoreModel = preload("res://Core/Section/SectionModel.gd")
const CoreData = preload("res://Runtime/Godot/Book/SectionCoreData.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const UniqueIds = preload("res://Runtime/Godot/Book/UniqueIds.gd")
const AudioSession = preload("res://Runtime/Godot/Audio/AudioSession.gd")
const AudioSchedule = preload("res://Runtime/Godot/Audio/AudioSchedule.gd")
var audio_session: AudioSession
var _owns_audio := false
var _audio_plans := []
var _entry_audio := {}
var _entry_serial := 0
var _entry_poses := []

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
@export var play_trigger := false
@export var reset_trigger := false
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
var _held: Segment
var _behind: CanvasItem
# The Block which was shown before this Section, by its ID.
var entry_block := ""
var _from_block := 0
var _continuing := false

func send_message(message: String, payload: Dictionary) -> void:
	game_message.emit(message, payload)
	if book_managed and playing: get_parent().game_message.emit(message, payload)

func reset_routes() -> void:
	routes = Routes.new()
	routes.build(TreeData.capture(self).events)

# An input was answered differently after a rewind.
func reroute(segment: Segment) -> void:
	if not playing: return
	routes.forget_after(_authored.find(segment))
	_update_path()
	if book_managed: get_parent().reroute(self)

func _update_path() -> void:
	_segments = path_segments()
	_core_playback.update_path(CoreData.capture(section_id, _segments).segments, routes.frontier >= 0, routes.gaps)
	_refresh_audio()
	playback_changed.emit()

func waiting_for_route() -> bool:
	return _core_playback.waiting_for_route()

func seek_count() -> int:
	return routes.length

func path_segments() -> Array[Segment]:
	var result: Array[Segment] = []
	for index in routes.prefix: result.append(_authored[index])
	return result

func route_error() -> String:
	var check := Routes.new()
	check.build(TreeData.capture(self).events, false)
	return check.error

func _preview_path(segment: Node) -> Dictionary:
	var tree := TreeData.capture(self)
	var layout := Routes.new()
	layout.build(tree.events, false)
	var index: int = tree.segments.find(segment)
	if index < 0 or not layout.error.is_empty(): return {"segments": [segment], "reset": false}
	var where := layout.reveal(index)
	var result := []
	for i in range(layout.head(where), where + 1): result.append(tree.segments[layout.prefix[i]])
	return {"segments": result, "reset": layout.after_join(where)}

func preview_sequence(segment: Node) -> Array:
	return _preview_path(segment).segments

# What came before a Segment and is still on the screen: on the way which the story
# took, or in the editor on the usual one.
func segments_before(segment: Node) -> Array:
	if not (playing or _driving): return preview_sequence(segment).slice(0, -1)
	var index := _segments.find(segment)
	var first := index
	while first > 0 and not routes.resets.has(first): first -= 1
	return _segments.slice(first, index) if index > 0 else []

# Null at the end, and where a choice is still open.
func segment_after(segment: Node) -> Node:
	var index := _segments.find(segment)
	return _segments[index + 1] if index >= 0 and index + 1 < _segments.size() and not routes.resets.has(index + 1) else null

# The parent chooses what is shown on load. Saving that selection only adds noise.
func _validate_property(property: Dictionary) -> void:
	if property.name in ["visible", "process_mode"] and get_parent() != null and get_parent().has_method("get_current_section"):
		property.usage &= ~PROPERTY_USAGE_STORAGE

func _ready() -> void:
	book_managed = get_parent().has_method("get_current_section")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not child_order_changed.is_connected(_queue_sync):
		child_order_changed.connect(_queue_sync)
	_sync()
	if autoplay and not book_managed and not Engine.is_editor_hint(): call_deferred("play")

func get_segments() -> Array[Segment]:
	var result: Array[Segment] = []
	result.assign(TreeData.capture(self).segments)
	return result

func get_current_segment() -> Segment:
	if current_index >= 0 and current_index < _segments.size() and is_instance_valid(_segments[current_index]):
		return _segments[current_index]
	return null

# The Segment whose Blocks are on the screen: the current one, or what it calls.
func get_shown_segment() -> Segment:
	var current := get_current_segment()
	return current.shown_segment() if current != null else null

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
	for segment in _authored:
		if is_instance_valid(segment):
			if segment.configuration_changed.is_connected(_edited): segment.configuration_changed.disconnect(_edited)
			segment.section_managed = TreeData.section_of(segment) == self
			if not segment.section_managed:
				segment.process_mode = Node.PROCESS_MODE_INHERIT
				segment.set_process(true)
	_renumber()
	_authored = get_segments()
	_segments = _authored
	reset_routes()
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

func _renumber() -> void: TreeData.renumber(self)

func _edited() -> void:
	if _driving: return
	if playing or completed: stop()
	configuration_changed.emit()

func claim_segment(segment: Control) -> void:
	if _driving: return
	_claim_parent()
	stop()
	_segments = _authored
	_core_playback.select_preview(_segments.find(segment), _segments.size(), false)
	_sync_playback_state()
	for child in _segments:
		child.visible = child == segment
	segment.process_mode = Node.PROCESS_MODE_INHERIT
	segment.set_process(true)

func validate() -> String:
	var problem := route_error()
	if not problem.is_empty(): return problem
	return CoreModel.validate(CoreData.capture(section_id, get_segments()))

func _sync_playback_state() -> void:
	playing = _core_playback.playing
	completed = _core_playback.completed
	current_index = _core_playback.current_index
	elapsed = _core_playback.elapsed

# This Segment and its neighbours, nearest first. A choice may lead to any Route.
func nearby_segments() -> Array[Segment]:
	var order: Array[Segment] = []
	var current := get_current_segment()
	var frontier := [_authored.find(current)] if current != null else [0] if not _authored.is_empty() else []
	for step in 3:
		var next := []
		for index in frontier:
			if index < 0 or order.has(_authored[index]): continue
			order.append(_authored[index])
			next.append_array(routes.following(index))
		frontier = next
	if current_index > 0 and not order.has(_segments[current_index - 1]): order.append(_segments[current_index - 1])
	return order

func has_audio() -> bool:
	for segment in get_segments():
		if segment.has_audio(): return true
	return not _entry_audio.is_empty()

func bg_before(segment: Node) -> Texture2D:
	return screen_before(segment).bg

# The background and poses which the Segments before leave, by their settings.
func screen_before(segment: Node) -> Dictionary:
	var path := _preview_path(segment)
	var at := {"bg": null if path.reset else _initial_bg, "entries": []}
	for item in path.segments:
		if item == segment: break
		at = item.screen_through(at)
	return at

func plan_for_segment(segment: Node) -> Dictionary:
	var path := _preview_path(segment)
	var segments: Array = path.segments
	var index := segments.find(segment)
	if index < 0: return {}
	if path.reset: return AudioSchedule.section_plans(segments, null, [], {}, 0).back()
	if not has_audio():
		var at := screen_before(segment)
		return AudioSchedule.section_plans([segment], at.bg, at.entries, {}, 0)[0]
	return AudioSchedule.section_plans(segments.slice(0, index + 1), _initial_bg, _entry_poses, _entry_audio, _entry_serial).back()

func _start_core(index: int, report_errors: bool, session: AudioSession = null, follow := true) -> bool:
	_segments = path_segments()
	var data := CoreData.capture(section_id, _segments)
	data.head = routes.head(index)
	if routes.events.size() > _authored.size(): data.groups = true
	data.route_error = routes.error
	var success := _core_playback.start(data, index)
	last_error = _core_playback.last_error
	_sync_playback_state()
	if not success:
		if report_errors:
			playback_failed.emit(last_error)
			playback_changed.emit()
		return false
	_core_playback.update_path(data.segments, routes.frontier >= 0, routes.gaps)
	if session != null or has_audio():
		audio_session = session if session != null else AudioSession.new(self)
		_owns_audio = session == null
	_refresh_audio()
	for segment in _authored: segment.hide()
	if follow: _drain_core()
	else: _dispatch()
	return last_error.is_empty()

func _refresh_audio() -> void:
	_audio_plans.clear()
	if audio_session == null: return
	_audio_plans = AudioSchedule.section_plans(_segments, _initial_bg, _entry_poses, _entry_audio, _entry_serial, routes.resets)
	for i in _segments.size():
		_segments[i].initial_audio_state = _audio_plans[i].initial.duplicate(true)

func playback_entries() -> Array:
	var current := get_current_segment()
	return current.playback_entries() if current != null else _previous_entries

func play(previous_bg: Texture2D = null, previous_entries: Array = [], session: AudioSession = null) -> bool:
	if Engine.is_editor_hint(): UniqueIds.separate(self)
	_claim_parent()
	_initial_bg = previous_bg
	_previous_entries = previous_entries
	if not is_inside_tree(): return false
	if _queued or _authored != get_segments(): _sync()
	stop()
	if book_managed and get_parent()._driving:
		variables = get_parent().variables
		answers = get_parent().answers
	else:
		reset_routes()
		answers = {}
		variables = variables.duplicate(true)
		if book_managed and "variable_definitions" in get_parent(): Variables.start(variables, get_parent().variable_definitions, not keep_variables_once)
		keep_variables_once = false
	var problem := validate()
	if not problem.is_empty():
		_fail(problem)
		return false
	_entry_poses = previous_entries
	_entry_audio = session.clock.persistent_tracks() if session != null else {}
	_entry_serial = session.clock.serial if session != null else 0
	return _start_core(0, true, session)

func capture_entry() -> Dictionary:
	return {"block": entry_block, "audio": _entry_audio, "serial": _entry_serial}

# source: the Block of capture_entry(), or null when it is gone.
func restore_entry(entry: Dictionary, source: Node) -> void:
	clear_entry()
	_entry_audio = entry.audio
	_entry_serial = entry.serial
	if source == null: return
	entry_block = source.block_id
	var at := {"bg": source.bg_image, "entries": source.objects}
	# What its Segment did after that Block belongs to the entry as well.
	var segment := source.get_parent()
	if segment.has_method("screen_after"): at = segment.screen_after("on_end", at)
	_entry_poses = at.entries
	_continuing = true
	_initial_bg = at.bg

func clear_entry() -> void:
	entry_block = ""
	_entry_audio = {}
	_entry_serial = 0
	_entry_poses = []
	_initial_bg = null
	_previous_entries = []

func _drain_core() -> void:
	_dispatch()
	if book_managed and (get_parent().playing or get_parent()._driving): return
	var visited := {}
	while not pending_jump.is_empty() and playing:
		var target: String = pending_jump.id
		if visited.has(target):
			_fail("Segment jump cycle without elapsed time.")
			return
		visited[target] = true
		var index := routes.reveal(pending_jump.segment)
		Steps.repeat_results(answers, true)
		stop()
		_previous_entries = _entry_poses
		if not _start_core(index, true, null, false): return

func _exit_destination(op: Dictionary) -> Dictionary:
	if op.is_empty(): return {}
	var priority: bool = op.get("jump_priority", false)
	for target in [op.segment_id, op.get("fallback", "")]:
		if target.is_empty(): continue
		if book_managed and (get_parent().playing or get_parent()._driving):
			var location: Dictionary = get_parent().resolve_jump(target, priority)
			if not location.is_empty(): return location
		else:
			var index := _authored.map(func(s): return s.segment_id).find(target)
			if routes.reveal(index, priority, true) >= 0: return {"segment": index, "id": target}
	return {}

func fading_out() -> bool:
	return _core_playback.fading_out()

func _dispatch() -> void:
	var generation := _core_playback.generation
	while generation == _core_playback.generation:
		var command := _core_playback.next_command()
		_sync_playback_state()
		if command.is_empty(): return
		match command.kind:
			"end_segment":
				var destination := _exit_destination(command.operation)
				var target: int = destination.get("segment", -1)
				if not destination.get("same_section", true):
					target = -1
				var fades := routes.exit_fades(current_index, not destination.is_empty(), target)
				var duration := 0.0
				if audio_session != null and not fades.is_empty():
					duration = audio_session.begin_exit(fades)
				_core_playback.begin_exit(duration, destination)
			"advance_exit":
				audio_session.advance_to(command.time)
			"jump":
				pending_jump = command.destination
				return
			"open_group":
				if not routes.open(variables, command.get("at", -1)):
					_core_playback.wait_for_route()
					return
				_update_path()
			"start_segment", "finished":
				var previous: Segment = _segments[command.previous_index] if command.previous_index >= 0 else null
				if command.kind == "start_segment" and not command.inherit_previous:
					var source: Dictionary = command.background_source
					_bg = null if routes.after_join(command.index) else _initial_bg
					if routes.after_join(command.index): _previous_entries = []
					var at := {"bg": _bg, "entries": _previous_entries}
					for i in range(maxi(source.segment_index, routes.head(command.index)), command.index): at = _segments[i].screen_through(at)
					_bg = at.bg
					_previous_entries = at.entries
				elif previous != null:
					_bg = previous.get_bg_image()
					_previous_entries = previous.playback_entries()
				if previous != null: previous.process_mode = Node.PROCESS_MODE_DISABLED
				if command.kind == "finished":
					_end_audio()
					section_finished.emit(command.section_id)
					playback_changed.emit()
					return
				if routes.resets.has(command.index):
					_bg = null
					_previous_entries = []
					# After a move the plan decides which music may stay.
					if audio_session != null and not audio_session.is_carrying(): audio_session.close()
					if book_managed: get_parent().get_ui_layer().reset_state()
					if generation != _core_playback.generation: return
				var last_block := previous.get_current_block() if previous != null else null
				var textures: Array = last_block.character_textures() if last_block != null else []
				var segment := get_current_segment()
				if segment == null:
					stop()
					return
				if previous != null:
					if not segment.on_start.is_empty() and not routes.resets.has(command.index):
						_held = previous
						_put_behind(previous, segment)
					else: previous.hide()
				segment.show()
				segment.process_mode = Node.PROCESS_MODE_INHERIT
				segment.set_process(false)
				_driving = true
				var plan: Dictionary = _audio_plans[command.index] if not _audio_plans.is_empty() else {}
				segment.answers = answers
				var from_block := _from_block
				_from_block = 0
				if book_managed and (get_parent().playing or get_parent()._driving): get_parent().checkpoint(segment, from_block)
				var success := segment.play(_bg, _previous_entries, audio_session, plan, variables, from_block)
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
				if segment.has_shown(): _release_held()
				_core_playback.acknowledge_start(command.token)
				if book_managed: get_parent().prepare_voices()
				segment_started.emit(command.index, command.segment_id)
				if generation != _core_playback.generation: return
				playback_changed.emit()
			"advance_segment":
				var segment := get_current_segment()
				if segment == null:
					stop()
					return
				var before := segment.total_elapsed
				segment.advance(command.delta)
				if generation != _core_playback.generation: return
				if segment.has_shown(): _release_held()
				if segment.completed: _core_playback.jump_target = segment.next_segment
				if not segment.last_error.is_empty():
					_fail(segment.last_error)
					return
				_core_playback.acknowledge_advance(command.token, maxf(0.0, segment.total_elapsed - before), segment.playing, segment.completed)
				_sync_playback_state()
			"stopped":
				_stop_children()
				playback_changed.emit()
				return

func advance(delta: float) -> void:
	if _core_playback.begin_frame(delta): _drain_core()

func _fail(reason: String) -> void:
	stop()
	last_error = reason
	playback_failed.emit(last_error)
	playback_changed.emit()

func stop() -> void:
	pending_jump = {}
	_from_block = 0
	_core_playback.stop()
	_sync_playback_state()
	_stop_children()
	playback_changed.emit()

func _end_audio() -> void:
	if _owns_audio and audio_session != null: audio_session.close()
	_owns_audio = false
	audio_session = null

# After a jump back the Segment which is still shown comes later in the tree, and
# would hide what the Functions of the new one show.
func _put_behind(shown: Node, segment: Node) -> void:
	if not shown.is_greater_than(segment): return
	while shown.get_parent() != self and not shown.get_parent().is_ancestor_of(segment): shown = shown.get_parent()
	_behind = shown
	RenderingServer.canvas_item_set_draw_index(shown.get_canvas_item(), -1)

func _release_held() -> void:
	if is_instance_valid(_behind): RenderingServer.canvas_item_set_draw_index(_behind.get_canvas_item(), _behind.get_index())
	_behind = null
	if is_instance_valid(_held): _held.hide()
	_held = null

func _stop_children() -> void:
	_release_held()
	_end_audio()
	_driving = true
	for segment in _authored:
		if is_instance_valid(segment):
			segment.stop()
			segment.set_process(false)
			segment.process_mode = Node.PROCESS_MODE_DISABLED
	_driving = false

func preview_segment(index: int) -> void:
	_claim_parent()
	stop()
	_segments = _authored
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
	if not book_managed or not get_parent()._driving: reset_routes()
	preview_segment(0)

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
	_end_audio()
	request_ready()
	_core_playback.stop()
	_sync_playback_state()
	for segment in _authored:
		if is_instance_valid(segment) and segment.configuration_changed.is_connected(_edited):
			segment.configuration_changed.disconnect(_edited)

func _claim_parent() -> void:
	if book_managed and get_parent() != null and get_parent().has_method("claim_section"):
		get_parent().claim_section(self)

func get_bg_image() -> Texture2D:
	var current := get_current_segment()
	return current.get_bg_image() if current != null else _initial_bg

func seek_segment(index: int, session: AudioSession = null, block := 0) -> bool:
	if not book_managed or not get_parent()._driving: index = routes.at_position(index)
	if not routes.can_seek(index): return false
	_claim_parent()
	if _queued or _authored != get_segments(): _sync()
	if not routes.can_seek(index): return false
	stop()
	if not book_managed or not get_parent()._driving: Steps.repeat_results(answers, false)
	_previous_entries = _entry_poses if session != null or has_audio() or _continuing else []
	_continuing = false
	_from_block = block
	return _start_core(index, false, session)
