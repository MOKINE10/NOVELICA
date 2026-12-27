@tool
extends EditorInspectorPlugin

const Design = preload("res://addons/novelica_block/Design.gd")
const DesignLinks = preload("res://addons/novelica_block/DesignLinks.gd")
const LookPanel = preload("res://addons/novelica_block/LookPanel.gd")
const ElementLook = preload("res://addons/novelica_block/ElementLook.gd")
const StyledElement = preload("res://addons/novelica_block/StyledElement.gd")
const BasicLook = preload("res://addons/novelica_block/BasicLook.gd")
const SeekLine = preload("res://addons/novelica_block/SeekLine.gd")
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Game = preload("res://Runtime/Godot/Game/Player.gd")
const GameScreen = preload("res://Runtime/Godot/Game/Screen.gd")
const GameBook = preload("res://Runtime/Godot/Game/BookEntry.gd")
const ScreenTools = preload("res://addons/novelica_block/ScreenTools.gd")
const PlaceEditor = preload("res://addons/novelica_block/PlaceEditor.gd")
const BookTextActions = preload("res://addons/novelica_block/BookTextActions.gd")
const UiControl = preload("res://Runtime/Godot/UI/UiControl.gd")
const UiTargetPicker = preload("res://addons/novelica_block/UiTargetPicker.gd")
const EventsEditor = preload("res://addons/novelica_block/EventsEditor.gd")
const ActionTarget = preload("res://addons/novelica_block/ActionTarget.gd")
const TextWindowPicker = preload("res://addons/novelica_block/TextWindowPicker.gd")
const WindowDefaults = preload("res://addons/novelica_block/WindowDefaults.gd")
const FadeDirection = preload("res://addons/novelica_block/FadeDirection.gd")
const SectionLink = preload("res://addons/novelica_block/SectionLink.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Group = preload("res://Runtime/Godot/Book/Group.gd")
const Route = preload("res://Runtime/Godot/Book/Route.gd")
const ScreenTranslationTools = preload("res://addons/novelica_block/ScreenTranslationTools.gd")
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
const ShownEditor = preload("res://addons/novelica_block/ShownEditor.gd")
const AssetPicker = preload("res://addons/novelica_block/AssetPicker.gd")
const CharacterPicker = preload("res://addons/novelica_block/CharacterPicker.gd")
const CharacterDefaultsButton = preload("res://addons/novelica_block/CharacterDefaultsButton.gd")
signal entry_selected(entry: Resource)
var history: EditorUndoRedoManager
var fold_state: Dictionary = {}
var _current: WeakRef
# Shows the screens in the 2D view.
var desk: Node
var _creating_duration_editor := false

func _can_handle(object: Object) -> bool:
	return object is Group or object is Route or object is Block or object is Entry or object is Section or object is Segment or object is Book or object is UiControl or object is Design or object is Control and object.get_parent() is Design or _is_kit(object) or _is_game(object) or object is GameScreen or object is GameBook or object is NovelicaUI or PlaceEditor.can_place(object) or object is Control and object.is_inside_tree() and PlaceEditor.root_of(object) != null

func _is_game(object: Object) -> bool:
	return object is Game and not object.screens_file.is_empty()

func _is_kit(object: Object) -> bool:
	return object is Control and object.has_method("design_name") and not object.design_name().is_empty()

# The UI of a Book for itself and its seek bar. Null for everything else.
func _seek_bar_ui(object: Object) -> NovelicaUI:
	if object is NovelicaUI: return object
	if not object is Control or object.name != &"SeekBar" or object.get_parent() == null: return null
	return object.get_parent().get_parent() as NovelicaUI

func _add_design_look(design: Design, parts: Array) -> void:
	var look := LookPanel.new()
	look.history = history
	look.setup(design, parts)
	add_custom_control(look)

# Look of an element in a scene which is being edited.
func _add_look(element: Control, folder: String, seek_ui: Node = null) -> void:
	var scene := EditorInterface.get_edited_scene_root()
	if scene == null or element != scene and not scene.is_ancestor_of(element): return
	var look := ElementLook.new()
	look.setup(scene, StyledElement.new(element, folder, seek_ui), history)
	add_custom_control(look)

func _parse_begin(object: Object) -> void:
	if object is Game or object is GameScreen or object is GameBook or object is NovelicaUI:
		var tools := ScreenTools.new()
		tools.history = history
		if object is Game: tools.setup_player(object)
		elif object is GameScreen: tools.setup_screen(object)
		elif object is GameBook: tools.setup_book(object)
		else: tools.setup_ui(object)
		add_custom_control(tools)
	if _is_game(object):
		var links := DesignLinks.new()
		links.history = history
		links.setup(DesignLinks.Data.UiStyle.names(), "")
		add_custom_control(links)
		if desk != null:
			var translations := ScreenTranslationTools.new()
			translations.screens = desk
			add_custom_control(translations)
	if object is Control and object.is_inside_tree() and PlaceEditor.root_of(object) != null:
		var shown := ShownEditor.new()
		shown.node = object
		shown.history = history
		add_custom_control(shown)
	if EventsEditor.can_edit(object):
		var events := EventsEditor.new()
		events.node = object
		events.history = history
		add_custom_control(events)
	if PlaceEditor.can_place(object):
		var place := PlaceEditor.new()
		place.node = object
		place.history = history
		add_custom_control(place)
	if _is_kit(object):
		var book: Node = object
		while book != null and not book is Book: book = book.get_parent()
		_add_look(object, book.text_data_directory if book != null else "")
	elif PlaceEditor.can_place(object) and BasicLook.fits(object):
		var look := BasicLook.new()
		look.history = history
		look.setup(object)
		add_custom_control(look)
	if object is Design or object is Book:
		var links := DesignLinks.new()
		links.history = history
		if object is Design: links.setup_design(object)
		else: links.setup(DesignLinks.Data.UiStyle.names(), object.text_data_directory)
		add_custom_control(links)
		if object is Design: _add_design_look(object, [])
	elif object is Control and object.get_parent() is Design and object in object.get_parent()._nodes.values():
		_add_design_look(object.get_parent(), [object.get_parent()._nodes.find_key(object)])
	var seek_ui := _seek_bar_ui(object)
	if seek_ui != null:
		var book := seek_ui.get_parent()
		var folder: String = book.text_data_directory if book is Book else ""
		if object != seek_ui: _add_look(object, folder, seek_ui)
		else:
			var links := DesignLinks.new()
			links.history = history
			links.setup_seek_bar(seek_ui, folder)
			add_custom_control(links)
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
	if object is Book or object is Game:
		var variables := VariableTable.new()
		variables.book = object
		variables.history = history
		add_custom_control(variables)
	if object is Book:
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
	if object is NovelicaUI and name == "seek_bar_height":
		add_property_editor(name, SeekLine.new(), false, "Line Above Window")
		return true
	if object is NovelicaUI and name == "seek_knob_zoom":
		add_property_editor(name, SeekLine.new(true), false, "Knob Zoom While Held")
		return true
	if object is UiControl:
		if name == "text_window_label":
			add_property_editor(name, TextWindowPicker.new(), false, "Text Window Label")
			return true
		if name == "target_path":
			add_property_editor(name, UiTargetPicker.new(), false, "UI Element")
			return true
		return false
	if object is NovelicaSegmentButton or object is NovelicaOpenScreenButton:
		if name not in ["screen", "segment"]: return false
		add_property_editor(name, ActionTarget.new(), false, name.capitalize())
		return true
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
