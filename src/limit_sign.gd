class_name LimitSign
extends Control
## The speed limit here, as the round sign, which swells for a moment when it changes.

var kmh := 0
var _big := 0.0

func show_limit(v: int) -> void:
	if v != kmh:
		_big = 1.0 if kmh else 0.0
		kmh = v
		queue_redraw()
	elif _big > 0.0:
		_big = maxf(0.0, _big - 0.012)
		queue_redraw()

func _draw() -> void:
	RouteMap.sign_at(self, get_theme_font("font", "Label"), size / 2.0, kmh, minf(size.x, size.y) * (0.42 + 0.12 * absf(sin(_big * PI * 3.0))))
