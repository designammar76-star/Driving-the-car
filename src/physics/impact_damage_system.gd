extends Node
class_name ImpactDamageSystem

## Computes realistic vehicle collision severity, zone-based structural damage,
## performance degradation, and visual deformation hooks.

@export var vehicle_body: RigidBody3D
@export var body_mesh_root: Node3D
@export var min_impact_speed_ms: float = 2.8
@export var severe_impact_speed_ms: float = 28.0
@export var impact_cooldown_sec: float = 0.22

var zone_damage: Dictionary = {
	"front": 0.0,
	"rear": 0.0,
	"left": 0.0,
	"right": 0.0,
	"engine": 0.0,
	"suspension": 0.0
}

var _last_velocity: Vector3 = Vector3.ZERO
var _cooldown_timer: float = 0.0
var _base_mesh_rot: Vector3 = Vector3.ZERO


func _ready() -> void:
	if body_mesh_root != null:
		_base_mesh_rot = body_mesh_root.rotation
	if vehicle_body == null and get_parent() is RigidBody3D:
		vehicle_body = get_parent() as RigidBody3D


func _physics_process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if vehicle_body == null:
		return

	var current_vel := vehicle_body.linear_velocity
	var delta_v := _last_velocity - current_vel
	var impact_speed := delta_v.length()

	if impact_speed >= min_impact_speed_ms and _cooldown_timer <= 0.0:
		var state := PhysicsServer3D.body_get_direct_state(vehicle_body.get_rid())
		var contact_pos := vehicle_body.global_position
		if state != null and state.get_contact_count() > 0:
			contact_pos = state.get_contact_local_position(0)
			_register_impact(impact_speed, contact_pos, delta_v.normalized())
	_last_velocity = current_vel


func _register_impact(impact_speed_ms: float, world_pos: Vector3, impulse_dir: Vector3) -> void:
	_cooldown_timer = impact_cooldown_sec
	var severity := clampf((impact_speed_ms - min_impact_speed_ms) / (severe_impact_speed_ms - min_impact_speed_ms), 0.05, 1.0)
	var zone := _classify_zone(world_pos)
	var dmg_add := severity * 0.42

	zone_damage[zone] = clampf(float(zone_damage[zone]) + dmg_add, 0.0, 1.0)
	if zone == "front" and severity > 0.25:
		zone_damage["engine"] = clampf(float(zone_damage["engine"]) + severity * 0.30, 0.0, 1.0)
	if severity > 0.35:
		zone_damage["suspension"] = clampf(float(zone_damage["suspension"]) + severity * 0.20, 0.0, 1.0)

	_apply_visual_deformation(zone, severity)
	var speed_kmh := impact_speed_ms * 3.6
	EventBus.vehicle_impact.emit(severity, speed_kmh, zone, world_pos)
	EventBus.vehicle_damage_updated.emit(get_overall_damage(), zone_damage.duplicate())

	# Light camera/haptic feedback if AndroidBridge is present
	if has_node("/root/AndroidBridge"):
		var bridge := get_node("/root/AndroidBridge")
		if bridge.has_method("vibrate"):
			bridge.call("vibrate", int(clampf(severity * 120.0, 20.0, 120.0)))


func _classify_zone(world_pos: Vector3) -> String:
	if vehicle_body == null:
		return "front"
	var local := vehicle_body.to_local(world_pos)
	if absf(local.z) >= absf(local.x):
		return "front" if local.z < 0.0 else "rear"
	return "left" if local.x < 0.0 else "right"


func _apply_visual_deformation(zone: String, severity: float) -> void:
	if body_mesh_root == null:
		return
	var tilt := severity * 0.045
	if zone == "front":
		body_mesh_root.rotation.x = _base_mesh_rot.x - tilt * 0.5
	elif zone == "rear":
		body_mesh_root.rotation.x = _base_mesh_rot.x + tilt * 0.5
	elif zone == "left":
		body_mesh_root.rotation.z = _base_mesh_rot.z - tilt
	elif zone == "right":
		body_mesh_root.rotation.z = _base_mesh_rot.z + tilt


func get_overall_damage() -> float:
	var total := 0.0
	for k in zone_damage.keys():
		total += float(zone_damage[k])
	return clampf(total / maxf(1.0, float(zone_damage.size())), 0.0, 1.0)


func get_engine_power_multiplier() -> float:
	# Heavy engine damage reduces top output down to 55% instead of instant hard-lock
	return lerpf(1.0, 0.55, float(zone_damage["engine"]))


func get_steering_pull() -> float:
	# Asymmetric front/side damage introduces subtle steering pull
	return (float(zone_damage["right"]) - float(zone_damage["left"])) * 0.08


func get_severity_label(severity: float) -> String:
	if severity < 0.25:
		return "LIGHT"
	if severity < 0.55:
		return "MODERATE"
	if severity < 0.80:
		return "HEAVY"
	return "SEVERE"


func repair_all() -> void:
	for k in zone_damage.keys():
		zone_damage[k] = 0.0
	if body_mesh_root != null:
		body_mesh_root.rotation = _base_mesh_rot
	EventBus.vehicle_damage_updated.emit(0.0, zone_damage.duplicate())


func set_visual_root(root: Node3D) -> void:
	body_mesh_root = root
	_base_mesh_rot = root.rotation if root != null else Vector3.ZERO
