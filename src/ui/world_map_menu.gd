extends Control
## World map selector for the three approved SPEED STORM zones.

@onready var region_list: VBoxContainer = %RegionList
@onready var btn_back: Button = %BtnBack


func _ready() -> void:
	btn_back.pressed.connect(func():
		AndroidBridge.vibrate_light()
		GameManager.load_scene(GameManager.SCENE_MAIN_MENU)
	)

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/regions.json"))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("WorldMapMenu: invalid world region manifest")
		return

	var manifest: Dictionary = parsed
	var is_arabic := TranslationServer.get_locale().begins_with("ar")
	for zone_value in manifest.get("zones", []):
		if typeof(zone_value) != TYPE_DICTIONARY:
			continue
		var zone: Dictionary = zone_value
		var zone_id := str(zone.get("id", ""))
		var zone_name := str(zone.get("name_ar", zone_id) if is_arabic else zone.get("name_en", zone_id))
		var chunk_count := 0
		for region_value in manifest.get("regions", []):
			if typeof(region_value) == TYPE_DICTIONARY:
				var region: Dictionary = region_value
				if str(region.get("zone_id", "")) == zone_id:
					chunk_count += (region.get("chunks", []) as Array).size()

		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 56)
		button.text = "%s  (%d Sectors)  —  DRIVE" % [zone_name, chunk_count]
		button.pressed.connect(_travel_to_zone.bind(zone_id))
		region_list.add_child(button)


func _travel_to_zone(zone_id: String) -> void:
	AndroidBridge.vibrate_light()
	GameManager.travel_to_region(zone_id)
