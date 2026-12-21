extends RefCounted
## Chunk-scoped procedural environment builder for the approved SPEED STORM world.

const LAKE_SHADER := "res://assets/shaders/lake_water.gdshader"
const WATERFALL_SHADER := "res://assets/shaders/waterfall_flow.gdshader"
const HALF := 125.0
const GRID := 32


func apply_to_chunk(chunk_id: String, root: Node3D) -> void:
	match chunk_id:
		"metro_center":
			_build_urban_connector(root)
		"metro_north", "metro_south":
			_build_city_axis(root)
		"metro_east":
			_build_city_crossroad(root)
		"metro_west":
			_build_mountain_connector(root)
		"coast_highway":
			_build_coast_highway(root)
		"coast_marina":
			_build_lake(root)
		"nature_connector":
			_build_nature_connector(root)
		"mountain_pass":
			_build_mountain_pass(root)
		"mountain_ridge":
			_build_ridge(root)
		"country_hills":
			_build_country_hills(root)


func _build_lake(root: Node3D) -> void:
	var old_water := root.get_node_or_null("OceanPlane")
	if old_water != null:
		old_water.queue_free()

	# The coastal road crosses the northern shoreline and remains clear of the lake.
	_add_drivable_strip(root, "CoastalLakeRoad", _make_linear_path(Vector2(-125.0, -110.0), Vector2(125.0, -110.0)), 13.5)
	_add_drivable_strip(root, "CoastalNorthAccess", _make_linear_path(Vector2(0.0, -125.0), Vector2(0.0, -110.0)), 13.5)

	var center := Vector3(76.0, 0.07, 0.0)
	var water_mat := _shader_material(LAKE_SHADER, {
		"deep_color": Color(0.015, 0.18, 0.27, 1.0),
		"shallow_color": Color(0.08, 0.48, 0.59, 1.0),
		"wave_strength": 0.12,
		"wave_scale": 0.075
	})
	_add_mesh(root, "HybridLakeWater", _radial_water_mesh(55.0, 96.0, 64, 1.0), water_mat, center)

	var shore_mat := StandardMaterial3D.new()
	shore_mat.albedo_color = Color(0.43, 0.49, 0.43, 1.0)
	shore_mat.roughness = 0.9
	_add_mesh(root, "NaturalShoreline", _shore_mesh(55.0, 96.0, 64, 5.5), shore_mat, center)
	_build_fountain(root, Vector3(76.0, 0.0, 0.0))


func _build_fountain(root: Node3D, origin: Vector3) -> void:
	var fountain := Node3D.new()
	fountain.name = "DancingFountain"
	fountain.position = origin
	root.add_child(fountain)

	var plinth := CylinderMesh.new()
	plinth.top_radius = 3.8
	plinth.bottom_radius = 4.3
	plinth.height = 0.65
	plinth.radial_segments = 32
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.34, 0.42, 0.47, 1.0)
	stone.metallic = 0.48
	stone.roughness = 0.36
	_add_mesh(fountain, "FountainPlinth", plinth, stone, Vector3(0, 0.34, 0))

	var core := CylinderMesh.new()
	core.top_radius = 0.62
	core.bottom_radius = 0.95
	core.height = 1.2
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.22, 0.55, 0.66, 1.0)
	metal.metallic = 0.72
	metal.roughness = 0.22
	_add_mesh(fountain, "FountainCore", core, metal, Vector3(0, 1.15, 0))

	var jet := GPUParticles3D.new()
	jet.name = "FountainJets"
	jet.amount = 96
	jet.lifetime = 1.35
	jet.explosiveness = 0.08
	jet.emitting = true
	jet.position.y = 1.8
	jet.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 12, 12))
	var jet_process := ParticleProcessMaterial.new()
	jet_process.direction = Vector3.UP
	jet_process.spread = 17.0
	jet_process.initial_velocity_min = 5.2
	jet_process.initial_velocity_max = 8.4
	jet_process.gravity = Vector3(0, -9.8, 0)
	jet_process.scale_min = 0.12
	jet_process.scale_max = 0.28
	jet_process.color = Color(0.42, 0.83, 0.94, 0.82)
	jet.process_material = jet_process
	var drop := SphereMesh.new()
	drop.radius = 0.16
	drop.height = 0.32
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.52, 0.88, 0.96, 0.82)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = drop_mat
	jet.draw_pass_1 = drop
	fountain.add_child(jet)

	var mist := GPUParticles3D.new()
	mist.name = "FountainMist"
	mist.amount = 42
	mist.lifetime = 1.8
	mist.emitting = true
	mist.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 6, 12))
	var mist_process := ParticleProcessMaterial.new()
	mist_process.direction = Vector3.UP
	mist_process.spread = 65.0
	mist_process.initial_velocity_min = 0.35
	mist_process.initial_velocity_max = 1.2
	mist_process.gravity = Vector3(0, -1.7, 0)
	mist_process.scale_min = 0.16
	mist_process.scale_max = 0.4
	mist_process.color = Color(0.68, 0.86, 0.9, 0.36)
	mist.process_material = mist_process
	var mist_mesh := SphereMesh.new()
	mist_mesh.radius = 0.24
	mist_mesh.height = 0.48
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_color = Color(0.78, 0.9, 0.94, 0.35)
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mesh.material = mist_mat
	mist.draw_pass_1 = mist_mesh
	fountain.add_child(mist)


