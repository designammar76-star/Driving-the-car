extends Control
## Graphics, FPS, controls, language, and audio configuration screen.

@onready var preset_opt: OptionButton = %PresetOption
@onready var fps_opt: OptionButton = %FpsOption
@onready var mode_opt: OptionButton = %DrivingModeOption
@onready var lang_opt: OptionButton = %LanguageOption
@onready var volume_slider: HSlider = %VolumeSlider
@onready var btn_back: Button = %BtnBack

const PRESET_KEYS := ["LOW", "MEDIUM", "HIGH"]
const FPS_KEYS := [30, 60]
const MODE_KEYS := ["SIMULATION", "SPORT", "ARCADE"]
const LANG_KEYS := ["en", "ar"]

func _ready() -> void:
	preset_opt.clear()
	for k in PRESET_KEYS:
		preset_opt.add_item(k)
	preset_opt.selected = maxi(0, PRESET_KEYS.find(GraphicsManager.current_preset))

	fps_opt.clear()
	fps_opt.add_item("30 FPS")
	fps_opt.add_item("60 FPS")
	fps_opt.selected = 1 if GraphicsManager.fps_cap >= 60 else 0

	mode_opt.clear()
	for m in MODE_KEYS:
		mode_opt.add_item(m)
	mode_opt.selected = maxi(0, MODE_KEYS.find(GameManager.active_driving_mode))

	lang_opt.clear()
	lang_opt.add_item("English")
	lang_opt.add_item("العربية")
	var current_lang := str(SaveManager.get_setting("language", "en"))
	lang_opt.selected = 1 if current_lang == "ar" else 0

	volume_slider.value = AudioManager.master_volume

	preset_opt.item_selected.connect(func(i): GraphicsManager.apply_preset(PRESET_KEYS[i]))
	fps_opt.item_selected.connect(func(i): GraphicsManager.set_fps_cap(FPS_KEYS[i]))
	mode_opt.item_selected.connect(func(i): EventBus.driving_mode_changed.emit(MODE_KEYS[i]))
	lang_opt.item_selected.connect(func(i): AndroidBridge.apply_language(LANG_KEYS[i]))
	volume_slider.value_changed.connect(func(v): AudioManager.set_master_volume(v))
	btn_back.pressed.connect(_on_back)

func _on_back() -> void:
	AndroidBridge.vibrate_light()
	SaveManager.save_game()
	get_tree().change_scene_to_file(GameManager.SCENE_MAIN_MENU)
