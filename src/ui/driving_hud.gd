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
@onready var steering_wheel: Control = %SteeringWheel
@onready var steering_buttons: Control = %SteeringButtons
@onready var btn_steer_left: Button = %BtnSteerLeft
@onready var btn_steer_right: Button = %BtnSteerRight
@onready var btn_steering_mode: Button = %BtnSteeringMode

var headlights_on: bool = false
var _held_actions: Array[String] = []
var _steering_mode: String = "WHEEL"
var _steer_left_held: bool = false
var _steer_right_held: bool = false
var _tilt_neutral_x: float = 0.0
var _tilt_axis: float = 0.0


func _ready() -> void:
	EventBus.vehicle_telemetry_updated.connect(_on_telemetry)
	EventBus.driving_mode_changed.connect(_on_driving_mode_changed)
	btn_pause.pressed.connect(_on_pause_pressed)
	btn_cam.pressed.connect(func(): EventBus.vehicle_camera_cycle_requested.emit())
	btn_lights.pressed.connect(_on_lights_pressed)
	btn_steering_mode.pressed.connect(_cycle_steering_mode)
	btn_steer_left.button_down.connect(func(): _set_steer_button(true, true))
	btn_steer_left.button_up.connect(func(): _set_steer_button(true, false))
	btn_steer_right.button_down.connect(func(): _set_steer_button(false, true))
	btn_steer_right.button_up.connect(func(): _set_steer_button(false, false))
	_steering_mode = _normalize_steering_mode(str(SaveManager.get_setting("steering_mode", "WHEEL")))
	_set_steering_mode(_steering_mode, false)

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
	_steer_left_held = false
	_steer_right_held = false
	_tilt_axis = 0.0
	_publish_steering_axis(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_PREDELETE:
		_release_all_controls()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_release_all_controls()




func _process(delta: float) -> void:
	if _steering_mode != "TILT":
		return
	var sensor := Input.get_gravity()
	if sensor.length_squared() < 1.0:
		sensor = Input.get_accelerometer()
	if sensor.length_squared() < 1.0:
		_tilt_axis = move_toward(_tilt_axis, 0.0, 3.0 * delta)
		btn_steering_mode.text = "TILT*"
	else:
		var raw_axis := (sensor.x - _tilt_neutral_x) / 4.2
		var target_axis := clampf(raw_axis, -1.0, 1.0)
		var alpha := 1.0 - exp(-8.0 * delta)
		_tilt_axis = lerpf(_tilt_axis, target_axis, alpha)
		btn_steering_mode.text = "TILT"
	_publish_steering_axis(_tilt_axis)


func _normalize_steering_mode(mode: String) -> String:
	var normalized := mode.to_upper()
	if normalized == "TOUCH":
		return "WHEEL"
	return normalized if normalized in ["WHEEL", "BUTTONS", "TILT"] else "WHEEL"


func _cycle_steering_mode() -> void:
	var modes := ["WHEEL", "BUTTONS", "TILT"]
	var current_index := modes.find(_steering_mode)
	_set_steering_mode(modes[(current_index + 1) % modes.size()], true)
	AndroidBridge.vibrate_light()


func _set_steering_mode(mode: String, persist: bool) -> void:
	_steer_left_held = false
	_steer_right_held = false
	_tilt_axis = 0.0
	_publish_steering_axis(0.0)
	_steering_mode = _normalize_steering_mode(mode)
	steering_wheel.visible = _steering_mode == "WHEEL"
	steering_buttons.visible = _steering_mode == "BUTTONS"
	btn_steering_mode.text = _steering_mode
	if _steering_mode == "TILT":
		var sensor := Input.get_gravity()
		if sensor.length_squared() < 1.0:
			sensor = Input.get_accelerometer()
		_tilt_neutral_x = sensor.x
	if persist:
		SaveManager.set_setting("steering_mode", _steering_mode)
		SaveManager.save_game()


func _set_steer_button(is_left: bool, pressed: bool) -> void:
	if _steering_mode != "BUTTONS":
		return
	if is_left:
		_steer_left_held = pressed
	else:
		_steer_right_held = pressed
	_publish_steering_axis(float(_steer_right_held) - float(_steer_left_held))


func _publish_steering_axis(value: float) -> void:
	if EventBus.has_signal("touch_control_changed"):
		EventBus.touch_control_changed.emit("steering_axis", clampf(value, -1.0, 1.0))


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
