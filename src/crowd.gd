class_name Crowd
extends Node3D
## Everyone on foot. They walk, wait and cross; jump out of the way, shout at bad driving, gather round accidents or run
## from them, and drivers whose vehicles were hit get out to argue.

## What people shout. Game.choose keeps the first list from being said too often.
## The only two lines with a swear word; Game.choose lets one through every few minutes at most.
const SWEARS := ["sc_where", "sc_where3"]
const WHERE := ["sc_where2", "sc_where4", "sc_where5"]
const MAD := ["sc_m_slow", "sc_m_see", "sc_m_road", "by_mad", "sc_kill", "sc_licence", "sc_mad", "sc_father"]
const CROSS := ["sc_huk", "sc_huk2", "sc_pal", "sc_pako", "sc_kari", "sc_vesi", "sc_piss", "sc_what", "sc_look"]
const CROSS_W := ["sc_w_huk", "sc_w_kids", "sc_where_w", "sc_where_w2"]
const MAD_W := ["sc_w_see", "sc_w_slow", "sc_w_road", "sc_w_fear", "sc_slow", "sc_bus", "sc_god"]
## How many of the shouts are swearing: men now and then, women hardly ever.
const SWEAR := 0.12
const SCARED := ["sc_jump", "by_run", "sc_mad"]
const SCARED_W := ["sc_near", "sc_god", "sc_w_fear"]

var g: Game
var walkers: Array[Person] = []
var crossers: Array[Person] = []
## Riders thrown off, drivers who got out, and anyone else with no routine to go back to.
var others: Array[Person] = []
## Everyone close enough to matter, gathered afresh each tick.
var near: Array[Person] = []
var _was_red := []
var _later := []
var _quiet := 0.0
var _last := []
var _kept := {}
var _scene := {}
var _tick := 0
var _r := RandomNumberGenerator.new()

func setup(game: Game, count: int) -> void:
	g = game
	_r.randomize()
	for i in Route.CROSSINGS.size(): _was_red.append(false)
	for i in count: walkers.append(_fresh(g.bus.s - 45.0 + _r.randf() * 175.0, 1.0 if i % 5 in [1, 3] else -1.0))

func _fresh(s: float, side: float) -> Person:
	var p := Person.new()
	add_child(p)
	p.setup(People.random_name(_r), Vector3.ZERO, 0.0)
	p.role = "walk"
	p.s = s
	p.d = side * _r.randf_range(7.9, 9.9)
	p.along = 1.0 if _r.randf() < 0.5 else -1.0
	p.nerve = _r.randf_range(0.25, 1.15)
	p.cool = _r.randf() * 2.0
	p.play("walk", 0.0)
	_stroll(p, 0.0)
	p.reset_physics_interpolation()
	return p

func gather() -> void:
	near.clear()
	var at := g.bus.middle()
	var pick := func(list: Array) -> void:
		for p: Person in list: if p.visible and p.flat().distance_squared_to(at) < 2500.0: near.append(p)
	pick.call(walkers); pick.call(crossers); pick.call(others)
	for w in g.waiting: if w.p.flat().distance_squared_to(at) < 2500.0: near.append(w.p)
	pick.call(g.leaving)
	for i in g.world.officers: if g.world.officers[i][0].flat().distance_squared_to(at) < 2500.0: near.append(g.world.officers[i][0])
	for o in g.world.trap_officers: if o[0].flat().distance_squared_to(at) < 2500.0: near.append(o[0])
	if g.police.officer: near.append(g.police.officer)
	if g.foot.state in ["out"]: near.append(g.foot.me)

## People standing or lying in the road, as places along the route.
func on_road() -> Array:
	var o := []
	for p in near: if p.role != "walk" and p.role != "guard" and absf(p.d) < 6.9: o.append(Vector2(p.s, p.d))
	return o

