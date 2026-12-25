@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
const Dialogue = preload("res://Runtime/Godot/Display/DialogueText.gd")
const Csv = preload("res://Core/Text/CsvText.gd")
const TOOLS := "res://addons/novelica_block/TranslationTools.gd"

func picture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle(20)
	EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://%s.png" % name))

func texts(block: Node) -> Array:
	return block.find_children("*", "", true, false).filter(func(node): return node is Dialogue).map(func(node): return node.text)

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(20)
	var book = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(book)
	await settle(12)
	var inspector := EditorInterface.get_inspector()
	var tools = find_panel(inspector, TOOLS)
	check(tools != null, "Translations in the Inspector")
	check(tools.update("en"), "Add a language " + tools._message.text)
	await settle(15)
	var path: String = book.text_data_directory + "/Translations/en.csv"
	var rows := Csv.new().parse(FileAccess.get_file_as_string(path))
	for row in rows:
		if row[3] == "エーコ": row[4] = "Eiko"
		elif row[3] == "チャイム！": row[4] = "The bell! f(x)=x^{2}"
		elif row[3] == "プリン！": row[4] = "Pudding! ".repeat(60)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(Csv.write(rows))
	file.close()
	tools = find_panel(inspector, TOOLS)
	check(tools.update("en"), "Update " + tools._message.text)
	check(tools._message.text.contains("Longer than the text window"), "Report " + tools._message.text)
	await settle(15)
	var block = book.get_node("Bell/Segment1/Block1")
	EditorInterface.edit_node(block)
	await settle(12)
	check("チャイム！" in texts(block), "Original in the editor %s" % [texts(block)])
	EditorInterface.edit_node(book)
	await settle(12)
	tools = find_panel(inspector, TOOLS)
	book.settings.language = "en"
	await settle()
	check("The bell! f(x)=x2" in texts(block) and "Eiko" in texts(block) and block.objects[0].text != "The bell! f(x)=x^{2}", "Preview %s" % [texts(block)])
	var scroll: ScrollContainer = tools.get_parent()  as ScrollContainer
	var parent: Node = tools
	while parent != null and not parent is ScrollContainer: parent = parent.get_parent()
	scroll = parent
	scroll.ensure_control_visible(tools)
	tools.update("en")
	await settle(10)
	await picture("translations")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save " + book.text_sync_error)
	await settle(10)
	var scene := FileAccess.get_file_as_string("res://Examples/BookDemo.tscn")
	check(scene.contains("The bell!") and scene.count("チャイム！") >= 1, "The scene holds both")
	tools = find_panel(inspector, TOOLS)
	tools._remove("en")
	await settle()
	check(book.translations.is_empty() and book.settings.language.is_empty() and "チャイム！" in texts(block), "Remove")
	var undo: UndoRedo = tools.history.get_history_undo_redo(tools.history.get_object_history_id(book))
	undo.undo()
	await settle()
	check(book.translations.has("en"), "Undo")
	print("Translations editor ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
