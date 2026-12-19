extends Control
## Zero-SubViewport vector minimap displaying player marker & cardinal landmarks.

@export var player_path: NodePath

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var sz := size
	var center := sz * 0.5
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.07, 0.11, 0.82), true)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.0, 0.83, 1.0, 0.35), false, 1.5)
	# Crosshair road lines
	draw_line(Vector2(center.x, 4), Vector2(center.x, sz.y - 4), Color(0.4, 0.45, 0.52, 0.55), 2.0)
	draw_line(Vector2(4, center.y), Vector2(sz.x - 4, center.y), Color(0.4, 0.45, 0.52, 0.55), 2.0)
	# Starter garage pin (cyan) & gas station pin (amber)
	draw_circle(center + Vector2(-12, 8), 3.0, Color(0.0, 0.83, 1.0))
	draw_circle(center + Vector2(12, -8), 3.0, Color(1.0, 0.69, 0.12))
	# Player arrow at center
	draw_circle(center, 4.0, Color(1.0, 1.0, 1.0))
