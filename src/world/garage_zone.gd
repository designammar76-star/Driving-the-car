extends Area3D
## Drive-in Starter Garage trigger — saves state and opens Garage UI when parked.

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if body is RigidBody3D and body.linear_velocity.length() < 4.0:
		SaveManager.save_game()
		AndroidBridge.vibrate_light()
		GameManager.load_scene(GameManager.SCENE_GARAGE)
