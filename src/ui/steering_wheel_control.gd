extends TextureRect
## Multi-turn virtual steering wheel; 540-degree travel reaches full steering lock.

@export_range(360.0, 900.0, 30.0) var steering_lock_degrees: float = 540.0
@export_range(0.5, 8.0, 0.1) var return_speed: float = 3.2
@export_range(0.0, 0.12, 0.005) var steering_dead_zone: float = 0.025

var _steering_sensitivity: float = 1.0
var _wheel_angle_radians: float = 0.0
var _steer_axis: float = 0.0
var _dragging: bool = false
var _active_touch_index: int = -1
var _mouse_dragging: bool = false


func _ready() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("get_setting"):
		_steering_sensitivity = normalize_sensitivity(
			float(save_manager.call("get_setting", "steering_sensitivity", 1.0))
		)
	mouse_filter = Control.MOUSE_FILTER_STOP
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pivot_offset = size * 0.5
	_update_wheel_visual()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size * 0.5
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_PREDELETE:
		_cancel_steering()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_cancel_steering()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.index == _active_touch_index and touch.canceled:
			_cancel_steering()
			accept_event()
		elif touch.pressed and _active_touch_index == -1:
			_active_touch_index = touch.index
			_begin_drag()
			accept_event()
		elif not touch.pressed and touch.index == _active_touch_index:
			_end_drag()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _dragging and drag.index == _active_touch_index:
			_apply_drag(drag.relative.x)
			accept_event()
	elif event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			if mouse_button.pressed:
				_mouse_dragging = true
				_begin_drag()
			else:
				_mouse_dragging = false
				_end_drag()
			accept_event()
	elif event is InputEventMouseMotion and _mouse_dragging:
		_apply_drag((event as InputEventMouseMotion).relative.x)
		accept_event()


func _begin_drag() -> void:
	_dragging = true


func _end_drag() -> void:
	_dragging = false
	_active_touch_index = -1


func _cancel_steering() -> void:
	_dragging = false
	_mouse_dragging = false
	_active_touch_index = -1
	_wheel_angle_radians = 0.0
	_steer_axis = 0.0
	_publish_steering()
	_update_wheel_visual()


func _apply_drag(horizontal_delta: float) -> void:
	# One full wheel revolution equals 1.25 control widths of horizontal travel.
	var pixels_per_revolution := maxf(size.x * 1.25, 120.0)
	var angle_delta := (horizontal_delta / pixels_per_revolution) * TAU * _steering_sensitivity
	var lock_radians := deg_to_rad(maxf(steering_lock_degrees, 360.0))
	_wheel_angle_radians = clampf(_wheel_angle_radians + angle_delta, -lock_radians, lock_radians)
	_steer_axis = apply_dead_zone(_wheel_angle_radians / lock_radians, steering_dead_zone)
	_publish_steering()


func _process(delta: float) -> void:
	if not _dragging and not is_zero_approx(_wheel_angle_radians):
		_wheel_angle_radians = move_toward(_wheel_angle_radians, 0.0, return_speed * delta)
		var lock_radians := deg_to_rad(maxf(steering_lock_degrees, 360.0))
		_steer_axis = apply_dead_zone(_wheel_angle_radians / lock_radians, steering_dead_zone)
		_publish_steering()
	_update_wheel_visual()


func _update_wheel_visual() -> void:
	rotation = -_wheel_angle_radians


static func normalize_sensitivity(value: float) -> float:
	return clampf(value, 0.5, 1.5)


static func apply_dead_zone(axis_value: float, dead_zone: float) -> float:
	var clamped_axis := clampf(axis_value, -1.0, 1.0)
	var threshold := clampf(dead_zone, 0.0, 0.95)
	var magnitude := absf(clamped_axis)
	if magnitude <= threshold:
		return 0.0
	var rescaled := (magnitude - threshold) / maxf(1.0 - threshold, 0.001)
	return signf(clamped_axis) * clampf(rescaled, 0.0, 1.0)


func _publish_steering() -> void:
	# PREDELETE can be delivered after the control has left the SceneTree.
	# Check membership before get_tree(), which asserts for detached nodes.
	if not is_inside_tree():
		return
	var event_bus := get_tree().root.get_node_or_null("EventBus")
	if event_bus != null and event_bus.has_signal("touch_control_changed"):
		event_bus.emit_signal("touch_control_changed", "steering_axis", _steer_axis)
