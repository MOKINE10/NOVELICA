@tool
extends RefCounted
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Database = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const VERSION := 1
const TRANSIENT := ["play_trigger","reset_trigger","next_trigger","text_data_directory","text_subdirectory","text_sync_hashes","text_window_defaults","sync_text_on_save","character_database"]
const LAYOUT := ["clip_contents","layout_mode","anchors_preset","anchor_left","anchor_top","anchor_right","anchor_bottom","offset_left","offset_top","offset_right","offset_bottom","grow_horizontal","grow_vertical","rotation","scale","pivot_offset","mouse_filter"]
var error := ""
var codec := Values.new()

func fail(message: String) -> void:
	if error.is_empty(): error=message

func props(node: Object, excluded: Array = []) -> Dictionary:
	var data := codec.properties(node,TRANSIENT+excluded)
	if node is Control:
		for key in LAYOUT: data[key]=codec.encode(node.get(key))
	return data

func capture_ui(book: Node) -> String:
	var ui: Node=book.get_node_or_null("UILayer")
	if ui==null: return FileAccess.get_file_as_string("res://Runtime/Godot/UI/UILayer.tscn")
	var owners := {}
	_owners(ui,ui,owners)
	ui.notification(Node.NOTIFICATION_EDITOR_PRE_SAVE)
	var packed := PackedScene.new()
	var status := packed.pack(ui)
	ui.notification(Node.NOTIFICATION_EDITOR_POST_SAVE)
	for node in owners: node.owner=owners[node]
	if status!=OK: fail("Cannot serialize UI layer."); return ""
	var path := (OS.get_environment("TMPDIR") if not OS.get_environment("TMPDIR").is_empty() else (OS.get_environment("TEMP") if OS.has_environment("TEMP") else "/tmp")).path_join("novelica_ui_%s.tscn"%Crypto.new().generate_random_bytes(8).hex_encode())
	status=ResourceSaver.save(packed,path)
	if status!=OK: fail("Cannot serialize UI layer: " + error_string(status)); return ""
	var text := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path)
	return text

func _owners(node: Node, root: Node, owners: Dictionary) -> void:
	for child in node.get_children():
		if child.owner!=null:
			owners[child]=child.owner
			child.owner=root
		_owners(child,root,owners)

func export_files(book: Node) -> Dictionary:
	error=""; codec.error=""
	var validation: String=book.validate()
	if not validation.is_empty(): fail(validation); return {}
	var files := {}
	var windows: Dictionary=book.text_window_defaults.duplicate(true)
	var directions := {}
	var sections := []
	var scenario_paths := {}
	var ids := {book.book_id:true}
	var scenario := Scenario.new()
	scenario.database=book.get_character_database()
	for section in book.get_sections():
		if ids.has(section.section_id): fail("Duplicate ID: " + section.section_id); return {}
		ids[section.section_id]=true
		var segments := {}
		for segment in section.get_segments():
			if ids.has(segment.segment_id): fail("Duplicate ID: " + segment.segment_id); return {}
			ids[segment.segment_id]=true
			segments[segment.segment_id]=props(segment)
			for block in segment.get_blocks():
				if ids.has(block.block_id): fail("Duplicate ID: " + block.block_id); return {}
				ids[block.block_id]=true
				var objects := {}
				for entry in block.objects:
					var data := codec.properties(entry)
					if entry.kind=="main_text":
						if not windows.has(entry.display_name):
							var defaults := {}
							for key in Scenario.WINDOW_STATIC: defaults[key]=data[key]
							windows[entry.display_name]=defaults
						for key in Scenario.WINDOW_STATIC:
							if data[key]==windows[entry.display_name].get(key): data.erase(key)
					objects[entry.display_name]=data
				var order := []
				for index in block.get_inspector_order(): order.append(block.objects[index].display_name)
				directions[block.block_id]={"properties":props(block,["objects","inspector_order","block_id","wait"]),"objects":objects,"inspector_order":order}
		var file := scenario_path(str(section.name))
		# Treat case-only differences as collisions on all platforms, including macOS.
		if scenario_paths.has(file.to_lower()):
			fail("Section names produce the same TXT filename: %s. Rename one of the Sections."%file); return {}
		scenario_paths[file.to_lower()]=true
		sections.append({"name":str(section.name),"properties":props(section),"segments":segments,"scenario":file})
		scenario.windows=windows
		files[file]=scenario.write(section)
	if not scenario.error.is_empty(): fail(scenario.error)
	files["Book.json"]=JSON.stringify({"schema_version":VERSION,"book":props(book),"sections":sections},"\t")+"\n"
	files["Direction/Blocks.json"]=JSON.stringify(directions,"\t")+"\n"
	files["Database/Windows.json"]=JSON.stringify(windows,"\t")+"\n"
	files["Database/Characters.json"]=JSON.stringify(codec.encode(scenario.database),"\t")+"\n"
	files["UI.tscn"]=capture_ui(book)
	if not codec.error.is_empty(): fail(codec.error)
	return files if error.is_empty() else {}

