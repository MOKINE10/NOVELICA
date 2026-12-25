@tool
extends VBoxContainer

const Database = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const Profile = preload("res://Runtime/Godot/Character/CharacterProfile.gd")
const MaterialRow = preload("res://Runtime/Godot/Character/CharacterMaterial.gd")
const Catalog = preload("res://Core/Assets/CharacterCatalog.gd")
const AssetPicker = preload("res://addons/novelica_block/AssetPicker.gd")
const DEFAULT_PARTS := {"base_name": "base", "expression_name": "ex", "accessory_name": "ac"}

var history: EditorUndoRedoManager
var database: Resource
var profile: Resource
var dirty := false
var _characters: OptionButton
var _name: LineEdit
var _identity: Label
var _status: Label
var _defaults: Dictionary = {}
var _tables: Dictionary = {}
var _selected_rows: Dictionary = {}
var _dialog: FileDialog
var _pending_row: Resource
var _pending_profile: Resource
var _queued := false
var _dirty_sources := {}

func _ready() -> void:
	custom_minimum_size.y = 300
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	_characters = OptionButton.new()
	_characters.custom_minimum_size.x = 150
	_characters.item_selected.connect(_select_character)
	toolbar.add_child(_characters)
	_name = LineEdit.new()
	_name.placeholder_text = "Character Name"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_submitted.connect(func(_text: String): _commit_name())
	_name.focus_exited.connect(_commit_name)
	toolbar.add_child(_name)
	_button(toolbar, "+ Character", _add_character)
	_button(toolbar, "Scan Fg", _scan)
	_button(toolbar, "Remove Character", _remove_character)
	_button(toolbar, "Undo", _undo)
	_button(toolbar, "Redo", _redo)
	_button(toolbar, "Save", save_database)
	_identity = Label.new()
	add_child(_identity)
	var defaults := HBoxContainer.new()
	add_child(defaults)
	for property in ["obj_scale", "obj_rotation", "obj_pos_y"]:
		var label := Label.new()
		label.text = String(property).capitalize()
		defaults.add_child(label)
		var spin := SpinBox.new()
		spin.min_value = 0.0 if property == "obj_scale" else (-180.0 if property == "obj_rotation" else -500.0)
		spin.max_value = 5.0 if property == "obj_scale" else (180.0 if property == "obj_rotation" else 500.0)
		spin.step = 0.01 if property == "obj_scale" else 1.0
		spin.allow_greater = property == "obj_scale"
		spin.custom_minimum_size.x = 100
		spin.value_changed.connect(func(value: float): _set_default(property, value))
		defaults.add_child(spin)
		_defaults[property] = spin
	var center := Label.new()
	center.text = "Obj Pos X: 0 (Center)"
	defaults.add_child(center)
	var combinations := HBoxContainer.new()
	add_child(combinations)
	for property in DEFAULT_PARTS:
		var label := Label.new()
		label.text = String(property).capitalize()
		combinations.add_child(label)
		var option := OptionButton.new()
		option.fit_to_longest_item = false
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.item_selected.connect(func(index: int): _set_default(property, option.get_item_metadata(index)))
		combinations.add_child(option)
		_defaults[property] = option
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(tabs)
	for part in Profile.PARTS:
		var box := VBoxContainer.new()
		box.name = part
		tabs.add_child(box)
		var actions := HBoxContainer.new()
		box.add_child(actions)
		_button(actions, "+ Add Row", _add_row.bind(part))
		_button(actions, "Duplicate", _duplicate_row.bind(part))
		_button(actions, "Move Up", _move_row.bind(part, -1))
		_button(actions, "Move Down", _move_row.bind(part, 1))
		_button(actions, "Remove Row", _remove_row.bind(part))
		var table := Tree.new()
		table.columns = 3
		table.column_titles_visible = true
		table.hide_root = true
		table.select_mode = Tree.SELECT_ROW
		table.size_flags_vertical = Control.SIZE_EXPAND_FILL
		table.custom_minimum_size.y = 240
		for column in 3:
			table.set_column_title(column, ["Label", "Material", "Condition"][column])
			table.set_column_expand(column, true)
			table.set_column_clip_content(column, true)
		table.item_edited.connect(_edit_cell.bind(part))
		table.item_selected.connect(func():
			var selected := table.get_selected()
			if selected != null:
				_selected_rows[part] = selected.get_metadata(0))
		table.button_clicked.connect(_browse_material.bind(part))
		box.add_child(table)
		_tables[part] = table
	var note := Label.new()
	note.text = "The first row whose Condition is true wins. Blank = true. Conditions read the variables of the Book when a Block begins, for example met_eiko or score >= 3."
	add_child(note)
	_status = Label.new()
	add_child(_status)
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_RESOURCES
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_dialog.use_native_dialog = false
	_dialog.root_subfolder = AssetPicker.FG
	_dialog.add_filter("*.png,*.webp,*.jpg,*.jpeg,*.svg", "Image")
	_dialog.file_selected.connect(_select_material)
	add_child(_dialog)
	database = Database.editor_database()
	if database != null:
		database.changed.connect(_changed)
		if not database.characters.is_empty():
			profile = database.characters[0]
	_refresh()

