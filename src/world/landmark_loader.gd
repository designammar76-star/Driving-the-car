extends Node
class_name LandmarkLoader

## Loads Speed Storm (سرعة قصوى) skyscraper & park placements from JSON
## and applies night-time emissive scaling synced with Day/Night state.

@export var manifest_path: String = "res://data/world/speed_storm_landmarks.json"
@export var night_emission_energy: float = 1.65
@export var day_emission_energy: float = 0.25

var _placements_by_chunk: Dictionary = {}
var _spawned_nodes: Dictionary = {}


func _ready() -> void:
	_load_manifest()
	if EventBus.has_signal("time_of_day_changed"):
		EventBus.connect("time_of_day_changed", _on_time_of_day_changed)


func _load_manifest() -> void:
	if not FileAccess.file_exists(manifest_path):
		push_warning("LandmarkLoader: manifest missing at %s" % manifest_path)
		return
	var f := FileAccess.open(manifest_path, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("LandmarkLoader: invalid JSON manifest")
		return
	_placements_by_chunk.clear()
	for entry in parsed.get("placements", []):
		var cid: String = str(entry.get("chunk", ""))
		if cid.is_empty():
			continue
		if not _placements_by_chunk.has(cid):
			_placements_by_chunk[cid] = []
		_placements_by_chunk[cid].append(entry)


func spawn_for_chunk(chunk_id: String, parent_node: Node3D) -> void:
	if _spawned_nodes.has(chunk_id) or not _placements_by_chunk.has(chunk_id):
		return
	var list: Array = []
	for entry in _placements_by_chunk[chunk_id]:
		var model_path: String = str(entry.get("model", ""))
		if model_path.is_empty() or not ResourceLoader.exists(model_path):
			continue
		var packed := load(model_path) as PackedScene
		if packed == null:
			continue
		var inst := packed.instantiate()
		inst.name = str(entry.get("id", "landmark"))
		if inst is Node3D:
			var p: Array = entry.get("position", [0.0, 0.0, 0.0])
			if p.size() >= 3:
				inst.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
			inst.rotation_degrees.y = float(entry.get("rotation_y_deg", 0.0))
		parent_node.add_child(inst)
		list.append(inst)
	_spawned_nodes[chunk_id] = list


func despawn_for_chunk(chunk_id: String) -> void:
	if not _spawned_nodes.has(chunk_id):
		return
	for node in _spawned_nodes[chunk_id]:
		if is_instance_valid(node):
			node.queue_free()
	_spawned_nodes.erase(chunk_id)


func _on_time_of_day_changed(hour: float) -> void:
	var is_night := (hour >= 18.5 or hour <= 6.0)
	var target_energy := night_emission_energy if is_night else day_emission_energy
	for chunk_list in _spawned_nodes.values():
		for root_node in chunk_list:
			if is_instance_valid(root_node):
				_update_emissive_recursive(root_node, target_energy)


func _update_emissive_recursive(node: Node, energy: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D and mat.emission_enabled:
					mat.emission_energy_multiplier = energy
	for child in node.get_children():
		_update_emissive_recursive(child, energy)
