extends Node
## Checks that play the game by themselves. Options after "--", run with "--headless --fixed-fps 60" for speed:
##   --test --nocity --from=0 --to=3   drives between stops and reports
##   --test --police                   commits an offence; the driver must get down, be fined and drive on
##   --test --scenes [--part=1..3]     tempers and answers, checks at posts, a lift for an officer, convoys and the waiting patrol car
##   --test --crash                    runs into vehicles, posts and walls
##   --test --people                   runs into people, frightens others, checks what they shout
##   --test --foot                     gets down from the bus, walks about, gets back in
##   --test --ui=DIR                   plays through the real menu and keys (needs a window)
##   --test --shots=DIR [--only=a,b]   draws views to DIR (needs a window)

const DT := 1.0 / 60.0

var main: Node
var g: Game
var leaving := -1
var log := []
var bad := []
var args := {}
var no_stop := false
var v_max := 12.6
var _gap := 0.0

func _ready() -> void:
	name = "Autotest"
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	await get_tree().process_frame
	if args.has("--shots"): await shots()
	elif args.has("--scenes"): await scenes()
	elif args.has("--police"): await police()
	elif args.has("--crash"): await crash()
	elif args.has("--people"): await people()
	elif args.has("--foot"): await on_foot()
	elif args.has("--fight"): await fight()
	elif args.has("--power"): power()
	elif args.has("--rival"): await rivals()
	elif args.has("--talk"): await talking()
	elif args.has("--voices"): await voices()
	elif args.has("--calm"): await calm()
	elif args.has("--express"): await express()
	elif args.has("--races"): await races()
	elif args.has("--street"): await street()
	elif args.has("--often"): await often()
	elif args.has("--ui"): await ui()
	elif args.has("--stand"): await stand()
	elif args.has("--garage"): await garage()
	elif args.has("--limits"): await limits()
	elif args.has("--events"): await happenings()
	else: await drive()
	for b in bad: print("PROBLEM ", b)
	print("FAILED" if bad.size() else "PASSED")
	get_tree().quit(1 if bad.size() else 0)

func begin(o: Dictionary, at := 0) -> void:
	if args.has("--route") and Route.now != int(args["--route"]): main.lay_out(int(args["--route"]))
	if g:
		g.free()
		await get_tree().physics_frame
	leaving = -1
	_gap = 0.0
	log = []
	g = Game.new()
	g.timing = args.has("--dev") or args.has("--trace")
	main.add_child(g)
	g.toast.connect(func(t: String, tone: String) -> void: log.append("%ds %s: %s" % [int(g.time), tone, t]))
	var d := {"livery": int(args.get("--bus", "0")), "time": "morning", "rain": false, "traffic": 36, "quality": 1, "crowd": 22, "blood": true, "rude": true, "power": 1.6, "checks": args.has("--checks")}
	d.merge(o, true)
	main.world.set_mood(d.time, d.rain)
	g.setup(main.world, d, null, at)
	main.game = g

func check(ok: bool, what: String) -> void:
	print("   ", "ok   " if ok else "FAIL ", what)
	if not ok: bad.append(what)

## One tick of the game with the physics running.
func tick() -> void:
	g.step(DT)
	await get_tree().physics_frame
func ticks(n: int) -> void: for i in n: await tick()

func put_bus(s: float, d := -5.25, kmh := 0.0, turn := 0.0) -> void:
	g.bus.reset(s, d)
	g.bus.yaw += turn
	g.bus.v = kmh / 3.6
	g.bus.vel = g.bus.ahead() * g.bus.v
	g.bus.gear = 1 if kmh < 14.0 else (3 if kmh < 34.0 else 4)
	g._front = g.bus.s + BusPhysics.HALF_LENGTH
	g._yaw = g.bus.yaw
	g.parked = false
	g._pose(0.0)
	g.model.reset_physics_interpolation()
	for i in 8: g.world.solidify(s)

func put_speed(v: float) -> void:
	var p := Route.place(g.bus.s + v * DT, -5.25)
	g.bus.x = p.x; g.bus.z = p.z; g.bus.v = v; g.bus.yaw = Route.yaw(g.bus.s)

func put_car(kind: String, s: float, d: float, turn := 0.0, v := 0.0, color := "") -> Traffic.Car:
	var c := g.traffic.make(kind, color, "parked")
	c.s = s; c.d = d; c.v = v
	c.active = true
	g.traffic.place(c, Route.yaw(s) + turn)
	c.model.reset_physics_interpolation()
	return c

func put_person(s: float, d: float, turn := 0.0, who := "Male_Adult_08") -> Person:
	var p := Person.new()
	g.crowd.add_child(p)
	p.setup(who, Route.place(s, d, Marks.ground(s, d)), Route.yaw(s) + turn)
	p.reset_physics_interpolation()
	p.role = "stand"; p.mood = "stand"
	p.nerve = 99.0
	p.s = s; p.d = d
	g.crowd.others.append(p)
	return p

## Steers with pure pursuit, keeps its distance, obeys lights and officers, serves stops.
var no_toll := false
func pilot(dt: float) -> void:
	var b := g.bus
	var st: Array = Route.STOPS[g.next]
	if not no_stop:
		if g.at_stop() and absf(st[2] - b.s) < 3 and b.kmh < 0.8 and not g.doors and leaving != g.next:
			g.doors = true
			g.parked = true
		if g.at_stop() and g.prompt.begins_with("Ready"):
			g.doors = false
			g.parked = false
			leaving = g.next
	# Left to itself it keeps to the limit.
	var v := v_max if v_max != 12.6 else minf(v_max, minf(Route.limit(b.s), Route.limit(b.s + 20.0)) / 3.6 - 0.5)
	var gap := func(d: float, stop: float) -> float: return sqrt(maxf(0.0, 3.0 * (d - stop)))
	if not no_stop and leaving != g.next: v = minf(v, gap.call(st[2] - b.s, 0.2))
	for q in g.toll.gates: if not q.done and not no_toll: v = minf(v, gap.call(q.s + 1.6 - b.s - 5.3, 2.5))
	for i in Route.CROSSINGS.size():
		var d: float = Route.CROSSINGS[i] - 4.6 - b.s - 5.3
		var on := Route.light(i, g.time)
		if d > -0.5 and d < 90 and (on == 2 or (on == 1 and d > b.v * b.v / 6)): v = minf(v, gap.call(d, 1.8))
	for o in g.traffic.cars:
		if not o.active: continue
		if o.mode == "cross":
			var u: float = o.s - b.s - 7.0
			if u > -3 and u < 40 and absf(o.d) < 14: v = minf(v, gap.call(u, 1.8))
			continue
		if absf(o.d - b.d) > (1.25 + o.width / 2 + 0.35): continue
		var d := o.s - b.s - 5.3 - o.length / 2
		if d > -2 and d < 60: v = minf(v, maxf(0.0, o.v * o.dir + (d - 5) * 0.45))
	for p in g.crowd.near:
		if absf(p.d - b.d) < 2.2 and p.s - b.s > 4.0 and p.s - b.s < 40.0: v = minf(v, gap.call(p.s - b.s - 5.3, 2.0))
	if g.police.state in ["chase", "flag", "walk", "order", "down", "talk", "seat"]: v = 0.0
	# Out of the bay, then across the yard into the road.
	var to := b.s + 7 + b.v * 0.9
	if b.s < 56.0 and b.d < -7.0:
		v = minf(v, 6.0)
		for o in g.crowd.near:
			var r: Vector2 = o.flat() - b.middle()
			var u := r.dot(b.ahead()) - 5.3
			if u > -0.5 and u < 9.0 and absf(r.dot(b.right())) < 2.4: v = minf(v, gap.call(u, 2.0))
		if b.d > -13.0 and b.d < -10.5 and g.traffic.cars.any(func(o) -> bool: return o.active and o.dir > 0 and o.d < -3.0 and o.v > 1.0 and o.s > b.s - 22.0 and o.s < b.s + 11.0):
			# Waits for a gap, but not for ever: then it pushes in, as they do.
			_gap += dt
			if _gap < 10.0: v = 0.0
	var p := Route.place(to, -5.25 if b.d > -7.0 and b.s > 0.0 else clampf(Route.bay(Route.now) + maxf(0.0, to - 4.0), Route.bay(Route.now), -5.25))
	var dx := p.x - b.x
	var dz := p.z - b.z
	var side := dx * -cos(b.yaw) + dz * sin(b.yaw)
	b.steer = clampf(atan(11.2 * side / (dx * dx + dz * dz)) / (0.72 / (1 + pow(b.v / 8.5, 2))), -1, 1)
	var err := v - b.v
	b.throttle = minf(0.9, err * 0.5) if err > 0.1 and not g.doors else 0.0
	b.brake = 0.4 if v < 0.3 else (minf(0.6, -err * 0.3) if err < -0.3 else 0.0)

func drive() -> void:
	var from := int(args.get("--from", "0"))
	var to := int(args.get("--to", "8"))
	await begin({}, from)
	if from > 0: g.parked = false
	var t0 := Time.get_ticks_msec()
	var steps := 0
	var top := 0.0
	var cost := 0
	while not g.finished and g.next <= to and steps < 60 * 420:
		pilot(DT)
		var a := Time.get_ticks_usec()
		g.step(DT)
		cost += Time.get_ticks_usec() - a
		await get_tree().physics_frame
		top = maxf(top, g.bus.kmh)
		steps += 1
		if not is_finite(g.bus.x): bad.append("position is not a number"); break
	print("stops %d-%d: reached next=%d s=%.0f in %.0f s, top %.0f km/h, carried %d, fares %d, rating %.0f, fines %d, bus %.0f%%, %.2f ms/step, took %d s" % [from, to, g.next, g.bus.s, steps / 60.0, top, g.carried, g.cash, g.rating, g.fines, g.condition, cost / 1000.0 / steps, (Time.get_ticks_msec() - t0) / 1000])
	print("   shouted: ", g.heard)
	for l in log: if l.contains("bad"): print("   ", l)
	if to == 8 and not g.finished: bad.append("did not finish the route")
	if to < 8 and g.next <= to: bad.append("stuck before stop %d" % to)
	if g.carried == 0 and from < 8: bad.append("nobody boarded")
	for l in log:
		for w in ["Missed", "officer", "red light", "roadside", "Hit", "Knocked", "ran into"]: if l.contains(w): bad.append(l)

