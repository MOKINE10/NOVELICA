extends RefCounted

# Shared by playback and the Block timeline so rounding never differs between them.
static func end_time(duration: float, frequency: float, decay_enabled: bool) -> float:
	if not is_finite(duration) or duration <= 0.0:
		return 0.0
	if decay_enabled or not is_finite(frequency) or frequency <= 0.0:
		return duration
	# sin(TAU * f * t) crosses zero every half-cycle; positive ties round upward.
	return float(roundi(duration * 2.0 * frequency)) / (2.0 * frequency)

static func decay_at(time: float, duration: float) -> float:
	if duration <= 0.0 or time >= duration:
		return 0.0
	return exp(-4.605 * time / duration)

static func sine_offset(time: float, duration: float, frequency: float, gain: float, decay_enabled: bool) -> float:
	var end := end_time(duration, frequency, decay_enabled)
	if time >= end or not is_finite(frequency) or frequency <= 0.0:
		return 0.0
	var envelope := decay_at(time, duration) if decay_enabled else 1.0
	return sin(TAU * frequency * time) * gain * envelope
