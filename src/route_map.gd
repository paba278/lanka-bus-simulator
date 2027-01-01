class_name RouteMap
extends Control
## The route drawn from above: the road, the sea, halts, signals and where the bus is. Small, it turns with the bus and
## shows what is near; full, it shows the whole route from left to right with every halt named.

const SEA := Color("2f7fa8")
const GREEN := Color("3f7d45")
const TOWN := Color(1, 1, 1, 0.07)
const ROAD := Color("e9e4d4")
const DONE := Color("7ddf7a")
const WARM := Color("ffd36b")
const RED := Color("e0483a")
const LIGHTS := [Color("4fd16a"), Color("ffc23c"), Color("ff4a3a")]
const GAP := 20.0

var full := false
## The whole route in little space, for the menu.
var brief := false
## Metres from top to bottom of the small map.
var span := 330.0
var game: Game
var _route := -1
var _road := PackedVector2Array()
var _font: Font
var _tick := 0
# How metres are put on the screen: turned by _turn round _from, which is drawn at _to.
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _turn := 0.0
var _scale := 1.0

func _init(whole := false) -> void:
	full = whole
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Draws it again now and then; the small one has to follow the bus more closely.
func follow(g: Game) -> void:
	game = g
	_tick += 1
	if is_visible_in_tree() and _tick % (10 if full else 2) == 0: queue_redraw()

static func ground(s: float, d: float) -> Vector2:
	var p := Route.place(s, d)
	return Vector2(p.x, p.z)

func at(p: Vector2) -> Vector2: return _to + (p - _from).rotated(_turn) * _scale
func spot(s: float, d := 0.0) -> Vector2: return at(ground(s, d))

func _learn() -> void:
	_route = Route.now
	_road = PackedVector2Array()
	var s := Route.S_MIN
	while s <= Route.S_MAX:
		_road.append(ground(s, 0.0))
		s += GAP

