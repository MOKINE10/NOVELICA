@tool
extends PanelContainer

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")

const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const AssetPicker = preload("res://addons/novelica_block/AssetPicker.gd")
const CharacterPicker = preload("res://addons/novelica_block/CharacterPicker.gd")
const CharacterDefaultsButton = preload("res://addons/novelica_block/CharacterDefaultsButton.gd")
const WindowDefaults = preload("res://addons/novelica_block/WindowDefaults.gd")
const SlidePreview = preload("res://addons/novelica_block/SlidePreview.gd")
const EffectActions = preload("res://addons/novelica_block/EffectActions.gd")
const TextTools = preload("res://addons/novelica_block/TextTools.gd")
const FadeDirection = preload("res://addons/novelica_block/FadeDirection.gd")
const KIND_LABELS := {"general": "General", "image": "Image", "sub_text": "Sub Text", "main_text": "Main Text", "character": "Character", "video": "Video"}
# Shared NodeObj/NodeObjFg properties keep their original Inspector names via capitalize().
# Only Block-specific labels and explicitly agreed UI names belong in this mapping.
const PROPERTY_LABELS := {
	"display_name": "Name", "kind": "Type", "layer": "Layer", "offset": "Start Offset",
	"editor_visible": "Editor Visible",
	"scene": "Scene", "capture_size": "Capture Size", "image": "Image",
	"obj_opacity": "Opacity", "video_fit": "Video Fit", "video_bars": "Bars", "video_bars_color": "Bars Color",
	"video": "Video", "video_duration": "Duration", "video_mute": "Mute", "skip": "Skip", "skip_condition": "Condition",
	"text": "Text", "speaker": "Speaker", "font": "Font", "font_size": "Font Size", "font_color": "Font Color",
	"bold": "Bold", "italic": "Italic", "edge": "Edge", "shadow": "Shadow", "line_spacing": "Line Spacing", "letter_spacing": "Letter Spacing", "ruby_size": "Ruby Size",
	"typewriter": "Typewriter", "text_speed": "Text Speed", "show_in_log": "Show in Log", "append": "Append",
	"horizontal_alignment": "Horizontal Alignment", "speaker_align_to_text": "Align to Text Start",
	"speaker_offset_x": "Offset X", "speaker_font_size": "Font Size", "speaker_gap": "Gap", "speaker_text_visible": "Text Visible", "speaker_image": "Image",
	"window_rect_visible": "Rect Visible",
	"window_position": "Position", "window_reference": "Position From", "window_size": "Size", "window_padding_left": "Padding Left", "window_padding_top": "Padding Top", "window_padding_right": "Padding Right", "window_padding_bottom": "Padding Bottom", "window_image": "Image", "window_color": "Color",
	"fade_enabled": "Enabled", "fade_in": "Direction",
	"window_fade_enabled": "Fade Enabled", "window_fade_type": "Fade Easing", "window_fade_in": "Direction", "window_fade_duration": "Fade Duration",
	"slide_enabled": "Enabled", "quake_enabled": "Enabled"
}

signal selected(entry: Resource)
signal remove_requested(index: int)
signal move_requested(index: int, direction: int)
var entry: Resource
var block: Control
var history: EditorUndoRedoManager
var reorder_host: Control
var state: Dictionary
var index := 0
var editors: Dictionary = {}
var _header: Button
var _move_up: Button
var _move_down: Button
var _body: VBoxContainer
var _kind := ""
var _decay_enabled := true
var _editing_property := ""
var _rebuild_queued := false
var _overflow: Label
var _skip := ""
var _video_fit := ""
var _video_bars := ""

func _ready() -> void:
	var box := VBoxContainer.new()
	add_child(box)
	box.add_child(Divider.new())
	var row := HBoxContainer.new()
	box.add_child(row)
	_header = Button.new()
	_header.toggle_mode = true
	_header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.clip_text = true
	_header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header.toggled.connect(_toggle)
	_header.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_header.set_drag_forwarding(_drag_data, _can_drop_from.bind(_header), _drop_from.bind(_header))
	row.add_child(_header)
	_move_up = Button.new()
	_move_up.text = "↑"
	_move_up.tooltip_text = "Move Up in Inspector"
	_move_up.pressed.connect(func(): move_requested.emit(index, -1))
	row.add_child(_move_up)
	_move_down = Button.new()
	_move_down.text = "↓"
	_move_down.tooltip_text = "Move Down in Inspector"
	_move_down.pressed.connect(func(): move_requested.emit(index, 1))
	row.add_child(_move_down)
	var remove := Button.new()
	remove.text = "×"
	remove.tooltip_text = "Remove object (Undo available)"
	remove.pressed.connect(func(): remove_requested.emit(index))
	row.add_child(remove)
	_body = VBoxContainer.new()
	box.add_child(_body)
	if entry != null:
		entry.changed.connect(_entry_changed)
		_kind = entry.kind
		_decay_enabled = entry.q_decay_enabled
		_skip = entry.skip
		_video_fit = entry.video_fit
		_video_bars = entry.video_bars
		_build_fields()
	_header.set_pressed_no_signal(state.get("expanded", false))
	_body.visible = _header.button_pressed
	_update_title()

