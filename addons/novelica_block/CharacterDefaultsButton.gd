@tool
extends VBoxContainer

const Database = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const DEFAULT_FIELDS := ["obj_scale", "obj_rotation", "obj_pos_y", "base_name", "expression_name", "accessory_name"]

var entry: Resource
var history: EditorUndoRedoManager
var button: Button
var dialog: ConfirmationDialog
var _database: Resource
var _pending_profile: Resource
var _pending_values := {}

func _ready() -> void:
	button = Button.new()
	button.text = "Set Current as Defaults"
	button.pressed.connect(_open_confirmation)
	add_child(button)
	dialog = ConfirmationDialog.new()
	dialog.title = "Update Character Defaults"
	dialog.ok_button_text = "Register Defaults"
	dialog.confirmed.connect(_register_defaults)
	dialog.canceled.connect(_clear_pending)
	add_child(dialog)
	_database = Database.editor_database()
	if _database != null:
		_database.changed.connect(_refresh)
	if entry != null:
		entry.changed.connect(_refresh)
	_refresh()

func _profile() -> Resource:
	if entry == null or entry.kind != "character" or _database == null:
		return null
	return _database.find_character(entry.character_id)

func _refresh() -> void:
	button.disabled = _profile() == null
	button.tooltip_text = "Register the current scale, rotation, height and material labels as this character's defaults." if not button.disabled else "Select a registered character first."
	if dialog.visible and _profile() != _pending_profile:
		dialog.hide()
		_clear_pending()

func _open_confirmation() -> void:
	_pending_profile = _profile()
	_pending_values.clear()
	if _pending_profile == null:
		return
	var lines := PackedStringArray()
	lines.append("Replace defaults for %s (%s)?" % [_pending_profile.character_name, _pending_profile.character_id])
	lines.append("")
	for property in DEFAULT_FIELDS:
		_pending_values[property] = entry.get(property)
		lines.append("%s: %s → %s" % [String(property).capitalize(), str(_pending_profile.get(property)), str(_pending_values[property])])
	lines.append("")
	lines.append("Obj Pos X defaults to 0 (Center).")
	lines.append("Existing Block settings will stay as they are.")
	lines.append("Use Save in Character Settings to save these defaults to disk.")
	dialog.dialog_text = "\n".join(lines)
	dialog.popup_centered()

func _register_defaults() -> void:
	if _pending_profile == null or _profile() != _pending_profile or _pending_values.is_empty():
		_clear_pending()
		return
	var changed := PackedStringArray()
	for property in DEFAULT_FIELDS:
		if _pending_profile.get(property) != _pending_values[property]:
			changed.append(property)
	if not changed.is_empty():
		history.create_action("Register Character Defaults", UndoRedo.MERGE_DISABLE, _database)
		for property in changed:
			history.force_fixed_history()
			history.add_do_property(_pending_profile, property, _pending_values[property])
			history.force_fixed_history()
			history.add_undo_property(_pending_profile, property, _pending_profile.get(property))
		history.commit_action()
	_clear_pending()

func _clear_pending() -> void:
	_pending_profile = null
	_pending_values.clear()

func _exit_tree() -> void:
	if entry != null and entry.changed.is_connected(_refresh):
		entry.changed.disconnect(_refresh)
	if _database != null and _database.changed.is_connected(_refresh):
		_database.changed.disconnect(_refresh)
