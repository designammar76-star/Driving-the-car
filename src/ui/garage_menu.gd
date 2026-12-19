extends Control
## Real interactive Garage: buy, select, repaint, and upgrade vehicles with persistent save.

@onready var wallet_label: Label = %WalletLabel
@onready var vehicle_list: VBoxContainer = %VehicleList
@onready var feedback_label: Label = %FeedbackLabel
@onready var btn_upg_engine: Button = %BtnUpgEngine
@onready var btn_upg_brakes: Button = %BtnUpgBrakes
@onready var btn_upg_handling: Button = %BtnUpgHandling
@onready var btn_drive: Button = %BtnDrive
@onready var btn_back: Button = %BtnBack

var _catalog: Dictionary = {}
var _selected_id: String = "aether_starter_sedan"

const GARAGE_CLS := preload("res://src/garage/garage_controller.gd")

func _ready() -> void:
	if FileAccess.file_exists("res://data/customization/catalog.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/customization/catalog.json"))
		if typeof(parsed) == TYPE_DICTIONARY:
			_catalog = parsed
	_selected_id = str(SaveManager.data.get("player", {}).get("active_vehicle_id", "aether_starter_sedan"))

	btn_upg_engine.pressed.connect(func(): _upgrade("engine_level", "Engine"))
	btn_upg_brakes.pressed.connect(func(): _upgrade("brake_level", "Brakes"))
	btn_upg_handling.pressed.connect(func(): _upgrade("handling_level", "Handling"))
	btn_drive.pressed.connect(func(): SaveManager.save_game(); GameManager.continue_game())
	btn_back.pressed.connect(func(): SaveManager.save_game(); GameManager.load_scene(GameManager.SCENE_MAIN_MENU))
	_refresh()

func _refresh() -> void:
	var money := int(SaveManager.data.get("player", {}).get("money", 0))
	var active_id := str(SaveManager.data.get("player", {}).get("active_vehicle_id", ""))
	wallet_label.text = "$%d" % money

	for c in vehicle_list.get_children():
		c.queue_free()

	for v in _catalog.get("vehicles", []):
		var vid := str(v["id"])
		var owned := not GARAGE_CLS.find_owned_vehicle(SaveManager.data, vid).is_empty()
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 54)
		var tag := "ACTIVE" if vid == active_id else ("OWNED" if owned else "$%d" % int(v["price"]))
		btn.text = "%s  (%s  •  %d HP)  —  %s" % [str(v["name"]), str(v["category"]), int(v["power_hp"]), tag]
		btn.pressed.connect(func(): _on_vehicle_clicked(vid, int(v["price"]), owned))
		vehicle_list.add_child(btn)

	var sel := GARAGE_CLS.find_owned_vehicle(SaveManager.data, _selected_id)
	btn_upg_engine.disabled = sel.is_empty()
	btn_upg_brakes.disabled = sel.is_empty()
	btn_upg_handling.disabled = sel.is_empty()
	if not sel.is_empty():
		btn_upg_engine.text = "Engine Lv.%d" % int(sel.get("engine_level", 0))
		btn_upg_brakes.text = "Brakes Lv.%d" % int(sel.get("brake_level", 0))
		btn_upg_handling.text = "Handling Lv.%d" % int(sel.get("handling_level", 0))

func _on_vehicle_clicked(vid: String, price: int, owned: bool) -> void:
	AndroidBridge.vibrate_light()
	_selected_id = vid
	if owned:
		SaveManager.data["player"]["active_vehicle_id"] = vid
		SaveManager.save_game()
		EventBus.active_vehicle_changed.emit(vid)
		feedback_label.text = "Selected: %s" % vid
	else:
		if GARAGE_CLS.buy_vehicle(SaveManager.data, vid, price):
			SaveManager.data["player"]["active_vehicle_id"] = vid
			SaveManager.save_game()
			EventBus.active_vehicle_changed.emit(vid)
			feedback_label.text = "Purchased & equipped!"
		else:
			feedback_label.text = "Insufficient funds ($%d required)" % price
	_refresh()

func _upgrade(stat_key: String, label: String) -> void:
	AndroidBridge.vibrate_light()
	if GARAGE_CLS.upgrade_stat(SaveManager.data, _selected_id, stat_key):
		SaveManager.save_game()
		feedback_label.text = "%s upgraded!" % label
	else:
		feedback_label.text = "Max level or insufficient funds."
	_refresh()
