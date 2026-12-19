extends AudioStreamPlayer
## Lightweight procedural RPM engine synthesizer using AudioStreamGenerator.
## Safe mobile fallback until studio recordings are added in Milestone 6.

var _playback: AudioStreamGeneratorPlayback
var _phase: float = 0.0
var _target_rpm: float = 900.0
var _sample_rate: float = 22050.0

func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.1
	stream = gen
	volume_db = -16.0
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback
	EventBus.vehicle_telemetry_updated.connect(func(_s, rpm, _m, _g, _f): _target_rpm = rpm)

func _process(_delta: float) -> void:
	if _playback == null:
		return
	var freq := lerpf(42.0, 215.0, clampf((_target_rpm - 800.0) / 6700.0, 0.0, 1.0))
	var frames := _playback.get_frames_available()
	for i in range(frames):
		_phase = fmod(_phase + freq / _sample_rate, 1.0)
		var sample := sin(_phase * TAU) * 0.45 + sin(_phase * TAU * 2.0) * 0.25 + sin(_phase * TAU * 3.0) * 0.12
		_playback.push_frame(Vector2(sample, sample))