## Hail-downs, the time keeper, inspectors, the shrine and the office rush.
func happenings() -> void:
	no_stop = true
	await begin({"traffic": 0, "crowd": 4}, 2)
	put_bus(1275, -5.25, 30)
	g.next = 3
	g.events.next_hail = 0.0
	check(await until(8, func() -> bool: return g.events.hails.size() > 0, pilot.bind(DT)), "people wave the bus down")
	var many := g.events.hails.size()
	var old := g.carried
	put_bus(g.events.hail_s, -5.25)
	g.parked = true
	Route.TRAPS = [4900.0, 4900.0, 4900.0, 4900.0]
	g.doors = true
	check(await until(15, func() -> bool: return g.carried == old + many), "all %d of them get on" % many)
	check(g.cash > 0 and g.events.picked == many, "and pay (Rs. %d)" % g.cash)
	g.doors = false
	g.events.next_hail = 0.0
	put_bus(1420, -5.25, 40)
	await until(12, func() -> bool: return g.events.hails.size() > 0, pilot.bind(DT))
	log = []
	if g.events.hails.size():
		put_bus(g.events.hail_s - 20.0, -5.25, 40)
		await until(12, func() -> bool: return g.events.hails.is_empty(), pilot.bind(DT))
	check(g.heard.has("sc_bus") or g.heard.has("sc_balla") or g.heard.has("sc_father"), "those left behind say so")
	print("the shrine")
	g.fear = 0.6
	g.rating = 80.0
	put_bus(Route.SHRINE - 60.0, -5.25, 30)
	await ticks(30)
	print("   ", g.prompt)
	check(g.heard.has("con_pray"), "the conductor asks for it")
	put_bus(Route.SHRINE, -5.25)
	g.rating = 80.0
	g.parked = true
	await ticks(10)
	check(g.events.blessed and g.rating > 84.0 and g.fear < 0.1, "a coin calms everybody (%s, rating %.0f, fear %.2f, police %s, at %.0f of %.0f, %.1f km/h)" % [g.events.blessed, g.rating, g.fear, g.police.state, g.bus.s, Route.SHRINE, g.bus.kmh])
	print("the time keeper")
	for late in [0.0, 200.0]:
		await begin({"traffic": 0, "crowd": 0}, 4)
		put_bus(Route.STOPS[4][2], -5.25)
		g.time = Game.due(4) + late
		g.parked = true
		g.doors = true
		var c0 := g.cash
		await ticks(3)
		print("   ", log)
		check((g.cash == c0 + 500) if late == 0.0 else (g.fines == 500), "%d s late: %s" % [late, "bonus" if late == 0.0 else "money off"])
	print("inspectors")
	g.riders.assign([8, 8, 8, 8])
	log = []
	g.events.inspect_at = 5
	g.events.left(5)
	await ticks(60 * 21)
	check(str(log).contains("Inspectors:") and g.heard.has("con_checker"), "they check the tickets: %s" % [log])
	g.next = g.events.rush
	g.waiting.clear()
	g._prepare()
	check(g.waiting.size() == 22, "office rush: %d people wait" % g.waiting.size())

## Speed limits along the road: signs, the police, and the map that shows them.
func limits() -> void:
	no_stop = true
	for k in Routes.ALL.size():
		main.lay_out(k)
		args["--route"] = str(k)
		await begin({"traffic": 0, "crowd": 0})
		var want: int = (Route.info.limits.size() - 1) * 2
		var signs := {}
		for c in main.world.solids: for o in main.world.solids[c]:
			if o.kind == "sign" and absf(absf(Route.project(o.at.x, o.at.y, o.s).y) - 8.1) < 0.3: signs[o] = Route.project(o.at.x, o.at.y, o.s).x
		check(signs.size() == want, "route %s: %d signs for limits %s" % [Route.info.no, signs.size(), str(Route.info.limits)])
		for o in signs: check(Route.info.limits.any(func(q: Array) -> bool: return absf(q[0] - signs[o]) < 19.0), "a sign stands where the limit changes (%.0f)" % signs[o]) if not Route.info.limits.any(func(q: Array) -> bool: return absf(q[0] - signs[o]) < 19.0) else null
	args["--route"] = "0"
	# 60 is fine where the limit is 60 and not where it is 50.
	for q in [[1500.0, 0], [2700.0, 1]]:
		await begin({"traffic": 0, "crowd": 0})
		Route.TRAPS = [4900.0, 4900.0, 4900.0, 4900.0]
		put_bus(q[0], -5.25, 61)
		for i in 60 * 5:
			pilot_steer(-5.25)
			put_speed(61 / 3.6)
			await tick()
		check(int(g.counts.get("Speeding", 0)) == q[1], "61 km/h with a limit of %d: %s" % [Route.limit(q[0]), str(g.counts)])
	check(Route.allowed(2340.0) == 60 and Route.allowed(2420.0) == 50, "there is time to slow down after a sign")
	await begin({"traffic": 0, "crowd": 0})
	put_bus(1500.0)
	var m: RouteMap = main.h.map
	m.game = g
	m.size = Vector2(210, 230)
	m._scale = 0.5
	m._from = g.bus.middle()
	m._to = Vector2.ZERO
	m._turn = g.bus.yaw
	var ahead := m.spot(1600.0)
	check(ahead.y < -30.0 and absf(ahead.x) < 30.0, "the road ahead is up on the small map (%s)" % ahead)
	check(m.spot(1500.0, 40.0).x > 10.0, "right is right (%s)" % m.spot(1500.0, 40.0))

## Money goes into the savings and parts do what they say.
func garage() -> void:
	Garage.money = 0
	Garage._mods = {}
	check(not Garage.buy(1, "engine"), "nothing can be bought without money")
	Garage.earn(500000)
	var stop := func() -> float:
		await begin({"livery": 1, "traffic": 0, "crowd": 0})
		put_bus(1100, -5.25, 50)
		var s0 := g.bus.s
		for i in 60 * 12:
			g.bus.brake = 1.0
			g.bus.throttle = 0.0
			await tick()
			if g.bus.v < 0.1: break
		return g.bus.s - s0
	var pull := func() -> float:
		await begin({"livery": 1, "traffic": 0, "crowd": 0})
		put_bus(1100, -5.25, 0)
		for i in 60 * 7:
			put_speed(g.bus.v)
			g.bus.throttle = 1.0
			await tick()
		return g.bus.kmh
	var stop0: float = await stop.call()
	var pull0: float = await pull.call()
	var fare0 := g.fare(0, 4)
	for k in Garage.PARTS: while Garage.price(1, k) >= 0: Garage.buy(1, k)
	Garage.choose(1, "name_text", "Test")
	print("   left Rs. ", Garage.money, " ", Garage.mods(1))
	var stop1: float = await stop.call()
	var pull1: float = await pull.call()
	check(stop1 < stop0 - 1.5, "brakes: stops from 50 km/h in %.1f m, was %.1f m" % [stop1, stop0])
	check(pull1 > pull0 + 2.0, "engine: %.0f km/h after 7 s, was %.0f" % [pull1, pull0])
	check(g.fare(0, 4) > fare0, "seats: Rs. %d for four halts, was %d" % [g.fare(0, 4), fare0])
	g.wear_out(10.0)
	check(g.condition > 93.0, "bull bar: a blow of 10 takes %.1f%%" % (100.0 - g.condition))
	check(Garage.level(0, "engine") == 0, "other buses are as they were")
	Garage.money = 1000
	main.game = g
	main._banked = 0
	g.cash = 5000
	g.fines = 3000
	g.condition = 100.0
	main._bank()
	main._bank()
	check(Garage.money == 3000, "takings less fines are saved once (%d)" % Garage.money)
	g.fines = 50000
	main._bank()
	check(Garage.money == 0, "a bad trip empties the savings, no debt (%d)" % Garage.money)

## Every route can be laid out, and at the stand the driver can walk over to another bus and take it.
func stand() -> void:
	for k in Routes.ALL.size():
		if Route.now != k: main.lay_out(k)
		await begin({"traffic": 0, "crowd": 0})
		check(g.world.stand.size() == Routes.ALL.size() - 1 and absf(g.bus.d - Route.bay(k)) < 0.1 and g.at_stop(), "route %s: the bus stands in its bay, the others beside it" % Route.info.no)
		check(g.waiting.size() == 14 and g.waiting.all(func(w: Dictionary) -> bool: return absf(w.p.position.y - Route.height(w.p.s) - 0.31) < 0.25), "people wait on the platform")
	await begin({"traffic": 0, "crowd": 6})
	var got := []
	g.take_bus.connect(func(r: int, l: int) -> void: got.append([r, l]))
	g.toggle_foot()
	for i in 60 * 14:
		await tick()
		if g.foot.state == "out": break
	check(g.foot.state == "out", "the driver got down on the platform (d %.1f, y %.2f)" % [g.foot.me.d, g.foot.me.position.y - Route.height(-10)])
	check(g._other_bus().is_empty(), "no other bus in reach yet")
	var door: Vector3 = g.world.stand[4][2]
	g.foot.me.position = door + Vector3(0.6, 0, 0.6)
	await ticks(20)
	check(not g._other_bus().is_empty(), "standing at the door of route %s" % Routes.ALL[g.world.stand[4][0]].no)
	print("   ", g.prompt)
	g.toggle_foot()
	check(got.size() == 1 and got[0][0] == g.world.stand[4][0], "G takes that bus %s" % [got])

func police() -> void:
	# Speeding past a speed gun: the driver must stop, get down, talk, be fined, get back in and be let go.
	no_stop = true
	await begin({"traffic": 0, "crowd": 6})
	# Next to a traffic light the bus may be braking or pulling away, and so not be speeding: take a post well clear of them.
	if args.has("--trap"): Route.TRAPS[1] = float(args["--trap"])
	else:
		while Route.CROSSINGS.any(func(c: float) -> bool: return absf(c - Route.TRAPS[1]) < 170.0) or Route.allowed(Route.TRAPS[1] - 60.0) > 50 or Route.allowed(Route.TRAPS[1]) > 50 or Route.TRAPS[2] < 1000.0: await begin({"traffic": 0, "crowd": 6})
	var trap: float = Route.TRAPS[1]
	print("posts ", Route.TRAPS)
	put_bus(trap - 230.0, -5.25, Route.limit(trap) - 2.0)
	g.next = 8
	v_max = (Route.limit(trap) + 13.0) / 3.6
	g.police.fixed = {"mood": "strict", "window": false}
	var seen := {}
	var got_down := false
	var nearest := 99.0
	for i in 60 * 150:
		if g.police.busy(): v_max = 12.0
		pilot(DT)
		await tick()
		seen[g.police.state] = true
		if g.police.state == "talk":
			got_down = got_down or (g.foot.state == "out" and g.model.driver.get_parent() == g)
			nearest = minf(nearest, g.foot.me.position.distance_to(g.police.officer.position))
			if g.foot.me.d > -6.6: bad.append("the driver stands in the road")
		if seen.has("back") and g.police.state == "idle": break
	print("states ", seen.keys(), " fines ", g.fines, " at ", roundi(g.bus.s), " after ", roundi(g.time), " s")
	for l in log: print("   ", l)
	for k in ["flag", "walk", "order", "down", "talk", "seat", "back"]: check(seen.has(k), "police reached: " + k)
	check(got_down, "the driver got down from the bus")
	var cop := g.heard.filter(func(n: String) -> bool: return n.begins_with("pol_"))
	check(cop.size() >= 5 and cop.has("pol_go") and not cop.any(func(n: String) -> bool: return n in Lines.RUDE), "the officer is gruff but does not swear (%s)" % [cop])
	check(nearest > 0.9 and nearest < 2.2, "driver and officer stood face to face (%.1f m)" % nearest)
	check(g.foot.state == "seat" and g.model.driver.get_parent() == g.model.body, "the driver is back in the seat")
	check(g.fines == 3000, "fine is Rs. 3,000 (%d)" % g.fines)
	var from := g.bus.s
	g.parked = false
	g.doors = false
	for i in 60 * 8:
		pilot(DT)
		await tick()
	check(g.bus.s > from + 15.0, "the bus drives on afterwards")
	check(g.world.trap_officers[1][0].visible, "the officer is back at the post")
	# Driving past without stopping: nobody follows, but the next post knows.
	put_bus(Route.TRAPS[2] - 150.0, -5.25, 70)
	# Only the speed gun counts here, not driving fast for long.
	g._over = -60.0
	log = []
	for i in 60 * 14:
		g.bus.throttle = 1.0
		g.bus.steer = 0.0
		if g.bus.s > Route.TRAPS[2] + 100.0: break
		pilot(DT)
		g.bus.throttle = 0.8
		g.bus.brake = 0.0
		await tick()
	print("   ", log)
	check(not g.police.busy() and g.police.wanted > 0, "the police cannot follow (%s, owed %d)" % [g.police.state, g.police.wanted])
	put_bus(Route.TRAPS[3] - 110.0, -5.25, 35)
	for i in 60 * 6: if not g.police.busy():
		pilot(DT)
		await tick()
	check(g.police.state == "flag" and g.police.fine >= 6000, "the next post waves the bus down (%s, %d)" % [g.police.state, g.police.fine])
	# A patrol loses a bus that is faster.
	await begin({"traffic": 0})
	put_bus(1000, -5.25, 60)
	g.police.offence("vehicle", "Hit a vehicle", 3000)
	for i in 60 * 40:
		if not g.police.busy(): break
		put_speed(20.0)
		await tick()
	check(not g.police.busy() and g.police.wanted > 0, "a patrol loses a fast bus (%s)" % g.police.state)
	# Different places every trip, and oncoming drivers warn of them.
	var before := str(Route.TRAPS)
	await begin({"traffic": 56, "crowd": 6})
	check(str(Route.TRAPS) != before and Route.TRAPS.size() == 4, "police stand somewhere else: %s" % str(Route.TRAPS))
	put_bus(Route.TRAPS[1] - 330.0, -5.25, 30)
	var flashes := 0
	for i in 60 * 55:
		pilot(DT)
		await tick()
		flashes = maxi(flashes, g.traffic._flashed.size())
		if str(log).contains("flashing"): break
	var moving: int = g.traffic._sorted[-1].filter(func(c: Traffic.Car) -> bool: return c.active and c.v > 2.0).size()
	check(moving > 6, "oncoming traffic is moving (%d)" % moving)
	check(str(log).contains("flashing"), "oncoming drivers flash (%d thought of it)" % flashes)
	await begin({"traffic": 0})
	check(g.mood()[0] in ["Happy", "Calm"], "calm at first: %s" % g.mood()[0])
	g.fear = 0.9
	check(g.mood()[0] == "Terrified", "terrified: %s" % g.mood()[0])
	# Passing an officer who is signalling stop.
	await begin({"traffic": 0})
	put_bus(900, -5.25, 40)
	g.next = 2
	while Route.light_time(1, g.time) < 24.5: g.time += 0.5
	for i in 60 * 6:
		g.bus.throttle = 0.6
		await tick()
	print("signal: ", log)
	check(g.police.busy(), "ignoring the officer brings the police")
	# An unseen red light costs rating but brings no police.
	await begin({"traffic": 0})
	Route.TRAPS = [1450.0, 2690.0, 3400.0, 3960.0]
	put_bus(330, -5.25, 40)
	g.next = 1
	while Route.light_time(0, g.time) < 24.5: g.time += 0.5
	for i in 60 * 3:
		g.bus.throttle = 0.6
		await tick()
	print("unseen: ", log)
	check(not g.police.busy() and str(log).contains("red light"), "an unseen red light costs rating only")

