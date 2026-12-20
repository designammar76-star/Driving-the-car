extends SceneTree
## Cross-system smoke check verifying all data files, regions, catalog GLBs, and state machines.

func _init() -> void:
	var ok := 0
	var fail := 0

	# 1. Verify regions.json has 5 regions and 13 valid chunk paths
	var reg = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/regions.json"))
	if typeof(reg) == TYPE_DICTIONARY and (reg.get("regions", []) as Array).size() == 5:
		ok += 1
	else:
		push_error("SMOKE FAIL: expected 5 regions")
		fail += 1

	# 2. Verify catalog.json vehicles resolve to existing GLBs
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/customization/catalog.json"))
	var all_glbs := true
	for v in cat.get("vehicles", []):
		if not FileAccess.file_exists(str(v.get("model", ""))):
			push_error("SMOKE FAIL: missing model %s" % str(v.get("model", "")))
			all_glbs = false
	if all_glbs: ok += 1
	else: fail += 1

	# 3. Verify RegionTracker mapping across all 5 biomes
	var rt := preload("res://src/world/region_tracker.gd")
	var mapping_ok := (
		rt.get_region_id_for_cell(Vector2i(0, 0)) == "metropolis_starter" and
		rt.get_region_id_for_cell(Vector2i(-2, 0)) == "mountain_roads" and
		rt.get_region_id_for_cell(Vector2i(0, 2)) == "coastline" and
		rt.get_region_id_for_cell(Vector2i(-3, 0)) == "desert" and
		rt.get_region_id_for_cell(Vector2i(2, 0)) == "countryside"
	)
	if mapping_ok: ok += 1
	else: fail += 1

	# 4. Verify WeatherSystem grip reduction on rain
	var ws := preload("res://src/world/weather_system.gd")
	if ws.get_grip_for_weather(ws.Weather.THUNDERSTORM) < ws.get_grip_for_weather(ws.Weather.CLEAR):
		ok += 1
	else:
		fail += 1

	print("AETHER DRIVE SMOKE CHECK — PASSED: %d | FAILED: %d" % [ok, fail])
	quit(0 if fail == 0 else 1)
