class_name Events
extends Node
## Everyday things on a Sri Lankan route: people waving the bus down between halts, the time keeper and his log sheet,
## ticket inspectors getting on, a coin at the roadside shrine, and the office rush.

var g: Game
var prompt := ""
## People waving the bus down, and where they stand.
var hails := []
var hail_s := INF
var next_hail := 25.0
var picked := 0
var rush := 0
var keeper: Person
var inspect_at := 0
var blessed := false
var _asked := false
var _paid := false
var _prayed := false
var _board := 0.0
var _logged := false
var _r := RandomNumberGenerator.new()
const KEEPER_HALT := 4

func setup(game: Game) -> void:
	g = game
	_r.randomize()
	rush = _r.randi_range(1, 6)
	inspect_at = [2, 3, 5, 6, 7][_r.randi() % 5]
	keeper = _person(Route.STOPS[KEEPER_HALT][2] + 5.0, -8.6, "Business_Male_06")
	keeper.role = "keeper"

func _person(s: float, d: float, who := "") -> Person:
	var p := Person.new()
	g.crowd.add_child(p)
	p.setup(who if who else People.random_name(_r), Route.place(s, d, Marks.ground(s, d)), Route.yaw(s) - PI / 2)
	p.reset_physics_interpolation()
	p.role = "hail"
	p.mood = "stand"
	p.nerve = 0.8
	p.s = s
	p.d = d
	return p

func step(dt: float) -> void:
	prompt = ""
	if g.finished: return
	_time_keeper(dt)
	if g.foot.state != "seat" or g.police.busy(): return
	_hails(dt)
	_shrine()

func _clear_of(s: float) -> bool:
	for q in Route.STOPS: if absf(q[2] - s) < 75.0: return false
	for c in Route.CROSSINGS: if s - c > -35.0 and s - c < 45.0: return false
	if Route.closed(s) or Route.cliff(s).x > 0.0: return false
	return absf(s - Route.CANAL_S) > 40.0 and absf(s - Route.SHRINE) > 60.0 and s < Route.STOPS[8][2] - 90.0 and s > 160.0

## Beside the kerb, close to a place, and standing still.
func _stopped_at(s: float) -> bool: return absf(g.bus.s - s) < 8.0 and g.bus.d < Game.KERB_D and g.bus.kmh < 1.0

func _hails(dt: float) -> void:
	hails = hails.filter(func(p) -> bool: return is_instance_valid(p) and p.doll == null and p.role == "hail")
	if hails.is_empty():
		hail_s = INF
		next_hail -= dt * clampf(g.bus.v / 6.0, 0.0, 1.0)
		var s := g.bus.s + 112.0
		if next_hail < 0.0 and g.riders.size() < BusModel.CAPACITY - 3 and _clear_of(s): _wave(s)
		return
	var far := hail_s - g.bus.s
	if far > -8.0:
		prompt = "People are waving: stop at the kerb and open the doors" if far > 8.0 or not _stopped_at(hail_s) else ("Open the doors (O)" if not g.doors else "Getting on")
		if _stopped_at(hail_s) and g.doors and g.model.door_t > 0.85:
			_board -= dt
			if _board < 0.0:
				_board = 0.8
				_get_on(hails[0])
		return
	if far < -16.0:
		var p: Person = hails[0]
		g.crowd.shout(p, ["sc_bus"] if p.who.contains("Female") else ["sc_balla", "sc_father"], 0.9, true)
		for q: Person in hails:
			q.role = "left"
			q.pose_arms().pose = "none"
		hails.clear()
		next_hail = _r.randf_range(28.0, 55.0)

func _wave(s: float) -> void:
	hail_s = s
	_paid = false
	for i in _r.randi_range(1, 3):
		var p := _person(s + i * 1.1, -7.6 - _r.randf() * 0.5)
		p.pose_arms().pose = "wave" if i == 0 else "none"
		g.crowd.others.append(p)
		hails.append(p)
	g.say("con_hail")

func _get_on(p: Person) -> void:
	hails.erase(p)
	p.role = "board"
	p.pose_arms().pose = "none"
	if not _paid:
		_paid = true
		next_hail = _r.randf_range(28.0, 55.0)
		if g.police.seen("halt"): g._offence("halt", "Picking people up away from a halt", 3, 1000)
	var a := g.model.door_world(0)
	var b := g.model.door_world(1)
	var at := a if a.distance_to(p.position) < b.distance_to(p.position) else b
	at.y = g.bus.y + 0.3
	p.speed = 2.2
	p.walk(at, func() -> void:
		if g.bus.kmh > 3.0 or not g.doors:
			p.role = "left"
			return
		g.crowd.others.erase(p)
		g.crowd.free_person(p)
		picked += 1
		g.take_in())

## At the halt in the middle of the route the log sheet is stamped with the time.
func _time_keeper(_dt: float) -> void:
	if _logged: return
	if keeper.doll:
		_logged = true
		return
	keeper.step(_dt)
	keeper.face(g.model.position, _dt)
	keeper.lit(g.world.street(keeper.s, keeper.d))
	if g.next != KEEPER_HALT: return
	var far: float = Route.STOPS[KEEPER_HALT][2] - g.bus.s
	if far < 130.0 and not _asked:
		_asked = true
		g.soon(3.0, func() -> void: g.say("con_log"))
	if g.at_stop() and g.bus.kmh < 1.0 and g.doors:
		_logged = true
		var late := g.lateness()
		g.sfx("coin", 0.4)
		if late > 90.0:
			g.fines += 500
			g.toast.emit("Time keeper: %d minutes late, Rs. 500 off" % ceili(late / 60.0), "bad")
		elif late < 25.0:
			g.cash += 500
			g.toast.emit("Time keeper: on time, Rs. 500 bonus", "good")
		else: g.toast.emit("Time keeper stamps the log sheet", "info")

## Called when the bus leaves a halt.
func left(halt: int) -> void:
	if halt == KEEPER_HALT and not _logged:
		_logged = true
		g.fines += 500
		g.lose("Drove past the time keeper: Rs. 500", 3)
	if halt != inspect_at or g.riders.size() < 3: return
	g.soon(5.0, func() -> void: g.say("con_checker", true))
	g.soon(6.0, func() -> void: g.toast.emit("Ticket inspectors are on the bus", "info"))
	g.soon(20.0, func() -> void:
		if g.finished: return
		var missing := maxi(0, _r.randi_range(-3, 3))
		if missing:
			g.fines += 500 * missing
			g.lose("Inspectors: %d passengers without a ticket, Rs. %s" % [missing, Game.money(500 * missing)], 2)
		else:
			g.rating = minf(100.0, g.rating + 3.0)
			g.toast.emit("Inspectors: everybody has a ticket", "good"))

func _shrine() -> void:
	var far := Route.SHRINE - g.bus.s
	if blessed or far > 100.0 or far < -9.0: return
	if not _prayed:
		_prayed = true
		g.say("con_pray")
	if prompt == "": prompt = "Roadside shrine: stop at the kerb to put a coin in the box"
	if _stopped_at(Route.SHRINE):
		blessed = true
		g.cash = maxi(0, g.cash - 20)
		g.fear = 0.0
		g.rating = minf(100.0, g.rating + 5.0)
		g.sfx("coin", 0.7)
		g.soon(0.6, func() -> void: g.sfx("bell1", 0.4))
		g.toast.emit("බුදු සරණයි! A coin for a safe journey", "good")
