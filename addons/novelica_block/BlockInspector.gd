@tool
extends EditorInspectorPlugin

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const BookTextActions = preload("res://addons/novelica_block/BookTextActions.gd")
const UiControl = preload("res://Runtime/Godot/UI/UiControl.gd")
const UiTargetPicker = preload("res://addons/novelica_block/UiTargetPicker.gd")
const TextWindowPicker = preload("res://addons/novelica_block/TextWindowPicker.gd")
const WindowDefaults = preload("res://addons/novelica_block/WindowDefaults.gd")
const FadeDirection = preload("res://addons/novelica_block/FadeDirection.gd")
const SectionLink = preload("res://addons/novelica_block/SectionLink.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Group = preload("res://Runtime/Godot/Book/Group.gd")
const Route = preload("res://Runtime/Godot/Book/Route.gd")
const TranslationTools = preload("res://addons/novelica_block/TranslationTools.gd")
const TextNames = preload("res://addons/novelica_block/TextNames.gd")
const VariableTable = preload("res://addons/novelica_block/VariableTable.gd")
const Functions = preload("res://addons/novelica_block/Functions.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const AudioControls = preload("res://addons/novelica_block/AudioControls.gd")
const SegmentActions = preload("res://addons/novelica_block/SegmentActions.gd")
const SectionActions = preload("res://addons/novelica_block/SectionActions.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Actions = preload("res://addons/novelica_block/BlockActions.gd")
const Objects = preload("res://addons/novelica_block/InspectorObjects.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const AssetPicker = preload("res://addons/novelica_block/AssetPicker.gd")
const CharacterPicker = preload("res://addons/novelica_block/CharacterPicker.gd")
const CharacterDefaultsButton = preload("res://addons/novelica_block/CharacterDefaultsButton.gd")
signal entry_selected(entry: Resource)
var history: EditorUndoRedoManager
var fold_state: Dictionary = {}
var _current: WeakRef
var _creating_duration_editor := false

func _can_handle(object: Object) -> bool:
	return object is Group or object is Route or object is Block or object is Entry or object is Section or object is Segment or object is Book or object is UiControl

func _parse_begin(object: Object) -> void:
	if object is Entry and object.kind == "main_text":
		var windows := WindowDefaults.new()
		windows.setup(null, object, history)
		add_custom_control(windows)
	if object is Group or object is Route or object is Book or object is Section or object is Segment or object is Block:
		var text_actions := BookTextActions.new()
		text_actions.context = object
		var ancestor: Node = object
		while ancestor != null:
			if ancestor is Book:
				text_actions.book = ancestor
				break
			ancestor = ancestor.get_parent()
		text_actions.history = history
		add_custom_control(text_actions)
	if object is Section or object is Book or object is Group or object is Route:
		var actions := SectionActions.new()
		actions.book_mode = object is Book
		actions.section = object
		actions.history = history
		add_custom_control(actions)
	if object is Book:
		var variables := VariableTable.new()
		variables.book = object
		variables.history = history
		add_custom_control(variables)
		var styles := TextNames.new()
		styles.book = object
		styles.history = history
		add_custom_control(styles)
		var translations := TranslationTools.new()
		translations.book = object
		translations.history = history
		add_custom_control(translations)
	if object is Segment:
		var actions := SegmentActions.new()
		actions.segment = object
		actions.history = history
		add_custom_control(actions)
		var functions := Functions.new()
		functions.segment = object
		functions.history = history
		add_custom_control(functions)
		var controls := AudioControls.new()
		controls.segment = object
		controls.history = history
		add_custom_control(controls)
	if object is Block:
		var actions := Actions.new()
		actions.block = object
		actions.history = history
		add_custom_control(actions)

func _parse_property(object: Object, _type: Variant.Type, name: String, _hint: PropertyHint, _hint_string: String, _usage: int, _wide: bool) -> bool:
	if object is Entry and name in ["fade_in", "window_fade_in"]:
		add_property_editor(name, FadeDirection.new(), false, "Direction")
		return true
	if object is UiControl:
		if name == "text_window_label":
			add_property_editor(name, TextWindowPicker.new(), false, "Text Window Label")
			return true
		if name == "target_path":
			add_property_editor(name, UiTargetPicker.new(), false, "UI Element")
			return true
		return false
	if name in ["first_section_id", "next_section_id"] and (object is Book or object is Section):
		add_property_editor(name,SectionLink.new(),false,"First Section" if name=="first_section_id" else "Next Section")
		return true
	if (object is Block and name == "bg_duration") or (object is Group and name == "bgm_fade_out"):
		# The factory invokes inspector plugins too; let the nested call use the default editor.
		if _creating_duration_editor:
			return false
		_creating_duration_editor = true
		var editor := EditorInspector.instantiate_property_editor(object, _type, name, _hint, _hint_string, _usage)
		_creating_duration_editor = false
		add_property_editor(name, editor, false, "BGM Fade Out" if object is Group else "Fade Duration")
		return true
	var picker := CharacterPicker.create_for(name)
	if picker == null:
		picker = AssetPicker.create_for(name)
	if picker != null:
		add_property_editor(name, picker)
		if object is Entry and object.kind == "character" and name == "accessory_name":
			var defaults := CharacterDefaultsButton.new()
			defaults.entry = object
			defaults.history = history
			add_custom_control(defaults)
		return true
	if name != "objects":
		return false
	var list := Objects.new()
	list.block = object
	list.history = history
	list.fold_state = fold_state
	list.entry_selected.connect(func(entry: Resource): entry_selected.emit(entry))
	_current = weakref(list)
	add_custom_control(list)
	return true

func focus_entry(block: Control, entry: Resource) -> void:
	if _current != null:
		var list = _current.get_ref()
		if is_instance_valid(list) and list.is_inside_tree() and list.block == block:
			list.focus_entry(entry)
