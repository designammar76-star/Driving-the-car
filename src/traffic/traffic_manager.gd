extends Node3D
## Object-pooled traffic spawner capped by GraphicsManager preset budget.

@export var player_vehicle: Node3D
var _cars: Array[Node3D] = []

func _ready() -> void:
	EventBus.graphics_preset_changed.connect(func(_p): _rebuild_pool())
	_rebuild_pool()

func _rebuild_pool() -> void:
	for c in _cars:
		c.queue_free()
	_cars.clear()

	var cfg := GraphicsManager.get_current_config()
	var count := int(cfg.get("max_traffic", 12))
	var ai_script := preload("res://src/traffic/traffic_vehicle_ai.gd")

	var mat_body := StandardMaterial3D.new()
	mat_body.roughness = 0.35
	mat_body.metallic = 0.65

	var palette := [
		Color(0.75, 0.78, 0.82),
		Color(0.18, 0.20, 0.24),
		Color(0.62, 0.14, 0.16),
		Color(0.84, 0.64, 0.18),
		Color(0.16, 0.38, 0.54)
	]

	for i in range(count):
		var car := Node3D.new()
		car.name = "TrafficCar_%d" % i
		car.set_script(ai_script)

		var body := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.82, 1.32, 4.35)
		body.mesh = box
		body.position = Vector3(0.0, 0.72, 0.0)
		var m := mat_body.duplicate() as StandardMaterial3D
		m.albedo_color = palette[i % palette.size()]
		body.material_override = m
		car.add_child(body)

		var northbound := (i % 2 == 0)
		var lane_x := 4.0 if northbound else -4.0
		var dir_z := -1.0 if northbound else 1.0
		var z_spawn := -280.0 + float(i) * (560.0 / maxf(float(count), 1.0))
		car.position = Vector3(lane_x, 0.0, z_spawn)
		add_child(car)
		car.configure(lane_x, dir_z, 9.5 + float(i % 4) * 1.4, player_vehicle)
		_cars.append(car)
