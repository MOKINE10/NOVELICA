@tool
extends "res://tests/editor_block_review.gd"

const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Command = preload("res://Runtime/Godot/UI/UiControl.gd")
const WINDOWS := "res://addons/novelica_block/WindowDefaults.gd"
const OBJECTS := "res://addons/novelica_block/InspectorObjects.gd"

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	var book=EditorInterface.get_edited_scene_root()
	var block=book.get_node("Bell/Segment1/Block1")
	var other=book.get_node("Bell/Segment1/Block2").objects[0]
	var main=block.objects[0]
	var first_layer: int=main.layer
	var previous: int=main.font_size
	other.font_color=Color.CORAL
	EditorInterface.edit_node(block)
	await settle(10)
	var inspector=EditorInterface.get_inspector()
	var list=find_panel(inspector,OBJECTS)
	var timeline=find_panel(EditorInterface.get_base_control())
	var settings=find_panel(list.cards[0],WINDOWS)
	var undo: UndoRedo=timeline.history.get_history_undo_redo(timeline.history.get_object_history_id(block))
	check(settings!=null and not settings.choose.disabled,"Window defaults are available on a Book Main Text card")
	if settings==null: get_tree().quit(1); return
	var body=list.cards[0].editors.fade_in
	var window=list.cards[0].editors.window_fade_in
	check(window.fade_in.button_pressed and not window.fade_out.button_pressed and window.fade_in.button_group==window.fade_out.button_group,"Window starts with one direction selected")
	window.fade_out.pressed.emit()
	await settle()
	check(window.fade_out.button_pressed and not window.fade_in.button_pressed and not main.window_fade_in and main.fade_in,"Window Fade Out is independent of body Fade")
	undo.undo()
	await settle()
	check(window.fade_in.button_pressed and not window.fade_out.button_pressed and main.window_fade_in,"Undo restores the selection")
	body.fade_out.pressed.emit()
	await settle()
	check(not main.fade_in and main.window_fade_in and body.fade_out.button_pressed and not body.fade_in.button_pressed,"Body Fade Out is independent")
	body.fade_in.pressed.emit()
	await settle()
	check(main.fade_in and not body.fade_out.button_pressed,"Switching back to Fade In clears Fade Out")
	main.font_size=previous+10
	main.font_color=Color.YELLOW
	await settle()
	settings.register_button.pressed.emit()
	await settle()
	check(settings.dialog.visible and settings.dialog.dialog_text.contains("Main"),"Registration requires confirmation")
	settings.dialog.get_cancel_button().pressed.emit()
	check(other.font_size==previous,"Cancel keeps inherited settings")
	settings.register_button.pressed.emit()
	settings.dialog.get_ok_button().pressed.emit()
	await settle()
	check(other.font_size==main.font_size and other.font_color==Color.CORAL,"Only inherited properties track the new defaults")
	check(book.text_window_defaults.Main.font_size==main.font_size and not book.text_window_defaults.Main.has("text"),"Book stores static defaults")
	undo.undo()
	await settle()
	check(other.font_size==previous and book.text_window_defaults.Main.font_size==previous,"Undo restores defaults and inherited fields")
	undo.redo()
	await settle()
	check(other.font_size==main.font_size,"Redo reapplies inherited fields")
	list._kind.selected=3
	list._add()
	await settle()
	check(block.objects.back().layer==21 and main.layer==first_layer,"An occupied layer is skipped without editing existing entries")
	settings=find_panel(list.cards.back(),WINDOWS)
	settings._select(1)
	check(settings.message.visible and block.objects.back().display_name!="Main","Duplicate name is rejected")
	list._remove(block.objects.size()-1)
	await settle()
	var target=book.get_node("Sprint/Segment1/Block1")
	var empty: Array[NovelicaBlockEntry]=[]
	target.objects=empty
	var command=Command.new()
	command.sync_text_window_appearance=true
	target.ui_controls.assign([command])
	EditorInterface.edit_node(target)
	await settle(10)
	list=find_panel(inspector,OBJECTS)
	timeline._kind.selected=3
	timeline._add()
	await settle()
	check(target.objects[0].layer==20,"Timeline starts Main Text at Layer 20")
	undo.undo()
	await settle()
	list=find_panel(inspector,OBJECTS)
	list._kind.selected=3
	list._add()
	await settle()
	var added=target.objects[0]
	check(added.layer==20,"Inspector starts Main Text at Layer 20")
	added.text="台詞"
	added.speaker="話者"
	added.offset=1.3
	added.window_fade_enabled=true
	added.window_fade_in=false
	added.window_fade_duration=0.7
	added.slide_enabled=true
	added.layer=0
	added.display_name="別窓"
	command.text_window_label="別窓"
	await settle()
	settings=find_panel(list.cards[0],WINDOWS)
	settings.register_button.pressed.emit()
	settings.dialog.get_ok_button().pressed.emit()
	await settle()
	check(book.text_window_defaults["別窓"].layer==0,"Explicit Layer 0 is supported")
	var picker_index: int=-1
	for i in settings.choose.item_count:
		if settings.choose.get_item_metadata(i)=="Main": picker_index=i
	check(picker_index>0,"Select a named window")
	settings.choose.item_selected.emit(picker_index)
	await settle()
	check(added.display_name=="Main" and added.layer==20 and added.font_size==main.font_size,"Apply selects window name and static settings")
	check(added.text=="台詞" and added.speaker=="話者" and added.offset==1.3 and added.slide_enabled and added.window_fade_enabled and not added.window_fade_in,"Dialogue and effects survive applying defaults")
	check(target.ui_controls[0].text_window_label=="Main","Explicit sync reference follows selection")
	undo.undo()
	await settle()
	check(added.display_name=="別窓" and target.ui_controls[0].text_window_label=="別窓" and added.layer==0,"Undo includes sync and layer")
	undo.redo()
	await settle()
	list._add()
	await settle()
	var second=target.objects[1]
	second.display_name="Second"
	await settle()
	command=target.ui_controls[0]
	EditorInterface.edit_resource(command)
	await settle(10)
	var picker=find_property_editor(inspector,"text_window_label")
	check(picker!=null and picker.choose.item_count==3,"Only this Block's two windows plus automatic choice")
	if picker==null: get_tree().quit(1); return
	picker.choose.item_selected.emit(2)
	await settle()
	check(command.text_window_label=="Second","Picker saves the exact label")
	second.display_name="Renamed"
	await settle()
	check(picker.choose.get_item_text(picker.choose.selected).contains("Missing") and command.text_window_label=="Second","Stale label remains visible and unchanged")
	picker.choose.item_selected.emit(0)
	await settle()
	check(command.text_window_label.is_empty(),"Automatic choice saves an empty label")
	picker.choose.item_selected.emit(2)
	await settle()
	var text:=Text.new()
	var folder: String="/tmp/novelica-window-"+Crypto.new().generate_random_bytes(6).hex_encode()
	check(text.save_book(book,folder),"Save defaults and commands: "+text.error)
	var loaded=text.load_book(folder)
	check(loaded!=null,"Reload named defaults: "+text.error)
	if loaded!=null:
		var saved=loaded.get_node("Sprint").get_segments()[0].get_blocks()[0]
		check(saved.objects[0].font_size==main.font_size and saved.objects[0].text=="台詞" and saved.objects[0].window_fade_enabled and not saved.objects[0].window_fade_in,"Window Fade Out and text roundtrip")
		check(loaded.text_window_defaults["別窓"].layer==0 and saved.ui_controls[0].text_window_label=="Renamed","Named window defaults and selected command roundtrip")
		loaded.free()
	target.objects=empty
	await settle()
	check(picker.choose.item_count==2 and picker.choose.get_item_text(0).contains("None"),"No windows keeps the missing choice and automatic option")
	print("Window editor checks: %s (%d failures)"%["PASS" if failures==0 else "FAIL",failures])
	get_tree().quit(0 if failures==0 else 1)