func step(dt: float, t: float) -> void:
	_tick += 1
	_quiet -= dt
	gather()
	_crossing(t)
	for i in walkers.size():
		var p := walkers[i]
		if p.mood == "walk" and p.doll == null:
			var off := p.s - g.bus.s
			if off > 140.0: _move_to(p, g.bus.s - 40.0)
			elif off < -50.0: _move_to(p, g.bus.s + 132.0)
			_stroll(p, dt)
		elif absf(Vector2(p.position.x, p.position.z).distance_to(g.bus.middle())) > 125.0:
			# Someone else takes the place of a person left behind hurt.
			free_person(p)
			walkers[i] = _fresh(g.bus.s + 130.0, signf(p.d) if p.d else 1.0)
	for p in crossers.duplicate(): _go(p, dt)
	for p in others.duplicate():
		_go(p, dt)
		if p.mood != "brawl" and p.flat().distance_to(g.bus.middle()) > 130.0:
			others.erase(p)
			free_person(p)
	for p in walkers: if p.mood != "walk": _go(p, dt)
	for w in g.waiting.duplicate(): _go(w.p, dt)
	for p in g.leaving.duplicate(): _go(p, dt)
	for i in near.size(): if (i + _tick) % 3 == 0 and i < near.size(): _sense(near[i], dt * 3.0)
	for q in _later.duplicate():
		q[0] -= dt
		if q[0] > 0.0: continue
		_later.erase(q)
		if q[2] != null and not is_instance_valid(q[2]): continue
		var who: Person = q[2] if q[2] else _anyone()
		if who: shout(who, q[1], 1.0, true)

func free_person(p: Person) -> void:
	if p.doll: p.doll.drop()
	near.erase(p)
	_kept.erase(p)
	p.queue_free()

func _move_to(p: Person, s: float) -> void:
	p.s = s
	_stroll(p, 0.0)
	p.reset_physics_interpolation()

func _stroll(p: Person, dt: float) -> void:
	# A bus is pulling out of the stand across the pavement: wait for it.
	var b := g.bus
	if dt > 0.0 and p.d < 0.0 and b.d < -5.8 and absf(b.v) > 0.4 and b.s > -9.0 and b.s < 80.0:
		var to := (b.s - p.s) * p.along
		if to > 3.0 and to < 13.0:
			p.play("idle")
			p._v = Vector2.ZERO
			return
	p.play("walk")
	p.s += p.along * p.speed * dt
	p.visible = not Route.closed(p.s)
	p.position = Route.place(p.s, p.d, Marks.ground(p.s, p.d))
	var face := Route.yaw(p.s) + (PI if p.along < 0.0 else 0.0)
	p.rotation.y = lerp_angle(p.rotation.y, face, minf(1.0, dt * 6.0)) if dt > 0.0 else face
	p._v = Vector2(-sin(face), -cos(face)) * p.speed
	if (_tick + p.get_index()) % 8 == 0: p.lit(g.world.street(p.s, p.d))

## Moves anyone who is not simply strolling.
func _go(p: Person, dt: float) -> void:
	if p.doll: return
	p.clock -= dt
	match p.mood:
		"look":
			p.face(g.model.position, dt)
			if p.clock < 0.0: _resume(p)
		"watch":
			if p.target == null:
				if _scene: p.face(_scene.at, dt)
				if p.clock < 0.0 or not _scene or g.bus.middle().distance_to(Vector2(_scene.at.x, _scene.at.z)) > 45.0: _resume(p)
		"argue": _argue(p, dt)
	p.step(dt)

func _crossing(t: float) -> void:
	for i in Route.CROSSINGS.size():
		var red := Route.light(i, t) == 2
		var c: float = Route.CROSSINGS[i]
		if red and not _was_red[i] and absf(c - g.bus.s) < 200.0:
			for k in 6:
				var side := 1.0 if k % 2 else -1.0
				var off := _r.randf_range(-1.3, 1.3)
				var p := Person.new()
				add_child(p)
				p.setup(People.random_name(_r), Route.side(c + off, side * _r.randf_range(8, 9)), Route.yaw(c) + side * PI / 2)
				p.reset_physics_interpolation()
				p.role = "cross"
				p.mood = "cross"
				p.nerve = _r.randf_range(0.2, 0.9)
				p.s = c + off
				p.d = side * 8.5
				crossers.append(p)
				p.walk(Route.side(c + off, -side * 9.0), func() -> void:
					crossers.erase(p)
					free_person(p))
				p.speed = _r.randf_range(1.75, 2.0)
		_was_red[i] = red

# Watching the bus

