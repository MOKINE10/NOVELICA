@tool
extends VBoxContainer
# Opens the scenes in which the designs of the UI are edited.
const Data = preload("res://addons/novelica_block/DesignData.gd")
const Design = preload("res://addons/novelica_block/Design.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")

var history: EditorUndoRedoManager

# frames: the designs to choose from. folder: of the Book, or empty.
func setup(frames: Array, folder: String) -> void:
	var choose := OptionButton.new()
	for frame in frames: choose.add_item(frame)
	choose.visible = frames.size() > 1
	add_child(choose)
	_button("Edit Shared Design", "Every Book and screen without a design of its own uses it.", func(): open(choose.get_item_text(choose.selected), ""))
	if not folder.is_empty():
		_button("Edit Design for This Book", "Only this Book changes. It starts as a copy of the shared design.", func(): open(choose.get_item_text(choose.selected), folder))

# For the seek bar, which is part of the UI of a Book. The UI tells which design it has.
func setup_seek_bar(ui: NovelicaUI, folder: String, titled: bool) -> void:
	if titled:
		var label := Label.new()
		label.text = "Seek Bar"
		add_child(label)
	_button("Edit Shared Design", "The seek bar, its knob and its preview, for every Book without a design of its own.", func(): open("SeekBar%d" % ui.seek_bar_design, ""))
	if not folder.is_empty():
		_button("Edit Design for This Book", "The seek bar, its knob and its preview, only for this Book. It starts as a copy of the shared design.", func(): open("SeekBar%d" % ui.seek_bar_design, folder))

# For the design scene itself.
func setup_design(design: Control) -> void:
	var folder: String = design.folder()
	var label := Label.new()
	label.text = "Applies to: " + ("All Books and screens" if folder.is_empty() else "Only " + folder.get_file())
	label.text += "\nSaving the scene writes " + Data.style_path(folder)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	if not folder.is_empty():
		_button("Use Shared Design", "Shows the shared design here. Save the scene to keep it.", func():
			var before := _values(design)
			design.show_design(Styles.standard())
			var after := _values(design)
			history.create_action("Use Shared Design", UndoRedo.MERGE_DISABLE, design)
			for item in after: history.add_do_property(item[0], item[1], after[item])
			# Some are only listed for a knob which is a picture.
			for item in before: history.add_undo_property(item[0], item[1], before[item])
			history.commit_action())

func _values(design: Control) -> Dictionary:
	var result := {}
	for p in design._get_property_list(): result[[design, p.name]] = design.get(p.name)
	for node in design._nodes.values():
		for p in node.get_property_list():
			if p.name in ["size", "alignment", "horizontal_alignment"] or p.name.begins_with("theme_override_") and p.name.contains("/") and not p.name.contains("icons/"): result[[node, p.name]] = node.get(p.name)
	return result

func _button(text: String, tip: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	add_child(button)

static func open(frame: String, folder: String) -> void:
	var path := Data.scene_path(frame, folder)
	if not FileAccess.file_exists(path):
		if not make(frame, path): return
		var filesystem := EditorInterface.get_resource_filesystem()
		filesystem.update_file(path)
	EditorInterface.open_scene_from_path(path)
	EditorInterface.set_main_screen_editor("2D")

static func make(frame: String, path: String) -> bool:
	return _store(Design.create(frame), path)

static func _store(root: Control, path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	var status := ResourceSaver.save(packed, path)
	if status != OK: push_error("Cannot create " + path)
	return status == OK