func _build_mountain_pass(root: Node3D) -> void:
	var path := _make_winding_path(27.0)
	var old_road := root.get_node_or_null("MainRoad")
	if old_road != null:
		old_road.queue_free()
	_add_drivable_strip(root, "MountainWindingRoad", path, 13.5)
	# A short branch joins the winding road to the ridge road at the northern chunk edge.
	_add_drivable_strip(root, "MountainRidgeAccess", _make_linear_path(Vector2(0.0, -125.0), Vector2(0.0, 0.0)), 13.5)
	_add_heightfield(root, "MountainPassTerrain", "pass", path)


func _build_ridge(root: Node3D) -> void:
	for placeholder in ["Prop_0", "Prop_1", "MainRoad", "CrossRoad"]:
		var old_node := root.get_node_or_null(placeholder)
		if old_node != null:
			old_node.queue_free()
	_add_drivable_strip(root, "RidgeNorthSouthRoad", _make_linear_path(Vector2(0.0, -125.0), Vector2(0.0, 125.0)), 13.5)
	_add_drivable_strip(root, "RidgeEastWestRoad", _make_linear_path(Vector2(-125.0, 0.0), Vector2(125.0, 0.0)), 13.5)
	_add_heightfield(root, "NaturalMountainRidge", "ridge", PackedVector3Array())
	_build_waterfall(root)


func _build_country_hills(root: Node3D) -> void:
	var path := _make_bezier_path(
		Vector2(-125.0, -110.0),
		Vector2(-65.0, -110.0),
		Vector2(0.0, -95.0),
		Vector2(0.0, -125.0)
	)
	var old_road := root.get_node_or_null("MainRoad")
	if old_road != null:
		old_road.queue_free()
	_add_drivable_strip(root, "CountrysideCurvedRoad", path, 13.5)
	_add_heightfield(root, "RollingCountrysideTerrain", "country", path)


func _build_urban_connector(root: Node3D) -> void:
	_add_drivable_strip(root, "UrbanWestLoopRoad", _make_linear_path(Vector2(-125.0, 0.0), Vector2(125.0, 0.0)), 13.5)
	_add_drivable_strip(root, "UrbanNorthSouthRoad", _make_linear_path(Vector2(0.0, -125.0), Vector2(0.0, 125.0)), 13.5)


func _build_city_axis(root: Node3D) -> void:
	_add_drivable_strip(root, "UrbanNorthSouthRoad", _make_linear_path(Vector2(0.0, -125.0), Vector2(0.0, 125.0)), 13.5)


func _build_city_crossroad(root: Node3D) -> void:
	_build_city_axis(root)
	_add_drivable_strip(root, "UrbanEastWestRoad", _make_linear_path(Vector2(-125.0, 0.0), Vector2(125.0, 0.0)), 13.5)


func _build_mountain_connector(root: Node3D) -> void:
	_add_drivable_strip(root, "MetroToMountainRoad", _make_linear_path(Vector2(-125.0, 0.0), Vector2(125.0, 0.0)), 13.5)


func _build_coast_highway(root: Node3D) -> void:
	var old_road := root.get_node_or_null("MainRoad")
	if old_road != null:
		old_road.queue_free()
	_add_drivable_strip(root, "CoastNorthSouthRoad", _make_linear_path(Vector2(0.0, -125.0), Vector2(0.0, 125.0)), 13.5)
	_add_drivable_strip(root, "CoastToMarinaConnector", _make_linear_path(Vector2(-125.0, -110.0), Vector2(125.0, -110.0)), 13.5)


