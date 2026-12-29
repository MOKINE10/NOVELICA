extends SceneTree

const Plan = preload("res://Core/Audio/AudioPlan.gd")
const State = preload("res://Core/Audio/AudioState.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func check_loop_range(lengths: Dictionary) -> void:
	var blocks := [{"id":"long","hold_start":0.0,"wait":5.0}]
	check(Plan.create("BGM", "Play").loop and Plan.create("Ambient", "Play").loop and not Plan.create("Voice", "Play").has("loop"), "Music loops unless told otherwise")
	var play := {"track":"BGM","action":"Play","asset":"tone"}
	var state := State.new()
	state.start(Plan.build(blocks, [play], lengths))
	state.advance_to(1.25)
	check(is_equal_approx(state.tracks.BGM.position, 0.25), "Whole file without a range")
	state = State.new()
	var plan := Plan.build(blocks, [play.merged({"loop_start":0.4,"loop_end":0.9})], lengths)
	state.start(plan)
	state.advance_to(0.8)
	check(is_equal_approx(state.tracks.BGM.position, 0.8), "The intro plays first")
	state.advance_to(1.0)
	check(is_equal_approx(state.tracks.BGM.position, 0.5), "Return to Loop Start")
	state.advance_to(1.5)
	check(is_equal_approx(state.tracks.BGM.position, 0.5), "Repeat only the range")
	check(state.persistent_tracks().BGM.loop_start == 0.4, "Hand the range to the next Segment")
	state = State.new()
	state.start(Plan.build(blocks, [play.merged({"loop_start":0.4})], lengths))
	state.advance_to(1.1)
	check(is_equal_approx(state.tracks.BGM.position, 0.5), "An end of 0 is the end of the file")
	for bad in [{"loop_start":-1.0}, {"loop_start":0.5,"loop_end":0.5}, {"loop_start":0.5,"loop_end":0.2}]:
		check(not Plan.validate(play.merged(bad), {}).is_empty(), "Reject range %s" % bad)
	check(Plan.validate(play.merged({"loop":false,"loop_start":0.5,"loop_end":0.2}), {}).is_empty(), "A range is unused without Loop")
	check(Plan.build(blocks, [play.merged({"loop_start":1.0})], lengths).errors.size() == 1 and Plan.build(blocks, [play.merged({"loop_end":1.5})], lengths).errors.size() == 1, "Reject a range beyond the file")

# Moving to another Segment while music plays.
func check_carry(blocks: Array, lengths: Dictionary) -> void:
	var play := {"track":"BGM","action":"Play","asset":"music","volume":0.5,"fade_duration":0.5}
	var first := Plan.build(blocks, [play], lengths)
	var state := State.new()
	state.start(first)
	state.advance_to(1.0)
	var serial: int = state.tracks.BGM.serial
	state.carry()
	check(state.tracks.is_empty() and state.carrying, "Hold the music")
	state.start(first)
	check(not state.carrying and state.tracks.BGM.serial == serial and is_equal_approx(state.tracks.BGM.position, 1.0), "Back to its own Play without a restart")
	state.advance_to(0.4)
	check(is_equal_approx(state.tracks.BGM.volume, 0.5) and is_equal_approx(state.tracks.BGM.position, 1.4), "No second fade in")
	state.advance_to(first.duration)
	state.start(Plan.build(blocks, [], lengths, {"BGM":state.tracks.BGM.merged({"position":0.7,"serial":1}, true)}, 1))
	check(state.tracks.BGM.serial == serial, "The next Segment continues it as well")
	state.tracks.BGM.volume = 0.1
	state.tracks.BGM.target = 0.1
	state.carry()
	state.start(Plan.build(blocks, [play.merged({"offset":0.3})], lengths))
	check(state.tracks.BGM.volume == 0.1, "Plays on before a later Play")
	state.advance_to(0.9)
	check(state.tracks.BGM.serial == serial and is_equal_approx(state.tracks.BGM.volume, 0.5), "Which restores the volume")
	state.carry()
	state.start(Plan.build(blocks, [play.merged({"asset":"other"}, true)], lengths))
	check(state.tracks.BGM.asset == "other" and state.tracks.BGM.position == 0.0, "Another song starts from its head")
	state.carry()
	state.start(Plan.build(blocks, [], lengths))
	check(state.tracks.is_empty(), "Silence at a destination without music")
	state.start(first)
	state.carry()
	state.start(Plan.build(blocks, [{"track":"BGM","action":"Stop"}, play], lengths))
	check(is_zero_approx(state.tracks.BGM.position), "An authored Stop restarts it")

const FadeCurve = preload("res://Core/Audio/FadeCurve.gd")
func check_curves() -> void:
	for name in FadeCurve.NAMES:
		check(is_zero_approx(FadeCurve.ratio(name, 0.0)) and is_equal_approx(FadeCurve.ratio(name, 1.0), 1.0), "Ends of " + name)
		var last := 0.0
		for i in 21:
			check(FadeCurve.ratio(name, i / 20.0) >= last - 1e-6, "Never back: " + name)
			last = FadeCurve.ratio(name, i / 20.0)
	check(is_equal_approx(FadeCurve.ratio("Linear", 0.3), 0.3) and FadeCurve.ratio("Log 3", 0.3) > FadeCurve.ratio("Log 1", 0.3) and FadeCurve.ratio("Log 1", 0.3) > 0.3 and FadeCurve.ratio("Exp 1", 0.3) < 0.3 and FadeCurve.ratio("Exp 3", 0.3) < FadeCurve.ratio("Exp 1", 0.3), "Fast at first or at the end")
	var blocks := [{"id":"a", "hold_start":0.0, "wait":3.0}]
	var play := {"track":"BGM", "action":"Play", "asset":"music", "fade_duration":1.0}
	check(not Plan.create("BGM", "Play").has("fade_curve") and Plan.validate(play.merged({"fade_curve":"Log 1"}), {}).is_empty() and not Plan.validate(play.merged({"fade_curve":"Log 2"}), {}).is_empty(), "Validation")
	for name in FadeCurve.NAMES:
		# The volume must not depend on the frame rate.
		for steps in [3, 50]:
			var state := State.new()
			state.start(Plan.build(blocks, [play.merged({"fade_curve":name}), {"track":"BGM", "action":"Stop", "offset":2.0, "fade_duration":0.5, "fade_curve":name}], {"music":10.0}))
			for i in steps: state.advance_to(0.6 * (i + 1) / steps)
			check(absf(state.tracks.BGM.volume - FadeCurve.ratio(name, 0.6)) < 1e-4, "%s in %d steps: %s" % [name, steps, state.tracks.BGM.volume])
			state.advance_to(1.5)
			check(is_equal_approx(state.tracks.BGM.volume, 1.0), "Complete")
			state.advance_to(2.25)
			check(absf(state.tracks.BGM.volume - (1.0 - FadeCurve.ratio(name, 0.5))) < 1e-4, "Out with " + name)

func _initialize() -> void:
	check_curves()
	for curve in FadeCurve.NAMES:
		var music := State.new()
		var cue := {"action":"BGM Stop", "fade_duration":1.0, "fade_curve":curve}
		music.stop_music(cue)
		check(music.tracks.is_empty(), "silence stays silent")
		var bar := Plan.build([{"id":"m","hold_start":0.0,"wait":3.0}], [{"track":"BGM","action":"Play","asset":"tone"}], {"tone":1.0})
		music.start(bar)
		music.stop_music(cue)
		music.rate = 2.0
		music.advance_to(0.2)
		music.play_on(0.1)
		var gain := 1.0 - FadeCurve.ratio(curve, 0.3)
		check(is_equal_approx(music.tracks.BGM.volume, gain), "speed and pause " + curve)
		music.stop_music({"action":"BGM Stop", "fade_duration":0.4, "fade_curve":"Linear"})
		music.start(bar)
		music.advance_to(0.2)
		check(is_equal_approx(music.tracks.BGM.volume, gain * 0.5), "overwrite and same song " + curve)
		music.advance_to(0.4)
		check(music.tracks.is_empty(), "fade ends " + curve)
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
	check_carry(blocks, lengths.merged({"other":3.0}))
	check_loop_range(lengths)
	print("Core audio ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
