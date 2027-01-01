class_name Fight
extends Node
## Fights between the player's driver and other drivers. They start with a shove; then fists, kicks and guards. Blows need
## time and breath, push people back and daze them; whoever has had enough gives up, and bystanders pull long fights apart.

var g: Game
var foe: Person
var hp := 100.0
var foe_hp := 0.0
var foe_full := 100.0
var blocking := false
## Knocked to the ground and not up again yet.
var fallen := false
var won := 0
var lost := 0
var _cool := 0.0
var _near := 0.0
var _next := 0.0
var _wind := 0.0
var _dazed := 0.0
var _left := false
## Breath left, 0 to 1, for the player and the other.
var breath := 1.0
var foe_breath := 1.0
var _combo := 0
var _combo_t := 0.0
var _long := 0.0
var _kind := ""
var _more := 0
var _foe_guard := 0.0
var _mine_dazed := 0.0
var _circle := 0.0
var _circle_t := 0.0

func on_foot() -> bool: return g.foot.state == "out" and g.foot.free and not fallen and not g.police.talking()

## The driver of a vehicle that was hit, if one is close.
func rival(reach: float) -> Person:
	var best: Person = null
	for p in g.crowd.others:
		if p.role != "driver" or p.doll: continue
		var far := p.flat().distance_to(g.foot.me.flat())
		if far < reach:
			reach = far
			best = p
	return best

func step(dt: float) -> void:
	_pushes(dt)
	_cool -= dt
	_combo_t -= dt
	_mine_dazed -= dt
	breath = minf(1.0, breath + dt * (0.34 if blocking else 0.24))
	foe_breath = minf(1.0, foe_breath + dt * 0.2)
	if foe != null and (not is_instance_valid(foe) or foe.doll): foe = null
	if not on_foot():
		if foe: stop()
		return
	var me := g.foot.me
	if foe == null:
		hp = minf(100.0, hp + 5.0 * dt)
		_near = _near + dt if rival(4.0) else 0.0
		if _near > 2.5: begin(rival(4.0))
		return
	var away := foe.flat().distance_to(me.flat())
	if away > 16.0:
		stop()
		return
	me.pose_arms().pose = "block" if blocking else "guard"
	var still := me.vel().length() < 0.1
	if still: me.face(foe.position, dt, 10.0)
	me.arms.planted = still
	me.arms.tired = 1.0 - breath
	_long += dt
	if _long > 55.0:
		g.toast.emit("People step in and pull the two of you apart", "info")
		g.crowd.later(0.1, ["by_stop"])
		stop()
		return
	_move_foe(dt, away)

func _move_foe(dt: float, away: float) -> void:
	var me := g.foot.me
	_next -= dt
	_dazed -= dt
	_foe_guard -= dt
	_circle_t -= dt
	var arms := foe.pose_arms()
	arms.pose = "block" if _foe_guard > 0.0 else "guard"
	arms.tired = 1.0 - foe_breath
	foe.face(me.position, dt, 10.0)
	foe._v = Vector2.ZERO
	arms.planted = true
	if _wind > 0.0:
		_wind -= dt
		# Steps into the blow.
		if away > 0.8: _shift(foe, (me.flat() - foe.flat()).normalized() * dt * 1.1)
		if _wind <= 0.0: _foe_lands()
		if foe == null: return
	elif _dazed > 0.0: pass
	elif away > 1.2:
		arms.planted = false
		foe.speed = 3.0 if away > 3.0 else 1.5
		foe.play("run" if away > 3.0 else "walk")
		var to := _around(foe.flat(), me.flat())
		foe.face(Vector3(to.x, 0, to.y), dt, 14.0)
		foe._v = (to - foe.flat()).normalized() * foe.speed
		_shift(foe, foe._v * dt)
		return
	elif _next < 0.0 and foe_breath > 0.22:
		if _more <= 0: _more = randi_range(1, 3)
		_more -= 1
		_kind = "shove" if _long < 3.0 else ["jab", "jab", "cross", "hook", "kick", "shove"][randi() % 6]
		_wind = Arms.BLOWS[_kind][1]
		foe_breath -= 0.13
		arms.strike(_kind, _kind == "jab" or (_kind == "hook" and randf() < 0.5))
		_swish(foe)
		_next = Arms.BLOWS[_kind][0] + (randf_range(0.02, 0.2) if _more > 0 else randf_range(0.9, 2.1))
	elif _circle_t < 0.0:
		_circle_t = randf_range(0.5, 1.3)
		_circle = [-1.0, 0.0, 0.0, 1.0][randi() % 4]
	if absf(_circle) > 0.0 and _wind <= 0.0 and _dazed <= 0.0:
		# Shuffles round, looking for an opening.
		var way := (me.flat() - foe.flat()).normalized()
		_shift(foe, Vector2(-way.y, way.x) * _circle * 0.45 * dt)
	if foe: foe.play("idle")

