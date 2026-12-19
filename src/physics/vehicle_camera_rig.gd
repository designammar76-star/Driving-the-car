extends Node3D
## Smooth 3-mode automotive camera (Chase, Hood, Cockpit) with speed-reactive FOV.

enum CamMode { CHASE, HOOD, COCKPIT }

@export var target_vehicle: RigidBody3D
@export var camera: Camera3D

var mode: CamMode = CamMode.CHASE

const OFFSETS := {
	CamMode.CHASE: Vector3(0.0, 2.25, 6.2),
	CamMode.HOOD: Vector3(0.0, 1.02, -0.75),
	CamMode.COCKPIT: Vector3(-0.34, 1.12, 0.12)
}

func _ready() -> void:
	EventBus.vehicle_camera_cycle_requested.connect(cycle_mode)

func cycle_mode() -> void:
	mode = ((int(mode) + 1) % 3) as CamMode

func _physics_process(delta: float) -> void:
	if target_vehicle == null or camera == null:
		return
	var local_off: Vector3 = OFFSETS[mode]
	var desired_pos := target_vehicle.to_global(local_off)
	var lerp_rate := 10.0 if mode == CamMode.CHASE else 28.0
	camera.global_position = camera.global_position.lerp(desired_pos, clampf(lerp_rate * delta, 0.0, 1.0))

	if mode == CamMode.CHASE:
		var look_target := target_vehicle.global_position + (-target_vehicle.global_transform.basis.z * 5.0) + Vector3(0.0, 0.9, 0.0)
		camera.look_at(look_target, Vector3.UP)
	else:
		var look_fwd := target_vehicle.global_position + (-target_vehicle.global_transform.basis.z * 25.0) + Vector3(0.0, 1.0, 0.0)
		camera.look_at(look_fwd, Vector3.UP)

	var speed_kmh := target_vehicle.linear_velocity.length() * 3.6
	var target_fov := lerpf(62.0, 78.0, clampf(speed_kmh / 220.0, 0.0, 1.0))
	camera.fov = lerpf(camera.fov, target_fov, 4.0 * delta)
