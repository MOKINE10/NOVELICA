@tool
extends VideoStreamPlayer

# Decode normally between Block updates. Seek only on entry or large clock jumps.
const Mixer = preload("res://Runtime/Godot/Audio/Mixer.gd")
const VideoFile = preload("res://Runtime/Godot/Display/VideoFile.gd")
const DRIFT_LIMIT := 0.12
var _started := false
var _ended := false

func configure(source: VideoStream, muted: bool) -> void:
	expand = true
	bus = Mixer.bus("Video")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	volume = 0.0 if muted else 1.0
	stream = VideoFile.playable(source)
	if stream == null or get_stream_length() <= 0.0: return
	if stream.is_class("NativeVideoStream"):
		_present_native_frame(0.0)
		stop()
		return
	# Seek with playback paused to draw the first frame without starting audio.
	paused = true
	play()
	stream_position = 0.0
	stop()

# Native Video queues a rewind on seek(0). A positive seek decodes the
# requested frame, but the texture is only presented by the next player tick.
func _present_native_frame(seconds: float) -> void:
	var gain := volume
	volume = 0.0
	paused = false
	if not is_playing(): play()
	stream_position = maxf(minf(0.0001, get_stream_length() * 0.5), seconds)
	notification(Node.NOTIFICATION_INTERNAL_PROCESS)
	paused = true
	volume = gain

func present(seconds: float, ended: bool) -> void:
	if stream == null or _ended or get_stream_length() <= 0.0: return
	if ended:
		if stream.is_class("NativeVideoStream"):
			_present_native_frame(maxf(0.0, get_stream_length() - 0.001))
			_ended = true
			return
		# Theora rewinds on stop. Keep the final frame for Wait and longer layers.
		paused = true
		if not is_playing(): play()
		stream_position = maxf(0.0, get_stream_length() - 0.001)
		_ended = true
		return
	if not _started:
		_started = true
		paused = false
		play()
		if seconds > 0.0: stream_position = seconds
	elif is_playing() and absf(stream_position - seconds) > DRIFT_LIMIT:
		stream_position = seconds

func set_suspended(value: bool) -> void:
	if _started and not _ended: paused = value
