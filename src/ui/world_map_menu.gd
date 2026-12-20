extends Control
## World Map selector with direct fast travel into any of the 5 AETHER regions.

@onready var region_list: VBoxContainer = %RegionList
@onready var btn_back: Button = %BtnBack

func _ready() -> void:
	btn_back.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.load_scene(GameManager.SCENE_MAIN_MENU))
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/regions.json"))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var ar := (TranslationServer.get_locale() == "ar")
	for reg in parsed.get("regions", []):
		var rid := str(reg["id"])
		var rname := str(reg["name_ar"] if ar else reg["name_en"])
		var chunks := (reg.get("chunks", []) as Array).size()
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 56)
		btn.text = "%s  (%d Sectors)  —  DRIVE" % [rname, chunks]
		btn.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.travel_to_region(rid))
		region_list.add_child(btn)
