class_name Traffic
extends Node3D
## Vehicles that follow, overtake and obey signals and officers, side-road traffic and parked vehicles.
## Once one has been hit it belongs to Crash, until it drives on or is taken away.

const BEHIND := 150.0
const AHEAD := 430.0

class Car:
	var model: Vehicles.Model
	var kind := ""
	var color := ""
	var length := 4.0
	var width := 1.7
	var high := 1.5
	var kg := 1200.0
	## rail (on the main road), cross (side road), parked, police (see Police) or wreck
	var mode := "rail"
	var mode_before := "rail"
	var active := false
	## Where it is, which way it faces and how it moves.
	var at := Vector2.ZERO
	var yaw := 0.0
	var vel := Vector2.ZERO
	var dir := 1
	var lane := 0
	var s := 0.0
	var d := 0.0
	var v := 0.0
	var v0 := 12.0
	## What it does when nobody races it.
	var usual := 0.0
	var a := 0.0
	var turn := 0.0
	## Where along the road it means to stop.
	var halt := INF
	## In a hurry: goes through a red light when nobody is crossing and no officer is there.
	var bold := false
	var stun := 0.0
	var wait := 1.0
	var honk := 0.0
	## Set while the physics has it.
	var body: RigidBody3D
	var hurt := 0.0
	var spoilt := false
	var called := false
	## Side road only: which junction, which way, how far along.
	var j := 0
	var run := 0.0
	var _radius := 0.3

var g: Game
var cars: Array[Car] = []
## Things on the road that are not ordinary traffic: [s, d, half length, half width, speed along the road].
var blockers := []
var _sorted := {1: [], -1: []}
var _parked := {}
var _last_t := -1.0
var _tick := 0
## Oncoming drivers who warn of police: [vehicle, seconds left].
var flashing := []
var _flashed := {}
var _flares: MultiMesh
var _r := RandomNumberGenerator.new()

func setup(game: Game, density: int) -> void:
	g = game
	_r.randomize()
	_flares = MultiMesh.new()
	_flares.transform_format = MultiMesh.TRANSFORM_3D
	_flares.use_colors = true
	_flares.use_custom_data = true
	var quad := QuadMesh.new()
	_flares.mesh = quad
	_flares.instance_count = 8
	for i in 8:
		_flares.set_instance_transform(i, NOWHERE)
		_flares.set_instance_color(i, Color(1.0, 0.97, 0.86, 1.0))
		_flares.set_instance_custom_data(i, Color(Atlas.MARK.halo, 0, 0, 0))
	_flares.custom_aabb = AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)
	var fl := MultiMeshInstance3D.new()
	fl.multimesh = _flares
	fl.material_override = Mats.shared("beam")
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fl)
	var total := 0
	for k in Vehicles.SPECS: total += Vehicles.SPECS[k].share
	for i in density:
		var kind := "car"
		if i == 5: kind = "police_car"
		elif i == 14: kind = "police_bike"
		else:
			var roll := _r.randi() % total
			for k in Vehicles.SPECS:
				roll -= Vehicles.SPECS[k].share
				if roll < 0:
					kind = k
					break
		var c := make(kind)
		c.dir = 1 if i % 2 else -1
		c.lane = 1 if kind in ["tuk", "lorry"] or _r.randf() < 0.4 else 0
		c.v0 = Vehicles.SPECS[kind].top * _r.randf_range(0.85, 1.15)
		c.usual = c.v0
		c.wait = _r.randf_range(1, 5)
		_sorted[c.dir].append(c)
		for t in 12:
			if c.active: break
			_spawn(c, g.bus.s - BEHIND + _r.randf() * (AHEAD + BEHIND))

