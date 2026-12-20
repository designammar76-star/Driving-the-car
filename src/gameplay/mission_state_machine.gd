extends Node
## Data-driven mission progression FSM synced with SaveManager.

enum State { LOCKED, AVAILABLE, ACTIVE, COMPLETED, FAILED }

var catalog: Array = []

func load_catalog(path: String = "res://data/missions/missions.json") -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		catalog = parsed.get("missions", [])

func get_mission_state(mission_id: String, save_data: Dictionary) -> State:
	var completed: Array = save_data.get("missions", {}).get("completed_ids", [])
	if mission_id in completed:
		return State.COMPLETED
	if str(save_data.get("missions", {}).get("active_id", "")) == mission_id:
		return State.ACTIVE

	var meta := _find_meta(mission_id)
	if meta.is_empty():
		return State.LOCKED
	for req in meta.get("requires", []):
		if not (req in completed):
			return State.LOCKED
	return State.AVAILABLE

func start_mission(mission_id: String, save_data: Dictionary) -> bool:
	var st := get_mission_state(mission_id, save_data)
	if st != State.AVAILABLE and st != State.ACTIVE:
		return false
	save_data["missions"]["active_id"] = mission_id
	return true

func complete_mission(mission_id: String, save_data: Dictionary) -> bool:
	var completed: Array = save_data.get("missions", {}).get("completed_ids", [])
	if mission_id in completed:
		return false
	var meta := _find_meta(mission_id)
	if meta.is_empty():
		return false
	completed.append(mission_id)
	save_data["missions"]["completed_ids"] = completed
	save_data["missions"]["active_id"] = ""
	var econ := preload("res://src/gameplay/economy_manager.gd")
	econ.add_reward(save_data, int(meta.get("reward_money", 0)), int(meta.get("reward_rep", 0)))
	return true

func _find_meta(mission_id: String) -> Dictionary:
	for m in catalog:
		if str(m.get("id", "")) == mission_id:
			return m
	return {}
