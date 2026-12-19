extends Node3D
## Milestone 1 verification environment.
## Confirms 3D Mobile renderer, lighting, camera orbit, input, and HUD wiring.

@onready var camera_rig: Node3D = %CameraRig
@onready var test_marker: MeshInstance3D = %TestMarker

var _sim_speed: float = 0.0
var _sim_rpm: float = 900.0
var _cam_angle: float = 0.0

func _process(delta: float) -> void:
	var throttle := Input.get_action_strength("throttle")
	var brake := Input.get_action_strength("brake")
	var steer := Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")

	# Lightweight M1 verification feedback (replaced by custom raycast vehicle in M2)
	_sim_speed = clampf(_sim_speed + (throttle * 42.0 - brake * 65.0) * delta, 0.0, 220.0)
	if throttle <= 0.01 and brake <= 0.01:
		_sim_speed = move_toward(_sim_speed, 0.0, 18.0 * delta)
	_sim_rpm = lerpf(900.0, 7400.0, clampf(fmod(_sim_speed, 55.0) / 55.0, 0.0, 1.0))
	var gear := 1 + int(_sim_speed / 55.0)

	_cam_angle += steer * 1.15 * delta
	camera_rig.rotation.y = _cam_angle
	test_marker.position.z = fmod(test_marker.position.z - _sim_speed * 0.1 * delta, 20.0)

	EventBus.vehicle_telemetry_updated.emit(_sim_speed, _sim_rpm, 7500.0, gear, 0.92)