const NOWHERE := Transform3D(Basis(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001)), Vector3(0, -500, 0))
## Drivers who have just passed the police flash their headlights at the bus coming the other way.
func _warn(dt: float) -> void:
	if _tick % 6 == 0 and flashing.size() < 4:
		for c in _sorted[-1]:
			if not c.active or c.body or c.kind.begins_with("police") or _flashed.has(c): continue
			var off: float = c.s - g.bus.s
			if off < 30.0 or off > 95.0: continue
			for t: float in Route.TRAPS:
				if t > c.s + 5.0 and t - c.s < 420.0:
					_flashed[c] = t
					if _r.randf() < 0.75:
						flashing.append([c, 1.9])
						g.warned_by(c)
					break
	if flashing.is_empty(): return
	for i in 8: _flares.set_instance_transform(i, NOWHERE)
	var n := 0
	for q in flashing.duplicate():
		var c: Car = q[0]
		q[1] -= dt
		var on: bool = fmod(q[1], 0.48) > 0.2 and c.active and c.body == null
		if q[1] <= 0.0 or not c.active or c.body: flashing.erase(q)
		c.model.light.w = fmod(c.model.light.w, 4.0) + (8.0 if on else (0.0 if g.opts.time == "night" else 4.0))
		c.model._put("light", c.model.light)
		if not on or n > 6: continue
		var x: Transform3D = c.model.transform
		var wide := 0.0 if c.kind in ["tuk", "bike"] else c.width / 2 - 0.25
		for sd in ([0.0] if wide == 0.0 else [-1.0, 1.0]):
			_flares.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * (1.6 + absf(c.s - g.bus.s) * 0.045)), x * Vector3(sd * wide, 0.75, -c.length / 2 - 0.3)))
			n += 1

func make(kind: String, color := "", mode := "rail", crew := true) -> Car:
	var sp: Dictionary = Vehicles.SPECS[kind]
	var c := Car.new()
	c.kind = kind
	c.color = color if color != "" else sp.paint[_r.randi() % sp.paint.size()]
	c.mode = mode
	c.model = Vehicles.make(kind, c.color, crew)
	add_child(c.model)
	c.length = sp.L; c.width = sp.W; c.high = sp.H; c.kg = sp.kg
	c._radius = Vehicles.AXLES[kind][0][3]
	cars.append(c)
	return c

## Not allowed on the expressway.
const SLOW := ["tuk", "bike", "police_bike"]

func _spawn(c: Car, s: float) -> void:
	c.active = false
	c.model.hide()
	if s < Route.S_MIN + 15 or s > Route.S_MAX - 15 or absf(s - g.bus.s) < 28: return
	if c.kind in SLOW and Route.closed(s): return
	for o in cars:
		if o != c and o.active and absf(o.s - s) < (o.length + c.length) / 2 + 9 and absf(o.d + c.dir * Route.LANES[c.lane]) < 2.6: return
	if c.spoilt:
		# This one was wrecked and taken away; a sound one takes its place.
		c.model.queue_free()
		c.color = Vehicles.SPECS[c.kind].paint[_r.randi() % Vehicles.SPECS[c.kind].paint.size()]
		c.model = Vehicles.make(c.kind, c.color)
		add_child(c.model)
		c.spoilt = false
		c.hurt = 0.0
		c.called = false
	c.mode = "rail"
	_flashed.erase(c)
	c.halt = INF
	c.bold = false
	c.s = s
	c.d = -c.dir * Route.LANES[c.lane]
	c.v = c.v0 * 0.8
	c.turn = 0.0
	c.stun = 0.0
	c.active = true
	c.model.show()
	place(c)
	c.model.reset_physics_interpolation()

## Puts a vehicle where its route position says.
func place(c: Car, yaw := Route.yaw(c.s) + (PI if c.dir < 0 else 0.0) + c.turn, y := 0.0) -> void:
	c.yaw = yaw
	var p := Route.place(c.s, c.d, y)
	c.at = Vector2(p.x, p.z)
	c.vel = Vector2(-sin(yaw), -cos(yaw)) * c.v
	var b := Basis(Vector3.UP, yaw)
	if absf(c.s - g.bus.s) < 70.0: b = b * Basis(Vector3.RIGHT, atan(Route.slope(c.s) * cos(yaw - Route.yaw(c.s))) + clampf(c.a, -5.0, 3.0) * 0.006)
	c.model.transform = Transform3D(b, p)

## Clears space behind the bus for a police pursuit.
func make_room() -> void:
	for c in cars:
		if c.active and c.mode == "rail" and c.dir > 0 and c.s < g.bus.s - 6 and c.s > g.bus.s - 60: _spawn(c, g.bus.s + AHEAD - _r.randf() * 60)

