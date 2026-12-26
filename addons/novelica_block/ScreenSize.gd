@tool
extends ConfirmationDialog
# Chooses the size for which a work is drawn: for a new player, or for one whose
# screens are already there. Those are then placed again, in one step.
const Fit = preload("res://Core/Layout/ScreenFit.gd")
const Place = preload("res://Core/Layout/ScreenPlace.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const SIZES := {"16:9   1920 × 1080": [1920, 1080], "16:9   1280 × 720": [1280, 720], "16:9   3840 × 2160": [3840, 2160], "16:10   1920 × 1200": [1920, 1200], "4:3   1440 × 1080": [1440, 1080], "21:9   2560 × 1080": [2560, 1080],
	"9:16   1080 × 1920": [1080, 1920], "3:4   1080 × 1440": [1080, 1440]}
const CUSTOM := "Custom"
# Lengths of the elements, besides those which say so with px.
const LENGTHS := ["picture_height"]
const SHOWN := 12

var player: Node
var history: EditorUndoRedoManager
var _choose: OptionButton
var _width: SpinBox
var _height: SpinBox
var _report: Label

static func picker(size: Vector2i, changed: Callable) -> Array:
	var row := HBoxContainer.new()
	var choose := OptionButton.new()
	for name_of in SIZES: choose.add_item(name_of)
	choose.add_item(CUSTOM)
	var width := SpinBox.new()
	var height := SpinBox.new()
	for number in [width, height]:
		number.min_value = 100
		number.max_value = Fit.LARGEST
		number.suffix = "px"
	width.value = size.x
	height.value = size.y
	var show := func():
		var known := SIZES.values().find([int(width.value), int(height.value)])
		choose.select(known if known >= 0 else SIZES.size())
	var next := func(_value):
		show.call()
		changed.call()
	width.value_changed.connect(next)
	height.value_changed.connect(next)
	choose.item_selected.connect(func(index):
		if index >= SIZES.size(): return
		width.value = SIZES.values()[index][0]
		height.value = SIZES.values()[index][1])
	show.call()
	for control in [choose, width, height]: row.add_child(control)
	return [row, width, height, choose]

func _init() -> void:
	title = "Change Screen Size"
	ok_button_text = "Change"

func _ready() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	add_child(box)
	var parts := picker(player.screen_size, _show)
	box.add_child(parts[0])
	_width = parts[1]
	_height = parts[2]
	_choose = parts[3]
	_report = Label.new()
	_report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report.custom_minimum_size = Vector2(560, 0)
	box.add_child(_report)
	confirmed.connect(func():
		apply(player, chosen(), history)
		queue_free())
	canceled.connect(queue_free)
	_show()

func chosen() -> Vector2i: return Vector2i(int(_width.value), int(_height.value))

func _show() -> void:
	get_ok_button().disabled = chosen() == player.screen_size
	var found := plan(player, chosen())
	var lines := []
	if chosen() == player.screen_size: lines.append("This is the size now.")
	elif not is_equal_approx(found.factor, 1.0): lines.append("Every size and distance is multiplied by %s." % String.num(found.factor, 4))
	else: lines.append("Every element keeps its size and its distance to the side from which it is measured. What is stretched follows the screen.")
	for item in [["Outside the screen", found.outside], ["On top of each other", found.overlapping]]:
		if item[1].is_empty(): continue
		lines.append("\n%s: %d" % [item[0], item[1].size()])
		lines.append_array(item[1].slice(0, SHOWN))
		if item[1].size() > SHOWN: lines.append("…")
	lines.append("\nThe scenes of the Books do not change. A Book which is drawn for another size is fitted into the screen. The window size of this project changes too. Undo brings everything back.")
	_report.text = "\n".join(lines)