## Notices the bus: runs from it, or shouts as it tears past.
func _sense(p: Person, dt: float) -> void:
	if p.doll or p.role in ["you", "guard"]: return
	p.cool -= dt
	var b := g.bus
	var fast := b.vel.length()
	var r := p.flat() - b.middle()
	if p.role != "walk" or p.mood != "walk":
		var q := Route.project(p.position.x, p.position.z, b.s)
		p.s = q.x
		p.d = q.y
		p.lit(g.world.street(p.s, p.d))
	if fast < 1.8 or p.mood == "flee": return
	var way := 1.0 if b.v >= 0.0 else -1.0
	var ahead := r.dot(b.ahead()) * way - BusPhysics.HALF_LENGTH
	var side := r.dot(b.right())
	# Where it will pass if it goes on turning like this.
	var off := side + tan(b.steer_angle) / BusPhysics.WHEELBASE * 0.5 * ahead * absf(ahead) if ahead > 0.0 and way > 0.0 else side
	if ahead > -9.0 and ahead < fast * 1.7 + 1.0 and absf(off) < BusPhysics.HALF_WIDTH + 0.6:
		# Seen sooner when looking that way, or when the horn sounds.
		var facing := Vector2(-sin(p.rotation.y), -cos(p.rotation.y)).dot(-r.normalized()) > 0.0
		p.alarm += dt * (1.0 + (1.6 if g.horn else 0.0) + (0.5 if facing else 0.0))
		if p.alarm > p.nerve: _jump(p, off)
		return
	p.alarm = maxf(0.0, p.alarm - dt * 0.6)
	if p.role == "officer" or p.cool > 0.0 or ahead > 3.0 or ahead < -12.5: return
	# How frightening it is: speed, how close, and the engine roaring.
	var gap := maxf(0.0, absf(side) - BusPhysics.HALF_WIDTH)
	var fright := fast / 13.0 * 2.6 / (gap + 0.9)
	if b.throttle > 0.8 and b.accel > 0.5: fright += 0.55
	if g.horn: fright += 0.2
	if fast > 15.0: fright += 0.3
	if fright > 0.75 + p.nerve * 0.25: _outrage(p, fright)

## Runs sideways out of the path.
func _jump(p: Person, off: float) -> void:
	var b := g.bus
	p.alarm = 0.0
	var sd := 1.0 if off >= 0.0 else -1.0
	var goal := Vector2.ZERO
	for turn in 2:
		var to := p.flat() + b.right() * sd * (BusPhysics.HALF_WIDTH + _r.randf_range(1.2, 2.2) - absf(off) if turn == 0 else BusPhysics.HALF_WIDTH + 1.4 + absf(off))
		goal = Route.project(to.x, to.y, b.s)
		# Shops and walls are in the way beyond the pavement, so go the other way.
		if absf(goal.y) < 11.0 or Route.yard(goal.x, goal.y): break
		sd = -sd
	if not Route.yard(goal.x, goal.y): goal.y = clampf(goal.y, -10.9, 10.9)
	_keep(p)
	p.mood = "flee"
	p.walk(Route.place(goal.x + 0.8, goal.y, Marks.ground(goal.x, goal.y)), func() -> void: _stare(p, _r.randf_range(2.5, 4.5)), "sprint")
	g.near_miss(p)
	if _r.randf() < 0.5: shout(p, SCARED_W if p.who.contains("Female") else SCARED, 0.9, _quiet < 1.0)
	p.cool = 1.6

## Stops and tells the driver what they think.
func _outrage(p: Person, fright: float) -> void:
	p.cool = _r.randf_range(9.0, 15.0)
	var said := false
	if _quiet <= 0.0: said = shout(p, _angry(p), clampf(0.7 + fright * 0.2, 0.8, 1.0))
	g.scared_someone(fright)
	if said or _r.randf() < 0.35:
		_keep(p)
		_stare(p, _r.randf_range(2.2, 4.0))

func _angry(p: Person) -> Array:
	var w := p.who.contains("Female")
	if not w and g.may_swear() and _r.randf() < SWEAR: return SWEARS
	if _r.randf() < 0.3:
		if w: return CROSS_W
		return WHERE if _r.randf() < 0.25 and g.time >= g._where_at else CROSS
	return MAD_W if w else MAD

func _stare(p: Person, secs: float) -> void:
	p.mood = "look"
	p.clock = secs
	p.stop("angry" if _r.randf() < 0.7 else "talk")
	if p.cool < 1.0 and _r.randf() < 0.25: later(_r.randf_range(0.4, 1.0), _angry(p), p)

