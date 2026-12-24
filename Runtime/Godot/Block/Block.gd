@tool
class_name NovelicaBlock
extends Control

const UiControl = preload("res://Runtime/Godot/UI/UiControl.gd")
const EditorPlayback = preload("res://Runtime/Godot/Book/EditorPlayback.gd")
const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
const CorePlayback = preload("res://Core/Block/BlockPlayback.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Transition = preload("res://Runtime/Godot/Block/CharacterTransition.gd")
const Timing = preload("res://Runtime/Godot/Block/BlockTiming.gd")
const ObjScene = preload("res://Runtime/Godot/Obj/NodeObj.tscn")
const Bg = preload("res://Runtime/Godot/Block/Bg.gd")
const VideoDisplay = preload("res://Runtime/Godot/Display/VideoDisplay.gd")
const TextureScene = preload("res://Runtime/Godot/Display/TextureDisplay.tscn")
const DialogueText = preload("res://Runtime/Godot/Display/DialogueText.gd")
const CharacterScene = preload("res://Runtime/Godot/Obj/NodeObjFg.tscn")
const MainText = preload("res://Runtime/Godot/Display/MainTextDisplay.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const MainTextObj = preload("res://Runtime/Godot/Block/MainTextObj.gd")
const Catalog = preload("res://Core/Assets/CharacterCatalog.gd")
const CharacterDatabase = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")

signal configuration_changed
signal playback_changed
signal preview_ended
signal object_started(index: int, offset_seconds: float)
signal inspector_order_changed

@export_storage var block_id: String = Crypto.new().generate_random_bytes(8).hex_encode()

@export var objects: Array[Entry] = []:
	set(value):
		var display_order := inspector_order_for_objects(value)
		objects = value
		inspector_order = display_order
		_refresh_connections()
		_queue_rebuild()

## Editor presentation only. Never changes the object array or same-layer draw order.
@export_storage var inspector_order := PackedInt32Array():
	set(value):
		inspector_order = value
		inspector_order_changed.emit()

func get_inspector_order() -> PackedInt32Array:
	return _normalize_inspector_order(inspector_order, objects.size())

func _normalize_inspector_order(order: PackedInt32Array, count: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	for index in order:
		if index >= 0 and index < count and not result.has(index):
			result.append(index)
	for index in count:
		if not result.has(index):
			result.append(index)
	return result

func inspector_order_for_objects(value: Array[Entry]) -> PackedInt32Array:
	# Resource identity preserves display positions when an object is added or removed.
	# An empty old array also covers scene loading before objects are deserialized.
	if objects.is_empty():
		return _normalize_inspector_order(inspector_order, value.size())
	var result := PackedInt32Array()
	for old_index in get_inspector_order():
		for new_index in value.size():
			if value[new_index] == objects[old_index] and not result.has(new_index):
				result.append(new_index)
				break
	return _normalize_inspector_order(result, value.size())

@export_group("Bg")
@export var bg_image: Texture2D:
	set(value):
		bg_image = value
		_queue_rebuild()
@export var bg_mask: Texture2D:
	set(value):
		bg_mask = value
		_queue_rebuild()
@export_enum("Luminance", "Alpha") var bg_mask_channel := 0:
	set(value):
		bg_mask_channel = value
		_queue_rebuild()
@export_range(0, 10, 0.1, "or_greater") var bg_duration := 1.0:
	set(value):
		bg_duration = maxf(0.0, value) if is_finite(value) else 0.0
		_queue_rebuild()
@export_range(0.001, 0.5, 0.001) var bg_softness := 0.05:
	set(value):
		bg_softness = clampf(value, 0.001, 0.5)
		_queue_rebuild()

@export_group("UI Controls")
@export var ui_controls: Array[UiControl] = []:
	set(value):
		ui_controls=value
		_refresh_connections()
		_queue_rebuild()

@export_group("Playback")
## Hold the final state after all effects have finished.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:s") var wait := 0.0:
	set(value):
		wait = CorePlayback.normalized_wait(value)
		_queue_rebuild()
@export var autoplay := false
@export var play_trigger := false
@export var reset_trigger := false

var _ui_layer: Node
var _ui_tokens := {}
var _core_playback: CorePlayback
var elapsed := 0.0
var playing := false:
	set(value):
		playing = value
		if not playing: pause_videos(true)
# Segment owns the clock while running; standalone Block playback stays unchanged.
var segment_managed := false
var _timing: Timing
var _queued := false
var _connections: Array[Resource] = []
var _bg: ColorRect
var _object_root: Control
var _instances: Array[Control] = []
var _snapshots: Array[Entry] = []
var _character_database: Resource
var _transitions := {}

func _set(property: StringName, value: Variant) -> bool:
	# Read old saved scenes without exporting or re-saving the retired properties.
	const LEGACY_BG := {
		"background_image": "bg_image", "background_mask": "bg_mask",
		"background_mask_channel": "bg_mask_channel", "background_duration": "bg_duration",
		"background_softness": "bg_softness"
	}
	if LEGACY_BG.has(property):
		set(LEGACY_BG[property], value)
		return true
	if property == "background_from" or property == "bg_from":
		return true
	return false

# The parent chooses what is shown on load. Saving that selection only adds noise.
func _validate_property(property: Dictionary) -> void:
	if property.name in ["visible", "process_mode"] and get_parent() != null and get_parent().has_method("get_current_block"):
		property.usage &= ~PROPERTY_USAGE_STORAGE

func _ready() -> void:
	# Also covers a Block inserted into a Segment that's already in the tree.
	segment_managed = get_parent().has_method("get_current_block")
	_character_database = CharacterDatabase.for_node(self)
	if _character_database != null:
		_character_database.changed.connect(_queue_rebuild)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh_connections()
	if not resized.is_connected(_resize_objects):
		resized.connect(_resize_objects)
	if not visibility_changed.is_connected(_visibility_changed):
		visibility_changed.connect(_visibility_changed)
		tree_exited.connect(_release_display)
	if not segment_managed and is_visible_in_tree():
		rebuild_preview()
	if autoplay and not segment_managed and not Engine.is_editor_hint():
		call_deferred("play")

func _refresh_connections() -> void:
	for entry in _connections:
		if is_instance_valid(entry) and entry.changed.is_connected(_queue_rebuild):
			entry.changed.disconnect(_queue_rebuild)
	_connections.clear()
	for entry in objects + ui_controls:
		if entry != null and not _connections.has(entry):
			_connections.append(entry)
			entry.changed.connect(_queue_rebuild)

func _queue_rebuild() -> void:
	if not is_inside_tree() or _queued:
		return
	_queued = true
	call_deferred("_flush_rebuild")

func _flush_rebuild() -> void:
	if not _queued or not is_inside_tree():
		return
	rebuild_preview()

func _is_display_target() -> bool:
	return is_visible_in_tree() and (not segment_managed or get_parent().get_current_block() == self)

func _visibility_changed() -> void:
	if not is_node_ready():
		return
	if not is_visible_in_tree():
		# Stop retains the final picture until the next selection hides it.
		if not playing:
			_release_display()
	else:
		# play/reset normally build synchronously. Wait for parent selection to
		# settle before handling a plain show() or a restored editor tab.
		_restore_display.call_deferred()

func _restore_display() -> void:
	if is_inside_tree() and _is_display_target() and not is_instance_valid(_object_root):
		_build_display()

func rebuild_preview(notify_configuration := true) -> void:
	_queued = false
	_refresh_connections()
	playing = false
	elapsed = 0.0
	var textures := character_textures()
	_release_display()
	if _is_display_target():
		_build_display()
	textures.clear()
	if notify_configuration:
		configuration_changed.emit()
		playback_changed.emit()

# Keep only the source images alive during a synchronous change of display.
# Godot can reuse them on load() even after the old SubViewports are freed.
func character_textures() -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	for i in _snapshots.size():
		if _snapshots[i] != null and _snapshots[i].kind == "character":
			var fg: TextureRect = _instances[i]._obj_child
			textures.append(fg.texture)
			for layer in fg.get_children():
				if layer is TextureRect:
					textures.append(layer.texture)
	return textures

func _release_display() -> void:
	for obj in _instances:
		if is_instance_valid(obj):
			obj.stop_effects()
	_transitions.clear()
	_instances.clear()
	_snapshots.clear()
	_core_playback = null
	_ui_tokens.clear()
	_ui_layer = null
	# Generated previews have no owner: only the Block resources are serialized.
	if is_instance_valid(_object_root):
		_object_root.free()
		_object_root = null
	if is_instance_valid(_bg):
		_bg.free()
		_bg = null

func _build_display() -> void:
	_bg = Bg.new()
	_bg.name = "Bg"
	add_child(_bg)
	move_child(_bg, 0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.configure(null, bg_image, bg_mask, bg_duration, bg_mask_channel == 1, bg_softness)
	_object_root = Control.new()
	_object_root.name = "Objects"
	_object_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_object_root)
	move_child(_object_root, 1)
	_object_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for entry in objects:
		if entry == null:
			_instances.append(null)
			_snapshots.append(null)
			continue
		# Shallow copy preserves asset resources but isolates every animated property.
		var snapshot := entry.duplicate() as Entry
		_snapshots.append(snapshot)
		var obj = MainTextObj.new() if entry.kind == "main_text" else ObjScene.instantiate()
		obj.name = "Obj_%d" % _instances.size()
		obj.transient_display = true
		obj.block_managed = true
		_object_root.add_child(obj)
		_instances.append(obj)
		_configure_content(obj, snapshot)
		snapshot.apply_to(obj)
		var preview_visible: bool = snapshot.editor_visible if Engine.is_editor_hint() else true
		if obj is MainTextObj:
			obj.set_editor_visibility(preview_visible)
		else:
			obj.visible = preview_visible
	_sort_layers()
	_resize_objects()

func _configure_content(obj: Control, entry: Entry) -> void:
	match entry.kind:
		"general":
			var content: Node = entry.scene.instantiate() if entry.scene != null else Control.new()
			obj.replace_content(content, entry.capture_size, true, true)
		"video":
			var content := VideoDisplay.new()
			obj.replace_content(content, LayoutData.block_capture(size))
			content.configure(entry.video, entry.video_mute)
		"image":
			var content = TextureScene.instantiate()
			content.texture = entry.image
			obj.replace_content(content, entry.image.get_size() if entry.image != null else Vector2.ONE)
		"sub_text":
			var content := DialogueText.new()
			content.configure(entry.text, entry, entry.font_size)
			content.layout_changed.connect(func(): obj.notify_texture_size(content.get_combined_minimum_size()))
			obj.replace_content(content, content.get_combined_minimum_size())
		"main_text":
			var content = MainText.new()
			content.configure(entry)
			obj.replace_content(content, LayoutData.block_capture(size), true)
		"character":
			var content = CharacterScene.instantiate()
			content.character_id = entry.character_id
			content.base_name = entry.base_name
			content.expression_name = entry.expression_name
			content.accessory_name = entry.accessory_name
			content.asset_root_path = entry.asset_root_path.trim_suffix("/") + "/"
			if _character_database != null:
				var profile: Resource = _character_database.find_character(entry.character_id)
				var rows: Dictionary = profile.core_data() if profile != null else {}
				var indices := Catalog.layers(rows, {"base_name": entry.base_name,
					"expression_name": entry.expression_name, "accessory_name": entry.accessory_name})
				var paths := {}
				for part in Catalog.PARTS:
					paths[part] = profile.material_at(part, indices[part]) if profile != null else ""
				content.set_material_paths(paths)
			obj.replace_content(content, Vector2.ONE)

func _sort_layers() -> void:
	var order: Array[int] = []
	for i in _instances.size():
		if _instances[i] != null:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if _snapshots[a].layer == _snapshots[b].layer:
			return a < b
		return _snapshots[a].layer < _snapshots[b].layer)
	for i in order.size():
		_object_root.move_child(_instances[order[i]], i)

func _resize_objects() -> void:
	for i in _instances.size():
		var obj = _instances[i]
		if not is_instance_valid(obj):
			continue
		var entry := _snapshots[i]
		obj.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if entry.kind in ["main_text", "video"]:
			obj.notify_texture_size(LayoutData.block_capture(obj.size))

func playback_entries() -> Array:
	return _snapshots.duplicate()

func _preview_previous_entries() -> Array:
	var segment := get_parent()
	if segment != null and segment.has_method("preceding_entries"):
		return segment.preceding_entries(self)
	return []

func _begin_transitions(changes: Dictionary, entries: Array) -> void:
	for i in changes:
		var previous: Entry = entries[changes[i]]
		var current := _instances[i]
		# Recompose the previous pose from its captured settings, without replaying its effects.
		var old = ObjScene.instantiate()
		old.name = "Previous_%d" % i
		old.transient_display = true
		old.block_managed = true
		_object_root.add_child(old)
		_object_root.move_child(old, current.get_index())
		old.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_configure_content(old, previous)
		previous.apply_to(old)
		_transitions[i] = old
		current.get_node("Output").modulate.a = 0.0

func play(previous_bg: Texture2D = null, previous_entries: Variant = null) -> void:
	if not EditorPlayback.allow(self, play.bind(previous_bg, previous_entries)): return
	if not is_inside_tree(): return
	if segment_managed:
		get_parent().claim_block(self)
	preview_ended.emit()
	# Rebuild also cancels all effects from a previous call to this Block.
	# Starting playback does not edit authoring data. Notifying a configuration
	# change here makes the parent hierarchy stop and disable this Block's clock.
	rebuild_preview(false)
	if not is_instance_valid(_bg): return
	_bg.configure(previous_bg, bg_image, bg_mask, bg_duration, bg_mask_channel == 1, bg_softness)
	_ui_layer = _find_ui_layer()
	if previous_entries == null: previous_entries = _preview_previous_entries()
	var changes := Transition.changes(_snapshots, previous_entries, _character_database)
	var commands: Array = ui_controls if _ui_layer != null else []
	_core_playback = CorePlayback.new()
	_core_playback.start(CoreData.block_data(block_id, _snapshots, _bg.get_duration(), commands, wait, changes))
	_timing = Timing.new(_snapshots, _bg.get_duration(), commands, wait, changes, _core_playback)
	_begin_transitions(changes, previous_entries)
	for obj in _instances:
		if obj != null:
			obj.visible = false
			obj.process_mode = Node.PROCESS_MODE_DISABLED
	_bg.begin()
	playing = true
	advance(0.0)
	playback_changed.emit()

func get_playback_duration() -> float:
	# Captured from the same settings as the running effects, including Quake rounding.
	return _timing.duration if _timing != null else 0.0

func sequence_timing(previous_bg: Texture2D, previous: Array) -> Timing:
	var changes := Transition.changes(objects, previous, _character_database)
	return Timing.new(objects, bg_duration if bg_image != previous_bg else 0.0,
		ui_controls if _find_ui_layer() != null else [], wait, changes)

func timeline_timing(drag_index := -1, drag_offset := 0.0) -> Timing:
	# A single Block preview starts from transparent. Managed playback may inherit a Bg.
	if playing and drag_index < 0: return _timing
	var entries := objects
	if drag_index >= 0 and drag_index < objects.size() and objects[drag_index] != null:
		entries = objects.duplicate()
		entries[drag_index] = objects[drag_index].duplicate()
		entries[drag_index].offset = drag_offset
	var changes := Transition.changes(entries, _preview_previous_entries(), _character_database)
	return Timing.new(entries, bg_duration if bg_image != null else 0.0, ui_controls if _find_ui_layer() != null else [], wait, changes)

func get_bg_image() -> Texture2D:
	# Use the captured playback target, not settings that may have been edited later.
	return _bg.target_image if is_instance_valid(_bg) else bg_image

func reset_preview() -> void:
	preview_ended.emit()
	rebuild_preview()

func pause_videos(value: bool) -> void:
	for i in _snapshots.size():
		if _snapshots[i] != null and _snapshots[i].kind == "video" and is_instance_valid(_instances[i]):
			var display: VideoDisplay = _instances[i]._obj_child
			if is_instance_valid(display): display.set_suspended(value)

func advance(delta: float) -> void:
	if not playing or delta < 0.0 or not is_finite(delta):
		return
	var frame: Dictionary = _core_playback.advance(delta)
	elapsed = frame.elapsed
	_bg.set_progress(frame.bg_progress)
	_advance_ui(frame.ui)
	for event in frame.started:
		var obj = _instances[event.index]
		obj.visible = true
		obj.process_mode = Node.PROCESS_MODE_INHERIT
		if obj is MainTextObj: obj.set_editor_visibility(true)
	for output in frame.objects:
		var obj = _instances[output.index]
		obj.apply_effect_state(output.state)
		if output.state.has("video_position"):
			obj._obj_child.present(output.state.video_position, output.state.video_finished)
	for index in frame.transitions:
		var old: Control = _transitions[index]
		var blend: Dictionary = frame.transitions[index]
		old.get_node("Output").modulate.a = blend.outgoing
		if blend.finished:
			old.hide()
			old.queue_free()
			_transitions.erase(index)
	for event in frame.started:
		object_started.emit(event.index, event.offset)
	# Deliberately no Block finished event, auto-hide or next-Block logic.

func get_object(index: int) -> Control:
	return _instances[index] if index >= 0 and index < _instances.size() else null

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
	_queued = false
	playing = false
	if _character_database != null and _character_database.changed.is_connected(_queue_rebuild):
		_character_database.changed.disconnect(_queue_rebuild)
	for entry in _connections:
		if is_instance_valid(entry) and entry.changed.is_connected(_queue_rebuild):
			entry.changed.disconnect(_queue_rebuild)
	_connections.clear()

func _find_ui_layer() -> Node:
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor.has_method("get_ui_layer"):
			return ancestor.get_ui_layer()
		ancestor=ancestor.get_parent()
	return null

func _advance_ui(commands: Array) -> void:
	if not is_instance_valid(_ui_layer): return
	for command in commands:
		if command.begin: _ui_tokens[command.index] = _ui_layer.begin_data(command)
		_ui_layer.step_data(command, _ui_tokens.get(command.index, 0), command.elapsed)
