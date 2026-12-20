extends Label
## Transient on-screen toast connected to EventBus.toast_requested.

var _timer: float = 0.0

func _ready() -> void:
	visible = false
	EventBus.toast_requested.connect(_show_toast)

func _show_toast(message_key: String, duration_sec: float = 2.0) -> void:
	text = tr(message_key)
	visible = true
	_timer = maxf(0.5, duration_sec)

func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		visible = false
