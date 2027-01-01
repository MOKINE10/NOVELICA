@tool
extends VideoStreamPlayer

# Decode normally between Block updates. Seek only on entry or large clock jumps.
const Mixer = preload("res://Runtime/Godot/Audio/Mixer.gd")
const VideoFile = preload("res://Runtime/Godot/Display/VideoFile.gd")
const DRIFT_LIMIT := 0.12
var _started := false
var _ended := false

const PictureFit = preload("res://Core/Layout/PictureFit.gd")
var _fit := PictureFit.STRETCH

func apply_fit(fit: String, bars: String, color: Color) -> void:
	set_process(false)
	_fit = fit
	if fit == PictureFit.STRETCH or stream == null: return
	var frame := get_parent() as Control
	if fit == PictureFit.CONTAIN and bars == "Color":
		var background := ColorRect.new()
		background.color = color
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(background)
		frame.move_child(background, 0)
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.resized.connect(_layout_video)
	_layout_video()

func _layout_video() -> void:
	var frame := get_parent() as Control
	if frame == null: return
	var texture := get_video_texture()
	var source := texture.get_size() if texture != null else Vector2.ZERO
	set_process(source.x <= 0 or source.y <= 0)
	var area := frame.size
	var shown := PictureFit.shown([source.x, source.y], [area.x, area.y], _fit)
	size = area / Vector2(shown[0], shown[1])
	position = (area - size) * 0.5

# Some decoders only know their dimensions after the first frame.
func _process(_delta: float) -> void:
	_layout_video()

func configure(source: VideoStream, muted: bool) -> void:
	expand = true
	bus = Mixer.bus("Video")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	volume = 0.0 if muted else 1.0
	stream = VideoFile.playable(source)
	if stream == null or get_stream_length() <= 0.0: return
	if stream.is_class("NativeVideoStream") or stream.is_class("VideoStreamWebm"):
		_present_frame(0.0)
		# WebM clears its texture on stop. Leave the muted preview paused.
		if stream.is_class("NativeVideoStream"): stop()
		return
	# Seek with playback paused to draw the first frame without starting audio.
	paused = true
	play()
	stream_position = 0.0
	stop()

# WebM also needs an unpaused tick to display a seek.
# Native Video queues a rewind on seek(0). A positive seek decodes the
# requested frame, but the texture is only presented by the next player tick.
func _present_frame(seconds: float) -> void:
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
		if stream.is_class("VideoStreamWebm"):
			# The decoder rewinds on EOF, including when a seek plus one tick
			# crosses the audio tail. Keep the decoded frame on normal playback.
			if _started and is_playing() and stream_position >= get_stream_length() - 0.05:
				paused = true
			else:
				var margin := 0.04
				while true:
					_present_frame(maxf(0.0, get_stream_length() - margin))
					if is_playing() or margin >= get_stream_length(): break
					margin *= 2.0
			_ended = true
			return
		if stream.is_class("NativeVideoStream"):
			_present_frame(maxf(0.0, get_stream_length() - 0.001))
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
		if not is_playing(): play()
		if seconds > 0.0: stream_position = seconds
	elif is_playing() and absf(stream_position - seconds) > DRIFT_LIMIT:
		stream_position = seconds

func set_suspended(value: bool) -> void:
	if _started and not _ended: paused = value
