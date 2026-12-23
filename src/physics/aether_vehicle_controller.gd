extends RigidBody3D
## Custom 4-wheel raycast suspension + Pacejka-inspired tire grip + RPM/gearbox controller.
## Designed for deterministic 60 Hz mobile stability without VehicleBody3D jitter.

@export var spec_path: String = "res://data/vehicles/aether_gt_sedan.json"
@export var model_root: Node3D
@export var automatic_transmission: bool = true

var spec: Dictionary = {}
var _wheels: Array[Dictionary] = []
var _steer_angle: float = 0.0
var _rpm: float = 900.0
var _gear: int = 1 # -1 = R, 0 = N, 1..6
var _shift_cooldown: float = 0.0
var _fuel_l: float = 62.0
var _headlights_on: bool = false
var _speed_kmh: float = 0.0
var _surface_grip_mult: float = 1.0 # Updated by WeatherSystem in M6
var _touch_steer_input: float = 0.0

func _ready() -> void:
	_load_spec()
	apply_vehicle_configuration()
	var _eb_r: Node = get_node_or_null("/root/EventBus")
	if _eb_r != null:
		if _eb_r.has_signal("vehicle_headlights_toggled"):
			_eb_r.connect("vehicle_headlights_toggled", _on_headlights_toggled)
		if _eb_r.has_signal("touch_control_changed"):
			_eb_r.connect("touch_control_changed", _on_touch_control_changed)


func apply_vehicle_configuration() -> void:
	if spec.is_empty():
		push_error("Vehicle configuration is empty; cannot initialize physics.")
		return
	mass = float(spec.get("mass_kg", 1540.0))
	# The player car reaches high road speeds; CCD reduces tunneling through
	# authored triangle road surfaces such as the V5 bridge ramps.
	continuous_cd = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.35, 0.05)
	_fuel_l = float(spec.get("fuel_capacity_l", 62.0))
	_rpm = float(spec.get("idle_rpm", 900.0))
	_gear = 1
	_shift_cooldown = 0.0
	_setup_wheel_nodes()

func _load_spec() -> void:
	if not FileAccess.file_exists(spec_path):
		push_error("Vehicle spec missing: %s" % spec_path)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	if typeof(parsed) == TYPE_DICTIONARY:
		spec = parsed

func _setup_wheel_nodes() -> void:
	_wheels.clear()
	for w in spec.get("wheels", []):
		var p: Array = w["pos"]
		var node_ref: Node3D = null
		if model_root != null:
			# Imported vehicle GLBs face +Z. VehicleSpawner rotates the visual root
			# by 180 degrees around Y to align it with the physics -Z forward axis,
			# so left/right wheel nodes must be resolved on the opposite local side.
			var visual_name := get_visual_wheel_name(str(w["name"]))
			node_ref = model_root.find_child(visual_name, true, false)
		_wheels.append({
			"name": str(w["name"]),
			"local_pos": Vector3(float(p[0]), float(p[1]), float(p[2])),
			"steerable": bool(w.get("steerable", false)),
			"driven": bool(w.get("driven", false)),
			"compression": 0.0,
			"prev_compression": 0.0,
			"grounded": false,
			"contact_pos": Vector3.ZERO,
			"angular_speed": 0.0,
			"spin_angle": 0.0,
			"spin_initialized": false,
			"last_slip_ratio": 0.0,
			"tcs_scale": 1.0,
			"abs_scale": 1.0,
			"visual": node_ref
		})

