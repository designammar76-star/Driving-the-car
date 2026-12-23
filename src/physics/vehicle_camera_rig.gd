extends Node3D
## Velocity-aware automotive camera with smooth chase, hood and cockpit modes.

enum CamMode { CHASE, HOOD, COCKPIT }

@export var target_vehicle: RigidBody3D
@export var camera: Camera3D
@export_range(2.0, 16.0, 0.25) var chase_position_rate: float = 7.5
@export_range(8.0, 36.0, 0.5) var interior_position_rate: float = 22.0
@export_range(2.0, 18.0, 0.5) var rotation_rate: float = 10.0
@export_range(0.01, 0.2, 0.005) var chase_lookahead_time: float = 0.12
@export_range(0.0, 12.0, 0.5) var max_lookahead_distance: float = 8.0
@export_range(0.0, 0.1, 0.005) var chase_position_lead_time: float = 0.045
@export_range(0.0, 4.0, 0.1) var max_position_lead: float = 2.5

var mode: CamMode = CamMode.CHASE
var _camera_initialized: bool = false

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

	var vehicle_velocity: Vector3 = target_vehicle.linear_velocity
	var planar_velocity := Vector3(vehicle_velocity.x, 0.0, vehicle_velocity.z)
	var desired_pos: Vector3 = target_vehicle.to_global(OFFSETS[mode])

	if mode == CamMode.CHASE:
		var position_lead := planar_velocity * chase_position_lead_time
		if position_lead.length() > max_position_lead:
			position_lead = position_lead.normalized() * max_position_lead
		desired_pos += position_lead

	var position_rate := chase_position_rate if mode == CamMode.CHASE else interior_position_rate
	var position_alpha := get_smoothing_alpha(position_rate, delta)
	if not _camera_initialized:
		camera.global_position = desired_pos
		_camera_initialized = true
	else:
		camera.global_position = camera.global_position.lerp(desired_pos, position_alpha)

	var vehicle_forward := -target_vehicle.global_transform.basis.z
	var look_target: Vector3
	if mode == CamMode.CHASE:
		var lookahead_distance := get_lookahead_distance(
			planar_velocity.length(),
			chase_lookahead_time,
			max_lookahead_distance
		)
		var travel_direction := vehicle_forward
		if planar_velocity.length_squared() > 1.0:
			travel_direction = vehicle_forward.lerp(planar_velocity.normalized(), 0.4).normalized()
		look_target = (
			target_vehicle.global_position
			+ vehicle_forward * 5.0
			+ travel_direction * lookahead_distance
			+ Vector3.UP * 0.9
		)
	else:
		look_target = target_vehicle.global_position + vehicle_forward * 25.0 + Vector3.UP

	var direction := look_target - camera.global_position
	if direction.length_squared() > 0.001:
		var desired_transform := camera.global_transform.looking_at(look_target, Vector3.UP)
		var rotation_alpha := get_smoothing_alpha(rotation_rate, delta)
		var smoothed_basis := camera.global_basis.slerp(desired_transform.basis, rotation_alpha).orthonormalized()
		camera.global_transform = Transform3D(smoothed_basis, camera.global_position)

	var speed_kmh := vehicle_velocity.length() * 3.6
	var target_fov := lerpf(62.0, 75.0, clampf(speed_kmh / 220.0, 0.0, 1.0))
	var fov_alpha := get_smoothing_alpha(3.5, delta)
	camera.fov = lerpf(camera.fov, target_fov, fov_alpha)


static func get_smoothing_alpha(rate: float, delta: float) -> float:
	return clampf(1.0 - exp(-maxf(rate, 0.0) * maxf(delta, 0.0)), 0.0, 1.0)


static func get_lookahead_distance(speed_mps: float, lookahead_time: float, maximum_distance: float) -> float:
	return clampf(absf(speed_mps) * maxf(lookahead_time, 0.0), 0.0, maxf(maximum_distance, 0.0))
