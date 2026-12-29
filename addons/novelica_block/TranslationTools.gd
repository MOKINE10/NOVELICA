@tool
extends VBoxContainer

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Translations = preload("res://Runtime/Godot/Text/Translations.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const LinkedScene = preload("res://addons/novelica_block/LinkedScene.gd")
const LISTS := {"conflicts": "Two different translations — the other one is in Note", "notation": "Variables differ from the original",
	"overflow": "Longer than the text window", "missing": "File not found"}
var book: Control
var history: EditorUndoRedoManager
var _rows: VBoxContainer
var _message: Label
var _shown := []

func _ready() -> void:
	add_child(Divider.new())
	var row := HBoxContainer.new()
	add_child(row)
	var code := LineEdit.new()
	code.placeholder_text = "en"
	code.tooltip_text = "Language code, such as en, ko or zh_TW"
	code.custom_minimum_size.x = 80
	var add := Button.new()
	add.text = "+ Add Language"
	add.tooltip_text = "Write Translations/<language>.csv with every text of this %s." % _subject()
	add.size_flags_horizontal = SIZE_EXPAND_FILL
	add.pressed.connect(func(): update(code.text.strip_edges()))
	code.text_submitted.connect(func(_value): add.pressed.emit())
	row.add_child(code)
	row.add_child(add)
	_rows = VBoxContainer.new()
	add_child(_rows)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_message)
	_message.hide()
	_refresh()

func _process(_delta: float) -> void:
	if _ready_to_show() and _shown != _languages(): _refresh()

# What is translated here. The screens of a game replace these.
func _subject() -> String: return "Book"
func _ready_to_show() -> bool: return is_instance_valid(book)
func _languages() -> Array: return book.translations.keys()
func _entries(language: String) -> Dictionary: return book.translations[language]
func _items() -> Array: return Translations.items(book)
func _folder() -> String: return book.text_data_directory
func _previewed() -> String: return book.settings.language
func _preview(language: String) -> void: book.settings.language = language
func _preview_tip() -> String: return "Show dialogue in this language in the editor. Not saved. Elements of UI change only in the game."

func _refresh() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_shown = _languages()
	if _shown.is_empty(): return
	var preview := HBoxContainer.new()
	_rows.add_child(preview)
	var caption := Label.new()
	caption.text = "Preview"
	preview.add_child(caption)
	var options := OptionButton.new()
	options.tooltip_text = _preview_tip()
	options.size_flags_horizontal = SIZE_EXPAND_FILL
	options.add_item("Original")
	for language in _shown: options.add_item(language)
	options.select(_shown.find(_previewed()) + 1)
	options.item_selected.connect(func(index): _preview("" if index == 0 else _shown[index - 1]))
	preview.add_child(options)
	var items := _items()
	for language in _shown:
		var entries := _entries(language)
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var label := Label.new()
		var counts := [0, 0, 0, 0, 0]
		for item in items: counts[Localization.status(item, entries.get(item.key, {}))] += 1
		label.text = "%s   %d / %d" % [language, counts[Localization.DONE], counts[0] + counts[1] + counts[2]]
		if counts[Localization.REVIEW] > 0: label.text += "  ·  %d to review" % counts[Localization.REVIEW]
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(label)
		_button(row, "Update", "Take the translations from %s.csv, then write new and changed lines into it. Saves the %s." % [language, _subject()], update.bind(language))
		_button(row, "Open", "Open %s.csv in its default program." % language, _open.bind(language))
		_button(row, "×", "Remove this language from the %s. The CSV file stays." % _subject(), _remove.bind(language))

func _button(row: Control, text: String, tooltip: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.pressed.connect(action)
	row.add_child(button)

func _say(text: String, problem := false) -> void:
	_message.text = text
	_message.visible = not text.is_empty()
	_message.add_theme_color_override("font_color", Color.SANDY_BROWN if problem else Color.LIGHT_GREEN)

func update(language: String) -> bool:
	_say("")
	if Text.linked_folder(book).is_empty():
		_say("Use Save TXT once before translating this Book.", true)
		return false
	var tools := Translations.new()
	var report := tools.update(book, language, func() -> String:
		var text := Text.new()
		text.save_book(book, book.text_data_directory)
		return text.error)
	if not tools.error.is_empty():
		_say(tools.error, true)
		_refresh()
		return false
	EditorInterface.mark_scene_as_unsaved()
	LinkedScene.save.call_deferred(book)
	_refresh()
	_say(summary(language, report), ["conflicts", "notation", "overflow", "missing"].any(func(name): return not report[name].is_empty()))
	return true

static func summary(language: String, report: Dictionary) -> String:
	var lines := ["Updated %s.csv: %d translated, %d to review, %d untranslated, %d removed." % [language, report.translated, report.review, report.untranslated, report.removed]]
	for name in LISTS:
		if not report.get(name) is Array or report[name].is_empty(): continue
		lines.append("\n%s (%d)" % [LISTS[name], report[name].size()])
		for key in report[name].slice(0, 20): lines.append("・" + report.places.get(key, key))
		if report[name].size() > 20: lines.append("…")
	return "\n".join(lines)

func _open(language: String) -> void:
	var path := Translations.table_path(_folder(), language)
	if not FileAccess.file_exists(path): _say("Use Update to write %s.csv first." % language, true)
	else: OS.shell_open(ProjectSettings.globalize_path(path))

func _remove(language: String) -> void:
	var next: Dictionary = book.translations.duplicate()
	next.erase(language)
	history.create_action("Remove Language", UndoRedo.MERGE_DISABLE, book)
	history.add_do_property(book, "translations", next)
	history.add_undo_property(book, "translations", book.translations)
	history.commit_action()
	if book.settings.language == language: book.settings.language = ""
	_say("")