func _update_title() -> void:
	var title := "Empty Object"
	if entry != null:
		title = "%s · %s" % [KIND_LABELS.get(entry.kind, entry.kind), entry.display_name]
	_header.text = ("▼ " if _header.button_pressed else "▶ ") + title
	_header.tooltip_text = title + "\nDrag to reorder in Inspector. Click to expand or collapse."

func _drag_data(_position: Vector2) -> Variant:
	if not is_instance_valid(reorder_host):
		return null
	var preview := PanelContainer.new()
	var label := Label.new()
	label.text = _header.text
	label.custom_minimum_size = Vector2(240, 36)
	label.clip_text = true
	preview.add_child(label)
	_header.set_drag_preview(preview)
	return reorder_host.begin_card_drag(index)

func _can_drop_from(at_position: Vector2, data: Variant, source: Control) -> bool:
	if not is_instance_valid(reorder_host):
		return false
	var local: Vector2 = reorder_host.get_global_transform().affine_inverse() * (source.get_global_transform() * at_position)
	return reorder_host._can_drop_data(local, data)

func _drop_from(at_position: Vector2, data: Variant, source: Control) -> void:
	if is_instance_valid(reorder_host):
		var local: Vector2 = reorder_host.get_global_transform().affine_inverse() * (source.get_global_transform() * at_position)
		reorder_host._drop_data(local, data)

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	return _can_drop_from(at_position, data, self)

func _drop_data(at_position: Vector2, data: Variant) -> void:
	_drop_from(at_position, data, self)

func _toggle(expanded: bool) -> void:
	state["expanded"] = expanded
	_body.visible = expanded
	_update_title()
	if expanded and entry != null:
		selected.emit(entry)

func expand() -> void:
	_header.set_pressed_no_signal(true)
	_toggle(true)

func _build_fields() -> void:
	_rebuild_queued = false
	if not is_inside_tree() or entry == null:
		return
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	editors.clear()
	var exported := {}
	for property in entry.get_script().get_script_property_list():
		exported[property.name] = true
	var group := ""
	var current_group := ""
	var destination := _body
	var preview: SlidePreview
	var footers := {}
	for property in entry.get_property_list():
		if property.usage & PROPERTY_USAGE_CATEGORY:
			group = ""
			continue
		if property.usage & PROPERTY_USAGE_GROUP:
			group = property.name if property.name != "Resource" else ""
			continue
		if not (property.usage & PROPERTY_USAGE_EDITOR) or not exported.has(property.name):
			continue
		if group != current_group:
			current_group = group
			destination = _make_group(group)
		var editor := CharacterPicker.create_for(property.name)
		if property.name in ["fade_in", "window_fade_in"]:
			editor = FadeDirection.new()
		if editor == null:
			editor = AssetPicker.create_for(property.name)
			if editor != null:
				editor.block = block
				editor.history = history
		if editor == null:
			editor = EditorInspector.instantiate_property_editor(entry, property.type, property.name, property.hint, property.hint_string, property.usage)
		if editor == null:
			continue
		editor.set_object_and_property(entry, property.name)
		editor.set_read_only(bool(property.usage & PROPERTY_USAGE_READ_ONLY))
		editor.label = PROPERTY_LABELS.get(property.name, String(property.name).capitalize())
		if not editor is FadeDirection: editor.name_split_ratio = 0.45
		editor.use_folding = true
		editor.property_changed.connect(_property_changed)
		editor.multiple_properties_changed.connect(_multiple_properties_changed)
		editor.resource_selected.connect(_resource_selected)
		if property.name == "slide_from_x":
			preview = SlidePreview.new()
			preview.entry = entry
			preview.block = block
			preview.index = index
			destination.add_child(preview)
		if property.name == "text":
			var tools := TextTools.new()
			tools.editor = editor
			tools.block = block
			destination.add_child(tools)
		destination.add_child(editor)
		if property.name == "append":
			_overflow = Label.new()
			_overflow.text = "The text does not fit into its window with the text it continues."
			_overflow.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_overflow.add_theme_color_override("font_color", Color.SANDY_BROWN)
			destination.add_child(_overflow)
		if String(property.name).begins_with("slide_from_"):
			preview.watch(editor)
		editor.update_property()
		editors[property.name] = editor
		var window_fade := String(property.name).begins_with("window_fade_")
		if group in ["Transform", "Fade", "Slide", "Quake"] or window_fade:
			if not footers.has(destination):
				var actions := EffectActions.new()
				actions.setup("Window Fade" if window_fade else group, entry, block, history)
				footers[destination] = actions
			footers[destination].keys.append(property.name)
		if entry.kind == "main_text" and property.name == "display_name":
			var windows := WindowDefaults.new()
			windows.setup(block, entry, history)
			destination.add_child(windows)
		if entry.kind == "character" and property.name == "accessory_name":
			var defaults := CharacterDefaultsButton.new()
			defaults.entry = entry
			defaults.history = history
			destination.add_child(defaults)
	_show_details()
	for container in footers:
		container.add_child(footers[container])

