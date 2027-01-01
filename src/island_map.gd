class_name IslandMap
extends Control
## The real map: the coast of Sri Lanka, the real line of every route, its halts and where on the island the bus is.

const SEA := Color("1d4c66")
const LAND := Color("5f8a55")
const SHORE := Color("e6dcb4")
const COSX := 0.9927
var game: Game
var _font: Font
var _tick := 0
var _coast := []
var _roads := []
var _mid := Vector2.ZERO
var _scale := 1.0
var _small := false

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in Roads.COAST: _coast.append(_points(c))
	for r in Roads.ALL: _roads.append(_points(r.line))

static func _points(a: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(0, a.size(), 2): o.append(Vector2(a[i] * COSX, -a[i + 1]))
	return o

func follow(g: Game) -> void:
	game = g
	_tick += 1
	if is_visible_in_tree() and _tick % 15 == 0: queue_redraw()

func at(p: Vector2) -> Vector2: return size / 2.0 + (p - _mid) * _scale
func _all(a: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p in a: o.append(at(p))
	return o

## Leaves out points that would lie on top of each other, whose corners come out as spikes.
static func _thin(a: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array([a[0]])
	for i in range(1, a.size() - 1): if a[i].distance_to(o[-1]) > 7.0: o.append(a[i])
	o.append(a[-1])
	return o

## Where on the island a kilometre of the route is.
static func spot(route: int, km: float) -> Vector2:
	var line: Array = Roads.ALL[route].line
	var kms: Array = Roads.ALL[route].line_km
	for i in range(1, kms.size()):
		if km <= kms[i] or i == kms.size() - 1:
			var t := clampf(inverse_lerp(kms[i - 1], kms[i], km), 0.0, 1.0) if kms[i] > kms[i - 1] else 0.0
			return Vector2(lerpf(line[i * 2 - 2], line[i * 2], t) * COSX, -lerpf(line[i * 2 - 1], line[i * 2 + 1], t))
	return Vector2.ZERO

func _draw() -> void:
	if _font == null: _font = get_theme_font("font", "Label")
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	var k := Route.now
	var box := Rect2(_roads[k][0], Vector2.ZERO)
	for p in _roads[k]: box = box.expand(p)
	_small = maxf(box.size.x, box.size.y) < 0.75
	if _small: box = box.grow(maxf(0.05, maxf(box.size.x, box.size.y) * 0.18))
	else:
		box = Rect2(_coast[0][0], Vector2.ZERO)
		for p in _coast[0]: box = box.expand(p)
		box = box.grow(0.06)
	_mid = box.get_center()
	_scale = minf(size.x / box.size.x, size.y / box.size.y)
	for c in _coast:
		var o := _all(c)
		draw_colored_polygon(o, LAND)
		draw_polyline(o, SHORE, 1.5, true)
	for i in _roads.size(): if i != k: draw_polyline(_all(_roads[i]), Color(1, 1, 1, 0.3), 1.5, true)
	var way := _thin(_all(_roads[k]))
	draw_polyline(way, Color("14181c"), 7.0, true)
	draw_polyline(way, Color("ffd36b"), 4.0, true)
	# The expressway.
	for q in Route.info.express:
		var a := Route.km(Route.info.tolls[0])
		var b := Route.km(Route.info.tolls[1])
		var part := PackedVector2Array([at(spot(k, a))])
		var kms: Array = Roads.ALL[k].line_km
		for i in kms.size(): if kms[i] > a and kms[i] < b: part.append(at(_roads[k][i]))
		part.append(at(spot(k, b)))
		part = _thin(part)
		draw_polyline(part, Color("9b7bff"), 4.0, true)
	var taken := []
	var next: int = game.next if is_instance_valid(game) else -1
	for i in [0, 8, 3, 5, 1, 4, 2, 6, 7]:
		var p := at(spot(k, Route.km(Route.STOPS[i][2])))
		draw_circle(p, 5.0, Color("14181c"), true, -1.0, true)
		draw_circle(p, 3.4, Color("7ddf7a") if next > i else (Color("ffd36b") if next == i else Color.WHITE), true, -1.0, true)
		var t: String = Route.STOPS[i][0]
		var big := 13
		var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, big)
		for to: Vector2 in [Vector2(9, 5), Vector2(-9 - w.x, 5), Vector2(-w.x / 2.0, -9), Vector2(-w.x / 2.0, 19)]:
			var r := Rect2(p + to + Vector2(0, -12), Vector2(w.x, 15))
			if not Rect2(Vector2.ZERO, size).encloses(r) or taken.any(func(o: Rect2) -> bool: return o.intersects(r)): continue
			taken.append(r)
			draw_string_outline(_font, p + to, t, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 5, Color(0, 0, 0, 0.8))
			draw_string(_font, p + to, t, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color.WHITE)
			break
	if is_instance_valid(game) and game.bus:
		var p := at(spot(k, Route.km(game.bus.s)))
		draw_circle(p, 8.0, Color.WHITE, true, -1.0, true)
		draw_circle(p, 6.0, Color("e0483a"), true, -1.0, true)
	if _small:
		# The whole island in the corner, to show where this is.
		var h := 86.0
		var s := h / 4.2
		var o := Vector2(size.x - 30.0, size.y - h / 2.0 - 6.0)
		var c := PackedVector2Array()
		for q in _coast[0]: c.append(o + (q - Vector2(80.75 * COSX, -7.88)) * s)
		draw_colored_polygon(c, LAND.lightened(0.15))
		draw_polyline(c, SHORE, 1.0, true)
		draw_circle(o + (_mid - Vector2(80.75 * COSX, -7.88)) * s, 3.5, Color("e0483a"), true, -1.0, true)
