extends Node
## Android platform adapter: safe-area insets, haptic vibration, locale sync.

func _ready() -> void:
	var locale: String = str(SaveManager.get_setting("language", "en"))
	apply_language(locale, false)

func vibrate_light() -> void:
	if not bool(SaveManager.get_setting("haptics_enabled", true)):
		return
	if OS.has_feature("android"):
		Input.vibrate_handheld(20)

func vibrate_impact(duration_ms: int = 55) -> void:
	if not bool(SaveManager.get_setting("haptics_enabled", true)):
		return
	if OS.has_feature("android"):
		Input.vibrate_handheld(clampi(duration_ms, 15, 180))

func get_safe_area_margins() -> Dictionary:
	var screen_size := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return {"left": 24, "right": 24, "top": 12, "bottom": 12}
	return {
		"left": maxi(int(safe.position.x), 20),
		"right": maxi(int(screen_size.x - safe.end.x), 20),
		"top": maxi(int(safe.position.y), 12),
		"bottom": maxi(int(screen_size.y - safe.end.y), 12)
	}

func apply_language(locale_code: String, persist: bool = true) -> void:
	var code := "ar" if locale_code == "ar" else "en"
	TranslationServer.set_locale(code)
	if persist:
		SaveManager.set_setting("language", code)
		SaveManager.save_game()
	EventBus.language_changed.emit(code)
