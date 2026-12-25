@tool
extends RefCounted

# Changes the length of a voice and keeps its pitch (WSOLA). Short pieces of the
# recording are laid over each other, and each piece is taken from where its
# waveform continues the previous one best. Plain samples only, so any host can use it.
const HOP_SECONDS := 0.015
const SEARCH_SECONDS := 0.008
# The search first compares a thinned signal, then refines to one sample.
const THIN := 8
const REFINE_STEP := 6

# channels: one PackedFloat32Array each, of equal length. Every channel is cut at
# the same places, which keeps the stereo image. Returns [] when cancelled.
static func stretch(channels: Array, mix_rate: float, speed: float, cancelled := Callable()) -> Array:
	var count: int = channels[0].size()
	if speed <= 0.0 or not is_finite(speed) or count == 0: return []
	var mono: PackedFloat32Array = channels[0]
	if channels.size() > 1:
		mono = mono.duplicate()
		for channel in channels.slice(1):
			for i in count: mono[i] += channel[i]
	var hop := maxi(1, roundi(mix_rate * HOP_SECONDS / THIN)) * THIN
	var reach := maxi(1, roundi(mix_rate * SEARCH_SECONDS / THIN))
	var thin := PackedFloat32Array()
	thin.resize(count / THIN)
	for i in thin.size():
		var sum := 0.0
		for k in THIN: sum += mono[i * THIN + k]
		thin[i] = sum
	var fade := PackedFloat32Array()
	fade.resize(hop)
	for i in hop: fade[i] = 0.5 - 0.5 * cos(PI * i / hop)
	var length := roundi(count / speed)
	var result := []
	for channel in channels:
		var output := PackedFloat32Array()
		output.resize(length)
		result.append(output)
	var at := 0
	var frames := ceili(float(length) / hop)
	for frame in frames:
		if cancelled.is_valid() and cancelled.call(): return []
		if frame > 0: at = _next_piece(mono, thin, at + hop, int(frame * hop * speed), hop, reach)
		var to := frame * hop
		for c in channels.size():
			var source: PackedFloat32Array = channels[c]
			var output: PackedFloat32Array = result[c]
			for k in mini(hop, mini(count - at, length - to)):
				output[to + k] += source[at + k] * (fade[k] if frame > 0 else 1.0)
			for k in mini(hop, mini(count - at, length - to) - hop):
				output[to + hop + k] += source[at + hop + k] * (1.0 - fade[k])
			result[c] = output
	return result

# goal: where the previous piece would have continued. wanted: where the speed asks for.
static func _next_piece(mono: PackedFloat32Array, thin: PackedFloat32Array, goal: int, wanted: int, hop: int, reach: int) -> int:
	var origin := goal / THIN
	var middle := wanted / THIN
	var span := hop / THIN
	# Silence matches nothing, and then the wanted position is right.
	var best := 0.0
	var pick := middle
	for start in range(maxi(0, middle - reach), middle + reach + 1):
		var product := 0.0
		var energy := 1e-9
		for k in mini(span, thin.size() - maxi(origin, start)):
			var value := thin[start + k]
			product += thin[origin + k] * value
			energy += value * value
		product /= sqrt(energy)
		if product > best:
			best = product
			pick = start
	var center := pick * THIN
	best = 0.0
	var result := center
	for start in range(maxi(0, center - THIN), center + THIN + 1):
		var product := 0.0
		var energy := 1e-9
		for k in range(0, mini(hop, mono.size() - maxi(goal, start)), REFINE_STEP):
			var value := mono[start + k]
			product += mono[goal + k] * value
			energy += value * value
		product /= sqrt(energy)
		if product > best:
			best = product
			result = start
	return result
