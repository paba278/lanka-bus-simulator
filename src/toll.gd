class_name Toll
extends Node3D
## The toll gates of the expressway: an arm comes down in front of the bus, which has to stop for its ticket and, on the way out, to pay.

const PRICE := 700
var g: Game
## What the driver is told, or nothing.
var prompt := ""
## Each gate: place, arms by lane, whether it is dealt with, how long the bus has stood there.
var gates := []

func setup(game: Game) -> void:
	g = game
	for s: float in Route.info.tolls:
		var q := {"s": s, "arms": [], "done": g.bus.s > s, "stood": 0.0, "told": false, "lane": -1}
		for lane in 2:
			# The inner arm hangs on the booth in the middle, the outer one on that beside the road.
			var a := Node3D.new()
			add_child(a)
			a.transform = Route.frame(s + 1.6, -0.62 if lane == 0 else -7.72)
			var m := MB.new()
			m.use(Mats.trim()).box(Vector3(0, 0.55, 0), Vector3(0.24, 1.1, 0.24))
			m.node(a, false, 200.0)
			var arm := Node3D.new()
			arm.position = Vector3(0, 1.05, 0)
			a.add_child(arm)
			var b := MB.new()
			for i in 6: b.use(Mats.flat("arm%d" % (i % 2), Color("d3242a") if i % 2 == 0 else Color("f4f4f0"), 0.5)).box(Vector3((-1.0 if lane == 0 else 1.0) * (0.25 + i * 0.5), 0, 0), Vector3(0.5, 0.1, 0.06))
			b.node(arm, false, 200.0)
			q.arms.append({"node": arm, "up": 1.0, "way": -1.0 if lane == 0 else 1.0, "gone": false})
		gates.append(q)
	_pose()

func _pose() -> void:
	for q in gates: for a in q.arms: a.node.rotation.z = a.way * a.up * 1.45

func step(dt: float) -> void:
	prompt = ""
	if gates.is_empty(): return
	var b := g.bus
	var front := b.s + BusPhysics.HALF_LENGTH
	for i in gates.size():
		var q: Dictionary = gates[i]
		var far: float = q.s + 1.6 - front
		var on := -1
		if not q.done and far < 45.0 and far > -1.0 and b.d < 0.0:
			on = 0 if b.d > -3.5 else 1
			# Not onto somebody who is still going through.
			for c in g.traffic.cars: if c.active and c.dir > 0 and absf(c.s - q.s - 1.6) < c.length / 2.0 + 2.5 and absf(c.d - b.d) < 2.0: on = -1
		for lane in 2:
			var a: Dictionary = q.arms[lane]
			if not a.gone: a.up = move_toward(a.up, 0.0 if lane == on else 1.0, dt * 1.1)
			a.node.rotation.z = a.way * a.up * 1.45
		if q.done: continue
		if far < 130.0 and far > 0.0:
			prompt = "Toll gate in %d m: stop at the arm" % roundi(far) if far > 9.0 else ("Stop for your ticket" if i == 0 else "Stop to pay the toll")
			if not q.told and b.v > 3.0:
				q.told = true
				g.say("con_toll" if i == 0 else "con_toll2")
		if far > -0.5 and far < 9.0 and b.kmh < 2.0:
			prompt = "Taking the ticket…" if i == 0 else "Paying the toll…"
			q.stood += dt
			if q.stood > 1.6:
				q.done = true
				if i == 0:
					g.toast.emit("Ticket taken. Expressway: up to 100 km/h, keep left", "good")
					g.soon(3.0, g.say.bind("con_high"))
				else:
					g.cash -= PRICE
					g.sfx("coin", 0.5)
					g.toast.emit("Toll paid: Rs. %d" % PRICE, "info")
		elif far <= -0.5:
			# Straight through.
			q.done = true
			var lane := 0 if b.d > -3.5 else 1
			if b.d < 0.0 and q.arms[lane].up < 0.7:
				q.arms[lane].gone = true
				q.arms[lane].node.hide()
				g.sfx("bang", 0.9)
			g._offence("toll", "Drove through the toll gate", 10, 5000)
