extends Node
## Versioned, atomic, checksum-validated local save manager.
## Uses write-to-temp -> backup rotation -> rename to avoid corruption on crash.

const SAVE_PATH := "user://aether_save.json"
const SAVE_BACKUP_PATH := "user://aether_save.bak.json"
const SAVE_TMP_PATH := "user://aether_save.tmp.json"
const SCHEMA_VERSION := 1

var data: Dictionary = {}

func _ready() -> void:
	load_game()

static func create_default_save() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"player": {
			"money": 15000,
			"reputation": 0,
			"chapter": 1,
			"active_vehicle_id": "aether_starter_sedan"
		},
		"garage": {
			"owned_vehicles": [
				{
					"id": "aether_starter_sedan",
					"paint_hex": "#2A5C8F",
					"rim_id": "stock_17",
					"engine_level": 0,
					"brake_level": 0,
					"handling_level": 0,
					"condition": 1.0
				}
			]
		},
		"missions": {
			"completed_ids": [],
			"active_id": "ch1_first_ignition"
		},
		"unlocked_regions": ["metropolis_starter"],
		"settings": {
			"graphics_preset": "MEDIUM",
			"fps_cap": 30,
			"steering_mode": "WHEEL",
			"steering_sensitivity": 1.0,
			"driving_mode": "SPORT",
			"language": "en",
			"master_volume": 0.85,
			"sfx_volume": 0.90,
			"ambient_volume": 0.65,
			"haptics_enabled": true
		}
	}

static func compute_checksum(payload_json: String) -> String:
	return payload_json.sha256_text()

func save_game(target_path: String = SAVE_PATH) -> bool:
	var payload := JSON.stringify(data)
	var envelope := {
		"version": SCHEMA_VERSION,
		"checksum": compute_checksum(payload),
		"payload": payload
	}
	var encoded := JSON.stringify(envelope)

	var tmp_path := target_path + ".tmp"
	var bak_path := target_path + ".bak"

	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		_emit_eb("save_completed", [false, "Cannot open temp save file"])
		return false
	f.store_string(encoded)
	f.flush()
	f.close()

	# Rotate previous valid file to backup before replacing primary
	if FileAccess.file_exists(target_path):
		DirAccess.copy_absolute(
			ProjectSettings.globalize_path(target_path),
			ProjectSettings.globalize_path(bak_path)
		)

	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path(target_path)
	)
	var ok := (err == OK)
	if ok and not FileAccess.file_exists(bak_path):
		DirAccess.copy_absolute(
			ProjectSettings.globalize_path(target_path),
			ProjectSettings.globalize_path(bak_path)
		)
	_emit_eb("save_completed", [ok, "OK" if ok else "Rename error %d" % err])
	return ok

func load_game(target_path: String = SAVE_PATH) -> bool:
	var bak_path := target_path + ".bak"
	var parsed := _try_read_and_validate(target_path)
	if not parsed.is_empty():
		data = _migrate_if_needed(parsed)
		return true

	# Attempt automatic recovery from backup
	var backup := _try_read_and_validate(bak_path)
	if not backup.is_empty():
		data = _migrate_if_needed(backup)
		_emit_eb("save_recovered_from_backup")
		save_game(target_path)
		return true

	# Clean fallback
	data = create_default_save()
	return false

func _try_read_and_validate(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_string(path)
	if raw.is_empty():
		return {}
	var envelope_parser := JSON.new()
	if envelope_parser.parse(raw) != OK:
		return {}
	var env: Variant = envelope_parser.data
	if typeof(env) != TYPE_DICTIONARY:
		return {}
	if not env.has("checksum") or not env.has("payload"):
		return {}
	var payload: String = str(env["payload"])
	if compute_checksum(payload) != str(env["checksum"]):
		return {}
	var payload_parser := JSON.new()
	if payload_parser.parse(payload) != OK:
		return {}
	var parsed_payload: Variant = payload_parser.data
	if typeof(parsed_payload) != TYPE_DICTIONARY:
		return {}
	return parsed_payload

func _migrate_if_needed(loaded: Dictionary) -> Dictionary:
	var defaults := create_default_save()
	for k in defaults.keys():
		if not loaded.has(k):
			loaded[k] = defaults[k]
	if typeof(loaded["settings"]) == TYPE_DICTIONARY:
		for sk in defaults["settings"].keys():
			if not loaded["settings"].has(sk):
				loaded["settings"][sk] = defaults["settings"][sk]
	loaded["schema_version"] = SCHEMA_VERSION
	return loaded

func get_setting(key: String, default_value: Variant) -> Variant:
	if data.has("settings") and data["settings"].has(key):
		return data["settings"][key]
	return default_value

func set_setting(key: String, value: Variant) -> void:
	if not data.has("settings"):
		data["settings"] = {}
	data["settings"][key] = value

func reset_progression_keep_settings() -> void:
	var saved_settings: Dictionary = data.get("settings", {}).duplicate(true)
	data = create_default_save()
	if not saved_settings.is_empty():
		data["settings"] = saved_settings


func _emit_eb(sig: String, args: Array = []) -> void:
	if is_inside_tree():
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null and eb.has_signal(sig):
			eb.callv("emit_signal", [sig] + args)
