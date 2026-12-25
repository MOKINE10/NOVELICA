@tool
extends "res://tests/editor_block_review.gd"

const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const ACTIONS := "res://addons/novelica_block/BookTextActions.gd"

# The plugin waits for a filesystem scan, then defers the scene save.
func wait_for_rename_save() -> void:
	var fs := EditorInterface.get_resource_filesystem()
	while fs.is_scanning():
		await get_tree().process_frame
	await settle(3)

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	var book=EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(book)
	await settle(10)
	var actions=find_panel(EditorInterface.get_inspector(),ACTIONS)
	check(actions!=null and actions.book_name_field!=null,"Book inspector shows named folder")
	if actions==null: get_tree().quit(1); return
	var folder: String="res://Assets/Books/Review"+Crypto.new().generate_random_bytes(4).hex_encode()
	Paths.set_root(folder)
	var fresh=load("res://Templates/Book.tscn").instantiate()
	check(Paths.book_name(fresh)=="Book","Use a readable initial scene name before first save")
	fresh.free()
	check(Paths.book_name(book)=="BookDemo","Resolve old scenes with only text_data_directory")
	book.text_data_directory=folder.path_join("BookDemo")
	book.text_subdirectory="BookDemo"
	var identity: String=book.book_id
	var node_name: String=book.name
	book.title="作品タイトル"
	actions._refresh_status()
	check(actions.book_name_field.text=="BookDemo" and actions.save_path_label.text.ends_with(book.text_data_directory),"Legacy saved folder is the initial name")
	actions._show_rename()
	await settle(3)
	for value in ["","../Other","BookDemo","/bad","bad\\path","NUL","bad.","  "]:
		actions.new_name.text=value
		actions._preview_rename(value)
		check(actions.rename_dialog.get_ok_button().disabled,"Reject invalid or unchanged name: "+value)
	var first:=folder.path_join("試作 1")
	actions.new_name.text="試作 1"
	actions._preview_rename(actions.new_name.text)
	check(actions.rename_preview.text.contains("Create a new folder") and actions.rename_preview.text.contains(first),"Confirm creating from missing bundle")
	actions.rename_dialog.get_cancel_button().pressed.emit()
	await settle(2)
	check(not DirAccess.dir_exists_absolute(first) and Paths.book_name(book)=="BookDemo","Cancel does not touch storage")
	actions._show_rename()
	actions.new_name.text="試作 1"
	actions._preview_rename(actions.new_name.text)
	actions.rename_dialog.get_ok_button().pressed.emit()
	await wait_for_rename_save()
	check(FileAccess.file_exists(first.path_join("Book.json")) and Paths.directory_for(book)==first,"Create from the scene when the old folder is missing")
	if not FileAccess.file_exists(first.path_join("Book.json")):
		push_error(actions.rename_preview.text)
		get_tree().quit(1); return
	var extra:=FileAccess.open(first.path_join("notes.txt"),FileAccess.WRITE)
	extra.store_string("untouched"); extra.close()
	var second:=folder.path_join("SuKawaii")
	actions=find_panel(EditorInterface.get_inspector(),ACTIONS)
	actions._show_rename()
	actions.new_name.text="SuKawaii"
	actions._preview_rename(actions.new_name.text)
	check(actions.rename_preview.text.contains("Move the entire linked folder"),"Confirm moving existing folder")
	actions.rename_dialog.get_ok_button().pressed.emit()
	await wait_for_rename_save()
	check(FileAccess.file_exists(Paths.file_path(second,"UI.tscn")) and not FileAccess.file_exists(second.path_join("UI.tscn")) and not DirAccess.dir_exists_absolute(Paths.ui_folder(first)),"The UI scene moves along, outside Assets")
	check(not DirAccess.dir_exists_absolute(first) and FileAccess.get_file_as_string(second.path_join("notes.txt"))=="untouched","Folder move includes extra files")
	check(Paths.root()==folder and book.book_id==identity and book.name==node_name and book.title=="作品タイトル","Root, identity, node and title remain independent")
	var saved=ResourceLoader.load(book.scene_file_path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	check(saved.text_subdirectory=="SuKawaii" and saved.text_data_directory==second and saved.book_id==identity,"Scene persists new link and ID")
	saved.free()
	var text:=Text.new()
	var first_section: String=book.first_section_id
	book.first_section_id="missing-section"
	check(not text.rename_book(book,"Broken") and Paths.directory_for(book)==second and not DirAccess.dir_exists_absolute(folder.path_join("Broken")) and not DirAccess.dir_exists_absolute(Paths.ui_folder(folder.path_join("Broken"))) and FileAccess.file_exists(Paths.file_path(second,"UI.tscn")) and FileAccess.file_exists(second.path_join("Book.json")),"Invalid content rolls back folder and link")
	book.first_section_id=first_section
	check(text.rename_book(book,"sukawaii") and text.rename_book(book,"SuKawaii"),"Case-only changes are safe on the current filesystem: "+text.error)
	var restored=text.load_book(second)
	check(restored!=null and restored.book_id==identity and restored.title==book.title and Paths.book_name(restored)=="SuKawaii","Open TXT restores the named Book")
	if restored!=null: restored.free()
	var guard=find_panel(EditorInterface.get_base_control().get_tree().root,"res://addons/novelica_block/PlaybackGuard.gd")
	check(guard.reasons(book).is_empty(),"Rename leaves Book ready for playback: "+str(guard.reasons(book)))
	DirAccess.make_dir_recursive_absolute(folder.path_join("Taken"))
	check(not text.rename_book(book,"Taken") and Paths.directory_for(book)==second,"Do not merge into an existing directory")
	DirAccess.make_dir_recursive_absolute(Paths.ui_folder(folder.path_join("TakenUi")))
	check(not text.rename_book(book,"TakenUi") and Paths.directory_for(book)==second and not DirAccess.dir_exists_absolute(folder.path_join("TakenUi")),"Do not merge into the UI of another Book")
	var section_file: String=JSON.parse_string(FileAccess.get_file_as_string(second.path_join("Book.json"))).sections[0].scenario
	var external:=FileAccess.open(second.path_join(section_file),FileAccess.WRITE)
	external.store_string("external edit"); external.close()
	check(not text.rename_book(book,"Other") and text.error.contains("outside") and FileAccess.get_file_as_string(second.path_join(section_file))=="external edit","Protect external changes")
	check(not DirAccess.dir_exists_absolute(folder.path_join("Other")) and Paths.directory_for(book)==second,"Failed rename keeps old path")
	print("Book rename editor checks: %s (%d failures)"%["PASS" if failures==0 else "FAIL",failures])
	get_tree().quit(0 if failures==0 else 1)