func _swish(p: Person) -> void: g.crash.sfx("swish", _head(p), 0.25)

## Where to go first to reach somebody, round the end of the bus when it is in between.
func _around(from: Vector2, to: Vector2) -> Vector2:
	var b := g.bus
	var box := Crash.corners(b.middle(), b.yaw, BusPhysics.HALF_LENGTH + 0.25, BusPhysics.HALF_WIDTH + 0.25)
	if Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([from, to]), box).is_empty(): return to
	var f := from - b.middle()
	var t := to - b.middle()
	var end := 1.0 if f.dot(b.ahead()) + t.dot(b.ahead()) >= 0.0 else -1.0
	var out := end * (BusPhysics.HALF_LENGTH + 0.9)
	var side := f if f.dot(b.ahead()) * end < BusPhysics.HALF_LENGTH + 0.6 else t
	return b.middle() + b.ahead() * out + b.right() * (signf(side.dot(b.right())) * (BusPhysics.HALF_WIDTH + 0.8))

## Moves someone, but not into the bus.
func _shift(p: Person, by: Vector2) -> void:
	var at := p.flat() + by
	var hit := Crash.overlap_post(g.bus.middle(), g.bus.yaw, BusPhysics.HALF_LENGTH, BusPhysics.HALF_WIDTH, at, 0.3, Vector2.ZERO)
	if hit.size(): at += hit[0] * hit[1]
	var q := Route.project(at.x, at.y, g.bus.s)
	p.position = Vector3(at.x, Route.height(q.x) + Marks.ground(q.x, q.y), at.y)

func begin(p: Person) -> void:
	if p == null or foe or not on_foot(): return
	foe = p
	foe_full = randf_range(65.0, 105.0)
	foe_hp = foe_full
	_near = 0.0
	_next = 1.2
	_wind = 0.0
	_dazed = 0.0
	_long = 0.0
	_more = 0
	foe_breath = 1.0
	_foe_guard = 0.0
	p.mood = "fight"
	p.stop("idle")
	p.pose_arms().pose = "guard"
	g.toast.emit("Fight! Click: punch   E: kick   Q: shove   Right button: block", "bad")
	g.crowd.shout(p, ["dr_fight", "dr_fight2", "dr_pay"], 1.0, true)
	if g.opts.get("rude", true): g.soon(1.5, g.say.bind(["drv_fight", "drv_fight2"][randi() % 2], true))
	g.crowd.gather_round(p)
	if g.police.seen("fight"): g.police.offence("fight", "Fighting in the road", 5000, 14.0)

## They leave each other alone.
func stop() -> void:
	if foe and is_instance_valid(foe):
		foe.pose_arms().pose = "none"
		foe.arms.planted = false
		foe.role = "done"
		foe.mood = "stand"
		foe.play("angry")
	foe = null
	if g.foot.me.arms: g.foot.me.arms.planted = false
	if g.foot.me.arms and not g.police.talking(): g.foot.me.pose_arms().pose = "none"

## kind: a punch if empty; every third in a row is a hook.
func punch(kind := "") -> void:
	if _cool > 0.0 or not on_foot() or _mine_dazed > 0.0: return
	if foe == null: begin(rival(2.6))
	_left = not _left
	if kind == "":
		_combo = _combo + 1 if _combo_t > 0.0 else 1
		kind = ["jab", "cross", "hook"][(_combo - 1) % 3]
		_left = kind != "cross"
	_combo_t = 0.9
	# Out of breath: slow and weak.
	var spent := breath < 0.2
	breath = maxf(0.0, breath - {"jab": 0.08, "cross": 0.12, "hook": 0.17, "kick": 0.22, "shove": 0.12}[kind])
	_cool = Arms.BLOWS[kind][0] * (1.7 if spent else 0.92)
	g.foot.me.pose_arms().strike(kind, _left)
	_swish(g.foot.me)
	if foe:
		if foe.flat().distance_to(g.foot.me.flat()) > 0.95: _shift(g.foot.me, (foe.flat() - g.foot.me.flat()).normalized() * 0.14)
		g.soon(Arms.BLOWS[kind][1], _me_lands.bind(kind, spent))

func _head(p: Person) -> Vector3: return p.position + Vector3(0, 1.55, 0)

## How hard each blow is: least, most, how far it pushes, how long it dazes, and its reach.
const FORCE := {"jab": [5.0, 8.0, 0.05, 0.12, 1.45], "cross": [8.0, 12.0, 0.12, 0.25, 1.5], "hook": [10.0, 16.0, 0.16, 0.45, 1.35], "kick": [9.0, 14.0, 0.42, 0.4, 1.75], "shove": [1.0, 3.0, 0.7, 0.5, 1.35]}

