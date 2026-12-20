@tool
extends RefCounted

# All positions and fade times use the playback clock. No stream objects here.
var tracks := {}
var serial := 0
var elapsed := 0.0
var _events: Array = []
var _next := 0
var _duration := 0.0

func start(plan: Dictionary) -> void:
	tracks = plan.initial.duplicate(true)
	serial = plan.serial
	elapsed = 0.0
	_events = plan.events
	_duration = plan.duration
	_next = 0
	advance_to(0.0)

func _step(delta: float) -> void:
	if delta <= 0.0: return
	for key in tracks.keys():
		var state: Dictionary = tracks[key]
		state.position += delta * state.pitch
		if state.position + 1e-9 >= state.length:
			if not state.loop:
				tracks.erase(key)
				continue
			state.position = fposmod(state.position, state.length)
		if state.remaining > 0.0:
			var amount := minf(1.0, delta / state.remaining)
			state.volume = lerpf(state.volume, state.target, amount)
			state.remaining = maxf(0.0, state.remaining - delta)
			if state.remaining < 1e-9:
				state.remaining = 0.0
				state.volume = state.target
				if state.stopping: tracks.erase(key)

func _apply(event: Dictionary) -> void:
	var key: String = event.key
	var state: Dictionary = tracks.get(key, {})
	var fade: float = event.fade_duration
	if event.action == "Play":
		if event.persistent and state.get("asset", "") == event.asset: return
		serial += 1
		state = {"asset": event.asset, "length": event.length, "position": 0.0,
			"volume": 0.0, "serial": serial, "loop": event.loop, "pitch": event.pitch,
			"pan": event.pan, "persistent": event.persistent}
		tracks[key] = state
	elif state.is_empty():
		return
	state.stopping = event.action == "Stop"
	state.target = 0.0 if state.stopping else event.volume
	state.remaining = fade
	if fade == 0.0:
		state.volume = state.target
		if state.stopping: tracks.erase(key)

func advance_to(time: float) -> void:
	if time < elapsed or not is_finite(time): return
	time = minf(time, _duration)
	while _next < _events.size() and _events[_next].at <= time + 1e-9:
		var event: Dictionary = _events[_next]
		_step(event.at - elapsed)
		elapsed = event.at
		_apply(event)
		_next += 1
	_step(time - elapsed)
	elapsed = time
	if elapsed + 1e-9 >= _duration:
		for key in tracks.keys():
			if not tracks[key].persistent: tracks.erase(key)

# A Group exit starts a separate clock, with the same players and gains.
# Never restart an already shorter Stop or wait for an inaudible track.
func begin_exit(durations: Dictionary) -> float:
	_events = []
	_next = 0
	elapsed = 0.0
	_duration = 0.0
	for key in tracks.keys():
		var state: Dictionary = tracks[key]
		var duration: float = durations.get(key, 0.0)
		if not state.persistent or state.volume <= 0.0: duration = 0.0
		if state.stopping: duration = minf(duration, state.remaining)
		if not state.loop: duration = minf(duration, (state.length - state.position) / state.pitch)
		_apply({"key": key, "action": "Stop", "fade_duration": maxf(duration, 0.0)})
		_duration = maxf(_duration, duration)
	return _duration

func persistent_tracks() -> Dictionary:
	var result := {}
	for key in tracks:
		if tracks[key].persistent: result[key] = tracks[key].duplicate()
	return result
