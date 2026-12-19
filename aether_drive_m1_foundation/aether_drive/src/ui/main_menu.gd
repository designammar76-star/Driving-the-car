extends Control
## AETHER DRIVE Main Menu — responsive automotive layout with EN/AR support.

@onready var btn_continue: Button = %BtnContinue
@onready var btn_new_game: Button = %BtnNewGame
@onready var btn_garage: Button = %BtnGarage
@onready var btn_vehicles: Button = %BtnVehicles
@onready var btn_map: Button = %BtnWorldMap
@onready var btn_missions: Button = %BtnMissions
@onready var btn_settings: Button = %BtnSettings
@onready var status_label: Label = %StatusLabel

func _ready() -> void:
	btn_continue.pressed.connect(_on_continue)
	btn_new_game.pressed.connect(_on_new_game)
	btn_garage.pressed.connect(func(): _show_milestone_notice("UI_LOCKED_M5"))
	btn_vehicles.pressed.connect(func(): _show_milestone_notice("UI_LOCKED_M5"))
	btn_map.pressed.connect(func(): _show_milestone_notice("UI_LOCKED_M3"))
	btn_missions.pressed.connect(func(): _show_milestone_notice("UI_LOCKED_M5"))
	btn_settings.pressed.connect(_on_settings)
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
	status_label.text = "v0.1.0 — M1 FOUNDATION  |  " + GraphicsManager.current_preset

func _on_continue() -> void:
	AndroidBridge.vibrate_light()
	GameManager.continue_game()

func _on_new_game() -> void:
	AndroidBridge.vibrate_light()
	GameManager.start_new_game()

func _on_settings() -> void:
	AndroidBridge.vibrate_light()
	get_tree().change_scene_to_file(GameManager.SCENE_SETTINGS)

func _show_milestone_notice(msg_key: String) -> void:
	AndroidBridge.vibrate_light()
	status_label.text = tr(msg_key)
