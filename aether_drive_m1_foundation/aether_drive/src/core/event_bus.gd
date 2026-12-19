extends Node
## Global decoupled signal bus for AETHER DRIVE.
## Keeps UI, physics, world streaming, economy, and save systems independent.

# Game Flow & Lifecycle
signal game_state_changed(previous_state: int, new_state: int)
signal scene_load_requested(scene_path: String)
signal app_lifecycle_paused()
signal app_lifecycle_resumed()

# Vehicle Telemetry (M2+ binds real physics controller; M1 uses test feed)
signal vehicle_telemetry_updated(speed_kmh: float, rpm: float, max_rpm: float, gear: int, fuel_ratio: float)
signal vehicle_camera_cycle_requested()
signal vehicle_headlights_toggled(enabled: bool)
signal driving_mode_changed(mode: String)

# Controls
signal touch_control_changed(control_name: String, value: float)

# Settings & Persistence
signal graphics_preset_changed(preset_name: String)
signal language_changed(locale_code: String)
signal save_completed(success: bool, message: String)
signal save_recovered_from_backup()

# Notifications
signal toast_requested(message_key: String, duration_sec: float)