## Every way the police can behave besides the speed gun, one after another. --part=1, 2 or 3 does a third of it.
func scenes() -> void:
	no_stop = true
	var part := int(args.get("--part", "0"))
	if part in [0, 1]:
		for q in [["strict", 1, 3000, "pol_next"], ["fair", 1, 1500, "pol_f_half"], ["strict", 2, 4500, "pol_argue"], ["greedy", 3, 1000, "pol_take"], ["strict", 3, 6000, "pol_bribe"], ["greedy", 4, 3000, "pol_no"], ["tired", 0, 3000, "pol_ticket"]]:
			await _stopped("offence", {"mood": q[0], "window": q[0] != "strict"}, q[1])
			check(g.fines == q[2] and g.heard.has(q[3]), "%s officer, answer %d: Rs. %d (%d), %s" % [q[0], q[1], q[2], g.fines, g.heard.filter(func(n: String) -> bool: return n.begins_with("pol_") or n.begins_with("drv_"))])
			check(g.police.state in ["idle", "back"] and g.foot.state == "seat", "and the bus may go (%s)" % g.police.state)
		var let := 0
		for i in 200:
			g.police.mood = "fair"; g.police.fine = 3000; g.police.stops = 1; g.police.asking = true
			g.police.pick(4)
			if g.police.fine == 0: let += 1
		check(let > 100 and let < 180, "an easy-going officer often only warns (%d of 200)" % let)
	if part in [0, 2]:
		for q in [["papers", "pol_check"], ["breath", "pol_clean"], ["board", "pol_board"]]:
			await _stopped(q[0], {"mood": "strict"}, 1)
			check(g.heard.has(q[1]) and g.fines <= 1500 and g.police.state in ["idle", "back"], "%s: fines %d, %s" % [q[0], g.fines, g.heard.filter(func(n: String) -> bool: return n.begins_with("pol_"))])
		await _stopped("wave", {}, 1)
		check(g.heard.has("pol_wave") and g.fines == 0 and g.bus.s > Route.TRAPS[1], "waved through without stopping (%s)" % g.police.state)
		await _stopped("lift", {}, 1)
		check(g.police.aboard and not g.world.trap_officers[1][0].visible, "the officer has got on")
		g.parked = false
		g.doors = false
		put_bus(Route.TRAPS[2] - 150.0, -5.25, Route.limit(Route.TRAPS[2]) + 14.0)
		for i in 60 * 6:
			g.bus.throttle = 1.0
			g.bus.brake = 0.0
			pilot_steer(-5.25)
			await tick()
		check(not g.police.busy() and g.fines == 0 and str(log).contains("waves to the police"), "no post stops a bus with an officer on board (%s, %d, %.0f km/h at %.0f of %s, %s)" % [g.police.state, g.fines, g.bus.kmh, g.bus.s, Route.TRAPS, log])
		put_bus(Route.STOPS[6][2], -5.6, 0.0)
		g.next = 6
		g.doors = true
		g.bus.throttle = 0.0
		g.bus.brake = 1.0
		await ticks(60 * 4)
		check(not g.police.aboard and g.world.trap_officers[1][0].visible and g.police._off != null, "the officer gets off at a halt (%s, %s, door %.1f, from %.0f, at %.0f %.1f)" % [g.police.aboard, g.police.state, g.model.door_t, g.police._from, g.bus.s, g.bus.d])
		var kinds := {}
		var sets := {}
		for i in 40:
			g.opts.checks = true
			g.police.deal()
			for k in g.police.plans: kinds[k] = true
			sets[str(g.police.plans)] = true
		check(kinds.size() == 6 and sets.size() > 15, "posts differ from trip to trip (%s, %d ways)" % [kinds.keys(), sets.size()])
	if part in [0, 3]:
		for vip in [true, false]:
			await begin({"traffic": 30, "crowd": 6})
			put_bus(900, -5.25, 30)
			g.police.start_convoy(vip)
			for i in 60 * 70:
				pilot(DT)
				if g.bus.d > -4.6: pilot_steer(-5.25)
				await tick()
				if g.police.convoy.is_empty(): break
			check(str(log).contains("let them pass") and not str(log).contains("Hit") and not str(log).contains("Blocked"), "the convoy gets by (%s)" % [log.slice(-3)])
		await begin({"traffic": 0})
		put_bus(900, -1.75, 25)
		g.police.start_convoy(true)
		for i in 60 * 30:
			pilot_steer(-1.75)
			g.bus.brake = 0.0
			g.bus.throttle = 0.5 if g.bus.v < 7.0 else 0.0
			await tick()
			if g.police.wanted > 0: break
		check(g.police.wanted == 5000 and str(log).contains("Blocked"), "blocking it is noted (%d, %s)" % [g.police.wanted, log])
		check(not str(log).contains("Hit"), "and nobody runs into the bus")
		# The next post knows, and has a car waiting. Whoever drives on is followed, and gets away only by speed.
		g.police.convoy.clear()
		g.police.fixed = {"mood": "strict", "window": false}
		g.opts.checks = true
		put_bus(Route.TRAPS[2] - 240.0, -5.25, 35)
		await ticks(3)
		check(g.police.block != null and g.police.block.active, "a patrol car waits at the next post")
		for i in 60 * 40:
			pilot_steer(-5.25)
			put_speed(12.0)
			await tick()
			if g.police.state == "chase": break
		check(g.police.state == "chase" and g.police.car != null, "it follows a bus that does not stop (%s)" % g.police.state)
		for i in 60 * 60:
			pilot(DT)
			await tick()
			if g.police.state == "idle": break
			if g.police.asking: g.police.pick(1)
		check(g.fines >= 10000 and g.foot.state == "seat" and g.police.wanted == 0, "stopping ends it (%d, %s, %s)" % [g.fines, g.police.state, log])

## Comes up to the second post, stops if told to, and gives answer number i.
func _stopped(what: String, how: Dictionary, i: int) -> void:
	await begin({"traffic": 0, "crowd": 0})
	Route.TRAPS = Route.TRAPS.duplicate()
	g.police.fixed = how
	var t: float = Route.TRAPS[1]
	put_bus(t - 70.0, -5.25, 35)
	g.next = 5
	if what == "offence": g.police.offence("speed", "Speeding", 3000)
	else: g.police.start_check(what, 1)
	for k in 60 * 70:
		if what == "wave":
			put_speed(8.0)
			pilot_steer(-5.25)
		elif g.police.state != "lift": pilot(DT)
		await tick()
		if g.police.state == "lift": g.doors = true
		if g.police.asking: g.police.pick(i)
		if not g.police.busy() or g.police.state == "back": break
	print("   ", what, " ", how, " ", log)

