extends Node
## Lightweight audio bus controller for engine, SFX, ambience, and UI.

var master_volume: float = 0.85
var sfx_volume: float = 0.90
var ambient_volume: float = 0.65

func _ready() -> void:
	master_volume = float(SaveManager.get_setting("master_volume", 0.85))
	sfx_volume = float(SaveManager.get_setting("sfx_volume", 0.90))
	ambient_volume = float(SaveManager.get_setting("ambient_volume", 0.65))
	_apply_bus_volume("Master", master_volume)

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume("Master", master_volume)
	SaveManager.set_setting("master_volume", master_volume)

func _apply_bus_volume(bus_name: String, linear_value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear_value <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear_value, 0.001)))
