extends Control

const Data = preload("res://Runtime/Godot/Game/GameData.gd")
const Adapter = preload("res://Examples/BackendAdapter.gd")
const Demo = preload("res://Examples/BookDemo.tscn")

@export var supabase_enabled := false
@export var firebase_enabled := false

var destinations := {}
var record := {}
var preview := Label.new()
var send := Button.new()
var renew := Button.new()
var pending := 0

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#101620")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 620
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	_label(column, "NOVELICA    /    BACKEND DEMO", 24)
	_label(column, "BookDemo   •   First Block   /   Anonymous sign-in   /   Test projects only", 15)
	column.add_child(preview)
	preview.modulate = Color("#a9c9ff")
	preview.text = "Reading BookDemo…"
	_destination(column, "Supabase", "Project URL", "Publishable key", supabase_enabled)
	_destination(column, "Firebase", "Project ID", "Web API key", firebase_enabled)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	renew.text = "New Run ID"
	renew.pressed.connect(_renew)
	buttons.add_child(renew)
	send.text = "Send to Enabled Services"
	send.size_flags_horizontal = SIZE_EXPAND_FILL
	send.pressed.connect(_send)
	buttons.add_child(send)
	_label(column, "Public keys only. Settings and sessions are discarded on exit.", 14)
	_update()
	_capture.call_deferred()

func _label(parent: Node, caption: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _destination(column: Control, service: String, target: String, credential: String, enabled: bool) -> void:
	column.add_child(HSeparator.new())
	var toggle := CheckButton.new()
	toggle.text = service + ("    ON" if enabled else "    OFF")
	toggle.button_pressed = enabled
	column.add_child(toggle)
	var project := LineEdit.new()
	project.placeholder_text = target
	column.add_child(project)
	var key := LineEdit.new()
	key.placeholder_text = credential
	key.secret = true
	column.add_child(key)
	var status := _label(column, "Not sent", 15)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var adapter := Adapter.new()
	add_child(adapter)
	destinations[service] = {"toggle": toggle, "project": project, "key": key, "status": status, "adapter": adapter, "done": false}
	toggle.toggled.connect(func(on):
		toggle.text = service + ("    ON" if on else "    OFF")
		_update())

func _capture() -> void:
	var book := Demo.instantiate()
	book.autoplay = false
	book.visible = false
	var source := Data.new()
	source.enabled = true
	book.add_child(source)
	add_child(book)
	source.event_ready.connect(func(event):
		if event.event == "block_started" and record.is_empty():
			record = {"event": event.event, "segment_id": event.details.segment_id, "block_id": event.details.block_id}
			_renew())
	book.play()
	book.stop()
	book.queue_free()
	if record.is_empty(): preview.text = "No Block received. Check BookDemo."

func _renew() -> void:
	record.run_id = "test-" + str(int(Time.get_unix_time_from_system() * 1000))
	preview.text = JSON.stringify(record, "  ")
	for dest in destinations.values():
		dest.done = false
		dest.status.text = "Not sent"
	_update()

func _update() -> void:
	renew.disabled = pending > 0 or record.is_empty()
	send.disabled = true
	for dest in destinations.values():
		dest.toggle.disabled = pending > 0
		var active: bool = dest.toggle.button_pressed and pending == 0 and not dest.done
		dest.project.editable = active
		dest.key.editable = active
		if active and not record.is_empty(): send.disabled = false

func _send() -> void:
	if send.disabled: return
	var jobs := []
	for service in destinations:
		var dest: Dictionary = destinations[service]
		if not dest.toggle.button_pressed or dest.done: continue
		var project: String = dest.project.text.strip_edges().trim_suffix("/")
		var key: String = dest.key.text.strip_edges()
		var issue: String = dest.adapter.problem(service, project, key)
		if not issue.is_empty():
			dest.status.text = issue
			continue
		jobs.append([service, project, key])
	pending = jobs.size()
	_update()
	for job in jobs: _deliver(job[0], job[1], job[2])

func _deliver(service: String, project: String, key: String) -> void:
	var dest: Dictionary = destinations[service]
	dest.status.text = "Sending…"
	var result: String = await dest.adapter.send(service, project, key, record)
	dest.status.text = result
	dest.done = result.begins_with("OK")
	pending -= 1
	_update()
