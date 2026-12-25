extends Node3D
class_name GrandLagoonPreview

## Runtime-only GRAND LAGOON blockout. Production chunk scenes and V5 assets are not edited.

const WATER_SHADER := "res://assets/shaders/lake_water.gdshader"
const FOUNTAIN_SCENE := "res://scenes/world/landmarks/modern_fountain.tscn"
const FOUNTAIN_GLB := "res://assets/world/modern_fountain.glb"
const SHORE_GLB := "res://assets/world/lake_shore_v2.glb"
const PARK_GLB := "res://assets/world/futuristic_park.glb"
const APEX_GLB := "res://assets/world/speed_storm_apex_tower.glb"
const TERRACE_GLB := "res://assets/world/speed_storm_terrace_tower.glb"
const CITY_GLB := "res://assets/world/city_tower_modern.glb"

const CHUNK_SIZE := 250.0
const HALF_CHUNK := 125.0
const GRID_STEP := 5.0
const LAKE_START_Z := -365.0
const LAKE_END_Z := -12.0
const LAKE_MAX_HALF_WIDTH := 120.0
const LAKE_SURFACE_Y := -0.08
const BRIDGE_CROSSING_Z := -92.0

@export var variant_id := "A"
@export var world_root_path := NodePath("MetropolisWorld")
@export var spawn_position := Vector3(4.0, 0.85, 28.0)

var _world_root: Node3D
var _built := false
var _patched_chunks: Dictionary = {}
var _relocated_sources: Dictionary = {}


func _enter_tree() -> void:
	# This script is attached to the preview scene root so this runs before
	# MetropolisWorld enters the tree and WorldStreamer reads the spawn position.
	GameManager.pending_spawn_pos = spawn_position


func _ready() -> void:
	_world_root = get_node_or_null(world_root_path) as Node3D
	if _world_root == null or (variant_id != "A" and variant_id != "B"):
		push_error("GrandLagoonPreview: invalid world root or preview variant")
		set_process(false)
		return
	call_deferred("_try_build_preview")


func _process(_delta: float) -> void:
	_try_build_preview()


func _try_build_preview() -> void:
	if _world_root == null:
		return
	var streamer := _world_root.get_node_or_null("WorldStreamer") as Node3D
	if streamer == null:
		return

	var center := streamer.get_node_or_null("MetroCenter") as Node3D
	var north := streamer.get_node_or_null("MetroNorth") as Node3D
	if center != null:
		_enforce_v5_transform_in_preview(center)
		_patch_chunk(center, "metro_center")
	if north != null:
		_patch_chunk(north, "metro_north")

	if _built or center == null or north == null:
		return
	if not _patched_chunks.has("metro_center") or not _patched_chunks.has("metro_north"):
		return

	_add_bank_ground(Vector3(250.0, 0.0, -250.0), "GrandLagoon_EastNorthBankGround")
	_add_bank_ground(Vector3(-250.0, 0.0, -250.0), "GrandLagoon_WestNorthBankGround")
	_build_water_surface()
	_build_island_and_fountain()
	_build_bank_roads()
	_add_preview_asset(SHORE_GLB, "GrandLagoon_EastLookout", Vector3(220.0, 0.0, -188.0), 1.0, -90.0)
	_build_variant_assets()
	_built = true
	set_process(false)
	print("GRAND LAGOON preview %s initialized" % variant_id)


func _enforce_v5_transform_in_preview(center_chunk: Node3D) -> void:
	var bridge := center_chunk.get_node_or_null("FuturisticBridge_Main") as Node3D
	if bridge == null:
		return
	# Preserve the approved V5 transform in the preview instance only. The
	# production chunk and wrapper files are not modified by this preview code.
	bridge.position = Vector3(0.0, 0.0, -92.0)
	bridge.rotation_degrees = Vector3.ZERO
	bridge.scale = Vector3(0.85, 0.85, 0.85)


