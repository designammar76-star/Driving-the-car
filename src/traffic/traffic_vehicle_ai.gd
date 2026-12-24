extends Node3D
## Lightweight mobile AI traffic vehicle.
## Follows boulevard lane loop, maintains headway behind traffic/player, zero heavy physics.

@export var cruise_speed_mps: float = 11.5 # ~41 km/h urban boulevard
var lane_x: float = 4.2
var direction_z: float = -1.0
var _active: bool = true
var _player_ref: Node3D = null
var active_radius_m: float = 190.0

func configure(p_lane_x: float, p_dir_z: float, p_speed: float, p_player: Node3D) -> void:
	lane_x = p_lane_x
	direction_z = p_dir_z
	cruise_speed_mps = p_speed
	_player_ref = p_player
	rotation.y = 0.0 if direction_z < 0.0 else PI

func _process(delta: float) -> void:
	if not _active:
		return
	if _player_ref != null and is_instance_valid(_player_ref):
		var distance_sq := global_position.distance_squared_to(_player_ref.global_position)
		var should_render := distance_sq <= active_radius_m * active_radius_m
		if visible != should_render:
			visible = should_render
		if not should_render:
			return
	var target_speed := cruise_speed_mps

	# Simple headway check against player to avoid rear-ending
	if _player_ref != null:
		var delta_pos := _player_ref.global_position - global_position
		if absf(delta_pos.x) < 2.6:
			var ahead_dist := delta_pos.z * direction_z
			if ahead_dist > 0.0 and ahead_dist < 11.0:
				target_speed = 0.0 if ahead_dist < 6.0 else cruise_speed_mps * 0.4

	global_position.z += direction_z * target_speed * delta
	global_position.x = lane_x

	# Seamless wrap around Metropolis arterial bounds (-320m .. +320m)
	if direction_z < 0.0 and global_position.z < -320.0:
		global_position.z = 320.0
	elif direction_z > 0.0 and global_position.z > 320.0:
		global_position.z = -320.0
