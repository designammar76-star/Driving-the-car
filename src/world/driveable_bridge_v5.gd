extends Node3D
## Asset-backed long bridge. Only the authored lower asphalt roadway is collidable.
## The elevated garden/upper deck remains visual architecture and is never a car collider.

@export var model_path: String = "res://assets/world/futuristic_bridge_v5_v2.glb"
@export var roadway_mesh_name: String = "Lower_Roadway_Asphalt"

var _bridge_model: Node3D
var _collision_created: bool = false


func _ready() -> void:
	var packed := load(model_path) as PackedScene
	if packed == null:
		push_error("DriveableBridgeV5: bridge GLB could not be imported as a PackedScene: %s" % model_path)
		return

	_bridge_model = packed.instantiate() as Node3D
	if _bridge_model == null:
		push_error("DriveableBridgeV5: imported bridge root must be Node3D.")
		return

	_bridge_model.name = "FuturisticBridgeV5_Visual"
	add_child(_bridge_model)

	# Let the imported GLB enter the scene tree and register its mesh resources
	# before asking Godot to derive a concave collision shape from the mesh.
	var scene_tree := get_tree()
	if scene_tree == null:
		return
	await scene_tree.process_frame
	if not is_inside_tree() or not is_instance_valid(_bridge_model):
		return

	_collision_created = _create_roadway_collision()
	if not _collision_created:
		push_error("DriveableBridgeV5: named roadway mesh '%s' is missing or has no triangle mesh." % roadway_mesh_name)


func _create_roadway_collision() -> bool:
	var roadway := _bridge_model.find_child(roadway_mesh_name, true, false) as MeshInstance3D
	if roadway == null or roadway.mesh == null:
		return false
	if roadway.mesh.get_surface_count() == 0:
		return false

	var collision_mesh := roadway.mesh.create_trimesh_shape()
	if collision_mesh == null:
		return false

	var collision_parent := roadway.get_parent() as Node3D
	if collision_parent == null:
		return false

	var body := StaticBody3D.new()
	body.name = "DriveableRoadwayCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("surface_grip", 1.0)
	collision_parent.add_child(body)
	body.global_transform = roadway.global_transform

	var collision_shape := CollisionShape3D.new()
	collision_shape.name = "RoadwayCollisionShape"
	collision_shape.shape = collision_mesh
	body.add_child(collision_shape)
	return true


func has_driveable_collision() -> bool:
	return _collision_created
