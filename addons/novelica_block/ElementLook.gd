@tool
extends VBoxContainer
# Look at an element itself: which style it has, and what it has otherwise. Only
# this element changes, until its values are applied to the style.
const Design = preload("res://addons/novelica_block/Design.gd")
const LookPanel = preload("res://addons/novelica_block/LookPanel.gd")
const Data = preload("res://addons/novelica_block/DesignData.gd")
const DesignLinks = preload("res://addons/novelica_block/DesignLinks.gd")
const StyledElement = preload("res://addons/novelica_block/StyledElement.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const PropertyRows = preload("res://addons/novelica_block/PropertyRows.gd")
const PressSound = preload("res://addons/novelica_block/PressSound.gd")
const SizingRow = preload("res://addons/novelica_block/SizingRow.gd")
# Settings of an element which only concern its look, and stand here for that.
const OWN := {
	"SpeedSlider": [["icons", "Icons"], ["knob_icon", "Knob Icon"], ["name_place", "Name Place"]],
	"ClickMark": [["image", "Image"], ["image_last", "Image Last"], ["color", "Color"]],
	"SeekBar": [["seek_preview_width", "Preview Width"], ["seek_knob_zoom", "Zoom While Held"]]}

# Writes a style again when that is undone.
static var _writer: Data
var element: StyledElement
var _scene: Node
var _history: EditorUndoRedoManager
var _inside: VBoxContainer
var _choose: OptionButton
var _note: Label
var _apply: Button
var _revert: Button
var _shown := ""

func setup(scene: Node, of: StyledElement, history: EditorUndoRedoManager) -> void:
	_scene = scene
	element = of
	_history = history
	var title := Label.new()
	title.text = "Look"
	title.theme_type_variation = &"HeaderSmall"
	add_child(title)
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Style"
	row.add_child(label)
	_choose = OptionButton.new()
	for number in element.numbers(): _choose.add_item(element.title(number), number)
	_choose.size_flags_horizontal = SIZE_EXPAND_FILL
	_choose.item_selected.connect(func(index): element.put_design(_history, _choose.get_item_id(index)))
	row.add_child(_choose)
	add_child(row)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)
	if element.holder == element.node: add_child(rows(element.node, [["sizing", "Sizing", SizingRow.new]], history))
	_inside = VBoxContainer.new()
	add_child(_inside)
	var own: Array = OWN.get(Elements.type_of(element.node), [])
	if not own.is_empty(): add_child(rows(element.holder, own, history))
	var buttons := HBoxContainer.new()
	add_child(buttons)
	_apply = _button(buttons, "Apply to Style", _apply_to_style)
	_revert = _button(buttons, "Revert All", func(): element.put_changes(_history, "Revert All of %s" % element.node.name, {}))
	_revert.tooltip_text = "Everything is as in the style again."
	_show()

static func rows(target: Object, items: Array, manager: EditorUndoRedoManager, title := "") -> PropertyRows:
	var result := PropertyRows.new()
	result.history = manager
	result.setup(target, items, title)
	return result

func _button(into: Container, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(action)
	into.add_child(button)
	return button

func _process(_delta: float) -> void:
	if not is_instance_valid(_scene) or not element.is_there(): return
	if element.design() != _shown: _show()
	var plain := element.changes().is_empty()
	if _revert.disabled != plain: _revert.disabled = plain
	if _apply.disabled != (plain or _none()): _apply.disabled = plain or _none()

func _none() -> bool: return UiStyle.is_none(_shown)

func _show() -> void:
	_shown = element.design()
	for child in _inside.get_children():
		_inside.remove_child(child)
		child.queue_free()
	_choose.select(_choose.get_item_index(int(_shown.right(1))))
	var count := _scene.find_children("*", "Control", true, false).filter(func(node): return node.has_method("design_name") and node.design_name() == _shown).size()
	_note.text = "Draws nothing by itself. The whole place of the element takes presses." if _none() else "%d elements in this scene have this style. Changes here are only for this one." % maxi(1, count)
	_apply.tooltip_text = "Moves the changes into %s%s, for all elements which have it." % [_shown, "" if element.folder.is_empty() else " of " + element.folder.get_file()]
	var design := Design.of_element(element)
	_inside.add_child(design)
	if element.holder == element.node and element.node.has_method("_has_buttons") and element.node._has_buttons():
		var sound := PressSound.new()
		sound.history = _history
		sound.element = element
		sound.design = design
		_inside.add_child(sound)
	var look := LookPanel.new()
	look.history = _history
	look.setup(design, [])
	_inside.add_child(look)
	if _none(): return
	var links := DesignLinks.new()
	links.history = _history
	links.setup([_shown], element.folder)
	_inside.add_child(links)

func _apply_to_style() -> void:
	if _writer == null: _writer = Data.new()
	_writer.error = ""
	var before: Variant = Data.entry(element.folder, _shown)
	_writer.save(element.folder, _shown, UiStyle.merged(Data.Styles.at(element.folder).data.designs[_shown], element.changes()))
	if not _writer.error.is_empty():
		push_error(_writer.error)
		EditorInterface.get_editor_toaster().push_toast(_writer.error, 2)
		return
	_history.create_action("Apply to %s" % _shown, UndoRedo.MERGE_DISABLE, element.node)
	_history.add_do_method(_writer, "put_entry", element.folder, _shown, Data.entry(element.folder, _shown))
	_history.add_undo_method(_writer, "put_entry", element.folder, _shown, before)
	_history.add_do_property(element.holder, element._changes, {})
	_history.add_undo_property(element.holder, element._changes, element.changes())
	_history.commit_action()
