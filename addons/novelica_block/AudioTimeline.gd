@tool
extends Control

const Controls = preload("res://addons/novelica_block/AudioControls.gd")
const MUSIC := Color("68cdb9")
const CLIP := Color("96bfff")
const WAIT := Color("ffac5b")
const INK := Color("182434")
var segment: Control
var history: EditorUndoRedoManager
var plan := {}
var lanes := []
var _scale := 1.0
var _drag := {}
var _x := 0.0
var _grab := 0.0
var _elapsed := -1.0

func _ready() -> void:
	var scroll := get_parent() as ScrollContainer
	scroll.get_h_scroll_bar().value_changed.connect(func(_value): queue_redraw())

func bind(target: Control) -> void:
	segment = target
	_drag = {}
	plan = segment.audio_timeline() if is_instance_valid(segment) else {}
	lanes.clear()
	_scale = EditorInterface.get_editor_scale()
	if not plan.is_empty():
		for key in plan.initial: lanes.append(key)
		for event in plan.events + plan.get("unset", []):
			if event.key not in lanes: lanes.append(event.key)
		var end: float = plan.duration
		for event in plan.events: end = maxf(end, event.get("end", event.at + event.span))
		custom_minimum_size = Vector2(195 + end * 96, 84 + 30 * lanes.size()) * _scale
	queue_redraw()

func _process(_delta: float) -> void:
	var elapsed: float = segment.elapsed if is_instance_valid(segment) and segment.playing else -1.0
	if _elapsed != elapsed:
		_elapsed = elapsed
		queue_redraw()

func _left(time: float) -> float:
	return 106.0 + 96.0 * time

func _text(x: float, y: float, message: String, color := Color.WHITE, width := -1.0) -> void:
	draw_string(get_theme_default_font(), Vector2(x, y + 17), message, HORIZONTAL_ALIGNMENT_LEFT, width, 13, color)

func _draw() -> void:
	if plan.is_empty(): return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _scale)
	var w := size.x / _scale
	var h := size.y / _scale
	draw_rect(Rect2(0, 0, w, h), Color("192332"))
	var boundary := _left(plan.duration)
	draw_rect(Rect2(boundary, 24, w-boundary, h-50), Color(0,0,0,0.18))
	draw_line(Vector2(boundary,24),Vector2(boundary,h-25),WAIT,1)
	_text(boundary + 6, 27, "End", WAIT)
	var scroll := get_parent() as ScrollContainer
	var first := maxi(0, floori((scroll.scroll_horizontal/_scale - 106) / 96))
	var last := ceili((scroll.scroll_horizontal + scroll.size.x) / (_scale * 96))
	for tick in range(first, last):
		var x := _left(tick)
		draw_line(Vector2(x, 20), Vector2(x, h), Color("405165"))
		_text(x + 3, 0, "%d s" % tick, Color("aabfd6"))
	_text(9, 0, "Audio")
	_text(9, 27, "Blocks")
	for index in plan.blocks.size():
		var bar: Dictionary = plan.blocks[index]
		var start := _left(bar.at)
		for interval in [[bar.at, bar.visual_end, Color("64798f")], [bar.visual_end, bar.hold, CLIP], [bar.hold, bar.end, WAIT]]:
			draw_rect(Rect2(_left(interval[0]), 28, (interval[1] - interval[0])*96, 22), interval[2])
		draw_line(Vector2(start, 25), Vector2(start, h), Color("99cbe6"), 1)
		if bar.get("click", false):
			var x := _left(bar.end) - 13
			draw_colored_polygon(PackedVector2Array([Vector2(x, 34), Vector2(x + 11, 34), Vector2(x + 5.5, 43)]), INK)
		if bar.end - bar.at >= 0.2: _text(start + 4, 27, str(index+1), Color.WHITE if bar.visual_end > bar.at else INK)
	for i in lanes.size():
		var y := 57.0 + 30*i
		var key: String = lanes[i]
		_text(9, y, key)
		draw_rect(Rect2(106, y, w-106, 23), Color(1,1,1,0.045))
		if plan.initial.has(key):
			var room := w - 111
			for marker in plan.events:
				if marker.key == key:
					room = _left(marker.at) - 115
					break
			if room >= 16: _text(111, y, "↳ " + plan.initial[key].asset.get_file(), MUSIC, room)
	for index in plan.events.size():
		var event: Dictionary = plan.events[index]
		var y := 57.0 + 30*lanes.find(event.key)
		var x := _left(event.at)
		var color := MUSIC if event.persistent else CLIP
		var span: float = event.end - event.at if event.has("end") else event.span
		var label: String = event.asset.get_file() if event.action == "Play" else event.action
		if event.at > plan.duration + 1e-9: color = WAIT
		var room := w-x-8
		for j in range(index+1,plan.events.size()):
			if plan.events[j].key == event.key:
				room = _left(plan.events[j].at) - x - 10
				break
		draw_rect(Rect2(x, y, maxf(span*96, 4), 23), Color(color, 0.38))
		draw_rect(Rect2(x, y, 5, 23), color)
		if event.get("cut_at_end", false): room = minf(room, boundary - x - 9)
		if room >= 12: _text(x + 8, y, label, Color.WHITE, room)
		if event.get("cut_at_end", false) and event.at <= plan.duration:
			_text(boundary + 6, y, "Cut", WAIT)
	for event in plan.get("unset", []):
		_text(_left(event.at), 57.0 + 30*lanes.find(event.key), "⇐ " + _argument(event.argument), CLIP)
	if _elapsed >= 0:
		draw_line(Vector2(_left(_elapsed),0),Vector2(_left(_elapsed),h),Color.WHITE,2)
	if not _drag.is_empty():
		draw_line(Vector2(_x,0),Vector2(_x,h),WAIT,2)
		_text(_x+6, 0, "%.1f s" % _offset(), WAIT)
	if not plan.errors.is_empty():
		_text(9, h-25, plan.errors[0], Color("ff9a87"))
	else:
		_text(9, h-25, "%.2f s" % plan.duration)
		_text(106, h-25, "Audio wait", CLIP)
		_text(204, h-25, "Wait / ▼ Click" if plan.blocks.any(func(bar): return bar.get("click", false)) else "Wait", WAIT)
		_text(310, h-25, "Drag a marker to adjust Start Offset", Color("aabfd6"))

