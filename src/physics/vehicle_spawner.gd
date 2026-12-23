extends Node
## Applies the saved garage vehicle to the live player rigid body.

@export var vehicle_body: RigidBody3D

const SPEC_MAP: Dictionary = {
	"aether_starter_sedan": {
		"model": "res://assets/vehicles/futuristic_hypercar_v2.glb",
		"spec": "res://data/vehicles/aether_gt_sedan.json"
	},
	"dune_titan_4x4": {
		"model": "res://assets/vehicles/dune_titan_4x4.glb",
		"spec": "res://data/vehicles/dune_titan_4x4.json"
	},
	"apex_coupe_r": {
		"model": "res://assets/vehicles/apex_coupe_r.glb",
		"spec": "res://data/vehicles/apex_coupe_r.json"
	},
	"solaris_hyper": {
		"model": "res://assets/vehicles/solaris_hyper.glb",
		"spec": "res://data/vehicles/solaris_hyper.json"
	}
}


func _ready() -> void:
	if vehicle_body == null:
		push_error("VehicleSpawner: vehicle_body is not assigned.")
		return

	vehicle_body.global_position = GameManager.pending_spawn_pos
	var player_data: Dictionary = SaveManager.data.get("player", {})
	var active_id := str(player_data.get("active_vehicle_id", "aether_starter_sedan"))
	var entry: Dictionary = SPEC_MAP.get(active_id, SPEC_MAP["aether_starter_sedan"])
	var model_path := str(entry.get("model", ""))
	var spec_path := str(entry.get("spec", ""))

	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		push_error("VehicleSpawner: vehicle model is missing: %s" % model_path)
		return
	if spec_path.is_empty() or not FileAccess.file_exists(spec_path):
		push_error("VehicleSpawner: vehicle physics spec is missing: %s" % spec_path)
		return

	var packed := load(model_path) as PackedScene
	if packed == null:
		push_error("VehicleSpawner: failed to load model scene: %s" % model_path)
		return
	var instance := packed.instantiate() as Node3D
	if instance == null:
		push_error("VehicleSpawner: model root must be Node3D: %s" % model_path)
		return

	var old_model := vehicle_body.get_node_or_null("Model")
	if old_model != null:
		old_model.name = "Model_Old"
		old_model.queue_free()

	instance.name = "Model"
	instance.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, -0.05, 0.0))
	vehicle_body.add_child(instance)
	vehicle_body.model_root = instance
	vehicle_body.spec_path = spec_path
	vehicle_body._load_spec()
	vehicle_body.apply_vehicle_configuration()
	var damage_system := vehicle_body.get_node_or_null("ImpactDamageSystem")
	if damage_system != null and damage_system.has_method("set_visual_root"):
		damage_system.call("set_visual_root", instance)
