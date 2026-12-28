@tool
extends RefCounted
# A key which is held, or a wheel which goes on turning, clicks again and again.
# It is shared by all Segments, as the story reaches the next one meanwhile.
# The first click is that of the key itself. A usual press is over before DELAY.
const DELAY := 250
const EVERY := 100
# So many clicks, none later than PAUSE after the one before, are made in a hurry.
# Two of them only complete a text and go on to the next.
const HURRIED := 3
const PAUSE := 300

static var _next := -1
static var _wheel := false
static var _last := -EVERY
static var _repeats := false
static var _clicks := 0
static var _clicked := -PAUSE

# The confirm key or the pressed wheel.
static func begins(event: InputEvent) -> bool:
	if event is InputEventMouseButton: return event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed
	return InputMap.has_action("ui_accept") and event.is_action_pressed("ui_accept")

static func hold(event: InputEvent) -> void:
	_wheel = event is InputEventMouseButton
	_next = Time.get_ticks_msec() + DELAY
	_repeats = false

static func _is_held() -> bool:
	if _next >= 0 and not (Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) if _wheel else Input.is_action_pressed("ui_accept")):
		_next = -1
		_repeats = false
	return _next >= 0

# Whether it is time for the next click.
static func due() -> bool:
	if not _is_held(): return false
	var now := Time.get_ticks_msec()
	if now < _next: return false
	_next = now + EVERY
	_repeats = true
	return true

# A single click, key or step of the wheel.
static func clicked() -> void:
	var now := Time.get_ticks_msec()
	_clicks = _clicks + 1 if now - _clicked < PAUSE else 1
	_clicked = now

# Whether the reader wants to get on, so that no text is typed.
static func hurries() -> bool:
	return _is_held() and _repeats or _clicks >= HURRIED and Time.get_ticks_msec() - _clicked < PAUSE

# A step of the wheel. Many at once do not click faster than a held key.
static func step() -> bool:
	var now := Time.get_ticks_msec()
	if now - _last < EVERY: return false
	_last = now
	return true
