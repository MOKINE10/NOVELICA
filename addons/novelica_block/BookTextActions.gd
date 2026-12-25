@tool
extends VBoxContainer
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const PlaybackGuard = preload("res://addons/novelica_block/PlaybackGuard.gd")
var book: Control
var context: Node
var history: EditorUndoRedoManager
var status: Label
var book_name_field: LineEdit
var script_root_label: Label
var save_path_label: Label
var rename_dialog: ConfirmationDialog
var new_name: LineEdit
var rename_preview: Label
var _rename_source := ""
var _rename_link := ""
var folder_dialog: EditorFileDialog
var confirm: ConfirmationDialog
var _loading := false
var _pending: Node
var _poll := 0.0

func _ready() -> void:
	if book!=null and context==book: _add_book_settings()
	var row := HBoxContainer.new()
	add_child(row)
	for caption in ["Save TXT","Reload TXT","Open TXT…"]:
		var button := Button.new()
		button.text=caption
		button.disabled=book==null
		button.tooltip_text="Update the entire owning Book, including all Sections, Segments and Blocks."
		button.pressed.connect(_save if caption=="Save TXT" else (_reload if caption=="Reload TXT" else _open))
		row.add_child(button)
	status=Label.new()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	folder_dialog=EditorFileDialog.new()
	folder_dialog.file_mode=EditorFileDialog.FILE_MODE_OPEN_DIR
	folder_dialog.access=EditorFileDialog.ACCESS_FILESYSTEM
	folder_dialog.dir_selected.connect(_folder_selected)
	add_child(folder_dialog)
	confirm=ConfirmationDialog.new()
	confirm.title="Reload Book from TXT"
	confirm.ok_button_text="Reload TXT"
	confirm.confirmed.connect(_apply_pending)
	confirm.canceled.connect(_discard_pending)
	add_child(confirm)
	_refresh_status()

func _add_book_settings() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var caption := Label.new()
	caption.text="Book Name"
	row.add_child(caption)
	book_name_field=LineEdit.new()
	book_name_field.editable=false
	book_name_field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	book_name_field.tooltip_text="The TXT folder name. Use Rename Book to change it. Title is independent."
	row.add_child(book_name_field)
	var rename_button := Button.new()
	rename_button.text="Rename Book…"
	rename_button.pressed.connect(_show_rename)
	row.add_child(rename_button)
	script_root_label=Label.new()
	script_root_label.tooltip_text="Project Settings → Novelica → Text → Script Root"
	save_path_label=Label.new()
	for label in [script_root_label,save_path_label]:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	rename_dialog=ConfirmationDialog.new()
	rename_dialog.title="Rename Book"
	rename_dialog.ok_button_text="Rename Book"
	rename_dialog.dialog_hide_on_ok=false
	rename_dialog.confirmed.connect(_rename)
	add_child(rename_dialog)
	var form := VBoxContainer.new()
	rename_dialog.add_child(form)
	var prompt := Label.new()
	prompt.text="New Book Name"
	form.add_child(prompt)
	new_name=LineEdit.new()
	new_name.text_changed.connect(_preview_rename)
	form.add_child(new_name)
	rename_preview=Label.new()
	rename_preview.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	form.add_child(rename_preview)

func _show_rename() -> void:
	_rename_source=Paths.directory_for(book)
	_rename_link=Text.linked_folder(book)
	new_name.text=Paths.book_name(book)
	_preview_rename(new_name.text)
	rename_dialog.popup_centered(Vector2i(580,260))
	new_name.grab_focus()
	new_name.select_all()

func _preview_rename(value: String) -> void:
	var problem := Text.rename_problem(book,value)
	rename_dialog.get_ok_button().disabled=not problem.is_empty()
	var message := "Current path: "+_rename_source+"\n"
	if not problem.is_empty():
		rename_preview.text=message+problem
		return
	message+="New path: "+Paths.root().path_join(value)+"\n\n"
	if _rename_link.is_empty():
		message+="Create a new folder from this scene. Existing folders will stay in place."
	else:
		message+="Move the entire linked folder, including any extra files."
		if Paths.ui_folder(_rename_source)!=_rename_source: message+=" The UI folder moves with it."
	rename_preview.text=message+"\nSave the entire Book and scene? Title, Book ID and scene name will stay the same."

