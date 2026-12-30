@tool
class_name NovelicaSegment
extends Control

const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
signal game_message(message: String, payload: Dictionary)
@export_storage var on_start: Array = []:
	set(value):
		on_start = Steps.updated(value)
		if is_node_ready(): _block_edited()
@export_storage var on_end: Array = []:
	set(value):
		on_end = Steps.updated(value)
		if is_node_ready(): _block_edited()
## What a Call Segment step may set, as {"id", "name", "type", "value"}. Only for
## the Segments below Functional.
@export_storage var arguments: Array = []:
	set(value):
		arguments = value.duplicate(true)
		if not is_node_ready(): return
		_block_edited()
		# Its texts show the initial values.
		var block := get_current_block()
		if block != null and not block.playing: block.rebuild_preview(false)
# The step which this copy of a Functional Segment plays.
var call_step := {}
var variables := {}
var keep_variables_once := false
var answers := {}
var _plan := {}
var _audio_started := false
var _button: BaseButton
var _input_control: Control
var _input_key := ""
var _input_mode := Node.PROCESS_MODE_INHERIT
var _input_halted := false
var waiting: Dictionary:
	get: return _core_playback.functions.waiting
var next_segment: Dictionary:
	get: return _core_playback.functions.target
var total_elapsed: float:
	get: return _core_playback.total_elapsed

