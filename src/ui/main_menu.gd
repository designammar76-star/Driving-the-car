extends Control
## AETHER DRIVE Main Menu — every navigation button opens a real working screen.

@onready var btn_continue: Button = %BtnContinue
@onready var btn_new_game: Button = %BtnNewGame
@onready var btn_garage: Button = %BtnGarage
@onready var btn_vehicles: Button = %BtnVehicles
@onready var btn_map: Button = %BtnWorldMap
@onready var btn_missions: Button = %BtnMissions
@onready var btn_settings: Button = %BtnSettings
@onready var status_label: Label = %StatusLabel

func _ready() -> void:
	btn_continue.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.continue_game())
	btn_new_game.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.start_new_game())
	btn_garage.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.load_scene(GameManager.SCENE_GARAGE))
	btn_vehicles.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.load_scene(GameManager.SCENE_GARAGE))
	btn_map.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.load_scene(GameManager.SCENE_WORLD_MAP))
	btn_missions.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.load_scene(GameManager.SCENE_MISSIONS))
	btn_settings.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.load_scene(GameManager.SCENE_SETTINGS))
	EventBus.language_changed.connect(func(_l): _refresh_text())
	_refresh_text()

func _refresh_text() -> void:
	btn_continue.text = tr("MENU_CONTINUE")
	btn_new_game.text = tr("MENU_NEW_GAME")
	btn_garage.text = tr("MENU_GARAGE")
	btn_vehicles.text = tr("MENU_VEHICLES")
	btn_map.text = tr("MENU_WORLD_MAP")
	btn_missions.text = tr("MENU_MISSIONS")
	btn_settings.text = tr("MENU_SETTINGS")
	var money := int(SaveManager.data.get("player", {}).get("money", 0))
	var rep := int(SaveManager.data.get("player", {}).get("reputation", 0))
	status_label.text = "$%d  |  REP %d  |  %s  |  v1.0-RC" % [money, rep, GraphicsManager.current_preset]
