extends GPUParticles3D
## Lightweight mobile rain streak emitter synced to WeatherSystem & GraphicsManager.

@export var follow_target: Node3D

func _ready() -> void:
	emitting = false
	amount = 140
	lifetime = 0.75
	local_coords = false

func configure_for_weather(wetness: float) -> void:
	var preset := GraphicsManager.current_preset
	if wetness < 0.35 or preset == "LOW":
		emitting = false
		return
	amount = 260 if preset == "HIGH" else 140
	emitting = true

func _process(_delta: float) -> void:
	if follow_target != null and emitting:
		global_position = follow_target.global_position + Vector3(0.0, 14.0, 0.0)
