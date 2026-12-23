extends Control
## Mobile driving HUD: analog wheel, independent hold pedals and live telemetry.

@onready var speed_label: Label = %SpeedValue
@onready var gear_label: Label = %GearValue
@onready var rpm_bar: ProgressBar = %RpmBar
@onready var fuel_bar: ProgressBar = %FuelBar
@onready var btn_pause: Button = %BtnPause
@onready var btn_cam: Button = %BtnCamera
@onready var btn_lights: Button = %BtnLights
@onready var btn_gas: Button = %BtnThrottle
@onready var btn_brake: Button = %BtnBrake
@onready var btn_handbrake: Button = %BtnHandbrake
@onready var mode_label: Label = %ModeBadge

var headlights_on: bool = false
var _held_actions: Array[String] = []


func _ready() -> void:
	EventBus.vehicle_telemetry_updated.connect(_on_telemetry)
	EventBus.driving_mode_changed.connect(_on_driving_mode_changed)
	btn_pause.pressed.connect(_on_pause_pressed)
	btn_cam.pressed.connect(func(): EventBus.vehicle_camera_cycle_requested.emit())
	btn_lights.pressed.connect(_on_lights_pressed)

	_bind_hold_button(btn_gas, "throttle")
	_bind_hold_button(btn_brake, "brake")
	_bind_hold_button(btn_handbrake, "handbrake")

	_refresh_mode_label()
	_on_telemetry(0.0, 900.0, 7500.0, 1, 1.0)


func _bind_hold_button(btn: Button, action_name: String) -> void:
	btn.button_down.connect(func():
		if not _held_actions.has(action_name):
			_held_actions.append(action_name)
		AndroidBridge.vibrate_light()
		Input.action_press(action_name)
		EventBus.touch_control_changed.emit(action_name, 1.0)
	)
	btn.button_up.connect(func(): _release_action(action_name))


func _release_action(action_name: String) -> void:
	Input.action_release(action_name)
	_held_actions.erase(action_name)
	EventBus.touch_control_changed.emit(action_name, 0.0)


func _release_all_controls() -> void:
	for action_name in _held_actions.duplicate():
		_release_action(action_name)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_PREDELETE:
		_release_all_controls()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_release_all_controls()


func _refresh_mode_label() -> void:
	mode_label.text = GameManager.active_driving_mode + "  |  " + GraphicsManager.current_preset


func _on_driving_mode_changed(_mode: String) -> void:
	_refresh_mode_label()


func _on_telemetry(speed_kmh: float, rpm: float, max_rpm: float, gear: int, fuel_ratio: float) -> void:
	speed_label.text = "%d" % roundi(absf(speed_kmh))
	gear_label.text = "R" if gear < 0 else ("N" if gear == 0 else str(gear))
	rpm_bar.max_value = maxf(max_rpm, 1000.0)
	rpm_bar.value = clampf(rpm, 0.0, rpm_bar.max_value)
	fuel_bar.value = clampf(fuel_ratio * 100.0, 0.0, 100.0)


func _on_lights_pressed() -> void:
	headlights_on = not headlights_on
	AndroidBridge.vibrate_light()
	EventBus.vehicle_headlights_toggled.emit(headlights_on)


func _on_pause_pressed() -> void:
	_release_all_controls()
	AndroidBridge.vibrate_light()
	GameManager.load_scene(GameManager.SCENE_MAIN_MENU)
