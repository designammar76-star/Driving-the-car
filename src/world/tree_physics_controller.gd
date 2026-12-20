extends Node3D
class_name TreePhysicsController

## Gives trees natural continuous wind sway + physical spring-damper bending
## when struck by a vehicle, with snap/fall behavior on high-speed impacts.

@export var sway_target: Node3D
@export var wind_sway_amplitude_deg: float = 2.6
@export var wind_sway_speed: float = 1.45
@export var spring_stiffness: float = 18.0
@export var spring_damping: float = 4.2
@export var snap_speed_ms: float = 16.0

var _wind_dir: Vector3 = Vector3(1.0, 0.0, 0.3).normalized()
var _wind_strength: float = 0.35
var _phase: float = 0.0

var _tilt_angle: Vector2 = Vector2.ZERO
var _tilt_vel: Vector2 = Vector2.ZERO
var _snapped: bool = false
var _snap_dir: Vector3 = Vector3.FORWARD


func _ready() -> void:
	if sway_target == null:
		sway_target = self
	_phase = fmod(absf(global_position.x * 0.37 + global_position.z * 0.61), TAU)
	if EventBus.has_signal("wind_updated"):
		EventBus.connect("wind_updated", _on_wind_updated)


func _on_wind_updated(direction: Vector3, strength: float) -> void:
	if direction.length() > 0.01:
		_wind_dir = direction.normalized()
	_wind_strength = clampf(strength, 0.0, 2.5)


func _process(delta: float) -> void:
	if sway_target == null:
		return
	if _snapped:
		var target_rad := deg_to_rad(78.0)
		var fall_x := _snap_dir.z * target_rad
		var fall_z := -_snap_dir.x * target_rad
		sway_target.rotation.x = lerpf(sway_target.rotation.x, fall_x, minf(1.0, delta * 3.8))
		sway_target.rotation.z = lerpf(sway_target.rotation.z, fall_z, minf(1.0, delta * 3.8))
		return

	_phase += delta * wind_sway_speed * (0.7 + _wind_strength * 0.65)
	var gust := sin(_phase) * 0.65 + sin(_phase * 2.3 + 1.1) * 0.35
	var wind_rad := deg_to_rad(wind_sway_amplitude_deg * _wind_strength) * gust

	# Spring-damper integration for external collision bending
	var accel := -spring_stiffness * _tilt_angle - spring_damping * _tilt_vel
	_tilt_vel += accel * delta
	_tilt_angle += _tilt_vel * delta

	sway_target.rotation.x = _wind_dir.z * wind_rad + _tilt_angle.x
	sway_target.rotation.z = -_wind_dir.x * wind_rad + _tilt_angle.y


func apply_vehicle_impact(impact_velocity: Vector3) -> void:
	if _snapped:
		return
	var speed := impact_velocity.length()
	var dir := Vector3(impact_velocity.x, 0.0, impact_velocity.z)
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	else:
		dir = dir.normalized()

	var force := clampf(speed / snap_speed_ms, 0.15, 1.5)
	if speed >= snap_speed_ms:
		_snapped = true
		_snap_dir = dir
		EventBus.tree_impacted.emit(name, force, true)
	else:
		_tilt_vel += Vector2(dir.z * force * 4.5, -dir.x * force * 4.5)
		EventBus.tree_impacted.emit(name, force, false)
