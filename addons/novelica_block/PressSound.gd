@tool
extends HBoxContainer
# The sound of an element when it is pressed: that of its style, or its own.
const StyledElement = preload("res://addons/novelica_block/StyledElement.gd")

var history: EditorUndoRedoManager
var element: StyledElement
# The Design which shows the element. It knows the sound of the style.
var design: Control
var press_sound: AudioStream:
	get:
		if element.node.press_sound != null: return element.node.press_sound
		for rule in design.rule_list():
			if rule.name.get_slice("/", 1) == "sound": return design.get(rule.name)
		return null
var row: EditorProperty
var _dot := Label.new()
var _back := Button.new()
var _shown := []
var _since := 0.0

func _init() -> void:
	_dot.text = "●"
	_dot.tooltip_text = "Only this element has this value."
	_dot.mouse_filter = MOUSE_FILTER_STOP
	add_child(_dot)
	_back.text = "↺"
	_back.flat = true
	_back.tooltip_text = "As in the style again."
	_back.pressed.connect(func(): put(null))

func _ready() -> void: _build.call_deferred()

func _build() -> void:
	if row != null or not is_inside_tree() or not is_instance_valid(design): return
	row = EditorInspector.instantiate_property_editor(self, TYPE_OBJECT, "press_sound", PROPERTY_HINT_RESOURCE_TYPE, "AudioStream", PROPERTY_USAGE_EDITOR)
	row.set_object_and_property(self, "press_sound")
	row.label = "Press Sound"
	row.selectable = false
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	row.property_changed.connect(func(_property, value, _field, _changing): put(value))
	add_child(row)
	add_child(_back)
	refresh()

func _process(delta: float) -> void:
	_since += delta
	if _since < 0.25 or row == null or not is_instance_valid(design) or not element.is_there(): return
	_since = 0.0
	refresh()

func refresh() -> void:
	var own: bool = element.node.press_sound != null
	_dot.modulate = get_theme_color("accent_color", "Editor") if own else Color.TRANSPARENT
	_back.visible = own
	var sound := press_sound
	if _shown == [sound]: return
	_shown = [sound]
	row.update_property()

func put(value: AudioStream) -> void:
	history.create_action("Press Sound of %s" % element.node.name, UndoRedo.MERGE_DISABLE, element.node)
	history.add_do_property(element.node, "press_sound", value)
	history.add_undo_property(element.node, "press_sound", element.node.press_sound)
	history.commit_action()
	refresh()
