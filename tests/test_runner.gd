extends Node
## Headless automated verification for Milestones 1 through 5.

var _passed := 0
var _failed := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)

func _ready() -> void:
	var save_mgr := preload("res://src/save/save_manager.gd").new()
	var test_path := "user://unit_test_save.json"
	var bak_path := test_path + ".bak"
	for p in [test_path, bak_path, test_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	save_mgr.data = save_mgr.create_default_save()
	save_mgr.set_setting("fps_cap", 60)
	_check("save_first_write", save_mgr.save_game(test_path))
	_check("save_second_write_backup", save_mgr.save_game(test_path))
	save_mgr.data = {}
	_check("save_load_roundtrip", save_mgr.load_game(test_path) and int(save_mgr.get_setting("fps_cap", 30)) == 60)
	var f := FileAccess.open(test_path, FileAccess.WRITE)
	if f != null:
		f.store_string("{CORRUPTED_JSON")
		f.close()
	_check("save_backup_recovery", save_mgr.load_game(test_path) and int(save_mgr.get_setting("fps_cap", 30)) == 60)

	var veh_cls := preload("res://src/physics/aether_vehicle_controller.gd")
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles/aether_gt_sedan.json"))

	# Garage catalog and live spawner must select the same authored vehicle model.
	var catalog_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/customization/catalog.json"))
	var spawner_script: Script = load("res://src/physics/vehicle_spawner.gd")
	var spawner_constants: Dictionary = spawner_script.get_script_constant_map()
	var spawner_map: Dictionary = spawner_constants.get("SPEC_MAP", {})
	var vehicle_mapping_ok := true
	for catalog_entry_value in catalog_data.get("vehicles", []):
		if typeof(catalog_entry_value) != TYPE_DICTIONARY:
			vehicle_mapping_ok = false
			continue
		var catalog_entry: Dictionary = catalog_entry_value
		var vehicle_id := str(catalog_entry.get("id", ""))
		var spawner_entry: Dictionary = spawner_map.get(vehicle_id, {})
		vehicle_mapping_ok = vehicle_mapping_ok and (
			str(spawner_entry.get("model", "")) == str(catalog_entry.get("model", ""))
			and FileAccess.file_exists(str(spawner_entry.get("spec", "")))
		)
	_check("garage_catalog_matches_vehicle_spawner_models", vehicle_mapping_ok)
	_check("vehicle_torque_curve", absf(veh_cls.sample_torque_nm(spec, 5000.0) - 480.0) < 0.5)

	_check("steering_axis_clamped", absf(veh_cls.combine_steering_input(0.7, 0.8) - 1.0) < 0.001)
	_check("steering_axis_combined", absf(veh_cls.combine_steering_input(-0.5, 0.2) + 0.3) < 0.001)
	_check("visual_wheel_front_left_mirror", veh_cls.get_visual_wheel_name("wheel_fl") == "wheel_fr")
	_check("visual_wheel_front_right_mirror", veh_cls.get_visual_wheel_name("wheel_fr") == "wheel_fl")
	_check("visual_wheel_rear_left_mirror", veh_cls.get_visual_wheel_name("wheel_rl") == "wheel_rr")
	_check("visual_wheel_rear_right_mirror", veh_cls.get_visual_wheel_name("wheel_rr") == "wheel_rl")
	_check("visual_wheel_suspension_root_offset",
		absf(veh_cls.get_visual_wheel_local_y(0.34, 0.42, -0.05) - (-0.03)) < 0.001
	)
	var combined_tire_force: Vector2 = veh_cls.limit_combined_tire_forces(8000.0, 8000.0, 10000.0, 1.0, 1.0)
	_check("tire_friction_ellipse_limit", absf(combined_tire_force.length() - 10000.0) < 0.1)
	_check("tire_zero_normal_load", veh_cls.limit_combined_tire_forces(500.0, 500.0, 0.0, 1.0, 1.0) == Vector2.ZERO)
	_check("longitudinal_slip_zero_at_rolling_speed",
		absf(veh_cls.calculate_longitudinal_slip_ratio(25.0, 10.0, 0.4)) < 0.001
	)
	_check("longitudinal_slip_direction_safe_in_reverse",
		absf(veh_cls.calculate_longitudinal_slip_ratio(-30.0, -10.0, 0.4) - 0.2) < 0.001
	)
	_check("longitudinal_tire_force_tracks_slip",
		veh_cls.calculate_longitudinal_tire_force(0.2, 4000.0, 1.0, 3.2) > 0.0
		and veh_cls.calculate_longitudinal_tire_force(-0.2, 4000.0, 1.0, 3.2) < 0.0
	)
	_check("longitudinal_tire_force_respects_grip_limit",
		absf(veh_cls.calculate_longitudinal_tire_force(2.0, 4000.0, 0.8, 3.2)) <= 3200.1
	)
	_check("tcs_reduces_wheel_spin",
		is_equal_approx(veh_cls.calculate_tcs_scale(0.05, "SPORT"), 1.0)
		and veh_cls.calculate_tcs_scale(0.8, "SPORT") < 1.0
	)
	_check("tcs_assistance_varies_by_mode",
		veh_cls.calculate_tcs_scale(0.5, "ARCADE") < veh_cls.calculate_tcs_scale(0.5, "SPORT")
		and veh_cls.calculate_tcs_scale(0.5, "SPORT") < veh_cls.calculate_tcs_scale(0.5, "SIMULATION")
	)
	_check("abs_releases_brakes_near_lockup",
		veh_cls.calculate_abs_scale(-0.05, 25.0, "SPORT") == 1.0
		and veh_cls.calculate_abs_scale(-0.6, 25.0, "SPORT") < 1.0
	)
	_check("abs_assistance_varies_by_mode",
		veh_cls.calculate_abs_scale(-0.4, 25.0, "ARCADE") < veh_cls.calculate_abs_scale(-0.4, 25.0, "SPORT")
		and veh_cls.calculate_abs_scale(-0.4, 25.0, "SPORT") < veh_cls.calculate_abs_scale(-0.4, 25.0, "SIMULATION")
	)
	_check("wheel_brake_torque_does_not_reverse_wheel",
		is_zero_approx(veh_cls.integrate_wheel_angular_velocity(1.0, 0.0, 1000.0, 0.0, 0.34, 1.5, 0.1))
	)
	_check("front_anti_roll_force_sign", absf(veh_cls.calculate_anti_roll_force(0.8, 0.2, 0.42, 10000.0) - 2520.0) < 0.1)
	_check("rear_anti_roll_force_symmetry", absf(veh_cls.calculate_anti_roll_force(0.2, 0.8, 0.42, 10000.0) + 2520.0) < 0.1)
	_check("equal_compression_no_anti_roll", is_zero_approx(veh_cls.calculate_anti_roll_force(0.5, 0.5, 0.42, 10000.0)))
	_check("surface_grip_clamped", absf(veh_cls.normalize_surface_grip(0.78) - 0.78) < 0.001 and is_equal_approx(veh_cls.normalize_surface_grip(2.0), 1.25))
	_check("driving_mode_steering_profiles", veh_cls.get_mode_steer_rate("SIMULATION") < veh_cls.get_mode_steer_rate("SPORT") and veh_cls.get_mode_steer_rate("SPORT") < veh_cls.get_mode_steer_rate("ARCADE"))
	_check("driving_mode_grip_profiles", veh_cls.get_mode_lateral_grip_multiplier("SIMULATION") < veh_cls.get_mode_lateral_grip_multiplier("SPORT") and veh_cls.get_mode_lateral_grip_multiplier("SPORT") < veh_cls.get_mode_lateral_grip_multiplier("ARCADE"))
	var previous_active_mode := GameManager.active_driving_mode
	var previous_saved_mode := str(SaveManager.get_setting("driving_mode", "SPORT"))
	EventBus.driving_mode_changed.emit("ARCADE")
	var driving_mode_persistence_ok := (
		GameManager.active_driving_mode == "ARCADE"
		and str(SaveManager.get_setting("driving_mode", "")) == "ARCADE"
	)
	_check("driving_mode_change_updates_live_state_and_save", driving_mode_persistence_ok)
	EventBus.driving_mode_changed.emit(previous_active_mode)
	SaveManager.set_setting("driving_mode", previous_saved_mode)

	var camera_script: Script = load("res://src/physics/vehicle_camera_rig.gd")
	var expected_camera_alpha := 1.0 - exp(-1.0)
	_check("camera_frame_rate_independent_smoothing", absf(camera_script.get_smoothing_alpha(10.0, 0.1) - expected_camera_alpha) < 0.001)
	_check("camera_velocity_lookahead", absf(camera_script.get_lookahead_distance(50.0, 0.12, 8.0) - 6.0) < 0.001)
	_check("camera_lookahead_clamped", absf(camera_script.get_lookahead_distance(120.0, 0.12, 8.0) - 8.0) < 0.001)
	var steering_script: Script = load("res://src/ui/steering_wheel_control.gd")
	_check("steering_wheel_script_exists", steering_script != null)
	_check("steering_sensitivity_clamped",
		is_equal_approx(steering_script.normalize_sensitivity(0.2), 0.5)
		and is_equal_approx(steering_script.normalize_sensitivity(1.0), 1.0)
		and is_equal_approx(steering_script.normalize_sensitivity(1.9), 1.5)
	)
	_check("steering_dead_zone_suppresses_drift", is_zero_approx(steering_script.apply_dead_zone(0.02, 0.04)))
	_check("steering_dead_zone_rescales_axis",
		absf(steering_script.apply_dead_zone(0.52, 0.04) - 0.5) < 0.001
		and absf(steering_script.apply_dead_zone(-0.52, 0.04) + 0.5) < 0.001
	)
	var wheel_texture: Texture2D = load("res://assets/ui/steering_wheel_reference.png") as Texture2D
	_check("steering_wheel_reference_imported", wheel_texture != null)
	var hud_scene := load("res://scenes/ui/driving_hud.tscn") as PackedScene
	var wheel_scene_ok := false
	if hud_scene != null:
		var hud_probe := hud_scene.instantiate()
		var wheel_probe := hud_probe.get_node_or_null("SteeringWheel") as TextureRect
		wheel_scene_ok = wheel_probe != null and wheel_probe.texture != null and wheel_probe.get_script() == steering_script
		hud_probe.free()
	_check("steering_wheel_connected_to_hud", wheel_scene_ok)

	var str_cls := preload("res://src/world/world_streamer.gd")
	_check("world_streamer_cell_map", str_cls.world_to_cell(Vector3(260.0, 0.0, -240.0), 250.0) == Vector2i(1, -1))
	_check("region_spawn_heights_within_suspension_contact_range",
		absf(GameManager.REGION_SPAWNS["urban"].y - 0.85) < 0.001
		and absf(GameManager.REGION_SPAWNS["nature"].y - 0.85) < 0.001
		and absf(GameManager.REGION_SPAWNS["rural_mountain"].y - 0.85) < 0.001
	)

	var fsm := preload("res://src/gameplay/mission_state_machine.gd").new()
	fsm.load_catalog()
	var d := save_mgr.create_default_save()
	var before_money := int(d["player"]["money"])
	_check("mission_complete_reward", fsm.complete_mission("ch1_first_ignition", d) and int(d["player"]["money"]) == before_money + 5000)
	var gar := preload("res://src/garage/garage_controller.gd")
	_check("garage_engine_upgrade", gar.upgrade_stat(d, "aether_starter_sedan", "engine_level") and int(d["garage"]["owned_vehicles"][0]["engine_level"]) == 1)
	var wth_cls := preload("res://src/world/weather_system.gd")
	_check("weather_rain_grip", wth_cls.get_grip_for_weather(wth_cls.Weather.HEAVY_RAIN) < wth_cls.get_grip_for_weather(wth_cls.Weather.CLEAR))

	var world_builder := preload("res://src/world/world_feature_builder.gd").new()
	var lake_mesh: ArrayMesh = world_builder.call("_radial_water_mesh", 20.0, 32.0, 32, 1.0)
	var winding_points: PackedVector3Array = world_builder.call("_make_winding_path", 18.0)
	_check("procedural_lake_mesh", lake_mesh != null and lake_mesh.get_surface_count() == 1)
	_check("procedural_winding_road_shape", winding_points.size() == 33 and absf(winding_points[8].z) > 1.0 and absf(winding_points[16].z) < 0.01)

	var live_dynamics_ok: bool = await _run_live_vehicle_dynamics_test()
	_check("live_vehicle_acceleration_and_steering", live_dynamics_ok)

	fsm.free()
	save_mgr.free()
	print("SPEED STORM V12 TESTS — PASSED: %d | FAILED: %d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _run_live_vehicle_dynamics_test() -> bool:
	# Runs the actual vehicle controller against a real Godot physics floor.
	# This covers the force loop, ray contacts, throttle and steering together.
	Input.action_release("throttle")
	Input.action_release("steer_left")
	var ground := StaticBody3D.new()
	ground.position = Vector3(0.0, -0.1, 0.0)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(200.0, 0.2, 200.0)
	ground_shape.shape = ground_box
	ground.add_child(ground_shape)
	add_child(ground)

	var car := RigidBody3D.new()
	car.set_script(load("res://src/physics/aether_vehicle_controller.gd"))
	car.set("spec_path", "res://data/vehicles/aether_gt_sedan.json")
	car.position = Vector3(0.0, 0.85, 0.0)
	car.linear_damp = 0.05
	car.angular_damp = 1.5
	var car_shape := CollisionShape3D.new()
	car_shape.position = Vector3(0.0, 0.56, 0.0)
	var car_box := BoxShape3D.new()
	car_box.size = Vector3(2.05, 1.10, 4.75)
	car_shape.shape = car_box
	car.add_child(car_shape)
	add_child(car)

	for _i in range(90):
		await get_tree().physics_frame

	Input.action_press("throttle")
	Input.action_press("steer_left")
	for _i in range(150):
		await get_tree().physics_frame
	Input.action_release("throttle")
	Input.action_release("steer_left")

	var speed_kmh := car.linear_velocity.dot(-car.global_transform.basis.z) * 3.6
	var yaw_rate := absf(car.angular_velocity.y)
	var yaw_angle := absf(wrapf(car.rotation.y, -PI, PI))
	var grounded_count := 0
	var wheel_states: Array = car.get("_wheels")
	for wheel_state in wheel_states:
		if bool(wheel_state.get("grounded", false)):
			grounded_count += 1

	var passed := speed_kmh > 8.0 and grounded_count >= 2 and (yaw_rate > 0.02 or yaw_angle > 0.02)
	print("LIVE VEHICLE DYNAMICS: speed=%.2f km/h, grounded=%d/4, yaw_rate=%.3f, yaw=%.3f" % [speed_kmh, grounded_count, yaw_rate, yaw_angle])
	car.queue_free()
	ground.queue_free()
	return passed
