extends Node
## Global decoupled signal bus for AETHER DRIVE.

signal game_state_changed(previous_state: int, new_state: int)
signal scene_load_requested(scene_path: String)
signal app_lifecycle_paused()
signal app_lifecycle_resumed()

signal vehicle_telemetry_updated(speed_kmh: float, rpm: float, max_rpm: float, gear: int, fuel_ratio: float)
signal vehicle_camera_cycle_requested()
signal vehicle_headlights_toggled(enabled: bool)
signal driving_mode_changed(mode: String)
signal active_vehicle_changed(vehicle_id: String)
signal player_region_changed(region_id: String)
signal time_of_day_changed(hour_of_day: float)

signal touch_control_changed(control_name: String, value: float)

signal graphics_preset_changed(preset_name: String)
signal language_changed(locale_code: String)
signal save_completed(success: bool, message: String)
signal save_recovered_from_backup()
signal toast_requested(message_key: String, duration_sec: float)

signal vehicle_impact(severity: float, speed_kmh: float, zone: String, world_pos: Vector3)
signal vehicle_damage_updated(overall_ratio: float, zones: Dictionary)
signal tree_impacted(tree_name: String, force: float, snapped: bool)
signal wind_updated(direction: Vector3, strength: float)
