extends TextureRect
## Analog mobile steering wheel. Drag to steer; release smoothly returns it to center.
@export_range(10.0, 65.0, 1.0) var max_rotation_degrees: float = 38.0
@export_range(0.5, 8.0, 0.1) var return_speed: float = 3.2
var _steer_axis: float = 0.0
var _dragging: bool = false
var _active_touch_index: int = -1
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_load_reference_texture()
func _load_reference_texture() -> void:
	var source_path := "res://assets/ui/steering_wheel_reference.json"
	if not FileAccess.file_exists(source_path):
		push_error("SteeringWheel: reference texture source is missing.")
		return
	var source_data: Variant = JSON.parse_string(FileAccess.get_file_as_string(source_path))
	if typeof(source_data) != TYPE_DICTIONARY:
		push_error("SteeringWheel: reference texture JSON is invalid.")
		return
	var encoded := str(source_data.get("jpeg_base64", ""))
	var image := Image.new()
	if encoded.is_empty() or image.load_jpg_from_buffer(Marshalls.base64_to_raw(encoded)) != OK:
		push_error("SteeringWheel: failed to decode reference texture.")
		return
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x, y)
			var whiteness := minf(color.r, minf(color.g, color.b))
			color.a = 1.0 - smoothstep(0.91, 0.985, whiteness)
			image.set_pixel(x, y, color)
	texture = ImageTexture.create_from_image(image)
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _active_touch_index == -1:
			_active_touch_index = touch.index
			_dragging = true
			accept_event()
		elif not touch.pressed and touch.index == _active_touch_index:
			_release_steering()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _dragging and drag.index == _active_touch_index:
			_apply_drag(drag.relative.x)
			accept_event()
	elif event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mouse_button.pressed
			if not _dragging:
				_release_steering()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_apply_drag((event as InputEventMouseMotion).relative.x)
		accept_event()
func _apply_drag(horizontal_delta: float) -> void:
	var sensitivity := maxf(size.x * 0.48, 1.0)
	_steer_axis = clampf(_steer_axis + horizontal_delta / sensitivity, -1.0, 1.0)
	_publish_steering()
func _process(delta: float) -> void:
	if not _dragging and not is_zero_approx(_steer_axis):
		_steer_axis = move_toward(_steer_axis, 0.0, return_speed * delta)
		_publish_steering()
	rotation = deg_to_rad(-_steer_axis * max_rotation_degrees)
func _release_steering() -> void:
	_dragging = false
	_active_touch_index = -1
func _publish_steering() -> void:
	EventBus.touch_control_changed.emit("steering_axis", _steer_axis)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_PREDELETE:
		_release_steering()
		_steer_axis = 0.0
		_publish_steering()
