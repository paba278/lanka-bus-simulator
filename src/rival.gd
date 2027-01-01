class_name Rival
extends Node
## Private buses that fight for turns, passengers and races. One comes up from behind blowing its horn, overtakes and races to
## the next stop; whoever is there first gets the people. Sore losers, those who say it was their turn, crews who want the
## passengers for themselves and anyone who was nearly hit stop the bus and fight it out, sometimes two of them in a row.

var g: Game
var c: Traffic.Car
## idle, chase (coming from behind), race (in front), stand (at a stop), block (stopped across our way), out (the driver is on foot), back
var state := "idle"
## (talk: its driver is talking to us, see Talk)
## Seconds until the next one turns up.
var wait := 45.0
var angry := false
## What it is about: race, turn, passengers or rage.
var cause := "race"
## The stop being raced to, or -1 when that is settled.
var goal := -1
var races := 0
var met := 0
var won := 0
var lost := 0
## The other one of the crew has already had a go.
var _mate := false
var clock := 0.0
var man: Person
var taken := 0
var passes := 0
var fights := 0
var _next_stop := -1
var _horn := 0.0
var _steal := 0.0
var _held := 0.0
var _near := 0.0
var _usual := 12.0
var _again := 0
var _cool := 0.0

func setup(game: Game) -> void:
	g = game
	wait = randf_range(10.0, 20.0)

func busy() -> bool: return state != "idle"

## Another bus sets off after ours.
func send(hostile := false, from := -72.0, why := "race") -> bool:
	if busy(): return false
	var t := g.traffic
	t.make_room()
	if c == null or not is_instance_valid(c.model) or c.kind != "bus" or c.body or c.mode != "rail":
		var mine := str(g.opts.livery)
		mine = mine if mine != "5" else ""
		var paint: Array = Vehicles.SPECS.bus.paint.filter(func(p: String) -> bool: return p != mine)
		c = t.make("bus", paint[randi() % paint.size()])
		c.dir = 1
		t._sorted[1].append(c)
	c.lane = 0
	t._spawn(c, g.bus.s + from)
	if not c.active: return false
	_usual = 11.5
	_begin(hostile, why)
	c.v = maxf(g.bus.v, 8.0)
	return true

func _begin(hostile: bool, why := "rage") -> void:
	met += 1
	angry = hostile
	cause = why
	_mate = false
	goal = g.next if why == "race" else -1
	if why == "race": races += 1
	state = "chase"
	clock = 0.0
	taken = 0
	_again = 0
	_horn = 1.0

## Somebody was nearly hit, or had enough of the horn.
func provoke(car: Traffic.Car, chance := 0.45) -> void:
	if busy() or _cool > 0.0 or not car.active or car.body or car.mode != "rail" or car.dir < 0 or car.kind in ["tuk", "bike"] or car.kind.begins_with("police"): return
	_cool = 20.0
	if randf() > chance: return
	c = car
	_usual = car.v0
	_begin(true)
	_say(["rv_way", "dr_blind", "dr_where2"])

## Its driver stops, or keeps level with us, to talk.
func hold(car: Traffic.Car) -> void:
	if not busy() or c != car: _usual = car.v0
	c = car
	state = "talk"
	cause = "talk"
	goal = -1
	angry = false
	_mate = false
	clock = 0.0
	c.halt = INF

func release() -> void: if state == "talk": _end()

## The talk has turned into a fight. Standing still he gets out at once; on the move he overtakes and blocks the road.
func fight_him(lines: Array, on_foot: bool) -> void:
	if state != "talk": return
	met += 1
	if c.v < 1.5 and (on_foot or g.bus.kmh < 3.0):
		if not _get_out(lines, "He is getting out. Get ready!" if on_foot else "He is getting out. G: get down and face him"): _end()
		return
	_say(lines)
	if c.dir < 0:
		_end()
		return
	g.toast.emit("He is going to block the road. Stop behind him", "bad")
	angry = true
	state = "chase"
	clock = 0.0

func _say(lines: Array) -> void: g.shout(g.choose(lines), c.model.position + Vector3(0, 1.9, 0))

func _end() -> void:
	state = "idle"
	wait = randf_range(16.0, 34.0)
	goal = -1
	man = null
	if c:
		c.halt = INF
		c.bold = false
		c.v0 = _usual
		c.wait = 3.0
		# Not ours: it was just another bus on the road.
		if cause == "talk": c = null

