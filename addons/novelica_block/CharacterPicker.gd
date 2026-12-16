@tool
extends EditorProperty

const Database = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")

const PART_FOLDERS := {
	"base_name": "base", "expression_name": "ex", "accessory_name": "ac"
}

var _choose: OptionButton
var _source: Resource
var _database: Resource

static func create_for(property: String) -> EditorProperty:
	if property != "character_id" and not PART_FOLDERS.has(property):
		return null
	return load("res://addons/novelica_block/CharacterPicker.gd").new()

static func options_for(object: Object, property: String) -> PackedStringArray:
	var result := PackedStringArray([""] if property == "character_id" else ["[clear]"])
	var database := Database.editor_database()
	if database == null:
		return result
	if property == "character_id":
		for profile in database.characters:
			if profile != null and not profile.character_id.is_empty() and not result.has(profile.character_id):
				result.append(profile.character_id)
	elif PART_FOLDERS.has(property):
		var profile: Resource = database.find_character(object.get("character_id"))
		if profile != null:
			return profile.labels(PART_FOLDERS[property])
	return result

func _ready() -> void:
	_choose = OptionButton.new()
	_choose.fit_to_longest_item = false
	_choose.clip_text = true
	_choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choose.item_selected.connect(_select)
	_choose.get_popup().about_to_popup.connect(_update_property)
	add_child(_choose)
	add_focusable(_choose)
	_source = get_edited_object() as Resource
	if _source != null:
		_source.changed.connect(_update_property)
	_database = Database.editor_database()
	if _database != null:
		_database.changed.connect(_update_property)
	_update_property()

func _update_property() -> void:
	var object := get_edited_object()
	if _choose == null or object == null:
		return
	var property := String(get_edited_property())
	var current: String = object.get(property)
	var options := options_for(object, property)
	_choose.clear()
	for value in options:
		var caption := "[none]" if value.is_empty() else value
		if property == "character_id" and _database != null:
			var profile: Resource = _database.find_character(value)
			if profile != null and not profile.character_name.is_empty():
				caption = profile.character_name
		_choose.add_item(caption)
		_choose.set_item_metadata(_choose.item_count - 1, value)
	var selected := options.find(current)
	if selected < 0:
		# Loading or changing characters must never silently discard saved selections.
		selected = _choose.item_count
		_choose.add_item(current + " (Missing)")
		_choose.set_item_metadata(selected, current)
	_choose.select(selected)
	_choose.tooltip_text = "Select a registered label from Character Settings."
	if selected >= options.size():
		_choose.tooltip_text += "\nSaved selection not found. Choose another item or [clear]."

func _select(index: int) -> void:
	var value: String = _choose.get_item_metadata(index)
	if get_edited_object().get(get_edited_property()) == value:
		return
	if get_edited_property() == &"character_id" and _database != null:
		var profile: Resource = _database.find_character(value)
		if profile != null:
			var defaults: Dictionary = profile.default_properties()
			# Godot's native Inspector receiver also expects the changing flag.
			emit_signal("multiple_properties_changed", PackedStringArray(defaults.keys()), defaults.values(), false)
			_update_property()
			return
	emit_changed(get_edited_property(), value)
	_update_property()

func _exit_tree() -> void:
	if _source != null and _source.changed.is_connected(_update_property):
		_source.changed.disconnect(_update_property)
	if _database != null and _database.changed.is_connected(_update_property):
		_database.changed.disconnect(_update_property)