# What changes and what the author has to look at. Nothing is touched.
#   changes: [node, property, value]
static func plan(player: Node, size: Vector2i) -> Dictionary:
	var before := Vector2(player.screen_size)
	var next := Vector2(size)
	var result := {"factor": minf(next.x, next.y) / minf(before.x, before.y), "changes": [], "outside": [], "overlapping": []}
	for screen in player._screens():
		var found := []
		_walk(screen, Rect2(Vector2.ZERO, before), Rect2(Vector2.ZERO, next), result.factor, "", result.changes, found)
		if not is_equal_approx(result.factor, 1.0): result.changes.append([screen, "icon_size", screen.icon_size * result.factor])
		for i in found.size():
			var item: Dictionary = found[i]
			var where := "%s / %s" % [screen.name, item.name]
			if Rect2(Vector2.ZERO, before).grow(1.0).encloses(item.before) and not Rect2(Vector2.ZERO, next).grow(1.0).encloses(item.after): result.outside.append(where)
			for other in found.slice(i + 1):
				if _meet(item.after, other.after) and not _meet(item.before, other.before): result.overlapping.append("%s, %s" % [where, other.name])
	return result

# Whether they share more than an edge.
static func _meet(one: Rect2, other: Rect2) -> bool:
	var both := one.abs().intersection(other.abs())
	return both.size.x > 2.0 and both.size.y > 2.0

static func _walk(parent: Node, before: Rect2, after: Rect2, factor: float, path: String, changes: Array, found: Array) -> void:
	for child in parent.get_children():
		if not child is Control: continue
		var was: Rect2 = Rect2(child.position, child.size)
		var next := Rect2(was.position * factor, was.size * factor)
		var offset: Array = Places.offset_of(child).map(func(item): return item * factor)
		if not parent is Container:
			var anchor := Places.anchor_of(child)
			was = Places.rect_of(child, before.size)
			var sides := Place.rect(anchor, offset, [after.size.x, after.size.y])
			# The room which the contents need grows with everything else.
			next = Rect2(sides[0], sides[1], maxf(sides[2], was.size.x * factor if anchor[0] == anchor[2] else 0.0), maxf(sides[3], was.size.y * factor if anchor[1] == anchor[3] else 0.0))
			if not is_equal_approx(factor, 1.0):
				for i in 4: changes.append([child, "offset_" + Places.SIDES[i], offset[i]])
		if not is_equal_approx(factor, 1.0): _lengths(child, factor, changes)
		was.position += before.position
		next.position += after.position
		var holds: bool = child.get_child_count() > 0
		if not holds: found.append({"name": path + str(child.name), "before": was, "after": next})
		_walk(child, was, next, factor, path + str(child.name) + "/", changes, found)

static func _lengths(node: Control, factor: float, changes: Array) -> void:
	if node.custom_minimum_size != Vector2.ZERO: changes.append([node, "custom_minimum_size", node.custom_minimum_size * factor])
	for property in node.get_property_list():
		if not property.usage & PROPERTY_USAGE_STORAGE: continue
		var name_of: String = property.name
		var value: Variant = node.get(name_of)
		if name_of.begins_with("theme_override_font_sizes/") or name_of.begins_with("theme_override_constants/") and not name_of.ends_with("outline_size"):
			if value != null: changes.append([node, name_of, maxi(1, roundi(value * factor)) if value > 0 else 0])
		elif property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and (name_of in LENGTHS or property.hint_string.contains("suffix:px")): changes.append([node, name_of, value * factor])

static func apply(player: Node, size: Vector2i, history: EditorUndoRedoManager) -> void:
	var found := plan(player, size)
	var before: Vector2i = player.screen_size
	var usual := Fit.usual([before.x, before.y])
	var next := Fit.usual([size.x, size.y])
	history.create_action("Change Screen Size", UndoRedo.MERGE_DISABLE, player)
	history.add_do_method(player, "use_size", size)
	history.add_undo_method(player, "use_size", before)
	# Limits which nobody has changed go with the shape.
	for key in ["narrowest", "widest", "min_window"]:
		if player.get(key) != Vector2(usual[key][0], usual[key][1]): continue
		history.add_do_property(player, key, Vector2(next[key][0], next[key][1]))
		history.add_undo_property(player, key, player.get(key))
	for change in found.changes:
		history.add_do_property(change[0], change[1], change[2])
		history.add_undo_property(change[0], change[1], change[0].get(change[1]))
	history.add_do_method(player, "place_again")
	history.add_undo_method(player, "place_again")
	history.commit_action()
