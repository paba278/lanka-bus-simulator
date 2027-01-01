class_name Face
extends Control
## A face that shows how the passengers feel, from a smile to a scream.

var tone := Color("7ddf7a")
var _v := 0.0
var _on := false

## v: 0 delighted, 1 terrified.
func show_mood(v: float, on: bool) -> void:
	v = lerpf(_v, v, 0.08)
	if absf(v - _v) < 0.002 and on == _on: return
	_v = v
	_on = on
	tone = Color("7ddf7a").lerp(Color("ffd36b"), clampf(v / 0.35, 0.0, 1.0)).lerp(Color("ff5a48"), clampf((v - 0.35) / 0.45, 0.0, 1.0))
	queue_redraw()

func _draw() -> void:
	var r := minf(size.x, size.y) / 2.0
	var c := size / 2.0
	var ink := Color("22190c")
	draw_circle(c, r, tone if _on else Color(1, 1, 1, 0.25))
	var wide := 1.0 + clampf(_v - 0.45, 0.0, 0.5) * 1.5
	for sd in [-1.0, 1.0]:
		var e := c + Vector2(sd * r * 0.36, -r * 0.2)
		if wide > 1.05: draw_circle(e, r * 0.2 * wide, Color.WHITE)
		draw_circle(e, r * 0.12, ink)
		# Brows go up in the middle with fear.
		if _v > 0.25: draw_line(e + Vector2(-r * 0.2 * sd, -r * 0.42), e + Vector2(r * 0.2 * sd, -r * 0.28), ink, r * 0.09)
	if _v > 0.72:
		draw_circle(c + Vector2(0, r * 0.45), r * 0.27, ink)
		return
	var bend := lerpf(0.34, -0.3, clampf(_v / 0.6, 0.0, 1.0)) * r
	var line := PackedVector2Array()
	for k in 11:
		var t := k / 5.0 - 1.0
		line.append(c + Vector2(t * r * 0.45, r * 0.42 + bend * (0.5 - t * t)))
	draw_polyline(line, ink, r * 0.11, true)
