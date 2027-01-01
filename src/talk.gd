class_name Talk
extends Node
## Talking to the driver of any other bus, from the seat through the window or on foot beside it: a friendly word, asking for
## the turn, telling him off or daring him to a fight. How he takes it depends on his temper.

const REACH := 24.0
var g: Game
var c: Traffic.Car
## How angry he is, 0 to 1. At 1 he gets out by himself.
var temper := 0.0
var talks := 0
## Seconds until he has answered, and since anybody said anything.
var _busy := 0.0
var _quiet := 0.0
var _let := 0.0
var _said := 0

func setup(game: Game) -> void: g = game
func waits() -> bool: return _let > 0.0
func open() -> bool: return c != null

func _able(q: Traffic.Car) -> bool:
	return q.active and q.kind in ["bus", "coaster"] and q.body == null and q.mode == "rail" and not q.called

## The bus whose driver can hear us, or null.
func near() -> Traffic.Car:
	if g.finished or g.fight.foe or g.fight.fallen or g.police.busy() or not g.foot.state in ["seat", "out"]: return null
	if g.rival.busy() and not g.rival.state in ["chase", "race", "stand", "block"]: return null
	var foot := g.foot.state == "out"
	var from := g.foot.me.flat() if foot else g.bus.middle()
	var best: Traffic.Car = null
	var least := 4.5 if foot else REACH
	for q in g.traffic.cars:
		if not _able(q) or (g.rival.busy() and q != g.rival.c): continue
		var far := from.distance_to(q.at)
		if foot:
			var x := Vector2(sin(q.yaw), cos(q.yaw))
			var r := from - q.at
			far = Vector2(maxf(0.0, absf(r.dot(x)) - q.length / 2), maxf(0.0, absf(r.dot(Vector2(x.y, -x.x))) - q.width / 2)).length()
		# Passing the other way too fast to hear anything.
		elif q.dir < 0 and (q.v + g.bus.v > 9.0 or q.s < g.bus.s - 14.0): continue
		if far < least:
			least = far
			best = q
	return best

## The talk key: starts, or ends it.
func toggle() -> void:
	if c:
		_end("rv_fine" if temper < 0.6 else "rv_busy")
		return
	var q := near()
	if q == null:
		g.toast.emit("No other bus close enough to talk to", "info")
		return
	c = q
	talks += 1
	_said = 0
	_let = 0.0
	temper = randf_range(0.05, 0.4) + (0.35 if g.rival.c == q and g.rival.busy() else 0.0)
	for e in g.brawl.pack.duplicate(): if e[0] == q: g.brawl.pack.erase(e)
	g.rival.hold(q)
	_busy = 0.0
	_quiet = 0.0
	g.toast.emit("You call out to the other bus driver", "info")

func options() -> String:
	return "1: %s   2: Let me go first   3: Scold   4: Fight   I: leave" % ("Say sorry" if temper > 0.55 else "Friendly word")

func _from() -> Vector3: return c.model.position + Vector3(0, 1.9, 0)
func _reply(lines: Array) -> void:
	var n := g.choose(lines)
	if n: _busy += Sound.length(n)
	g.shout(n, _from())
	_quiet = 0.0

func pick(i: int) -> void:
	if c == null or _busy > 0.0 or _let > 0.0: return
	_said += 1
	_quiet = 0.0
	var mine := ""
	match i:
		1: mine = "drv_calm" if temper > 0.55 else ["drv_hi", "drv_hi2"][_said % 2]
		2: mine = "drv_let"
		3: mine = ["drv_scold", "drv_scold2"][_said % 2]
		4: mine = "drv_dare"
		_: return
	var secs := g.say(mine, true) + 0.25
	_busy = secs
	g.soon(secs, _answer.bind(i, c, mine))

func _answer(i: int, who: Traffic.Car, mine: String) -> void:
	if c == null or c != who: return
	match i:
		1:
			var cross := temper > 0.55
			temper = maxf(0.0, temper - randf_range(0.3, 0.5))
			if cross: _reply(["rv_fine"] if temper < 0.55 else ["rv_busy"])
			elif mine == "drv_hi2": _road_ahead()
			else: _reply(["rv_hi", "rv_hi2"])
		2:
			if randf() > temper + 0.15:
				_reply(["rv_yes"])
				_let = 14.0
				g.toast.emit("He lets you go first", "good")
			else:
				temper += 0.25
				_reply(["rv_no"])
		3:
			temper += randf_range(0.35, 0.5)
			if temper >= 1.0: _comes(["rv_down"])
			else: _reply(["rv_mouth", "rv_mouth2"])
		4: _comes(["rv_dare", "dr_fight", "dr_fight2"])
	if c and temper >= 1.0: _comes(["rv_down"])

## A friend tells you where the police stand.
func _road_ahead() -> void:
	var next := INF
	for s: float in Route.TRAPS: if s > g.bus.s + 20.0: next = minf(next, s - g.bus.s)
	if next < 1200.0:
		_reply(["rv_cops"])
		g.toast.emit("He says police are waiting about %d m ahead" % (roundi(next / 50.0) * 50), "good")
	else:
		_reply(["rv_clear"])
		g.toast.emit("He says there are no police for the next kilometre", "good")

## He wants to settle it on the road.
func _comes(lines: Array) -> void:
	var on := g.foot.state == "out"
	c = null
	g.rival.fight_him(lines, on)

func _end(line := "") -> void:
	if line: _reply([line])
	c = null
	g.rival.release()

func step(dt: float) -> void:
	if c == null: return
	_busy -= dt
	_quiet += dt
	# Knocked away, or taken over by something else.
	if g.rival.state != "talk" or g.rival.c != c:
		c = null
		return
	if g.police.busy() or g.fight.foe or g.finished:
		_end()
		return
	var off := absf(c.s - g.bus.s)
	if _let > 0.0:
		_let -= dt
		if _let <= 0.0 or g.bus.s > c.s + 25.0: _end()
		return
	if off > 48.0 or (_quiet > 14.0 and _busy <= 0.0): _end()

func prompt() -> String:
	if c: return "He is waiting for you to go" if _let > 0.0 else ("..." if _busy > 0.0 else options())
	return ""
