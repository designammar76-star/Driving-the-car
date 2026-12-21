extends Node
## Lightweight 24-hour solar cycle optimized for mobile GPUs.

@export var sun_light: DirectionalLight3D
@export var world_env: WorldEnvironment
@export var hour_of_day: float = 10.5
@export var day_speed_hours_per_sec: float = 0.02 # 1 full cycle ~ 20 real min

var _auto_lights_state: bool = false
var _has_initialized_lighting_period: bool = false


func _process(delta: float) -> void:
	hour_of_day = fposmod(hour_of_day + day_speed_hours_per_sec * delta, 24.0)
	_apply_sun()


func set_hour(h: float) -> void:
	hour_of_day = fposmod(h, 24.0)
	_apply_sun()


func _apply_sun() -> void:
	var is_night := (hour_of_day < 6.0 or hour_of_day >= 19.0)
	if not _has_initialized_lighting_period or is_night != _auto_lights_state:
		_has_initialized_lighting_period = true
		_auto_lights_state = is_night
		EventBus.vehicle_headlights_toggled.emit(is_night)
		EventBus.time_of_day_changed.emit(hour_of_day)

	if sun_light != null:
		var pitch := ((hour_of_day - 6.0) / 12.0) * PI
		sun_light.rotation.x = -clampf(sin(pitch) * 1.15, 0.08, 1.35)
		if is_night:
			sun_light.light_color = Color(0.45, 0.55, 0.78)
			sun_light.light_energy = 0.25
		elif hour_of_day < 7.5 or hour_of_day > 17.5:
			sun_light.light_color = Color(1.0, 0.68, 0.44)
			sun_light.light_energy = 0.78
		else:
			sun_light.light_color = Color(1.0, 0.97, 0.92)
			sun_light.light_energy = 1.05
