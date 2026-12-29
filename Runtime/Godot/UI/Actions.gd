@tool
extends RefCounted
# What the elements of a UI find around them: the UI, the Book, the player and
# the windows in which they ask something.
const Formula = preload("res://Core/Interaction/Formula.gd")
const Links = preload("res://Core/UI/UiLinks.gd")
const Host = preload("res://Runtime/Godot/UI/ActionHost.gd")
const LEAVE := preload("res://Core/UI/ScreenTexts.gd").LEAVE

static func allowed(action: Dictionary, from: Control) -> bool:
	var condition: String = action.get("condition", "")
	return condition.strip_edges().is_empty() or Formula.new(condition).matches(values(from))

# What expressions can read: the variables of the story, or those which all Books
# share. story_paused tells whether the player has stopped the story.
static func values(from: Node) -> Dictionary:
	var book := book_of(from)
	if book != null:
		var panel: Node = from if from.has_method("page_values") else _around(from, "page_values")
		var variables: Dictionary = layer_of(from).story_variables() if Engine.is_editor_hint() else book.variables
		return {"story_paused": layer_of(from).story_paused() if Engine.is_editor_hint() else book.paused}.merged(variables, true).merged(panel.page_values() if panel != null else {}, true)
	var game := game_of(from)
	return game.shared if game != null else {}

# What holds the elements around a control: the UI of a Book, or a screen.
static func root_of(from: Node) -> Node:
	var layer := layer_of(from)
	if layer == null: return from if from.has_method("is_element_root") else _around(from, "is_element_root")
	# The elements are ready before the UI around them is.
	return layer.ui_root if layer.ui_root != null else layer.get_node_or_null("Root")

static func layer_of(from: Node) -> Node: return from if from.has_method("capture_state") else _around(from, "capture_state")
static func game_of(from: Node) -> Node: return _around(from, "open_screen")
static func book_of(from: Node) -> Node:
	var layer := layer_of(from)
	return layer.book if layer != null and is_instance_valid(layer.book) else null

static func _around(from: Node, method: String) -> Node:
	var parent := from.get_parent()
	while parent != null and not parent.has_method(method): parent = parent.get_parent()
	return parent

static func _host(from: Node) -> Node:
	var game := game_of(from)
	if game != null: return game
	var layer := layer_of(from)
	return Host.of(layer) if layer != null else null

# The story stands still behind the window.
static func _behind(host: Node, book: Node) -> void:
	var dialog := RefCounted.new()
	if book != null: book.hold_pause(dialog)
	while is_instance_valid(host) and host.is_inside_tree() and host.has_dialog(): await host.get_tree().process_frame
	if is_instance_valid(book): book.release_pause(dialog)

# yes and no: other words than those of the game.
static func confirmed(question: String, from: Node, yes := "", no := "") -> bool:
	var host := _host(from)
	if host == null: return false
	var answer := [false]
	host.ask(question, func(): answer[0] = true, yes, no)
	await _behind(host, book_of(from))
	return answer[0]

# Shows a message until the player has closed it.
static func tell(message: String, from: Node, close := "") -> void:
	var host := _host(from)
	if host == null: return
	host.say(message, close)
	await _behind(host, book_of(from))

static func show_image(picture: Texture2D, from: Node) -> void:
	var host := _host(from)
	if host == null or picture == null: return
	host.show_image(picture)
	_behind(host, book_of(from))

# {name} becomes the value of a variable. The player is always asked first.
static func link_question(link: String, question: String, from: Node) -> String:
	return (spoken(LEAVE, from) if question.is_empty() else spoken(question, from)) + "\n" + (link if link.length() <= 60 else link.left(60) + "…")

static func open_link(link: String, question: String, from: Node) -> void:
	var filled := Links.fill_link(link, values(from))
	if not Links.is_address(filled): push_warning("A link must begin with " + ", ".join(Links.ADDRESSES)); return
	if await confirmed(link_question(filled, question, from), from): OS.shell_open(filled)

# In the language of the player.
static func spoken(text: String, from: Node) -> String:
	var book := book_of(from)
	return book.localized_message(text) if book != null else TranslationServer.translate(text) if not text.is_empty() else text