func crash() -> void:
	var momentum := func(c: Traffic.Car) -> Vector2: return g.bus.vel * g.bus.mass() + (Vector2(c.body.linear_velocity.x, c.body.linear_velocity.z) if c.body else c.vel) * c.kg
	print("into the back of a standing car at 45 km/h")
	await begin({"traffic": 0, "crowd": 8})
	put_bus(1100, -5.25, 45)
	var c := put_car("car", 1118, -5.0)
	var p0: Vector2 = momentum.call(c)
	for i in 120:
		await tick()
		if c.body: break
	var lost: float = (p0 - momentum.call(c)).length() / p0.length()
	check(c.body != null, "it became a wreck")
	check(lost < 0.12, "momentum is shared, not lost (%.0f%% gone, some to rolling)" % (lost * 100))
	check(g.bus.kmh < 43.0 and g.bus.kmh > 30.0, "the bus slows but is not stopped dead (%.0f km/h)" % g.bus.kmh)
	check(c.model.dents.size() > 0 and g.model.dents.size() > 0, "both are dented")
	g.bus.brake = 0.7
	await ticks(240)
	check(c.body != null and c.body.global_position.y > Route.height(c.s) - 0.4 and c.body.global_position.y < Route.height(c.s) + 1.5, "it stays on the ground (%.2f m)" % (c.body.global_position.y - Route.height(c.s)))
	check(c.s > 1121.0, "it was thrown forward (%.0f m)" % (c.s - 1118.0))
	check(g.condition < 100.0 and g.condition > 40.0, "the bus is damaged (%.0f%%)" % g.condition)
	check(not Crash.overlap(g.bus.middle(), g.bus.yaw, BusPhysics.HALF_LENGTH - 0.1, BusPhysics.HALF_WIDTH - 0.1, c.at, c.yaw, c.length / 2 - 0.15, c.width / 2 - 0.15, Vector2.ZERO).size(), "they do not sit inside each other")
	print("   car: parts missing %s, panes cracked %s; bus: missing %s, cracked %s, lamps %d; loose parts %d" % [String.num_int64(int(c.model.state.z), 2), String.num_int64(int(c.model.state.w), 2), String.num_int64(int(g.model.state.z), 2), String.num_int64(int(g.model.state.w), 2), int(g.model.light.w), g.crash._loose.size()])
	await ticks(60 * 10)
	check(g.crowd.others.any(func(p: Person) -> bool: return p.role == "driver") or c.mode_before == "parked", "its driver got out")
	print("   shouted: ", g.heard, "  police: ", g.police.state)

	print("a fast head-on crash at 70 km/h")
	await begin({"traffic": 0, "crowd": 8})
	put_bus(1100, -5.25, 70)
	c = put_car("hatch", 1125, -5.6, PI, 0.0)
	c.vel = Vector2(-sin(c.yaw), -cos(c.yaw)) * 10.0
	for i in 200: await tick()
	check(c.hurt > 12.0, "it is badly damaged (%.0f)" % c.hurt)
	check(int(c.model.state.z) != 0, "parts came off")
	check(g.crash._loose.size() > 0 or int(c.model.state.z) != 0, "pieces lie about (%d)" % g.crash._loose.size())
	print("   bus %.0f%%, screen left %s right %s" % [g.condition, g.model.has(12), g.model.has(13)])

	print("a motorcycle with a rider at 40 km/h")
	await begin({"traffic": 0, "crowd": 8})
	put_bus(1100, -5.25, 40)
	c = put_car("bike", 1115, -5.0)
	for i in 150: await tick()
	check(c.model.rider == null, "the rider was thrown off")
	check(g.crash.down.size() == 1, "and is on the ground")
	await ticks(200)
	print("   rider %.1f m from the bike" % (g.crash.down[0].doll.chest().distance_to(c.body.global_position) if g.crash.down.size() and c.body else -1.0))

	print("a glancing blow along the side")
	await begin({"traffic": 0, "crowd": 0})
	put_bus(1100, -2.95 - BusPhysics.HALF_WIDTH, 40)
	c = put_car("van", 1116, -2.3)
	for i in 100: await tick()
	check(c.body != null or c.hurt > 0.0, "it was touched")
	check(g.bus.kmh > (32.0 if BusPhysics.EMPTY > 9400.0 else (31.0 if BusPhysics.EMPTY > 9000.0 else 26.0)), "the bus scrapes past (%.0f km/h)" % g.bus.kmh)

	print("a lamp post at 35 km/h")
	await begin({"traffic": 0, "crowd": 0})
	for i in g.world.parking.size(): g.traffic._parked[i] = null
	put_bus(1150, -9.8, 35)
	var after := 0.0
	for i in 180:
		await tick()
		if i == 60: after = g.bus.kmh
	check(g.world.dark.size() >= 1, "the lamp post fell")
	check(str(log).contains("lamp post"), "and it was reported")
	check(after > 8.0, "the bus went through it (%.0f km/h)" % after)

	print("a shop front at 30 km/h")
	await begin({"traffic": 0, "crowd": 0})
	for i in g.world.parking.size(): g.traffic._parked[i] = null
	put_bus(505, -8.0, 30, 0.5)
	for i in 240: await tick()
	check(g.bus.kmh < 6.0 or absf(g.bus.d) < 11.5, "walls stop it (%.0f km/h, d %.1f)" % [g.bus.kmh, g.bus.d])
	check(g.condition < 95.0, "damage %.0f%%" % g.condition)
	print("   ", log)

	print("nothing is left over in a new game")
	await begin({"traffic": 10, "crowd": 4})
	check(g.world.dark.is_empty(), "lamps mended")
	await ticks(30)

func limbs_ok(doll: Ragdoll) -> bool:
	var at := doll.chest()
	var parts: Array = doll.bodies.map(func(b: RigidBody3D) -> Vector3: return b.global_position) if doll.bodies.size() else doll._at.map(func(x: Transform3D) -> Vector3: return x.origin)
	return parts.all(func(p: Vector3) -> bool: return p.is_finite() and p.distance_to(at) < 1.6)

func people() -> void:
	print("someone in front of the bus at 45 km/h")
	await begin({"traffic": 0, "crowd": 14})
	put_bus(1100, -5.25, 45)
	var p := put_person(1115, -5.0, 0.6)
	var marks0 := g.crash.marks._next
	for i in 90: await tick()
	check(p.doll != null, "they were knocked down")
	check(g.hurt == 1, "it was counted")
	check(g.crash.marks._next > marks0, "there is blood on the road (%d marks)" % (g.crash.marks._next - marks0))
	check(p.look.y > 0.1 and g.model.light.z > 0.1, "and on them and the bus")
	g.bus.brake = 0.8
	await ticks(300)
	check(p.doll != null and limbs_ok(p.doll), "the body hangs together")
	check(p.doll and p.doll.chest().y - Route.height(p.s) < 0.7 and p.doll.chest().y > Route.height(p.s) - 0.1, "and lies on the ground (%.2f m)" % (p.doll.chest().y - Route.height(p.s)))
	check(p.s > 1117.0, "thrown %.1f m" % (p.s - 1115.0))
	await ticks(60 * 6)
	check(p.doll and p.doll.bodies.is_empty(), "the body has come to rest")
	check(g.police.busy(), "the police come (%s)" % g.police.state)
	print("   shouted: ", g.heard)
	print("   ", log)

	print("someone knocked over slowly gets up again")
	await begin({"traffic": 0, "crowd": 0})
	put_bus(1100, -5.25, 10)
	p = put_person(1108, -5.0, 2.0, "Female_Adult_05")
	for i in 100: g.bus.throttle = 0.12; await tick()
	check(p.doll != null, "they fell")
	g.bus.throttle = 0.0
	g.bus.brake = 0.9
	await ticks(60 * 20)
	check(p.doll == null, "and got up (%s)" % [g.crash.down.map(func(e: Dictionary) -> String: return "hurt %.1f bad %s wait %.1f" % [e.hurt, e.bad, e.wait])])

	print("pushed aside at walking pace")
	await begin({"traffic": 0, "crowd": 0})
	put_bus(1100, -5.25, 3)
	p = put_person(1100.9 + BusPhysics.HALF_LENGTH, -5.0)
	for i in 150: g.bus.v = 0.8; await tick()
	check(p.doll == null and p.s > 1101.1 + BusPhysics.HALF_LENGTH, "moved out of the way without falling (%.1f)" % p.s)

	print("people run out of the way")
	await begin({"traffic": 0, "crowd": 0})
	put_bus(1100, -8.6, 26)
	var saved := 0
	var list := []
	for i in 6:
		var q := put_person(1122 + i * 4, -8.2 - i % 2, PI if i % 2 else 0.0, People.MEN[i % 6])
		q.nerve = 0.3 + i * 0.05
		list.append(q)
	for i in 230: g.bus.throttle = 0.3; await tick()
	for q in list: if q.doll == null: saved += 1
	check(saved >= 3, "%d of 6 jumped clear" % saved)
	print("   shouted: ", g.heard)

	print("tearing away from a stop past a crowd")
	await begin({"traffic": 0, "crowd": 24})
	g.next = 1
	put_bus(560, -5.6, 5)
	# A post nearby would have the conductor talk instead.
	Route.TRAPS = [4900.0, 4900.0, 4900.0, 4900.0]
	for i in range(0, 13): g.riders.append(8)
	var most := 0.0
	for i in 60 * 14:
		g.bus.throttle = 1.0
		g.bus.steer = 0.0
		pilot_steer(-5.7)
		await tick()
		most = maxf(most, g.fear)
	print("   %d km/h, fear %.2f, shouted: %s" % [g.bus.kmh, most, g.heard])
	check(g.heard.any(func(n: String) -> bool: return n.begins_with("sc_")), "people on the pavement shout")
	check(g.heard.any(func(n: String) -> bool: return n.begins_with("ps_") or n == "con_slow" or n == "pas_slow" or n == "slow"), "passengers shout")
	# Swearing is rare: out of three hundred angry shouts within four minutes one at most, and only from men.
	check(g.heard.filter(func(n: String) -> bool: return n in Lines.RUDE).size() <= 1, "hardly anybody swears")
	var men := g.crowd.walkers.filter(func(p: Person) -> bool: return not p.who.contains("Female"))
	var women := g.crowd.walkers.filter(func(p: Person) -> bool: return p.who.contains("Female"))
	g._swear_at = 0.0
	g._where_at = 0.0
	var foul := 0
	for turn in 300: if g.choose(g.crowd._angry(men[turn % men.size()])) in Lines.RUDE: foul += 1
	check(foul == 1, "one swear word in 300 angry shouts (%d)" % foul)
	g._swear_at = 0.0
	for turn in 100: if women.size() and g.choose(g.crowd._angry(women[turn % women.size()])) in Lines.RUDE: foul += 1
	check(foul == 1, "women never swear")
	check(Lines.RUDE.size() == 2 and Lines.RUDE.all(func(n: String) -> bool: return n.begins_with("sc_")), "police, drivers and passengers have no swear words at all")
	check(g.heard.filter(func(n: String) -> bool: return n.contains("_where")).size() <= 1, "\"koheda huththo yanne\" is said once at most")
	check(not g.heard.any(func(n: String) -> bool: return n.begins_with("ps_") and n in Lines.RUDE), "passengers do not swear")
	await begin({"traffic": 0, "crowd": 24, "rude": false})
	g.next = 1
	put_bus(560, -5.6, 5)
	for i in range(0, 13): g.riders.append(8)
	for i in 60 * 12: g.bus.throttle = 1.0; pilot_steer(-5.7); await tick()
	check(g.heard.size() > 0 and not g.heard.any(func(n: String) -> bool: return n in Lines.RUDE), "no swearing when it is switched off (%s)" % [g.heard])

func pilot_steer(d: float) -> void:
	var b := g.bus
	var p := Route.place(b.s + 7 + b.v * 0.9, d)
	var dx := p.x - b.x
	var dz := p.z - b.z
	var side := dx * -cos(b.yaw) + dz * sin(b.yaw)
	b.steer = clampf(atan(11.2 * side / (dx * dx + dz * dz)) / (0.72 / (1 + pow(b.v / 8.5, 2))), -1, 1)

func on_foot() -> void:
	await begin({"traffic": 0, "crowd": 4})
	put_bus(1100, -5.3)
	await ticks(5)
	g.toggle_foot()
	for i in 60 * 14:
		await tick()
		if g.foot.state == "out": break
	check(g.foot.state == "out" and g.foot.me.d < -6.9, "the driver got down on the pavement (d %.1f)" % g.foot.me.d)
	check(absf(g.foot.me.position.y - Route.height(g.foot.me.s) - 0.16) < 0.05, "with both feet on it")
	g.foot.yaw = g.bus.yaw - PI / 2
	g.wish = Vector2(0, 1)
	await ticks(200)
	var r := g.foot.me.flat() - g.bus.middle()
	check(r.dot(g.bus.right()) < -BusPhysics.HALF_WIDTH - 0.15, "cannot walk through the bus (%.2f m from its middle)" % absf(r.dot(g.bus.right())))
	g.foot.yaw = g.bus.yaw + PI / 2
	await ticks(400)
	check(absf(g.foot.me.d) < 12.4, "nor through walls (d %.1f)" % g.foot.me.d)
	g.wish = Vector2.ZERO
	g.toggle_foot()
	check(g.foot.state == "out", "has to be at the door to get back in")
	g.foot.me.position = g.model.door_world(0) + Vector3(0, 0.1, 0)
	g.toggle_foot()
	for i in 60 * 14:
		await tick()
		if g.foot.state == "seat": break
	check(g.foot.state == "seat", "got back in")
	g.parked = false
	g.bus.throttle = 1.0
	for i in 200: g.bus.throttle = 1.0; await tick()
	check(g.bus.kmh > 10.0, "and drove off")

