extends Node
## Dynamically binds the player's equipped vehicle model (.glb) and physics spec (.json).

@export var vehicle_body: RigidBody3D

const SPEC_MAP := {
	"aether_starter_sedan": {"model": "res://assets/vehicles/futuristic_hypercar_v2.glb", "spec": "res://data/vehicles/aether_gt_sedan.json"},
	"dune_titan_4x4":       {"model": "res://assets/vehicles/dune_titan_4x4.glb", "spec": "res://data/vehicles/dune_titan_4x4.json"},
	"apex_coupe_r":         {"model": "res://assets/vehicles/apex_coupe_r.glb", "spec": "res://data/vehicles/apex_coupe_r.json"},
	"solaris_hyper":        {"model": "res://assets/vehicles/futuristic_hypercar_v2.glb", "spec": "res://data/vehicles/solaris_hyper.json"}
}

func _ready() -> void:
	if vehicle_body == null:
		return
	vehicle_body.global_position = GameManager.pending_spawn_pos
	var active_id := str(SaveManager.data.get("player", {}).get("active_vehicle_id", "aether_starter_sedan"))
	var entry: Dictionary = SPEC_MAP.get(active_id, SPEC_MAP["aether_starter_sedan"])

	var old_model := vehicle_body.get_node_or_null("Model")
	if old_model != null:
		old_model.queue_free()

	var packed := load(str(entry["model"])) as PackedScene
	if packed != null:
		var inst := packed.instantiate() as Node3D
		inst.name = "Model"
		inst.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, -0.05, 0.0))
		vehicle_body.add_child(inst)
		vehicle_body.model_root = inst
		vehicle_body.spec_path = str(entry["spec"])
		vehicle_body._load_spec()
		vehicle_body._setup_wheel_nodes()
