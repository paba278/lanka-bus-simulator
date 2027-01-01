class_name Brawl
extends Node
## What other buses are up to: crews fighting over turns at the roadside, and pairs of buses racing each other past.

var g: Game
## Seconds of driving until the next fight, and until the next race.
var next_fight := 25.0
var next_duel := 45.0
var fights := 0
var duels := 0
var blows := 0
var buses: Array[Traffic.Car] = []
var men := []
## Two buses that are racing: [vehicle, its usual speed].
var pack := []
var _pack_t := 0.0
var _clock := 0.0
var _blow := 0.0
var _turn := 0
var _said := false
## Blows on their way: [seconds left, who is hit, by whom, kind].
var _due := []

func setup(game: Game) -> void:
	g = game
	next_fight = randf_range(12.0, 30.0)
	next_duel = randf_range(40.0, 70.0)

func step(dt: float) -> void:
	if g.bus.kmh > 14.0 and g.opts.traffic > 0:
		next_fight -= dt
		next_duel -= dt
	if buses.is_empty():
		if next_fight <= 0.0:
			next_fight = 4.0
			if start(g.bus.s + randf_range(150.0, 210.0)): next_fight = randf_range(30.0, 60.0)
	else: _fight(dt)
	if pack.is_empty():
		if next_duel <= 0.0 and not g.rival.busy() and not g.police.busy() and g.foot.state == "seat":
			next_duel = 10.0
			if duel(): next_duel = randf_range(45.0, 80.0)
	else: _race(dt)

# Fights

## Two buses stopped at the far kerb, and their drivers at each other on the pavement.
func start(s: float) -> bool:
	if buses.size() or s < 120.0 or s > Route.STOPS[8][2] - 40.0 or absf(s - Route.CANAL_S) < 50.0 or Route.closed(s) or Route.cliff(s).x > 0.0: return false
	for c in Route.CROSSINGS: if absf(c - s) < 45.0: return false
	for c in g.traffic.cars: if c.active and absf(c.s - s) < 18.0 and c.d > 2.6: return false
	for k in 2:
		var c := g.traffic.make("bus", str((randi() % 2) * 2 + k), "stopped")
		c.dir = -1
		c.s = s + (6.6 if k else -6.6)
		c.d = 5.45 - k * 0.25
		c.turn = 0.05 if k else 0.0
		c.active = true
		g.traffic.place(c)
		c.model.reset_physics_interpolation()
		c.model.signals(0.0, 1.0, 1.0)
		buses.append(c)
	for k in 2:
		var p := Person.new()
		g.crowd.add_child(p)
		p.setup(People.MEN[randi() % People.MEN.size()], Route.side(s + (0.55 if k else -0.55), 8.5), Route.yaw(s) + (0.0 if k else PI))
		p.reset_physics_interpolation()
		p.role = "crew"
		p.mood = "brawl"
		p.cool = 999.0
		p.s = s
		p.d = 8.5
		p.pose_arms().pose = "guard"
		p.arms.planted = true
		men.append(p)
		g.crowd.others.append(p)
	_clock = randf_range(28.0, 45.0)
	_blow = 0.5
	_said = false
	_due.clear()
	fights += 1
	return true

func _ok(p) -> bool: return is_instance_valid(p) and p.doll == null and p.mood == "brawl"

