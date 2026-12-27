@tool
extends RefCounted
# An element with a style and with values of its own, as Look edits it. The seek
# bar keeps both at the UI around it.
const UiStyle = preload("res://Core/UI/UiStyle.gd")
# The rows of Look by the words of Style.json, where they differ.
const LOOKS := {"align": "text_align", "thickness": "padding", "offset": "knob_offset"}
const RULES := {"image_on": "mark_images", "image_off": "mark_images", "mark_on": "marks", "mark_off": "marks", "horizontal": "align", "vertical": "align"}

var node: Control
var holder: Object
var folder := ""
var _frame := ""
var _design := &"design"
var _changes := &"changes"

# seek_ui: the UI whose seek bar the element is, or null.
func _init(element: Control, of_folder: String, seek_ui: Node = null) -> void:
	node = element
	folder = of_folder
	holder = element if seek_ui == null else seek_ui
	if seek_ui != null:
		_frame = "SeekBar"
		_design = &"seek_bar_design"
		_changes = &"seek_bar_changes"
	else: _frame = UiStyle.frame_of(element.design_name())

func is_there() -> bool: return is_instance_valid(node) and is_instance_valid(holder)
func can_be_none() -> bool: return holder == node and node.can_be_none()
# Whether its place and not its style decides its size.
func fills() -> bool: return holder == node and (node.get("sizing") == "Fit Node" or node.design == UiStyle.NONE)
func design() -> String: return _frame + str(mini(holder.get(_design), UiStyle.DESIGNS[_frame]))
func changes() -> Dictionary: return holder.get(_changes)
# The styles to choose from, by their numbers.
func numbers() -> Array: return range(0 if can_be_none() else 1, UiStyle.DESIGNS[_frame] + 1)
func title(number: int) -> String: return "None" if number == UiStyle.NONE else _frame + str(number)

func put_changes(history: EditorUndoRedoManager, title_of: String, value: Dictionary, merge := UndoRedo.MERGE_DISABLE) -> void:
	history.create_action(title_of, merge, node)
	history.add_do_property(holder, _changes, value)
	history.add_undo_property(holder, _changes, changes())
	history.commit_action()

func put_design(history: EditorUndoRedoManager, number: int) -> void:
	history.create_action("Style of %s" % node.name, UndoRedo.MERGE_DISABLE, node)
	history.add_do_property(holder, _design, number)
	history.add_undo_property(holder, _design, holder.get(_design))
	# Without a style it is as large as its node, which so far may only have had
	# the room which the style needs.
	if number == UiStyle.NONE:
		if node.get_parent() is Container:
			history.add_do_property(node, "custom_minimum_size", node.size)
			history.add_undo_property(node, "custom_minimum_size", node.custom_minimum_size)
		else:
			history.add_do_method(node, "set_position", node.position)
			history.add_do_method(node, "set_size", node.size)
			for side in ["left", "top", "right", "bottom"]: history.add_undo_property(node, "offset_" + side, node.get("offset_" + side))
	history.commit_action()

# Where the changes keep the value of a row.
static func _place(path: String) -> Array:
	var parts := path.split("/")
	if parts[0] != "look": return [parts[0], RULES.get(parts[1], parts[1])]
	if parts[2] == "all":
		if parts[3] == "size": return [parts[1], "size"]
		if parts[3] == "height": return [parts[1], "min_size"]
		return [parts[1], "look", LOOKS.get(parts[3], parts[3])]
	return [parts[1], "look", parts[2]] + ([] if parts[3] == "same" else [parts[3]])

static func _find(value: Variant, place: Array) -> Variant:
	for key in place:
		if not value is Dictionary or not value.has(key): return null
		value = value[key]
	return value

# Whether the row shows a value of this element alone.
func owns(path: String) -> bool:
	if _find(changes(), _place(path)) != null: return true
	return path.ends_with("/normal/text_color") and _find(changes(), [path.get_slice("/", 1), "look", "text_color"]) != null

# The changes without the value of a row. A fill goes as a whole.
func without(path: String) -> Dictionary:
	var result := changes().duplicate(true)
	var place := _place(path)
	if path.begins_with("look/") and place.size() == 4 and place[3] in ["color", "image"]:
		var state: Dictionary = result[place[0]].look[place[2]]
		result[place[0]].look[place[2]] = {"text_color": state.text_color} if state.has("text_color") else {}
	else:
		var inner: Variant = _find(result, place.slice(0, -1))
		if inner is Dictionary: inner.erase(place[-1])
		if path.ends_with("/normal/text_color"): _find(result, [place[0], "look"]).erase("text_color")
	return _filled(result)

static func _filled(value: Dictionary) -> Dictionary:
	var result := {}
	for key in value:
		var inner: Variant = _filled(value[key]) if value[key] is Dictionary else value[key]
		if not inner is Dictionary or not inner.is_empty(): result[key] = inner
	return result