func _make_group(group: String) -> VBoxContainer:
	var groups: Dictionary = state.get("groups", {})
	state["groups"] = groups
	var toggle := Button.new()
	toggle.text = group
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.toggle_mode = true
	toggle.set_pressed_no_signal(groups.get(group, group not in ["Transform", "Fade", "Slide", "Quake"]))
	if _body.get_child_count() > 0: _body.add_child(Divider.new(true))
	_body.add_child(toggle)
	var content := VBoxContainer.new()
	content.visible = toggle.button_pressed
	_body.add_child(content)
	toggle.toggled.connect(func(value: bool):
		groups[group] = value
		content.visible = value)
	return content

func _property_changed(property: StringName, value: Variant, _field: StringName, _changing: bool) -> void:
	if not is_instance_valid(block) or entry == null or entry.get(property) == value:
		return
	_editing_property = property
	# Use the owning scene's history even for unsaved, embedded Resource settings.
	history.create_action("Block obj %d / %s" % [index + 1, PROPERTY_LABELS.get(property, property)], UndoRedo.MERGE_ENDS, block)
	history.add_do_property(entry, property, value)
	history.add_undo_property(entry, property, entry.get(property))
	if property == &"q_decay_enabled" and not value and entry.q_jitter:
		# Disabling decay also clears Jitter; Undo must restore both settings.
		history.add_undo_property(entry, &"q_jitter", true)
	history.commit_action()
	_editing_property = ""
	if entry.get(property) != value and editors.has(property):
		editors[property].update_property()

# Only shown while something uses them, also a tag inside the text. The fields
# stay, so that typing such a tag does not take the caret away.
func _show_details() -> void:
	for switch in ["edge", "shadow"]:
		var used: bool = entry.get(switch) or entry.text.contains("[" + switch)
		for key in editors:
			if String(key).begins_with(switch + "_"): editors[key].visible = used
	if editors.has("append") and is_instance_valid(_overflow):
		_overflow.visible = entry.append != "Off" and is_instance_valid(block) and not block.text_fits(entry)

func _entry_changed() -> void:
	_update_title()
	_show_details()
	if entry.kind != _kind or entry.q_decay_enabled != _decay_enabled or entry.skip != _skip or entry.video_fit != _video_fit or entry.video_bars != _video_bars:
		_skip = entry.skip
		_video_fit = entry.video_fit
		_video_bars = entry.video_bars
		_kind = entry.kind
		_decay_enabled = entry.q_decay_enabled
		if not _rebuild_queued:
			_rebuild_queued = true
			call_deferred("_build_fields")
		return
	for key in editors:
		# Do not reset a LineEdit's caret while it is emitting a change.
		if key != _editing_property:
			editors[key].update_property()

func _multiple_properties_changed(properties: PackedStringArray, values: Array, _changing := false) -> void:
	if not is_instance_valid(block) or entry == null:
		return
	history.create_action("Select Character", UndoRedo.MERGE_DISABLE, block)
	for i in properties.size():
		history.add_do_property(entry, properties[i], values[i])
		history.add_undo_property(entry, properties[i], entry.get(properties[i]))
	history.commit_action()

func _resource_selected(_path: String, resource: Resource) -> void:
	EditorInterface.inspect_object(resource)

func _exit_tree() -> void:
	if entry != null and entry.changed.is_connected(_entry_changed):
		entry.changed.disconnect(_entry_changed)
