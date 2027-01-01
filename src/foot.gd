class_name Foot
extends Node
## The driver out of the seat: getting down from the bus, walking about, talking to the police and getting back in.

## From the seat, round the engine cover, down the steps to the front door; places on the bus.
static var WAY: Array: get = _way
static func _way() -> Array: return BusModel.K.way

var g: Game
var me: Person
## seat, leaving, out or entering
var state := "seat"
## The player does the walking; otherwise the police scene does.
var free := false
var yaw := 0.0
var tilt := 0.14
var _step := 0.0

func setup(game: Game) -> void:
	g = game
	me = g.model.driver
	me.role = "you"

## Gets up and leaves by the front door.
func down(then := Callable(), on_own := true) -> void:
	if state != "seat": return
	state = "leaving"
	free = on_own
	g.parked = true
	g.doors = true
	g.look = Vector2.ZERO
	g.model.stand()
	me.speed = 1.35
	_follow(WAY, func() -> void:
		_change_parent(g)
		var q := Route.project(me.position.x, me.position.z, g.bus.s)
		var out := g.model.door_world(0) - Vector3(g.bus.right().x, 0, g.bus.right().y) * 0.75
		q = Route.project(out.x, out.z, q.x)
		out.y = Route.height(q.x) + Marks.ground(q.x, q.y)
		me.speed = 1.2
		me.walk(out, func() -> void:
			state = "out"
			yaw = me.rotation.y
			if then.is_valid(): then.call()))

## Back through the door to the seat.
func up(then := Callable()) -> void:
	if state != "out": return
	state = "entering"
	g.doors = true
	var door := g.model.door_world(0)
	door.y = me.position.y
	me.speed = 1.5
	me.walk(door, func() -> void:
		_change_parent(g.model.body)
		var back := WAY.duplicate()
		back.reverse()
		_follow(back, func() -> void:
			state = "seat"
			free = false
			g.model.sit()
			g.look = Vector2.ZERO
			if then.is_valid(): then.call()))

func _change_parent(to: Node3D) -> void:
	var at := me.global_transform
	me.get_parent().remove_child(me)
	to.add_child(me)
	me.global_transform = at
	me.rotation = Vector3(0, me.rotation.y, 0)
	me.reset_physics_interpolation()

func _follow(way: Array, then: Callable) -> void:
	if way.is_empty():
		then.call()
		return
	me.walk(way[0], _follow.bind(way.slice(1), then))

func near_door() -> bool:
	return state == "out" and me.position.distance_to(g.model.door_world(0)) < 2.6

## wish: right and ahead, as seen by the camera.
func step(dt: float, wish: Vector2, run: bool) -> void:
	if state == "seat": return
	if state != "out" or not free or me.target != null:
		me.step(dt)
	else:
		var f := Vector2(-sin(yaw), -cos(yaw))
		var r := Vector2(cos(yaw), -sin(yaw))
		var go := (f * wish.y + r * wish.x).limit_length()
		if go.length() > 0.1:
			me.speed = 3.4 if run else 1.55
			me.play("run" if run else "walk")
			me._v = go * me.speed
			me.position += Vector3(me._v.x, 0, me._v.y) * dt
			me.rotation.y = lerp_angle(me.rotation.y, atan2(-go.x, -go.y), minf(1.0, dt * 10.0))
		else:
			me._v = Vector2.ZERO
			me.play("idle")
		_keep_out()
	if state == "out":
		var q := Route.project(me.position.x, me.position.z, me.s if me.s else g.bus.s)
		me.s = q.x
		me.d = q.y
		me.position.y = move_toward(me.position.y, Route.height(q.x) + Marks.ground(q.x, q.y), dt * 1.4)
		me.lit(g.world.street(q.x, q.y))
		_step += me.vel().length() * dt
		if _step > 0.72:
			_step = 0.0
			g.sfx("step%d" % randi_range(1, 2), 0.12)

## Not through the bus, other vehicles, walls or posts.
func _keep_out() -> void:
	var at := me.flat()
	for q in _boxes():
		var hit := Crash.overlap_post(q[0], q[1], q[2], q[3], at, 0.3, Vector2.ZERO)
		if hit.size(): at += hit[0] * hit[1]
	for o: World.Solid in g.world.near_solids(me.s, 4.0):
		if o.gone: continue
		if o.hw > 0.0:
			var hit := Crash.overlap_post(o.at, o.yaw, o.hl, o.hw, at, 0.3, Vector2.ZERO)
			if hit.size(): at += hit[0] * hit[1]
		elif at.distance_to(o.at) < o.hl + 0.3: at = o.at + (at - o.at).normalized() * (o.hl + 0.3)
	me.position.x = at.x
	me.position.z = at.y

func _boxes() -> Array:
	var o := [[g.bus.middle(), g.bus.yaw, BusPhysics.HALF_LENGTH, BusPhysics.HALF_WIDTH]]
	for c in g.traffic.cars: if c.active and c.at.distance_squared_to(me.flat()) < 40.0: o.append([c.at, c.yaw, c.length / 2, c.width / 2])
	return o

## Is a place for the camera free of the bus and the shops?
func _open(p: Vector3) -> bool:
	var r := Vector2(p.x, p.z) - g.bus.middle()
	if absf(r.dot(g.bus.right())) < BusPhysics.HALF_WIDTH + 0.25 and absf(r.dot(g.bus.ahead())) < BusPhysics.HALF_LENGTH + 0.25: return false
	var q := Route.project(p.x, p.z, me.s if me.s else g.bus.s)
	return absf(q.y) < 10.4 or Route.yard(q.x, q.y)

var _swing := 0.0
## Where to look from while walking. It swings to the side when the bus is in the way.
func view() -> Transform3D:
	var at := me.get_global_transform_interpolated().origin + Vector3(0, 1.45, 0)
	var foe := g.fight.foe
	var base := yaw
	var far := 3.3 * g.zoom
	if foe:
		# A fight is seen from the side, with both of them in the picture.
		var way := foe.position - me.position
		base = atan2(-way.x, -way.z) + 1.25
		at = at.lerp(foe.get_global_transform_interpolated().origin + Vector3(0, 1.45, 0), 0.5) - Vector3(0, 0.25, 0)
		far = 3.6
	var place := func(turn: float) -> Vector3: return at + Vector3(sin(base + turn) * cos(tilt), sin(tilt), cos(base + turn) * cos(tilt)) * far
	var best := 0.0
	for turn in ([0.0, -2.5, 0.4, -2.1, 0.9, -3.0] if foe else [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.3, -2.3, PI]):
		if _open(place.call(turn)):
			best = turn
			break
	_swing = lerpf(_swing, best, 0.12)
	var x := Transform3D(Basis(), place.call(_swing))
	return x.looking_at(at, Vector3.UP)
