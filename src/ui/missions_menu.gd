extends Control
## Chapters 1-5 Missions Hub wired to MissionStateMachine and SaveManager.

@onready var mission_list: VBoxContainer = %MissionList
@onready var btn_back: Button = %BtnBack

var _fsm := preload("res://src/gameplay/mission_state_machine.gd").new()

func _ready() -> void:
	btn_back.pressed.connect(func(): AndroidBridge.vibrate_light(); GameManager.load_scene(GameManager.SCENE_MAIN_MENU))
	_fsm.load_catalog()
	_refresh()

func _refresh() -> void:
	for c in mission_list.get_children():
		c.queue_free()
	var ar := (TranslationServer.get_locale() == "ar")
	for m in _fsm.catalog:
		var mid := str(m["id"])
		var st := _fsm.get_mission_state(mid, SaveManager.data)
		var labels: Array[String] = ["LOCKED", "AVAILABLE", "ACTIVE", "COMPLETED", "FAILED"]
		var st_label: String = labels[int(st)]
		var title := str(m["title_ar"] if ar else m["title_en"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 54)
		btn.text = "Ch.%d  %s  |  $%d  |  %s" % [int(m["chapter"]), title, int(m["reward_money"]), st_label]
		btn.disabled = (st == _fsm.State.LOCKED or st == _fsm.State.COMPLETED)
		btn.pressed.connect(func():
			AndroidBridge.vibrate_light()
			if _fsm.start_mission(mid, SaveManager.data):
				SaveManager.save_game()
				GameManager.travel_to_region(str(m.get("region", "metropolis_starter")))
		)
		mission_list.add_child(btn)
