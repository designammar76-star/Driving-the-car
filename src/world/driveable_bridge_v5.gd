extends Node3D
## Asset-backed long bridge. Only the authored lower asphalt roadway is collidable.
## The elevated garden/upper deck remains visual architecture and is never a car collider.
## Headless QA builds the exact triangle collision data without instantiating render meshes.

@export var model_path: String = "res://assets/world/futuristic_bridge_v5_v2.glb"
@export var roadway_mesh_name: String = "Lower_Roadway_Asphalt"
@export var collision_data_path: String = "res://assets/collision/futuristic_bridge_v5_roadway.json"

var _bridge_model: Node3D
var _collision_created: bool = false
var _collision_debug_state: String = "not_started"


func _ready() -> void:
	# The headless QA runner must not load/instantiate imported render meshes:
	# the dummy renderer emits mesh_get_surface_count errors for some GLBs.
	if DisplayServer.get_name() == "headless":
		_bridge_model = Node3D.new()
		_bridge_model.name = "HeadlessBridgeCollisionRoot"
		_collision_debug_state = "headless_root_created"
	else:
		var packed := load(model_path) as PackedScene
		if packed == null:
			_collision_debug_state = "visual_glb_load_failed"
			push_error("DriveableBridgeV5: bridge GLB could not be imported as a PackedScene: %s" % model_path)
			return
		_bridge_model = packed.instantiate() as Node3D
		if _bridge_model == null:
			_collision_debug_state = "visual_root_instantiate_failed"
			push_error("DriveableBridgeV5: imported bridge root must be Node3D.")
			return
		_bridge_model.name = "FuturisticBridgeV5_Visual"

	add_child(_bridge_model)
	_collision_created = _create_roadway_collision()
	if not _collision_created:
		push_error("DriveableBridgeV5: collision for '%s' could not be created." % roadway_mesh_name)


func _create_roadway_collision() -> bool:
	if _bridge_model == null:
		_collision_debug_state = "bridge_root_missing"
		return false
	if not FileAccess.file_exists(collision_data_path):
		_collision_debug_state = "collision_data_file_missing"
		push_error("DriveableBridgeV5: collision data missing: %s" % collision_data_path)
		return false

	var collision_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(collision_data_path))
	if typeof(collision_value) != TYPE_DICTIONARY:
		_collision_debug_state = "collision_json_invalid"
		push_error("DriveableBridgeV5: collision JSON is invalid.")
		return false

	var collision_data: Dictionary = collision_value
	if (
		int(collision_data.get("version", 0)) != 1
		or str(collision_data.get("mesh", "")) != roadway_mesh_name
		or str(collision_data.get("source", "")).trim_prefix("res://") != model_path.trim_prefix("res://")
	):
		_collision_debug_state = "collision_source_or_mesh_mismatch"
		push_error("DriveableBridgeV5: collision data does not match the approved roadway mesh/source.")
		return false

	var vertices: Array = collision_data.get("vertices", [])
	var indices: Array = collision_data.get("indices", [])
	if vertices.is_empty() or indices.size() < 3 or indices.size() % 3 != 0:
		_collision_debug_state = "collision_arrays_empty_or_invalid"
		push_error("DriveableBridgeV5: collision triangle data is empty or malformed.")
		return false

	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for face_index in range(indices.size()):
		var vertex_index := int(indices[face_index])
		if vertex_index < 0 or vertex_index >= vertices.size():
			_collision_debug_state = "collision_index_out_of_bounds"
			push_error("DriveableBridgeV5: collision index is out of bounds.")
			return false
		var vertex_value: Variant = vertices[vertex_index]
		if typeof(vertex_value) != TYPE_ARRAY or vertex_value.size() < 3:
			_collision_debug_state = "collision_vertex_malformed"
			push_error("DriveableBridgeV5: collision vertex is malformed.")
			return false
		faces[face_index] = Vector3(
			float(vertex_value[0]),
			float(vertex_value[1]),
			float(vertex_value[2])
		)

	var collision_mesh := ConcavePolygonShape3D.new()
	collision_mesh.backface_collision = true
	collision_mesh.set_faces(faces)
	if collision_mesh.get_faces().size() != indices.size():
		_collision_debug_state = "collision_face_count_mismatch_%d_%d" % [collision_mesh.get_faces().size(), indices.size()]
		push_error("DriveableBridgeV5: generated collision face count mismatch.")
		return false

	var body := StaticBody3D.new()
	body.name = "DriveableRoadwayCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("surface_grip", 1.0)
	_bridge_model.add_child(body)

	var collision_shape := CollisionShape3D.new()
	collision_shape.name = "RoadwayCollisionShape"
	collision_shape.shape = collision_mesh
	body.add_child(collision_shape)
	_collision_debug_state = "collision_created_faces_%d" % collision_mesh.get_faces().size()
	return true


func has_driveable_collision() -> bool:
	return _collision_created


func get_collision_debug_state() -> String:
	return _collision_debug_state
