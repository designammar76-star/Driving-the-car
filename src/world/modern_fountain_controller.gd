extends Node3D
class_name ModernFountainController

## Adds only the water jets and mist around the separately-instanced approved GLB.
## The fountain model itself is placed directly by LandmarkLoader as a standalone asset.

@export_range(1, 12, 1) var jet_count: int = 5
@export_range(4, 32, 1) var particles_per_jet: int = 12
@export_range(0.5, 3.0, 0.1) var jet_radius: float = 1.12
@export_range(0.3, 2.0, 0.01) var jet_origin_height: float = 0.54
@export_range(2.0, 8.0, 0.1) var max_jet_velocity: float = 6.2

var _jet_process_materials: Array[ParticleProcessMaterial] = []
var _elapsed: float = 0.0


func _ready() -> void:
	_create_water_jets()
	_create_mist()


func _process(delta: float) -> void:
	if _jet_process_materials.is_empty():
		return

	_elapsed += delta
	var count := _jet_process_materials.size()
	for index in range(count):
		var phase := _elapsed * 1.35 + TAU * float(index) / float(count)
		var direction := Vector3(
			sin(phase) * 0.22,
			1.0,
			cos(phase * 0.87) * 0.22
		)
		_jet_process_materials[index].direction = direction.normalized()


func _create_water_jets() -> void:
	var droplet_mesh := SphereMesh.new()
	droplet_mesh.radius = 0.065
	droplet_mesh.height = 0.13

	var droplet_material := StandardMaterial3D.new()
	droplet_material.albedo_color = Color(0.48, 0.86, 0.98, 0.78)
	droplet_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	droplet_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	droplet_mesh.material = droplet_material

	for index in range(jet_count):
		var phase := TAU * float(index) / float(jet_count)
		var emitter := GPUParticles3D.new()
		emitter.name = "WaterJet_%02d" % index
		emitter.amount = particles_per_jet
		emitter.lifetime = 1.25
		emitter.emitting = true
		emitter.local_coords = true
		emitter.position = Vector3(
			cos(phase) * jet_radius,
			jet_origin_height,
			sin(phase) * jet_radius
		)
		emitter.visibility_aabb = AABB(Vector3(-5.0, -1.0, -5.0), Vector3(10.0, 9.0, 10.0))

		var process_material := ParticleProcessMaterial.new()
		process_material.direction = Vector3(cos(phase) * 0.18, 1.0, sin(phase) * 0.18).normalized()
		process_material.spread = 7.0
		process_material.initial_velocity_min = max_jet_velocity * 0.68
		process_material.initial_velocity_max = max_jet_velocity
		process_material.gravity = Vector3(0.0, -9.81, 0.0)
		process_material.scale_min = 0.45
		process_material.scale_max = 0.85
		process_material.color = Color(0.48, 0.86, 0.98, 0.78)
		emitter.process_material = process_material
		emitter.draw_pass_1 = droplet_mesh
		add_child(emitter)
		_jet_process_materials.append(process_material)


func _create_mist() -> void:
	var mist := GPUParticles3D.new()
	mist.name = "FountainMist"
	mist.amount = 18
	mist.lifetime = 1.8
	mist.emitting = true
	mist.local_coords = true
	mist.position.y = jet_origin_height + 0.25
	mist.visibility_aabb = AABB(Vector3(-4.0, -1.0, -4.0), Vector3(8.0, 6.0, 8.0))

	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3.UP
	process_material.spread = 75.0
	process_material.initial_velocity_min = 0.25
	process_material.initial_velocity_max = 0.9
	process_material.gravity = Vector3(0.0, -0.8, 0.0)
	process_material.scale_min = 0.25
	process_material.scale_max = 0.55
	process_material.color = Color(0.72, 0.91, 0.97, 0.35)
	mist.process_material = process_material

	var mist_mesh := SphereMesh.new()
	mist_mesh.radius = 0.11
	mist_mesh.height = 0.22
	var mist_material := StandardMaterial3D.new()
	mist_material.albedo_color = Color(0.72, 0.91, 0.97, 0.35)
	mist_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mesh.material = mist_material
	mist.draw_pass_1 = mist_mesh
	add_child(mist)