func _physics_process(delta: float) -> void:
	if spec.is_empty():
		return

	var throttle := Input.get_action_strength("throttle")
	var brake := Input.get_action_strength("brake")
	var keyboard_steer := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	var steer_in := combine_steering_input(keyboard_steer, _touch_steer_input)
	var handbrake := Input.get_action_strength("handbrake") > 0.5

	# Speed & forward axis (Godot vehicle forward is -Z)
	var forward_dir := -global_transform.basis.z
	var forward_speed := linear_velocity.dot(forward_dir)
	_speed_kmh = forward_speed * 3.6

	# Driving mode assists (SIMULATION / SPORT / ARCADE)
	var mode := GameManager.active_driving_mode
	var steer_rate := get_mode_steer_rate(mode)
	var max_steer_rad := deg_to_rad(float(spec.get("max_steer_deg", 32.0)))
	# Speed-sensitive steering reduction for mobile stability
	var speed_factor := clampf(1.0 - absf(_speed_kmh) / 260.0, 0.38, 1.0)
	var target_steer := steer_in * max_steer_rad * speed_factor
	_steer_angle = move_toward(_steer_angle, target_steer, steer_rate * delta)

	# Reverse auto-switch when stopped and holding brake
	if automatic_transmission and _shift_cooldown <= 0.0:
		if absf(forward_speed) < 1.2 and brake > 0.2 and throttle < 0.1:
			_gear = -1
		elif _gear == -1 and throttle > 0.2 and forward_speed > -1.0:
			_gear = 1

	var engine_torque := _update_drivetrain(forward_speed, throttle, brake, delta)

	# Aerodynamic drag & downforce
	var spd := linear_velocity.length()
	var drag_coeff := float(spec.get("aero_drag_coeff", 0.30))
	var drag_force := -linear_velocity * spd * drag_coeff * 1.4
	apply_central_force(drag_force)
	apply_central_force(-global_transform.basis.y * (spd * spd * float(spec.get("aero_downforce", 1.45))))

	# Raycast 4-wheel suspension + tire forces
	var space := get_world_3d().direct_space_state
	var rest_len := float(spec.get("suspension_rest_m", 0.42))
	var radius := float(spec.get("wheel_radius_m", 0.34))
	var stiffness := float(spec.get("suspension_stiffness", 34000.0))
	var damping := float(spec.get("suspension_damping", 4600.0))
	var lat_grip_base := float(spec.get("lateral_grip", 1.18)) * _surface_grip_mult
	var lon_grip_base := float(spec.get("longitudinal_grip", 1.12)) * _surface_grip_mult
	lat_grip_base *= get_mode_lateral_grip_multiplier(mode)
	lon_grip_base *= get_mode_longitudinal_grip_multiplier(mode)

	var exclude := [get_rid()]
	var drive_input := throttle if _gear > 0 else (-brake if _gear < 0 else 0.0)
	var brake_input := brake if _gear >= 0 else throttle
	var driven_wheel_count := 0
	for wheel_data in _wheels:
		if bool(wheel_data.get("driven", false)):
			driven_wheel_count += 1

	for w in _wheels:
		var origin := to_global(w["local_pos"])
		var down := -global_transform.basis.y
		var ray_end := origin + down * (rest_len + radius)
		var q := PhysicsRayQueryParameters3D.create(origin, ray_end)
		q.exclude = exclude
		var hit := space.intersect_ray(q)

		var wheel_inertia := maxf(float(spec.get("wheel_inertia_kg_m2", 1.5)), 0.2)
		var wheel_omega := float(w.get("angular_speed", 0.0))
		if not bool(w.get("spin_initialized", false)):
			wheel_omega = forward_speed / maxf(radius, 0.1)
			w["spin_initialized"] = true

		var wheel_drive_torque := 0.0
		if bool(w["driven"]) and driven_wheel_count > 0:
			wheel_drive_torque = (engine_torque / float(driven_wheel_count)) * drive_input

		var wheel_brake_torque := 0.0
		if brake_input > 0.05:
			var front_brake_share := clampf(float(spec.get("brake_bias_front", 0.62)), 0.0, 1.0)
			var axle_share := front_brake_share if bool(w["steerable"]) else (1.0 - front_brake_share)
			var per_wheel_brake_force := float(spec.get("brake_force_n", 11500.0)) * axle_share * 0.5 * brake_input
			wheel_brake_torque += per_wheel_brake_force * radius
		if handbrake and not bool(w["steerable"]):
			wheel_brake_torque += float(spec.get("handbrake_force_n_per_wheel", 4200.0)) * radius

		if hit.is_empty():
			w["grounded"] = false
			w["prev_compression"] = w["compression"]
			w["compression"] = move_toward(w["compression"], 0.0, 4.0 * delta)
			wheel_omega = integrate_wheel_angular_velocity(
				wheel_omega,
				wheel_drive_torque,
				wheel_brake_torque,
				0.0,
				radius,
				wheel_inertia,
				delta
			)
			w["angular_speed"] = wheel_omega
			w["spin_angle"] = fposmod(float(w.get("spin_angle", 0.0)) + wheel_omega * delta, TAU)
			_update_wheel_visual(w, radius, rest_len)
			continue

		w["grounded"] = true
		var hit_pos: Vector3 = hit["position"]
		w["contact_pos"] = hit_pos
		var hit_nrm: Vector3 = hit["normal"]
		var dist := origin.distance_to(hit_pos)
		var compression := clampf((rest_len + radius - dist) / rest_len, 0.0, 1.0)
		var comp_vel := (compression - float(w["prev_compression"])) / maxf(delta, 0.001)
		w["prev_compression"] = compression
		w["compression"] = compression

		# Spring + damper vertical force.
		var spring_f := maxf(0.0, compression * stiffness + comp_vel * damping)
		var rel_pos := hit_pos - global_position
		apply_force(hit_nrm * spring_f, rel_pos)

		# Wheel orientation frame and contact-point velocity.
		var steer_local := _steer_angle if bool(w["steerable"]) else 0.0
		var wheel_basis := global_transform.basis.rotated(global_transform.basis.y, steer_local)
		var w_forward := -wheel_basis.z
		var w_right := wheel_basis.x
		var point_vel := linear_velocity + angular_velocity.cross(rel_pos)
		var v_lon := point_vel.dot(w_forward)
		var v_lat := point_vel.dot(w_right)

		# Read material grip from the actual collider, then combine it with
		# weather and the selected driving mode.
		var drift_factor := 0.38 if (handbrake and not bool(w["steerable"])) else 1.0
		var surface_collider: Object = hit.get("collider")
		var surface_grip := 1.0
		if surface_collider != null and surface_collider.has_meta("surface_grip"):
			surface_grip = normalize_surface_grip(float(surface_collider.get_meta("surface_grip")))
		var effective_lateral_grip := lat_grip_base * surface_grip * drift_factor
		var effective_longitudinal_grip := lon_grip_base * surface_grip

		# Lateral force is derived from slip angle.
		var slip_angle := atan2(v_lat, maxf(absf(v_lon), 1.5))
		var cornering_stiffness := maxf(float(spec.get("cornering_stiffness", 4.8)), 0.1)
		var lat_force := -tanh(slip_angle * cornering_stiffness) * spring_f * effective_lateral_grip

		# Predict wheel spin under drive/brake torque. TCS reduces engine torque
		# when the driven wheel overspeeds; ABS modulates brake torque near lockup.
		var predicted_omega := integrate_wheel_angular_velocity(
			wheel_omega,
			wheel_drive_torque,
			wheel_brake_torque,
			0.0,
			radius,
			wheel_inertia,
			delta
		)
		var predicted_slip := calculate_longitudinal_slip_ratio(predicted_omega, v_lon, radius)
		var tcs_scale := 1.0
		if bool(w["driven"]) and absf(drive_input) > 0.05:
			tcs_scale = calculate_tcs_scale(predicted_slip, mode)
		var effective_drive_torque := wheel_drive_torque * tcs_scale

		predicted_omega = integrate_wheel_angular_velocity(
			wheel_omega,
			effective_drive_torque,
			wheel_brake_torque,
			0.0,
			radius,
			wheel_inertia,
			delta
		)
		predicted_slip = calculate_longitudinal_slip_ratio(predicted_omega, v_lon, radius)
		var abs_scale := 1.0
		if wheel_brake_torque > 0.0:
			abs_scale = calculate_abs_scale(predicted_slip, absf(v_lon), mode)
		var effective_brake_torque := wheel_brake_torque * abs_scale

		predicted_omega = integrate_wheel_angular_velocity(
			wheel_omega,
			effective_drive_torque,
			effective_brake_torque,
			0.0,
			radius,
			wheel_inertia,
			delta
		)
		var longitudinal_slip := calculate_longitudinal_slip_ratio(predicted_omega, v_lon, radius)
		var longitudinal_stiffness := maxf(float(spec.get("longitudinal_stiffness", 3.2)), 0.1)
		var lon_force := calculate_longitudinal_tire_force(
			longitudinal_slip,
			spring_f,
			effective_longitudinal_grip,
			longitudinal_stiffness
		)

		# Enforce the combined tire friction ellipse for lateral and longitudinal
		# force, then feed the realized contact force back into wheel spin.
		var tire_forces := limit_combined_tire_forces(
			lat_force,
			lon_force,
			spring_f,
			effective_lateral_grip,
			effective_longitudinal_grip
		)
		apply_force(w_right * tire_forces.x, rel_pos)
		apply_force(w_forward * tire_forces.y, rel_pos)

		wheel_omega = integrate_wheel_angular_velocity(
			wheel_omega,
			effective_drive_torque,
			effective_brake_torque,
			tire_forces.y,
			radius,
			wheel_inertia,
			delta
		)
		w["angular_speed"] = wheel_omega
		w["last_slip_ratio"] = longitudinal_slip
		w["tcs_scale"] = tcs_scale
		w["abs_scale"] = abs_scale
		w["spin_angle"] = fposmod(float(w.get("spin_angle", 0.0)) + wheel_omega * delta, TAU)
		_update_wheel_visual(w, radius, dist - radius)

	_apply_anti_roll_forces(rest_len)

	_fuel_l = maxf(0.0, _fuel_l - (0.002 + throttle * 0.015) * delta)
	var fuel_ratio := _fuel_l / maxf(float(spec.get("fuel_capacity_l", 62.0)), 1.0)
	var _eb_t: Node = get_node_or_null("/root/EventBus")
	if _eb_t != null and _eb_t.has_signal("vehicle_telemetry_updated"):
		_eb_t.emit_signal("vehicle_telemetry_updated", _speed_kmh, _rpm, float(spec.get("max_rpm", 7500.0)), _gear, fuel_ratio)

