extends Node3D

const WORLD_FEATURE_BUILDER_SCRIPT = preload("res://src/world/world_feature_builder.gd")
## Distance-based region streamer with asynchronous scene loading and chunk-owned landmarks.

@export var manifest_path: String = "res://data/world/regions.json"
@export var target_node: Node3D
@export var landmark_loader_path: NodePath = NodePath("../LandmarkLoader")
@export var chunk_size: float = 250.0

var _chunk_registry: Dictionary = {} # "gx,gz" -> {id, scene, gx, gz}
var _loaded_chunks: Dictionary = {} # "gx,gz" -> Node3D
var _pending_paths: Dictionary = {} # "gx,gz" -> scene path
var _landmark_loader: Node
var _world_feature_builder: RefCounted
var _last_cell: Vector2i = Vector2i(99999, 99999)
var _last_region: String = ""


func _ready() -> void:
	_load_manifest()
	_world_feature_builder = WORLD_FEATURE_BUILDER_SCRIPT.new()
	_landmark_loader = get_node_or_null(landmark_loader_path)
	if _landmark_loader != null and _landmark_loader.has_method("ensure_manifest_loaded"):
		_landmark_loader.call("ensure_manifest_loaded")
	if target_node != null:
		target_node.global_position = GameManager.pending_spawn_pos
		_update_streaming(target_node.global_position, true)


func _load_manifest() -> void:
	if not FileAccess.file_exists(manifest_path):
		push_error("WorldStreamer: manifest not found at %s" % manifest_path)
		return

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("WorldStreamer: invalid JSON region manifest")
		return

	_chunk_registry.clear()
	chunk_size = maxf(float(parsed.get("chunk_size_m", 250.0)), 1.0)
	var regions: Array = parsed.get("regions", [])
	for region_value in regions:
		if typeof(region_value) != TYPE_DICTIONARY:
			continue
		var region: Dictionary = region_value
		var chunks: Array = region.get("chunks", [])
		for chunk_value in chunks:
			if typeof(chunk_value) != TYPE_DICTIONARY:
				continue
			var chunk: Dictionary = chunk_value
			var key := "%d,%d" % [int(chunk.get("gx", 0)), int(chunk.get("gz", 0))]
			_chunk_registry[key] = {
				"id": str(chunk.get("id", "")),
				"scene": str(chunk.get("scene", "")),
				"gx": int(chunk.get("gx", 0)),
				"gz": int(chunk.get("gz", 0))
			}


static func world_to_cell(pos: Vector3, cell_size: float = 250.0) -> Vector2i:
	var safe_cell_size := maxf(cell_size, 1.0)
	return Vector2i(int(round(pos.x / safe_cell_size)), int(round(pos.z / safe_cell_size)))


func _get_active_ring_radius() -> int:
	match GraphicsManager.current_preset:
		"LOW":
			return 1
		"HIGH":
			return 2
		_:
			return 1


func _process(_delta: float) -> void:
	if target_node == null:
		return

	_poll_pending_loads()
	var cell := world_to_cell(target_node.global_position, chunk_size)
	if cell != _last_cell:
		_last_cell = cell
		_update_streaming(target_node.global_position, false)
		var region_script: Script = preload("res://src/world/region_tracker.gd")
		var region_id: String = region_script.get_region_id_for_cell(cell)
		if region_id != _last_region:
			_last_region = region_id
			EventBus.player_region_changed.emit(region_id)


func _update_streaming(world_position: Vector3, immediate: bool) -> void:
	var center := world_to_cell(world_position, chunk_size)
	var radius := _get_active_ring_radius()
	var needed: Dictionary = {}

	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var key := "%d,%d" % [center.x + dx, center.y + dz]
			if not _chunk_registry.has(key):
				continue
			needed[key] = true
			if _loaded_chunks.has(key) or _pending_paths.has(key):
				continue

			var chunk_meta: Dictionary = _chunk_registry[key]
			var scene_path := str(chunk_meta.get("scene", ""))
			if scene_path.is_empty():
				push_error("WorldStreamer: empty scene path for chunk %s" % key)
				continue
			if immediate and dx == 0 and dz == 0:
				var packed := load(scene_path) as PackedScene
				if packed != null:
					_instantiate_chunk(key, packed)
				else:
					push_error("WorldStreamer: failed to load spawn chunk scene %s" % scene_path)
			else:
				var request_result := ResourceLoader.load_threaded_request(scene_path)
				if request_result == OK:
					_pending_paths[key] = scene_path
				elif request_result != ERR_BUSY:
					push_warning("WorldStreamer: threaded request failed for %s (%d)" % [scene_path, request_result])

	var unload_keys: Array[String] = []
	for loaded_key_value in _loaded_chunks.keys():
		var loaded_key := str(loaded_key_value)
		if not needed.has(loaded_key):
			unload_keys.append(loaded_key)
	for key in unload_keys:
		_unload_chunk(key)


func _is_chunk_inside_active_ring(key: String) -> bool:
	if target_node == null or not _chunk_registry.has(key):
		return false
	var center := world_to_cell(target_node.global_position, chunk_size)
	var radius := _get_active_ring_radius()
	var meta: Dictionary = _chunk_registry[key]
	return (
		abs(int(meta.get("gx", 0)) - center.x) <= radius
		and abs(int(meta.get("gz", 0)) - center.y) <= radius
	)


func _poll_pending_loads() -> void:
	var finished_keys: Array[String] = []
	for key_value in _pending_paths.keys():
		var key := str(key_value)
		var scene_path := str(_pending_paths[key])
		var status := ResourceLoader.load_threaded_get_status(scene_path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var resource := ResourceLoader.load_threaded_get(scene_path)
			var packed := resource as PackedScene
			if packed != null and _is_chunk_inside_active_ring(key) and not _loaded_chunks.has(key):
				_instantiate_chunk(key, packed)
			finished_keys.append(key)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_warning("WorldStreamer: threaded load failed for %s" % scene_path)
			finished_keys.append(key)

	for key in finished_keys:
		_pending_paths.erase(key)


func _instantiate_chunk(key: String, packed: PackedScene) -> void:
	if _loaded_chunks.has(key) or not _chunk_registry.has(key):
		return
	var chunk_meta: Dictionary = _chunk_registry[key]
	var instance := packed.instantiate() as Node3D
	if instance == null:
		push_error("WorldStreamer: chunk root must be Node3D for %s" % key)
		return

	instance.position = Vector3(
		float(chunk_meta.get("gx", 0)) * chunk_size,
		0.0,
		float(chunk_meta.get("gz", 0)) * chunk_size
	)
	add_child(instance)
	_loaded_chunks[key] = instance

	if _world_feature_builder != null:
		_world_feature_builder.call("apply_to_chunk", str(chunk_meta.get("id", "")), instance)

	if _landmark_loader != null and _landmark_loader.has_method("spawn_for_chunk"):
		_landmark_loader.call("spawn_for_chunk", str(chunk_meta.get("id", "")), instance)


func _unload_chunk(key: String) -> void:
	if not _loaded_chunks.has(key):
		return
	var chunk_meta: Dictionary = _chunk_registry.get(key, {})
	if _landmark_loader != null and _landmark_loader.has_method("despawn_for_chunk"):
		_landmark_loader.call("despawn_for_chunk", str(chunk_meta.get("id", "")))

	var chunk_node := _loaded_chunks[key] as Node3D
	if is_instance_valid(chunk_node):
		chunk_node.queue_free()
	_loaded_chunks.erase(key)