static func scenario_path(section_name: String) -> String:
	var filename := section_name.validate_filename().strip_edges()
	# Windows cannot open filenames ending in a dot or a space, or device names.
	while filename.ends_with(".") or filename.ends_with(" "): filename=filename.left(-1)
	if filename.is_empty(): filename="Section"
	var stem := filename.get_slice(".",0).to_upper()
	if stem in ["CON","PRN","AUX","NUL","COM1","COM2","COM3","COM4","COM5","COM6","COM7","COM8","COM9","LPT1","LPT2","LPT3","LPT4","LPT5","LPT6","LPT7","LPT8","LPT9"]:
		filename="_"+filename
	return "Scenario/%s.txt"%filename

static func safe_relative(path: String) -> bool:
	return not path.is_empty() and not path.is_absolute_path() and not path.contains(":") and not path.contains("\\") and ".." not in path.split("/")

func json(text: String, file: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(text)!=OK:
		fail("%s:%d: %s"%[file,parser.get_error_line(),parser.get_error_message()]); return null
	return parser.data

func read_files(folder: String) -> Dictionary:
	error=""
	var manifest_path := folder.path_join("Book.json")
	if not FileAccess.file_exists(manifest_path): fail("Missing file: " + manifest_path); return {}
	var manifest: Variant=json(FileAccess.get_file_as_string(manifest_path),manifest_path)
	if not manifest is Dictionary or not manifest.get("sections") is Array: fail("Invalid Book.json."); return {}
	var paths := ["Book.json","Direction/Blocks.json","Database/Windows.json","Database/Characters.json","UI.tscn"]
	for section in manifest.sections:
		if not section is Dictionary or not section.get("scenario") is String or not safe_relative(section.scenario): fail("Invalid scenario path."); return {}
		if section.scenario in paths: fail("Duplicate scenario path: " + section.scenario); return {}
		paths.append(section.scenario)
	var files := {}
	for path in paths:
		var full := folder.path_join(path)
		if not FileAccess.file_exists(full): fail("Missing file: " + full); return {}
		files[path]=FileAccess.get_file_as_string(full)
	return files

static func hashes(files: Dictionary) -> Dictionary:
	var result := {}
	for file in files: result[file]=str(files[file]).sha256_text()
	return result

func load_book(folder: String) -> Node:
	var files := read_files(folder)
	if not error.is_empty(): return null
	var book := import_files(files,folder)
	if book!=null:
		book.text_data_directory=folder
		book.text_subdirectory=folder.trim_suffix("/").get_file()
		book.text_sync_hashes=hashes(files)
	return book

func import_files(files: Dictionary, folder := "") -> Node:
	error=""; codec.error=""
	var manifest: Variant=json(files.get("Book.json",""),folder.path_join("Book.json"))
	var details: Variant=json(files.get("Direction/Blocks.json",""),folder.path_join("Direction/Blocks.json"))
	var windows: Variant=json(files.get("Database/Windows.json",""),folder.path_join("Database/Windows.json"))
	var characters: Variant=json(files.get("Database/Characters.json",""),folder.path_join("Database/Characters.json"))
	if not error.is_empty(): return null
	if not manifest is Dictionary or manifest.get("schema_version")!=VERSION or not manifest.get("sections") is Array or not manifest.get("book") is Dictionary or not details is Dictionary or not windows is Dictionary:
		fail("Unsupported or malformed Book text schema."); return null
	for id in details:
		var item: Variant=details[id]
		if not item is Dictionary or not item.get("properties",{}) is Dictionary or not item.get("objects",{}) is Dictionary or not item.get("inspector_order",[]) is Array:
			fail("Direction/Blocks.json: malformed Block " + id); return null
		for label in item.get("objects",{}):
			if not item.objects[label] is Dictionary: fail("Malformed object details: " + label); return null
		for key in item.get("properties",{}):
			if key in ["objects","block_id","inspector_order"] or key in TRANSIENT: fail("Reserved Block detail property: " + key); return null
	for label in windows:
		if not windows[label] is Dictionary: fail("Invalid window defaults: " + label); return null
		for key in windows[label]:
			if key not in Scenario.WINDOW_STATIC: fail("Window defaults must be static: " + key); return null
	var book := Book.new()
	codec.apply(book,manifest.book)
	var database: Variant=codec.decode(characters)
	if database!=null and (not database is Resource or database.get_script()!=Database): fail("Invalid character database.")
	if not codec.error.is_empty(): fail(codec.error)
	if not error.is_empty(): book.free(); return null
	if database!=null:
		var character_ids := {}
		for profile in database.characters:
			if profile==null or profile.character_id.is_empty() or character_ids.has(profile.character_id): fail("Invalid or duplicate Character ID."); break
			character_ids[profile.character_id]=true
			for part in ["base","ex","ac"]:
				for row in profile.get(part):
					if row==null or row.label_name.is_empty(): fail("Empty material label: " + profile.character_id); break
					if not row.material.is_empty() and not ResourceLoader.exists(row.material): fail("Missing character asset: " + row.material); break
	if not error.is_empty(): book.free(); return null
	book.character_database=database
	book.text_window_defaults=windows
	var scenario := Scenario.new()
	scenario.database=database; scenario.windows=windows; scenario.details=details
	scenario.used_ids[book.book_id]=true
	var names := {}
	for data in manifest.sections:
		if not data is Dictionary or not data.get("properties") is Dictionary or not data.get("segments",{}) is Dictionary or not data.get("name") is String or not data.get("scenario") is String or not files.has(data.scenario):
			fail("Malformed Section metadata."); break
		if data.name.is_empty() or str(data.name).validate_node_name()!=data.name or names.has(data.name) or data.name=="UILayer":
			fail("Invalid or duplicate Section name: " + data.name); break
		names[data.name]=true
		var section := Section.new()
		codec.apply(section,data.properties)
		if not codec.error.is_empty(): section.free(); fail(codec.error); break
		if section.section_id.is_empty() or scenario.used_ids.has(section.section_id): section.free(); fail("Duplicate/empty Section ID."); break
		scenario.used_ids[section.section_id]=true
		section.name=data.name
		book.add_child(section)
		var segments := scenario.parse(files[data.scenario],folder.path_join(data.scenario))
		if not scenario.error.is_empty(): fail(scenario.error); break
		for segment in segments:
			var settings: Dictionary=data.get("segments",{}).get(segment.segment_id,{})
			settings=settings.duplicate(); settings.erase("segment_id")
			codec.apply(segment,settings)
			section.add_child(segment)
		if not codec.error.is_empty(): fail(codec.error); break
	if error.is_empty():
		var ui_path := (OS.get_environment("TMPDIR") if not OS.get_environment("TMPDIR").is_empty() else (OS.get_environment("TEMP") if OS.has_environment("TEMP") else "/tmp")).path_join("novelica_ui_%s.tscn"%Crypto.new().generate_random_bytes(8).hex_encode())
		var handle := FileAccess.open(ui_path,FileAccess.WRITE)
		if handle==null: fail("Cannot stage UI scene.")
		else:
			# Rewrite the legacy UI script reference only in the copy staged for loading.
			var ui_text: String = files.get("UI.tscn", "")
			handle.store_string(ui_text.replace('path="res://UI/UILayer.gd"', 'path="res://Runtime/Godot/UI/UILayer.gd"'))
			handle.close()
			var packed := ResourceLoader.load(ui_path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
			DirAccess.remove_absolute(ui_path)
			if packed==null: fail("Invalid UI.tscn.")
			else:
				var ui := packed.instantiate()
				if not ui is CanvasLayer or not ui.has_method("capture_state") or ui.get_node_or_null("Root/SeekBar")==null:
					ui.free(); fail("UI.tscn must contain NOVELICA UILayer/Root/SeekBar.")
				else:
					ui.name="UILayer"; ui.scene_file_path=""; book.add_child(ui)
	if error.is_empty():
		var validation: String=book.validate()
		if not validation.is_empty(): fail(validation)
	if not error.is_empty(): book.free(); return null
	own(book,book)
	return book

static func own(node: Node, root: Node) -> void:
	# Block descendants are generated previews, not authored scene data.
	if node is Block: return
	for child in node.get_children():
		child.owner=root
		own(child,root)

static func linked_folder(book: Node) -> String:
	var folder := Paths.directory_for(book)
	if folder.is_empty() or book.text_data_directory.is_empty() or book.text_sync_hashes.is_empty(): return ""
	if ProjectSettings.globalize_path(folder)!=ProjectSettings.globalize_path(book.text_data_directory): return ""
	return folder if DirAccess.dir_exists_absolute(folder) else ""

static func rename_problem(book: Node, new_name: String) -> String:
	if Paths.root().is_empty(): return "Set Script Root in Project Settings first."
	if not Paths.valid_book_name(new_name): return "Enter a valid folder name without a path or leading/trailing spaces."
	if new_name==Paths.book_name(book): return "Choose a different Book Name."
	var target := Paths.root().path_join(new_name)
	var parent := DirAccess.open(Paths.root())
	if parent!=null and parent.is_link(new_name): return "A link already exists at " + target
	if FileAccess.file_exists(target): return "A file already exists at " + target
	if DirAccess.dir_exists_absolute(target):
		# On a case-insensitive volume the old directory may also resolve under its new spelling.
		if linked_folder(book).is_empty() or new_name.to_lower()!=Paths.book_name(book).to_lower() or DirAccess.get_directories_at(Paths.root()).has(new_name):
			return "The destination folder already exists. Choose another Book Name."
	return ""

func rename_book(book: Node, new_name: String) -> bool:
	error=rename_problem(book,new_name)
	if not error.is_empty(): return false
	var source := linked_folder(book)
	var target := Paths.root().path_join(new_name)
	# A new Book, a missing bundle or a changed Script Root has no folder here to move.
	if source.is_empty(): return save_book(book,target)
	var parent := DirAccess.open(Paths.root())
	if parent==null or parent.is_link(source.get_file()):
		fail("Cannot rename the linked folder. Check Script Root and folder permissions.")
		return false
	var current := read_files(source)
	if not error.is_empty(): return false
	if hashes(current)!=book.text_sync_hashes:
		fail("TXT changed outside Godot. Reload TXT before renaming.")
		return false
	var previous_path: String=book.text_data_directory
	var previous_name: String=book.text_subdirectory
	var result := DirAccess.rename_absolute(source,target)
	if result!=OK:
		fail("Cannot rename the Book folder: "+error_string(result))
		return false
	book.text_data_directory=target
	book.text_subdirectory=new_name
	if save_book(book,target): return true
	# save_book rolls back the managed files. Restore the folder and scene link as well.
	if DirAccess.rename_absolute(target,source)==OK:
		book.text_data_directory=previous_path
		book.text_subdirectory=previous_name
	else:
		error+=" Could not restore the old folder. The files are at "+target
	return false

func save_book(book: Node, folder: String) -> bool:
	var files := export_files(book)
	if not error.is_empty(): return false
	# Validate the entire round trip before touching destination files.
	var validation_book := import_files(files,folder)
	if validation_book==null: return false
	validation_book.free()
	var known: Dictionary=book.text_sync_hashes if book.text_data_directory==folder else {}
	if FileAccess.file_exists(folder.path_join("Book.json")):
		var current := read_files(folder)
		if not error.is_empty(): return false
		if known.is_empty() or hashes(current)!=known:
			fail("TXT files changed outside Godot. Reload TXT before saving; files were not overwritten."); return false
	elif not known.is_empty():
		fail("Missing Book.json. Restore the saved bundle before saving."); return false
	for file in files:
		if FileAccess.file_exists(folder.path_join(file)) and not known.has(file):
			# A case-only rename can resolve to the old tracked file on macOS.
			var alias := false
			if not DirAccess.get_files_at(folder.path_join(file).get_base_dir()).has(file.get_file()):
				for old in known:
					if old.to_lower()==file.to_lower(): alias=true; break
			if alias: continue
			fail("Untracked file already exists: " + folder.path_join(file)); return false
	var obsolete := []
	for file in known:
		if file.begins_with("Scenario/") and file.ends_with(".txt") and not files.has(file): obsolete.append(file)
	if not write_transaction(folder,files,obsolete): return false
	book.text_data_directory=folder
	book.text_subdirectory=folder.trim_suffix("/").get_file()
	book.text_sync_hashes=hashes(files)
	book.text_window_defaults=json(files["Database/Windows.json"],"Database/Windows.json")
	return true

func write_transaction(folder: String, files: Dictionary, obsolete: Array = []) -> bool:
	var suffix := ".novelica_"+Crypto.new().generate_random_bytes(8).hex_encode()
	var originals := {}
	var committed := []
	var staged := []
	# Only previously tracked, unchanged scenarios are retired by save_book.
	for file in obsolete:
		var path := folder.path_join(file)
		originals[path]=FileAccess.get_file_as_bytes(path)
	for file in files:
		var path := folder.path_join(file)
		var status := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if status!=OK: fail("Cannot create folder: " + path.get_base_dir()); break
		var handle := FileAccess.open(path+suffix,FileAccess.WRITE)
		if handle==null: fail("Cannot write: " + path); break
		handle.store_string(files[file]); handle.flush()
		var write_error := handle.get_error()
		handle.close(); staged.append(path+suffix)
		if write_error!=OK: fail("Write failed: " + path); break
	if error.is_empty():
		for file in obsolete:
			var path := folder.path_join(file)
			if DirAccess.remove_absolute(path)!=OK: fail("Cannot retire old scenario: " + path); break
			committed.append(path)
	if error.is_empty():
		for file in files:
			var path := folder.path_join(file)
			originals[path]=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
			if DirAccess.rename_absolute(path+suffix,path)!=OK: fail("Cannot replace: " + path); break
			committed.append(path)
	if not error.is_empty():
		committed.reverse()
		for path in committed:
			if originals[path]==null: DirAccess.remove_absolute(path)
			else:
				var handle := FileAccess.open(path,FileAccess.WRITE)
				if handle!=null: handle.store_buffer(originals[path]); handle.close()
	for path in staged:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	return error.is_empty()
