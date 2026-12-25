extends Node3D
## V5 bridge runtime repair: map asphalt markings along the roadway and build the
## live static collider from the exact imported lower-roadway mesh.

const STAIRS_SOURCE_SHA256 := "84a00ae8e1092eb5fb42fc90419133cf86c0cbd5cc6ad97211f601fa92c5ba56"
const STAIRS_VERTEX_COUNT := 2048
const STAIRS_TRIANGLE_COUNT := 3072

@export var model_path: String = "res://assets/world/futuristic_bridge_v5_v2.glb"
@export var roadway_mesh_name: String = "Lower_Roadway_Asphalt"
@export var collision_data_path: String = "res://assets/collision/futuristic_bridge_v5_roadway.json"
@export var stairs_mesh_name: String = "Upper_Spiral_Stairs"
@export var stairs_collision_data_path: String = "res://assets/collision/futuristic_bridge_v5_stairs.json"

var _bridge_model: Node3D
var _collision_created: bool = false
var _collision_triangle_count: int = 0
var _stairs_collision_created: bool = false
var _stairs_collision_triangle_count: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		_bridge_model = Node3D.new()
	else:
		var packed := load(model_path) as PackedScene
		if packed == null:
			push_error("DriveableBridgeV5: bridge GLB could not be loaded: %s" % model_path)
			return
		_bridge_model = packed.instantiate() as Node3D
		if _bridge_model == null:
			push_error("DriveableBridgeV5: imported bridge root must be Node3D.")
			return

	_bridge_model.name = "FuturisticBridgeV5_Visual"
	add_child(_bridge_model)
	if DisplayServer.get_name() != "headless":
		_repair_roadway_material_and_uv()
	_collision_created = _create_roadway_collision()
	_stairs_collision_created = _create_pedestrian_stairs_collision()
	if not _collision_created:
		push_error("DriveableBridgeV5: lower roadway collision could not be created.")
	if not _stairs_collision_created:
		push_error("DriveableBridgeV5: pedestrian stairs collision could not be created.")


func _repair_roadway_material_and_uv() -> void:
	var roadway := _bridge_model.find_child(roadway_mesh_name, true, false) as MeshInstance3D
	if roadway == null or roadway.mesh == null:
		push_error("DriveableBridgeV5: roadway mesh '%s' was not found." % roadway_mesh_name)
		return

	var source_mesh := roadway.mesh
	var repaired_mesh := ArrayMesh.new()
	for surface_index in range(source_mesh.get_surface_count()):
		var arrays := source_mesh.surface_get_arrays(surface_index)
		if arrays.is_empty():
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if vertices.is_empty():
			continue
		var corrected_uvs := PackedVector2Array()
		corrected_uvs.resize(vertices.size())
		for vertex_index in range(vertices.size()):
			var p: Vector3 = vertices[vertex_index]
			# The road length is local X (-166..166); its width is local Z (-6.8..6.8).
			# Repeating every 42 m preserves the dashed markings along the road.
			corrected_uvs[vertex_index] = Vector2((p.x + 166.0) / 42.0, (p.z + 6.8) / 13.6)
		arrays[Mesh.ARRAY_TEX_UV] = corrected_uvs
		repaired_mesh.add_surface_from_arrays(source_mesh.surface_get_primitive_type(surface_index), arrays)
		var source_material := source_mesh.surface_get_material(surface_index)
		if source_material is StandardMaterial3D:
			var asphalt := (source_material as StandardMaterial3D).duplicate() as StandardMaterial3D
			asphalt.metallic = 0.0
			asphalt.roughness = 0.82
			repaired_mesh.surface_set_material(repaired_mesh.get_surface_count() - 1, asphalt)
		elif source_material != null:
			repaired_mesh.surface_set_material(repaired_mesh.get_surface_count() - 1, source_material)
	if repaired_mesh.get_surface_count() > 0:
		roadway.mesh = repaired_mesh
	else:
		push_error("DriveableBridgeV5: asphalt UV surface arrays could not be rebuilt.")


func _create_roadway_collision() -> bool:
	if _bridge_model == null:
		return false
	var faces := PackedVector3Array()
	if DisplayServer.get_name() != "headless":
		var roadway := _bridge_model.find_child(roadway_mesh_name, true, false) as MeshInstance3D
		if roadway == null or roadway.mesh == null:
			push_error("DriveableBridgeV5: no imported roadway mesh for collision.")
			return false
		# Transform the true imported triangles into bridge-root space. This avoids
		# stale/external vertex data if the GLB mesh node transform changes.
		var road_to_bridge := _bridge_model.global_transform.affine_inverse() * roadway.global_transform
		var source_faces := roadway.mesh.get_faces()
		if source_faces.is_empty() or posmod(source_faces.size(), 3) != 0:
			push_error("DriveableBridgeV5: imported roadway triangle data is invalid.")
			return false
		faces.resize(source_faces.size())
		for i in range(source_faces.size()):
			faces[i] = road_to_bridge * source_faces[i]
	else:
		# Headless CI uses extracted collision data because dummy rendering cannot
		# expose imported GLB surfaces.
		if not FileAccess.file_exists(collision_data_path):
			push_error("DriveableBridgeV5: headless collision JSON missing: %s" % collision_data_path)
			return false
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(collision_data_path))
		if typeof(parsed) != TYPE_DICTIONARY:
			push_error("DriveableBridgeV5: collision JSON is invalid.")
			return false
		var data: Dictionary = parsed
		if int(data.get("version", 0)) != 1 or str(data.get("mesh", "")) != roadway_mesh_name:
			push_error("DriveableBridgeV5: collision JSON identifies the wrong mesh.")
			return false
		if str(data.get("source", "").trim_prefix("res://")) != model_path.trim_prefix("res://"):
			push_error("DriveableBridgeV5: collision JSON source does not match the GLB.")
			return false
		var vertices: Array = data.get("vertices", [])
		var indices: Array = data.get("indices", [])
		if vertices.is_empty() or indices.size() < 3 or posmod(indices.size(), 3) != 0:
			push_error("DriveableBridgeV5: collision triangles are empty or malformed.")
			return false
		faces.resize(indices.size())
		for i in range(indices.size()):
			var vi := int(indices[i])
			if vi < 0 or vi >= vertices.size():
				return false
			var v: Variant = vertices[vi]
			if typeof(v) != TYPE_ARRAY or v.size() < 3:
				return false
			faces[i] = Vector3(float(v[0]), float(v[1]), float(v[2]))

	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	if shape.get_faces().size() != faces.size():
		push_error("DriveableBridgeV5: collision face count mismatch.")
		return false
	var body := StaticBody3D.new()
	body.name = "DriveableRoadwayCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("surface_grip", 1.0)
	_bridge_model.add_child(body)
	var collision := CollisionShape3D.new()
	collision.name = "RoadwayCollisionShape"
	collision.shape = shape
	body.add_child(collision)
	_collision_triangle_count = int(faces.size() / 3)
	return _collision_triangle_count > 0


