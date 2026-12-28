@tool
extends ConfirmationDialog
# Adds an element to the UI of a Book or to a screen. It is a node like any other.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
# What can be added, by what it is for.
const GROUPS := {
	"Show": {"Text": "A line of text, also with the value of a variable.", "Image": "A picture.", "Box": "A plain colored area.",
		"Gauge": "Shows the value of a variable.", "ClickMark": "Shows that the text waits for a click.", "Toast": "The place where short messages appear."},
	"Buttons": {"Button": "Tells that it is pressed. What happens then is chosen under its Events.", "StartButton": "Begins the first Book.", "ContinueButton": "Goes on from the newest bookmark.",
		"OpenScreenButton": "Opens a screen of the NovelicaPlayer.", "BackButton": "Closes this screen.", "TitleButton": "Goes to the title.", "QuitButton": "Ends the game.",
		"SegmentButton": "Goes to a Segment.", "LinkButton": "Opens a page in the browser.", "ImageButton": "Shows a picture large.", "ResetSettingsButton": "Puts the settings of the player back.",
		"HideButton": "Hides the texts and the UI until the next click.", "SkipButton": "Skips a video while that is possible."},
	"Inputs": {"Choice": "Takes one of several answers.", "PressButton": "Takes a press, a long press or many presses as an answer.", "Slider": "Takes a number.", "Toggle": "Takes on or off.", "TextInput": "Takes a text.",
		"Dropdown": "Takes one entry of a long list.", "FreeMap": "Takes a place on a picture.", "Form": "Asks several questions on pages.", "ScenePicker": "Takes a scene which has been read. It belongs into an InputPanel."},
	"Windows": {"Panel": "Holds other elements, which come and go together.", "StoryPanel": "A Panel for which the story waits while the player has it open.", "InputPanel": "Takes several inputs together."},
	"Arrange": {"List": "Places what lies in it one after the other, and scrolls.", "Row": "Places what lies in it side by side.", "Column": "Places what lies in it one below the other.", "Grid": "Places what lies in it in rows and columns.",
		"Group": "Holds other elements where they are.", "Effect": "Lets what lies in it appear softly or pulse."},
	"Playback": {"PlaybackButtons": "Back, again, pause and next."},
	"Settings": {"SpeedSlider": "The speed of the playback.", "TextSpeedSlider": "The speed of the characters.", "VolumeSlider": "A volume.", "UiScaleSlider": "The size of the texts and buttons in the story.",
		"SettingToggle": "The full screen, or an effect on and off.", "LanguageButtons": "The language."},
	"Lists": {"BookList": "The Books to choose from.", "BookmarkList": "The bookmarks, to save or to load.", "Gallery": "Pictures, which can be locked.", "Encyclopedia": "An index and what has been chosen in it.",
		"PageText": "A long text with pictures, which scrolls.", "Slides": "Logos and notices one after another."}}
# The names of the files, where they differ.
const TYPES := {"PressButton": "Press"}
const LARGE := Vector2(1200, 700)
const SIZES := {"Panel": Vector2(960, 540), "StoryPanel": Vector2(960, 540), "InputPanel": Vector2(960, 540), "Text": Vector2(480, 60), "Image": Vector2(320, 320), "Box": Vector2(320, 320), "List": Vector2(480, 540),
	"Group": Vector2(480, 270), "Effect": Vector2(480, 270), "ClickMark": Vector2(34, 24), "Toast": Vector2(480, 160), "Form": Vector2(1640, 960), "FreeMap": Vector2(1920, 1080), "ScenePicker": Vector2(1470, 878),
	"BookList": LARGE, "BookmarkList": LARGE, "Gallery": LARGE, "Encyclopedia": LARGE, "PageText": LARGE, "Slides": LARGE}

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
	_message.text = problem if not problem.is_empty() and not _name.text.is_empty() else about(_kind.get_item_text(_kind.selected))

# Those which the place can have. A screen has no story around it.
static func kinds_in(group: String, into: Node) -> Array:
	var on_screen := Actions.layer_of(into) == null
	return GROUPS[group].keys().filter(func(kind):
		var type: String = TYPES.get(kind, kind)
		return type in UiFile.ON_SCREENS if on_screen else type not in UiFile.ONLY_ON_SCREENS)

static func about(kind: String) -> String:
	for group in GROUPS:
		if GROUPS[group].has(kind): return GROUPS[group][kind]
	return ""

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
