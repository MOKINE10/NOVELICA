@tool
extends HBoxContainer

# All five groups share a single snapshot. Replace it on Copy so Undo retains its own values.
static var _clipboard := {}
var effect: String
var keys: Array[StringName] = []
var _entry: Resource
var _block: Control
var _history: EditorUndoRedoManager
var _paste := Button.new()

func setup(group: String, entry: Resource, block: Control, history: EditorUndoRedoManager) -> void:
	effect = group
	_entry = entry
	_block = block
	_history = history

func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	if effect == "Window Fade":
		var label := Label.new()
		label.text = effect
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(label)
	var copy := Button.new()
	copy.text = "Copy"
	copy.tooltip_text = "Copy %s settings" % effect
	copy.pressed.connect(_copy)
	add_child(copy)
	_paste.text = "Paste"
	_paste.pressed.connect(_paste_settings)
	add_child(_paste)
	add_to_group(&"novelica_effect_actions")
	_refresh()

func _refresh() -> void:
	_paste.disabled = _clipboard.get("effect") != effect
	_paste.tooltip_text = "Copy %s first" % effect if _paste.disabled else "Paste %s from %s" % [effect, _clipboard.source]

func _values() -> Dictionary:
	var values := {}
	for key in keys:
		values[key] = _entry.get(key)
	return values

func _copy() -> void:
	var root := EditorInterface.get_edited_scene_root()
	var path := str(root.get_path_to(_block)) if root != _block else str(_block.name)
	_clipboard = {"effect": effect, "values": _values(), "source": "%s / %s" % [path, _entry.display_name]}
	get_tree().call_group(&"novelica_effect_actions", "_refresh")

func _paste_settings() -> void:
	if _clipboard.get("effect") != effect or not is_instance_valid(_block) or not _block.objects.has(_entry):
		return
	var before := _values()
	var after: Dictionary = _clipboard["values"]
	if before == after: return
	_history.create_action("Paste %s / %s" % [effect, _entry.display_name], UndoRedo.MERGE_DISABLE, _block)
	# Keep the complete group for Undo because turning off Decay also clears Jitter.
	_history.add_do_method(get_script(), "apply_settings", _entry, after)
	_history.add_undo_method(get_script(), "apply_settings", _entry, before)
	_history.commit_action()

static func apply_settings(entry: Resource, values: Dictionary) -> void:
	for key in values:
		if key != &"q_jitter" and entry.get(key) != values[key]:
			entry.set(key, values[key])
	# Decay must be applied before Jitter, even if the fields are reordered.
	if values.has(&"q_jitter") and entry.q_jitter != values.q_jitter:
		entry.q_jitter = values.q_jitter
