extends Node3D
## Object-pooled AI traffic spawner using low-poly traffic_sedan_lowpoly.glb.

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
	var car_scene := load("res://assets/vehicles/traffic_sedan_lowpoly.glb") as PackedScene

	var palette := [
		Color(0.76, 0.79, 0.84),
		Color(0.18, 0.21, 0.26),
		Color(0.64, 0.14, 0.17),
		Color(0.84, 0.65, 0.20),
		Color(0.16, 0.40, 0.56)
	]

	for i in range(count):
		var car := Node3D.new()
		car.name = "TrafficCar_%d" % i
		car.set_script(ai_script)

		if car_scene != null:
			var visual := car_scene.instantiate() as Node3D
			var body := visual.find_child("body_shell", true, false) as MeshInstance3D
			if body != null:
				var m := StandardMaterial3D.new()
				m.albedo_color = palette[i % palette.size()]
				m.metallic = 0.55
				m.roughness = 0.34
				body.material_override = m
			car.add_child(visual)

		var northbound := (i % 2 == 0)
		var lane_x := 4.0 if northbound else -4.0
		var dir_z := -1.0 if northbound else 1.0
		var z_spawn := -280.0 + float(i) * (560.0 / maxf(float(count), 1.0))
		car.position = Vector3(lane_x, 0.0, z_spawn)
		add_child(car)
		car.configure(lane_x, dir_z, 9.5 + float(i % 4) * 1.4, player_vehicle)
		_cars.append(car)