const Variables = preload("res://Core/Interaction/Variables.gd")
const CorePlayback = preload("res://Core/Segment/SegmentPlayback.gd")
const SectionModel = preload("res://Core/Section/SectionModel.gd")
const CoreModel = preload("res://Core/Segment/SegmentModel.gd")
const CoreData = preload("res://Runtime/Godot/Book/SegmentCoreData.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const UniqueIds = preload("res://Runtime/Godot/Book/UniqueIds.gd")

const AudioSession = preload("res://Runtime/Godot/Audio/AudioSession.gd")
const AudioSchedule = preload("res://Runtime/Godot/Audio/AudioSchedule.gd")
var audio_session: AudioSession
var _owns_audio := false
var initial_audio_state := {}

@export_storage var audio_controls: Array = []:
	set(value):
		audio_controls = value.duplicate(true)
		# JSON has one number type. Restore integral channels without rounding bad input.
		for op in audio_controls:
			if op is Dictionary and op.get("channel") is float and is_finite(op.channel) and op.channel == floor(op.channel):
				op.channel = int(op.channel)
		if is_node_ready(): _block_edited()

signal configuration_changed
signal playback_changed
signal block_started(index: int, block_id: String)
signal segment_finished(segment_id: String)
signal playback_failed(message: String)

@export_storage var segment_id: String = Crypto.new().generate_random_bytes(8).hex_encode()
## Auto goes on by itself. Click types each Main Text and waits for the reader.
@export_enum("Auto", "Click") var advance_mode := "Auto":
	set(value):
		advance_mode = value
		if not is_node_ready(): return
		# The shown Block may be typed now, or not any more.
		_block_edited()
@export var autoplay := false
@export var play_trigger := false
@export var reset_trigger := false

@export_group("Seek Bar")
## Starts a chapter here. It lasts until the next Segment with a Chapter.
@export var chapter := ""
## Shown on the seek bar instead of the number.
@export var seek_label := ""
## Auto draws the first Block. Videos and General scenes need an Image.
@export_enum("Auto", "Image", "None") var seek_preview := "Auto":
	set(value):
		seek_preview = value
		notify_property_list_changed()
@export var seek_image: Texture2D

const Calls = preload("res://Runtime/Godot/Book/Calls.gd")
const Cover = preload("res://Runtime/Godot/Book/Cover.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
# Lies above the Blocks: the called Segments and what Fade covers the screen with.
var _stage: Control
var _cover: Cover
var _called: Control
# {call_id: {"stamp", "segment"}}
var _calls := {}
# {"bg", "entries"} after a Function has changed the picture, until the next Block.
var _over := {}
var _arranging := false

const HeldKey = preload("res://Runtime/Godot/Book/HeldKey.gd")
const Wheel = preload("res://Runtime/Godot/UI/Wheel.gd")
var _wheel := Wheel.new()
# The playback whose texts are in the log of the Book.
var _recorded := -1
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

# The parent chooses what is shown on load. Saving that selection only adds noise.
func _validate_property(property: Dictionary) -> void:
	if property.name in ["visible", "process_mode"] and TreeData.section_of(self) != null:
		property.usage &= ~PROPERTY_USAGE_STORAGE
	if property.name == "seek_image" and seek_preview != "Image": property.usage &= ~PROPERTY_USAGE_EDITOR

func _ready() -> void:
	section_managed = TreeData.section_of(self) != null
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
	if _arranging: return
	if audio_session != null and audio_session.changing_players: return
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
	if not section_managed or (TreeData.section_of(self).is_node_ready() and TreeData.section_of(self).get_current_segment() == self):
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
	return CoreModel.validate(CoreData.for_segment(self))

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
	var section := TreeData.section_of(self)
	if section == null or not section.has_method("get_segments"): return []
	var segments: Array = section.preview_sequence(self)
	var counts := segments.map(func(segment): return segment.get_blocks().size())
	var source := SectionModel.preceding_block(counts, segments.find(self))
	if source.segment_index < 0: return []
	return section.screen_before(self).entries

func playback_entries() -> Array:
	if not _over.is_empty(): return _over.entries
	var current := get_current_block()
	return current.playback_entries() if current != null else _initial_entries

func audio_timeline() -> Dictionary:
	var section := TreeData.section_of(self)
	if section != null and section.has_method("plan_for_segment"):
		return section.plan_for_segment(self)
	return AudioSchedule.section_plans([self], null, [], {}, 0)[0]

func play(previous_bg: Texture2D = null, previous_entries: Variant = null,
		session: AudioSession = null, plan: Dictionary = {}, state: Variant = null, from_block := 0) -> bool:
	if Engine.is_editor_hint(): UniqueIds.separate(self)
	_claim_parent()
	_initial_bg = previous_bg
	_leave_calls()
	_over = {}
	_initial_entries = preceding_entries() if previous_entries == null else previous_entries
	if not is_inside_tree():
		return false
	if _sync_queued or _blocks != get_blocks():
		_sync_blocks()
	stop()
	if state != null: variables = state
	else:
		variables = variables.duplicate(true)
		answers = {}
	var definitions := _definitions()
	Variables.start(variables, definitions, state == null and not keep_variables_once)
	keep_variables_once = false
	_core_playback.variables = variables
	_core_playback.variable_types = Variables.types(definitions)
	_core_playback.system_variables = Variables.system(definitions)
	_core_playback.answers = answers
	_core_playback.locals = locals()
	var data := CoreData.for_segment(self)
	if session != null:
		audio_session = session
	elif has_audio() or (section_managed and TreeData.section_of(self).has_audio()):
		plan = audio_timeline()
		audio_session = AudioSession.new(self)
		_owns_audio = true
		if section_managed and previous_entries == null:
			_initial_bg = TreeData.section_of(self).bg_before(self)
	if audio_session != null:
		if plan.is_empty(): plan = AudioSchedule.section_plans([self], _initial_bg, _initial_entries, {}, 0)[0]
		data.audio_plan = plan
		# In the middle, the time of the Block decides which music may stay.
		if from_block == 0:
			if plan.has("function_entry"):
				audio_session.start(plan.function_entry)
			else: audio_session.adopt(_first_plan(plan))
	_core_playback.reading.hurried = HeldKey.hurries()
	var success := _core_playback.start(data, from_block)
	last_error = _core_playback.last_error
	_sync_playback_state()
	if not success:
		_end_audio()
		playback_failed.emit(last_error)
		playback_changed.emit()
		return false
	initial_audio_state = plan.get("initial", {}).duplicate(true)
	_plan = plan
	_audio_started = false
	for block in _blocks:
		block.hide()
		block.set_process(false)
		block.process_mode = Node.PROCESS_MODE_DISABLED
	_drain_core()
	playback_changed.emit()
	return last_error.is_empty()

# Also lists the variables for a Section or Segment played on its own.
func _definitions() -> Array:
	var book := _book()
	return book.variable_definitions if book != null and "variable_definitions" in book else []

# What the text of a Block shows. An edited or stopped Book shows initial values.
func shown_variables() -> Dictionary:
	if playing: return with_locals(variables)
	var book := _book()
	return with_locals(Variables.initial(_definitions()).merged(book.variables if book != null and "variables" in book else {}, true))

func initial_variables() -> Dictionary: return with_locals(Variables.initial(_definitions()))

func with_locals(values: Dictionary) -> Dictionary:
	return values if arguments.is_empty() else values.merged(locals(), true)

# The texts and numbers among the arguments, in the language of the player.
func locals() -> Dictionary:
	var result := {}
	var book := _book() if not arguments.is_empty() else null
	var entries: Dictionary = book.translation_entries() if book != null and not book.settings.language.is_empty() else {}
	for argument in arguments:
		if argument.type not in ["Text", "Number"]: continue
		var value: Variant = Calls.value_of(argument, call_step)
		if argument.type == "Text":
			var key := Calls.text_key(call_step.call_id if call_step.get("arguments", {}).has(argument.id) else segment_id, argument.id)
			value = Localization.text(entries, key, value)
		result[argument.name] = value
	return result

func arguments_problem() -> String:
	var seen := {}
	for argument in arguments:
		if not argument is Dictionary or not argument.get("id") is String or argument.id.is_empty() or not argument.get("name") is String or argument.get("type") not in Calls.TYPES: return "Malformed argument."
		if not (argument.get("value") is float or argument.get("value") is int) if argument.type == "Number" else not argument.get("value") is String: return "Invalid value of argument " + argument.name
		if argument.name.strip_edges().is_empty() or argument.type in ["Text", "Number"] and not Formula.valid_name(argument.name): return "Invalid argument name: " + argument.name
		if seen.has(argument.id) or seen.has("name " + argument.name): return "Duplicate argument: " + argument.name
		seen[argument.id] = true
		seen["name " + argument.name] = true
	return ""

# --- The Functional Segments which are called from here.

# The copy for one step, or null when there is no such Functional Segment.
func called(step: Dictionary) -> Control:
	var book := _book()
	var source: Node = book.functional_segment(step.segment) if book != null and call_step.is_empty() and book.has_method("functional_segment") else null
	if source == null: return null
	var stamp := [source.get_instance_id(), step.duplicate(true)]
	if _calls.has(step.call_id):
		if _calls[step.call_id].stamp == stamp and is_instance_valid(_calls[step.call_id].segment): return _calls[step.call_id].segment
		_forget_call(step.call_id)
	var segment := Calls.make(source, step)
	_raise_stage()
	_stage.add_child(segment)
	segment.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	segment.set_process(false)
	_calls[step.call_id] = {"stamp": stamp, "segment": segment}
	return segment

func called_segments(key := "") -> Array:
	var result := []
	for step in (on_start + on_end if key.is_empty() else get(key)):
		var segment: Control = called(step) if step is Dictionary and step.get("action") == "Call Segment" else null
		if segment != null: result.append(segment)
	return result

func has_audio() -> bool:
	return not audio_controls.is_empty() or called_segments().any(func(segment): return not segment.audio_controls.is_empty())

func _raise_stage() -> void:
	if is_instance_valid(_stage): return
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arranging = true
	add_child(_stage, false, Node.INTERNAL_MODE_BACK)
	_arranging = false
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# A Functional Segment has been edited.
func forget_calls() -> void:
	for id in _calls.keys(): _forget_call(id)

func _forget_call(id: String) -> void:
	var segment: Variant = _calls[id].segment
	_calls.erase(id)
	if not is_instance_valid(segment): return
	if segment == _called: _called = null
	_stage.remove_child(segment)
	segment.queue_free()

func _leave_calls() -> void:
	_called = null
	for id in _calls:
		if is_instance_valid(_calls[id].segment):
			_calls[id].segment.stop()
			_calls[id].segment.hide()
	if is_instance_valid(_cover): _cover.hide()

# What is shown now: this Segment, or the one which it has called.
func shown_segment() -> Control:
	return _called if is_instance_valid(_called) else self

# Whether anything of this Segment has taken the place of what was there before.
func has_shown() -> bool:
	return current_index >= 0 or completed or _calls.values().any(func(item): return is_instance_valid(item.segment) and item.segment.visible and item.segment.has_shown())

# The background and poses which are left when the steps have been played. The
# same rule for playing through and for seeking past them.
func screen_after(key: String, at: Dictionary) -> Dictionary:
	for step in get(key):
		if not step is Dictionary: continue
		if step.get("action") == "Fade": at = {"bg": Cover.target(step, at.bg), "entries": []}
		elif step.get("action") == "Call Segment":
			var segment := called(step)
			if segment != null: at = segment.screen_through(at)
	return at

func screen_through(at: Dictionary) -> Dictionary:
	at = screen_after("on_start", at)
	var blocks := get_blocks()
	if not blocks.is_empty(): at = {"bg": blocks.back().bg_image, "entries": blocks.back().objects}
	return screen_after("on_end", at)

func _screen_now() -> Dictionary:
	return {"bg": get_bg_image(), "entries": playback_entries()}

func _begin_fade(step: Dictionary) -> void:
	_raise_stage()
	if not is_instance_valid(_cover):
		_cover = Cover.new()
		_stage.add_child(_cover)
		_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.move_child(_cover, -1)
	var book := _book()
	var at := _screen_now()
	_over = {"bg": Cover.target(step, at.bg), "entries": []}
	var picture: Texture2D = _over.bg
	if book != null and picture != null and not book.settings.language.is_empty(): picture = book.localized_asset(picture)
	_cover.begin(picture, book.bg_fit if book != null and "bg_fit" in book else "Cover")

func _begin_call(step: Dictionary) -> void:
	var generation := _core_playback.generation
	var segment := called(step)
	if segment == null:
		push_warning("Call Segment cannot find a Functional Segment: " + step.segment)
		return
	_core_playback.functions.hold_screen(true)
	_called = segment
	_stage.move_child(segment, -1)
	segment.show()
	var at := _screen_now()
	var success: bool = segment.play(at.bg, at.entries, audio_session, _plan.get("calls", {}).get(step.call_id, {}), variables)
	if generation != _core_playback.generation: return
	if not success:
		_fail_call()
		return
	_core_playback.return_time(_advance_called(_core_playback.take_time()))

# Returns the time which is left when the called Segment has ended.
func _advance_called(delta: float) -> float:
	var generation := _core_playback.generation
	var segment := _called
	var before: float = segment.total_elapsed
	if segment.playing: segment.advance(delta)
	if generation != _core_playback.generation: return 0.0
	if not segment.last_error.is_empty():
		_fail_call()
		return 0.0
	if segment.current_index >= 0 or segment.completed:
		var block := get_current_block()
		if block != null: block.hide()
		if is_instance_valid(_cover): _cover.hide()
	var used := clampf(segment.total_elapsed - before, 0.0, delta)
	_core_playback.spend(used)
	if not segment.completed: return 0.0
	_over = {"bg": segment.get_bg_image(), "entries": segment.playback_entries()}
	if not segment.next_segment.is_empty(): _core_playback.functions.target = segment.next_segment
	_called = null
	_core_playback.functions.hold_screen(false)
	return delta - used

func _fail_call() -> void:
	var problem: String = _called.last_error
	stop()
	last_error = problem
	playback_failed.emit(problem)

# The plan which sounds first, before this Segment itself if it begins with a call.
func _first_plan(plan: Dictionary) -> Dictionary:
	for step in on_start:
		if step.action == "Call Segment" and plan.get("calls", {}).has(step.call_id): return plan.calls[step.call_id]
	return plan

# The Segment of the story, also for a called one.
func _story_segment() -> Node:
	var node: Node = self
	if not call_step.is_empty():
		node = get_parent()
		while node != null and not node.has_method("called_segments"): node = node.get_parent()
	# Preview With has no caller.
	return node if node != null else self

# The texts which an entry continues, the earliest first. They may have begun in a
# Segment before, as every click has its own.
func continued_texts(block: Block, entry: Resource) -> Array:
	var result := []
	var blocks := get_blocks()
	blocks.resize(maxi(0, blocks.find(block)))
	var section := TreeData.section_of(self)
	var earlier: Variant = null if section != null and section.has_method("segments_before") else []
	while entry.append != "Off":
		if blocks.is_empty() and earlier == null: earlier = section.segments_before(self)
		while blocks.is_empty() and not earlier.is_empty(): blocks = earlier.pop_back().get_blocks()
		if blocks.is_empty(): break
		var before: Block = blocks.pop_back()
		for item in before.objects:
			if item == null or item.kind != "main_text" or item.display_name != entry.display_name: continue
			result.push_front({"block": before, "entry": item})
			entry = item
			break
	return result

func owning_book() -> Node: return _book()

func _book() -> Node:
	var parent := get_parent()
	while parent != null and not parent.has_method("playback_rate"): parent = parent.get_parent()
	return parent

func _drain_core() -> void:
	var generation := _core_playback.generation
	var book := _book()
	while generation == _core_playback.generation:
		# Only the Book prepares voices, so smaller previews keep the authored speed.
		_core_playback.next_rate = book.playback_rate() if book != null and (book.playing or book._driving) else 1.0
		# Only time spent inside this step. A called Segment ticks its own clock.
		var functions := _core_playback.functions
		if audio_session != null and functions.waiting.get("action") in Steps.MUSIC_STOPS:
			functions.music_wait = audio_session.clock.stop_wait(functions.waiting)
		var before := _core_playback.wait_elapsed
		var command := _core_playback.next_command()
		if audio_session != null and _core_playback.wait_elapsed > before:
			audio_session.advance_functions(_core_playback.wait_elapsed - before)
		_sync_playback_state()
		if command.is_empty():
			if is_instance_valid(_cover): _cover.progress(_core_playback.functions.fade_progress())
			_bind_waiting()
			return
		match command.kind:
			"music_stop":
				if audio_session != null:
					audio_session.stop_music(command.step)
					functions.music_wait = audio_session.clock.stop_wait(command.step)
				_core_playback.acknowledge(command.token)
			"fade":
				_begin_fade(command.step)
				_core_playback.acknowledge(command.token)
			"call":
				_begin_call(command.step)
				if generation != _core_playback.generation: return
				_core_playback.acknowledge(command.token)
			"message":
				game_message.emit(command.message, command.payload)
				if generation != _core_playback.generation: return
				var section := TreeData.section_of(_story_segment())
				if section != null: section.send_message(command.message, command.payload)
				if generation != _core_playback.generation: return
				_core_playback.acknowledge(command.token)
			"screen":
				var opener: Variant = book.get("screen_opener") if book != null and (book.playing or book._driving) else null
				if opener is Callable and opener.is_valid():
					var opened: bool = opener.call(command.screen)
					if generation != _core_playback.generation: return
					_core_playback.functions.hold_screen(opened)
				_core_playback.acknowledge(command.token)
			"toast":
				if book != null and book.get_ui_layer() != null: book.get_ui_layer().show_toast(Inline.plain(book.localized_message(command.text), with_locals(variables), book.text_names()), command.toast)
				_core_playback.acknowledge(command.token)
			"reroute":
				var section := TreeData.section_of(_story_segment())
				if section != null: section.reroute(_story_segment())
				if generation != _core_playback.generation: return
				_core_playback.acknowledge(command.token)
			"failed":
				last_error = command.message
				_bind_waiting()
				_end_audio()
				playback_failed.emit(last_error)
				playback_changed.emit()
				return
			"start_block", "finished":
				if audio_session != null and audio_session.clock.rate != _core_playback.rate:
					audio_session.set_rate(_core_playback.rate)
					# A voice starting exactly here must not begin at the previous speed.
					if _audio_started: audio_session.advance_to(elapsed)
				if not _audio_started and audio_session != null:
					if command.kind == "start_block" and command.index > 0: audio_session.enter(_plan, elapsed)
					else: audio_session.start(_plan)
					_audio_started = true
				var previous: Block = _blocks[command.previous_index] if command.previous_index >= 0 else null
				var previous_bg: Texture2D = get_bg_image() if not _over.is_empty() else previous.get_bg_image() if previous != null else _initial_bg
				if previous != null:
					previous.playing = false
					previous.process_mode = Node.PROCESS_MODE_DISABLED
				if command.kind == "finished":
					_bind_waiting()
					# Keep the last display visible, including zero-duration Blocks.
					_end_audio()
					segment_finished.emit(command.segment_id)
					playback_changed.emit()
					return
				var entries: Array = _over.entries if not _over.is_empty() else previous.playback_entries() if previous != null else _initial_entries
				# A bookmark starts here without the Block before.
				if previous != null and entries.is_empty(): entries = previous.objects
				var textures: Array = previous.character_textures() if previous != null else []
				if previous != null: previous.hide()
				var block := get_current_block()
				if block == null:
					stop()
					return
				block.process_mode = Node.PROCESS_MODE_INHERIT
				block.set_process(false)
				block.show()
				_leave_calls()
				_over = {}
				_updating = true
				block.play(previous_bg, entries)
				textures.clear()
				_updating = false
				if generation != _core_playback.generation: return
				var texts := block.begin_reading() if block.reads_by_click() else []
				if not _core_playback.acknowledge(command.token, block.get_playback_duration(), texts, block.settled_time()):
					stop()
					return
				# On Start has set its variables by now, and nothing changes them before the end.
				if book != null and book.has_method("record_texts") and _recorded != generation: book.record_texts(self, command.index)
				_recorded = generation
				_show_reading()
				if book != null and book.has_signal("data_block_started"):
					book.data_block_started.emit(self)
					if generation != _core_playback.generation: return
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
				_show_reading()
				if audio_session != null and _audio_started:
					if command.get("skipped", false): audio_session.skip_to(elapsed, command.get("cut_from", -1.0), command.get("hurried", false))
					else: audio_session.advance_to(elapsed)
					if command.get("held", 0.0) > 0.0: audio_session.hold(command.held)

func close_screen() -> void: _core_playback.functions.hold_screen(false)

func accept_input(button := "") -> bool:
	return playing and not _halted() and _core_playback.functions.accept(button)

# Goes to the end of the Segment, or on to the next one when it is there.
func click() -> bool:
	if _halted() or not _core_playback.click(): return false
	_show_reading()
	return true

# Whether a click ends the videos of the current Block now.
func can_skip_video() -> bool:
	return not _halted() and _core_playback.can_skip()

func skip_video() -> bool:
	return not _halted() and _core_playback.skip()

func waiting_for_click() -> bool:
	return _core_playback.waiting_for_click()

# Whether the next click leaves the window of the text as it is, because more of
# the text follows in it.
func text_goes_on() -> bool:
	if current_index < 0: return false
	var rest := _blocks.slice(current_index + 1)
	var section := TreeData.section_of(self)
	if rest.is_empty() and section != null and section.has_method("segment_after"):
		var next: Node = section.segment_after(self)
		if next != null: rest = next.get_blocks()
	for block in rest:
		if block.has_text(): return block.continues_text()
	return false

# Whether this Segment is being read by clicks.
func reads_by_click() -> bool:
	return _core_playback.reads_by_click()

func _show_reading() -> void:
	var block := get_current_block()
	if block == null or not _core_playback.reading.active(): return
	for i in _core_playback.reading.count(): block.show_reading(i, _core_playback.reading.shown(i))

# The current text changed its language.
func update_reading() -> void:
	if not _core_playback.reading.active(): return
	_core_playback.reading.replace(get_current_block().reading_texts())
	_show_reading()

func current_rate() -> float:
	return _core_playback.rate if playing else 1.0

func _halted() -> bool:
	if Engine.is_editor_hint():
		var ui := _ui_layer()
		if ui != null and ui.preview_paused: return true
	var book := _book()
	return book != null and book.paused

func _input(event: InputEvent) -> void:
	if not playing or waiting.is_empty() or Engine.is_editor_hint(): return
	if waiting.action == "Wait Button" and InputMap.has_action(waiting.button) and event.is_action_pressed(waiting.button):
		# The same press must not also be a click for what comes next.
		if accept_input(waiting.button): get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not playing or Engine.is_editor_hint(): return
	if HeldKey.begins(event): HeldKey.hold(event)
	var turned := _wheel.turned(event) > 0 and not Wheel.is_taken(get_viewport())
	if not (_is_click(event) or HeldKey.begins(event) or turned): return
	if turned and not HeldKey.step(): return
	HeldKey.clicked()
	if read_on(): get_viewport().set_input_as_handled()

# What a click does now. False when it does nothing.
func read_on() -> bool:
	return click() or skip_video() or waiting.get("action") == "Wait Click" and accept_input()

# Touches also arrive as mouse events unless the project turns that off.
func _is_click(event: InputEvent) -> bool:
	if event is InputEventMouseButton: return event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if event is InputEventScreenTouch: return event.pressed and not Input.emulate_mouse_from_touch
	return InputMap.has_action("ui_accept") and event.is_action_pressed("ui_accept")

func _pressed() -> void:
	if is_instance_valid(_button): accept_input(waiting.get("button", ""))

# Resolve only elements inside the UI layer of the Book which owns this Segment.
func _ui_layer() -> CanvasLayer:
	var parent := get_parent()
	while parent != null and not parent.has_method("get_ui_layer"): parent = parent.get_parent()
	return parent.get_ui_layer() if parent != null else null

func _ui_element(path: String) -> Node:
	if _ui_layer() == null: return null
	if path.is_empty() or path.begins_with("/") or ".." in path.split("/"): return null
	return _ui_layer().ui_root.get_node_or_null(NodePath(path))

func input_control() -> Control:
	if waiting.get("action") != "Wait Input": return null
	var control := _ui_element(waiting.input)
	return control as Control if control != null and control.has_signal("submitted") else null

func submit_input(value: Variant) -> bool:
	if not playing or _halted() or not _core_playback.functions.submit(value): return false
	var book := _book()
	var input_path: String = waiting.input
	var variable: String = waiting.variable
	_release_input()
	if book != null and book.has_signal("data_input_submitted") and book.data_input_submitted.has_connections():
		book.data_input_submitted.emit(input_path, variable, value.duplicate(true) if value is Dictionary else value)
	return true

# The input goes back to how it was before this Segment used it.
func _release_input() -> void:
	if not is_instance_valid(_input_control): return
	var layer := _input_control.get_parent()
	while layer != null and not layer.has_method("take_back"): layer = layer.get_parent()
	if layer != null: layer.take_back(_input_control)

# Also stops hold buttons and fades of the input while the Book is paused.
func halt_input(value: bool) -> void:
	# Editor controls do not process game input. process_mode would be saved.
	if Engine.is_editor_hint() or value == _input_halted: return
	_input_halted = value
	if not is_instance_valid(_input_control): return
	if value: _input_mode = _input_control.process_mode
	_input_control.process_mode = Node.PROCESS_MODE_DISABLED if value else _input_mode

func _bind_waiting() -> void:
	_bind_button()
	var next := input_control()
	# The same control may serve two consecutive inputs, so compare the step too.
	var key := _core_playback.functions.input_key() if waiting.get("action") == "Wait Input" else ""
	if next == _input_control and key == _input_key:
		if next != null: next.show_time(_core_playback.functions.time_left())
		return
	if is_instance_valid(_input_control):
		halt_input(false)
		if _input_control.submitted.is_connected(submit_input): _input_control.submitted.disconnect(submit_input)
		_release_input()
	_input_control = next
	_input_key = key
	if next != null:
		next.submitted.connect(submit_input)
		_ui_layer().lend(next)
		next.show_time(_core_playback.functions.time_left())
	elif not key.is_empty():
		push_warning("Wait Input cannot find an input under UI/Root: " + waiting.input)

func _bind_button() -> void:
	var next: BaseButton
	if waiting.get("action") == "Wait Button":
		next = _ui_element(waiting.button) as BaseButton
	if next == _button: return
	if is_instance_valid(_button) and _button.pressed.is_connected(_pressed): _button.pressed.disconnect(_pressed)
	_button = next
	if next != null: next.pressed.connect(_pressed)

func advance(delta: float) -> void:
	if is_instance_valid(_called):
		var generation := _core_playback.generation
		delta = _advance_called(delta)
		_sync_playback_state()
		if generation != _core_playback.generation or is_instance_valid(_called): return
	if playing and not Engine.is_editor_hint():
		if HeldKey.due(): read_on()
		_core_playback.reading.hurried = HeldKey.hurries()
	if is_instance_valid(_input_control): _core_playback.functions.draft = _input_control.value
	if _core_playback.begin_frame(delta):
		_drain_core()

func _end_audio() -> void:
	if _owns_audio and audio_session != null: audio_session.close()
	_owns_audio = false
	audio_session = null

func stop() -> void:
	if is_instance_valid(_called):
		var segment := _called
		_called = null
		segment.stop()
	_end_audio()
	_core_playback.stop()
	halt_input(false)
	_bind_waiting()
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
	_leave_calls()
	_over = {}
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
	_end_audio()
	request_ready()
	_core_playback.stop()
	_bind_waiting()
	_sync_playback_state()
	for block in _blocks:
		if is_instance_valid(block) and block.renamed.is_connected(_queue_names):
			block.renamed.disconnect(_queue_names)
		if is_instance_valid(block) and block.configuration_changed.is_connected(_block_edited):
			block.configuration_changed.disconnect(_block_edited)

func _claim_parent() -> void:
	var section := TreeData.section_of(self)
	if section_managed and section != null: section.claim_segment(self)

func get_bg_image() -> Texture2D:
	if not _over.is_empty(): return _over.bg
	var current := get_current_block()
	return current.get_bg_image() if current != null else _initial_bg