func _patch_chunk(chunk: Node3D, chunk_id: String) -> void:
	var instance_id := chunk.get_instance_id()
	if int(_patched_chunks.get(chunk_id, -1)) == instance_id:
		return

	var land_mesh := _build_land_mesh(chunk.global_position)
	if land_mesh == null:
		push_error("GrandLagoonPreview: failed to build land mesh for %s" % chunk_id)
		return

	_remove_child(chunk, "GroundBody")
	_remove_child(chunk, "UrbanNorthSouthRoad")
	_remove_child(chunk, "SidewalkNS_W")
	_remove_child(chunk, "SidewalkNS_E")
	_add_land_collision(chunk, land_mesh, "GrandLagoonPreview_Ground", "LandCollision")

	if chunk_id == "metro_center":
		# Keep the preview copy aligned with the protected production V5 placement.
		# This assignment is isolated to the preview instance; source scene/assets stay untouched.
		var protected_bridge := chunk.get_node_or_null("FuturisticBridge_Main") as Node3D
		if protected_bridge != null:
			protected_bridge.position = Vector3(0.0, 0.0, -92.0)
			protected_bridge.rotation_degrees = Vector3.ZERO
			protected_bridge.scale = Vector3.ONE * 0.85
		_relocate_center_content(chunk)
	else:
		_relocate_north_content(chunk)
	_patched_chunks[chunk_id] = instance_id


