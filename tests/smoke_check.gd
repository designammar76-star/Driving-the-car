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
		if placements.size() != 12:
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

	# Verify the five authored marina landmarks are actually instantiated in the
	# correct streamed chunk, not merely present as files in the project.
	var coast_parent := Node3D.new()
	loader_probe.call("spawn_for_chunk", "coast_marina", coast_parent)
	var coast_ids: Dictionary = {}
	for child in coast_parent.get_children():
		coast_ids[child.name] = true
	var park_instance := coast_parent.get_node_or_null("marina_circular_futuristic_park") as Node3D
	var fountain_instance := coast_parent.get_node_or_null("marina_modern_fountain") as Node3D
	var fountain_effects_instance := coast_parent.get_node_or_null("marina_fountain_water_effects") as Node3D
	var shoreline_instance := coast_parent.get_node_or_null("marina_lake_shore_boardwalk") as Node3D
	var coast_spawn_ok := (
		coast_parent.get_child_count() == 5
		and coast_ids.has("marina_waterfront_park_main")
		and coast_ids.has("marina_modern_fountain")
		and coast_ids.has("marina_fountain_water_effects")
		and coast_ids.has("marina_lake_shore_boardwalk")
		and fountain_instance != null
		and fountain_effects_instance != null
		and shoreline_instance != null
		and park_instance != null
		and is_equal_approx(park_instance.scale.x, 0.85)
		and (
			DisplayServer.get_name() != "headless"
			or (
				bool(park_instance.get_meta("headless_asset_proxy", false))
				and str(park_instance.get_meta("asset_path", "")) == "res://assets/world/futuristic_park.glb"
			)
		)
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

	# 7. Inspect the world scene wiring without instantiating its imported GLB
	# meshes in the headless dummy renderer.
	var world_scene := load("res://scenes/world/metropolis_world.tscn") as PackedScene
	var scene_wiring_ok := false
	if world_scene != null:
		var scene_state: SceneState = world_scene.get_state()
		var node_indices: Dictionary = {}
		for node_index in range(scene_state.get_node_count()):
			var normalized_path := str(scene_state.get_node_path(node_index)).trim_prefix("./")
			node_indices[normalized_path] = node_index

		var has_required_nodes := (
			node_indices.has("WorldStreamer")
			and node_indices.has("LandmarkLoader")
			and node_indices.has("VehicleSpawner")
			and node_indices.has("PlayerVehicle")
		)
		var streamer_refs_ok := false
		var spawner_ref_ok := false
		if has_required_nodes:
			var streamer_index := int(node_indices["WorldStreamer"])
			for property_index in range(scene_state.get_node_property_count(streamer_index)):
				var property_name := str(scene_state.get_node_property_name(streamer_index, property_index))
				var property_value: Variant = scene_state.get_node_property_value(streamer_index, property_index)
				if property_name == "target_node":
					streamer_refs_ok = str(property_value) == "../PlayerVehicle"
				elif property_name == "landmark_loader_path":
					streamer_refs_ok = streamer_refs_ok and str(property_value) == "../LandmarkLoader"

			var spawner_index := int(node_indices["VehicleSpawner"])
			for property_index in range(scene_state.get_node_property_count(spawner_index)):
				if str(scene_state.get_node_property_name(spawner_index, property_index)) == "vehicle_body":
					spawner_ref_ok = str(scene_state.get_node_property_value(spawner_index, property_index)) == "../PlayerVehicle"

		scene_wiring_ok = has_required_nodes and streamer_refs_ok and spawner_ref_ok
	if scene_wiring_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: metropolis scene streamer/landmark/spawner references are inconsistent")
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

	# 13. Bridge V5 lower-deck collision must include both authored ground ramps.
	# The road data is extracted from the exact GLB submesh; no upper garden mesh
	# or elevated decorative deck is present in this collision surface.
	var bridge_wrapper := load("res://scenes/world/landmarks/driveable_bridge_v5.tscn") as PackedScene
	var bridge_collision_data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/collision/futuristic_bridge_v5_roadway.json"))
	var bridge_data_ok := false
	if typeof(bridge_collision_data) == TYPE_DICTIONARY:
		var bridge_data: Dictionary = bridge_collision_data
		var bridge_vertices: Array = bridge_data.get("vertices", [])
		var bridge_indices: Array = bridge_data.get("indices", [])
		var bridge_min_x := 1.0e20
		var bridge_max_x := -1.0e20
		var bridge_min_y := 1.0e20
		var bridge_max_y := -1.0e20
		for vertex_value in bridge_vertices:
			if typeof(vertex_value) != TYPE_ARRAY or vertex_value.size() < 3:
				continue
			var vertex_x := float(vertex_value[0])
			var vertex_y := float(vertex_value[1])
			bridge_min_x = minf(bridge_min_x, vertex_x)
			bridge_max_x = maxf(bridge_max_x, vertex_x)
			bridge_min_y = minf(bridge_min_y, vertex_y)
			bridge_max_y = maxf(bridge_max_y, vertex_y)

		var left_ramp_end_y := 1.0e20
		var right_ramp_end_y := 1.0e20
		for vertex_value in bridge_vertices:
			var vertex_x := float(vertex_value[0])
			var vertex_y := float(vertex_value[1])
			if absf(vertex_x - bridge_min_x) <= 0.01:
				left_ramp_end_y = minf(left_ramp_end_y, vertex_y)
			if absf(vertex_x - bridge_max_x) <= 0.01:
				right_ramp_end_y = minf(right_ramp_end_y, vertex_y)

		bridge_data_ok = (
			str(bridge_data.get("source", "")).trim_prefix("res://") == "assets/world/futuristic_bridge_v5_v2.glb"
			and str(bridge_data.get("mesh", "")) == "Lower_Roadway_Asphalt"
			and bridge_vertices.size() == 450
			and bridge_indices.size() == 2688
			and bridge_min_x <= -165.0
			and bridge_max_x >= 165.0
			and left_ramp_end_y <= 0.05
			and right_ramp_end_y <= 0.05
			and bridge_min_y <= 0.01
			and bridge_max_y >= 15.0
		)


	var bridge_stairs_collision_data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/collision/futuristic_bridge_v5_stairs.json"))
	var bridge_stairs_data_ok := false
	if typeof(bridge_stairs_collision_data) == TYPE_DICTIONARY:
		var stairs_data: Dictionary = bridge_stairs_collision_data
		var stairs_vertices: Array = stairs_data.get("vertices", [])
		var stairs_indices: Array = stairs_data.get("indices", [])
		var stairs_bounds_min: Array = stairs_data.get("bounds_min", [])
		var stairs_bounds_max: Array = stairs_data.get("bounds_max", [])
		bridge_stairs_data_ok = (
			str(stairs_data.get("source", "")).trim_prefix("res://") == "assets/world/futuristic_bridge_v5_v2.glb"
			and str(stairs_data.get("mesh", "")) == "Upper_Spiral_Stairs"
			and str(stairs_data.get("source_sha256", "")) == "84a00ae8e1092eb5fb42fc90419133cf86c0cbd5cc6ad97211f601fa92c5ba56"
			and int(stairs_data.get("vertex_count", 0)) == 2048
			and int(stairs_data.get("triangle_count", 0)) == 3072
			and stairs_vertices.size() == 2048
			and stairs_indices.size() == 9216
			and stairs_bounds_min.size() == 3
			and stairs_bounds_max.size() == 3
			and float(stairs_bounds_min[0]) <= -164.0
			and float(stairs_bounds_max[0]) >= 164.0
			and float(stairs_bounds_min[1]) <= 0.001
			and float(stairs_bounds_max[1]) >= 23.5
			and float(stairs_bounds_min[2]) <= -54.0
			and float(stairs_bounds_max[2]) >= 54.0
		)

	var metro_source := FileAccess.get_file_as_string("res://scenes/world/chunks/metro_center.tscn")
	var bridge_marker := '[node name="FuturisticBridge_Main"'
	var bridge_start := metro_source.find(bridge_marker)
	var bridge_end := metro_source.find("\n[node ", bridge_start + 1)
	var bridge_node_block := metro_source.substr(bridge_start, bridge_end - bridge_start) if bridge_start >= 0 and bridge_end > bridge_start else ""
	var bridge_transform_ok := (
		bridge_node_block.contains("position = Vector3(0, 0, -92)")
		and bridge_node_block.contains("rotation_degrees = Vector3(0, 0, 0)")
		and bridge_node_block.contains("scale = Vector3(0.85, 0.85, 0.85)")
	)
	var bridge_runtime_ok := bridge_wrapper != null and bridge_data_ok and bridge_stairs_data_ok and bridge_transform_ok
	if bridge_runtime_ok:
		var bridge_probe := bridge_wrapper.instantiate()
		add_child(bridge_probe)
		var collision_body := bridge_probe.find_child("DriveableRoadwayCollision", true, false) as StaticBody3D
		var collision_shape := bridge_probe.find_child("RoadwayCollisionShape", true, false) as CollisionShape3D
		var collision_bodies := bridge_probe.find_children("*", "StaticBody3D", true, false)
		var roadway_collision := collision_shape.shape as ConcavePolygonShape3D if collision_shape != null else null
		var stairs_body := bridge_probe.find_child("PedestrianStairsCollision", true, false) as StaticBody3D
		var stairs_collision_shape := bridge_probe.find_child("PedestrianStairsCollisionShape", true, false) as CollisionShape3D
		var stairs_collision := stairs_collision_shape.shape as ConcavePolygonShape3D if stairs_collision_shape != null else null
		bridge_runtime_ok = (
			collision_body != null
			and roadway_collision != null
			and roadway_collision.get_faces().size() == 2688
			and stairs_body != null
			and stairs_collision != null
			and stairs_collision.get_faces().size() == 9216
			and collision_bodies.size() == 2
			and bool(bridge_probe.call("has_driveable_collision"))
			and bool(bridge_probe.call("has_pedestrian_stairs_collision"))
			and int(bridge_probe.call("get_pedestrian_stairs_collision_triangle_count")) == 3072
			and str(bridge_probe.get("model_path")) == "res://assets/world/futuristic_bridge_v5_v2.glb"
			and str(bridge_probe.get("stairs_mesh_name")) == "Upper_Spiral_Stairs"
		)
		bridge_probe.queue_free()
	if bridge_runtime_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: bridge V5 roadway/ramp or pedestrian-stair collision is missing or malformed")
		failed += 1

	# 14. Steering sensitivity must be configurable and persisted from Settings.
	var settings_scene := load("res://scenes/ui/settings_menu.tscn") as PackedScene
	var settings_ok := false
	if settings_scene != null:
		var settings_probe := settings_scene.instantiate()
		var sensitivity_slider := settings_probe.get_node_or_null("Margin/VBox/Grid/SteeringSensitivitySlider") as HSlider
		var sensitivity_label := settings_probe.get_node_or_null("Margin/VBox/Grid/LblSteeringSensitivity") as Label
		settings_ok = (
			sensitivity_slider != null
			and sensitivity_label != null
			and absf(sensitivity_slider.min_value - 0.5) < 0.001
			and absf(sensitivity_slider.max_value - 1.5) < 0.001
			and absf(sensitivity_slider.step - 0.05) < 0.001
		)
		settings_probe.free()
	if settings_ok:
		passed += 1
	else:
		push_error("SMOKE FAIL: steering sensitivity Settings slider or label is missing")
		failed += 1

	# 13. The driving HUD must expose the supplied steering-wheel texture.
	var driving_hud := load("res://scenes/ui/driving_hud.tscn") as PackedScene
	var steering_hud_ok := false
	if driving_hud != null:
		var hud_instance := driving_hud.instantiate()
		var wheel := hud_instance.get_node_or_null("SteeringWheel") as TextureRect
		var left_button := hud_instance.get_node_or_null("SteeringButtons/BtnSteerLeft") as Button
		var right_button := hud_instance.get_node_or_null("SteeringButtons/BtnSteerRight") as Button
		var mode_button := hud_instance.get_node_or_null("TopBar/BtnSteeringMode") as Button
		steering_hud_ok = (
			wheel != null
			and wheel.texture != null
			and wheel.get_script() == load("res://src/ui/steering_wheel_control.gd")
			and is_equal_approx(float(wheel.get("steering_lock_degrees")), 540.0)
			and left_button != null
			and right_button != null
			and mode_button != null
		)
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