func _me_lands(kind: String, spent: bool) -> void:
	if foe == null or not is_instance_valid(foe) or foe.doll or not on_foot(): return
	var way := foe.flat() - g.foot.me.flat()
	var f: Array = FORCE[kind]
	if way.length() > f[4]: return
	way = way.normalized()
	var hit: float = randf_range(f[0], f[1]) * g.driver_power() * (0.45 if spent else 1.0)
	# Sees some of them coming.
	var held: bool = _foe_guard > 0.0 and kind != "shove"
	if held: hit *= 0.25
	foe_hp -= hit
	_hurt(foe, way, hit, kind, held)
	if not held and kind != "jab":
		_wind = 0.0
		_dazed = f[3]
	if _dazed <= 0.0 and randf() < 0.35: _foe_guard = randf_range(0.5, 1.1)
	if foe_hp <= 0.0: _win(way)
	elif foe_hp < foe_full * 0.2 and randf() < 0.3: _gives_up()
	elif not held and randf() < 0.18: g.crowd.shout(foe, ["dr_ow"], 1.0, true)

func _foe_lands() -> void:
	var way := g.foot.me.flat() - foe.flat()
	var f: Array = FORCE[_kind]
	if way.length() > f[4]: return
	way = way.normalized()
	var held := blocking and _kind != "shove"
	var hit: float = randf_range(f[0], f[1]) * 0.85 * (0.15 if held else 1.0)
	hp -= hit
	_hurt(g.foot.me, way, hit, _kind, held)
	if not held and _kind in ["hook", "kick", "shove"]: _mine_dazed = f[3] * 0.6
	g.shake = maxf(g.shake, 0.05 if held else 0.12 + hit * 0.02)
	if hp <= 0.0: _lose(way)
	elif hit > 9.0 and randf() < 0.3: g.say("drv_ow", true)

func _hurt(p: Person, way: Vector2, hit: float, kind: String, held: bool) -> void:
	_push.append([p, way * (FORCE[kind][2] as float) * (0.4 if held else 1.0) / 0.16, 0.16])
	var at := _head(p) - Vector3(0, 0.45 if kind in ["kick", "shove"] else 0.0, 0)
	if p.arms: p.arms.jolt((0.12 if held else 0.22 + hit * 0.03) * (0.7 if kind == "shove" else 1.0), {"hook": 0.9, "cross": -0.4}.get(kind, 0.15), kind == "kick")
	g.crash.sfx("thud%d" % randi_range(1, 3), at, 0.2 if held else clampf(0.3 + hit * 0.03, 0.3, 0.8))
	if hit > 7.0 and not held and kind in ["cross", "hook"] and g.crash.marks.blood:
		g.crash.burst("drip", at, Vector3(way.x, 0.2, way.y) * 1.5, 0.2)
		p.stain(minf(0.55, p.look.y + 0.05))
## People being pushed back: [who, speed, seconds left].
var _push := []
func _pushes(dt: float) -> void:
	for q in _push.duplicate():
		q[2] -= dt
		if q[2] <= 0.0 or not is_instance_valid(q[0]) or q[0].doll: _push.erase(q)
		else: _shift(q[0], q[1] * minf(dt, q[2] + dt))

## Has had enough: hands down, and off he goes.
func _gives_up() -> void:
	var p := foe
	stop()
	won += 1
	p.stain(minf(0.5, p.look.y + 0.1))
	g.toast.emit("He has had enough and gives up", "good")
	g.crowd.shout(p, ["dr_beat"], 1.0, true)

func _win(way: Vector2) -> void:
	var p := foe
	stop()
	won += 1
	p.mood = "hurt"
	g.crash.knock_down(p, Vector3.ZERO, Vector3(way.x, 0, way.y), 2.6, _head(p))
	g.toast.emit("You knocked the other driver down", "good")
	if g.opts.get("rude", true): g.soon(0.8, g.say.bind("drv_fight2", true))

func _lose(way: Vector2) -> void:
	var p := foe
	stop()
	lost += 1
	hp = 0.0
	fallen = true
	g.foot.free = false
	g.crash.knock_down(g.foot.me, Vector3.ZERO, Vector3(way.x, 0, way.y), 2.6, _head(g.foot.me))
	g.cash -= 2000
	g.toast.emit("You were beaten: he takes Rs. 2,000 for the damage", "bad")
	g.crowd.shout(p, ["dr_win", "dr_pay"], 1.0, true)

## The player's driver is on their feet again.
func back_up() -> void:
	fallen = false
	hp = 45.0
	g.foot.free = true
	g.foot.me.stop("idle")