## How quickly each engine setting gets the bus going, on the level with 20 people on board.
## A bus that races ours, one that blocks the road, and a car driver with a temper.
func rivals() -> void:
	await begin({"traffic": 8, "crowd": 10, "livery": 3}, 2)
	put_bus(1330, -5.25, 38)
	g.next = 3
	no_stop = true
	g.rival.send(false)
	check(g.rival.busy(), "another bus sets off")
	var seen := {}
	var had := g.waiting.size()
	v_max = 9.0
	for i in 60 * 85:
		pilot(DT)
		if g.next > 3: break
		if g.bus.s > 1750.0: g.bus.throttle = 0.0; g.bus.brake = 0.5 if g.bus.s > 1760 else 0.1
		await tick()
		seen[g.rival.state] = roundi(g.time)
		if g.rival.taken >= 2: break
	print("   ", seen, " passes ", g.rival.passes, " took ", g.rival.taken, " of ", had)
	check(g.rival.passes >= 1, "it overtakes")
	check(g.rival.taken >= 1, "it takes waiting passengers")
	# A hostile one stops in front and its driver gets out; we beat him or he goes.
	await begin({"traffic": 0, "crowd": 6, "livery": 3}, 2)
	put_bus(1330, -5.25, 38)
	g.next = 3
	g.rival.send(true)
	seen = {}
	var hit := 100.0
	for i in 60 * 75:
		pilot(DT)
		await tick()
		seen[g.rival.state] = roundi(g.time)
		hit = g.condition
		if g.rival.state == "out": break
	print("   ", seen, " bus ", hit, " gap ", g.rival.c.s - g.bus.s)
	check(g.rival.state == "out" and g.rival.man != null, "the driver blocks the road and gets out")
	check(hit > 99.0, "without running into him")
	for i in 60 * 80:
		g.bus.throttle = 0.0
		await tick()
		seen[g.rival.state] = roundi(g.time)
		if g.rival.state == "idle": break
	var at := g.rival.c.s
	for i in 60 * 5: await tick()
	check(g.rival.state == "idle" and g.rival.c.s > at + 5.0, "and drives off in the end %s" % str(seen))
	# Road rage from a car.
	await begin({"traffic": 0, "crowd": 6}, 2)
	put_bus(700, -5.25, 38)
	g.next = 2
	var car := g.traffic.make("van")
	car.dir = 1
	g.traffic._sorted[1].append(car)
	car.lane = 0
	g.traffic._spawn(car, 660.0)
	g.rival.provoke(car, 1.0)
	for i in 60 * 60:
		pilot(DT)
		await tick()
		if g.rival.state == "out": break
	check(g.rival.state == "out", "an angry car driver stops the bus too (%s)" % g.rival.state)

## Another bus, ahead or beside us.
func _bus_at(s: float, lane := 0, dir := 1) -> Traffic.Car:
	var c := g.traffic.make("bus", "1")
	c.dir = dir
	g.traffic._sorted[dir].append(c)
	c.lane = lane
	g.traffic._spawn(c, g.bus.s - 60.0)
	c.s = s
	g.traffic.place(c)
	return c

func talking() -> void:
	await begin({"traffic": 0, "crowd": 8}, 2)
	put_bus(1330)
	g.rival.wait = 999.0
	g.brawl.next_duel = 999.0
	check(g.talk.near() == null, "nobody to talk to on an empty road")
	var c := _bus_at(1322.0)
	for i in 200:
		await tick()
		if absf(c.s - g.bus.s) < 6.0: break
	check(g.talk.near() == c, "a bus alongside can hear us")
	g.talk.toggle()
	for i in 360: await tick()
	check(g.talk.open() and c.v < 0.3 and absf(c.s - g.bus.s) < 24.0, "it stops to talk (%.1f m/s, %.0f m)" % [c.v, c.s - g.bus.s])
	g.talk.temper = 0.1
	g.talk.pick(1)
	for i in 60 * 8: await tick()
	check(g.heard.any(func(n: String) -> bool: return n in ["rv_hi", "rv_hi2", "rv_cops", "rv_clear"]), "a friendly word gets a friendly answer")
	g.talk.toggle()
	var at := c.s
	for i in 60 * 8: await tick()
	check(not g.talk.open() and not g.rival.busy() and c.s > at + 5.0, "and he drives on")
	# Asking for the turn.
	await begin({"traffic": 0, "crowd": 8}, 2)
	put_bus(1330)
	g.rival.wait = 999.0
	g.brawl.next_duel = 999.0
	c = _bus_at(g.bus.s + 14.0, 1)
	c.v = 0.0
	g.talk.toggle()
	g.talk.temper = -1.0
	g.talk.pick(2)
	for i in 60 * 7: await tick()
	check(g.heard.has("rv_yes") and c.v < 0.3, "asked nicely, he waits for us")
	for i in 60 * 14: await tick()
	check(not g.talk.open() and c.v > 1.0, "but not for ever")
	# Told off again and again, he gets out and it comes to blows.
	await begin({"traffic": 0, "crowd": 8}, 2)
	put_bus(1330)
	g.rival.wait = 999.0
	g.brawl.next_duel = 999.0
	c = _bus_at(g.bus.s + 14.0, 1)
	c.v = 0.0
	g.talk.toggle()
	g.talk.temper = 0.3
	for k in 4:
		g.talk.pick(3)
		for i in 60 * 7:
			await tick()
			if g.rival.state == "out": break
		if g.rival.state == "out": break
	check(g.rival.state == "out" and g.rival.man != null, "told off too often, he gets out")
	g.toggle_foot()
	for i in 60 * 25:
		await tick()
		if g.fight.foe: break
	check(g.fight.foe != null, "and the fight starts")
	# On foot beside a standing bus, daring him.
	await begin({"traffic": 0, "crowd": 8}, 2)
	put_bus(1330)
	g.rival.wait = 999.0
	c = _bus_at(1343.0, 0)
	c.halt = c.s
	c.v = 0.0
	g.toggle_foot()
	for i in 60 * 12:
		await tick()
		if g.foot.state == "out" and g.foot.free and g.foot.me.target == null: break
	g.foot.me.position = Route.place(c.s, c.d - 2.2, 0.2)
	g.foot.me.s = c.s
	for i in 5: await tick()
	check(g.talk.near() == c, "on foot, the bus beside us can hear")
	g.talk.toggle()
	g.talk.pick(4)
	for i in 60 * 20:
		await tick()
		if g.fight.foe: break
	check(g.fight.foe != null, "dared on foot, he gets down and fights")
	# On the move: he overtakes and blocks the road.
	await begin({"traffic": 0, "crowd": 8}, 2)
	put_bus(1330, -5.25, 30)
	g.next = 3
	g.rival.wait = 999.0
	c = _bus_at(1318.0)
	c.v = 8.0
	no_stop = true
	for i in 60 * 50:
		pilot(DT)
		await tick()
		if i == 30: g.talk.toggle()
		if i == 90:
			check(g.talk.open(), "talking on the move")
			g.talk.pick(4)
		if g.rival.state == "out": break
	check(g.rival.state == "out", "dared on the move, he blocks the road and gets out (%s)" % g.rival.state)
	check(g.condition > 99.0, "without hitting us")

## Until something is true, or the time is up.
func until(secs: float, done: Callable, each := Callable()) -> bool:
	for i in int(secs * 60):
		if done.call(): return true
		if each.is_valid(): each.call()
		await tick()
	return done.call()

## Turns, passengers and races: what the other buses fight over.
func races() -> void:
	# First at the stop: extra fares, and a sore loser.
	await begin({"traffic": 0, "crowd": 8, "livery": 3}, 2)
	put_bus(1040, -5.25, 60)
	v_max = 17.0
	g.next = 2
	g.rival.sore = 1.0
	g.rival.mate_chance = 1.0
	g.rival.send(false, -80.0, "race")
	check(g.rival.goal == 2, "a race to the next stop is on")
	var said := [""]
	var stand := func() -> void:
		pilot(DT)
		if g.prompt.begins_with("RACE"): said[0] = g.prompt
	await until(60, func() -> bool: return g.rival.won > 0, stand)
	check(said[0].begins_with("RACE to Town Hall"), "the race is on the screen: " + said[0])
	check(g.rival.won == 1 and g.cash >= 500, "won the race (Rs. %d)" % g.cash)
	var out: bool = await until(90, func() -> bool: return g.rival.state == "out", pilot.bind(DT))
	check(out and g.heard.has("rv_lost"), "the loser blocks the road and gets out (%s)" % g.rival.state)
	# Beat the driver, and his conductor comes as well.
	if out:
		var first := g.rival.man
		await until(12, func() -> bool: return g.bus.kmh < 0.5, func() -> void: g.bus.throttle = 0.0; g.bus.brake = 0.6)
		g.toggle_foot()
		await until(8, func() -> bool: return g.foot.state == "out" and g.foot.free)
		g.foot.me.position = first.position + Vector3(0.9, 0, 0)
		await until(10, func() -> bool: return g.fight.foe != null)
		print("   on foot ", g.foot.state, g.foot.free, " mood ", first.mood, " role ", first.role, " far ", first.flat().distance_to(g.foot.me.flat()), " police ", g.police.state, " rival ", g.rival.state, " foe ", g.fight.foe)
		check(g.fight.foe == first, "the driver fights")
		g.fight.foe_hp = 1.0
		await until(10, func() -> bool: return g.fight.foe == null, func() -> void:
			if g.fight.foe: g.fight.foe_hp = minf(g.fight.foe_hp, 1.0)
			g.fight.punch())
		var second: bool = await until(6, func() -> bool: return g.rival.man != first and g.rival.man != null)
		check(second or g.police.busy(), "then the conductor comes, unless the police have been called (%s)" % g.police.state)
		if second:
			var there: bool = await until(20, func() -> bool: return g.fight.foe == g.rival.man)
			check(there, "and fights too")
	# Whose turn was it?
	await begin({"traffic": 0, "crowd": 6}, 1)
	put_bus(200, -5.25, 40)
	g.next = 1
	g.rival.send(true, -72.0, "turn")
	out = await until(80, func() -> bool: return g.rival.state == "out", pilot.bind(DT))
	check(out and g.heard.has("rv_turn"), "a fight over whose turn it is (%s)" % g.rival.state)
	check(g.condition > 99.0, "without a crash")
	# Both at one stop: whose passengers?
	await begin({"traffic": 0, "crowd": 6}, 2)
	put_bus(985, -5.25, 30)
	g.next = 2
	v_max = 8.0
	g.rival.send(false, -40.0, "passengers")
	out = await until(90, func() -> bool: return g.rival.state == "out", pilot.bind(DT))
	check(out and g.heard.has("rv_mine"), "a fight over passengers at the stop (%s, took %d)" % [g.rival.state, g.rival.taken])

## Other crews fighting at the roadside, and other buses racing.
func street() -> void:
	await begin({"traffic": 20, "crowd": 14}, 2)
	put_bus(1290, -5.25, 40)
	g.next = 3
	var ok := false
	for i in 20:
		ok = g.brawl.start(1400.0 + i * 3.0)
		if ok: break
	check(ok and g.brawl.buses.size() == 2 and g.brawl.men.size() == 2, "two crews at the roadside")
	var up := func() -> bool: return g.brawl.buses.is_empty()
	var seen := {}
	await until(70, up, func() -> void:
		pilot(DT)
		if g.brawl.men.size(): seen["gap"] = maxf(seen.get("gap", 0.0), g.brawl.men[0].flat().distance_to(g.brawl.men[1].flat())))
	check(g.brawl.blows >= 5, "they hit each other (%d blows)" % g.brawl.blows)
	check(seen.gap < 2.6, "and stay close (%.1f m)" % seen.gap)
	check(g.heard.has("rv_turn") or g.heard.has("rv_mine"), "and shout about it")
	check(g.brawl.buses.is_empty() and g.brawl.men.is_empty(), "and are gone once out of sight")
	var past := 0
	await begin({"traffic": 20, "crowd": 6}, 2)
	put_bus(1290, -5.25, 40)
	g.next = 3
	no_stop = true
	v_max = 9.0
	check(g.brawl.duel(), "two buses race")
	var both: Array = g.brawl.pack.map(func(q: Array) -> Traffic.Car: return q[0])
	await until(45, func() -> bool: return both.all(func(c: Traffic.Car) -> bool: return c.s > g.bus.s + 15.0), pilot.bind(DT))
	for c in both: if c.s > g.bus.s + 15.0: past += 1
	check(past >= 1, "%d of %d went past" % [past, both.size()])
	check(g.condition > 99.0, "without hitting anything (%d)" % g.condition)

