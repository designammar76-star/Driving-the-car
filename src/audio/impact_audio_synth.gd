extends Node
class_name ImpactAudioSynth

## Procedural collision SFX synthesizer scaled dynamically by impact severity.
## Combines low metallic thud + filtered crunch/glass burst via AudioStreamGenerator.

@export var mix_rate: float = 22050.0
@export var master_gain: float = 0.85

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _thud_env: float = 0.0
var _crunch_env: float = 0.0
var _thud_phase: float = 0.0
var _thud_freq: float = 110.0
var _crunch_gain: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = mix_rate
	gen.buffer_length = 0.12
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	if EventBus.has_signal("vehicle_impact"):
		EventBus.connect("vehicle_impact", _on_vehicle_impact)


func _on_vehicle_impact(severity: float, _speed_kmh: float, _zone: String, _world_pos: Vector3) -> void:
	trigger_impact(severity)


func trigger_impact(severity: float) -> void:
	var s := clampf(severity, 0.05, 1.0)
	_thud_env = maxf(_thud_env, 0.35 + s * 0.65)
	_thud_freq = lerpf(135.0, 58.0, s)
	_crunch_env = maxf(_crunch_env, s * 0.95)
	_crunch_gain = lerpf(0.25, 0.92, s)


func _process(delta: float) -> void:
	if _playback == null:
		return
	var frames_available := _playback.get_frames_available()
	var dt := 1.0 / mix_rate
	for _i in range(frames_available):
		var sample := 0.0
		if _thud_env > 0.001:
			_thud_phase += TAU * _thud_freq * dt
			sample += sin(_thud_phase) * _thud_env * 0.72
			_thud_env *= 0.99935
			_thud_freq = maxf(38.0, _thud_freq * 0.99985)
		if _crunch_env > 0.001:
			var noise := _rng.randf_range(-1.0, 1.0)
			sample += noise * _crunch_env * _crunch_gain * 0.45
			_crunch_env *= 0.9988
		sample = clampf(sample * master_gain, -0.98, 0.98)
		_playback.push_frame(Vector2(sample, sample))