func _build_nature_connector(root: Node3D) -> void:
	_add_drivable_strip(root, "NatureNorthSouthRoad", _make_linear_path(Vector2(0.0, -125.0), Vector2(0.0, 125.0)), 13.5)
	_add_drivable_strip(root, "NatureVillageRoad", _make_linear_path(Vector2(-125.0, 0.0), Vector2(125.0, 0.0)), 13.5)


func _make_linear_path(start: Vector2, finish: Vector2) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(17):
		var t := float(i) / 16.0
		var point := start.lerp(finish, t)
		points.append(Vector3(point.x, 0.07, point.y))
	return points


func _make_bezier_path(start: Vector2, control_a: Vector2, control_b: Vector2, finish: Vector2) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(33):
		var t := float(i) / 32.0
		var u := 1.0 - t
		var point := start * (u * u * u) + control_a * (3.0 * u * u * t) + control_b * (3.0 * u * t * t) + finish * (t * t * t)
		points.append(Vector3(point.x, 0.07, point.y))
	return points


func _make_winding_path(amplitude: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(33):
		var t := float(i) / 32.0
		points.append(Vector3(lerpf(-HALF, HALF, t), 0.07, sin(t * TAU) * amplitude))
	return points


func _add_drivable_strip(root: Node3D, node_name: String, points: PackedVector3Array, width: float) -> void:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(points.size()):
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 1, points.size() - 1)]
		var tangent := (after - before).normalized()
		var side := Vector3(-tangent.z, 0, tangent.x).normalized() * width * 0.5
		vertices.append(points[i] - side + Vector3.UP * 0.035)
		vertices.append(points[i] + side + Vector3.UP * 0.035)
	for i in range(points.size() - 1):
		var base := i * 2
		indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
	var road_mesh := _make_mesh(vertices, indices)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.105, 0.115, 0.125, 1.0)
	road_mat.roughness = 0.86
	_add_static_mesh(root, node_name, road_mesh, road_mat)


func _add_heightfield(root: Node3D, node_name: String, mode: String, road_points: PackedVector3Array) -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var step := (HALF * 2.0) / float(GRID)
	var grass := Color(0.19, 0.31, 0.18, 1.0)
	var stone := Color(0.39, 0.36, 0.31, 1.0)
	for z_index in range(GRID + 1):
		var z := -HALF + float(z_index) * step
		for x_index in range(GRID + 1):
			var x := -HALF + float(x_index) * step
			var h := maxf(_height_at(x, z, mode, road_points), 0.0)
			vertices.append(Vector3(x, h, z))
			colors.append(grass.lerp(stone, clampf(h / 34.0, 0.0, 0.82)))
	for z_index in range(GRID):
		for x_index in range(GRID):
			var a := z_index * (GRID + 1) + x_index
			var b := a + 1
			var c := a + GRID + 1
			var d := c + 1
			indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var mesh := _make_mesh(vertices, indices, colors)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.96
	_add_static_mesh(root, node_name, mesh, mat)


func _height_at(x: float, z: float, mode: String, path: PackedVector3Array) -> float:
	if mode == "ridge":
		var corridor := minf(absf(x), absf(z))
		var mask := _smooth_mask(corridor, 12.0, 38.0)
		var peak_a := 31.0 * exp(-pow((x + 73.0) / 47.0, 2.0) - pow((z + 73.0) / 56.0, 2.0))
		var peak_b := 23.0 * exp(-pow((x - 77.0) / 54.0, 2.0) - pow((z - 70.0) / 45.0, 2.0))
		var shoulder := 8.0 * exp(-pow((absf(x) - 68.0) / 60.0, 2.0) - pow((absf(z) - 60.0) / 65.0, 2.0))
		return (peak_a + peak_b + shoulder) * mask
	var road_distance := _distance_to_path(x, z, path)
	var mask := _smooth_mask(road_distance, 11.0, 34.0)
	if mode == "pass":
		var peak_one := 34.0 * exp(-pow((x + 73.0) / 55.0, 2.0) - pow((z - 77.0) / 48.0, 2.0))
		var peak_two := 27.0 * exp(-pow((x - 72.0) / 52.0, 2.0) - pow((z + 72.0) / 50.0, 2.0))
		var ridgeline := maxf(absf(z) - 18.0, 0.0) * 0.07
		return (peak_one + peak_two + ridgeline) * mask
	var rolling := 3.0 + 4.0 * (0.5 + 0.5 * sin(x * 0.035) * cos(z * 0.028))
	var mound := 4.5 * exp(-pow((x + 70.0) / 66.0, 2.0) - pow((z - 74.0) / 58.0, 2.0))
	return maxf(rolling + mound - 3.0, 0.0) * mask


