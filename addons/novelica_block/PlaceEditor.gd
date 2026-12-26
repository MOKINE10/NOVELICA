@tool
extends VBoxContainer
# From where an element is measured, and how far away it is. Choosing another
# side or corner does not move the element.
const Place = preload("res://Core/Layout/ScreenPlace.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const WINDOW := Place.Fit.TEXT_WINDOW
const STRETCHES := {"No": "", "Horizontal": "x", "Vertical": "y", "Both": "both"}
const PROPERTIES := ["layout_mode", "anchors_preset", "anchor_left", "anchor_top", "anchor_right", "anchor_bottom", "offset_left", "offset_top", "offset_right", "offset_bottom",
	"grow_horizontal", "grow_vertical", "metadata/novelica_from"]

var node: Control
var history: EditorUndoRedoManager
var _points := {}
var _window: Button
var _stretch: OptionButton
var _numbers: GridContainer
var _shown := {}
var _setting := false

# The screen of a player or the UI of a Book around a node, or null.
static func root_of(node: Node) -> Node:
	var parent := node.get_parent()
	while parent != null:
		if parent.has_method("is_element_root") or parent.name == "Root" and parent.get_parent() is NovelicaUILayer: return parent
		parent = parent.get_parent()
	return null

static func can_place(object: Object) -> bool:
	return object is Control and not object is Container and object.is_inside_tree() and object.get_parent() != null and not object.get_parent() is Container and root_of(object) != null \
		or object is Container and object.is_inside_tree() and not object.get_parent() is Container and root_of(object) != null

func _follows() -> bool: return Places.lies_on_window(node)

func _ready() -> void:
	if _follows():
		var label := Label.new()
		label.text = "Lies on the text window. Turn off Follow Text Window of the UI to place it by hand."
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
		set_process(false)
		return
	var row := HBoxContainer.new()
	add_child(row)
	var label := Label.new()
	label.text = "Measured From"
	label.tooltip_text = "The distance to this side or corner stays the same on a screen of another shape."
	label.mouse_filter = MOUSE_FILTER_PASS
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var grid := GridContainer.new()
	grid.columns = 3
	row.add_child(grid)
	for y in ["top", "", "bottom"]:
		for x in ["left", "", "right"]:
			var from: String = "center" if x.is_empty() and y.is_empty() else "_".join([y, x].filter(func(part): return not part.is_empty()))
			var point := _toggle("●", from.capitalize(), func(): choose(from, Places.stretch_of(node)))
			point.custom_minimum_size = Vector2(28, 24)
			_points[from] = point
			grid.add_child(point)
	if node.get_viewport() != null and root_of(node).name == "Root":
		_window = _toggle("Text Window", "Goes with the text window on a screen of another shape. The distance is measured from the upper left of the screen.", func(): choose(WINDOW, ""))
		add_child(_window)
	row = HBoxContainer.new()
	add_child(row)
	label = Label.new()
	label.text = "Stretch"
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	_stretch = OptionButton.new()
	_stretch.tooltip_text = "Keeps the distance to both ends, so that the size follows the screen."
	for name_of in STRETCHES: _stretch.add_item(name_of)
	_stretch.item_selected.connect(func(index): choose(_from(), STRETCHES.values()[index]))
	row.add_child(_stretch)
	_numbers = GridContainer.new()
	_numbers.columns = 3
	add_child(_numbers)
	_refresh()

func _toggle(text: String, tip: String, action: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.tooltip_text = tip
	result.toggle_mode = true
	result.pressed.connect(action)
	return result

func _process(_delta: float) -> void:
	if is_instance_valid(node) and node.is_inside_tree() and _words() != _shown: _refresh()

func _words() -> Dictionary: return Places.write(node).merged({"auto": Places.from_of(node) == Place.Fit.AUTO})

func _from() -> String:
	var from := Places.from_of(node)
	return from if _points.has(from) else "top_left"

# The size of what the node lies in. The UI of a Book fills the screen.
func frame() -> Vector2:
	var parent := node.get_parent()
	if parent is Control and parent != root_of(node): return parent.size
	var owner_of: Node = parent
	while owner_of != null and not "screen_size" in owner_of: owner_of = owner_of.get_parent()
	return Vector2(owner_of.screen_size) if owner_of != null else Vector2(Place.Fit.BASE[0], Place.Fit.BASE[1])

func _refresh() -> void:
	_shown = _words()
	var from := Places.from_of(node)
	for name_of in _points: _points[name_of].set_pressed_no_signal(from == name_of or from == Place.Fit.AUTO and name_of == "top_left")
	if _window != null: _window.set_pressed_no_signal(from == WINDOW)
	_stretch.select(STRETCHES.values().find(Places.stretch_of(node)))
	for child in _numbers.get_children():
		_numbers.remove_child(child)
		child.queue_free()
	if _shown.has("margin"): _row("Margin", "margin", ["Left", "Top", "Right", "Bottom"] if _shown.stretch == "both" else ["Left", "Right"] if _shown.stretch == "x" else ["Top", "Bottom"])
	var stretch: String = _shown.get("stretch", "")
	if _shown.has("distance"): _row("Distance", "distance", ["X", "Y"], [stretch == "x", stretch == "y"])
	if _shown.has("size"): _row("Size", "size", ["W", "H"], [stretch == "x", stretch == "y"])

func _row(title: String, key: String, names: Array, unused := [false, false, false, false]) -> void:
	for i in names.size():
		if i % 2 == 0:
			var label := Label.new()
			label.text = title if i == 0 else ""
			_numbers.add_child(label)
		var number := SpinBox.new()
		number.prefix = names[i]
		number.suffix = "px"
		number.step = 0.5
		number.min_value = 0 if key == "size" else -Place.Fit.LARGEST
		number.max_value = Place.Fit.LARGEST
		number.value = _shown[key][i]
		number.editable = not unused[i]
		number.size_flags_horizontal = SIZE_EXPAND_FILL
		number.value_changed.connect(func(value): _write(key, i, value))
		_numbers.add_child(number)

func _write(key: String, index: int, value: float) -> void:
	var words := Places.write(node)
	words[key][index] = value
	var sides := Place.read(words)
	apply(sides.anchor, sides.offset, Places.from_of(node) if node.has_meta(Places.FROM) else "", "Place " + str(node.name))

# Measures the element from elsewhere, without moving it.
func choose(from: String, stretch: String) -> void:
	var anchor := Place.anchor_of(from, stretch)
	var rect := Places.rect_of(node, frame())
	apply(anchor, Place.offsets([rect.position.x, rect.position.y, rect.size.x, rect.size.y], anchor, [frame().x, frame().y]), from if stretch.is_empty() else "", "Measure From")

func apply(anchor: Array, offset: Array, from: String, title: String) -> void:
	var before := {}
	for property in PROPERTIES: before[property] = node.get(property)
	# Only what the anchors cannot say.
	var mark: Variant = from if from == WINDOW or from == "top_left" and anchor == [0.0, 0.0, 0.0, 0.0] else null
	var after := {"layout_mode": 1, "anchors_preset": -1, "metadata/novelica_from": mark}
	for i in 4:
		after["anchor_" + Places.SIDES[i]] = anchor[i]
		after["offset_" + Places.SIDES[i]] = offset[i]
	after.grow_horizontal = Places.GROW[anchor[0]] if anchor[0] == anchor[2] and Places.GROW.has(anchor[0]) else GROW_DIRECTION_BOTH
	after.grow_vertical = Places.GROW[anchor[1]] if anchor[1] == anchor[3] and Places.GROW.has(anchor[1]) else GROW_DIRECTION_BOTH
	history.create_action(title, UndoRedo.MERGE_ENDS, node)
	for property in PROPERTIES:
		# These build the Inspector again, which would end typing into it.
		if property in ["layout_mode", "anchors_preset"] and before[property] == after[property]: continue
		history.add_do_property(node, property, after[property])
		history.add_undo_property(node, property, before[property])
	history.commit_action()
	_refresh()