## Remembers what someone was doing, to go back to it.
func _keep(p: Person) -> void:
	if p.mood in ["flee", "look", "watch", "back"]: return
	_kept[p] = [p.target, p.on_arrive, p.speed, p.pace, p.mood]

func _resume(p: Person) -> void:
	var k: Array = _kept.get(p, [])
	_kept.erase(p)
	p.idle = "idle"
	if k.size() and k[0] != null:
		p.mood = k[4]
		p.walk(k[0], k[1])
		p.speed = k[2]
		p.pace = k[3]
	elif p.role == "wait":
		p.mood = "wait"
		p.speed = 1.4
		p.walk(p.home, func() -> void: p.rotation.y = Route.yaw(p.s) - PI / 2)
	elif p.role == "walk":
		p.mood = "back"
		p.speed = _r.randf_range(1.25, 1.6)
		var q := Route.project(p.position.x, p.position.z, g.bus.s)
		var d := (signf(q.y) if q.y else 1.0) * _r.randf_range(8.0, 9.8)
		p.walk(Route.side(q.x + p.along * 1.5, d), func() -> void:
			p.mood = "walk"
			p.s = q.x + p.along * 1.5
			p.d = d
			p.play("walk"))
	else:
		p.mood = "stand"
		p.play("phone" if _r.randf() < 0.5 else "idle")

# Shouting

## Somebody shouts. Gives false if it would be too soon after the last one.
func shout(p: Person, lines: Array, vol := 1.0, force := false) -> bool:
	if _quiet > 0.0 and not force: return false
	# Nobody hit his vehicle: he came to fight about something else.
	if p == g.rival.man: lines = lines.filter(func(n: String) -> bool: return not n in ["dr_pay", "dr_huk"])
	var pick := g.choose(lines)
	if pick == "": return false
	_quiet = _r.randf_range(9.0, 15.0) + g.voice_length(pick)
	g.shout(pick, p.position + Vector3(0, 1.6, 0), vol)
	return true

func later(secs: float, lines: Array, p: Person = null) -> void: _later.append([secs, lines, p])

func _anyone() -> Person:
	var best: Person = null
	for i in 6:
		if near.is_empty(): break
		var p: Person = near[_r.randi() % near.size()]
		if p.doll == null and not p.role in ["you", "guard", "officer"] and (best == null or p.flat().distance_to(g.bus.middle()) < best.flat().distance_to(g.bus.middle())): best = p
	return best

# Accidents

## Something bad has happened: some run, some come to look, some ring the police.
func accident(at: Vector3, victim: Person, bad: bool) -> void:
	_scene = {"at": at}
	var n := 0
	var ran := false
	for p: Person in near.duplicate():
		if p == victim or p.doll or p.role in ["you", "guard", "officer", "driver"] or p.mood in ["flee", "argue", "hurt"]: continue
		if p.role == "wait" and _r.randf() < 0.5: continue
		var from := p.position - at
		from.y = 0.0
		if from.length() > 34.0: continue
		var roll := _r.randf()
		if roll < 0.24 and from.length() < 15.0:
			_keep(p)
			p.mood = "flee"
			var q := Route.project(p.position.x, p.position.z, g.bus.s)
			var away := signf(q.x - Route.project(at.x, at.z, g.bus.s).x)
			p.walk(Route.side(q.x + (away if away else 1.0) * _r.randf_range(12.0, 20.0), signf(q.y) * _r.randf_range(8.2, 9.8)), func() -> void: _stare(p, _r.randf_range(4.0, 8.0)), "sprint")
			if not ran: later(0.5, ["by_run"], p)
			ran = true
		elif roll < 0.78 and n < 7:
			n += 1
			_keep(p)
			p.mood = "watch"
			p.clock = _r.randf_range(18.0, 34.0)
			var a := atan2(from.x, from.z) + _r.randf_range(-0.5, 0.5)
			var spot := at + Vector3(sin(a), 0, cos(a)) * _r.randf_range(2.4, 4.4)
			var q := Route.project(spot.x, spot.z, g.bus.s)
			var r := Vector2(spot.x, spot.z) - g.bus.middle()
			if absf(r.dot(g.bus.right())) < 1.8 and absf(r.dot(g.bus.ahead())) < 6.0: q.y = (signf(q.y) if q.y else 1.0) * 8.0
			var pose: String = ["phone", "sad", "angry", "talk", "sad"][_r.randi() % 5]
			p.walk(Route.place(q.x, q.y, Marks.ground(q.x, q.y)), func() -> void: p.play(pose), "run" if _r.randf() < 0.7 else "walk")
			p.idle = pose
		else:
			_keep(p)
			_stare(p, _r.randf_range(5.0, 12.0))
			p.play("phone" if _r.randf() < 0.4 else "sad")
	if victim:
		later(0.25, ["by_scream"])
		later(1.3, ["by_hit", "by_hit2"])
		if bad and g.opts.get("blood", true): later(4.2, ["by_blood"])
		later(8.0, ["by_police"])
		if bad: g.panic(1.0)
	else:
		later(2.4, MAD)