func _line(a: float, b: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	var i := maxi(0, ceili((a - Route.S_MIN) / GAP))
	o.append(spot(a))
	while i < _road.size() and Route.S_MIN + i * GAP < b:
		o.append(at(_road[i]))
		i += 1
	o.append(spot(b))
	return o

## A piece of country beside the road, from d0 to d1 metres right of it.
func _strip(a: float, b: float, d0: float, d1: float, c: Color, lo: float, hi: float) -> void:
	a = maxf(a, lo)
	b = minf(b, hi)
	if b - a < 1.0: return
	var s := a
	while s < b - 0.5:
		var e := minf(b, s + 40.0)
		# On the inside of a bend the four corners can cross over; triangles cannot.
		var p := [spot(s, d0), spot(e, d0), spot(e, d1), spot(s, d1)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			var x: Vector2 = p[t[1]] - p[t[0]]
			var y: Vector2 = p[t[2]] - p[t[0]]
			if absf(x.cross(y)) > 1.0: draw_primitive(PackedVector2Array([p[t[0]], p[t[1]], p[t[2]]]), PackedColorArray([c, c, c]), PackedVector2Array())
		s = e

func _draw() -> void:
	if not full: draw_rect(Rect2(Vector2.ZERO, size), Color("1c2329"))
	if _font == null: _font = get_theme_font("font", "Label")
	if _route != Route.now: _learn()
	var lo := Route.STOPS[0][2] - 90.0 as float
	var hi := Route.STOPS[8][2] + 90.0 as float
	var s := game.bus.s if is_instance_valid(game) and game.bus else -1e9
	if full:
		# The way from first to last halt runs from left to right.
		var a := ground(lo, 0)
		var b := ground(hi, 0)
		_turn = -(b - a).angle()
		_from = Vector2.ZERO
		_to = Vector2.ZERO
		_scale = 1.0
		var box := Rect2(at(a), Vector2.ZERO)
		for p in _line(lo, hi): box = box.expand(p)
		_scale = minf((size.x - (70.0 if brief else 110.0)) / box.size.x, (size.y - (84.0 if brief else 132.0)) / maxf(60.0, box.size.y))
		_to = size / 2.0 - box.get_center() * _scale
	else:
		if s < -1e8: return
		_scale = size.y / span
		_turn = game.bus.yaw
		_from = game.bus.middle()
		_to = Vector2(size.x / 2.0, size.y * 0.7)
		lo = maxf(Route.S_MIN + 1.0, s - span)
		hi = minf(Route.S_MAX - 1.0, s + span)
	var wide := 260.0 if full else 400.0
	for q in Route.info.dense: _strip(q[0], q[1], -70.0, 70.0, TOWN, lo, hi)
	_strip(Route.PADDY0, Route.PADDY1, -wide * 0.6, -14.0, Color(GREEN, 0.75), lo, hi)
	for q in Route.info.leafy: _strip(q[0], q[1], -45.0, 45.0, Color(GREEN, 0.4), lo, hi)
	for q in Route.info.sea: _strip(q[0], q[1], 14.0, wide, SEA, lo, hi)
	if Route.CANAL_S > lo and Route.CANAL_S < hi:
		draw_line(spot(Route.CANAL_S, -wide * 0.7), spot(Route.CANAL_S, wide * 0.7), SEA, maxf(4.0, Route.CANAL_HALF * 2.0 * _scale))
	if lo < Route.YARD1 and (full or s < Route.YARD1 + span):
		draw_colored_polygon(PackedVector2Array([spot(Route.YARD0, -7), spot(Route.YARD1, -7), spot(Route.YARD1, Route.YARD_D), spot(Route.YARD0, Route.YARD_D)]), Color(0.62, 0.66, 0.7, 0.55))
	var w := 7.0 if full else maxf(5.0, Route.ROAD_HALF * 2.0 * _scale)
	for c: float in Route.CROSSINGS:
		if c > lo and c < hi: draw_line(spot(c + Route.SIDE_ROAD, -60), spot(c + Route.SIDE_ROAD, 60), Color(ROAD, 0.3), w * 0.55)
	draw_polyline(_line(lo, hi), Color("14181c"), w + 4.0, true)
	draw_polyline(_line(lo, hi), ROAD if full else Color("aeb4b8"), w, true)
	for q in Route.info.express: if q[1] > lo and q[0] < hi: draw_polyline(_line(maxf(lo, q[0]), minf(hi, q[1])), Color("9b7bff"), w, true)
	if s > lo + 1.0:
		if full: draw_polyline(_line(lo, minf(s, hi)), DONE, w, true)
		# The way to go.
		else: draw_polyline(_line(s, hi), Color("2f7fe0"), w * 0.75, true)
	for i in Route.CROSSINGS.size():
		var c: float = Route.CROSSINGS[i]
		if c > lo and c < hi: draw_circle(spot(c, 0.0 if full else -14.0), 4.0 if full else 5.0, LIGHTS[Route.light(i, game.time if s > -1e8 else 0.0)], true, -1.0, true)
	if Route.SHRINE > lo and Route.SHRINE < hi:
		var p := spot(Route.SHRINE, -22.0 if not full else -40.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(6, 4), p + Vector2(-6, 4)]), WARM)
	if not full: for c in game.traffic.cars:
		if c.active and c.at.distance_squared_to(_from) < span * span * 0.6: 
			draw_circle(at(c.at), 3.6, Color("14181c"))
			draw_circle(at(c.at), 2.5, Color("ff9d3c") if c.kind.contains("bus") else Color("f2efe6"))
	var last := 0.0
	for q in Route.info.limits:
		# Where the limit changes, on both maps.
		if q[0] > lo and q[0] < hi:
			var p := spot(q[0], 0.0) + Vector2(0, 22.0 if fmod(last, 2.0) < 1.0 else -22.0) if full else spot(q[0], -20.0)
			_limit(p, q[1], 9.5)
		last += 1.0
	var next: int = game.next if s > -1e8 else -1
	var ends := [-99.0, -99.0]
	for i in 9:
		var a: float = Route.STOPS[i][2]
		if a < lo or a > hi: continue
		var p := spot(a, -3.0 if full else -6.0)
		var c := WARM if i == next else (DONE if next > i else Color.WHITE)
		if i == next: draw_circle(p, 11.0 + sin(game.time * 4.0) * 1.5, Color(WARM, 0.35), true, -1.0, true)
		draw_circle(p, 7.5, Color("14181c"), true, -1.0, true)
		draw_circle(p, 5.5, c, true, -1.0, true)
		if full:
			var up := i % 2 == 0
			var y := size.y * 0.5 + (-1.0 if up else 1.0) * (size.y * 0.5 - (17.0 if brief else 28.0))
			draw_line(p + Vector2(0, -9 if up else 9), Vector2(p.x, y + (16.0 if up else -20.0)), Color(1, 1, 1, 0.28), 1.0)
			if brief:
				# In little space a name that would run into the one before is left out; the island beside it has them too.
				var half := _font.get_string_size(Route.STOPS[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2.0
				var x := clampf(p.x, half + 3.0, size.x - half - 3.0)
				if x - half < ends[i % 2] + 6.0: continue
				ends[i % 2] = x + half
			_text(Vector2(p.x, y - 6 + (8 if brief and not up else 0)), Route.STOPS[i][0], 12 if brief else 16, c)
			if not brief: _text(Vector2(p.x, y + 11), Route.STOPS[i][1], 13, Color(1, 1, 1, 0.7))
		elif i == next: _text(p + Vector2(0, -13), Route.STOPS[i][0], 14, WARM)
	if s > -1e8: _bus(at(game.bus.middle()), 0.0 if not full else _turn - game.bus.yaw)
	if not full and next >= 0 and Route.STOPS[next][2] > s + size.y * 0.7 / _scale - 10.0:
		_text(Vector2(size.x / 2.0, 17), "%s  %d m" % [Route.STOPS[next][0], roundi(Route.STOPS[next][2] - s)], 14, WARM)

func _bus(p: Vector2, turn: float) -> void:
	var shape := PackedVector2Array([Vector2(0, -12), Vector2(8, 9), Vector2(0, 5), Vector2(-8, 9)])
	for i in 4: shape[i] = p + shape[i].rotated(turn)
	draw_colored_polygon(shape, RED)
	shape.append(shape[0])
	draw_polyline(shape, Color.WHITE, 1.8, true)

func _limit(p: Vector2, kmh: int, r: float) -> void: sign_at(self, _font, p, kmh, r)

func _text(p: Vector2, t: String, big: int, c: Color) -> void:
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	p.x = clampf(p.x - w / 2.0, 3.0, maxf(3.0, size.x - w - 3.0))
	draw_string_outline(_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 5, Color(0, 0, 0, 0.75))
	draw_string(_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, big, c)

## A round speed limit sign.
static func sign_at(on: Control, font: Font, p: Vector2, kmh: int, r: float) -> void:
	on.draw_circle(p, r, Color("d3242a"), true, -1.0, true)
	on.draw_circle(p, r * 0.76, Color.WHITE, true, -1.0, true)
	var big := int(r * 1.05)
	var t := str(kmh)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	on.draw_string(font, p + Vector2(-w / 2.0, big * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color("15181b"))