func _rename() -> void:
	if not is_instance_valid(book) or not rename_dialog.visible: return
	if _rename_source!=Paths.directory_for(book) or _rename_link!=Text.linked_folder(book):
		_show_rename()
		return
	var text := Text.new()
	if not text.rename_book(book,new_name.text):
		rename_preview.text=text.error
		_refresh_status()
		return
	rename_dialog.hide()
	book.text_sync_error=""
	EditorInterface.mark_scene_as_unsaved()
	_refresh_status()
	_save_renamed_scene(book,EditorInterface.get_edited_scene_root())

static func _save_renamed_scene(target: Node, scene: Node) -> void:
	# The Inspector may be replaced while the filesystem is scanning.
	# Refresh the moved UI.tscn before the editor collects scene groups on save.
	var filesystem := EditorInterface.get_resource_filesystem()
	filesystem.scan()
	while filesystem.is_scanning():
		await EditorInterface.get_base_control().get_tree().process_frame
	if not is_instance_valid(target) or not is_instance_valid(scene): return
	if EditorInterface.get_edited_scene_root()==scene and (target==scene or scene.is_ancestor_of(target)):
		PlaybackGuard.save_linked_scene.call_deferred(target)

func _process(delta: float) -> void:
	_poll+=delta
	if _poll>=1.0:
		_poll=0.0
		_refresh_status()

func _refresh_status() -> void:
	if not is_instance_valid(book): status.text="Open this scope inside a Book to use TXT operations."; return
	var folder:=Paths.directory_for(book)
	if book_name_field!=null:
		if book_name_field.text!=Paths.book_name(book): book_name_field.text=Paths.book_name(book)
		script_root_label.text="Script Root: "+Paths.root()
		save_path_label.text="Save Path: "+folder
		if rename_dialog.visible: return
	if not book.text_sync_error.is_empty(): status.text=book.text_sync_error; return
	if folder.is_empty(): status.text="Set Project Settings > Novelica > Text > Script Root."; return
	if folder!=book.text_data_directory or not FileAccess.file_exists(folder.path_join("Book.json")):
		status.text="Entire Book — Save TXT to: "+folder if context!=book else "Entire Book — Not linked at this path."
		return
	var text:=Text.new()
	var files:=text.read_files(folder)
	if not text.error.is_empty(): status.text=text.error; return
	var changed: bool = Text.hashes(files)!=book.text_sync_hashes
	if context==book:
		status.text="External changes — use Reload TXT." if changed else "Entire Book — Linked"
		if not _only_godot.is_empty(): status.text+="\nNot in UI.json, only in Godot: "+", ".join(_only_godot)
	else:
		status.text=("External changes — use Reload TXT.\n" if changed else "Entire Book — ")+folder

# Parts of the UI which the last save could not write to UI.json.
var _only_godot := PackedStringArray()

func _save() -> void:
	if not is_instance_valid(book): return
	var folder:=Paths.directory_for(book)
	if folder.is_empty(): _refresh_status(); return
	if save_to(folder): PlaybackGuard.save_linked_scene.call_deferred(book)

func save_to(folder: String) -> bool:
	var text:=Text.new()
	var success:=text.save_book(book,folder)
	book.text_sync_error=text.error
	_only_godot=text.only_godot
	if success:
		if Paths.root()!=folder.get_base_dir(): Paths.set_root(folder.get_base_dir())
		EditorInterface.mark_scene_as_unsaved()
		EditorInterface.get_resource_filesystem().scan()
	_refresh_status()
	return success

func _open() -> void:
	_loading=true
	folder_dialog.title="Choose the folder containing Book.json"
	folder_dialog.current_dir=Paths.root()
	folder_dialog.popup_centered_ratio(0.7)

func _folder_selected(folder: String) -> void:
	if _loading: prepare_reload(folder)
	else: save_to(folder)

func _reload() -> void:
	var folder:=Paths.directory_for(book)
	if folder.is_empty(): _open()
	else: prepare_reload(folder)