## How much happens in some minutes of ordinary driving.
func often() -> void:
	await begin({"traffic": 24, "crowd": 14})
	for i in 60 * int(args.get("--secs", "360")):
		pilot(DT)
		await tick()
		if g.finished: break
	var n := g.rival.met
	print("   ", roundi(g.time), " s, at ", roundi(g.bus.s), ": rivals ", g.rival.met, " races ", g.rival.races, " won ", g.rival.won, " lost ", g.rival.lost, " fights ", g.rival.fights, " roadside ", g.brawl.fights, " duels ", g.brawl.duels, " bus ", roundi(g.condition), " fines ", g.fines)
	for l in log: print("      ", l)
	check(n + g.brawl.fights + g.brawl.duels >= g.time / 60.0, "something at least every minute")

## The expressway: a ticket at one end, the toll at the other, nobody on foot, no slow vehicles, and 100 is allowed.
func express() -> void:
	if Route.now != World.EX: main.lay_out(World.EX)
	args["--route"] = str(World.EX)
	no_stop = true
	var was := v_max
	v_max = 27.0
	var part: String = args.get("--part", "")
	if part in ["", "1"]:
		await begin({"traffic": 40, "crowd": 14})
		g.next = 1
		put_bus(380, -5.25, 30)
		var fast := 0.0
		var slow := {}
		var walk := 0
		for i in 60 * 85:
			v_max = Route.limit(g.bus.s + 25.0) / 3.6 - 0.6
			pilot(DT)
			await tick()
			fast = maxf(fast, g.bus.kmh)
			if g.bus.s > 900.0:
				for c in g.traffic.cars: if c.active and c.mode == "rail" and c.kind in Traffic.SLOW and Route.express(c.s) and absf(c.s - g.bus.s) < 60.0: slow[c] = c.kind
				for p in g.crowd.near: if Route.express(p.s) and p.role == "walk": walk += 1
			if g.bus.s > 1900.0: break
		check(g.toll.gates[0].done and log.any(func(l: String) -> bool: return l.contains("Ticket taken")), "a ticket is taken at the gate")
		check(not log.any(func(l: String) -> bool: return l.contains("Speeding")), "up to %d km/h without a fine at s %d" % [fast, g.bus.s])
		check(fast > 70.0, "the bus gets up to speed (%d km/h)" % fast)
		check(slow.is_empty() and walk == 0, "no three-wheelers, motorcycles or people (%s, %d)" % [slow.values(), walk])
		check(g.condition > 99.0, "nothing hit (%d%%) %s" % [g.condition, log])
	if part in ["", "2"]:
		await begin({"traffic": 0, "crowd": 0})
		g.next = 1
		g.cash = 5000
		put_bus(3040, -5.25, 40)
		g.toll.gates[0].done = true
		for i in 60 * 40:
			pilot(DT)
			await tick()
			if g.bus.s > 3230.0: break
		check(g.cash == 5000 - Toll.PRICE, "the toll is paid on the way out (%d left)" % g.cash)
		# And straight through the arm.
		no_toll = true
		await begin({"traffic": 0, "crowd": 0})
		put_bus(330, -5.25, 40)
		for i in 60 * 14:
			pilot(DT)
			await tick()
		no_toll = false
		check(log.any(func(l: String) -> bool: return l.contains("Drove through the toll gate")), "driving through the arm is an offence")
		# Into the barrier in the middle: it must hold.
		await begin({"traffic": 0, "crowd": 0})
		put_bus(1500, -5.25, 70, -0.25)
		var most := -9.0
		for i in 60 * 5:
			g.bus.throttle = 0.4
			await tick()
			most = maxf(most, g.bus.d)
		check(most < 0.6, "the barrier keeps the bus on its side (%.1f)" % most)
	v_max = was

## How much passengers say while the bus is driven hard inside the speed limit.
func calm() -> void:
	# The same, driven hard but inside the limit: full gas up to it, some seconds along at it, then hard on the brake.
	var said := []
	for start in ([int(args["--at"])] if args.has("--at") else [760, 1500, 2300]):
		await begin({"traffic": 0, "crowd": 0, "power": 1.6}, 1)
		put_bus(start, -5.25, 30)
		for i in 20: g.riders.append(8)
		var held := 0.0
		var hard := false
		var worst := 0.0
		for i in 60 * 60:
			pilot_steer(-5.25)
			var top := Route.allowed(g.bus.s) - 1.0
			held += DT if g.bus.kmh > top - 2.0 else 0.0
			if held > 4.0: hard = true
			if g.bus.kmh < 12.0:
				hard = false
				held = 0.0
			g.bus.throttle = 1.0 if not hard and g.bus.kmh < top else 0.0
			g.bus.brake = 1.0 if hard else (0.3 if g.bus.kmh > top + 1.0 else 0.0)
			await tick()
			worst = maxf(worst, g.fear)
		said.append(g.heard.filter(func(n: String) -> bool: return n.begins_with("ps_") or n in ["pas_slow", "slow", "careful", "con_slow"]))
		print("   hard but inside the limit, a minute: ", said[-1], " most fear %.2f, s %d, log %s" % [worst, g.bus.s, log.slice(-3)])
	check(said.reduce(func(n: int, q: Array) -> int: return n + q.size(), 0) <= said.size() * 2, "passengers stay fairly quiet inside the limit")

## Plays a noisy minute through the real sound player: nobody may talk over anybody else.
func voices() -> void:
	var snd: Sound = main.sound
	await begin({"traffic": 56, "crowd": 30}, 1)
	g.sound = snd
	snd.con_at = g.conductor.me
	var said := []
	var clock := [0.0]
	snd.spoke.connect(func(n: String) -> void: said.append([n, clock[0], snd._left]))
	put_bus(760, -5.6, 30)
	for i in 14: g.riders.append(8)
	for i in 60 * 45:
		if g.police.busy() == false: pilot(DT)
		g.bus.throttle = 0.9 if i % 400 < 300 else 0.0
		if i == 60 * 20: g.police.offence("red", "Ran a red light", 3000)
		await tick()
		snd.update(g.bus, false, false, DT)
		clock[0] += DT
	var over := 0
	var busy := 0.0
	for k in said.size() - 1:
		busy += said[k][2]
		if said[k + 1][1] < said[k][1] + said[k][2] - 0.05 and Sound.rank(said[k + 1][0]) < 3: over += 1
	print("   asked for %d lines, heard %d, talking %d%% of the time" % [g.heard.size(), said.size(), busy / 45.0 * 100.0])
	print("   ", said.map(func(q: Array) -> String: return "%.1f %s" % [q[1], q[0]]))
	check(over == 0, "nobody talks over anybody else (%d)" % over)
	check(said.size() > 3 and busy < 32.0, "there is talk, and there is quiet")
	# How much is shouted in a minute of racing past people, and by whom.
	g.sound = null
	await begin({"traffic": 20, "crowd": 30, "power": 2.4}, 1)
	put_bus(760, -5.6, 40)
	for i in 20: g.riders.append(8)
	for i in 60 * 60:
		pilot_steer(-5.25 if i % 300 < 150 else -4.2)
		g.bus.throttle = 1.0 if i % 420 < 330 else 0.0
		g.bus.brake = 0.0 if i % 420 < 330 else 1.0
		await tick()
	var inside := g.heard.filter(func(n: String) -> bool: return n.begins_with("ps_") or n in ["pas_slow", "slow", "careful"])
	var street_ := g.heard.filter(func(n: String) -> bool: return n.begins_with("sc_") or n == "by_mad")
	print("   racing for a minute: passengers %s, street %s, all %d" % [inside, street_, g.heard.size()])
	check(inside.size() in range(1, 7) and street_.size() < 9, "a few remarks, no uproar")
	var women := 0
	await begin({"traffic": 0, "crowd": 30}, 1)
	for i in 2000: if Lines.RUDE.has(g.crowd._angry(g.crowd.walkers.filter(func(p: Person) -> bool: return p.who.contains("Female"))[0])[0]): women += 1
	check(women == 0, "women never swear (%d of 2000)" % women)
	await begin({"traffic": 0, "crowd": 6}, 1)
	put_bus(700, -5.25, 30)
	g.riders.clear()
	for i in 20: g.riders.append(8)
	for i in 60 * 75:
		pilot(DT)
		await tick()
	var real := g.heard.filter(func(n: String) -> bool: return n.begins_with("con_real"))
	print("   the conductor: ", g.heard.filter(func(n: String) -> bool: return n.begins_with("con_")))
	check(real.size() > 0, "the real conductor is heard (%d times)" % real.size())
	for n in Lines.TEXT: if not ResourceLoader.exists("res://assets/voice/%s.wav" % n): bad.append("no sound for " + n)

func power() -> void:
	var tops := []
	for k in [1.0, 1.6, 2.4]:
		var b := BusPhysics.new()
		b.boost = k
		b.passengers = 20
		b.reset(700.0, -1.75)
		b.throttle = 1.0
		var at := {}
		var t := 0.0
		while t < 60.0:
			b.step(DT, false, false)
			t += DT
			for v in [40, 60, 80]: if b.kmh >= v and not at.has(v): at[v] = snappedf(t, 0.1)
			var s := b.s
			if s > 1500.0: b.x += Route.place(700.0, -1.75).x - Route.place(s, -1.75).x; b.z += Route.place(700.0, -1.75).z - Route.place(s, -1.75).z; b.s = 700.0
			b.yaw = Route.yaw(b.s)
		tops.append(b.kmh)
		print("engine %.1f: seconds to 40, 60, 80 km/h: %s, after a minute %.0f km/h" % [k, at, b.kmh])
	check(tops[2] > tops[0], "a stronger engine is faster")

## Hits a car, gets down, and fights its driver: once hitting back, once not.
func fight() -> void:
	for lose in [false, true]:
		await begin({"traffic": 0, "crowd": 8, "driver": 3 if lose else 1})
		put_bus(1100, -5.25, 30)
		var c := put_car("car", 1114, -5.0)
		for i in 60 * 3:
			g.bus.brake = 0.7 if c.body else 0.0
			if c.body: c.mode_before = "rail"
			await tick()
		g.police._clear()
		g.parked = true
		for i in 60 * 14:
			await tick()
			if g.crowd.others.any(func(p: Person) -> bool: return p.role == "driver"): break
		check(g.crowd.others.any(func(p: Person) -> bool: return p.role == "driver"), "the other driver got out")
		await ticks(120)
		g.police._clear()
		g.toggle_foot()
		var began := false
		for i in 60 * 60:
			await tick()
			g.police._clear()
			if g.foot.state != "out": continue
			began = began or g.fight.foe != null
			var r := g.fight.rival(60.0)
			g.wish = Vector2.ZERO
			if r and g.fight.foe == null and r.flat().distance_to(g.foot.me.flat()) > 2.0:
				var to := r.flat() - g.foot.me.flat()
				g.foot.yaw = atan2(-to.x, -to.y)
				g.wish = Vector2(0, 1)
			if not lose: g.fight.punch()
			if g.fight.won or g.fight.lost: break
		check(began, "a fight began")
		check(g.fight.lost == 1 if lose else g.fight.won == 1, "it was %s (me %.0f, him %.0f)" % ["lost" if lose else "won", g.fight.hp, g.fight.foe_hp])
		g.wish = Vector2.ZERO
		await ticks(60 * 14)
		check(g.fight.fallen == false and g.foot.free and g.foot.me.doll == null, "the player is on their feet")
		print("   shouted: ", g.heard)

