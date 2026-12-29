@tool
extends RefCounted
const FadeCurve = preload("res://Core/Audio/FadeCurve.gd")

# Start times and fades use the playback clock. No stream objects here.
var tracks := {}
var serial := 0
var elapsed := 0.0
var _events: Array = []
var _next := 0
var _duration := 0.0
# Story seconds per real second. Voices follow the story. Music and effects keep
# sounding at their own speed, so their positions advance in real time.
var rate := 1.0
# Music no longer matches the positions planned for uninterrupted, normal playback.
var _drifted := false
# Music kept across a move to another Segment, until its audio starts.
var carrying := false
var carried := {}

static func follows_story(key: String) -> bool:
	return key.begins_with("Voice ")

# BGM and Ambient belong to the scene, not to the moment, and outlast a pause.
static func is_music(key: String) -> bool:
	return key in ["BGM", "Ambient"]

# Leave the current Segment for any other one. Music which is also heard there
# plays on without a break.
func carry() -> void:
	carried.merge(persistent_tracks(), true)
	carrying = true
	tracks = {}
	_events = []

# Keep only the songs which the destination already plays at its head, or starts
# as the first operation of that track. In the middle of a plan, keep the songs
# which are heard at that time.
func adopt(plan: Dictionary, time := 0.0) -> void:
	if time > 0.0:
		var there := _music_at(plan, time)
		for key in carried.keys():
			if not there.has(key) or there[key].asset != carried[key].asset or there[key].loop != carried[key].loop: carried.erase(key)
		return
	for key in carried.keys():
		var planned: Dictionary = plan.initial.get(key, {})
		if planned.is_empty():
			for event in plan.events:
				if event.key != key: continue
				if event.action == "Play": planned = event
				break
		if planned.get("asset", "") != carried[key].asset or planned.loop != carried[key].loop: carried.erase(key)

func _music_at(plan: Dictionary, time: float) -> Dictionary:
	var other = get_script().new()
	other.start(plan)
	other.advance_to(time)
	return other.persistent_tracks()

func _start_carried(plan: Dictionary) -> void:
	adopt(plan)
	tracks = plan.initial.duplicate(true)
	_drifted = not carried.is_empty()
	for key in carried:
		var state: Dictionary = carried[key]
		var planned: Dictionary = plan.initial.get(key, {})
		if planned.is_empty():
			# Its Play will only correct the volume.
			state.merge({"resuming": true, "stopping": false, "remaining": 0.0, "target": state.volume}, true)
			_take_curve(state, {})
		else:
			state.merge({"stopping": planned.stopping, "remaining": planned.remaining, "target": planned.target}, true)
			_take_curve(state, planned)
			if planned.remaining == 0.0 or planned.has("function_stop"): state.volume = planned.volume
		tracks[key] = state
	serial = maxi(serial, plan.serial) if _drifted else plan.serial
	carried = {}
	carrying = false

func start(plan: Dictionary) -> void:
	if carrying: _start_carried(plan)
	else: _start_next(plan)
	elapsed = 0.0
	_events = plan.events
	_duration = plan.duration
	_next = 0
	advance_to(0.0)

# Starts in the middle of a plan, at the head of a Block. Music is where it
# would be by then. Voices and effects of the Blocks before are over, except for
# those which lead into this one.
func enter(plan: Dictionary, time: float) -> void:
	var kept := {}
	var last := serial
	if carrying and time > 0.0:
		adopt(plan, time)
		kept = carried
		carried = {}
		carrying = false
		_drifted = false
	start(plan)
	advance_to(time)
	for key in tracks.keys():
		if not tracks[key].persistent and tracks[key].get("head", 0.0) + 1e-6 < time and tracks[key].position > tracks[key].get("from", 0.0) + 1e-6: tracks.erase(key)
	for key in kept:
		# The planned volume, at the place which is really heard.
		var planned: Dictionary = tracks[key]
		var state: Dictionary = kept[key]
		state.merge({"resuming": false, "stopping": planned.stopping, "remaining": planned.remaining, "target": planned.target}, true)
		_take_curve(state, planned)
		if planned.remaining == 0.0 or planned.has("function_stop"): state.volume = planned.volume
		tracks[key] = state
		_drifted = true
	if not kept.is_empty(): serial = maxi(serial, last)

func _start_next(plan: Dictionary) -> void:
	var live := tracks
	tracks = plan.initial.duplicate(true)
	if _drifted:
		# Go on from what is really heard instead of jumping to the planned position.
		tracks = {}
		for key in live:
			if live[key].persistent or live[key].get("ringing", false): tracks[key] = live[key]
	serial = maxi(serial, plan.serial) if _drifted else plan.serial

func _step(delta: float) -> void:
	if delta <= 0.0: return
	if rate != 1.0: _drifted = true
	for key in tracks.keys():
		_step_track(key, tracks[key], delta if follows_story(key) else delta / rate, delta)

func _step_track(key: String, state: Dictionary, heard: float, delta: float) -> void:
	state.position += heard * state.pitch
	var end: float = state.loop_end if state.loop else state.length
	if state.position + 1e-9 >= end:
		if not state.loop:
			tracks.erase(key)
			return
		# Everything before the loop start is an intro, heard only once.
		state.position = state.loop_start + fposmod(state.position - state.loop_start, end - state.loop_start)
	if state.remaining > 0.0:
		var amount := minf(1.0, delta / state.remaining)
		if state.has("curve"): amount = FadeCurve.step(state.curve, 1.0 - state.remaining / state.span, 1.0 - (state.remaining - delta) / state.span)
		state.volume = lerpf(state.volume, state.target, amount)
		state.remaining = maxf(0.0, state.remaining - delta)
		if state.remaining < 1e-9:
			state.remaining = 0.0
			state.volume = state.target
			if state.stopping: tracks.erase(key)