func _button(parent: Node, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(callback)
	parent.add_child(button)

func _changed() -> void:
	dirty = true
	_dirty_sources[database] = true
	if database != Database.project_database(): EditorInterface.mark_scene_as_unsaved()
	if not _queued:
		_queued = true
		call_deferred("_refresh")

func _process(_delta: float) -> void:
	var current := Database.editor_database()
	if current == database: return
	if database != null and database.changed.is_connected(_changed): database.changed.disconnect(_changed)
	database = current
	profile = null
	dirty = _dirty_sources.get(database, false)
	if database != null: database.changed.connect(_changed)
	_refresh()

func _refresh() -> void:
	_queued = false
	if not is_inside_tree():
		return
	_characters.clear()
	if database == null:
		_status.text = "Character Settings resource not found: " + Database.DEFAULT_PATH
		return
	if not database.characters.has(profile):
		profile = database.characters[0] if not database.characters.is_empty() else null
	for character in database.characters:
		if character == null:
			continue
		_characters.add_item(character.character_name if not character.character_name.is_empty() else character.character_id)
		_characters.set_item_metadata(_characters.item_count - 1, character)
		if character == profile:
			_characters.select(_characters.item_count - 1)
	_name.editable = profile != null
	if not _name.has_focus():
		_name.text = profile.character_name if profile != null else ""
	_identity.text = "Id: %s    |    %s    |    Defaults apply when selecting a character in Block." % [profile.character_id, profile.asset_folder] if profile != null else "Use Scan Fg to register character folders."
	for property in _defaults:
		var editor = _defaults[property]
		if editor is SpinBox:
			editor.editable = profile != null
			editor.set_value_no_signal(profile.get(property) if profile != null else 0.0)
		else:
			editor.clear()
			editor.disabled = profile == null
			if profile != null:
				var labels: PackedStringArray = profile.labels(DEFAULT_PARTS[property])
				var current: String = profile.get(property)
				for label in labels:
					editor.add_item(label)
					editor.set_item_metadata(editor.item_count - 1, label)
				if not labels.has(current):
					editor.add_item(current + " (Missing)")
					editor.set_item_metadata(editor.item_count - 1, current)
					editor.select(editor.item_count - 1)
				else:
					editor.select(labels.find(current))
	for part in _tables:
		var table: Tree = _tables[part]
		table.clear()
		var root := table.create_item()
		if profile == null:
			continue
		for row in profile.get(part):
			if row == null:
				continue
			var item := table.create_item(root)
			item.set_metadata(0, row)
			item.set_text(0, row.label_name)
			item.set_text(1, row.material.get_file() if not row.material.is_empty() else "Choose…")
			item.set_tooltip_text(1, row.material)
			item.set_text(2, row.condition)
			var problem := Catalog.condition_error(row.condition)
			item.set_tooltip_text(2, problem + " This row is skipped." if not problem.is_empty() else row.condition)
			if not problem.is_empty(): item.set_custom_color(2, Color.SANDY_BROWN)
			item.set_editable(0, true)
			item.set_editable(2, true)
			item.add_button(1, get_theme_icon("Load", "EditorIcons"), 0, false, "Choose Material")
			if row == _selected_rows.get(part):
				item.select(0)
	_status.text = ("Unsaved changes — " if dirty else "Saved — ") + (Database.DEFAULT_PATH if database == Database.project_database() else "Book Character Settings")

func _select_character(index: int) -> void:
	_commit_name()
	profile = _characters.get_item_metadata(index)
	_selected_rows.clear()
	_name.text = profile.character_name
	_refresh()

func _commit_name() -> void:
	if profile != null:
		_edit(profile, "character_name", _name.text, "Character Name")

func _set_default(property: String, value: Variant) -> void:
	if profile != null:
		_edit(profile, property, value, "Character Default / " + property)

func _edit(target: Resource, property: String, value: Variant, title: String) -> void:
	if database == null or target.get(property) == value:
		return
	history.create_action(title, UndoRedo.MERGE_DISABLE, database)
	# Newly added rows have no resource_path yet; keep them in the database's history.
	history.force_fixed_history()
	history.add_do_property(target, property, value)
	history.force_fixed_history()
	history.add_undo_property(target, property, target.get(property))
	history.commit_action()

func _edit_cell(part: String) -> void:
	var table: Tree = _tables[part]
	var item := table.get_edited()
	if item == null:
		return
	var column := table.get_edited_column()
	var row: Resource = item.get_metadata(0)
	if column == 0:
		if item.get_text(0) == "[clear]":
			item.set_text(0, row.label_name)
			_status.text = "[clear] is reserved. Choose a different label."
			return
		_edit(row, "label_name", item.get_text(0), "Material Label")
	elif column == 2:
		_edit(row, "condition", item.get_text(2), "Material Condition")

func _browse_material(item: TreeItem, _column: int, _id: int, _mouse_button: int, _part: String) -> void:
	_pending_row = item.get_metadata(0)
	_pending_profile = profile
	_dialog.current_dir = profile.asset_folder if DirAccess.dir_exists_absolute(profile.asset_folder) and AssetPicker.is_within(profile.asset_folder, AssetPicker.FG) else AssetPicker.FG
	_dialog.popup_centered_ratio(0.7)

func _select_material(path: String) -> void:
	if _pending_row == null or not database.characters.has(_pending_profile):
		return
	path = path.simplify_path()
	if not AssetPicker.is_within(path, AssetPicker.FG) or not ResourceLoader.exists(path) or not load(path) is Texture2D:
		_status.text = "Choose an image inside " + AssetPicker.FG
		return
	_edit(_pending_row, "material", path, "Material File")
	_pending_row = null
	_pending_profile = null

func _add_row(part: String) -> void:
	if profile == null:
		return
	var rows: Array = profile.get(part).duplicate()
	var row := MaterialRow.new()
	row.label_name = "New Label"
	rows.append(row)
	_selected_rows[part] = row
	_edit(profile, part, rows, "Add Material Row")

func _duplicate_row(part: String) -> void:
	var selected: Resource = _selected_rows.get(part)
	if profile == null or selected == null:
		return
	var rows: Array = profile.get(part).duplicate()
	var index := rows.find(selected)
	if index < 0:
		return
	var row := selected.duplicate()
	rows.insert(index + 1, row)
	_selected_rows[part] = row
	_edit(profile, part, rows, "Duplicate Material Row")

func _move_row(part: String, direction: int) -> void:
	if profile == null:
		return
	var rows: Array = profile.get(part).duplicate()
	var index := rows.find(_selected_rows.get(part))
	if index < 0 or index + direction < 0 or index + direction >= rows.size():
		return
	var row = rows.pop_at(index)
	rows.insert(index + direction, row)
	_edit(profile, part, rows, "Move Material Row")

func _remove_row(part: String) -> void:
	if profile == null:
		return
	var rows: Array = profile.get(part).duplicate()
	var index := rows.find(_selected_rows.get(part))
	if index < 0:
		return
	rows.remove_at(index)
	_edit(profile, part, rows, "Remove Material Row")

func _remove_character() -> void:
	if profile != null:
		var characters: Array = database.characters.duplicate()
		characters.erase(profile)
		_edit(database, "characters", characters, "Remove Character")

func _add_character() -> void:
	if database == null:
		return
	var character := Profile.new()
	character.character_id = "character_" + Crypto.new().generate_random_bytes(8).hex_encode()
	character.character_name = "New Character"
	character.asset_folder = database.asset_root_path
	var characters: Array = database.characters.duplicate()
	characters.append(character)
	profile = character
	_selected_rows.clear()
	_edit(database, "characters", characters, "Add Character")

func _scan() -> void:
	if database == null:
		return
	var characters: Array = database.scanned_characters()
	history.create_action("Scan Character Materials", UndoRedo.MERGE_DISABLE, database)
	history.add_do_property(database, "characters", characters)
	history.add_undo_property(database, "characters", database.characters)
	for character in database.characters:
		if character == null:
			continue
		for part in Profile.PARTS:
			history.force_fixed_history()
			history.add_do_property(character, part, character.scanned_rows(part))
			history.force_fixed_history()
			history.add_undo_property(character, part, character.get(part))
	history.commit_action()

func _undo() -> void:
	if database != null:
		var undo: UndoRedo = history.get_history_undo_redo(history.get_object_history_id(database))
		if undo != null and undo.has_undo():
			undo.undo()

func _redo() -> void:
	if database != null:
		var undo: UndoRedo = history.get_history_undo_redo(history.get_object_history_id(database))
		if undo != null and undo.has_redo():
			undo.redo()

func save_database(from_scene_save := false) -> void:
	if database == null or not dirty:
		return
	if database != Database.project_database():
		if not from_scene_save:
			EditorInterface.save_scene()
		dirty = false
		_dirty_sources[database] = false
		_refresh()
		return
	var error := ResourceSaver.save(database, Database.DEFAULT_PATH)
	if error != OK:
		_status.text = "Save failed: " + error_string(error)
		return
	dirty = false
	_dirty_sources[database] = false
	_status.text = "Saved — " + Database.DEFAULT_PATH
	EditorInterface.get_resource_filesystem().update_file(Database.DEFAULT_PATH)

func _exit_tree() -> void:
	if database != null and database.changed.is_connected(_changed):
		database.changed.disconnect(_changed)
