extends Node
## Resolves streamed chunk cells to one of the three approved world zones.

const DEFAULT_MANIFEST := "res://data/world/regions.json"


static func get_region_id_for_cell(cell: Vector2i, manifest_path: String = DEFAULT_MANIFEST) -> String:
	if not FileAccess.file_exists(manifest_path):
		return ""

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""

	var manifest: Dictionary = parsed
	for region_value in manifest.get("regions", []):
		if typeof(region_value) != TYPE_DICTIONARY:
			continue
		var region: Dictionary = region_value
		var zone_id := str(region.get("zone_id", region.get("id", "")))
		for chunk_value in region.get("chunks", []):
			if typeof(chunk_value) != TYPE_DICTIONARY:
				continue
			var chunk: Dictionary = chunk_value
			if int(chunk.get("gx", 999999)) == cell.x and int(chunk.get("gz", 999999)) == cell.y:
				return zone_id
	return ""
