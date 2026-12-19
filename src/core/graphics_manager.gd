extends Node
## Scalable Android graphics quality controller (LOW / MEDIUM / HIGH).
## Matches Phase 1 performance budgets and avoids runtime stalls.

const PRESETS := {
	"LOW": {
		"render_scale": 0.75,
		"msaa_3d": Viewport.MSAA_DISABLED,
		"shadow_size": 1024,
		"shadow_enabled": false,
		"target_fps": 30,
		"view_distance": 350.0,
		"max_traffic": 8
	},
	"MEDIUM": {
		"render_scale": 0.90,
		"msaa_3d": Viewport.MSAA_2X,
		"shadow_size": 1024,
		"shadow_enabled": true,
		"target_fps": 30,
		"view_distance": 600.0,
		"max_traffic": 16
	},
	"HIGH": {
		"render_scale": 1.00,
		"msaa_3d": Viewport.MSAA_4X,
		"shadow_size": 2048,
		"shadow_enabled": true,
		"target_fps": 60,
		"view_distance": 950.0,
		"max_traffic": 24
	}
}

var current_preset: String = "MEDIUM"
var fps_cap: int = 30

func _ready() -> void:
	var saved_preset: String = SaveManager.get_setting("graphics_preset", "MEDIUM")
	var saved_fps: int = int(SaveManager.get_setting("fps_cap", 30))
	apply_preset(saved_preset, false)
	set_fps_cap(saved_fps, false)

func apply_preset(preset_name: String, persist: bool = true) -> void:
	var key := preset_name.to_upper()
	if not PRESETS.has(key):
		key = "MEDIUM"
	var cfg: Dictionary = PRESETS[key]
	current_preset = key

	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = float(cfg["render_scale"])
		vp.msaa_3d = int(cfg["msaa_3d"])

	RenderingServer.directional_shadow_atlas_set_size(int(cfg["shadow_size"]), false)

	if persist:
		SaveManager.set_setting("graphics_preset", key)
		SaveManager.save_game()
	EventBus.graphics_preset_changed.emit(key)

func set_fps_cap(target_fps: int, persist: bool = true) -> void:
	fps_cap = 60 if target_fps >= 60 else 30
	Engine.max_fps = fps_cap
	if persist:
		SaveManager.set_setting("fps_cap", fps_cap)
		SaveManager.save_game()

func get_current_config() -> Dictionary:
	return PRESETS.get(current_preset, PRESETS["MEDIUM"])