## Whoever is in the inner lane ahead of a convoy moves over, if there is room.
func give_way(s: float) -> void:
	for c: Car in _sorted[1]:
		if c.active and c.body == null and c.lane == 0 and c.s > s and c.s < s + 110.0 and _clear(c, 1, BusPhysics.HALF_LENGTH, BusPhysics.HALF_WIDTH): c.lane = 1

func police_near(s: float, reach: float) -> bool:
	for c in cars:
		if c.active and c.kind.begins_with("police") and c.mode in ["rail", "police"] and absf(c.s - s) < reach: return true
	return false

func step(dt: float, t: float) -> void:
	_tick += 1
	var bus := g.bus
	var night: bool = g.opts.time == "night"
	_block()
	if _tick % 20 == 0: _park()
	for dir in [1, -1]:
		var row: Array = _sorted[dir]
		# Nearly sorted already, so moving each one into place is quick.
		for i in range(1, row.size()):
			var c: Car = row[i]
			var k := i - 1
			while k >= 0 and row[k].s > c.s:
				row[k + 1] = row[k]
				k -= 1
			row[k + 1] = c
		for i in row.size():
			var c: Car = row[i]
			if c.body: continue
			var off := c.s - bus.s
			# Those that may not use the expressway turn off before it, out of sight behind the toll gates.
			if not c.active or off < -BEHIND - 15 or off > AHEAD + 25 or (c.kind in SLOW and absf(off) > 60.0 and c != g.rival.c and Route.closed(c.s)):
				var front := c.dir < 0 or off < 0 or (not c.active and _r.randf() < 0.5)
				if c.active or (_tick + i) % 10 == 0: _spawn(c, bus.s + (AHEAD - _r.randf() * 60 if front else -BEHIND + _r.randf() * 30))
				continue
			var near := absf(off) < 90.0
			# Those far away think less often; all of them move every tick.
			if near or (_tick + i) % 4 == 0: _think(c, row, i, dt if near else dt * 4.0, t)
			c.v = maxf(0.0, c.v + c.a * dt)
			c.s += c.dir * c.v * dt
			var goal: float = -c.dir * Route.LANES[c.lane]
			var was := c.d
			c.d = move_toward(c.d, goal, minf(1.5, c.v * 0.28) * dt)
			var drift := (c.d - was) / dt
			c.turn = lerp_angle(c.turn, -c.dir * atan2(drift, maxf(c.v, 2.0)), minf(1.0, dt * (0.4 + c.v * 0.4)))
			place(c)
			if near:
				if absf(off) < 60.0: c.model.roll(c.v * dt / c._radius, c.turn * -0.6)
				var side := signf(goal - c.d) * c.dir if absf(goal - c.d) > 0.4 else 0.0
				var blink := fmod(t + i * 0.13, 0.72) < 0.36
				c.model.signals(1.0 if c.a < -0.8 or c.v < 0.2 else 0.0, 1.0 if blink and (side < 0.0 or c.stun > 0.0) else 0.0, 1.0 if blink and (side > 0.0 or c.stun > 0.0) else 0.0)
				if night and (_tick + i) % 4 == 0: c.model.lit(g.world.street(c.s, c.d))
	_side_traffic(dt, t)
	_warn(dt)
	for c in cars.duplicate():
		if not c.active and c.mode != "rail" and not (c.mode == "wreck" and c.mode_before == "rail"):
			c.model.queue_free()
			cars.erase(c)

## Everything unusual that drivers have to stop for.
func _block() -> void:
	blockers.clear()
	for c in cars:
		if not c.active or c.mode in ["rail", "parked"] or absf(c.d) > 8.5 + c.length / 2: continue
		var rel := c.yaw - Route.yaw(c.s)
		blockers.append([c.s, c.d, absf(cos(rel)) * c.length / 2 + absf(sin(rel)) * c.width / 2, absf(sin(rel)) * c.length / 2 + absf(cos(rel)) * c.width / 2, c.vel.length() * cos(rel) if c.mode == "police" else 0.0])
	for p in g.crowd.on_road(): blockers.append([p.x, p.y, 0.6, 0.4, 0.0])