## People stop to watch a fight, and some cheer it on.
func gather_round(who: Person) -> void:
	for p: Person in near.duplicate():
		if p == who or p.doll or p.mood != "walk" or p.position.distance_to(who.position) > 24.0: continue
		_keep(p)
		_stare(p, _r.randf_range(9.0, 18.0))
		p.play("phone" if _r.randf() < 0.5 else "angry")
	later(1.2, ["by_fight"])
	later(6.0, ["by_stop"])
	later(10.0, ["by_fight"])

## A driver whose vehicle was hit gets out and comes to argue.
func driver_out(c: Traffic.Car) -> void:
	c.called = true
	if others.size() > 10: return
	var x := c.model.global_transform
	if x.basis.y.y < 0.8: return
	var p := Person.new()
	add_child(p)
	p.setup(People.MEN[_r.randi() % People.MEN.size()], x * Vector3(c.width / 2 + 0.5, 0, -0.35), c.yaw + PI / 2)
	p.position.y = Route.height(c.s) + Marks.ground(c.s, c.d + c.width / 2)
	p.reset_physics_interpolation()
	p.role = "driver"
	p.mood = "argue"
	p.home = p.position
	p.nerve = 0.3
	p.clock = 1.2
	p.alarm = 0.0
	p.play("angry")
	others.append(p)

func _argue(p: Person, _dt: float) -> void:
	var b := g.bus
	var r := p.flat() - b.middle()
	var sd := 1.0 if r.dot(b.right()) > 0.0 else -1.0
	var spot := b.middle() + b.right() * sd * (BusPhysics.HALF_WIDTH + 1.0) + b.ahead() * (BusPhysics.HALF_LENGTH - 1.4)
	var away := p.flat().distance_to(spot)
	if b.kmh > 5.0 or away > 40.0:
		p.stop("angry")
		if p.clock < 0.0:
			p.clock = 99.0
			shout(p, ["dr_huk", "dr_pako", "dr_pay"], 1.0, true)
			p.mood = "stand"
		return
	p.face(g.model.position + Vector3(b.ahead().x, 0, b.ahead().y) * 3.9, _dt)
	if away > 1.6 and p.target == null:
		var at := Vector3(spot.x, p.position.y, spot.y)
		p.walk(at, func() -> void: p.play("angry"), "run" if away > 9.0 else "walk")
		if away <= 9.0: p.speed = 1.8
	if p.clock < 0.0:
		p.clock = _r.randf_range(4.5, 7.5)
		p.along += 1.0
		if p.along > 6.0:
			p.mood = "stand"
			p.play("phone")
		else: shout(p, ["dr_huk", "dr_kari", "dr_pako", "dr_blind", "dr_pay", "dr_down", "dr_where"], 1.0, true)

## Back on their feet after being knocked down: limps to the side.
func got_up(p: Person) -> void:
	p.mood = "hurt"
	if p.role == "officer": return
	var q := Route.project(p.position.x, p.position.z, g.bus.s)
	var d := (signf(q.y) if q.y else 1.0) * _r.randf_range(8.0, 9.5)
	p.walk(Route.side(q.x + _r.randf_range(-1.5, 1.5), d), func() -> void:
		p.idle = "sad"
		p.play("sad")
		if p.role != "done": later(0.8, ["dr_blind", "dr_pako"] if p.role == "rider" else _angry(p), p), "limp")
	shout(p, ["dr_beat"] if p.role == "done" else ["dr_huk", "dr_blind"] if p.role == "rider" else _angry(p), 1.0, true)
