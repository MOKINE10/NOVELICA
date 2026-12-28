@tool
extends EditorProperty
# Whether the style or the place of an element decides its size. The node keeps
# the word Design from before the styles were called so.
const VALUES := ["Design", "Fit Node"]
const NAMES := ["Style", "Fit Node"]
var choose := OptionButton.new()

func _init() -> void:
	for title in NAMES: choose.add_item(title)
	choose.tooltip_text = "Style takes the size from the style, and the place only says where the middle is. Fit Node fills the place."
	choose.item_selected.connect(func(index): emit_changed(get_edited_property(), VALUES[index]))
	add_child(choose)
	add_focusable(choose)

func _update_property() -> void: choose.select(VALUES.find(get_edited_object().get(get_edited_property())))