# A fade which goes on in another plan keeps its curve. Linear ones have none.
static func _take_curve(state: Dictionary, from: Dictionary) -> void:
	for key in ["curve", "span", "function_stop"]:
		if from.has(key): state[key] = from[key]
		else: state.erase(key)

func _apply(event: Dictionary) -> void:
	var key: String = event.key
	var state: Dictionary = tracks.get(key, {})
	var fade: float = event.fade_duration
	if event.action == "Play":
		if event.persistent and state.get("asset", "") == event.asset:
			if not state.get("resuming", false): return
			state.erase("resuming")
		else:
			serial += 1
			state = {"asset": event.asset, "length": event.length, "position": event.get("play_from", 0.0),
				"volume": 0.0, "serial": serial, "loop": event.loop, "pitch": event.pitch,
				"loop_start": event.loop_start, "loop_end": event.loop_end,
				"pan": event.pan, "persistent": event.persistent}
			# Leads into the Block which begins then.
			if event.get("offset", 0.0) < 0.0: state.head = event.at - event.offset
			if not event.persistent and state.position > 0.0: state.from = state.position
			tracks[key] = state
	elif state.is_empty():
		return
	state.erase("function_stop")
	state.stopping = event.action == "Stop"
	state.target = 0.0 if state.stopping else event.volume
	state.remaining = fade
	var curve: String = event.get("fade_curve", FadeCurve.LINEAR)
	_take_curve(state, {"curve": curve, "span": fade} if curve != FadeCurve.LINEAR and fade > 0.0 else {})
	if fade == 0.0:
		state.volume = state.target
		if state.stopping: tracks.erase(key)

# Only these fades run during Functions. Ordinary timeline cues keep their old clock.
func stop_music(step: Dictionary) -> void:
	var key: String = step.action.get_slice(" ", 0)
	if not tracks.has(key): return
	_drifted = true
	_apply({"key": key, "action": "Stop", "fade_duration": step.fade_duration, "fade_curve": step.fade_curve})
	if tracks.has(key): tracks[key].function_stop = true

# A paused story can still finish the fade. Query the live clock on every frame.
func stop_wait(step: Dictionary) -> float:
	if not step.get("wait_for_completion", false): return 0.0
	var track: Dictionary = tracks.get(step.action.get_slice(" ", 0), {})
	if not track.has("function_stop"): return 0.0
	if track.loop: return track.remaining
	return minf(track.remaining, maxf(0.0, (track.length - track.position) / track.pitch))

func advance_functions(seconds: float) -> bool:
	if seconds <= 0.0: return false
	var changed := false
	for key in tracks.keys():
		if tracks[key].get("function_stop", false):
			_step_track(key, tracks[key], seconds, seconds)
			changed = true
	return changed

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
			if tracks[key].persistent: continue
			if _drifted and _rings_out(key): tracks[key].ringing = true
			else: tracks.erase(key)

# The story waits for a click. Music goes on, and fades reach their end.
func hold(delta: float) -> void:
	_drifted = true
	for key in tracks.keys():
		_step_track(key, tracks[key], delta * rate if follows_story(key) else delta, delta)

# The story is paused, but its music is not.
func play_on(delta: float) -> void:
	for key in tracks.keys():
		if not is_music(key): continue
		_drifted = true
		_step_track(key, tracks[key], delta, delta)

# A click ends the Block before its planned end. Voices stop there, and sounds
# which would have started in between are left out. Music goes on from where it
# is heard, only its fades reach their end. With cut_from, effects which began
# since that time stop as well. Sounds which lead into the next Block stay. With
# keep_voices the Segment is not left yet, so what is being said is said to its end.
func skip_to(time: float, cut_from := -1.0, keep_voices := false) -> void:
	_drifted = true
	time = minf(time, _duration)
	for key in tracks.keys():
		var state: Dictionary = tracks[key]
		var recent: bool = cut_from >= 0.0 and not state.persistent and (state.position - state.get("from", 0.0)) / state.pitch <= elapsed - cut_from + 1e-6
		if (follows_story(key) and not keep_voices or recent) and state.get("head", 0.0) + 1e-6 < time: tracks.erase(key)
	while _next < _events.size() and _events[_next].at + 1e-9 < time:
		var event: Dictionary = _events[_next]
		_next += 1
		var leads: bool = event.get("offset", 0.0) < 0.0 and event.at - event.offset + 1e-6 >= time
		if not event.persistent and event.action == "Play" and not leads: continue
		_skip_step(event.at)
		_apply(event)
	_skip_step(maxf(time, elapsed))
	advance_to(time)

func _skip_step(time: float) -> void:
	for key in tracks.keys(): _step_track(key, tracks[key], 0.0, time - elapsed)
	elapsed = time

# At a higher speed the Segment can end before an effect which was planned to
# finish within it. Let that one ring out instead of cutting it off.
func _rings_out(key: String) -> bool:
	if follows_story(key) or tracks[key].stopping: return false
	for i in range(_events.size() - 1, -1, -1):
		var event: Dictionary = _events[i]
		if event.key == key and event.action == "Play":
			return not event.get("cut_at_end", false)
	return tracks[key].get("ringing", false)

# A Group exit starts a separate clock, with the same players and gains.
# Never restart an already shorter Stop or wait for an inaudible track.
func begin_exit(durations: Dictionary) -> float:
	_events = []
	_next = 0
	elapsed = 0.0
	_duration = 0.0
	rate = 1.0
	for key in tracks.keys():
		var state: Dictionary = tracks[key]
		if state.get("ringing", false): continue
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
