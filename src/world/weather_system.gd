extends Node
## Dynamic mobile weather controller affecting visibility, lighting, road wetness, and tire grip.

enum Weather { CLEAR, CLOUDY, LIGHT_RAIN, HEAVY_RAIN, FOG, THUNDERSTORM }

@export var world_env: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var player_vehicle: Node

const WEATHER_PARAMS := {
	Weather.CLEAR:        {"grip": 1.00, "wetness": 0.00, "fog": 0.0012, "sun_mult": 1.00},
	Weather.CLOUDY:       {"grip": 0.96, "wetness": 0.08, "fog": 0.0032, "sun_mult": 0.68},
	Weather.LIGHT_RAIN:   {"grip": 0.78, "wetness": 0.55, "fog": 0.0055, "sun_mult": 0.52},
	Weather.HEAVY_RAIN:   {"grip": 0.64, "wetness": 0.90, "fog": 0.0085, "sun_mult": 0.36},
	Weather.FOG:          {"grip": 0.88, "wetness": 0.25, "fog": 0.0145, "sun_mult": 0.55},
	Weather.THUNDERSTORM: {"grip": 0.60, "wetness": 1.00, "fog": 0.0105, "sun_mult": 0.28}
}

var current_weather: Weather = Weather.CLEAR
var current_wetness: float = 0.0

func set_weather(w: Weather) -> void:
	current_weather = w
	var p: Dictionary = WEATHER_PARAMS.get(w, WEATHER_PARAMS[Weather.CLEAR])
	current_wetness = float(p["wetness"])

	if player_vehicle != null and "_surface_grip_mult" in player_vehicle:
		player_vehicle._surface_grip_mult = float(p["grip"])

	if world_env != null and world_env.environment != null:
		world_env.environment.fog_enabled = true
		world_env.environment.fog_density = float(p["fog"])

	if sun_light != null:
		sun_light.light_energy = clampf(1.0 * float(p["sun_mult"]), 0.15, 1.5)

static func get_grip_for_weather(w: Weather) -> float:
	return float(WEATHER_PARAMS.get(w, WEATHER_PARAMS[Weather.CLEAR])["grip"])