## Decides on speed and lane: the Intelligent Driver Model, with queueing for signals and accidents.
func _think(c: Car, row: Array, i: int, dt: float, t: float) -> void:
	var bus := g.bus
	var target: float = -c.dir * Route.LANES[c.lane]
	var gap := 1000.0
	var lead := c.v0
	var k := i + c.dir
	while k >= 0 and k < row.size():
		var o: Car = row[k]
		k += c.dir
		if not o.active or o.body: continue
		var u := (o.s - c.s) * c.dir
		if u >= 90.0: break
		if u <= 0.0: continue
		var reach := o.width / 2 + c.width / 2 + 0.25
		if absf(o.d - c.d) < reach or absf(o.d - target) < reach:
			gap = u - (o.length + c.length) / 2
			lead = o.v
			break
	for o in blockers:
		var u: float = (o[0] - c.s) * c.dir
		var reach: float = o[3] + c.width / 2 + 0.3
		if u > 0.0 and u < 90.0 and (absf(o[1] - c.d) < reach or absf(o[1] - target) < reach) and u - c.length / 2 - o[2] < gap:
			gap = u - c.length / 2 - o[2]
			lead = maxf(0.0, o[4] * c.dir)
	var rel := bus.yaw - Route.yaw(bus.s)
	var bl := absf(cos(rel)) * BusPhysics.HALF_LENGTH + absf(sin(rel)) * BusPhysics.HALF_WIDTH
	var bw := absf(sin(rel)) * BusPhysics.HALF_LENGTH + absf(cos(rel)) * BusPhysics.HALF_WIDTH
	var ub := (bus.s - c.s) * c.dir
	var br := bw + c.width / 2 + 0.25
	# A bus coming out of the stand pushes in, and they let it.
	if c.dir > 0 and bus.v > 0.5 and bus.d < -6.0 and bus.d > -14.5 and Route.yard(bus.s, -20.0) and bus.s > 0.0: br += 8.0
	if ub > 0.0 and ub < 90.0 and (absf(bus.d - c.d) < br or absf(bus.d - target) < br) and ub - bl - c.length / 2 < gap:
		gap = ub - bl - c.length / 2
		lead = maxf(0.0, bus.v * cos(rel) * c.dir)
	var traffic := gap
	for n in Route.CROSSINGS.size():
		var u: float = (Route.CROSSINGS[n] - c.dir * 4.6 - c.s) * c.dir - c.length / 2
		if n in Route.MANNED and c.dir < 0: u -= Route.SIDE_ROAD + 1.0
		if u < -0.5 or u > 70.0 or (c.bold and not n in Route.MANNED and not _walked(n)): continue
		var on := Route.light(n, t)
		if (on == 2 or (on == 1 and u > c.v * c.v / 7.0)) and u + 1.5 < gap:
			gap = u + 1.5
			lead = 0.0
	var stop := (c.halt - c.s) * c.dir
	if c.halt < INF and stop < 90.0 and stop + 1.5 < gap:
		gap = maxf(0.2, stop + 1.5)
		lead = 0.0
	c.stun = maxf(0.0, c.stun - dt)
	var want := 2.0 + maxf(0.0, c.v * 1.1 + c.v * (c.v - lead) / 4.5)
	c.a = clampf(1.7 * (1.0 - pow(c.v / (c.v0 * ((0.8 if Route.express(c.s) else 0.5) + Route.limit(c.s) * 0.01) if c.v0 == c.usual else c.v0), 4.0) - pow(want / maxf(gap, 0.3), 2.0)), -8.0, 2.0)
	if c.stun > 0.0: c.a = -6.0
	c.honk -= dt
	if traffic < 8.0 and c.v < 2.0 and c.honk < 0.0 and absf(c.s - bus.s) < 60.0:
		c.honk = _r.randf_range(6, 25)
		if _r.randf() < 0.3: g.honked(c)
	c.wait -= dt
	if c.wait < 0.0:
		c.wait = 1.2 + _r.randf()
		var stuck := traffic < 20.0 and lead < c.v0 * 0.6 and gap == traffic
		if (stuck or (c.lane == 0 and c.v0 < 11.0 and traffic > 40.0)) and _clear(c, 1 - c.lane, bl, bw): c.lane = 1 - c.lane

func _walked(n: int) -> bool:
	for p in g.crowd.crossers: if absf(p.s - Route.CROSSINGS[n]) < 5.0: return true
	return false

