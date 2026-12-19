extends SceneTree
## Headless automated verification for Milestone 1 core systems.
## Run with: godot4 --headless --script res://tests/test_runner.gd

func _init() -> void:
	var passed := 0
	var failed := 0

	var save_mgr := preload("res://src/save/save_manager.gd").new()
	var test_path := "user://unit_test_save.json"
	var defaults := save_mgr.create_default_save()
	save_mgr.data = defaults
	save_mgr.set_setting("fps_cap", 60)

	if save_mgr.save_game(test_path):
		passed += 1
	else:
		push_error("FAIL: save_game returned false")
		failed += 1

	save_mgr.data = {}
	if save_mgr.load_game(test_path) and int(save_mgr.get_setting("fps_cap", 30)) == 60:
		passed += 1
	else:
		push_error("FAIL: load_game did not restore fps_cap=60")
		failed += 1

	# Corrupt primary file and verify backup recovery
	var f := FileAccess.open(test_path, FileAccess.WRITE)
	f.store_string("{CORRUPTED_JSON")
	f.close()

	if save_mgr.load_game(test_path) and int(save_mgr.get_setting("fps_cap", 30)) == 60:
		passed += 1
	else:
		push_error("FAIL: corruption recovery did not restore backup")
		failed += 1

	save_mgr.free()
	print("AETHER DRIVE M1 TESTS — PASSED: %d | FAILED: %d" % [passed, failed])
	quit(0 if failed == 0 else 1)
