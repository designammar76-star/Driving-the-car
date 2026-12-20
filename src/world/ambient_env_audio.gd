extends AudioStreamPlayer
## Lightweight procedural wind & rain ambience scaled by vehicle speed and weather wetness.

var _playback: AudioStreamGeneratorPlayback
var _speed_kmh: float = 0.0
var _wetness: float = 0.0
var _noise_state: float = 0.0

func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 16000.0
	gen.buffer_length = 0.12
	stream = gen
	volume_db = -22.0
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback
	EventBus.vehicle_telemetry_updated.connect(func(spd, _r, _m, _g, _f): _speed_kmh = absf(spd))

func set_wetness(w: float) -> void:
	_wetness = clampf(w, 0.0, 1.0)

func _process(_delta: float) -> void:
	if _playback == null:
		return
	var gain := clampf(_speed_kmh / 240.0, 0.0, 0.55) * 0.35 + _wetness * 0.45
	var frames := _playback.get_frames_available()
	for i in range(frames):
		var white := randf_range(-1.0, 1.0)
		_noise_state = lerpf(_noise_state, white, 0.18 + _wetness * 0.25)
		var s := _noise_state * gain
		_playback.push_frame(Vector2(s, s))
