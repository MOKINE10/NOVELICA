extends RefCounted
# Does the actions of a button, a place on a map or an item of the gallery.
const Core = preload("res://Core/UI/UiActions.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
const UiSound = preload("res://Runtime/Godot/Audio/UiSound.gd")
const Host = preload("res://Runtime/Godot/UI/ActionHost.gd")
const LEAVE := preload("res://Core/UI/ScreenTexts.gd").LEAVE

# list: as in UI.json, with pictures and sounds themselves. from: the control
# which was pressed.
static func run(list: Array, from: Control) -> void:
	for action in list:
		if not is_instance_valid(from) or not from.is_inside_tree(): return
		if not allowed(action, from): continue
		# Nothing is asked while an answer is still missing.
		if action.do == "Submit" and not action.has("value"):
			var panel := _around(from, "ready_to_submit")
			if panel == null or not panel.ready_to_submit(): return
		var question: String = _spoken(action.get("question", ""), from)
		var link := ""
		if action.do == "OpenLink":
			link = Core.fill_link(action.link, values(from))
			question = (_spoken(LEAVE, from) if question.is_empty() else question) + "\n" + (link if link.length() <= 60 else link.left(60) + "…")
		if not question.is_empty() and not await _confirmed(question, from): return
		if not is_instance_valid(from) or not from.is_inside_tree(): return
		_do(action, link, from)
		if action.do in Core.LEAVING: return

static func allowed(action: Dictionary, from: Control) -> bool:
	var condition: String = action.get("condition", "")
	return condition.strip_edges().is_empty() or Formula.new(condition).matches(values(from))

# What conditions can read: the variables of the story, or those which all Books
# share. story_paused tells whether the player has stopped the story.
static func values(from: Control) -> Dictionary:
	var book: Node = from._find_book()
	if book != null:
		var panel := _around(from, "page_values")
		return {"story_paused": book.paused}.merged(book.variables, true).merged(panel.page_values() if panel != null else {}, true)
	var game: Node = from._find_game()
	return game.shared if game != null else {}

# What holds the elements around a control: the UI of a Book, or a screen.
static func root_of(from: Control) -> Node:
	var layer := _layer(from)
	if layer == null: return _around(from, "is_element_root")
	# The elements are ready before the UI around them is.
	return layer.ui_root if layer.ui_root != null else layer.get_node_or_null("Root")

static func panel_at(from: Control, path: String) -> Node:
	var root := root_of(from)
	var found: Node = root.get_node_or_null(NodePath(path)) if root != null and not path.is_empty() else null
	return found if found != null and found.has_method("open_by_player") else null

static func _layer(from: Control) -> Node:
	var layer := from.get_parent()
	while layer != null and not layer.has_method("capture_state"): layer = layer.get_parent()
	return layer

static func _host(from: Control) -> Node:
	var game: Node = from._find_game()
	if game != null: return game
	var layer := _layer(from)
	return Host.of(layer) if layer != null else null

# The story stands still behind the window.
static func _behind(host: Node, book: Node) -> void:
	var stop: bool = book != null and book.can_pause()
	if stop: book.pause()
	while is_instance_valid(host) and host.is_inside_tree() and host.has_dialog(): await host.get_tree().process_frame
	if stop and is_instance_valid(book) and book.playing: book.resume()

# yes and no: other words than those of the game.
static func _confirmed(question: String, from: Control, yes := "", no := "") -> bool:
	var host := _host(from)
	if host == null: return false
	var answer := [false]
	host.ask(question, func(): answer[0] = true, yes, no)
	await _behind(host, from._find_book())
	return answer[0]

# Shows a message until the player has closed it.
static func tell(message: String, from: Control, close := "") -> void:
	var host := _host(from)
	if host == null: return
	host.say(message, close)
	await _behind(host, from._find_book())

static func _do(action: Dictionary, link: String, from: Control) -> void:
	var game: Node = from._find_game()
	var book: Node = from._find_book()
	var layer := _layer(from)
	match action.do:
		"NewGame", "Continue", "Back", "Title", "ResetSettings", "Quit":
			if game == null: return
			match action.do:
				"NewGame": game.new_game(null, action)
				"Continue": game.continue_game()
				"Back": game.back()
				"Title": game.show_title()
				"ResetSettings": game.settings.reset()
				"Quit": game.quit()
		"DeleteMode":
			var list: Node = from._list() if from.has_method("_list") else null
			if list != null: list.deleting = not list.deleting
		"Open":
			var panel := panel_at(from, action.target)
			if panel != null: panel.open_by_player()
			elif game != null: game.open_screen(action.target)
			else: push_warning("There is no Panel or screen " + action.target)
		"Close":
			var target: String = action.get("target", "")
			var panel := panel_at(from, target) if not target.is_empty() else _around(from, "close_by_player")
			if panel != null: panel.close_by_player()
		"Submit":
			var panel := _around(from, "submit")
			if panel != null: panel.submit(action.value if action.has("value") else panel.collected())
		"NextPage", "PreviousPage":
			var panel := _around(from, "turn_page")
			if panel != null: panel.turn_page(1 if action.do == "NextPage" else -1)
		"SetVariable":
			if book == null: return
			var value: Variant = book.evaluate(action.expression)
			if value != null: value = Variables.combine(action.get("operation", "Set"), book.variables.get(action.variable), value)
			if value == null or not book.set_variable(action.variable, value): push_warning("Cannot set %s: %s" % [action.variable, book.last_error])
		"GoTo":
			if book != null and not book.go_to_segment(action.segment): push_warning("Cannot go to the Segment " + action.segment)
		"ShowImage":
			var host := _host(from)
			if host == null or action.picture == null: return
			host.show_image(action.picture)
			_behind(host, book)
		"PlaySound": UiSound.play(action.sound, from.get_tree(), action.get("volume", 100.0))
		"OpenLink": OS.shell_open(link)
		"SendMessage":
			if book != null: book.game_message.emit(action.message, action.get("payload", {}).duplicate(true))
		"Toast":
			if layer != null: layer.show_toast(Inline.plain(_spoken(action.text, from), values(from), book.text_names() if book != null else {}))

# In the language of the player.
static func _spoken(text: String, from: Control) -> String:
	var book: Node = from._find_book()
	return book.localized_message(text) if book != null else TranslationServer.translate(text) if not text.is_empty() else text

static func _around(from: Node, method: String) -> Node:
	var parent := from.get_parent()
	while parent != null and not parent.has_method(method): parent = parent.get_parent()
	return parent