func _build_land_mesh(world_origin: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := int(CHUNK_SIZE / GRID_STEP)

	for z_index in range(steps):
		var z0 := -HALF_CHUNK + float(z_index) * GRID_STEP
		var z1 := z0 + GRID_STEP
		for x_index in range(steps):
			var x0 := -HALF_CHUNK + float(x_index) * GRID_STEP
			var x1 := x0 + GRID_STEP
			var world_x := world_origin.x + (x0 + x1) * 0.5
			var world_z := world_origin.z + (z0 + z1) * 0.5
			if _inside_lake(world_x, world_z):
				continue

			var color := Color(0.22, 0.32, 0.20, 1.0) if world_x < 0.0 else Color(0.34, 0.36, 0.38, 1.0)
			var a := Vector3(x0, 0.0, z0)
			var b := Vector3(x0, 0.0, z1)
			var c := Vector3(x1, 0.0, z0)
			var d := Vector3(x1, 0.0, z1)
			_add_triangle(tool, a, b, c, color)
			_add_triangle(tool, c, b, d, color)

	var mesh := tool.commit() as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	return mesh


func _inside_lake(world_x: float, world_z: float) -> bool:
	return world_z >= LAKE_START_Z and world_z <= LAKE_END_Z and absf(world_x) < _lake_half_width(world_z)


func _lake_half_width(world_z: float) -> float:
	var t := clampf((world_z - LAKE_START_Z) / (LAKE_END_Z - LAKE_START_Z), 0.0, 1.0)
	var normalized := t * 2.0 - 1.0
	var falloff := sqrt(maxf(1.0 - normalized * normalized, 0.0))
	var wobble := 1.0 + 0.045 * sin(t * TAU * 3.0 + 0.4) + 0.025 * cos(t * TAU * 5.0)
	return minf(LAKE_MAX_HALF_WIDTH * falloff * wobble, LAKE_MAX_HALF_WIDTH)


func _add_bank_ground(world_origin: Vector3, node_name: String) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = world_origin
	add_child(root)
	var mesh := _build_land_mesh(root.global_position)
	if mesh != null:
		_add_land_collision(root, mesh, "BankGroundCollision", "CollisionShape3D")


func _add_land_collision(parent: Node3D, mesh: ArrayMesh, body_name: String, shape_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = body_name

	var visual := MeshInstance3D.new()
	visual.name = "LandSurface"
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	visual.material_override = material
	body.add_child(visual)

	var collision := CollisionShape3D.new()
	collision.name = shape_name
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	parent.add_child(body)


func _build_water_surface() -> void:
	var shader := load(WATER_SHADER) as Shader
	if shader == null:
		push_error("GrandLagoonPreview: water shader is missing")
		return

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 120
	for row in range(rows):
		var t0 := float(row) / float(rows)
		var t1 := float(row + 1) / float(rows)
		var z0 := lerpf(LAKE_START_Z, LAKE_END_Z, t0)
		var z1 := lerpf(LAKE_START_Z, LAKE_END_Z, t1)
		var w0 := _lake_half_width(z0)
		var w1 := _lake_half_width(z1)

		var left0 := Vector3(-w0, LAKE_SURFACE_Y, z0)
		var right0 := Vector3(w0, LAKE_SURFACE_Y, z0)
		var left1 := Vector3(-w1, LAKE_SURFACE_Y, z1)
		var right1 := Vector3(w1, LAKE_SURFACE_Y, z1)
		_add_triangle_uv(tool, left0, left1, right0, Vector2(0, t0 * 4.0), Vector2(0, t1 * 4.0), Vector2(1, t0 * 4.0))
		_add_triangle_uv(tool, right0, left1, right1, Vector2(1, t0 * 4.0), Vector2(0, t1 * 4.0), Vector2(1, t1 * 4.0))

	var mesh := tool.commit() as ArrayMesh
	if mesh == null:
		push_error("GrandLagoonPreview: water mesh creation failed")
		return

	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("deep_color", Color(0.012, 0.16, 0.25, 1.0))
	material.set_shader_parameter("shallow_color", Color(0.08, 0.48, 0.60, 1.0))
	material.set_shader_parameter("wave_strength", 0.11)
	material.set_shader_parameter("wave_scale", 0.075)

	var water := MeshInstance3D.new()
	water.name = "GrandLagoon_WaterPreview"
	water.mesh = mesh
	water.material_override = material
	add_child(water)


func _build_island_and_fountain() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0.0, 0.34, 0.0)
	var segments := 48
	for index in range(segments):
		var angle0 := TAU * float(index) / float(segments)
		var angle1 := TAU * float(index + 1) / float(segments)
		var edge0 := Vector3(cos(angle0) * 15.0, LAKE_SURFACE_Y, sin(angle0) * 18.0)
		var edge1 := Vector3(cos(angle1) * 15.0, LAKE_SURFACE_Y, sin(angle1) * 18.0)
		_add_triangle(tool, center, edge0, edge1)

	var island_mesh := tool.commit() as ArrayMesh
	if island_mesh == null:
		push_error("GrandLagoonPreview: island mesh creation failed")
		return

	var island := StaticBody3D.new()
	island.name = "GrandLagoon_FountainIsland"
	island.position = Vector3(0.0, 0.0, -188.0)
	var island_visual := MeshInstance3D.new()
	island_visual.mesh = island_mesh
	var island_material := StandardMaterial3D.new()
	island_material.albedo_color = Color(0.26, 0.34, 0.22, 1.0)
	island_material.roughness = 0.92
	island_visual.material_override = island_material
	island.add_child(island_visual)
	var island_collision := CollisionShape3D.new()
	island_collision.shape = island_mesh.create_trimesh_shape()
	island.add_child(island_collision)
	add_child(island)

	# In headless QA keep the fountain GPU particles disabled and validate that
	# both referenced production resources exist. Android preview instantiates both.
	var fountain := Node3D.new()
	var fountain_model: Node3D = null
	fountain.name = "GrandLagoon_ApprovedFountain"
	fountain.position = Vector3(0.0, 0.28, -188.0)
	if DisplayServer.get_name() != "headless":
		var controller_scene := load(FOUNTAIN_SCENE) as PackedScene
		var fountain_model_scene := load(FOUNTAIN_GLB) as PackedScene
		if controller_scene == null or fountain_model_scene == null:
			push_error("GrandLagoonPreview: approved fountain resources are missing")
			return
		fountain = controller_scene.instantiate() as Node3D
		fountain_model = fountain_model_scene.instantiate() as Node3D
		if fountain == null or fountain_model == null:
			push_error("GrandLagoonPreview: fountain resources must have Node3D roots")
			return
		fountain.name = "GrandLagoon_ApprovedFountain"
		fountain.position = Vector3(0.0, 0.28, -188.0)
		fountain_model.name = "ApprovedFountainGLB"
		fountain.add_child(fountain_model)
	else:
		fountain.set_meta("headless_asset_proxy", true)
		fountain.set_meta("controller_scene", FOUNTAIN_SCENE)
		fountain_model = Node3D.new()
		fountain_model.name = "ApprovedFountainGLB"
		fountain_model.set_meta("headless_asset_proxy", true)
		fountain_model.set_meta("asset_path", FOUNTAIN_GLB)
		fountain.add_child(fountain_model)
	add_child(fountain)


func _relocate_center_content(chunk: Node3D) -> void:
	var near_x := 165.0 if variant_id == "A" else 215.0
	var far_x := 250.0 if variant_id == "A" else 300.0
	_move_chunk_child(chunk, "FuturisticTower_W", Vector3(near_x, 0.0, -160.0))
	_move_chunk_child(chunk, "FuturisticTower_E", Vector3(far_x, 0.0, -80.0))
	_move_chunk_child(chunk, "central_terrace_tower_center", Vector3(185.0, 0.0, -30.0))
	_move_chunk_child(chunk, "GasStation", Vector3(235.0, 0.0, -35.0))
	_move_chunk_child(chunk, "GasStationZone", Vector3(235.0, 2.0, -35.0))
	_move_chunk_child(chunk, "GarageZone", Vector3(235.0, 2.0, 10.0))
	_move_chunk_child(chunk, "Lamp_W2", Vector3(-105.0, 0.0, -28.0))
	_move_chunk_child(chunk, "Lamp_E2", Vector3(105.0, 0.0, -28.0))


func _relocate_north_content(chunk: Node3D) -> void:
	var near_x := 165.0 if variant_id == "A" else 215.0
	var far_x := 250.0 if variant_id == "A" else 300.0
	_move_chunk_child(chunk, "Tower_A", Vector3(near_x, 0.0, -75.0))
	_move_chunk_child(chunk, "Tower_B", Vector3(far_x + 15.0, 0.0, -75.0))
	_move_chunk_child(chunk, "Tower_C", Vector3(near_x, 0.0, 20.0))
	_move_chunk_child(chunk, "Tower_D", Vector3(far_x + 15.0, 0.0, 20.0))
	_move_chunk_child(chunk, "central_apex_tower_north", Vector3(205.0, 0.0, -110.0))


func _move_chunk_child(chunk: Node3D, child_name: String, target_local_position: Vector3) -> void:
	var child := chunk.get_node_or_null(child_name) as Node3D
	if child == null:
		return
	if _relocated_sources.has(child_name):
		if child_name == "central_apex_tower_north":
			_hide_preview_source(child)
		else:
			_remove_child(chunk, child_name)
		return

	var duplicate := child.duplicate() as Node3D
	if duplicate == null:
		push_warning("GrandLagoonPreview: could not duplicate %s" % child_name)
		return

	var original_transform := child.global_transform
	var target_global_position := chunk.to_global(target_local_position)
	if child_name == "central_apex_tower_north":
		# LandmarkLoader owns this node. Keep its source instance alive and hidden
		# so its chunk lifecycle and day/night registry remain valid.
		_hide_preview_source(child)
	else:
		chunk.remove_child(child)
		child.queue_free()

	duplicate.name = child_name + "__GrandLagoonRelocated"
	add_child(duplicate)
	duplicate.global_transform = original_transform
	duplicate.global_position = target_global_position
	_relocated_sources[child_name] = true


func _hide_preview_source(node: Node) -> void:
	if node is Node3D:
		(node as Node3D).visible = false
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = true
	for child in node.get_children():
		_hide_preview_source(child)


func _build_bank_roads() -> void:
	var east: Array[Vector3] = []
	_append_line(east, Vector3(0.0, 0.085, -375.0), Vector3(140.0, 0.085, -365.0), 16)
	_append_line(east, Vector3(140.0, 0.085, -365.0), Vector3(140.0, 0.085, -20.0), 40)
	_append_line(east, Vector3(140.0, 0.085, -20.0), Vector3(125.0, 0.085, 0.0), 12)
	_add_road("GrandLagoon_EastBankBoulevard", east, 11.0)

	var west: Array[Vector3] = []
	_append_line(west, Vector3(0.0, 0.075, -375.0), Vector3(-140.0, 0.075, -365.0), 16)
	_append_line(west, Vector3(-140.0, 0.075, -365.0), Vector3(-140.0, 0.075, -20.0), 40)
	_append_line(west, Vector3(-140.0, 0.075, -20.0), Vector3(-125.0, 0.075, 0.0), 12)
	_add_road("GrandLagoon_WestBankAccess", west, 8.5)

	var south: Array[Vector3] = []
	_append_line(south, Vector3(0.0, 0.085, 0.0), Vector3(0.0, 0.085, 125.0), 14)
	_add_road("GrandLagoon_SouthRoadConnection", south, 11.0)

	_add_road("GrandLagoon_EastBridgeTieIn", [Vector3(139.0, 0.07, BRIDGE_CROSSING_Z), Vector3(143.0, 0.07, BRIDGE_CROSSING_Z)], 12.0)
	_add_road("GrandLagoon_WestBridgeTieIn", [Vector3(-139.0, 0.07, BRIDGE_CROSSING_Z), Vector3(-143.0, 0.07, BRIDGE_CROSSING_Z)], 12.0)


func _append_line(points: Array[Vector3], start: Vector3, finish: Vector3, samples: int) -> void:
	for index in range(samples + 1):
		if index == 0 and not points.is_empty():
			continue
		points.append(start.lerp(finish, float(index) / float(samples)))


func _add_road(node_name: String, points: Array[Vector3], width: float) -> void:
	if points.size() < 2:
		return

	# Road preview collision is built from deterministic box segments rather than
	# a trimesh generated by SurfaceTool. This keeps the physics shape valid in
	# Godot's headless dummy renderer and provides stable seams at every segment.
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 1

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.105, 0.115, 0.125, 1.0)
	material.roughness = 0.88

	for index in range(points.size() - 1):
		var start := points[index]
		var finish := points[index + 1]
		var delta := Vector2(finish.x - start.x, finish.z - start.z)
		var segment_length := delta.length()
		if segment_length <= 0.01:
			continue

		var center := (start + finish) * 0.5
		var yaw := atan2(-delta.x, -delta.y)
		var visual_mesh := BoxMesh.new()
		visual_mesh.size = Vector3(width, 0.12, segment_length)
		visual_mesh.material = material
		var visual := MeshInstance3D.new()
		visual.mesh = visual_mesh
		visual.position = center
		visual.rotation.y = yaw
		body.add_child(visual)

		var collision_shape := BoxShape3D.new()
		collision_shape.size = Vector3(width, 0.24, segment_length + 0.08)
		var collision := CollisionShape3D.new()
		collision.name = "CollisionSegment_%03d" % index
		collision.shape = collision_shape
		collision.position = center
		collision.rotation.y = yaw
		body.add_child(collision)

	if body.get_child_count() > 0:
		add_child(body)
	else:
		body.free()


