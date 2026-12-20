extends GPUParticles3D
## Lightweight rear-wheel drift smoke burst triggered by handbrake or lateral slip.

var active_drift: bool = false

func _ready() -> void:
	emitting = false
	amount = 28
	lifetime = 0.6

func set_drifting(is_drifting: bool) -> void:
	if active_drift == is_drifting:
		return
	active_drift = is_drifting
	emitting = is_drifting and GraphicsManager.current_preset != "LOW"
