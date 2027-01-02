@tool
extends EditorInspectorPlugin

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")

const Design = preload("res://addons/novelica_block/Design.gd")
const DesignLinks = preload("res://addons/novelica_block/DesignLinks.gd")
const LookPanel = preload("res://addons/novelica_block/LookPanel.gd")
const ElementLook = preload("res://addons/novelica_block/ElementLook.gd")
const StyledElement = preload("res://addons/novelica_block/StyledElement.gd")
const BasicLook = preload("res://addons/novelica_block/BasicLook.gd")
const ElementTitle = preload("res://addons/novelica_block/ElementTitle.gd")
const ElementNames = preload("res://addons/novelica_block/ElementNames.gd")
const Heading = preload("res://addons/novelica_block/Heading.gd")
const PropertyRows = preload("res://addons/novelica_block/PropertyRows.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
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
const Arguments = preload("res://addons/novelica_block/Arguments.gd")
const Functions = preload("res://addons/novelica_block/Functions.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const AudioControls = preload("res://addons/novelica_block/AudioControls.gd")
const SegmentActions = preload("res://addons/novelica_block/SegmentActions.gd")
const SectionActions = preload("res://addons/novelica_block/SectionActions.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Actions = preload("res://addons/novelica_block/BlockActions.gd")
const Objects = preload("res://addons/novelica_block/InspectorObjects.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const OpacityEditor = preload("res://addons/novelica_block/OpacityEditor.gd")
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
# While the Inspector is made: whether Events, the place and Look are there.
var _done := false
# The settings of the seek bar, which the UI around it keeps.
const SEEK_BAR := [["follow_text_window", "Follow Text Window"], ["text_window_label", "Text Window Label"], ["seek_bar_height", "Line Above Window", SeekLine.new],
	["seek_preview", "Seek Preview"], ["seek_number_place", "Number Place"], ["seek_picture_place", "Picture Place"], ["seek_grab_height", "Grab Height"]]
# {type: {property: label}} Where the author reads another name than the scene keeps.
const LABELS := {"Toast": {"fade": "Fade Duration"}, "Slides": {"fade": "Fade Duration"}, "Panel": {"duration": "Motion Duration"}, "StoryPanel": {"duration": "Motion Duration"}, "InputPanel": {"duration": "Motion Duration"}}

func _can_handle(object: Object) -> bool:
	return object is Group or object is Route or object is Block or object is Entry or object is Section or object is Segment or object is Book or object is UiControl or object is Design or object is Control and object.get_parent() is Design or _is_kit(object) or _is_game(object) or object is GameScreen or object is GameBook or object is NovelicaUI or object is NovelicaSlide or PlaceEditor.can_place(object) or object is Control and object.is_inside_tree() and PlaceEditor.root_of(object) != null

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
	_put(look)

# Look of an element in a scene which is being edited.
func _add_look(element: Control, folder: String, seek_ui: Node = null) -> void:
	var scene := EditorInterface.get_edited_scene_root()
	if scene == null or element != scene and not scene.is_ancestor_of(element): return
	var look := ElementLook.new()
	look.setup(scene, StyledElement.new(element, folder, seek_ui), history)
	_put(look)

# Godot would translate the words which it happens to know, and only those. Every
# setting has the same name in all languages, as in the guides.
func _put(control: Control) -> void:
	control.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_custom_control(control)

func _add_title(name_of: String) -> void:
	var title := ElementTitle.new()
	title.setup(name_of)
	_put(title)

# An element of NOVELICA. Its own settings come first.
func _is_own_element(object: Object) -> bool:
	return object is Control and object.is_inside_tree() and PlaceEditor.root_of(object) != null and Elements.SCRIPTS.has(Elements.type_of(object))

func _is_text(object: Object) -> bool: return object is Label and PlaceEditor.can_place(object) and BasicLook.fits(object)

# What every element has, in this order: Events, its place, Look.
func _add_element(object: Object) -> void:
	if EventsEditor.can_edit(object):
		var events := EventsEditor.new()
		events.node = object
		events.history = history
		_put(events)
		_put(Divider.new())
	if PlaceEditor.can_place(object):
		var place := PlaceEditor.new()
		place.node = object
		place.history = history
		_put(place)
		_put(Divider.new())
	if _is_kit(object):
		var book: Node = object
		while book != null and not book is Book: book = book.get_parent()
		_add_look(object, book.text_data_directory if book != null else "")
	elif ElementLook.OWN.has(Elements.type_of(object)) and _is_own_element(object):
		_put(ElementLook.rows(object, ElementLook.OWN[Elements.type_of(object)], history, "Look"))
	elif PlaceEditor.can_place(object) and BasicLook.fits(object):
		var look := BasicLook.new()
		look.history = history
		look.setup(object)
		_put(look)
	var seek_ui := _seek_bar_ui(object)
	if seek_ui != null and object != seek_ui:
		var book := seek_ui.get_parent()
		_add_look(object, book.text_data_directory if book is Book else "", seek_ui)

# The settings of the scripts are done when the first class of Godot comes. Its
# heading, which is already there, goes below what is added here.
func _parse_category(object: Object, category: String) -> void:
	if object is NovelicaUI and not ClassDB.class_exists(category):
		_put(Heading.new(Heading.HIDE))
		return
	if not _is_own_element(object): return
	if not ClassDB.class_exists(category):
		_put(Heading.new(Heading.HIDE))
		return
	if _done: return
	_done = true
	_put(Heading.new(Heading.BELOW))
	_add_element(object)

func _parse_begin(object: Object) -> void:
	_done = false
	if object is NovelicaUI: _add_title("UI")
	elif object is Control and object.is_inside_tree() and PlaceEditor.root_of(object) != null and not ElementNames.about(ElementNames.of(object)).is_empty(): _add_title(ElementNames.of(object))
	if object is Game or object is GameScreen or object is GameBook or object is NovelicaUI:
		var tools := ScreenTools.new()
		tools.history = history
		if object is Game: tools.setup_player(object)
		elif object is GameScreen: tools.setup_screen(object)
		elif object is GameBook: tools.setup_book(object)
		else: tools.setup_ui(object)
		_put(tools)
	if _is_game(object):
		var links := DesignLinks.new()
		links.history = history
		links.setup(DesignLinks.Data.UiStyle.names(), "")
		_put(links)
		if desk != null:
			var translations := ScreenTranslationTools.new()
			translations.screens = desk
			_put(translations)
	if object is Control and object.is_inside_tree() and PlaceEditor.root_of(object) != null:
		var shown := ShownEditor.new()
		shown.node = object
		shown.history = history
		_put(shown)
		var opacity := OpacityEditor.new()
		opacity.node = object
		opacity.history = history
		_put(opacity)
		if object.name == &"SeekBar" and _seek_bar_ui(object) != null:
			_put(ElementLook.rows(_seek_bar_ui(object), SEEK_BAR, history))
	if _is_text(object): _put(ElementLook.rows(object, [["text", "Text"]], history))
	# Others, such as an entry of a Block, are no nodes.
	if object is Node and not _is_own_element(object): _add_element(object)
	if object is Design or object is Book:
		var links := DesignLinks.new()
		links.history = history
		if object is Design: links.setup_design(object)
		else: links.setup(DesignLinks.Data.UiStyle.names(), object.text_data_directory)
		_put(links)
		if object is Design: _add_design_look(object, [])
	elif object is Control and object.get_parent() is Design and object in object.get_parent()._nodes.values():
		_add_design_look(object.get_parent(), [object.get_parent()._nodes.find_key(object)])
	if object is Entry and object.kind == "main_text":
		var windows := WindowDefaults.new()
		windows.setup(null, object, history)
		_put(windows)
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
		_put(text_actions)
		_put(Divider.new())
	if object is Section or object is Book or object is Group or object is Route:
		var actions := SectionActions.new()
		actions.book_mode = object is Book
		actions.section = object
		actions.history = history
		_put(actions)
	if object is Book or object is Game:
		var variables := VariableTable.new()
		variables.book = object
		variables.history = history
		_put(variables)
	if object is Book:
		var styles := TextNames.new()
		styles.book = object
		styles.history = history
		_put(styles)
		var translations := TranslationTools.new()
		translations.book = object
		translations.history = history
		_put(translations)
	if object is Segment:
		var actions := SegmentActions.new()
		actions.segment = object
		actions.history = history
		_put(actions)
		if Arguments.owner_of(object) == object:
			var arguments := Arguments.new()
			arguments.segment = object
			arguments.history = history
			_put(arguments)
		var functions := Functions.new()
		functions.segment = object
		functions.history = history
		_put(functions)
		var controls := AudioControls.new()
		controls.segment = object
		controls.history = history
		_put(controls)
	if object is Block:
		var actions := Actions.new()
		actions.block = object
		actions.history = history
		_put(actions)

func _label_of(object: Object, name: String) -> String:
	if object is NovelicaSlide:
		return {"design": "Style", "se": "SE", "se_volume": "SE Volume", "se_offset": "SE Offset"}.get(name, "")
	if object is Game and name == "dialog_design": return "Dialog Style"
	return LABELS.get(Elements.type_of(object), {}).get(name, "") if object is Control else ""

func _parse_property(object: Object, _type: Variant.Type, name: String, _hint: PropertyHint, _hint_string: String, _usage: int, _wide: bool) -> bool:
	if object is Block and name in ["objects", "bg_image", "ui_controls", "wait"]:
		_put(Divider.new())
	if object is Entry and name in ["fade_in", "window_fade_in"]:
		add_property_editor(name, FadeDirection.new(), false, "Direction")
		return true
	# These stand among the rows of NOVELICA.
	if object is NovelicaUI: return name == "follow_text_window" or name == "text_window_label" or name.begins_with("seek_")
	if name == "text" and _is_text(object): return true
	if _is_own_element(object):
		if name in ["sizing", "press_sound"] or ElementLook.OWN.get(Elements.type_of(object), []).any(func(item): return item[0] == name): return true
	var label: String = _label_of(object, name)
	if not label.is_empty():
		if _creating_duration_editor: return false
		_creating_duration_editor = true
		var renamed := EditorInspector.instantiate_property_editor(object, _type, name, _hint, _hint_string, _usage)
		_creating_duration_editor = false
		add_property_editor(name, renamed, false, label)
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
		if picker != null: picker.history = history
	if picker != null:
		add_property_editor(name, picker)
		if object is Entry and object.kind == "character" and name == "accessory_name":
			var defaults := CharacterDefaultsButton.new()
			defaults.entry = object
			defaults.history = history
			_put(defaults)
		return true
	if name != "objects":
		return false
	var list := Objects.new()
	list.block = object
	list.history = history
	list.fold_state = fold_state
	list.entry_selected.connect(func(entry: Resource): entry_selected.emit(entry))
	_current = weakref(list)
	_put(list)
	return true

func focus_entry(block: Control, entry: Resource) -> void:
	if _current != null:
		var list = _current.get_ref()
		if is_instance_valid(list) and list.is_inside_tree() and list.block == block:
			list.focus_entry(entry)
