@tool
extends VBoxContainer
# Settings of a node among the rows of NOVELICA instead of under its class. The
# node may be another than the selected one: the UI keeps those of its seek bar.
# What a setting is and whether it is offered stays with the node.

var history: EditorUndoRedoManager
var target: Object
# [[property, label, a callable which makes another editor or nothing]]
var _items := []
var _rows := []
var _shape := []
var _since := 0.0

func setup(of: Object, items: Array, title := "") -> void:
	target = of
	_items = items
	if title.is_empty(): return
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"HeaderSmall"
	add_child(label)

# Not before the Inspector is done, as in LookPanel.gd.
func _ready() -> void: _build.call_deferred()

func _process(delta: float) -> void:
	_since += delta
	if _since < 0.25 or not is_instance_valid(target) or not is_visible_in_tree(): return
	_since = 0.0
	refresh()

# {property: how Godot would show it}, only those which are offered.
func _offered() -> Dictionary:
	var result := {}
	var names := _items.map(func(item): return item[0])
	for property in target.get_property_list():
		if property.name in names and property.usage & PROPERTY_USAGE_EDITOR: result[property.name] = property
	return result

func _build() -> void:
	if not is_instance_valid(target) or not is_inside_tree(): return
	for row in _rows:
		remove_child(row)
		row.queue_free()
	_rows.clear()
	var offered := _offered()
	_shape = offered.keys()
	for item in _items:
		if not offered.has(item[0]): continue
		var property: Dictionary = offered[item[0]]
		var row: EditorProperty = item[2].call() if item.size() > 2 else EditorInspector.instantiate_property_editor(target, property.type, property.name, property.hint, property.hint_string, property.usage)
		row.set_object_and_property(target, property.name)
		row.label = item[1]
		row.selectable = false
		row.property_changed.connect(func(_property, value, _field, changing): _put(item[0], item[1], value, changing))
		row.resource_selected.connect(func(_path, resource): EditorInterface.edit_resource(resource))
		add_child(row)
		_rows.append(row)
		row.set_meta("shown", _copy(target.get(property.name)))
		row.update_property()

func row_of(property: String) -> EditorProperty:
	for row in _rows:
		if row.get_edited_property() == property: return row
	return null

static func _copy(value: Variant) -> Array: return [value.duplicate() if value is Array else value]

func refresh() -> void:
	if _offered().keys() != _shape:
		_build()
		return
	for row in _rows:
		var value: Variant = target.get(row.get_edited_property())
		if row.get_meta("shown") == [value]: continue
		row.set_meta("shown", _copy(value))
		row.update_property()

func _put(property: String, label: String, value: Variant, _changing: bool) -> void:
	history.create_action("%s of %s" % [label, target.name], UndoRedo.MERGE_ENDS, target)
	history.add_do_property(target, property, value)
	history.add_undo_property(target, property, target.get(property))
	history.commit_action()
	refresh()
