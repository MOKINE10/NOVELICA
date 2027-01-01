@tool
extends RefCounted
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Functional = preload("res://Runtime/Godot/Book/Functional.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Composer = preload("res://Core/Text/ScenarioComposer.gd")
const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Database = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const Manifest = preload("res://Core/Text/BookManifest.gd")
const VariableFile = preload("res://Core/Text/VariableFile.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const Translations = preload("res://Runtime/Godot/Text/Translations.gd")
const UiElements = preload("res://Runtime/Godot/UI/UiElements.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const VERSION = Manifest.VERSION
const TRANSIENT = Manifest.TRANSIENT
# Stored only for the Segments that use them.
const SEEK := {"advance_mode": "Auto", "chapter": "", "seek_label": "", "seek_preview": "Auto", "seek_image": null}
const LAYOUT := ["clip_contents","layout_mode","anchors_preset","anchor_left","anchor_top","anchor_right","anchor_bottom","offset_left","offset_top","offset_right","offset_bottom","grow_horizontal","grow_vertical","rotation","scale","pivot_offset","mouse_filter"]
var error := ""
var codec := Values.new()
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const PREVIOUS := "PreviousText"
const STANDARD_UI := "res://Runtime/Godot/UI/UILayer.tscn"
var assets := GodotAssets.new()

func fail(message: String) -> void:
	if error.is_empty(): error=message

func props(node: Object, excluded: Array = []) -> Dictionary:
	var data := codec.properties(node,TRANSIENT+excluded)
	if node is Control:
		for key in LAYOUT: data[key]=codec.encode(node.get(key))
	return data

# Parts of the UI which UI.json cannot say, after an export.
var only_godot := PackedStringArray()

# Works made before the screens call it UILayer.
static func ui_of(book: Node) -> Node: return book.get_node_or_null("UI") if book.has_node("UI") else book.get_node_or_null("UILayer")

func capture_ui(book: Node, files: Dictionary) -> String:
	only_godot=PackedStringArray()
	var elements := UiElements.new()
	var ui: Node=ui_of(book)
	if ui==null:
		ui=load(STANDARD_UI).instantiate()
		files[UiFile.PATH]=UiFile.write(elements.export_elements(ui))
		ui.free()
		return FileAccess.get_file_as_string(STANDARD_UI)
	UiElements.Legacy.upgrade(ui.get_node_or_null("Root"),ui,false)
	var owners := {}
	_owners(ui,ui,owners)
	ui.notification(Node.NOTIFICATION_EDITOR_PRE_SAVE)
	var packed := PackedScene.new()
	var status := packed.pack(ui)
	var listed := elements.export_elements(ui)
	files[UiFile.PATH]=UiFile.write(listed,elements.export_events(ui,UiElements.Links.ABOVE))
	only_godot=elements.only_godot
	ui.notification(Node.NOTIFICATION_EDITOR_POST_SAVE)
	for node in owners: node.owner=owners[node]
	if status!=OK: fail("Cannot serialize UI layer."); return ""
	var path := (OS.get_environment("TMPDIR") if not OS.get_environment("TMPDIR").is_empty() else (OS.get_environment("TEMP") if OS.has_environment("TEMP") else "/tmp")).path_join("novelica_ui_%s.tscn"%Crypto.new().generate_random_bytes(8).hex_encode())
	status=ResourceSaver.save(packed,path)
	if status!=OK: fail("Cannot serialize UI layer: " + error_string(status)); return ""
	var text := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path)
	return stable_ids(text)

# ResourceSaver creates new local IDs on every pack; these are not content edits.
static func stable_ids(text: String) -> String:
	var header := RegEx.create_from_string('(?m)^\\[(ext|sub)_resource[^\\n]*\\bid="([^"]+)"\\]')
	var names := {}
	for found in header.search_all(text):
		names[found.get_string(1)+":"+found.get_string(2)]="%s_%d"%[found.get_string(1),names.size()+1]
	# One pass, so a new ID can never be taken for an old one.
	var uses := RegEx.create_from_string('(?m)^\\[(ext|sub)_resource[^\\n]*\\bid="([^"]+)"\\]|\\b(Ext|Sub)Resource\\("([^"]+)"\\)')
	var result := ""
	var last := 0
	for found in uses.search_all(text):
		var group := 2 if not found.get_string(2).is_empty() else 4
		var key := found.get_string(group-1).to_lower()+":"+found.get_string(group)
		if not names.has(key): continue
		result+=text.substr(last,found.get_start(group)-last)+names[key]
		last=found.get_end(group)
	return result+text.substr(last)

func _owners(node: Node, root: Node, owners: Dictionary) -> void:
	for child in node.get_children():
		if child.owner!=null:
			owners[child]=child.owner
			child.owner=root
		_owners(child,root,owners)

func _record(segment: Node, windows: Dictionary, initial: Dictionary) -> Dictionary:
	var blocks := []
	for block in segment.get_blocks():
		var objects := {}
		for entry in block.objects:
			var values := codec.properties(entry)
			if entry.argument_links.is_empty(): values.erase("argument_links")
			objects[entry.display_name] = Composer.export_detail(values, windows, initial)
		var order := []
		for index in block.get_inspector_order(): order.append(block.objects[index].display_name)
		var detail := {"properties": props(block, ["objects", "inspector_order", "block_id", "wait"]),
			"objects": objects, "inspector_order": order}
		if block.argument_links.is_empty(): detail.properties.erase("argument_links")
		blocks.append({"id": block.block_id, "detail": detail})
	var properties := props(segment, ["segment_id"])
	for key in ["audio_controls", "on_start", "on_end", "arguments"]:
		if segment.get(key).is_empty(): properties.erase(key)
	for key in SEEK:
		if segment.get(key) == SEEK[key]: properties.erase(key)
	return {"id": segment.segment_id, "properties": properties, "blocks": blocks}

func export_files(book: Node) -> Dictionary:
	error=""; codec.error=""
	var validation: String=book.validate()
	if not validation.is_empty(): fail(validation); return {}
	var files := {}
	var windows: Dictionary=GodotAssets.updated(book.text_window_defaults)
	var sections := []
	var nodes: Array = book.get_sections()
	var initial := Scenario.text_style()
	var defaults := Scenario.Entry.new()
	for key in ["video_fit", "video_bars", "video_bars_color"]: initial[key] = codec.encode(defaults.get(key))
	for section in nodes:
		var segments := []
		for segment in section.get_segments(): segments.append(_record(segment, windows, initial))
		sections.append({"name": str(section.name), "properties": props(section), "segments": segments})
	var called: Array = book.get_functional().get_segments() if book.get_functional() != null else []
	var functional := called.map(func(segment): return _record(segment, windows, initial).merged({"name": str(segment.name)}))
	var core := Manifest.new()
	var properties := props(book)
	properties.erase("variable_definitions")
	if properties.bg_fit == "Cover": properties.erase("bg_fit")
	if book.screen_size == Vector2i(1920, 1080): properties.erase("screen_size")
	for key in ["text_colors", "text_fonts", "text_images"]:
		if properties[key].is_empty(): properties.erase(key)
	var result := core.build(properties, sections, functional)
	if not core.error.is_empty():
		fail(core.error)
		return {}
	var scenario := Scenario.new()
	scenario.assets = assets
	scenario.database = book.get_character_database()
	if scenario.database != null: scenario.catalog = scenario.database.core_catalog()
	scenario.windows = windows
	for i in nodes.size():
		files[result.manifest.sections[i].scenario] = scenario.write(nodes[i])
	for i in called.size():
		files[result.manifest.functional[i].scenario] = scenario.write_segments([called[i]], [{"kind": "segment", "index": 0}])
	if not scenario.error.is_empty(): fail(scenario.error)
	files["Book.json"] = JSON.stringify(result.manifest, "\t") + "\n"
	var variables := VariableFile.new().write(book.variable_definitions, book.variable_source)
	if not variables.is_empty(): files[VariableFile.PATH] = variables
	for language in book.translations: files[Translations.file_for(language)] = Localization.encode(language, book.translations[language])
	files["Direction/Blocks.json"] = JSON.stringify(result.details, "\t") + "\n"
	files["Database/Windows.json"]=JSON.stringify(windows,"\t")+"\n"
	files["Database/Characters.json"]=JSON.stringify(codec.encode(scenario.database),"\t")+"\n"
	files["UI.tscn"]=capture_ui(book,files)
	if not codec.error.is_empty(): fail(codec.error)
	return files if error.is_empty() else {}

static func scenario_path(section_name: String) -> String:
	return Manifest.scenario_path(section_name)

static func safe_relative(path: String) -> bool:
	return Manifest.safe_relative(path)

func json(text: String, file: String) -> Variant:
	var core := Manifest.new()
	var data: Variant = core.json(text, file)
	if not core.error.is_empty(): fail(core.error)
	return data

func read_files(folder: String) -> Dictionary:
	error = ""
	var manifest_path := folder.path_join("Book.json")
	if not FileAccess.file_exists(manifest_path): fail("Missing file: " + manifest_path); return {}
	var text := FileAccess.get_file_as_string(manifest_path)
	var core := Manifest.new()
	var paths := core.paths(text, manifest_path)
	if not core.error.is_empty():
		fail(core.error)
		return {}
	var files := {"Book.json": text}
	for path in paths:
		if path == "Book.json": continue
		var full := Paths.file_path(folder, path)
		if path == Paths.UI_FILE and not FileAccess.file_exists(full):
			# Still beside the other files, or Assets came without the UI of Godot.
			full = folder.path_join(path)
			if not FileAccess.file_exists(full) and (folder.begins_with(Paths.ASSETS) or FileAccess.file_exists(folder.path_join(UiFile.PATH))): continue
		if not FileAccess.file_exists(full): fail("Missing file: " + full); return {}
		files[path] = FileAccess.get_file_as_string(full)
	# Works saved before UI.json have only the scene.
	var elements := folder.path_join(UiFile.PATH)
	if FileAccess.file_exists(elements): files[UiFile.PATH] = FileAccess.get_file_as_string(elements)
	# Not every Book has one, and it may be written by hand at any time.
	var variables := folder.path_join(VariableFile.PATH)
	if FileAccess.file_exists(variables): files[VariableFile.PATH] = FileAccess.get_file_as_string(variables)
	var translated := folder.path_join(Translations.FOLDER)
	if DirAccess.dir_exists_absolute(translated):
		for name in DirAccess.get_files_at(translated):
			var path := Translations.FOLDER.path_join(name)
			if not Translations.language_of(path).is_empty(): files[path] = FileAccess.get_file_as_string(folder.path_join(path))
	return files

func load_book(folder: String) -> Node:
	var files := read_files(folder)
	if not error.is_empty(): return null
	var book := import_files(files,folder)
	if book!=null:
		book.text_data_directory=folder
		book.text_subdirectory=folder.trim_suffix("/").get_file()
	return book

func import_files(files: Dictionary, folder := "") -> Node:
	error=""; codec.error=""
	var core := Manifest.new()
	var data := core.parse(files, folder)
	if not core.error.is_empty():
		fail(core.error)
		return null
	var scenario := Scenario.new()
	data.windows = GodotAssets.updated(data.windows)
	scenario.assets = assets
	scenario.used_ids = data.used_ids
	var book := Book.new()
	codec.apply(book, data.book)
	book.variable_source = files.get(VariableFile.PATH, "")
	var translations := {}
	for path in files:
		var language := Translations.language_of(path)
		if language.is_empty(): continue
		var reader := Localization.new()
		translations[language] = reader.decode(files[path], language)
		if not reader.error.is_empty(): fail("%s: %s" % [folder.path_join(path), reader.error])
	book.translations = translations
	if not data.book.has("book_id"): book.book_id = scenario.assign_id("")
	var database: Variant = codec.decode(data.characters)
	if database!=null and (not database is Resource or database.get_script()!=Database): fail("Invalid character database.")
	if not codec.error.is_empty(): fail(codec.error)
	if not error.is_empty(): book.free(); return null
	scenario.catalog = data.catalog
	if data.catalog.has("external"):
		if database == null:
			fail("Invalid character database.")
			book.free()
			return null
		scenario.catalog = database.core_catalog(true)
	if scenario.catalog.has("error"):
		fail(scenario.catalog.error)
		book.free()
		return null
	for path in database.material_paths() if database != null else []:
		if not ResourceLoader.exists(path):
			fail("Missing character asset: " + path)
			book.free()
			return null
	book.character_database = database
	book.text_window_defaults = data.windows
	scenario.database = database
	scenario.windows = data.windows
	for record in data.sections:
		var section := Section.new()
		codec.apply(section, record.properties)
		if not codec.error.is_empty(): section.free(); fail(codec.error); break
		if not record.properties.has("section_id"): section.section_id = scenario.assign_id("")
		section.name = record.name
		book.add_child(section)
		var segments := scenario.restore_section(record)
		if not scenario.error.is_empty(): fail(scenario.error); break
		for segment in segments: section.add_child(segment)
		Section.TreeData.renumber(section)
	if error.is_empty() and not data.functional.is_empty():
		var functional := Functional.new()
		functional.name = Manifest.FUNCTIONAL
		functional.section_id = scenario.assign_id("")
		book.add_child(functional)
		for record in data.functional:
			var segments := scenario.restore_section(record)
			if not scenario.error.is_empty(): fail(scenario.error); break
			segments[0].name = record.name
			functional.add_child(segments[0])
	if error.is_empty():
		var ui_path := (OS.get_environment("TMPDIR") if not OS.get_environment("TMPDIR").is_empty() else (OS.get_environment("TEMP") if OS.has_environment("TEMP") else "/tmp")).path_join("novelica_ui_%s.tscn"%Crypto.new().generate_random_bytes(8).hex_encode())
		var handle := FileAccess.open(ui_path,FileAccess.WRITE)
		if handle==null: fail("Cannot stage UI scene.")
		else:
			# Rewrite the legacy UI script reference only in the copy staged for loading.
			var ui_text: String = files.get("UI.tscn", "")
			if not files.has("UI.tscn") and (folder.begins_with(Paths.ASSETS) or files.has(UiFile.PATH)): ui_text = FileAccess.get_file_as_string(STANDARD_UI)
			handle.store_string(ui_text.replace('path="res://UI/UILayer.gd"', 'path="res://Runtime/Godot/UI/UILayer.gd"'))
			handle.close()
			var packed := ResourceLoader.load(ui_path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
			DirAccess.remove_absolute(ui_path)
			if packed==null: fail("Invalid UI.tscn.")
			else:
				var ui := packed.instantiate()
				if not ui is CanvasLayer or not ui.has_method("capture_state") or ui.get_node_or_null("Root/SeekBar")==null:
					ui.free(); fail("UI.tscn must contain NOVELICA UI/Root/SeekBar.")
				else:
					ui.name="UI"; ui.scene_file_path=""; book.add_child(ui)
					# Loaded parts keep the way they were made in.
					for node in ui.find_children("*", "", true, false):
						if "_sizing_known" in node: node._sizing_known=true
					if files.has(UiFile.PATH):
						var elements := UiElements.new()
						if not elements.apply(ui,files[UiFile.PATH]): fail(UiFile.PATH+": "+elements.error)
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
	if folder.is_empty() or book.text_data_directory.is_empty(): return ""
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
	var ui_target := Paths.ui_folder(target)
	if ui_target != target and new_name.to_lower() != Paths.book_name(book).to_lower() and (DirAccess.dir_exists_absolute(ui_target) or FileAccess.file_exists(ui_target)):
		return "Something already exists at " + ui_target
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
	var previous_path: String=book.text_data_directory
	var previous_name: String=book.text_subdirectory
	var result := DirAccess.rename_absolute(source,target)
	if result!=OK:
		fail("Cannot rename the Book folder: "+error_string(result))
		return false
	var ui_source := Paths.ui_folder(source)
	var ui_target := Paths.ui_folder(target)
	var moves_ui := ui_source != source and DirAccess.dir_exists_absolute(ui_source)
	if moves_ui:
		result=DirAccess.rename_absolute(ui_source,ui_target)
		if result!=OK:
			DirAccess.rename_absolute(target,source)
			fail("Cannot rename the UI folder: "+error_string(result))
			return false
	book.text_data_directory=target
	book.text_subdirectory=new_name
	if save_book(book,target): return true
	# save_book rolls back the managed files. Restore the folder and scene link as well.
	var ui_back := not moves_ui or DirAccess.rename_absolute(ui_target,ui_source)==OK
	if DirAccess.rename_absolute(target,source)==OK and ui_back:
		book.text_data_directory=previous_path
		book.text_subdirectory=previous_name
	else:
		error+=" Could not restore the old folder. The files are at "+target
	return false

# The files as the last save or an editor left them, whether or not they can be read as a Book.
func _stored(folder: String, files: Dictionary) -> Array:
	var names := {"Book.json": true, Paths.UI_FILE: true, UiFile.PATH: true, VariableFile.PATH: true}
	names.merge(files)
	var manifest: Variant=_manifest(folder)
	for section in (manifest.get("sections") if manifest.get("sections") is Array else []) + (manifest.get("functional") if manifest.get("functional") is Array else []):
		if section is Dictionary and section.get("scenario") is String and Manifest.safe_relative(section.scenario): names[section.scenario]=true
	for name in DirAccess.get_files_at(folder.path_join(Translations.FOLDER)) if DirAccess.dir_exists_absolute(folder.path_join(Translations.FOLDER)) else PackedStringArray():
		var path := Translations.FOLDER.path_join(name)
		if not Translations.language_of(path).is_empty(): names[path]=true
	return names.keys().filter(func(file): return FileAccess.file_exists(Paths.file_path(folder,file)))

static func _manifest(folder: String) -> Dictionary:
	var parser := JSON.new()
	if not FileAccess.file_exists(folder.path_join("Book.json")) or parser.parse(FileAccess.get_file_as_string(folder.path_join("Book.json")))!=OK: return {}
	return parser.data if parser.data is Dictionary else {}

# The files of another Book are never replaced. Its ID tells which Book it is.
static func _belongs(book: Node, folder: String) -> bool:
	if not FileAccess.file_exists(folder.path_join("Book.json")): return true
	var data: Variant=_manifest(folder).get("book")
	var id: Variant=data.get("book_id") if data is Dictionary else null
	return id==book.book_id if id is String and not id.is_empty() else book.text_data_directory==folder

# Where the TXT files go which a save replaces. There is one set for each Book.
static func previous_folder(folder: String) -> String:
	var name := folder.trim_suffix("/").get_file()
	return ("res://" if folder.begins_with(Paths.ASSETS) else folder.trim_suffix("/").get_base_dir()).path_join(PREVIOUS).path_join(name)

# A courtesy and not a condition: the save goes on without it.
func _keep_previous(folder: String, stored: Array) -> void:
	var target := previous_folder(folder)
	_clear(target)
	if DirAccess.make_dir_recursive_absolute(target)!=OK: push_warning("Cannot keep the previous TXT at "+target); return
	# Neither Godot nor an export has to look at them.
	var mark := FileAccess.open(target.get_base_dir().path_join(".gdignore"),FileAccess.WRITE)
	if mark!=null: mark.close()
	for file in stored:
		DirAccess.make_dir_recursive_absolute(target.path_join(file).get_base_dir())
		if DirAccess.copy_absolute(Paths.file_path(folder,file),target.path_join(file))!=OK: push_warning("Cannot keep the previous TXT at "+target.path_join(file))

static func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for name in DirAccess.get_directories_at(folder): _clear(folder.path_join(name))
	for name in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)

# The Book as it is in Godot replaces the files, and Reload TXT does the opposite.
func save_book(book: Node, folder: String) -> bool:
	var files := export_files(book)
	if not error.is_empty(): return false
	# Validate the entire round trip before touching destination files.
	var validation_book := import_files(files,folder)
	if validation_book==null: return false
	validation_book.free()
	if not _belongs(book,folder):
		fail("Another Book is in %s. Choose another Book Name." % folder); return false
	var stored := _stored(folder,files)
	var obsolete := stored.filter(func(file): return not files.has(file) and (file==VariableFile.PATH or (file.ends_with(".txt") and (not file.contains("/") or file.begins_with("Scenario/") or file.begins_with(Manifest.FUNCTIONAL+"/"))) or not Translations.language_of(file).is_empty()))
	if not obsolete.is_empty() or stored.any(func(file): return files.has(file) and FileAccess.get_file_as_string(Paths.file_path(folder,file))!=files[file]): _keep_previous(folder,stored)
	if not write_transaction(folder,files,obsolete): return false
	# The style of the Book is edited by itself, but goes with it to another folder.
	var style: String=book.text_data_directory.path_join(UiStyle.PATH)
	if not book.text_data_directory.is_empty() and book.text_data_directory!=folder and FileAccess.file_exists(style) and not FileAccess.file_exists(folder.path_join(UiStyle.PATH)):
		DirAccess.copy_absolute(style,folder.path_join(UiStyle.PATH))
	book.text_data_directory=folder
	book.text_subdirectory=folder.trim_suffix("/").get_file()
	book.variable_source=files.get(VariableFile.PATH,"")
	book.text_window_defaults=json(files["Database/Windows.json"],"Database/Windows.json")
	return true

func write_transaction(folder: String, files: Dictionary, obsolete: Array = []) -> bool:
	var suffix := ".novelica_"+Crypto.new().generate_random_bytes(8).hex_encode()
	var originals := {}
	var committed := []
	var staged := []
	# Files of Sections, languages and variables which the Book no longer has.
	for file in obsolete:
		var path := Paths.file_path(folder, file)
		originals[path]=FileAccess.get_file_as_bytes(path)
	for file in files:
		var path := Paths.file_path(folder, file)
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
			var path := Paths.file_path(folder, file)
			if DirAccess.remove_absolute(path)!=OK: fail("Cannot retire old scenario: " + path); break
			committed.append(path)
	if error.is_empty():
		for file in files:
			var path := Paths.file_path(folder, file)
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
