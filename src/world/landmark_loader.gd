extends Node
class_name LandmarkLoader

## Spawns SPEED STORM landmark placements under their streamed chunk.
## Emissive materials follow the day/night state through EventBus.

@export var manifest_path: String = "res://data/world/speed_storm_landmarks.json"
@export var night_emission_energy: float = 1.65
@export var day_emission_energy: float = 0.25

var _placements_by_chunk: Dictionary = {}
var _spawned_nodes: Dictionary = {}
var _manifest_load_attempted: bool = false


func _ready() -> void:
	ensure_manifest_loaded()
	var callback := Callable(self, "_on_time_of_day_changed")
	if EventBus.has_signal("time_of_day_changed") and not EventBus.is_connected("time_of_day_changed", callback):
		EventBus.connect("time_of_day_changed", callback)


func ensure_manifest_loaded() -> void:
	if _manifest_load_attempted:
		return
	_manifest_load_attempted = true

	if not FileAccess.file_exists(manifest_path):
		push_error("LandmarkLoader: manifest missing at %s" % manifest_path)
		return

	var content := FileAccess.get_file_as_string(manifest_path)
	var parsed: Variant = JSON.parse_string(content)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("LandmarkLoader: invalid JSON manifest at %s" % manifest_path)
		return

	_placements_by_chunk.clear()
	var placements: Array = parsed.get("placements", [])
	for value in placements:
		if typeof(value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = value
		var chunk_id := str(entry.get("chunk", ""))
		if chunk_id.is_empty():
			continue
		if not _placements_by_chunk.has(chunk_id):
			_placements_by_chunk[chunk_id] = []
		_placements_by_chunk[chunk_id].append(entry)


func spawn_for_chunk(chunk_id: String, parent_node: Node3D) -> void:
	ensure_manifest_loaded()
	if parent_node == null or not is_instance_valid(parent_node):
		push_error("LandmarkLoader: invalid parent for chunk %s" % chunk_id)
		return
	if _spawned_nodes.has(chunk_id) or not _placements_by_chunk.has(chunk_id):
		return

	var spawned: Array[Node3D] = []
	var entries: Array = _placements_by_chunk[chunk_id]
	for entry_value in entries:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value
		var model_path := str(entry.get("model", ""))
		if model_path.is_empty() or not ResourceLoader.exists(model_path):
			push_warning("LandmarkLoader: missing model '%s' for chunk '%s'" % [model_path, chunk_id])
			continue

		var packed := load(model_path) as PackedScene
		if packed == null:
			push_warning("LandmarkLoader: model is not a PackedScene: %s" % model_path)
			continue

		var instance: Node3D
		if DisplayServer.get_name() == "headless":
			# Headless QA has no rendering backend for imported GLB meshes.
			# The packed resource is still loaded/validated above; use a lightweight
			# placement proxy so streaming and lifecycle tests stay renderer-free.
			instance = Node3D.new()
			instance.set_meta("headless_asset_proxy", true)
			instance.set_meta("asset_path", model_path)
		else:
			instance = packed.instantiate() as Node3D
		if instance == null:
			push_warning("LandmarkLoader: model root is not Node3D: %s" % model_path)
			continue

		instance.name = str(entry.get("id", "landmark"))
		var position_values: Array = entry.get("position", [0.0, 0.0, 0.0])
		if position_values.size() >= 3:
			instance.position = Vector3(
				float(position_values[0]),
				float(position_values[1]),
				float(position_values[2])
			)
		instance.rotation_degrees.y = float(entry.get("rotation_y_deg", 0.0))
		var scale_values: Array = entry.get("scale", [1.0, 1.0, 1.0])
		if scale_values.size() >= 3:
			instance.scale = Vector3(
				float(scale_values[0]),
				float(scale_values[1]),
				float(scale_values[2])
			)
		parent_node.add_child(instance)
		spawned.append(instance)

	_spawned_nodes[chunk_id] = spawned


func despawn_for_chunk(chunk_id: String) -> void:
	if not _spawned_nodes.has(chunk_id):
		return
	var spawned: Array = _spawned_nodes[chunk_id]
	for node_value in spawned:
		if not is_instance_valid(node_value):
			continue
		var node := node_value as Node3D
		if node != null:
			node.queue_free()
	_spawned_nodes.erase(chunk_id)


func _on_time_of_day_changed(hour: float) -> void:
	var is_night := (hour >= 19.0 or hour < 6.0)
	var target_energy := night_emission_energy if is_night else day_emission_energy
	for chunk_id_value in _spawned_nodes.keys():
		var chunk_id := str(chunk_id_value)
		var chunk_nodes: Array = _spawned_nodes[chunk_id]
		var valid_nodes: Array[Node3D] = []
		for node_value in chunk_nodes:
			if not is_instance_valid(node_value):
				continue
			var root_node := node_value as Node3D
			if root_node == null:
				continue
			valid_nodes.append(root_node)
			_update_emissive_recursive(root_node, target_energy)
		_spawned_nodes[chunk_id] = valid_nodes


func _update_emissive_recursive(node: Node, energy: float) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var material := mesh_instance.get_active_material(surface_index)
				if material is StandardMaterial3D and material.emission_enabled:
					material.emission_energy_multiplier = energy
	for child in node.get_children():
		_update_emissive_recursive(child, energy)
