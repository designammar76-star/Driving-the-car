extends Node
## Headless automated verification for Milestones 1 through 5.

func _ready() -> void:
	var passed := 0
	var failed := 0

	# 1. SaveManager roundtrip & backup recovery
	var save_mgr := preload("res://src/save/save_manager.gd").new()
	var test_path := "user://unit_test_save.json"
	save_mgr.data = save_mgr.create_default_save()
	save_mgr.set_setting("fps_cap", 60)
	if save_mgr.save_game(test_path): passed += 1
	else: failed += 1
	save_mgr.data = {}
	if save_mgr.load_game(test_path) and int(save_mgr.get_setting("fps_cap", 30)) == 60: passed += 1
	else: failed += 1
	# Create a valid backup before corrupting the primary save.
	var backup_created := save_mgr.save_game(test_path)
	var f := FileAccess.open(test_path, FileAccess.WRITE)
	var corruption_applied := f != null
	if corruption_applied:
		f.store_string("{CORRUPTED_JSON")
		f.close()
	if backup_created and corruption_applied and save_mgr.load_game(test_path) and int(save_mgr.get_setting("fps_cap", 30)) == 60:
		passed += 1
	else:
		failed += 1

	# 2. Vehicle torque curve
	var veh_cls := preload("res://src/physics/aether_vehicle_controller.gd")
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles/aether_gt_sedan.json"))
	if absf(veh_cls.sample_torque_nm(spec, 5000.0) - 480.0) < 0.5: passed += 1
	else: failed += 1

	# 3. WorldStreamer coordinate mapping
	var str_cls := preload("res://src/world/world_streamer.gd")
	if str_cls.world_to_cell(Vector3(260.0, 0.0, -240.0), 250.0) == Vector2i(1, -1): passed += 1
	else: failed += 1

	# 4. Mission FSM + Economy reward + Garage upgrade
	var fsm := preload("res://src/gameplay/mission_state_machine.gd").new()
	fsm.load_catalog()
	var d: Dictionary = save_mgr.create_default_save()
	var before_money := int(d["player"]["money"])
	if fsm.complete_mission("ch1_first_ignition", d) and int(d["player"]["money"]) == before_money + 5000:
		passed += 1
	else:
		failed += 1
	var gar := preload("res://src/garage/garage_controller.gd")
	if gar.upgrade_stat(d, "aether_starter_sedan", "engine_level") and int(d["garage"]["owned_vehicles"][0]["engine_level"]) == 1:
		passed += 1
	else:
		failed += 1
	var wth_cls := preload("res://src/world/weather_system.gd")
	if wth_cls.get_grip_for_weather(wth_cls.Weather.HEAVY_RAIN) < wth_cls.get_grip_for_weather(wth_cls.Weather.CLEAR):
		passed += 1
	else:
		failed += 1
	fsm.free()
	save_mgr.free()

	print("AETHER DRIVE M5 TESTS — PASSED: %d | FAILED: %d" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)
