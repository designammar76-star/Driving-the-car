extends Node
## Top-level game state coordinator, scene router, and Android lifecycle listener.

enum GameState { BOOT, MAIN_MENU, GARAGE, PLAYING, PAUSED, LOADING }

const SCENE_MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const SCENE_WORLD := "res://scenes/world/metropolis_world.tscn"
const SCENE_SETTINGS := "res://scenes/ui/settings_menu.tscn"
const SCENE_GARAGE := "res://scenes/ui/garage_menu.tscn"
const SCENE_WORLD_MAP := "res://scenes/ui/world_map_menu.tscn"
const SCENE_MISSIONS := "res://scenes/ui/missions_menu.tscn"

const REGION_SPAWNS := {
	"metropolis_starter": Vector3(4.0, 0.85, 18.0),
	"mountain_roads": Vector3(-500.0, 0.85, 0.0),
	"coastline": Vector3(0.0, 0.85, 500.0),
	"desert": Vector3(-750.0, 0.85, 0.0),
	"countryside": Vector3(500.0, 0.85, 0.0)
}

var current_state: GameState = GameState.BOOT
var active_driving_mode: String = "SPORT"
var pending_spawn_pos: Vector3 = Vector3(4.0, 0.85, 18.0)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	active_driving_mode = str(SaveManager.get_setting("driving_mode", "SPORT"))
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
	elif scene_path == SCENE_GARAGE:
		set_state(GameState.GARAGE)
	elif scene_path == SCENE_WORLD:
		set_state(GameState.PLAYING)

func travel_to_region(region_id: String) -> void:
	pending_spawn_pos = REGION_SPAWNS.get(region_id, REGION_SPAWNS["metropolis_starter"])
	load_scene(SCENE_WORLD)

func start_new_game() -> void:
	SaveManager.reset_progression_keep_settings()
	SaveManager.save_game()
	pending_spawn_pos = REGION_SPAWNS["metropolis_starter"]
	load_scene(SCENE_WORLD)

func continue_game() -> void:
	SaveManager.load_game()
	load_scene(SCENE_WORLD)

func _on_driving_mode_changed(mode: String) -> void:
	if mode in ["SIMULATION", "SPORT", "ARCADE"]:
		active_driving_mode = mode
		SaveManager.set_setting("driving_mode", mode)
