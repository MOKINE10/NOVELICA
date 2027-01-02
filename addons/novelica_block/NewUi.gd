@tool
extends ConfirmationDialog
# Adds an element to the UI of a Book or to a screen. It is a node like any other.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const Names = preload("res://addons/novelica_block/ElementNames.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
# What can be added, by what it is for.
const GROUPS := {
	"Show": ["Text", "ValueText", "Image", "Box", "Gauge", "ClickMark", "Toast", "Log"],
	"Buttons": ["Button", "StartButton", "ContinueButton", "OpenScreenButton", "BackButton", "TitleButton", "QuitButton", "SegmentButton", "LinkButton", "ImageButton", "ResetSettingsButton", "HideButton", "SkipButton"],
	"Inputs": ["Choice", "PressButton", "Slider", "Toggle", "TextInput", "Dropdown", "FreeMap", "Form", "ScenePicker"],
	"Windows": ["Panel", "StoryPanel", "InputPanel"],
	"Arrange": ["List", "Row", "Column", "Grid", "Group", "Effect"],
	"Playback": ["PlaybackButtons"],
	"Settings": ["SpeedSlider", "TextSpeedSlider", "VolumeSlider", "UiScaleSlider", "SettingToggle", "LanguageButtons"],
	"Lists": ["BookList", "BookmarkList", "Gallery", "Encyclopedia", "PageText", "Slides"]}
# The names of the files, where they differ.
const TYPES := {"PressButton": "Press"}
const LARGE := Vector2(1200, 700)
const SIZES := {"Panel": Vector2(960, 540), "StoryPanel": Vector2(960, 540), "InputPanel": Vector2(960, 540), "Text": Vector2(480, 60), "ValueText": Vector2(480, 60), "Image": Vector2(320, 320), "Box": Vector2(320, 320), "List": Vector2(480, 540),
	"Group": Vector2(480, 270), "Effect": Vector2(480, 270), "ClickMark": Vector2(34, 24), "Toast": Vector2(480, 160), "Form": Vector2(1640, 960), "FreeMap": Vector2(1920, 1080), "ScenePicker": Vector2(1470, 878),
	"BookList": LARGE, "BookmarkList": LARGE, "Gallery": LARGE, "Encyclopedia": LARGE, "PageText": LARGE, "Slides": LARGE, "Log": LARGE}

# The Root of the UI, or the screen.
var parent: Node
var history: EditorUndoRedoManager
var _kind: OptionButton
var _name: LineEdit
var _message: Label

func _init() -> void:
	title = "New UI"
	ok_button_text = "Create"

func _ready() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	add_child(box)
	_label(box, "Kind")
	_kind = OptionButton.new()
	_kind.fit_to_longest_item = false
	_kind.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for group in GROUPS:
		var kinds := kinds_in(group, parent)
		if kinds.is_empty(): continue
		_kind.add_separator(group)
		for kind in kinds: _kind.add_item(kind)
	_kind.select(1)
	_kind.item_selected.connect(func(_index): _show())
	box.add_child(_kind)
	_label(box, "Name")
	_name = LineEdit.new()
	_name.tooltip_text = "Functions, buttons and scripts find it by this name."
	_name.text_changed.connect(func(_text): _check())
	register_text_enter(_name)
	box.add_child(_name)
	_message = _label(box, "")
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(420, 0)
	confirmed.connect(func():
		var made := create(parent, _kind.get_item_text(_kind.selected), _name.text, history)
		if made != null: EditorInterface.edit_node(made)
		queue_free())
	canceled.connect(queue_free)
	_show()

func _label(box: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	box.add_child(label)
	return label

func _show() -> void:
	var kind := _kind.get_item_text(_kind.selected)
	_name.text = kind if not parent.has_node(NodePath(kind)) else ""
	_check()

func _check() -> void:
	var problem := problem_of(parent, _name.text)
	get_ok_button().disabled = not problem.is_empty()
	_message.text = problem if not problem.is_empty() and not _name.text.is_empty() else Names.about(_kind.get_item_text(_kind.selected))

# Those which the place can have. A screen has no story around it.
static func kinds_in(group: String, into: Node) -> Array:
	var on_screen := Actions.layer_of(into) == null
	return GROUPS[group].filter(func(kind):
		var type: String = TYPES.get(kind, kind)
		return type in UiFile.ON_SCREENS if on_screen else type not in UiFile.ONLY_ON_SCREENS)

static func problem_of(parent: Node, name_of: String) -> String:
	if name_of.strip_edges().is_empty(): return "Enter a name."
	if name_of != name_of.validate_node_name() or not UiScreens.valid_name(name_of): return "A name must not have one of " + " ".join(UiScreens.FORBIDDEN)
	return "%s is already there." % name_of if parent.has_node(NodePath(name_of)) else ""

static func create(parent: Node, kind: String, name_of: String, history: EditorUndoRedoManager) -> Node:
	if not problem_of(parent, name_of).is_empty(): return null
	var made: Control = Elements.new()._create(TYPES.get(kind, kind))
	if "sizing" in made: made.sizing = "Design"
	if kind == "Text": made.text = name_of
	made.name = name_of
	# In the middle of the screen.
	made.size = SIZES.get(kind, Vector2(320, 80))
	if parent is Control and parent.size.x > 0 and parent.size.y > 0: made.size = made.size.min(parent.size)
	made.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	history.create_action("New UI", UndoRedo.MERGE_DISABLE, parent)
	history.add_do_method(parent, "add_child", made)
	history.add_do_method(made, "set_owner", parent.owner if parent.owner != null else parent)
	history.add_do_reference(made)
	history.add_undo_method(parent, "remove_child", made)
	history.commit_action()
	return made
