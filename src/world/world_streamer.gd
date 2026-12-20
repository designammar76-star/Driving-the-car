extends Node3D
## Distance-based region chunk streamer using Godot threaded ResourceLoader.
## Zero loading screens between nearby chunks; caps active ring by Graphics preset.

@export var manifest_path: String = "res://data/world/regions.json"
@export var target_node: Node3D
@export var chunk_size: float = 250.0

var _chunk_registry: Dictionary = {} # "gx,gz" -> {id, scene}
var _loaded_chunks: Dictionary = {}  # "gx,gz" -> Node3D
var _pending_paths: Dictionary = {}  # "gx,gz" -> scene_path
var _last_cell: Vector2i = Vector2i(99999, 99999)
var _last_region: String = ""

func _ready() -> void:
	_load_manifest()
	if target_node != null:
		_update_streaming(target_node.global_position, true)

func _load_manifest() -> void:
	if not FileAccess.file_exists(manifest_path):
		push_error("WorldStreamer: manifest not found at %s" % manifest_path)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	chunk_size = float(parsed.get("chunk_size_m", 250.0))
	for reg in parsed.get("regions", []):
		for ch in reg.get("chunks", []):
			var key := "%d,%d" % [int(ch["gx"]), int(ch["gz"])]
			_chunk_registry[key] = {"id": str(ch["id"]), "scene": str(ch["scene"]), "gx": int(ch["gx"]), "gz": int(ch["gz"])}

static func world_to_cell(pos: Vector3, cell_size: float = 250.0) -> Vector2i:
	return Vector2i(int(round(pos.x / cell_size)), int(round(pos.z / cell_size)))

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
		var reg_cls := preload("res://src/world/region_tracker.gd")
		var reg_id := reg_cls.get_region_id_for_cell(cell)
		if reg_id != _last_region:
			_last_region = reg_id
			EventBus.player_region_changed.emit(reg_id)

func _update_streaming(world_pos: Vector3, immediate: bool) -> void:
	var center := world_to_cell(world_pos, chunk_size)
	var radius := _get_active_ring_radius()
	var needed: Dictionary = {}

	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var key := "%d,%d" % [center.x + dx, center.y + dz]
			if _chunk_registry.has(key):
				needed[key] = true
				if not _loaded_chunks.has(key) and not _pending_paths.has(key):
					var path: String = _chunk_registry[key]["scene"]
					if immediate:
						var packed := load(path) as PackedScene
						if packed != null:
							_instantiate_chunk(key, packed)
					else:
						if ResourceLoader.load_threaded_request(path) == OK:
							_pending_paths[key] = path

	# Unload distant chunks outside active ring to preserve mobile RAM
	var to_unload: Array[String] = []
	for key in _loaded_chunks.keys():
		if not needed.has(key):
			to_unload.append(key)
	for key in to_unload:
		var node: Node3D = _loaded_chunks[key]
		node.queue_free()
		_loaded_chunks.erase(key)

func _poll_pending_loads() -> void:
	var finished: Array[String] = []
	for key in _pending_paths.keys():
		var path: String = _pending_paths[key]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(path) as PackedScene
			if packed != null:
				_instantiate_chunk(key, packed)
			finished.append(key)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			finished.append(key)
	for key in finished:
		_pending_paths.erase(key)

func _instantiate_chunk(key: String, packed: PackedScene) -> void:
	var meta: Dictionary = _chunk_registry[key]
	var inst := packed.instantiate() as Node3D
	inst.position = Vector3(float(meta["gx"]) * chunk_size, 0.0, float(meta["gz"]) * chunk_size)
	add_child(inst)
	_loaded_chunks[key] = inst