func prepare_reload(folder: String) -> bool:
	_discard_pending()
	var text:=Text.new()
	_pending=text.load_book(folder)
	if _pending!=null and book.text_sync_hashes.has(Paths.UI_FILE) and not _pending.text_sync_hashes.has(Paths.UI_FILE) and not _pending.text_sync_hashes.has(Text.UiFile.PATH):
		text.fail("Missing file: "+Paths.file_path(folder,Paths.UI_FILE)+". Restore it, or the Book would lose its own UI.")
		_discard_pending()
	book.text_sync_error=text.error
	if _pending==null: _refresh_status(); return false
	var segments:=0
	var blocks:=0
	for section in _pending.get_sections():
		segments+=section.get_segments().size()
		for segment in section.get_segments(): blocks+=segment.get_blocks().size()
	confirm.dialog_text="Replace the entire Book with TXT data?\n%d Sections / %d Segments / %d Blocks\n\n%s\nScript Root: %s\n\nUnsaved Book edits will be replaced. This action can be undone."%[_pending.get_sections().size(),segments,blocks,folder,folder.get_base_dir()]
	confirm.popup_centered(Vector2i(600,260))
	return true

static func settings(node: Node) -> Dictionary:
	var result:= {}
	for p in node.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name not in ["play_trigger","reset_trigger"]:
			result[p.name]=node.get(p.name)
	for key in Text.LAYOUT: result[key]=node.get(key)
	return result

static func content(node: Node) -> Array:
	var result: Array=[]
	result.append_array(node.get_sections())
	var ui:=node.get_node_or_null("UILayer")
	if ui!=null: result.append(ui)
	return result

static func apply_content(target: Node, nodes: Array, values: Dictionary, owner: Node) -> void:
	target.stop()
	var ui=target.get_ui_layer()
	if is_instance_valid(ui): ui.reset_state()
	for child in content(target): target.remove_child(child)
	target._ui_layer=null
	for key in values: target.set(key,values[key])
	# UI first, so freshly added Blocks can resolve their targets immediately.
	for child in nodes:
		if child.name=="UILayer": target.add_child(child)
	target._ensure_ui()
	for child in nodes:
		if child.name!="UILayer": target.add_child(child)
	for child in nodes:
		child.owner=owner
		Text.own(child,owner)
	target._sync()
	target.text_sync_error=""
	EditorInterface.mark_scene_as_unsaved()

func _apply_pending() -> void:
	if not is_instance_valid(_pending) or not is_instance_valid(book): return
	var old_nodes:=content(book)
	var new_nodes:=content(_pending)
	var old_values:=settings(book)
	var new_values:=settings(_pending)
	var old_root:=Paths.root()
	var new_root: String=_pending.text_data_directory.get_base_dir()
	var selected_id := ""
	if is_instance_valid(context):
		for key in ["block_id","segment_id","section_id"]:
			if key in context: selected_id=context.get(key); break
	for child in new_nodes: _pending.remove_child(child)
	_pending.free(); _pending=null
	var owner:=EditorInterface.get_edited_scene_root()
	history.create_action("Reload Book TXT",UndoRedo.MERGE_DISABLE,book)
	history.add_do_method(Paths,"set_root",new_root)
	history.add_do_method(get_script(),"apply_content",book,new_nodes,new_values,owner)
	history.add_undo_method(Paths,"set_root",old_root)
	history.add_undo_method(get_script(),"apply_content",book,old_nodes,old_values,owner)
	for child in new_nodes: history.add_do_reference(child)
	for child in old_nodes: history.add_undo_reference(child)
	confirm.hide()
	Callable(get_script(),"focus_scope").call_deferred(book,selected_id)
	# Replacing the selected Block can destroy this Inspector control during commit.
	history.commit_action()

static func focus_scope(root: Node, id: String) -> void:
	if not is_instance_valid(root): return
	var selected:=find_scope(root,id)
	EditorInterface.edit_node(selected if selected!=null else root)

static func find_scope(node: Node, id: String) -> Node:
	if id.is_empty(): return null
	for key in ["block_id","segment_id","section_id"]:
		if key in node and node.get(key)==id: return node
	for child in node.get_children():
		var found:=find_scope(child,id)
		if found!=null: return found
	return null

func _discard_pending() -> void:
	if is_instance_valid(_pending): _pending.free()
	_pending=null

func _exit_tree() -> void:
	_discard_pending()
