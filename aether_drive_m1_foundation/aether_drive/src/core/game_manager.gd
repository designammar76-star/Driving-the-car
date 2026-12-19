extends Node
## Top-level game state coordinator and Android lifecycle listener.

enum GameState {
	BOOT,
	MAIN_MENU,
	GARAGE,
	PLAYING,
	PAUSED,
	LOADING
}

const SCENE_MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const SCENE_TEST_GROUND := "res://scenes/world/test_ground.tscn"
const SCENE_SETTINGS := "res://scenes/ui/settings_menu.tscn"

var current_state: GameState = GameState.BOOT
var active_driving_mode: String = "SPORT" # SIMULATION | SPORT | ARCADE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.scene_load_requested.connect(load_scene)
	EventBus.driving_mode_changed.connect(_on_driving_mode_changed)
	current_state = GameState.MAIN_MENU

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			SaveManager.save_game()
			EventBus.app_lifecycle_paused.emit()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			EventBus.app_lifecycle_resumed.emit()

func set_state(new_state: GameState) -> void:
	if current_state == new_state:
		return
	var prev := current_state
	current_state = new_state
	get_tree().paused = (new_state == GameState.PAUSED)
	EventBus.game_state_changed.emit(prev, new_state)

func load_scene(scene_path: String) -> void:
	get_tree().paused = false
	set_state(GameState.LOADING)
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("GameManager: Failed to load scene '%s' (err=%d)" % [scene_path, err])
		set_state(GameState.MAIN_MENU)
		return
	if scene_path == SCENE_MAIN_MENU:
		set_state(GameState.MAIN_MENU)
	elif scene_path == SCENE_TEST_GROUND:
		set_state(GameState.PLAYING)

func start_new_game() -> void:
	SaveManager.reset_progression_keep_settings()
	SaveManager.save_game()
	load_scene(SCENE_TEST_GROUND)

func continue_game() -> void:
	SaveManager.load_game()
	load_scene(SCENE_TEST_GROUND)

func _on_driving_mode_changed(mode: String) -> void:
	if mode in ["SIMULATION", "SPORT", "ARCADE"]:
		active_driving_mode = mode
		SaveManager.set_setting("driving_mode", mode)