func _on_touch_control_changed(control_name: String, value: float) -> void:
	if control_name == "steering_axis":
		_touch_steer_input = clampf(value, -1.0, 1.0)


static func get_visual_wheel_name(physics_wheel_name: String) -> String:
	match physics_wheel_name:
		"wheel_fl": return "wheel_fr"
		"wheel_fr": return "wheel_fl"
		"wheel_rl": return "wheel_rr"
		"wheel_rr": return "wheel_rl"
		_: return physics_wheel_name


static func combine_steering_input(keyboard_input: float, touch_input: float) -> float:
	return clampf(keyboard_input + touch_input, -1.0, 1.0)


static func calculate_longitudinal_slip_ratio(
	wheel_angular_speed: float,
	vehicle_longitudinal_speed: float,
	wheel_radius: float,
	minimum_reference_speed: float = 2.0
) -> float:
	var wheel_surface_speed := wheel_angular_speed * maxf(wheel_radius, 0.01)
	var reference_speed := absf(vehicle_longitudinal_speed)
	var direction := signf(vehicle_longitudinal_speed)
	if reference_speed < 0.5:
		direction = signf(wheel_surface_speed)
	if is_zero_approx(direction):
		return 0.0
	var denominator := maxf(reference_speed, maxf(minimum_reference_speed, 0.1))
	return clampf((wheel_surface_speed - vehicle_longitudinal_speed) * direction / denominator, -3.0, 3.0)


