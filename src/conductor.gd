class_name Conductor
extends Node
## The conductor: rides on the footboard of the back door holding the rail, gets down at stops to call people in,
## bangs on the side to go, and shouts all the way.

## Places on the bus: on the step, and beside the back door.
static var STEP: Vector3: get = _step
static var KERB: Vector3: get = _kerb
static func _step() -> Vector3: return BusModel.K.step
static func _kerb() -> Vector3: return BusModel.K.kerb
static func calls() -> Array: return [1, 2, 3, 4].map(func(n: int) -> String: return "con_call%s%d" % [Route.info.tag, n])
const CROWDED := 30
## A real conductor, recorded on a real bus: move to the front, there is more room in the middle.
const REAL := ["con_real1", "con_real2", "con_real3", "con_real4", "con_real5", "con_real6", "con_real7"]
## People on board to squeeze up for the next ones.
const SOME := 8

var g: Game
var me: Person
## 0 on the step, 1 on the pavement.
var down := 0.0
var _next := 1.5
var _fare := 14.0
var _lean := 0.0

func setup(game: Game) -> void:
	g = game
	me = g.model.conductor

func say(lines: Array) -> void:
	var n := g.choose(lines)
	if n != "": _next = g.say(n)

## Once under way: up to the front, and the fares.
func move_in() -> void: say(REAL if g.riders.size() >= SOME else ["con_real_money", "con_fare1"])

func step(dt: float) -> void:
	_next -= dt
	_fare -= dt
	var b := g.bus
	var out: bool = g.doors and b.kmh < 1.0 and not g.finished and g.at_stop() and not g._served
	var was := down
	down = move_toward(down, 1.0 if out else 0.0, dt * (1.0 if out else 1.7))
	var ground := KERB
	var at := g.model.global_transform * KERB
	var q := Route.project(at.x, at.z, b.s)
	ground.y = Marks.ground(q.x, q.y) - g.model.body.position.y
	var moving := down != was
	# Off the step first, then along the pavement.
	var side := smoothstep(0.0, 0.55, down)
	var p := Vector3(lerpf(STEP.x, ground.x, side), lerpf(STEP.y, ground.y, smoothstep(0.15, 0.5, down)), lerpf(STEP.z, ground.z, smoothstep(0.3, 1.0, down)))
	var calling: bool = g.talking_now(me)
	var riding := down < 0.05
	# He hangs out further when there is something to shout about, and sways with the bus.
	var want := (0.3 if calling or b.kmh > 12.0 else 0.16) + b.roll * 0.8 + sin(g.time * 2.1) * 0.025 * clampf(b.kmh / 20.0, 0.0, 1.0) if riding else 0.0
	_lean = lerpf(_lean, want, minf(1.0, dt * 4.0))
	var yaw := lerpf(0.75, 1.35, side)
	me.transform = Transform3D(Basis(Vector3.BACK, _lean) * Basis(Vector3.UP, yaw), p)
	var arms := me.pose_arms()
	arms.grip = g.model.rail if down < 0.2 else null
	arms.pose = "wave" if calling else ("ride" if riding else "none")
	me.play("walk" if moving and not riding else "idle")
	me.lit(g.world.street(b.s, b.d))
	if not g.finished and g.foot.state == "seat" and not g.police.talking() and _next < 0.0 and not calling: _shout(out)

func _shout(out: bool) -> void:
	var b := g.bus
	var last := g.next == 8
	var far: float = Route.STOPS[g.next][2] - b.s
	if out:
		if g.prompt == "Passengers getting off": say(["con_off"])
		elif last: return
		elif g.riders.size() >= SOME and randf() < (0.65 if g.riders.size() > CROWDED else 0.4): say(REAL)
		elif Route.now == 4 and g.next == 3 and randf() < 0.6: say(["con_real_kadawatha"])
		else: say(calls() + ["con_seats", "con_quick"] if g.riders.size() < CROWDED else [calls()[0], "con_quick"])
		_next += randf_range(1.6, 3.6)
		return
	# Calls to the people waiting while the bus rolls in.
	if not last and far > 6.0 and far < 85.0 and b.v > 1.0 and not g._served:
		say(calls() + (["con_call5"] if g.next < 5 and Route.now == 0 else []))
		_next += randf_range(2.0, 4.0)
		return
	if b.v > 2.0:
		for c in g.traffic.cars:
			if not c.active or c.body or c.mode == "parked" or absf(c.d - b.d) > 2.4: continue
			var gap := c.s - b.s
			if gap > 4.0 and gap < 17.0 and c.dir > 0 and c.v < b.v - 0.8:
				say(["con_move"] if c.kind == "tuk" else ["con_move2"])
				_next += randf_range(6.0, 11.0)
				return
	if g.riders.size() and _fare < 0.0 and b.v > 3.0:
		_fare = randf_range(28.0, 50.0)
		if g.fear < 0.4: say(REAL if g.riders.size() >= SOME and randf() < 0.55 else ["con_real_money", "con_fare1", "con_fare2", "con_fare3"])
