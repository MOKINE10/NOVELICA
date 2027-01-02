extends SceneTree
# The Back button of Android. At the title it ends the game, so that this test
# only succeeds when its last press closes it.
const Inside = preload("res://tests/helpers/Inside.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: run.call_deferred()

func press() -> void:
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame

func settle(game: Node) -> void:
	for i in 600:
		await process_frame
		if not Inside.busy(game): break
	for i in 3: await process_frame

func run() -> void:
	check(quit_on_go_back, "Usually Back ends the game")
	var game = load("res://Examples/GameDemo.tscn").instantiate()
	game.save_folder = "user://test_back_%d" % OS.get_process_id()
	root.add_child(game)
	game.transition = 0.0
	check(not quit_on_go_back, "The player decides")
	await settle(game)
	await game.show_title()
	game.open_screen("Books")
	check(game.current_screen() == "Books", "A list")
	await press()
	check(game.current_screen() == "Title", "Back leaves the list")
	game.ask("?", func(): pass)
	await press()
	check(not game.has_dialog() and game.current_screen() == "Title", "Back closes a question")
	game.new_game(game.books[1])
	await settle(game)
	check(game.in_story() and game.current_screen() == "", "A story")
	game.book.set_process(false)
	game.story_right_click = "Hide Interface"
	await press()
	check(game.in_story() and game.current_screen() == "Menu" and game.book.paused, "Back opens the menu")
	await press()
	check(game.in_story() and game.current_screen() == "" and not game.book.paused, "And closes it")
	game.book.hide_interface()
	await press()
	check(not game.book.interface_hidden and game.current_screen() == "", "Back shows the interface again")
	await game.show_title()
	await settle(game)
	print("Back button: ", "PASS" if failures == 0 else "FAIL")
	if failures > 0:
		quit(1)
		return
	await press()
	for i in 5: await process_frame
	push_error("Back at the title ends the game")
	quit(1)