static func calculate_longitudinal_tire_force(
	slip_ratio: float,
	normal_load: float,
	longitudinal_grip: float,
	stiffness: float
) -> float:
	if normal_load <= 0.0:
		return 0.0
	var force_limit := normal_load * maxf(longitudinal_grip, 0.0)
	return tanh(slip_ratio * maxf(stiffness, 0.1)) * force_limit


static func calculate_tcs_scale(slip_ratio: float, mode: String) -> float:
	var threshold := 0.24
	var minimum_scale := 0.48
	match mode:
		"SIMULATION":
			threshold = 0.42
			minimum_scale = 0.72
		"ARCADE":
			threshold = 0.12
			minimum_scale = 0.22
	var positive_slip := maxf(slip_ratio, 0.0)
	if positive_slip <= threshold:
		return 1.0
	var fade := clampf((positive_slip - threshold) / maxf(0.85 - threshold, 0.1), 0.0, 1.0)
	return lerpf(1.0, minimum_scale, fade)


static func calculate_abs_scale(slip_ratio: float, vehicle_speed: float, mode: String) -> float:
	if vehicle_speed < 3.0:
		return 1.0
	var threshold := 0.20
	var minimum_scale := 0.45
	match mode:
		"SIMULATION":
			threshold = 0.34
			minimum_scale = 0.72
		"ARCADE":
			threshold = 0.12
			minimum_scale = 0.20
	var brake_slip := maxf(-slip_ratio, 0.0)
	if brake_slip <= threshold:
		return 1.0
	var fade := clampf((brake_slip - threshold) / maxf(0.8 - threshold, 0.1), 0.0, 1.0)
	return lerpf(1.0, minimum_scale, fade)