## Kinds of things the city is made of, told apart by how far off they are drawn; for speed tests.
func _kind(n: Node) -> String:
	var v := n as GeometryInstance3D
	return "" if v == null else ("m" if n is MultiMeshInstance3D else "r") + str(int(v.visibility_range_end)) + ("" if v.cast_shadow else "x")
func city() -> String:
	var c := {}
	for n in main.world.get_children(): if _kind(n) != "": c[_kind(n)] = c.get(_kind(n), 0) + 1
	var o := ""
	for k in c: o += "|%s:%d " % [k, c[k]]
	return o
func show_kind(k: String, on: bool) -> void: for n in main.world.get_children(): if _kind(n) == k: n.visible = on

func key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func grab(n: String, dir := "--ui") -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [args[dir], n], 0.9)

func wait(t: float) -> void: await get_tree().create_timer(t).timeout

## Plays through the real menu with real key and mouse events and sound on.
func ui() -> void:
	main._quality(1)
	main.to_menu()
	await wait(1.5)
	await grab("menu")
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: bad.append("no pointer on the menu")
	main.start()
	g = main.game
	await wait(0.5)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: bad.append("mouse is not captured while driving")
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(120, 0)
	m.screen_relative = Vector2(120, 0)
	Input.parse_input_event(m)
	await wait(0.2)
	print("look after moving the mouse with no button: ", g.look)
	if absf(g.look.x) < 0.1: bad.append("moving the mouse did not look around")
	key(KEY_O, true); key(KEY_O, false)
	await wait(18.0)
	print("boarded ", g.riders.size(), ", voice playing: ", main.sound._voice.playing, ", engine: ", main.sound._p.engine_idle.playing)
	if g.riders.is_empty(): bad.append("nobody boarded")
	key(KEY_O, true); key(KEY_O, false); key(KEY_P, true); key(KEY_P, false)
	key(KEY_W, true)
	await wait(4.0)
	print("speed ", g.bus.kmh)
	if g.bus.kmh < 8: bad.append("W did not move the bus")
	key(KEY_C, true); key(KEY_C, false)
	await wait(0.5)
	await grab("cab")
	key(KEY_W, false)
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await wait(0.3)
	if main.running or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: bad.append("Esc did not pause and free the pointer")
	await grab("paused")
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
	await wait(0.3)
	if not main.running: bad.append("Esc did not resume")

func shot(n: String, at = null, to = null, fov := 45.0) -> void:
	for i in 4:
		g.frame(DT)
		main.update_hud()
		if at != null:
			g.cam.global_position = at
			g.cam.look_at(to)
			g.cam.fov = fov
		await get_tree().process_frame
	await grab(n, "--shots")
	print("shot ", n)

## Runs the game for a while with the picture kept up to date.
func roll(secs: float, each := Callable()) -> void:
	for i in int(secs * 60):
		if each.is_valid(): each.call()
		await tick()
		g.frame(DT)