func _distance_to_path(x: float, z: float, path: PackedVector3Array) -> float:
	var nearest := 9999.0
	for point in path:
		nearest = minf(nearest, Vector2(x - point.x, z - point.z).length())
	return nearest


func _smooth_mask(distance: float, inner: float, outer: float) -> float:
	var t := clampf((distance - inner) / maxf(outer - inner, 0.001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _build_waterfall(root: Node3D) -> void:
	var fall := QuadMesh.new()
	fall.size = Vector2(21.0, 27.0)
	var fall_mat := _shader_material(WATERFALL_SHADER, {
		"flow_color": Color(0.3, 0.72, 0.88, 0.88),
		"flow_speed": 1.25
	})
	_add_mesh(root, "MountainWaterfall", fall, fall_mat, Vector3(-73.0, 14.0, -85.0))

	var pool_mat := _shader_material(LAKE_SHADER, {
		"deep_color": Color(0.015, 0.2, 0.3, 1.0),
		"shallow_color": Color(0.1, 0.52, 0.66, 1.0),
		"wave_strength": 0.08,
		"wave_scale": 0.11
	})
	_add_mesh(root, "WaterfallPool", _radial_water_mesh(18.0, 10.0, 40, 0.65), pool_mat, Vector3(-73.0, 0.08, -78.0))

	var spray := GPUParticles3D.new()
	spray.name = "WaterfallSpray"
	spray.amount = 72
	spray.lifetime = 1.1
	spray.emitting = true
	spray.position = Vector3(-73.0, 2.0, -78.0)
	spray.visibility_aabb = AABB(Vector3(-14, -4, -14), Vector3(28, 12, 28))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 80.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 2.2
	process.gravity = Vector3(0, -2.2, 0)
	process.scale_min = 0.12
	process.scale_max = 0.32
	process.color = Color(0.72, 0.89, 0.94, 0.6)
	spray.process_material = process
	var droplet := SphereMesh.new()
	droplet.radius = 0.18
	droplet.height = 0.36
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.68, 0.88, 0.95, 0.6)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	droplet.material = drop_mat
	spray.draw_pass_1 = droplet
	root.add_child(spray)


func _radial_water_mesh(radius_x: float, radius_z: float, segments: int, scale: float) -> ArrayMesh:
	var vertices := PackedVector3Array([Vector3.ZERO])
	var indices := PackedInt32Array()
	for i in range(segments):
		var angle := TAU * float(i) / float(segments)
		var wobble := 1.0 + 0.075 * sin(angle * 3.0 + 0.4) + 0.035 * cos(angle * 5.0 - 0.2)
		vertices.append(Vector3(cos(angle) * radius_x * wobble * scale, 0, sin(angle) * radius_z * wobble * scale))
	for i in range(segments):
		var next := (i + 1) % segments
		indices.append_array(PackedInt32Array([0, next + 1, i + 1]))
	return _make_mesh(vertices, indices)


func _shore_mesh(radius_x: float, radius_z: float, segments: int, width: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(segments):
		var angle := TAU * float(i) / float(segments)
		var wobble := 1.0 + 0.075 * sin(angle * 3.0 + 0.4) + 0.035 * cos(angle * 5.0 - 0.2)
		vertices.append(Vector3(cos(angle) * radius_x * wobble, 0, sin(angle) * radius_z * wobble))
		vertices.append(Vector3(cos(angle) * (radius_x * wobble + width), 0, sin(angle) * (radius_z * wobble + width)))
	for i in range(segments):
		var base := i * 2
		var next := ((i + 1) % segments) * 2
		indices.append_array(PackedInt32Array([base, next, base + 1, base + 1, next, next + 1]))
	return _make_mesh(vertices, indices)


func _make_mesh(vertices: PackedVector3Array, indices: PackedInt32Array, colors: PackedColorArray = PackedColorArray()) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i in range(normals.size()):
		normals[i] = Vector3.ZERO
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var n := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in range(normals.size()):
		normals[i] = normals[i].normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if colors.size() == vertices.size():
		arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_static_mesh(root: Node3D, node_name: String, mesh: ArrayMesh, material: Material) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	root.add_child(body)


func _add_mesh(root: Node3D, node_name: String, mesh: Mesh, material: Material, position: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	root.add_child(instance)


func _shader_material(path: String, parameters: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var shader := load(path) as Shader
	if shader != null:
		material.shader = shader
	for key in parameters:
		material.set_shader_parameter(str(key), parameters[key])
	return material
