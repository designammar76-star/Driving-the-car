extends Node
## Manages owned vehicles, paint/rim customization, and performance upgrades.

const UPGRADE_COSTS := [0, 3500, 7500, 14000]

static func find_owned_vehicle(save_data: Dictionary, vehicle_id: String) -> Dictionary:
	for v in save_data.get("garage", {}).get("owned_vehicles", []):
		if str(v.get("id", "")) == vehicle_id:
			return v
	return {}

static func buy_vehicle(save_data: Dictionary, vehicle_id: String, price: int) -> bool:
	if not find_owned_vehicle(save_data, vehicle_id).is_empty():
		return false
	var econ := preload("res://src/gameplay/economy_manager.gd")
	if not econ.spend(save_data, price):
		return false
	save_data["garage"]["owned_vehicles"].append({
		"id": vehicle_id,
		"paint_hex": "#123B6E",
		"rim_id": "stock_17",
		"engine_level": 0,
		"brake_level": 0,
		"handling_level": 0,
		"condition": 1.0
	})
	return true

static func upgrade_stat(save_data: Dictionary, vehicle_id: String, stat_key: String) -> bool:
	var v := find_owned_vehicle(save_data, vehicle_id)
	if v.is_empty():
		return false
	var lvl := int(v.get(stat_key, 0))
	if lvl >= UPGRADE_COSTS.size() - 1:
		return false
	var cost: int = UPGRADE_COSTS[lvl + 1]
	var econ := preload("res://src/gameplay/economy_manager.gd")
	if not econ.spend(save_data, cost):
		return false
	v[stat_key] = lvl + 1
	return true

static func apply_paint_to_model(model_root: Node3D, paint_hex: String) -> void:
	if model_root == null:
		return
	var body := model_root.find_child("body_lower", true, false) as MeshInstance3D
	if body == null:
		return
	var mat := body.get_active_material(0)
	if mat is StandardMaterial3D:
		(mat as StandardMaterial3D).albedo_color = Color.from_string(paint_hex, Color("#123B6E"))