func _fight(dt: float) -> void:
	var off := buses[0].s - g.bus.s
	if off < -110.0 or off > 330.0:
		_away()
		return
	if men.is_empty(): return
	if not _ok(men[0]) or not _ok(men[1]):
		_part()
		return
	_clock -= dt
	_blow -= dt
	var a: Person = men[0]
	var b: Person = men[1]
	a.face(b.position, dt, 10.0)
	b.face(a.position, dt, 10.0)
	# Keep within arm's length of each other.
	var gap := b.flat() - a.flat()
	var push := gap.normalized() * (gap.length() - 1.1) * minf(1.0, dt * 2.5) * 0.5
	a.position += Vector3(push.x, 0, push.y)
	b.position -= Vector3(push.x, 0, push.y)
	for q in _due.duplicate():
		q[0] -= dt
		if q[0] > 0.0: continue
		_due.erase(q)
		var hard: float = {"shove": 0.3, "jab": 0.3, "kick": 0.5}.get(q[3], 0.55)
		q[1].arms.jolt(hard, {"hook": 0.9, "cross": -0.4}.get(q[3], 0.15), q[3] == "kick")
		var way: Vector2 = (q[1].flat() - q[2].flat()).normalized() * (0.4 if q[3] in ["shove", "kick"] else 0.12)
		q[1].position += Vector3(way.x, 0, way.y)
		blows += 1
		if absf(off) < 60.0: g.crash.sfx("thud%d" % randi_range(1, 3), q[1].position + Vector3(0, 1.4, 0), 0.3)
	if _blow < 0.0 and off < 130.0:
		if randf() < 0.4: _turn = 1 - _turn
		var kind: String = ["shove", "jab", "jab", "cross", "hook", "kick"][randi() % 6]
		men[_turn].arms.strike(kind, randf() < 0.5)
		_due.append([Arms.BLOWS[kind][1], men[1 - _turn], men[_turn], kind])
		_blow = Arms.BLOWS[kind][0] + randf_range(0.05, 0.9)
	if absf(off) < 45.0 and not _said:
		_said = true
		g.shout(g.choose(["rv_turn", "rv_mine"]), a.position + Vector3(0, 1.6, 0), 0.9)
		g.toast.emit("Two bus crews are fighting over whose turn it is", "info")
		_watchers(a)
	# Only ends once somebody has been there to see it.
	if _clock < 0.0 and absf(off) < 60.0: _finish()

## People stop to look, without a word.
func _watchers(p: Person) -> void:
	for q: Person in g.crowd.near.duplicate():
		if q.mood != "walk" or q.doll or q.position.distance_to(p.position) > 18.0: continue
		g.crowd._keep(q)
		q.mood = "watch"
		q.clock = 14.0
		q.stop("phone")
		q.face(p.position, 1.0, 1.0)

## One of them goes down.
func _finish() -> void:
	var k := randi() % 2
	var p: Person = men[k]
	var o: Person = men[1 - k]
	var way := (p.flat() - o.flat()).normalized()
	p.mood = "hurt"
	g.crash.knock_down(p, Vector3.ZERO, Vector3(way.x, 0, way.y), 2.2, p.position + Vector3(0, 1.5, 0))
	_part()

func _part() -> void:
	for p in men:
		if not is_instance_valid(p): continue
		if p.arms:
			p.arms.pose = "none"
			p.arms.planted = false
		if _ok(p):
			p.mood = "stand"
			p.play("angry")
	men.clear()
	_due.clear()

func _away() -> void:
	for p in men:
		if is_instance_valid(p):
			g.crowd.others.erase(p)
			g.crowd.free_person(p)
	men.clear()
	_due.clear()
	for c in buses: c.active = false
	buses.clear()

# Races

## Two other buses come up from behind, neck and neck.
func duel() -> bool:
	var t := g.traffic
	t.make_room()
	for k in 2:
		var c := t.make("bus", str((randi() % 2) * 2 + k))
		c.dir = 1
		c.lane = k
		c.v0 = 19.0
		c.bold = true
		t._sorted[1].append(c)
		t._spawn(c, g.bus.s - 62.0 - k * 15.0)
		if not c.active: continue
		c.v = maxf(g.bus.v, 9.0)
		pack.append([c, 11.0])
	if pack.is_empty(): return false
	_pack_t = 0.0
	duels += 1
	return true

func _race(dt: float) -> void:
	var was := _pack_t
	_pack_t += dt
	var lead: float = -INF
	for q in pack: if q[0].active and q[0].body == null: lead = maxf(lead, q[0].s)
	for q in pack.duplicate():
		var c: Traffic.Car = q[0]
		if not c.active or c.body or absf(c.s - g.bus.s) > 230.0 or _pack_t > 50.0:
			c.v0 = q[1]
			c.bold = false
			pack.erase(q)
			continue
		# The one behind always finds a little more.
		c.v0 = clampf(g.bus.v + 5.0, 13.0, 19.5) + (1.6 if c.s < lead - 1.0 else 0.0)
		if absf(c.s - g.bus.s) < 40.0 and fmod(was, 4.0) > fmod(_pack_t, 4.0): g.honked(c)
	if was < 5.0 and _pack_t >= 5.0: g.toast.emit("Two buses are racing each other: mind your side", "info")
