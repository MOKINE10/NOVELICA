@tool
extends Node
const Gate = preload("res://Runtime/Godot/Book/EditorPlayback.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Database = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
var history: EditorUndoRedoManager
var dialog: ConfirmationDialog
var save_dialog: EditorFileDialog
var _saved := {}
var _pending: Callable
var _root: Node
var _save_as := ""
var _busy := false

func _ready() -> void:
	dialog=ConfirmationDialog.new()
	dialog.title="Save Required"
	dialog.ok_button_text="Save and Play"
	dialog.confirmed.connect(_save_and_play)
	dialog.canceled.connect(_cancel)
	add_child(dialog)
	save_dialog=EditorFileDialog.new()
	save_dialog.file_mode=EditorFileDialog.FILE_MODE_SAVE_FILE
	save_dialog.access=EditorFileDialog.ACCESS_RESOURCES
	save_dialog.add_filter("*.tscn","Godot Scene")
	save_dialog.file_selected.connect(func(path: String): _save_as=path; _save_and_play())
	save_dialog.canceled.connect(_cancel)
	add_child(save_dialog)
	Gate.handler=request_play

func _exit_tree() -> void:
	if Gate.handler==request_play: Gate.handler=Callable()

# Scene saving can rebuild the Inspector. Run outside its button callback.
static func save_linked_scene(target: Node) -> void:
	if not is_instance_valid(target): return
	var root := EditorInterface.get_edited_scene_root()
	var active := root!=null and (target==root or root.is_ancestor_of(target))
	if not active or root.scene_file_path.is_empty() or EditorInterface.save_scene()!=OK:
		target.text_sync_error="TXT saved for the entire Book. Save the scene with Cmd/Ctrl+S."

static func owning_book(node: Node) -> Node:
	var current := node
	while current!=null:
		if current.has_method("get_sections"): return current
		current=current.get_parent()
	return null

func _version(root: Node) -> int:
	var undo: UndoRedo=history.get_history_undo_redo(history.get_object_history_id(root))
	return undo.get_version() if undo!=null else 0

func _ui_normalized(text: String) -> String:
	text=Text.stable_ids(text)
	var lines:=PackedStringArray()
	var seek := false
	for line in text.split("\n"):
		if line.begins_with("[node "): seek=line.contains('name="SeekBar"')
		if seek:
			var key:=line.get_slice(" = ",0)
			if key in ["min_value","max_value","value","editable","tooltip_text","offset_left","offset_right","offset_top","offset_bottom"]: continue
		lines.append(line)
	return "\n".join(lines)

# What the Book would save as now. A long Book takes a while, so the checks before
# playing share one result.
func _export(book: Node) -> Dictionary:
	var serializer:=Text.new()
	var files:=serializer.export_files(book)
	return {"files":files,"error":serializer.error}

func fingerprint(root: Node, exported := {}) -> String:
	var book:=owning_book(root)
	if book!=null:
		if exported.is_empty(): exported=_export(book)
		if not exported.error.is_empty(): return "Error: " + exported.error
		var files: Dictionary=exported.files.duplicate()
		if files.has("UI.tscn"): files["UI.tscn"]=_ui_normalized(files["UI.tscn"])
		return JSON.stringify(files).sha256_text()
	var values:=Values.new()
	return JSON.stringify({"scene":_snapshot(root,values),"characters":values.encode(Database.for_node(root))}).sha256_text()

func _matches_txt(exported: Dictionary, saved: Dictionary) -> bool:
	var current: Dictionary=exported.files.duplicate()
	# Books saved before UI.json play as they are. The next save writes it.
	if not saved.has(Text.UiFile.PATH): current.erase(Text.UiFile.PATH)
	if not exported.error.is_empty() or current.size()!=saved.size(): return false
	for path in current:
		if not saved.has(path): return false
		if str(path).ends_with(".json"):
			var data: Variant=JSON.parse_string(saved[path])
			if path=="Book.json": data=Text.Manifest.current(data)
			if JSON.parse_string(current[path])!=data: return false
		elif path=="UI.tscn":
			if _ui_normalized(current[path])!=_ui_normalized(saved[path]): return false
		elif current[path]!=saved[path]: return false
	return true

func _snapshot(node: Node, values: RefCounted) -> Dictionary:
	var result: Dictionary={"name":str(node.name),"properties":values.properties(node,["play_trigger","reset_trigger","objects"])}
	if node is Control:
		for key in Text.LAYOUT: result.properties[key]=values.encode(node.get(key))
	if "objects" in node:
		result.objects=[]
		for entry in node.objects: result.objects.append(values.properties(entry) if entry!=null else null)
	if node.has_method("get_blocks") or node.has_method("get_segments"):
		var children:=[]
		for child in (node.get_blocks() if node.has_method("get_blocks") else preload("res://Runtime/Godot/Book/BranchTree.gd").items(node)): children.append(_snapshot(child,values))
		result.children=children
	return result

func remember_loaded(root: Node) -> void:
	if not is_instance_valid(root): return
	if _saved.has(root.get_instance_id()): return
	# Wait for tool previews/layout normalization before establishing the loaded baseline.
	for i in 3: await get_tree().process_frame
	if is_instance_valid(root) and root==EditorInterface.get_edited_scene_root(): remember_saved(root.scene_file_path)

func remember_saved(path: String) -> void:
	var root:=EditorInterface.get_edited_scene_root()
	if root==null or root.scene_file_path!=path or path.is_empty(): return
	_saved[root.get_instance_id()]={"version":_version(root),"fingerprint":fingerprint(root)}

func reasons(scope: Node) -> PackedStringArray:
	var result:=PackedStringArray()
	var root:=EditorInterface.get_edited_scene_root()
	if root==null or (scope!=root and not root.is_ancestor_of(scope)):
		result.append("Open this scene in the editor before playing."); return result
	var owner_book:=owning_book(root)
	var exported:=_export(owner_book) if owner_book!=null else {}
	var baseline: Dictionary=_saved.get(root.get_instance_id(),{})
	if root.scene_file_path.is_empty() or not FileAccess.file_exists(root.scene_file_path): result.append("The scene has not been saved yet.")
	elif baseline.is_empty() or baseline.get("version")!=_version(root) or baseline.get("fingerprint")!=fingerprint(root,exported): result.append("The scene has unsaved changes.")
	var book:=owning_book(scope)
	if book!=null:
		var folder:=Paths.directory_for(book)
		if folder.is_empty(): result.append("Set Project Settings > Novelica > Text > Script Root.")
		elif folder!=book.text_data_directory or not FileAccess.file_exists(folder.path_join("Book.json")):
			result.append("Save the entire Book TXT data to: " + folder)
		else:
			var serializer:=Text.new()
			var files:=serializer.read_files(folder)
			if not serializer.error.is_empty(): result.append(serializer.error)
			elif Text.hashes(files)!=book.text_sync_hashes: result.append("TXT changed outside Godot. Use Reload TXT before playing.")
			elif not _matches_txt(exported if book==owner_book else _export(book),files): result.append("Save the entire Book TXT to match the current settings.")
		if not book.text_sync_error.is_empty(): result.append(book.text_sync_error)
	return result

func request_play(scope: Node, resume: Callable) -> bool:
	if _busy: return false
	var errors:=reasons(scope)
	if errors.is_empty(): return true
	_root=EditorInterface.get_edited_scene_root()
	_pending=resume
	_save_as=""
	dialog.dialog_text="Save before playing this scope. TXT operations always update the entire Book.\n\n"+"\n".join(errors)
	dialog.popup_centered(Vector2i(680,300))
	return false

func _cancel() -> void:
	_pending=Callable(); _root=null; _save_as=""

func _save_and_play() -> void:
	if not is_instance_valid(_root) or _root!=EditorInterface.get_edited_scene_root() or not _pending.is_valid(): _cancel(); return
	if _root.scene_file_path.is_empty() and _save_as.is_empty():
		save_dialog.current_file="NovelicaScene.tscn"
		save_dialog.popup_centered_ratio(0.7)
		return
	_busy=true
	var book:=owning_book(_root)
	var error := ""
	if book!=null:
		var serializer:=Text.new()
		var folder:=Paths.directory_for(book)
		if folder.is_empty(): error="Configure Script Root in Project Settings."
		elif not serializer.save_book(book,folder): error=serializer.error
		book.text_sync_error=error
	if error.is_empty():
		if not _save_as.is_empty():
			EditorInterface.save_scene_as(_save_as)
			if _root.scene_file_path!=_save_as or not FileAccess.file_exists(_save_as): error="Scene save was not completed."
		else:
			var status:=EditorInterface.save_scene()
			if status!=OK: error="Scene save failed: " + error_string(status)
		if book!=null and not book.text_sync_error.is_empty(): error=book.text_sync_error
	_busy=false
	if not error.is_empty():
		dialog.dialog_text="Playback was not started.\n\n"+error
		dialog.popup_centered(Vector2i(680,300))
		return
	remember_saved(_root.scene_file_path)
	var resume:=_pending
	_cancel()
	Gate.run(resume)