func _clear(c: Car, lane: int, bl: float, bw: float) -> bool:
	var d: float = -c.dir * Route.LANES[lane]
	for o: Car in _sorted[c.dir]:
		if o == c or not o.active or absf(o.d - d) > 2.4: continue
		var u := (o.s - c.s) * c.dir
		var pad := (o.length + c.length) / 2
		if u > -pad - 7.0 and u < pad + 10.0: return false
	for o in blockers:
		var u: float = (o[0] - c.s) * c.dir
		if absf(o[1] - d) < o[3] + c.width / 2 + 0.3 and u > -8.0 and u < 22.0: return false
	var ub := (g.bus.s - c.s) * c.dir
	var pb := bl + c.length / 2
	return not (absf(g.bus.d - d) < bw + c.width / 2 + 0.3 and ub > -pb - 10.0 and ub < pb + 8.0)

## While an officer holds the main road, side-road vehicles cross.
func _side_traffic(dt: float, t: float) -> void:
	var bus := g.bus
	for i in Route.MANNED:
		var s: float = Route.CROSSINGS[i] + Route.SIDE_ROAD
		if absf(s - bus.s) > 260.0: continue
		var p := Route.light_time(i, t)
		var was := Route.light_time(i, _last_t) if _last_t >= 0.0 else p
		for at in [[25.0, 1], [25.6, -1], [27.0, 1], [28.2, -1]]:
			if was < at[0] and p >= at[0]:
				var c := make(["car", "tuk", "bike", "van", "hatch", "batta"][_r.randi() % 6], "", "cross")
				c.j = i
				c.dir = at[1]
				c.v = 5.0
				c.active = true
				_cross(c)
				c.model.reset_physics_interpolation()
	_last_t = t
	for q in cars:
		if q.mode != "cross" or not q.active: continue
		var s: float = Route.CROSSINGS[q.j] + Route.SIDE_ROAD
		var d := q.dir * (-55.0 + q.run)
		var room := 99.0
		# Wait for anything in the way: the bus or a straggler on the main road.
		if absf(bus.s - s) < 8.5: room = (bus.d - d) * q.dir - 4.5
		if room < -9.0: room = 99.0
		for c in cars:
			if c == q or not c.active: continue
			if c.mode == "cross":
				if c.j == q.j and c.dir == q.dir and c.run > q.run: room = minf(room, c.run - q.run - 5.5)
			elif absf(c.s - s) < c.length / 2 + 2.6:
				var gap := (c.d - d) * q.dir - 3.6
				if gap > -1.5: room = minf(room, gap)
		var before := q.v
		q.v = move_toward(q.v, clampf(room * 0.9, 0.0, 9.0), (7.0 if room < 12.0 else 2.0) * dt)
		q.a = (q.v - before) / dt
		q.run += q.v * dt
		q.model.signals(1.0 if room < 6.0 else 0.0, 0.0, 0.0)
		q.model.roll(q.v * dt / q._radius)
		_cross(q)
		if q.run > 112.0: q.active = false

func _cross(q: Car) -> void:
	q.s = Route.CROSSINGS[q.j] + Route.SIDE_ROAD + q.dir * 1.9
	q.d = q.dir * (-55.0 + q.run)
	place(q, Route.yaw(Route.CROSSINGS[q.j] + Route.SIDE_ROAD) - q.dir * PI / 2, 0.02)

## Parked vehicles exist only near the bus.
func _park() -> void:
	for i in g.world.parking.size():
		var q: Array = g.world.parking[i]
		var off: float = q[2] - g.bus.s
		if _parked.has(i):
			var c: Car = _parked[i]
			if c and c.mode == "parked" and (off < -140.0 or off > 280.0):
				c.active = false
				_parked.erase(i)
			continue
		if off < -120.0 or off > 250.0: continue
		var c := make(q[0], q[1], "parked", false)
		c.s = q[2]; c.d = q[3]
		c.active = true
		place(c, Route.yaw(c.s) + q[4], Marks.ground(c.s, c.d))
		c.model.reset_physics_interpolation()
		c.model.signals(0.0, 0.0, 0.0)
		c.model.light.w = 4.0
		c.model.lit(g.world.street(c.s, c.d) + 0.0001)
		c.model._put("light", c.model.light)
		_parked[i] = c
