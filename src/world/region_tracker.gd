extends Node
## Identifies which of the 5 AETHER regions the player is currently driving in.

static func get_region_id_for_cell(cell: Vector2i) -> String:
	if cell.x <= -3:
		return "desert"
	if cell.x == -2:
		return "mountain_roads"
	if cell.x >= 2:
		return "countryside"
	if cell.y >= 2:
		return "coastline"
	return "metropolis_starter"
