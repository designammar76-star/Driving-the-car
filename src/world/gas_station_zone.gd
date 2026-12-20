extends Area3D
## Starter Gas Station interaction zone — refills player fuel on entry.

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if body == null or not ("_fuel_l" in body):
		return
	var cap := float(body.spec.get("fuel_capacity_l", 62.0))
	body._fuel_l = cap
	AndroidBridge.vibrate_light()
	EventBus.toast_requested.emit("Fuel refilled (100%)", 2.2)
