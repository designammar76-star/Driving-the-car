extends Node3D
## Sidewalk pedestrian pool strictly capped by GraphicsManager preset budget.

var _peds: Array[Node3D] = []

func _ready() -> void:
	EventBus.graphics_preset_changed.connect(func(_p): _rebuild())
	_rebuild()

func _rebuild() -> void:
	for p in _peds:
		p.queue_free()
	_peds.clear()
	var cap := 0 if GraphicsManager.current_preset == "LOW" else (10 if GraphicsManager.current_preset == "MEDIUM" else 18)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.78, 0.84)
	for i in range(cap):
		var m := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.24
		capsule.height = 1.72
		m.mesh = capsule
		m.material_override = mat
		var side := -13.0 if (i % 2 == 0) else 13.0
		m.position = Vector3(side, 0.90, -100.0 + float(i) * 14.0)
		add_child(m)
		_peds.append(m)

func _process(delta: float) -> void:
	for i in range(_peds.size()):
		var dir := 1.0 if (i % 2 == 0) else -1.0
		_peds[i].position.z += dir * 1.25 * delta
		if _peds[i].position.z > 120.0: _peds[i].position.z = -120.0
		if _peds[i].position.z < -120.0: _peds[i].position.z = 120.0
