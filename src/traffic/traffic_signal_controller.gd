extends Node
## Lightweight intersection traffic-light state cycle (zero physics overhead).

enum Phase { GREEN_NS, YELLOW_NS, GREEN_EW, YELLOW_EW }

var current_phase: Phase = Phase.GREEN_NS
var _timer: float = 0.0

const DURATIONS := {
	Phase.GREEN_NS: 12.0,
	Phase.YELLOW_NS: 2.5,
	Phase.GREEN_EW: 12.0,
	Phase.YELLOW_EW: 2.5
}

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= float(DURATIONS[current_phase]):
		_timer = 0.0
		current_phase = ((int(current_phase) + 1) % 4) as Phase

func can_pass_ns() -> bool:
	return current_phase == Phase.GREEN_NS