func step(dt: float) -> void:
	_cool -= dt
	_horn -= dt
	clock += dt
	var b := g.bus
	if state == "idle":
		_honking(dt)
		if b.kmh > 14.0 and not g.police.busy() and g.foot.state == "seat" and g.next in range(1, 8): wait -= dt
		if wait <= 0.0:
			wait = 3.0
			# Not from behind a traffic light, where it could be left standing.
			for x: float in Route.CROSSINGS: if x < b.s + 5.0 and x > b.s - 85.0: return
			wait = 10.0
			if g.opts.traffic > 0:
				# Straight out of Pettah it is about whose turn it was.
				var why := "turn" if g.next == 1 and fights == 0 else ["race", "race", "passengers", "turn"][randi() % 4] as String
				send(why == "turn", -72.0, why)
		return
	# Hit something, was taken off the road or left behind.
	if c == null or not c.active or c.body or absf(c.s - b.s) > 210.0:
		if state in ["out", "back"] and man and is_instance_valid(man) and man.doll == null: man.mood = "stand"
		_end()
		return
	var off := c.s - b.s
	var room := (c.length / 2.0) + BusPhysics.HALF_LENGTH
	c.wait = 9.0
	c.bold = state in ["chase", "race"] and c.kind == "bus"
	_settle()
	match state:
		"talk":
			var slow := b.kmh < 9.0
			if c.dir < 0 or slow or g.foot.state != "seat" or g.talk.waits():
				# Pulls up beside us; one that is behind comes level first.
				if c.halt == INF: c.halt = c.s + c.dir * (c.v * c.v / 5.0 + 1.0)
			else:
				c.halt = INF
				c.v0 = clampf(b.v - off * 0.25, 3.0, 19.0)
		"chase":
			c.halt = INF
			c.v0 = clampf(b.v + 4.0, 9.0, 29.0 if Route.express(c.s) else 19.5)
			# Round the side that is free.
			c.lane = 0 if b.d < -3.4 else 1
			if off > -34.0 and off < 0.0 and _horn < 0.0:
				_horn = randf_range(3.0, 6.0)
				if c.kind == "bus" and randf() < 0.5: g.sfx("melody", 0.22)
				else: g.honked(c)
				if clock > 3.0 and off > -22.0 and randf() < 0.3: g.ride(["con_turn"] if cause == "turn" else ["con_race"]) if c.kind == "bus" else _say(["rv_way"])
			if off > room + 9.0:
				passes += 1
				if randf() < 0.5: _say(["rv_pass", "rv_way"])
				g.toast.emit("The other bus has overtaken you" if c.kind == "bus" else "An angry driver has overtaken you", "info")
				state = "block" if angry else "race"
				c.lane = 1 if b.d < -3.4 else 0
				c.halt = c.s + 30.0 + c.v * 2.0 if state == "block" else INF
				clock = 0.0
				_next_stop = g.next
			elif clock > 100.0: _end()
		"race":
			var st: float = Route.STOPS[g.next][2]
			c.v0 = clampf(b.v + 1.5, 10.5, 27.0 if Route.express(c.s) else 17.5)
			c.lane = 1
			var ahead := st + 15.0 - c.s
			if c.kind == "bus" and not g._served and ahead > -1.0 and ahead < 90.0: c.halt = st + 15.0
			else: c.halt = INF
			if c.halt < INF and c.v < 0.4 and ahead < 4.0:
				state = "stand"
				clock = 0.0
				_steal = 0.8
				if g.waiting.size():
					g.toast.emit("The other bus is taking your passengers!", "bad")
					_say(["rv_steal"])
					g.soon(2.5, g.say.bind("con_steal"))
				_steal_fight = cause == "passengers" or randf() < 0.4
			elif off < -room - 5.0:
				g.say("con_pass")
				g.toast.emit("You are in front again", "good")
				_again += 1
				if _again < 3: state = "chase"
				else: _end()
				clock = 0.0
			elif clock > 75.0 or off > 170.0: _end()
		"stand":
			_steal -= dt
			# Two buses at one stop: the crew comes over to say whose passengers these are.
			if _steal_fight and clock > 2.0 and b.kmh < 1.0 and off > 0.0 and off < room + 14.0 and g.foot.state == "seat" and not g.police.busy():
				_steal_fight = false
				if _get_out(["rv_mine"], "The other crew says these are their passengers, and the driver is getting out. G: get down and face him"): return
			if _steal < 0.0 and taken < 5:
				_steal = 1.3
				for w in g.waiting:
					if w.boarding or w.p.mood != "wait": continue
					g.waiting.erase(w)
					g.leaving.append(w.p)
					w.p.role = "leave"
					w.p.mood = "leave"
					var door: Vector3 = c.model.transform * _kind(c).doors[1]
					door.y = w.p.position.y
					w.p.walk(door, g._drop.bind(w.p))
					w.p.speed = 2.6
					taken += 1
					break
			if clock > 9.0:
				c.halt = INF
				c.v0 = 13.0
				state = "race"
				_next_stop = -1
				clock = 40.0
		"block":
			if off < -4.0: _end()
			elif c.v < 0.3:
				if b.kmh < 1.5 and off < room + 26.0 and g.foot.state == "seat" and not g.police.busy():
					var said: Array = {"turn": [["rv_turn"], "He says it was his turn to go, and he is getting out. G: get down and face him"], "race": [["rv_lost"], "You won the race and he cannot take it: he is getting out. G: get down and face him"]}.get(cause, [["rv_block"], "The driver in front has blocked the road and is getting out. G: get down and face him"])
					if not _get_out(said[0], said[1]): _end()
				elif clock > 45.0: _end()
			else: c.halt = minf(c.halt, c.s + 30.0)
		"out":
			var over: bool = man == null or not is_instance_valid(man) or man.role == "done" or man.mood in ["stand", "hurt"]
			# He came to fight, so he walks up and starts it.
			_near = _near + dt if g.fight.foe == null and g.fight.on_foot() and man and is_instance_valid(man) and man.mood == "argue" and man.doll == null and man.flat().distance_to(g.foot.me.flat()) < 8.0 else 0.0
			if _near > 1.2: g.fight.begin(man)
			# One down, and the other half of the crew jumps off the bus.
			if over and g.fight.foe == null and not _mate and c.kind == "bus" and man and is_instance_valid(man) and (man.doll or man.role == "done") and g.foot.state == "out" and not g.fight.fallen and not g.police.busy():
				_mate = true
				if randf() < mate_chance:
					var first := man
					man = _driver()
					if man:
						var at: Vector3 = c.model.transform * _kind(c).doors[1]
						at.y = first.position.y if first.doll == null else Route.height(c.s) + Marks.ground(c.s, c.d - 1.4)
						man.position = at
						man.reset_physics_interpolation()
						clock = 0.0
						g.toast.emit("His conductor is coming for you too!", "bad")
						var next := man
						g.soon(1.5, func() -> void: if is_instance_valid(next) and next.doll == null and g.fight.foe == null: g.fight.begin(next))
						return
					man = first
			if (over and g.fight.foe == null) or absf(off) > 60.0 or (clock > 50.0 and g.fight.foe == null and g.foot.state == "seat"):
				state = "back"
				clock = 0.0
		"back":
			if man and is_instance_valid(man) and man.doll == null and clock > 1.5 and man.target == null and man.mood != "gone":
				man.mood = "gone"
				var at := c.model.transform * Vector3(c.width / 2 + 0.5, 0, -0.35)
				at.y = man.position.y
				man.walk(at, _in)
			if clock > 22.0:
				c.halt = INF
				_end()