static func integrate_wheel_angular_velocity(
	current_speed: float,
	drive_torque: float,
	brake_torque: float,
	longitudinal_tire_force: float,
	wheel_radius: float,
	wheel_inertia: float,
	delta: float
) -> float:
	var inertia := maxf(wheel_inertia, 0.1)
	var resistance_direction := signf(current_speed)
	if is_zero_approx(resistance_direction):
		resistance_direction = signf(drive_torque)
	var net_torque := (
		drive_torque
		- resistance_direction * maxf(brake_torque, 0.0)
		- longitudinal_tire_force * maxf(wheel_radius, 0.01)
	)
	var next_speed := current_speed + (net_torque / inertia) * maxf(delta, 0.0)
	if (
		brake_torque >= absf(drive_torque)
		and (
			is_zero_approx(current_speed)
			or signf(next_speed) != signf(current_speed)
		)
	):
		next_speed = 0.0
	return clampf(next_speed, -1800.0, 1800.0)


func _find_wheel_state(wheel_name: String) -> Dictionary:
	for wheel_state in _wheels:
		if str(wheel_state.get("name", "")) == wheel_name:
			return wheel_state
	return {}


func _apply_anti_roll_forces(rest_len: float) -> void:
	var front_stiffness := maxf(float(spec.get("front_anti_roll_stiffness_n_m", 0.0)), 0.0)
	var rear_stiffness := maxf(float(spec.get("rear_anti_roll_stiffness_n_m", 0.0)), 0.0)
	_apply_anti_roll_pair("wheel_fl", "wheel_fr", front_stiffness, rest_len)
	_apply_anti_roll_pair("wheel_rl", "wheel_rr", rear_stiffness, rest_len)


func _apply_anti_roll_pair(left_name: String, right_name: String, stiffness: float, rest_len: float) -> void:
	if stiffness <= 0.0:
		return
	var left_wheel := _find_wheel_state(left_name)
	var right_wheel := _find_wheel_state(right_name)
	if left_wheel.is_empty() or right_wheel.is_empty():
		return
	if not bool(left_wheel.get("grounded", false)) or not bool(right_wheel.get("grounded", false)):
		return

	var anti_roll_force := calculate_anti_roll_force(
		float(left_wheel.get("compression", 0.0)),
		float(right_wheel.get("compression", 0.0)),
		rest_len,
		stiffness
	)
	if is_zero_approx(anti_roll_force):
		return

	var body_up := global_transform.basis.y
	var left_contact: Vector3 = left_wheel.get("contact_pos", global_position)
	var right_contact: Vector3 = right_wheel.get("contact_pos", global_position)
	# Positive force means the left side was more compressed:
	# lift the left side and push the right side down to oppose body roll.
	apply_force(body_up * anti_roll_force, left_contact - global_position)
	apply_force(-body_up * anti_roll_force, right_contact - global_position)


static func calculate_anti_roll_force(
	left_compression: float,
	right_compression: float,
	rest_length: float,
	stiffness_n_m: float
) -> float:
	return (left_compression - right_compression) * maxf(rest_length, 0.0) * maxf(stiffness_n_m, 0.0)


static func normalize_surface_grip(surface_grip: float) -> float:
	return clampf(surface_grip, 0.25, 1.25)


static func limit_combined_tire_forces(
	lateral_force: float,
	longitudinal_force: float,
	normal_load: float,
	lateral_grip: float,
	longitudinal_grip: float
) -> Vector2:
	if normal_load <= 0.0:
		return Vector2.ZERO

	var lateral_limit := maxf(normal_load * maxf(lateral_grip, 0.0), 0.001)
	var longitudinal_limit := maxf(normal_load * maxf(longitudinal_grip, 0.0), 0.001)
	var lateral_ratio := lateral_force / lateral_limit
	var longitudinal_ratio := longitudinal_force / longitudinal_limit
	var combined_utilization := sqrt(
		lateral_ratio * lateral_ratio
		+ longitudinal_ratio * longitudinal_ratio
	)
	if combined_utilization > 1.0:
		var scale_factor := 1.0 / combined_utilization
		return Vector2(lateral_force * scale_factor, longitudinal_force * scale_factor)
	return Vector2(lateral_force, longitudinal_force)


