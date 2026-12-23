extends Node
## V12 smoke checks for streamed content, selectable vehicles, translations and runtime wiring.
## Runs as a project scene so configured autoload singletons are initialized first.

func _ready() -> void:
	var passed := 0
	var failed := 0

	# 1. Region/chunk manifest and every chunk scene.
	var regions_value: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/regions.json"))
	var chunk_registry: Dictionary = {}
	if typeof(regions_value) == TYPE_DICTIONARY:
		var regions_data: Dictionary = regions_value
		var regions: Array = regions_data.get("regions", [])
		var zones: Array = regions_data.get("zones", [])
		if zones.size() == 3 and regions.size() == 4:
			passed += 1
		else:
			push_error("SMOKE FAIL: expected 3 zones and 4 subregions, got %d / %d" % [zones.size(), regions.size()])
			failed += 1

		var chunk_scenes_ok := true
		for region_value in regions:
			if typeof(region_value) != TYPE_DICTIONARY:
				chunk_scenes_ok = false
				continue
			var region: Dictionary = region_value
			var chunks: Array = region.get("chunks", [])
			for chunk_value in chunks:
				if typeof(chunk_value) != TYPE_DICTIONARY:
					chunk_scenes_ok = false
					continue
				var chunk: Dictionary = chunk_value
				var chunk_id := str(chunk.get("id", ""))
				var scene_path := str(chunk.get("scene", ""))
				if chunk_id.is_empty() or scene_path.is_empty():
					chunk_scenes_ok = false
					continue
				chunk_registry[chunk_id] = true
				var chunk_scene := load(scene_path) as PackedScene
				if chunk_scene == null:
					push_error("SMOKE FAIL: chunk scene cannot load: %s" % scene_path)
					chunk_scenes_ok = false
		if chunk_registry.size() == 12 and chunk_scenes_ok:
			passed += 1
		else:
			push_error("SMOKE FAIL: expected 12 valid chunk scenes, got %d" % chunk_registry.size())
			failed += 1
	else:
		push_error("SMOKE FAIL: regions.json is not a JSON object")
		failed += 2

	# 2. Every selectable catalog model and its matching physics specification
	# must load. Wheel-side mirroring and numeric geometry are covered separately
	# by unit tests; avoid instantiating all render meshes in the headless runner.
	var catalog_value: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/customization/catalog.json"))
	var catalog_ok := true
	var vehicle_controller: Script = load("res://src/physics/aether_vehicle_controller.gd")
	var vehicle_spawner_script: Script = load("res://src/physics/vehicle_spawner.gd")
	var spawner_map: Dictionary = vehicle_spawner_script.get_script_constant_map().get("SPEC_MAP", {})
	if typeof(catalog_value) == TYPE_DICTIONARY:
		var catalog: Dictionary = catalog_value
		var vehicles: Array = catalog.get("vehicles", [])
		if vehicles.size() != 4:
			catalog_ok = false
		for vehicle_value in vehicles:
			if typeof(vehicle_value) != TYPE_DICTIONARY:
				catalog_ok = false
				continue
			var vehicle: Dictionary = vehicle_value
			var vehicle_id := str(vehicle.get("id", ""))
			var model_path := str(vehicle.get("model", ""))
			var spawner_entry: Dictionary = spawner_map.get(vehicle_id, {})
			var spec_path := str(spawner_entry.get("spec", ""))
			if (
				model_path.is_empty()
				or str(spawner_entry.get("model", "")) != model_path
				or not (load(model_path) is PackedScene)
				or not FileAccess.file_exists(spec_path)
			):
				push_error("SMOKE FAIL: catalog vehicle model/spec cannot load or mismatch: %s" % vehicle_id)
				catalog_ok = false
				continue

			var spec_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
			if typeof(spec_value) != TYPE_DICTIONARY:
				catalog_ok = false
				continue
			var wheel_specs: Array = spec_value.get("wheels", [])
			var wheel_names: Dictionary = {}
			for wheel_value in wheel_specs:
				if typeof(wheel_value) != TYPE_DICTIONARY:
					catalog_ok = false
					continue
				var wheel_spec: Dictionary = wheel_value
				var physics_name := str(wheel_spec.get("name", ""))
				wheel_names[physics_name] = true
				if vehicle_controller.get_visual_wheel_name(physics_name).is_empty():
					catalog_ok = false
			if (
				wheel_specs.size() != 4
				or not wheel_names.has("wheel_fl")
				or not wheel_names.has("wheel_fr")
				or not wheel_names.has("wheel_rl")
				or not wheel_names.has("wheel_rr")
			):
				catalog_ok = false
	else:
		catalog_ok = false
	if catalog_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: vehicle catalog, model imports or wheel specifications are inconsistent")
		failed += 1

	# 3. Region tracker maps the five world biomes as designed.
	var region_script: Script = load("res://src/world/region_tracker.gd")
	var mapping_ok: bool = (
		region_script.get_region_id_for_cell(Vector2i(0, 0)) == "urban"
		and region_script.get_region_id_for_cell(Vector2i(-2, 0)) == "rural_mountain"
		and region_script.get_region_id_for_cell(Vector2i(0, 2)) == "nature"
		and region_script.get_region_id_for_cell(Vector2i(2, 2)) == "nature"
		and region_script.get_region_id_for_cell(Vector2i(1, 1)) == "nature"
		and region_script.get_region_id_for_cell(Vector2i(-3, 0)).is_empty()
	)
	if mapping_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: RegionTracker coordinate mapping")
		failed += 1

	# 4. Weather grip must decrease in severe rain.
	var weather_script: Script = load("res://src/world/weather_system.gd")
	if weather_script.get_grip_for_weather(weather_script.Weather.THUNDERSTORM) < weather_script.get_grip_for_weather(weather_script.Weather.CLEAR):
		passed += 1
	else:
		push_error("SMOKE FAIL: thunderstorm grip should be below clear-weather grip")
		failed += 1

	# 5. Every landmark must target a registered chunk and a loadable model.
	var landmarks_value: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/speed_storm_landmarks.json"))
	var landmarks_ok := true
	if typeof(landmarks_value) == TYPE_DICTIONARY:
		var landmarks_data: Dictionary = landmarks_value
		var placements: Array = landmarks_data.get("placements", [])
		if placements.size() != 11:
			landmarks_ok = false
		for placement_value in placements:
			if typeof(placement_value) != TYPE_DICTIONARY:
				landmarks_ok = false
				continue
			var placement: Dictionary = placement_value
			var chunk_id := str(placement.get("chunk", ""))
			var model_path := str(placement.get("model", ""))
			if not chunk_registry.has(chunk_id):
				push_error("SMOKE FAIL: landmark references unknown chunk %s" % chunk_id)
				landmarks_ok = false
			if model_path.is_empty() or (load(model_path) as PackedScene) == null:
				push_error("SMOKE FAIL: landmark model cannot load: %s" % model_path)
				landmarks_ok = false
	else:
		landmarks_ok = false
	if landmarks_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: landmark manifest/model validation")
		failed += 1

	# 6. LandmarkLoader must parse its manifest and spawn/despawn against a chunk parent.
	var loader_script: Script = load("res://src/world/landmark_loader.gd")
	var loader_probe := loader_script.new() as Node
	var test_parent := Node3D.new()
	loader_probe.call("ensure_manifest_loaded")
	loader_probe.call("spawn_for_chunk", "metro_north", test_parent)
	var spawned_state: Dictionary = loader_probe.get("_spawned_nodes")
	var spawn_ok := test_parent.get_child_count() == 1 and spawned_state.has("metro_north")

	# Verify the four authored marina landmarks are actually instantiated in the
	# correct streamed chunk, not merely present as files in the project.
	var coast_parent := Node3D.new()
	loader_probe.call("spawn_for_chunk", "coast_marina", coast_parent)
	var coast_ids: Dictionary = {}
	for child in coast_parent.get_children():
		coast_ids[child.name] = true
	var park_instance := coast_parent.get_node_or_null("marina_circular_futuristic_park") as Node3D
	var coast_spawn_ok := (
		coast_parent.get_child_count() == 4
		and coast_ids.has("marina_waterfront_park_main")
		and coast_ids.has("marina_modern_fountain")
		and coast_ids.has("marina_lake_shore_boardwalk")
		and park_instance != null
		and is_equal_approx(park_instance.scale.x, 0.85)
	)

	var pass_parent := Node3D.new()
	var ridge_parent := Node3D.new()
	loader_probe.call("spawn_for_chunk", "mountain_pass", pass_parent)
	loader_probe.call("spawn_for_chunk", "mountain_ridge", ridge_parent)
	var ridge_rocks := ridge_parent.get_node_or_null("mountain_ridge_rock_formation") as Node3D
	var mountain_spawn_ok := (
		pass_parent.get_child_count() == 1
		and ridge_rocks != null
		and is_equal_approx(ridge_rocks.position.y, 27.9)
	)

	loader_probe.call("despawn_for_chunk", "metro_north")
	loader_probe.call("despawn_for_chunk", "coast_marina")
	loader_probe.call("despawn_for_chunk", "mountain_pass")
	loader_probe.call("despawn_for_chunk", "mountain_ridge")
	spawned_state = loader_probe.get("_spawned_nodes")
	var despawn_ok := (
		not spawned_state.has("metro_north")
		and not spawned_state.has("coast_marina")
		and not spawned_state.has("mountain_pass")
		and not spawned_state.has("mountain_ridge")
	)
	if spawn_ok and coast_spawn_ok and mountain_spawn_ok and despawn_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: authored landmark spawn, placement or despawn lifecycle")
		failed += 1
	test_parent.free()
	coast_parent.free()
	pass_parent.free()
	ridge_parent.free()
	loader_probe.free()

	# 7. World scene must connect the streamer, landmark loader and live vehicle spawner.
	var world_scene := load("res://scenes/world/metropolis_world.tscn") as PackedScene
	var scene_wiring_ok := false
	if world_scene != null:
		var world_root := world_scene.instantiate()
		var streamer := world_root.get_node_or_null("WorldStreamer")
		var landmark_loader := world_root.get_node_or_null("LandmarkLoader")
		var vehicle_spawner := world_root.get_node_or_null("VehicleSpawner")
		var player_vehicle := world_root.get_node_or_null("PlayerVehicle")
		if streamer != null and landmark_loader != null and vehicle_spawner != null and player_vehicle != null:
			var loader_path: NodePath = streamer.get("landmark_loader_path")
			var spawner_vehicle: Object = vehicle_spawner.get("vehicle_body")
			scene_wiring_ok = (
				streamer.get_node_or_null(loader_path) == landmark_loader
				and spawner_vehicle == player_vehicle
			)
		world_root.free()
	if scene_wiring_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: metropolis scene wiring for streaming/landmarks/vehicle spawner")
		failed += 1

	# 8. Day/night signal must exist and both imported translations must be loadable.
	var event_bus_script: Script = load("res://src/core/event_bus.gd")
	var event_bus_probe := event_bus_script.new() as Node
	var has_time_signal := event_bus_probe.has_signal("time_of_day_changed")
	event_bus_probe.free()
	var english_translation: Resource = load("res://data/localization/translations.en.translation")
	var arabic_translation: Resource = load("res://data/localization/translations.ar.translation")
	if has_time_signal and english_translation is Translation and arabic_translation is Translation:
		passed += 1
	else:
		push_error("SMOKE FAIL: time-of-day signal or imported EN/AR translations unavailable")
		failed += 1


	# 9. Procedural world features and shader assets must be present.
	var builder_script: Script = load("res://src/world/world_feature_builder.gd")
	var lake_shader: Shader = load("res://assets/shaders/lake_water.gdshader")
	var waterfall_shader: Shader = load("res://assets/shaders/waterfall_flow.gdshader")
	if builder_script != null and lake_shader != null and waterfall_shader != null:
		passed += 1
	else:
		push_error("SMOKE FAIL: V12 procedural environment resources missing")
		failed += 1


	# 11. The approved fountain GLB itself must import as a PackedScene; fallback-only is not release-ready.
	var approved_fountain := load("res://assets/world/modern_fountain.glb") as PackedScene
	var approved_fountain_ok := approved_fountain != null
	if approved_fountain_ok:
		var approved_probe := approved_fountain.instantiate()
		approved_fountain_ok = approved_probe is Node3D
		approved_probe.free()
	if approved_fountain_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: approved Modern_fountain.glb is missing or cannot instantiate")
		failed += 1

	# 12. Authored world assets must import as scenes before release.
	var bridge_candidate := load("res://assets/world/futuristic_bridge_v5_v2.glb") as PackedScene
	var lake_shore := load("res://assets/world/lake_shore_v2.glb") as PackedScene
	var circular_park := load("res://assets/world/futuristic_park.glb") as PackedScene
	var mountain_rocks := load("res://assets/world/mountain_rocks_v2.glb") as PackedScene
	var mountain_rocks_variant := load("res://assets/world/mountain_rocks_v2_variant.glb") as PackedScene
	if bridge_candidate != null and lake_shore != null and circular_park != null and mountain_rocks != null and mountain_rocks_variant != null:
		passed += 1
	else:
		push_error("SMOKE FAIL: bridge V5, lake shore, circular park or mountain rock asset is missing/unimportable")
		failed += 1

	# 13. Bridge V5 collision data must match only the authored lower roadway.
	# The headless renderer does not instantiate the visual GLB; the GLB itself
	# was separately verified as an importable PackedScene above.
	var bridge_wrapper := load("res://scenes/world/landmarks/driveable_bridge_v5.tscn") as PackedScene
	var bridge_collision_data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/collision/futuristic_bridge_v5_roadway.json"))
	var bridge_data_ok := false
	if typeof(bridge_collision_data) == TYPE_DICTIONARY:
		var bridge_data: Dictionary = bridge_collision_data
		bridge_data_ok = (
			str(bridge_data.get("source", "")).trim_prefix("res://") == "assets/world/futuristic_bridge_v5_v2.glb"
			and str(bridge_data.get("mesh", "")) == "Lower_Roadway_Asphalt"
			and bridge_data.get("vertices", []).size() == 450
			and bridge_data.get("indices", []).size() == 2688
		)
	var bridge_runtime_ok := bridge_wrapper != null and bridge_data_ok
	if bridge_runtime_ok:
		var bridge_probe := bridge_wrapper.instantiate()
		add_child(bridge_probe)
		var collision_body := bridge_probe.find_child("DriveableRoadwayCollision", true, false) as StaticBody3D
		var collision_shape := bridge_probe.find_child("RoadwayCollisionShape", true, false) as CollisionShape3D
		var collision_bodies := bridge_probe.find_children("*", "StaticBody3D", true, false)
		var roadway_collision := collision_shape.shape as ConcavePolygonShape3D if collision_shape != null else null
		print(
			"BRIDGE QA DEBUG: state=%s body=%s shape=%s face_count=%d bodies=%d" % [
				str(bridge_probe.call("get_collision_debug_state")),
				str(collision_body != null),
				str(roadway_collision != null),
				roadway_collision.get_faces().size() if roadway_collision != null else -1,
				collision_bodies.size()
			]
		)
		bridge_runtime_ok = (
			collision_body != null
			and roadway_collision != null
			and roadway_collision.get_faces().size() == 2688
			and collision_bodies.size() == 1
			and bool(bridge_probe.call("has_driveable_collision"))
		)
		bridge_probe.queue_free()
	if bridge_runtime_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: bridge V5 roadway collision is missing or includes unintended deck collisions")
		failed += 1

	# 13. The driving HUD must expose the supplied steering-wheel texture.
	var driving_hud := load("res://scenes/ui/driving_hud.tscn") as PackedScene
	var steering_hud_ok := false
	if driving_hud != null:
		var hud_instance := driving_hud.instantiate()
		var wheel := hud_instance.get_node_or_null("SteeringWheel") as TextureRect
		steering_hud_ok = wheel != null and wheel.texture != null and wheel.get_script() == load("res://src/ui/steering_wheel_control.gd")
		hud_instance.free()
	if steering_hud_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: steering wheel is not connected to the driving HUD")
		failed += 1

	# 11. Validate the exact approved fountain scene, GLB and authored nozzle alignment.
	# GPU particle simulation is intentionally left to Android/runtime testing;
	# the headless CI runner validates resources and configured emitter origins.
	var fountain_scene := load("res://scenes/world/landmarks/modern_fountain.tscn") as PackedScene
	var fountain_controller: Script = load("res://src/world/modern_fountain_controller.gd")
	var fountain_glb := load("res://assets/world/modern_fountain.glb") as PackedScene
	var fountain_scene_ok := (
		fountain_scene != null
		and fountain_controller != null
		and fountain_glb != null
	)
	if fountain_scene_ok:
		var fountain_config := fountain_controller.new() as Node3D
		var jet_radius := float(fountain_config.get("jet_radius"))
		var jet_origin_height := float(fountain_config.get("jet_origin_height"))
		fountain_scene_ok = (
			absf(jet_radius - 1.12) < 0.01
			and absf(jet_origin_height - 0.54) < 0.01
		)
		fountain_config.free()
	if fountain_scene_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: approved fountain scene/GLB or authored nozzle alignment is invalid")
		failed += 1

	# 10. The approved world design must retain its exact area allocation.
	var design_value: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/world_design.json"))
	var design_ok := false
	if typeof(design_value) == TYPE_DICTIONARY:
		var distribution: Dictionary = design_value.get("area_distribution_percent", {})
		design_ok = (
			int(distribution.get("forests_gardens_greenery", 0)) == 40
			and int(distribution.get("lakes_and_water", 0)) == 15
			and int(distribution.get("mountains_and_countryside", 0)) == 15
			and int(distribution.get("urban_towers_and_facilities", 0)) == 30
			and design_value.get("zones", []).size() == 3
		)
	if design_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: approved V12 world design contract changed or missing")
		failed += 1

	print("SPEED STORM V12 SMOKE CHECK — PASSED: %d | FAILED: %d" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)