func shots() -> void:
	main._quality(int(args.get("--quality", "1")))
	main.hud.show()
	var only: String = args.get("--only", "")
	var want := func(n: String) -> bool: return only == "" or n in only.split(",")
	var list := [
		["pettah", {}, 0, 60.0, 0, 3], ["driver", {}, 0, 100.0, 1, 0.4], ["officer", {}, 2, 921.0, 0, 3],
		["stupa", {"livery": 1}, 4, 1950.0, 2, 2], ["night", {"time": "night"}, 6, 3000.0, 0, 3], ["night_cab", {"time": "night"}, 6, 3010.0, 1, 1],
		["rain", {"rain": true, "livery": 2}, 1, 300.0, 0, 3], ["sunset", {"time": "evening"}, 7, 3800.0, 2, 3], ["road", {}, 1, 420.0, 3, 3]]
	for q in list:
		if not want.call(q[0]): continue
		await begin(q[1], q[2])
		put_bus(q[3])
		g.parked = q[0] == "pettah"
		no_stop = q[0] != "pettah"
		g.camera_mode = q[4]
		if q[0] == "officer": while Route.light(1, g.time) != 2: g.time += 0.5
		if args.has("--hide"): g.model.driver.hide()
		await roll(q[5], pilot.bind(DT))
		await shot(q[0])
	if want.call("garage"):
		Garage.money = 500000
		for liv in [1, 5]:
			for k in Garage.PARTS: Garage.buy(liv, k)
			Garage.mods(liv).merge({"body": "0e8f8f", "stripe": "e8ad1a", "name_text": "රන් සඳ Express"}, true)
			main.opts.livery = liv
			main.h["livery%d" % liv].button_pressed = true
			main.start()
			main.to_menu()
			for pass_ in 2:
				if pass_: main.open_garage()
				for i in 60: await get_tree().process_frame
				await RenderingServer.frame_post_draw
				await grab("garage%d%d" % [liv, pass_], "--shots")
			main.menu.hide()
			main.garage.hide()
			await begin({"livery": liv, "traffic": 0, "crowd": 0, "time": "night" if liv == 3 else "morning"}, 1)
			put_bus(690, -4.9, 20)
			await roll(0.5)
			var on := func(x: float, y: float, z: float) -> Vector3: return g.model.global_transform * Vector3(x, y, z)
			await shot("mod%d_front" % liv, on.call(-5.6, 2.0, -9.5), on.call(0.0, 1.5, -3.0), 50.0)
			await shot("mod%d_back" % liv, on.call(5.6, 2.4, 9.5), on.call(0.0, 1.5, 2.0), 50.0)
	if want.call("kinds"):
		for liv in (str(args["--bus"]).split_floats(",") if args.has("--bus") else [0.0, 4.0, 5.0]):
			liv = int(liv)
			await begin({"livery": liv, "crowd": 10, "traffic": 0}, 1)
			put_bus(690, -4.9, 20)
			await roll(0.4)
			var of := func(x: float, y: float, z: float) -> Vector3: return g.model.global_transform * Vector3(x, y, z)
			var L: float = BusPhysics.HALF_LENGTH
			await shot("k%d_front" % liv, of.call(-4.6, 1.8, -L - 4.0), of.call(0.0, 1.35, -L * 0.4), 48.0)
			await shot("k%d_right" % liv, of.call(8.0, 1.7, -L - 1.5), of.call(0.0, 1.35, 0.0), 52.0)
			await shot("k%d_back" % liv, of.call(-5.0, 2.2, L + 4.5), of.call(0.0, 1.35, L * 0.3), 50.0)
			g.camera_mode = 1
			g.model.set_passengers(20)
			await roll(0.2)
			await shot("k%d_cab" % liv)
			g.camera_mode = 4
			await roll(0.2)
			await shot("k%d_inside" % liv)
			await shot("k%d_chase" % liv, of.call(0.0, 1.9 if liv == 5 else 2.3, L - 0.7), of.call(0.0, 1.5, -L), 70.0)
	if want.call("tour"):
		await begin({"traffic": 20})
		var k := Route.now
		await roll(0.5)
		var at := func(s: float, d: float, y: float) -> Vector3: return Route.place(s, d, y)
		await shot("r%d_start" % k)
		await shot("r%d_stand" % k, at.call(22.0, -7.0, 7.5), at.call(-16.0, -27.0, 1.0), 68.0)
		await shot("r%d_back" % k, at.call(-55.0, -14.0, 5.0), at.call(-5.0, -36.0, 1.0), 68.0)
		await shot("r%d_garage" % k, at.call(24.0, -28.0, 2.5), at.call(44.0, -40.0, 1.8), 60.0)
		var places := [["shrine", Route.SHRINE, -12.0]]
		for q in Route.info.marks: places.append([q[0], float(q[1]), 38.0])
		for q in Route.info.sea.slice(0, 1): places.append(["sea", (q[0] + q[1]) / 2.0, 60.0])
		if args.has("--brief"): places = []
		for q in places:
			g.next = 8
			put_bus(q[1] - 32.0, -5.25)
			await roll(0.4)
			await shot("r%d_%s" % [k, q[0]], at.call(q[1] - (12.0 if q[0] == "shrine" else 48.0), -3.0, 3.2), at.call(q[1] + (0.0 if q[0] == "shrine" else 6.0), q[2], 1.6 if q[0] in ["shrine", "sea"] else 8.0), 62.0)
	# Close views, seen from places given on the bus: right, up, back.
	var spot := func(x: float, y: float, z: float) -> Vector3: return g.model.global_transform * Vector3(x, y, z)
	if want.call("car_crash"):
		await begin({"traffic": 0, "crowd": 12})
		put_bus(1100, -5.25, 48)
		var c := put_car("car", 1116, -4.6, 0.0, 0.0, "e9e9ea")
		for i in 70:
			await tick()
			if c.body: break
		await roll(0.12)
		await shot("car_crash1", spot.call(-6.5, 2.2, -9.0), spot.call(0.5, 1.0, -6.5), 50.0)
		await roll(0.35, func() -> void: g.bus.brake = 0.8)
		await shot("car_crash2", spot.call(-6.0, 2.6, -11.0), spot.call(0.0, 0.9, -7.5), 55.0)
		await roll(3.5, func() -> void: g.bus.brake = 0.8)
		var x := c.model.global_transform
		await shot("car_crash3", x * Vector3(-3.6, 1.7, 4.4), x * Vector3(0, 0.6, 0.6), 48.0)
		await shot("bus_dent", spot.call(-2.6, 1.9, -10.5), spot.call(0.0, 1.3, -5.2), 45.0)
		await roll(7.0)
		await shot("argue", spot.call(6.0, 2.0, -9.5), spot.call(1.8, 1.2, -4.0), 48.0)
	if want.call("fight"):
		await begin({"traffic": 0, "crowd": 14, "driver": 1})
		put_bus(1100, -5.25)
		g.parked = true
		await ticks(5)
		g.toggle_foot()
		for i in 60 * 14:
			await tick()
			if g.foot.state == "out": break
		var it := put_person(g.foot.me.s + 2.2, g.foot.me.d - 0.4, 0.0, "Male_Adult_14")
		it.role = "driver"; it.mood = "argue"
		g.fight.begin(it)
		await roll(1.4)
		var eye := func(r: float, u: float, f: float) -> Vector3: return (g.foot.me.position + it.position) / 2 + Vector3(g.bus.right().x * r + g.bus.ahead().x * f, u, g.bus.right().y * r + g.bus.ahead().y * f)
		await shot("fight1", eye.call(-3.0, 1.5, 0.8), eye.call(0, 1.0, 0), 45.0)
		g.fight.punch()
		await roll(0.16)
		await shot("fight2", eye.call(-3.0, 1.5, 0.8), eye.call(0, 1.0, 0), 45.0)
		g.fight.foe_hp = 1.0
		for i in 6: if g.fight.foe: g.fight.punch(); await roll(0.45)
		await roll(0.5)
		await shot("fight3", eye.call(-3.4, 1.9, 0.8), eye.call(0, 0.7, 0), 50.0)
	if want.call("conductor"):
		await begin({"livery": 3, "crowd": 12, "traffic": 6}, 1)
		put_bus(638.5, -5.3)
		g.parked = true
		g.doors = true
		await roll(3.0)
		await shot("con_stop", spot.call(-5.6, 2.3, -0.5), spot.call(-1.8, 1.1, 3.8), 50.0)
		await shot("ley_face", spot.call(-0.6, 1.2, -8.2), spot.call(0.0, 1.0, -5.2), 42.0)
		await begin({"livery": 3, "crowd": 12, "traffic": 6}, 1)
		put_bus(690, -4.9, 34)
		await roll(1.0)
		await shot("ley_front", spot.call(-5.2, 2.0, -11.5), spot.call(0.0, 1.5, -4.0), 45.0)
		await shot("con_ride", spot.call(-4.6, 2.0, 8.2), spot.call(-1.2, 1.5, 4.4), 48.0)
		await shot("con_chase")
		await shot("ley_right", spot.call(8.5, 1.7, -1.5), spot.call(0.0, 1.5, 0.0), 58.0)
		await shot("ley_quarter", spot.call(4.6, 2.1, -9.5), spot.call(0.3, 1.5, -3.0), 48.0)
		await shot("ley_left", spot.call(-7.5, 1.7, 0.0), spot.call(0.0, 1.5, 0.0), 64.0)
		await shot("ley_back", spot.call(2.5, 2.0, 9.6), spot.call(0.0, 1.5, 4.0), 48.0)
	if want.call("map"):
		for q in [["map_stand", 0, 0.0, 0], ["map_road", 3, 1900.0, 0], ["map_sign", 2, 960.0, 0], ["map_whole", 5, 2700.0, 0], ["map_cab", 3, 1700.0, 1]]:
			await begin({}, q[1])
			if q[2] > 0.0: put_bus(q[2], -5.25, 40)
			g.camera_mode = q[3]
			no_stop = true
			await roll(1.0, pilot.bind(DT) if q[2] > 0.0 else Callable())
			main.show_map(q[0] == "map_whole")
			await shot(q[0])
		main.show_map(false)
	if want.call("menu"):
		main.start()
		main.to_menu()
		for i in 90: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await grab("menu", "--shots")
	if want.call("person_hit"):
		await begin({"traffic": 0, "crowd": 16})
		put_bus(1100, -5.25, 42)
		var p := put_person(1113, -5.6, 1.2, "Male_Adult_08")
		for i in 90:
			await tick()
			if p.doll: break
		await roll(0.05)
		await shot("person1", spot.call(-5.0, 1.8, -8.5), spot.call(-0.3, 1.0, -5.8), 45.0)
		await roll(0.3)
		await shot("person2", spot.call(-6.0, 2.0, -9.5), spot.call(-0.3, 0.9, -7.5), 50.0)
		await roll(3.0, func() -> void: g.bus.brake = 0.8)
		var at := p.doll.chest()
		var away := func(right: float, up: float, ahead: float) -> Vector3: return Vector3(at.x + g.bus.right().x * right + g.bus.ahead().x * ahead, at.y + up, at.z + g.bus.right().y * right + g.bus.ahead().y * ahead)
		await shot("person3", away.call(2.6, 1.7, 2.2), at, 50.0)
		await roll(12.0)
		await shot("person4", away.call(-1.5, 2.2, 3.6), at, 55.0)
		await shot("onlookers", away.call(4.5, 2.8, 8.0), at, 55.0)
	if want.call("lamp"):
		await begin({"traffic": 0, "crowd": 0})
		put_bus(1151, -10.0, 35)
		for i in 60:
			await tick()
			if g.world.dark.size(): break
		await roll(0.6)
		await shot("lamp", spot.call(9.0, 3.5, -10.0), spot.call(0.0, 2.2, -6.0), 60.0)
	if want.call("flash"):
		await begin({"livery": 3, "traffic": 50, "crowd": 12, "quality": 2}, 1)
		put_bus(Route.TRAPS[2] - 200.0, -5.25, 30)
		for i in 4: g.riders.append(8)
		g.fear = 0.6
		for i in 60 * 20:
			await tick()
			if g.traffic.flashing.size() and fmod(g.traffic.flashing[0][1], 0.48) > 0.3: break
		var f: Traffic.Car = g.traffic.flashing[0][0] if g.traffic.flashing.size() else null
		print("flashing: ", g.traffic.flashing, " ", g.traffic._flares.get_instance_transform(0))
		await shot("flash")
		if f: await shot("flash_near", f.model.position + Vector3(0, 2.0, 0) - f.model.basis.z * 22.0 + f.model.basis.x * 3.0, f.model.position + Vector3(0, 0.8, 0), 40.0)
	if want.call("police"):
		await begin({"traffic": 4, "crowd": 8})
		put_bus(2600)
		g.next = 5
		no_stop = true
		g.police.offence("speed", "Speeding at 64 km/h", 3000)
		var done := {}
		for i in 60 * 70:
			pilot(DT)
			await tick()
			if g.police.state == "order" and not done.has("order") and g.police.clock > 1.0:
				done.order = 1
				await shot("police_order")
			if g.foot.state == "leaving" and not done.has("leaving") and g.foot.me._v.length() > 0.1 and g.foot.me.position.x < -0.4:
				done.leaving = 1
				await shot("getting_down", spot.call(-4.2, 1.7, -6.8), spot.call(-1.0, 1.5, -4.2), 50.0)
			if g.police.state == "talk" and not done.has("talk") and g.police._say.size() == 4:
				done.talk = 1
				await roll(0.7)
				await shot("police_talk")
				break
	if want.call("scenes"):
		no_stop = true
		for q in (str(args["--scene"]).split("+") if args.has("--scene") else ["ask", "door", "lift", "convoy", "block"]):
			await begin({"livery": ["ask", "door", "lift", "convoy", "block"].find(q) % 5, "traffic": 8, "crowd": 8})
			g.next = 5
			g.police.fixed = {"mood": "strict", "window": q == "door"}
			put_bus(Route.TRAPS[1] - (18.0 if q in ["door", "lift"] else 60.0), -5.25, 14 if q in ["door", "lift"] else 30)
			if q == "convoy": g.police.start_convoy(true)
			elif q == "lift": g.police.start_check("lift", 1)
			elif q == "block":
				g.police.wanted = 5000
				g.opts.checks = true
				put_bus(Route.TRAPS[1] - 200.0, -5.25, 30)
			else: g.police.offence("speed", "Speeding", 3000)
			for i in 60 * 45:
				if q == "convoy": pilot_steer(-5.25)
				else: pilot(DT)
				await tick()
				if q == "convoy" and g.police.convoy.size() and g.police.convoy[0].s > g.bus.s + 14.0: break
				if q in ["ask", "door"] and g.police.asking: break
				if q == "lift" and g.police.state == "lift" and g.police.clock > 1.0: break
				if q == "block" and g.police.state == "flag" and g.bus.kmh < 2.0: break
			await roll(0.3)
			await shot("scene_" + q)
			if q in ["door", "lift"]: await shot("scene_%s_near" % q, spot.call(-6.5, 1.9, -8.5), spot.call(-1.5, 1.4, -4.0), 50.0)
	if want.call("at"):
		# Any places on the route: --at=s:camera+s:camera, camera 0 to 4, or 9 for a view from high up; 8 is the map.
		no_stop = true
		for q in str(args["--at"]).split("+"):
			var s := float(q.get_slice(":", 0))
			var view := int(q.get_slice(":", 1))
			await begin({"traffic": 24, "crowd": 14})
			for i in 9: if Route.STOPS[i][2] > s and g.next == 0 and i > 0: g.next = i
			put_bus(s, -5.25, minf(Route.limit(s) - 8.0, 60.0))
			for i in 12: g.riders.append(8)
			g.camera_mode = view if view < 5 else 0
			await roll(1.2, pilot.bind(DT))
			if view == 8: main.show_map(true)
			await roll(0.2, pilot.bind(DT))
			var n := "at_%d_%d_%d" % [Route.now, s, view]
			if view == 9: await shot(n, Route.place(s - 60.0, 0.0, 45.0), Route.place(s + 60.0, 0.0, 0.0), 60.0)
			else: await shot(n)
			main.show_map(false)
	if want.call("close"):
		var all := ["tuk:tuk:b3161b", "bike:pulsar:b01717", "bike:dio:1d5fae", "bike:vespa:ffffff", "bike:cb400:17307a", "hatch:wagonr:ececee", "hatch:swift:8e1b20", "hatch:swift05:b5301c", "car:prius:ececee", "car:corolla:8f9aa3", "car:corolla80:a8431f", "van:hiace:f0f0ee", "batta:batta:1f5a8a", "jeep:jeep:1c1f23", "police_car:prius:f2f3f4", "police_bike:cb400:f2f3f4"]
		main.hud.hide()
		for k: String in all:
			if args.has("--only2") and not k.get_slice(":", 1) in str(args["--only2"]).split("+"): continue
			await begin({"traffic": 0, "crowd": 0})
			put_bus(1300)
			var c := put_car(k.get_slice(":", 0), 1124, -4.0, PI, 0.0, k.substr(k.find(":") + 1))
			await roll(0.1)
			var far := 1.0 + c.length * 0.75
			var n := k.get_slice(":", 0) + "_" + k.get_slice(":", 1)
			var on := func(x: float, y: float, z: float) -> Vector3: return c.model.global_transform * Vector3(x, y, z)
			await shot(n + "_a", on.call(far * 0.75, 1.5, -far), on.call(0, 0.75, 0), 45.0)
			await shot(n + "_b", on.call(-far * 0.75, 1.6, far), on.call(0, 0.75, 0), 45.0)
	if want.call("talk"):
		await begin({"traffic": 0, "crowd": 8})
		put_bus(1300)
		var c := _bus_at(1312.0)
		c.v = 0.0
		g.talk.toggle()
		await roll(0.4)
		await shot("talk_seat")
		g.talk.pick(4)
		await roll(5.0)
		g.toggle_foot()
		for i in 60 * 25:
			await tick()
			if g.fight.foe: break
		await roll(1.5)
		await shot("talk_fight")
	if want.call("cars"):
		await begin({"traffic": 0, "crowd": 0})
		put_bus(1100, 2.0)
		var i := 0
		for k in (["tuk", "hatch", "car", "van", "bike", "batta", "police_car", "police_bike"] if not args.has("--set") else [["bike:dio:b01717", "bike:vespa:ffffff", "bike:cb400:17307a", "bike:pulsar:b01717", "jeep", "hatch:swift:8e1b20", "car:prius:23262b", "car:corolla80:a8431f"], ["hatch:swift05:9aa0a6", "tuk:tuk:1b7a35", "lorry", "hatch:wagonr:2c3f63", "van:hiace:35506b", "tuk:tuk:1d4fa3", "batta:batta:1f5a8a", "car:corolla:ececee"]][int(args["--set"])]):
			put_car(k.get_slice(":", 0), 1118 + (i % 4) * 5.5, -5.5 if i < 4 else -1.6, PI - 0.55, 0.0, k.substr(k.find(":") + 1) if k.contains(":") else "")
			i += 1
		await roll(0.2)
		main.hud.hide()
		var a := Route.place(1111, -9.5, 2.6)
		await shot("cars1", a, Route.place(1124, -4.4, 0.8), 50.0)
		await shot("cars2", Route.place(1142, -9.0, 2.6), Route.place(1130, -3.4, 0.8), 50.0)
	if want.call("pilot_view"):
		await begin({}, 1)
		put_bus(420, -5.25, 30)
		g.camera_mode = 1
		await roll(1.0, pilot.bind(DT))
		await shot("pilot_view")
	if only == "" or only == "fps":
		no_stop = true
		await begin({}, 1)
		put_bus(420, -5.25)
		for quality in 3:
			main._quality(quality)
			for i in 20: await tick(); g.frame(DT)
			var t0 := Time.get_ticks_msec()
			for i in 90: pilot(DT); await tick(); g.frame(DT)
			print("quality %d: %.0f frames a second, %d draws, %dk triangles" % [quality, 90000.0 / (Time.get_ticks_msec() - t0), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