## How often the conductor joins in after the driver has been beaten.
var mate_chance := 0.45
var _steal_fight := false

func _get_out(lines: Array, text: String) -> bool:
	man = _driver()
	if man == null: return false
	state = "out"
	clock = 0.0
	fights += 1
	_say(lines)
	g.toast.emit(text, "bad")
	return true

## Who was first at the stop they raced to?
func _settle() -> void:
	if goal < 0: return
	var st: Array = Route.STOPS[goal]
	if state == "stand" and _next_stop == goal:
		goal = -1
		lost += 1
		g.toast.emit("He got to %s first" % st[0], "bad")
	elif g.next == goal and g.at_stop() and g.bus.kmh < 1.0 and c.s < st[2] + 9.0:
		goal = -1
		won += 1
		g.cash += 500
		g.rating = minf(100.0, g.rating + 2.0)
		g.toast.emit("You won the race to %s: Rs. 500 in extra fares" % st[0], "good")
		g.say("con_won")
		if randf() < sore:
			# He passes while they board, and waits for you.
			angry = true
			state = "chase"
			clock = 0.0
	elif g.next != goal: goal = -1
## How often a loser wants a fight.
var sore := 0.6

## For the screen while a race is on.
func status() -> String:
	if goal < 0 or not state in ["chase", "race"] or c == null: return ""
	var off := c.s - g.bus.s
	if absf(off) > 90.0: return ""
	return "RACE to %s: %s" % [Route.STOPS[goal][0], "you lead by %d m" % roundi(-off) if off < -2.0 else ("he leads by %d m" % roundi(off) if off > 2.0 else "neck and neck")]

func _driver() -> Person:
	var had := g.crowd.others.size()
	g.crowd.driver_out(c)
	c.called = false
	return g.crowd.others[-1] if g.crowd.others.size() > had else null

## Back behind the wheel, and away.
func _in() -> void:
	if man and is_instance_valid(man):
		g.crowd.others.erase(man)
		g.crowd.free_person(man)
	man = null
	c.halt = INF
	_end()

## Leaning on the horn behind somebody gets on their nerves.
func _honking(dt: float) -> void:
	_held = _held + dt if g.horn else maxf(0.0, _held - dt)
	if _held < 2.5: return
	_held = 0.0
	for q in g.traffic.cars:
		var u := q.s - g.bus.s
		if q.dir > 0 and u > 6.0 and u < 24.0 and absf(q.d - g.bus.d) < 2.5:
			provoke(q, 0.5)
			return

## Sizes and doors of another bus: its colour is "livery" or "livery@route".
static func _kind(c: Traffic.Car) -> Dictionary: return BusModel.kind(int(c.model.paint.get_slice("@", 0)))
