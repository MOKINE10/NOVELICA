extends "res://tests/test_choice.gd"

const Data = preload("res://Runtime/Godot/Game/GameData.gd")

func run() -> void:
	var book := fixture()
	var intro := book.get_sections()[0].get_segments()[0]
	var choice := add_choice(book)
	intro.on_start = [wait_input(), {"action":"Send Message","message":"answer","payload":'{"id":3}'}]
	var text := NovelicaBlockEntry.new()
	text.kind = "main_text"
	text.text = "Hello"
	intro.get_blocks()[0].objects = [text]
	var data := Data.new()
	book.add_child(data)
	var events := []
	data.event_ready.connect(func(record): events.append(record))
	await process_frame
	await process_frame
	check(book.play() and data.snapshot().is_empty() and events.is_empty(), "Disabled by default")
	data.enabled = true
	data.inputs = PackedStringArray(["Pick"])
	data.messages = PackedStringArray(["answer"])
	data.book_variables = PackedStringArray(["chosen"])
	press(choice, 0)
	book.advance(0.05)
	check(events.map(func(e): return e.event) == ["input_submitted", "message", "block_started"], str(events))
	check(events.front().details.value == true and events[1].variables == {"chosen": true}, "Fresh answer and committed variables")
	var snap := data.snapshot()
	check(snap.segment_id == "intro" and snap.block_id == intro.get_blocks()[0].block_id and not snap.has("texts"), "Position without dialogue")
	data.include_text = true
	check(data.snapshot().texts[0].text == "Hello", "Explicit text")
	var payload := {"nested": [3]}
	book.game_message.emit("answer", payload)
	events.back().details.payload.nested[0] = 4
	check(payload.nested[0] == 3, "Detached")
	events.clear()
	book.game_message.emit("ignored", {})
	book.pause()
	book.resume()
	check(events.map(func(e): return e.event) == ["paused", "resumed"], "Pause and filter")
	events.clear()
	check(book.seek_segment(0), "Seek")
	book.advance(0.1)
	check(events.front().event == "seek" and not events.any(func(e): return e.event == "input_submitted"), "No duplicate answer")
	check(JSON.parse_string(JSON.stringify(events)) is Array, "JSON")
	events.clear()
	data.inputs = PackedStringArray(["Form.rank"])
	book.data_input_submitted.emit("Other", "survey", {"rank": 9})
	book.data_input_submitted.emit("Form", "survey", {"rank": 2, "comment": "private"})
	check(events.size() == 1 and events[0].details.value == {"rank": 2}, "Select only opted-in fields")
	data.enabled = false
	book.data_input_submitted.emit("Form", "survey", {"rank": 3})
	check(events.size() == 1 and data.snapshot().is_empty(), "Disable immediately")
	book.free()
	print("Game data ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
