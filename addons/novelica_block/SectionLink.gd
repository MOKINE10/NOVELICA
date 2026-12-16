@tool
extends EditorProperty
var choose: OptionButton
func _init() -> void:
	choose = OptionButton.new()
	add_child(choose)
	add_focusable(choose)
	choose.item_selected.connect(func(index: int): emit_changed(get_edited_property(),choose.get_item_metadata(index)))
func _update_property() -> void:
	var object = get_edited_object()
	if object == null:return
	var book = object if object.has_method("get_sections") else object.get_parent()
	choose.clear()
	choose.add_item("[End]" if get_edited_property()=="next_section_id" else "[Select Section]")
	choose.set_item_metadata(0,"")
	var value: String = object.get(get_edited_property())
	var selected := 0
	if book != null and book.has_method("get_sections"):
		for section in book.get_sections():
			choose.add_item(str(section.name) + (" — " + section.title if not section.title.is_empty() else ""))
			var index := choose.item_count-1
			choose.set_item_metadata(index,section.section_id)
			if section.section_id==value:selected=index
	if selected==0 and not value.is_empty():
		choose.add_item("(Missing) " + value)
		selected=choose.item_count-1
		choose.set_item_metadata(selected,value)
	choose.select(selected)