func _argument(id: String) -> String:
	for item in segment.arguments if is_instance_valid(segment) else []:
		if item.id == id: return item.name
	return "(Missing)"

func _hit(pos: Vector2) -> Dictionary:
	if plan.is_empty(): return {}
	for i in range(plan.events.size()-1, -1, -1):
		var event: Dictionary = plan.events[i]
		if Rect2(_left(event.at)-3, 57+30*lanes.find(event.key), 12, 23).has_point(pos): return event
	return {}

func _get_tooltip(at_position: Vector2) -> String:
	var pos := at_position / _scale
	var event := _hit(pos)
	if not event.is_empty():
		return "#%d  %s %s   %.2f s\n%s" % [event.index+1, event.key, event.action, event.at, event.get("asset","")]
	var lane := floori((pos.y-57)/30)
	if lane >= 0 and lane < lanes.size() and plan.initial.has(lanes[lane]):
		var state: Dictionary = plan.initial[lanes[lane]]
		return "At Segment head: %s  %.2f s  %d%%" % [state.asset.get_file(), state.position, state.volume*100]
	return ""

func _offset() -> float:
	var anchor := 0.0
	for bar in plan.blocks:
		if bar.id == _drag.block_id: anchor = bar.at
	return snappedf((_x-106)/96 - anchor, 0.1)

func _gui_input(event: InputEvent) -> void:
	if not is_instance_valid(segment) or segment.playing: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position / _scale
		if event.pressed:
			_drag = _hit(pos)
			if _drag.is_empty(): return
			_x = _left(_drag.at)
			_grab = pos.x - _x
		elif not _drag.is_empty():
			var ops: Array = segment.audio_controls.duplicate(true)
			if not is_equal_approx(_x, _left(_drag.at)):
				ops[_drag.index].offset = _offset()
				Controls.commit(segment, history, ops, "Move Audio Control")
			_drag = {}
		accept_event()
		queue_redraw()
	elif event is InputEventMouseMotion and not _drag.is_empty():
		_x = maxf(106, event.position.x / _scale - _grab)
		queue_redraw()