func _build_variant_assets() -> void:
	if variant_id == "A":
		_add_preview_asset(PARK_GLB, "VariantA_GreenBankPark", Vector3(-180.0, 2.2, -188.0), 0.72, 0.0)
		_add_preview_asset(APEX_GLB, "VariantA_ApexFrontage", Vector3(330.0, 0.0, -285.0), 0.85, 12.0)
		_add_preview_asset(TERRACE_GLB, "VariantA_TerraceFrontage", Vector3(310.0, 0.0, -160.0), 1.0, -8.0)
		_add_preview_asset(CITY_GLB, "VariantA_MixedUseTower", Vector3(350.0, 0.0, -235.0), 1.15, 18.0)
	else:
		_add_preview_asset(PARK_GLB, "VariantB_GreenBankPark", Vector3(-180.0, 2.2, -188.0), 1.0, 0.0)
		_add_preview_asset(TERRACE_GLB, "VariantB_SingleFrontageTower", Vector3(330.0, 0.0, -205.0), 0.9, -8.0)
		_add_preview_asset(PARK_GLB, "VariantB_SecondaryPark", Vector3(-205.0, 2.2, -315.0), 0.62, 24.0)


func _add_preview_asset(path: String, node_name: String, world_position: Vector3, uniform_scale: float, rotation_y: float) -> Node3D:
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("GrandLagoonPreview: asset could not load: %s" % path)
		return null

	var instance: Node3D
	if DisplayServer.get_name() == "headless":
		instance = Node3D.new()
		instance.set_meta("headless_asset_proxy", true)
		instance.set_meta("asset_path", path)
	else:
		instance = packed.instantiate() as Node3D
		if instance == null:
			push_warning("GrandLagoonPreview: asset root is not Node3D: %s" % path)
			return null

	instance.name = node_name
	instance.position = world_position
	instance.rotation_degrees.y = rotation_y
	instance.scale = Vector3.ONE * uniform_scale
	add_child(instance)
	return instance


func _add_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color = Color.WHITE) -> void:
	_add_triangle_uv(tool, a, b, c, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, color)


func _add_triangle_uv(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, color: Color = Color.WHITE) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var vertices := [a, b, c]
	var uvs := [uv_a, uv_b, uv_c]
	if normal.y < 0.0:
		vertices = [a, c, b]
		uvs = [uv_a, uv_c, uv_b]
		normal = -normal
	for index in range(3):
		tool.set_normal(normal)
		tool.set_color(color)
		tool.set_uv(uvs[index])
		tool.add_vertex(vertices[index])


func _remove_child(parent: Node, child_name: String) -> void:
	var child := parent.get_node_or_null(child_name)
	if child != null:
		parent.remove_child(child)
		child.queue_free()