func has_driveable_collision() -> bool:
	return _collision_created


func get_collision_triangle_count() -> int:
	return _collision_triangle_count

func _create_pedestrian_stairs_collision() -> bool:
	if _bridge_model == null:
		return false
	var faces := PackedVector3Array()
	if DisplayServer.get_name() != "headless":
		var stairs := _bridge_model.find_child(stairs_mesh_name, true, false) as MeshInstance3D
		if stairs == null or stairs.mesh == null:
			push_error("DriveableBridgeV5: pedestrian stairs mesh '%s' was not found." % stairs_mesh_name)
			return false
		# Use only the authored spiral-stair submesh. The road/deck geometry and
		# the approved bridge transform are deliberately left untouched.
		var stairs_to_bridge := _bridge_model.global_transform.affine_inverse() * stairs.global_transform
		var source_faces := stairs.mesh.get_faces()
		if source_faces.size() != STAIRS_TRIANGLE_COUNT * 3:
			push_error("DriveableBridgeV5: pedestrian stairs triangle data is unexpected (%d)." % source_faces.size())
			return false
		faces.resize(source_faces.size())
		for i in range(source_faces.size()):
			faces[i] = stairs_to_bridge * source_faces[i]
	else:
		# CI extracts this exact GLB submesh before running the headless smoke test.
		if not FileAccess.file_exists(stairs_collision_data_path):
			push_error("DriveableBridgeV5: headless stairs collision JSON missing: %s" % stairs_collision_data_path)
			return false
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(stairs_collision_data_path))
		if typeof(parsed) != TYPE_DICTIONARY:
			push_error("DriveableBridgeV5: stairs collision JSON is invalid.")
			return false
		var data: Dictionary = parsed
		if int(data.get("version", 0)) != 1 or str(data.get("mesh", "")) != stairs_mesh_name:
			push_error("DriveableBridgeV5: stairs collision JSON identifies the wrong mesh.")
			return false
		if str(data.get("source", "").trim_prefix("res://")) != model_path.trim_prefix("res://"):
			push_error("DriveableBridgeV5: stairs collision JSON source does not match the GLB.")
			return false
		if str(data.get("source_sha256", "")) != STAIRS_SOURCE_SHA256:
			push_error("DriveableBridgeV5: stairs collision data was generated from a different GLB revision.")
			return false
		var vertices: Array = data.get("vertices", [])
		var indices: Array = data.get("indices", [])
		if (
			vertices.size() != STAIRS_VERTEX_COUNT
			or indices.size() != STAIRS_TRIANGLE_COUNT * 3
			or int(data.get("vertex_count", 0)) != STAIRS_VERTEX_COUNT
			or int(data.get("triangle_count", 0)) != STAIRS_TRIANGLE_COUNT
		):
			push_error("DriveableBridgeV5: stairs collision vertex/triangle counts are invalid.")
			return false
		faces.resize(indices.size())
		for i in range(indices.size()):
			var vi := int(indices[i])
			if vi < 0 or vi >= vertices.size():
				return false
			var v: Variant = vertices[vi]
			if typeof(v) != TYPE_ARRAY or v.size() < 3:
				return false
			faces[i] = Vector3(float(v[0]), float(v[1]), float(v[2]))

	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	if shape.get_faces().size() != faces.size():
		push_error("DriveableBridgeV5: pedestrian stairs collision face count mismatch.")
		return false
	var body := StaticBody3D.new()
	body.name = "PedestrianStairsCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("surface_grip", 1.0)
	_bridge_model.add_child(body)
	var collision := CollisionShape3D.new()
	collision.name = "PedestrianStairsCollisionShape"
	collision.shape = shape
	body.add_child(collision)
	_stairs_collision_triangle_count = int(faces.size() / 3)
	return _stairs_collision_triangle_count == STAIRS_TRIANGLE_COUNT


func has_pedestrian_stairs_collision() -> bool:
	return _stairs_collision_created


func get_pedestrian_stairs_collision_triangle_count() -> int:
	return _stairs_collision_triangle_count

