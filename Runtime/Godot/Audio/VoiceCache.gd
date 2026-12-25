@tool
extends RefCounted

# Prepares voices for the chosen speed on worker threads, before they are needed.
# The stretching itself is plain arithmetic in Core.
const TimeStretch = preload("res://Core/Audio/TimeStretch.gd")
const CHUNK := 4096

class Job extends RefCounted:
	var playback: AudioStreamPlayback
	var length := 0.0
	var speed := 1.0
	var mix_rate := 44100.0
	var task := -1
	var cancelled := false
	var stream: AudioStreamWAV

	func run() -> void:
		var channels := _decode()
		if channels.is_empty(): return
		var result := TimeStretch.stretch(channels, mix_rate, speed, func(): return cancelled)
		if not result.is_empty(): stream = _encode(result)

	func _decode() -> Array:
		var total := roundi(length * mix_rate)
		var left := PackedFloat32Array()
		var right := PackedFloat32Array()
		left.resize(total)
		right.resize(total)
		var at := 0
		var stereo := false
		playback.start(0.0)
		while at < total and not cancelled:
			var frames := playback.mix_audio(1.0, mini(CHUNK, total - at))
			if frames.is_empty(): break
			for frame in frames:
				left[at] = frame.x
				right[at] = frame.y
				if frame.x != frame.y: stereo = true
				at += 1
		playback.stop()
		if cancelled or at == 0: return []
		return [left, right] if stereo else [left]

	func _encode(channels: Array) -> AudioStreamWAV:
		var count: int = channels[0].size()
		var width := channels.size() * 2
		var data := PackedByteArray()
		data.resize(count * width)
		for c in channels.size():
			var samples: PackedFloat32Array = channels[c]
			for i in count: data.encode_s16(i * width + c * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
		var result := AudioStreamWAV.new()
		result.format = AudioStreamWAV.FORMAT_16_BITS
		result.stereo = channels.size() > 1
		result.mix_rate = roundi(mix_rate)
		result.data = data
		return result

var _jobs := {}
# Cancelled work still has to be collected from the pool.
var _retired := []

static func _key(asset: String, speed: float) -> String:
	return "%s|%f" % [asset, speed]

# Keep exactly these voices, and start the missing ones in the given order.
# wanted_voices: [asset, speed] pairs.
func prepare(wanted_voices: Array, load_stream: Callable) -> void:
	_collect()
	var wanted := {}
	for voice in wanted_voices:
		if voice[1] != 1.0: wanted[_key(voice[0], voice[1])] = voice
	for key in _jobs.keys():
		if wanted.has(key): continue
		_jobs[key].cancelled = true
		_retired.append(_jobs[key])
		_jobs.erase(key)
	for key in wanted:
		if _jobs.has(key): continue
		var stream: AudioStream = load_stream.call(wanted[key][0])
		if stream != null: _start(key, stream, wanted[key][1])

func _start(key: String, stream: AudioStream, speed: float) -> void:
	var job := Job.new()
	job.playback = stream.instantiate_playback()
	job.length = stream.get_length()
	job.speed = speed
	job.mix_rate = AudioServer.get_mix_rate()
	_jobs[key] = job
	job.task = WorkerThreadPool.add_task(job.run, false, "NOVELICA voice speed")

# False while the voice is being prepared. Starts it if nobody asked for it before.
func is_ready(asset: String, speed: float, stream: AudioStream) -> bool:
	var key := _key(asset, speed)
	if not _jobs.has(key): _start(key, stream, speed)
	return _finish(_jobs[key])

# Null until the voice is ready, or when its file cannot be decoded.
func find(asset: String, speed: float) -> AudioStream:
	var job: Job = _jobs.get(_key(asset, speed))
	if job == null or not _finish(job): return null
	return job.stream

func _finish(job: Job, wait := false) -> bool:
	if job.task < 0: return true
	if not wait and not WorkerThreadPool.is_task_completed(job.task): return false
	WorkerThreadPool.wait_for_task_completion(job.task)
	job.task = -1
	job.playback = null
	return true

func _collect() -> void:
	_retired = _retired.filter(func(job): return not _finish(job))

func clear() -> void:
	prepare([], Callable())
	for job in _retired: _finish(job, true)
	_retired.clear()