static func get_mode_steer_rate(mode: String) -> float:
	match mode:
		"SIMULATION": return 4.2
		"SPORT": return 5.8
		"ARCADE": return 7.4
		_: return 5.8


static func get_mode_lateral_grip_multiplier(mode: String) -> float:
	match mode:
		"SIMULATION": return 0.92
		"SPORT": return 1.0
		"ARCADE": return 1.25
		_: return 1.0


static func get_mode_longitudinal_grip_multiplier(mode: String) -> float:
	match mode:
		"SIMULATION": return 0.96
		"SPORT": return 1.0
		"ARCADE": return 1.20
		_: return 1.0


func _update_drivetrain(forward_speed: float, throttle: float, brake: float, delta: float) -> float:
	_shift_cooldown = maxf(0.0, _shift_cooldown - delta)
	var ratios: Array = spec.get("gear_ratios", [3.55, 2.28, 1.64, 1.24, 1.0, 0.79])
	var final_drive := float(spec.get("final_drive", 3.73))
	var radius := float(spec.get("wheel_radius_m", 0.34))
	var idle_rpm := float(spec.get("idle_rpm", 900.0))
	var max_rpm := float(spec.get("max_rpm", 7500.0))

	var ratio := float(spec.get("reverse_ratio", -3.15)) if _gear < 0 else (float(ratios[clampi(_gear - 1, 0, ratios.size() - 1)]) if _gear > 0 else 0.0)
	var wheel_rpm := (absf(forward_speed) / maxf(2.0 * PI * radius, 0.1)) * 60.0
	var target_rpm := clampf(maxf(idle_rpm, wheel_rpm * absf(ratio) * final_drive), idle_rpm, max_rpm)
	if _gear == 0:
		target_rpm = lerpf(idle_rpm, max_rpm * 0.9, throttle)
	_rpm = lerpf(_rpm, target_rpm, 8.5 * delta)

	if automatic_transmission and _gear > 0 and _shift_cooldown <= 0.0:
		if _rpm >= float(spec.get("shift_up_rpm", 6950.0)) and _gear < ratios.size():
			_gear += 1
			_shift_cooldown = 0.32
		elif _rpm <= float(spec.get("shift_down_rpm", 2650.0)) and _gear > 1:
			_gear -= 1
			_shift_cooldown = 0.32

	return sample_torque_nm(spec, _rpm) * absf(ratio) * final_drive

static func sample_torque_nm(vehicle_spec: Dictionary, rpm: float) -> float:
	var curve: Array = vehicle_spec.get("torque_curve_nm", [[900, 200], [5000, 450], [7500, 350]])
	if curve.is_empty():
		return 300.0
	if rpm <= float(curve[0][0]):
		return float(curve[0][1])
	for i in range(curve.size() - 1):
		var r0 := float(curve[i][0])
		var t0 := float(curve[i][1])
		var r1 := float(curve[i + 1][0])
		var t1 := float(curve[i + 1][1])
		if rpm <= r1:
			var t := (rpm - r0) / maxf(r1 - r0, 1.0)
			return lerpf(t0, t1, t)
	return float(curve[curve.size() - 1][1])

func _update_wheel_visual(w: Dictionary, radius: float, travel_len: float) -> void:
	var vis: Node3D = w["visual"]
	if vis == null:
		return
	var rest_pos: Vector3 = w["local_pos"]
	var model_root_y_offset := model_root.position.y if model_root != null else 0.0
	vis.position.y = get_visual_wheel_local_y(rest_pos.y, travel_len, model_root_y_offset)
	var steer_y := _steer_angle if bool(w["steerable"]) else 0.0
	vis.rotation = Vector3(float(w.get("spin_angle", 0.0)), steer_y, 0.0)


static func get_visual_wheel_local_y(rest_y: float, travel_len: float, model_root_y_offset: float) -> float:
	return rest_y - clampf(travel_len, 0.05, 0.65) - model_root_y_offset

func _on_headlights_toggled(enabled: bool) -> void:
	_headlights_on = enabled
	var lights := find_children("Headlight*", "SpotLight3D", true, false)
	for l in lights:
		(l as SpotLight3D).visible = enabled
