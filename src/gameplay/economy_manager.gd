extends Node
## Persistent player wallet, rewards, vehicle purchases, repairs, and upgrades.

static func get_money(save_data: Dictionary) -> int:
	return int(save_data.get("player", {}).get("money", 0))

static func add_reward(save_data: Dictionary, money: int, rep: int) -> void:
	if not save_data.has("player"):
		save_data["player"] = {}
	save_data["player"]["money"] = int(save_data["player"].get("money", 0)) + maxi(0, money)
	save_data["player"]["reputation"] = int(save_data["player"].get("reputation", 0)) + maxi(0, rep)

static func can_afford(save_data: Dictionary, cost: int) -> bool:
	return cost >= 0 and get_money(save_data) >= cost

static func spend(save_data: Dictionary, cost: int) -> bool:
	if not can_afford(save_data, cost):
		return false
	save_data["player"]["money"] = get_money(save_data) - cost
	return true
