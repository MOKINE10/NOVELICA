extends SceneTree

const Plan = preload("res://Core/Audio/AudioPlan.gd")
const State = preload("res://Core/Audio/AudioState.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var blocks := [{"id":"a", "hold_start":0.4, "wait":0.2}, {"id":"b", "hold_start":0.5, "wait":0.0}]
	var ops := [
		{"track":"SE", "action":"Play", "asset":"tone", "block_id":"a", "wait_for_completion":true, "offset":0.12, "pitch":2},
		{"track":"BGM", "action":"Play", "asset":"music", "fade_duration":2.0, "block_id":"a", "wait_for_completion":true},
		{"track":"Ambient", "action":"Play", "asset":"wind"},
		{"track":"Voice", "action":"Play", "asset":"tone", "channel":99, "block_id":"b", "offset":-0.3},
		{"track":"Voice", "action":"Play", "asset":"tone", "channel":0, "block_id":"b"},
		{"track":"Voice", "action":"Stop", "channel":0, "offset":2.3, "fade_duration":0.2},
		{"track":"BGM", "action":"Play", "asset":"music", "offset":1.0},
		{"track":"Ambient", "action":"Volume", "volume":0.2, "fade_duration":2.0, "offset":1.0}]
	var lengths := {"tone":1.0, "music":1.5, "wind":10.0}
	var plan := Plan.build(blocks, ops, lengths)
	check(plan.errors.is_empty() and plan.blocks[1].at == 2.2, "Largest wait then manual Wait")
	check(is_equal_approx(plan.duration, 2.7), "Unsynced voice never extends the Segment")
	var state := State.new()
	state.start(plan)
	state.advance_to(0.2)
	check(state.tracks.has("SE 0") and is_equal_approx(state.tracks["SE 0"].position, 0.2), "Snap offset and scale pitch")
	state.advance_to(1.2)
	check(state.tracks.BGM.serial == 1 and is_equal_approx(state.tracks.BGM.volume, 0.6), "Same music remains in fade")
	state.advance_to(2.4)
	check(state.tracks.has("Voice 99") and is_equal_approx(state.tracks["Voice 0"].volume, 0.5), "Independent overlap")
	state.advance_to(2.9)
	var head := state.persistent_tracks()
	check(state.tracks.size() == 2 and is_equal_approx(head.BGM.position, 1.2), "Loop position and voice cleanup")
	check(plan.events.any(func(event): return event.get("cut_at_end", false) and event.key == "Voice 99"), "Mark clipped voice")
	var tie := Plan.build([{"id":"a", "hold_start":0.3, "wait":0.0}, {"id":"b", "hold_start":1.0, "wait":0.0}], [
		{"track":"SE","action":"Play","asset":"tone","offset":0.3},
		{"track":"SE","action":"Stop","block_id":"b"}], lengths)
	var same_time := State.new()
	same_time.start(tie)
	same_time.advance_to(0.3)
	check(same_time.tracks.is_empty(), "Tied absolute and relative operations run in list order")
	var next := Plan.build(blocks, [{"track":"BGM", "action":"Stop", "fade_duration":0.2}], lengths, head, state.serial)
	state.start(next)
	state.advance_to(0.4)
	check(not state.tracks.has("BGM") and is_equal_approx(state.tracks.Ambient.volume, 0.2), "Restore fade and finish Stop")
	check(head.BGM.volume == 1.0 and head.Ambient.remaining > 0, "Snapshots stay immutable")
	var replaced := Plan.build(blocks, [{"track":"SE","action":"Play","asset":"wind"}, {"track":"SE","action":"Play","asset":"tone"}],lengths)
	check(replaced.events[1].end == 1.0 and replaced.events[0].end == 0, "Same-time operations use list order")
	check(not Plan.validate({"track":"Voice","action":"Stop","channel":-1},{}).is_empty(), "Reject invalid channel")
	check(not Plan.validate(ops[0],{}).is_empty(), "Reject dangling target")
	check(not Plan.validate({"track":"SE","action":"Stop","wait_for_completion":true},{}).is_empty(), "Wait needs an anchor")
	var tail := State.new()
	tail.start(next)
	check(is_equal_approx(tail.begin_exit({"BGM":2.0, "Ambient":0.0}), 0.2), "Preserve shorter Stop and immediately end Ambient")
	tail.advance_to(0.1)
	check(tail.tracks.size() == 1 and is_equal_approx(tail.tracks.BGM.volume, 0.5), "Fade from current gain")
	tail.advance_to(0.2)
	check(tail.tracks.is_empty() and tail.begin_exit({"BGM":2.0}) == 0, "No silent wait after Stop")
	tail.start(Plan.build(blocks, [{"track":"BGM","action":"Play","loop":false,"asset":"tone"}], lengths))
	tail.advance_to(0.75)
	check(tail.begin_exit({"BGM":2.0}) == 0.25, "Non-looping track ends before exit duration")
	print("Core audio ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
