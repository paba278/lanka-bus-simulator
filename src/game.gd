class_name Game
extends Node3D
## One trip: driving, passengers, rules, people's feelings, accidents, scoring and cameras.

signal toast(text: String, tone: String)
signal finished_trip(r: Dictionary)
## The driver gets into another bus of the stand.
signal take_bus(route: int, livery: int)

const WINDOW := 9.0
const KERB_D := -3.9
const CAMERAS := ["Chase", "Driver", "Kerb side", "Roadside", "Passenger"]
## What passengers and the conductor say as they grow more frightened.
const UNEASY := ["ps_slow", "pas_slow", "careful", "slow", "ps_hurry", "ps_time"]
const FRIGHTENED := ["ps_race", "ps_plane", "ps_kids", "ps_old", "ps_fear", "con_slow"]
const TERRIFIED := ["ps_down", "ps_die", "ps_fear", "con_slow"]

var world: World
var bus := BusPhysics.new()
var model := BusModel.new()
var traffic := Traffic.new()
var crowd := Crowd.new()
var police := Police.new()
var toll := Toll.new()
var crash := Crash.new()
var foot := Foot.new()
var fight := Fight.new()
var conductor := Conductor.new()
var rival := Rival.new()
var talk := Talk.new()
var brawl := Brawl.new()
var events := Events.new()
var sound: Sound
var cam := Camera3D.new()
var opts := {}

var camera_mode := 0
var look := Vector2.ZERO
var look_idle := 0.0
var zoom := 1.0
var time := 0.0
var next := 0
var doors := false
var lights := false
var wipers := false
var parked := true
var indicator := 0
var horn := false
## Walking: right and ahead, and running.
var wish := Vector2.ZERO
var run := false
var rating := 100.0
var cash := 0
var fines := 0
var carried := 0
var counts := {}
## The bus: 100 is sound, 0 is a wreck.
var condition := 100.0
var hurt := 0
## How frightened the passengers are, 0 to 1.
var fear := 0.0
var shake := 0.0
var finished := false
var prompt := ""
var riders: Array[int] = []
var waiting := []
var leaving: Array[Person] = []

var _served := false
var _called := false
var _announced := false
var _board := 0.0
var _over := 0.0
var _comfort := 0.0
var _pave := 0.0
var _door := 0.0
var _wrong := 0.0
var _late_at := 0.0
var _front := 0.0
var _was_brake := 0.0
var _was_light := {}
var _trap_done := {}
## How the passengers feel, from the fear they are in and how late the bus is: a word, and 0 (delighted) to 1 (terrified).
func mood() -> Array:
	var late := lateness()
	var v := maxf(fear, clampf(late / 240.0, 0.0, 0.38) if riders.size() else 0.0)
	if fear > 0.8: return ["Terrified", v]
	if fear > 0.5: return ["Frightened", v]
	if fear > 0.22: return ["Nervous", v]
	if late > 45.0: return ["Impatient, running late", v]
	return ["Happy" if late < 10.0 and rating > 80.0 else "Calm", v]
## An oncoming driver has flashed: police ahead.
func warned_by(_c: Traffic.Car) -> void:
	if time < _tip_at: return
	_tip_at = time + 25.0
	toast.emit("Oncoming drivers are flashing their lights: police ahead", "info")
	if _hush < 1.0: soon(0.8, ride.bind(["con_police"]))
var _tip_at := 0.0
var _roadside := -1e9
var _yaw := 0.0
var _blink := false
var _frame := 0
var _hush := 0.0
## Until they complain again about driving that breaks no rule.
var _grumble := 0.0
var _said := []
var _soon := []
var _thing := 0.0
var _warned := 0.0
var _passed := {}
var _inside := -1
var _r := RandomNumberGenerator.new()

static func money(n: int) -> String:
	var t := str(absi(n))
	var o := ""
	while t.length() > 3:
		o = "," + t.right(3) + o
		t = t.left(-3)
	return ("-" if n < 0 else "") + t + o

## ready_bus is an unused bus that is already built, such as the one shown in the menu.
func setup(w: World, o: Dictionary, snd: Sound, start := 0, ready_bus: BusModel = null) -> void:
	world = w; opts = o; sound = snd
	BusModel.use(o.livery)
	if ready_bus:
		model.free()
		model = ready_bus
	_r.randomize()
	world.mend()
	lights = o.time == "night" or o.rain
	wipers = o.rain
	next = start
	# A trip starts in the bay of the route at the central bus stand.
	bus.reset(Route.STOPS[start][2] - (0.0 if start == 0 else 120.0), Route.bay(Route.now) if start == 0 else -5.3)
	if start == 0: bus.bump = Route.YARD_Y
	_lap("")
	add_child(model)
	model.who = People.DRIVERS[o.get("driver", 0)][1]
	if not ready_bus: model.build(o.livery)
	_lap("setup bus")
	time = 0.0 if start == 0 else due(start) - 13.0 - (start - 1) * 16.0
	_front = bus.s + BusPhysics.HALF_LENGTH
	_yaw = bus.yaw
	foot.setup(self)
	add_child(foot)
	fight.g = self
	add_child(fight)
	bus.boost = o.get("power", 1.0) * (1.0 + 0.12 * _part("engine"))
	bus.stopping = 1.0 + 0.15 * _part("brakes")
	bus.stiff = 1.0 - 0.2 * _part("springs")
	if sound: 
		sound.driver_pitch = People.DRIVERS[o.get("driver", 0)][3]
		sound.driver_woman = People.DRIVERS[o.get("driver", 0)][1].contains("Female")
	police.g = self
	police.deal()
	add_child(police)
	_lap("setup police")
	add_child(crowd)
	crowd.setup(self, o.get("crowd", 26))
	_lap("setup crowd")
	add_child(traffic)
	traffic.setup(self, o.traffic)
	_lap("setup traffic")
	add_child(rival)
	add_child(talk)
	talk.setup(self)
	rival.setup(self)
	add_child(brawl)
	brawl.setup(self)
	add_child(crash)
	crash.setup(self)
	crash.ready_effects()
	_lap("setup crash")
	add_child(conductor)
	conductor.setup(self)
	if sound:
		sound.con_at = conductor.me
		sound.engine_tone = 0.84 if BusModel.LIVERIES[o.livery].has("leyland") else (1.22 if BusModel.K.L < 5.0 else 1.0)
	cam.far = 2500.0
	cam.near = 0.08
	cam.cull_mask = 3
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	add_child(events)
	events.setup(self)
	add_child(toll)
	toll.setup(self)
	_prepare()
	_lap("setup waiting")
	_pose(0.0)
	model.reset_physics_interpolation()


# Voices

## Picks a line that has not been said lately and is allowed.
func choose(lines: Array) -> String:
	var ok := lines.filter(func(n: String) -> bool: return may_swear() or not n in Lines.RUDE)
	# "Koheda yanne" is for now and then, not for every shout.
	ok = ok.filter(func(n: String) -> bool: return time >= _where_at or not n.contains("_where"))
	if ok.is_empty(): return ""
	var fresh := ok.filter(func(n: String) -> bool: return not n in _said)
	var n: String = fresh[_r.randi() % fresh.size()] if fresh.size() else ok[_r.randi() % ok.size()]
	if n.contains("_where"): _where_at = time + _r.randf_range(35.0, 60.0)
	if n in Lines.RUDE: _swear_at = time + _r.randf_range(240.0, 420.0)
	_said.append(n)
	if _said.size() > 6: _said.pop_front()
	return n
var _where_at := 0.0
## A swear word is heard once in several minutes, and never if the menu has it switched off.
var _swear_at := 0.0
func may_swear() -> bool: return opts.get("rude", true) and time >= _swear_at
func driver_power() -> float: return People.DRIVERS[opts.get("driver", 0)][2]
var _cursed := 0.0
## The driver shouts at whoever is outside, and may get an answer.
func curse() -> void:
	if time < _cursed: return
	_cursed = time + 2.0
	say(["drv_curse", "drv_curse2", "drv_fight2"][_r.randi() % 3], true)
	if _r.randf() < 0.6: crowd.later(1.6, ["sc_huk", "sc_pako", "sc_pal", "sc_vesi", "sc_piss"])
func voice_length(n: String) -> float: return Sound.length(n)
## Conductor, police and driver. Gives how long it takes to say.
func say(n: String, urgent := false) -> float:
	heard.append(n)
	if n.begins_with("con_"):
		if sound == null or sound.conductor(n, urgent): _con_till = time + Sound.length(n)
	elif sound: sound.say(n, urgent)
	return Sound.length(n)
var _con_till := 0.0
func talking_now(_p: Person) -> bool: return time < _con_till
func shout(n: String, at: Vector3, vol := 1.0) -> void:
	if n == "": return
	heard.append(n)
	if sound: sound.shout(n, at, vol)
func shout_at(p: Person, lines: Array, vol := 1.0) -> void: crowd.shout(p, lines, vol, true)
## Someone on the bus calls out.
func ride(lines: Array) -> void:
	var n := choose(lines)
	if n == "" or (riders.is_empty() and not n.begins_with("con_")): return
	_hush = Sound.length(n) + _r.randf_range(9.0, 14.0)
	if n.begins_with("con_"):
		say(n, true)
		return
	heard.append(n)
	if sound: sound.passenger(n, 0.95)
## Everything shouted this trip, for the tests.
var heard := []
func sfx(n: String, v := 0.6) -> void:
	if sound: sound.play(n, v)
func soon(secs: float, what: Callable) -> void: _soon.append([secs, what])
func panic(v: float) -> void:
	if sound: sound.panic(v)
func honked(c: Traffic.Car) -> void:
	if sound: sound.play("horn_tuk" if c.kind in ["tuk", "bike", "police_bike"] else "horn_car", clampf(8.0 / c.model.position.distance_to(cam.position), 0.02, 0.3), randf_range(0.92, 1.08))

func people() -> Array[Person]: return crowd.near
## When the timetable wants the bus at a halt, in seconds from the start.
static func due(i: int) -> float: return 45.0 if i == 0 else 62.0 + (Route.STOPS[i][2] - Route.STOPS[0][2]) / 9.0 + (i - 1) * 16.0
func lateness() -> float: return time - due(next)
func at_stop() -> bool:
	return absf(bus.s - Route.STOPS[next][2]) < WINDOW and bus.d < KERB_D and not finished

func lose(label: String, points: float, tell := true) -> void:
	rating = maxf(0.0, rating - points)
	counts[label] = counts.get(label, 0) + 1
	if tell: toast.emit(label, "bad")

## Costs rating always; a fine only follows if police saw it and stop the bus.
func _offence(key: String, label: String, points: float, fine: int) -> void:
	lose(label, points)
	if police.seen(key): police.offence(key, label, fine)

# Accidents, reported by Crash

func hit_vehicle(c: Traffic.Car, closing: float, mine: bool) -> void:
	if timing: print("HITV ", c.kind, " ", c.mode, " dir ", c.dir, " v ", c.v, " s ", c.s, " d ", c.d, " bus s ", bus.s, " d ", bus.d, " v ", bus.v, " mine ", mine, " rival ", rival.c == c)
	if closing < 0.6: return
	var bad := closing > 2.5
	fear = minf(1.0, fear + closing * 0.07)
	if closing > 1.5 and _hush < 1.0: soon(0.35, ride.bind(["ps_fall", "con_crash"] if bad else ["ps_fall"]))
	if mine:
		lose("Hit a police vehicle" if c.kind.begins_with("police") else "Hit a vehicle", minf(20.0, 3.0 + closing * 1.4))
		if bad or police.seen("vehicle"): police.offence("vehicle", "Hit a vehicle", 20000 if closing > 6.0 else (10000 if bad else 3000), 0.0 if police.seen("vehicle") else 9.0)
	elif closing > 1.2: toast.emit("Another vehicle ran into the bus", "info")
	if closing > 3.0: crowd.accident(c.model.global_position, null, false)
	if bad: soon(3.4, func() -> void: say("con_ok"))
	# Its driver gets out once everything has stopped.
	if closing > 1.2: soon(2.6, _angry_driver.bind(c, 14))

func _angry_driver(c: Traffic.Car, tries: int) -> void:
	if c.called or c.body == null or tries <= 0 or c.mode_before == "parked" or c.model.rider or c.kind in ["bike", "police_bike", "tuk", "police_car"]: return
	if c.body.linear_velocity.length() > 0.5 or bus.kmh > 8.0 or c.at.distance_to(bus.middle()) > 45.0:
		soon(0.8, _angry_driver.bind(c, tries - 1))
		return
	crowd.driver_out(c)

func hit_thing(kind: String, closing: float) -> void:
	fear = minf(1.0, fear + closing * 0.06)
	if _thing > 0.0 or closing < 1.2: return
	_thing = 3.0
	if closing > 2.0 and _hush < 1.0: soon(0.4, ride.bind(["ps_fall", "ps_brake"]))
	var name: String = {"lamp": "Knocked down a lamp post", "signal": "Knocked down the signals", "sign": "Knocked down a sign"}.get(kind, "Hit the roadside")
	_offence("crash", name, minf(12.0, 2.0 + closing * 1.6), 15000 if kind in ["lamp", "signal"] else 3000)

func hit_person(p: Person, hit: float) -> void:
	if timing: print("HIT ", p.role, " ", p.mood, " s ", p.s, " d ", p.d, " bus s ", bus.s, " d ", bus.d, " v ", bus.v, " alarm ", p.alarm, " nerve ", p.nerve)
	for w in waiting.duplicate(): if w.p == p:
		waiting.erase(w)
		crowd.others.append(p)
	for list in [leaving, crowd.crossers]: if p in list:
		list.erase(p)
		crowd.others.append(p)
	p.mood = "hurt"
	hurt += 1
	var bad := hit > 5.0
	fear = 1.0
	shake = maxf(shake, 0.25 + hit * 0.03)
	var guard := p.role in ["officer", "guard"]
	lose("Hit a police officer" if guard else ("Knocked a rider down" if p.role == "rider" else "Hit a person"), 30.0 if bad else 14.0)
	police.offence("person", "Hit a police officer" if guard else "Hit a person", 100000 if guard else (25000 if bad else 10000), 0.0 if police.seen("person") or guard else 8.0)
	soon(0.5, ride.bind(["ps_fall", "ps_fear"]))
	soon(2.6, func() -> void: say("con_amb" if bad else "con_crash", true))
	crowd.accident(p.position, p, bad)

func nudged(p: Person) -> void:
	if p.cool > 0.0 or p.role in ["you", "guard"]: return
	p.cool = 6.0
	crowd.shout(p, ["sc_near", "sc_god", "sc_w_fear"] if p.who.contains("Female") else ["sc_m_see", "sc_look", "by_mad", "sc_pako"], 1.0, true)
func got_up(p: Person) -> void:
	if p.role == "you": fight.back_up()
	else: crowd.got_up(p)
func near_miss(_p: Person) -> void: fear = minf(1.0, fear + 0.12)
func scared_someone(fright: float) -> void: fear = minf(1.0, fear + fright * 0.02)

func wear_out(by: float) -> void:
	if finished: return
	condition = maxf(0.0, condition - by * (0.67 if _part("bull") else 1.0))
	bus.wear = clampf((55.0 - condition) / 60.0, 0.0, 0.75)
	crash.bus_smoke(condition < 45.0)
	if condition <= 0.0 and not finished:
		bus.wear = 1.0
		toast.emit("The bus is wrecked", "bad")
		soon(5.0, _finish)

# Controls

func toggle_doors() -> void:
	if not doors and bus.kmh > 3:
		toast.emit("Stop the bus before opening the doors", "info")
		return
	doors = not doors
	sfx("door", 0.5)
func toggle_parking() -> void:
	parked = not parked
	sfx("air", 0.4)
func toggle_reverse() -> void:
	if not bus.toggle_reverse(): toast.emit("Stop before changing direction", "info")
func set_indicator(i: int) -> void: indicator = 0 if indicator == i else i
func next_camera() -> void:
	camera_mode = (camera_mode + 1) % CAMERAS.size()
	look = Vector2.ZERO
	_roadside = -1e9
## The driver gets down from the bus or back in.
func toggle_foot() -> void:
	if finished: return
	if foot.state == "seat":
		if bus.kmh > 1.0: toast.emit("Stop the bus before getting down", "info")
		elif police.state == "order": police.get_down()
		elif police.window and police.state == "talk": toast.emit("Stay in your seat: the officer is at the door", "info")
		else: foot.down()
	elif foot.state == "out" and foot.free:
		if foot.near_door(): foot.up()
		elif _other_bus(): take_bus.emit(_other_bus()[0], _other_bus()[1])
		else: toast.emit("Walk to the front door to get back in", "info")

## A bus of another route at the stand whose door the driver is standing at.
func _other_bus() -> Array:
	if fight.foe or police.busy() or finished: return []
	for q in world.stand: if foot.me.position.distance_to(q[2]) < 2.2: return q
	return []

## Microseconds spent on each part, for the speed tests.
var laps := {}
var timing := false
var _lap_at := 0
func _lap(n: String) -> void:
	if not timing: return
	var t := Time.get_ticks_usec()
	if n: laps[n] = laps.get(n, 0) + t - _lap_at
	_lap_at = t

func step(dt: float) -> void:
	time += dt
	if timing: laps.steps = laps.get("steps", 0) + 1
	_lap("")
	_hush -= dt
	_thing -= dt
	shake = maxf(0.0, shake - dt * 1.7)
	bus.passengers = riders.size()
	if foot.state != "seat":
		bus.throttle = 0.0
		bus.steer = 0.0
		parked = true
		horn = false
	bus.step(dt, parked, opts.rain)
	_lap("bus")
	traffic.step(dt, time)
	_lap("traffic")
	crowd.step(dt, time)
	_lap("crowd")
	crash.step(dt)
	_lap("crash")
	police.step(dt)
	foot.step(dt, wish, run)
	fight.step(dt)
	rival.step(dt)
	talk.step(dt)
	brawl.step(dt)
	events.step(dt)
	toll.step(dt)
	_sights()
	_lap("police")
	_rules(dt)
	_stops(dt)
	conductor.step(dt)
	_feelings(dt)
	_lap("rules")
	_pose(dt)
	_lap("pose")
	for q in _soon.duplicate():
		q[0] -= dt
		if q[0] <= 0.0:
			_soon.erase(q)
			q[1].call()
	if _was_brake > 0.5 and bus.brake < 0.1 and bus.kmh < 5: sfx("air", 0.3)
	_was_brake = bus.brake

## The conductor points out the falls and warns of the bends.
func _sights() -> void:
	if Route.now != World.EX or bus.v < 2.0: return
	for q in [[4860.0, "con_bends"], [5060.0, "con_ella"]]:
		if bus.s > q[0] and bus.s < q[0] + 40.0 and not _seen.has(q[1]):
			_seen[q[1]] = true
			say(q[1])
var _seen := {}

func _pose(dt: float) -> void:
	var blink := fmod(time, 0.72) < 0.36
	model.pose(dt, bus, {"time": time, "doors": doors, "lights": lights, "wipers": wipers, "brake": bus.brake > 0.05 or parked, "indicator": indicator, "blink": blink, "night": opts.time == "night", "street": world.street(bus.s, bus.d), "engine": 0.0 if condition <= 0.0 else 1.0})
	if indicator and blink != _blink: sfx("tick", 0.15)
	_blink = blink

func _rules(dt: float) -> void:
	var front := bus.s + BusPhysics.HALF_LENGTH
	for i in Route.CROSSINGS.size():
		var line: float = Route.CROSSINGS[i] - 4.2
		var on := Route.light(i, time)
		var manned: bool = i in Route.MANNED
		if _front < line and front >= line and bus.v > 0.5 and bus.d < 0 and on == 2 and Route.light_time(i, time) > 24.0:
			if manned: _offence("signal", "Ignored the traffic police officer", 12, 5000)
			else: _offence("red", "Ran a red light", 10, 3000)
		if manned and absf(line - front) < 80 and _was_light.get(i, on) != on and world.officers[i][0].doll == null:
			if on == 1:
				sfx("whistle", 0.5)
				say("tp_stop")
			elif on == 0:
				sfx("whistle_go", 0.5)
				say("tp_go")
		_was_light[i] = on
	_front = front
	for t in Route.TRAPS:
		var away: float = t - bus.s
		if away > 0 and away < Route.sight(t) and bus.kmh > Route.allowed(bus.s) + 6 and not _trap_done.has(t):
			_trap_done[t] = true
			if police.aboard:
				police.salute()
				continue
			sfx("whistle", 0.6)
			lose("Speeding, caught by the speed gun", 4)
			police.offence("speed", "%d km/h where the limit is %d" % [roundi(bus.kmh), Route.limit(bus.s)], 3000)
		elif away > 0 and away < 75 and police.wanted > 0 and not police.busy() and not _trap_done.has(t):
			_trap_done[t] = true
			var owed := police.wanted * 2
			police.wanted = 0
			police.offence("flee", "Not stopping for police", owed)
	_over = _over + dt if bus.kmh > Route.allowed(bus.s) + 5 else maxf(0.0, _over - dt * 2)
	if _over > 3:
		_over = -5.0
		_offence("speed", "Speeding", 4, 3000)
	_comfort -= dt
	if riders.size() and _comfort < 0 and shake < 0.05:
		var harsh := "Harsh braking" if bus.accel < -4.1 else ("Cornering too fast" if absf(bus.lat_accel) > 3 * (1.0 + 0.12 * _part("springs")) else ("Jerky acceleration" if bus.accel > 3 * sqrt(bus.boost) else ""))
		if harsh:
			_comfort = 4.0
			lose(harsh, 2)
	_pave = _pave + dt if bus.on_pavement and bus.kmh > 4 else 0.0
	if _pave > 0.6:
		_pave = -5.0
		lose("Driving on the pavement", 4)
	_door = _door + dt if doors and bus.kmh > 6 else 0.0
	if _door > 0.8:
		_door = -6.0
		lose("Moving with the doors open", 4)
	_wrong = _wrong + dt if bus.d > 2 and bus.v > 2 else 0.0
	if _wrong > 5:
		_wrong = -4.0
		_offence("side", "Driving on the wrong side", 5, 2000)

## Passengers and the conductor feel every jolt, and say so.
func _feelings(dt: float) -> void:
	var rise := 0.0
	var jolt := bus.accel / sqrt(bus.boost)
	if bus.throttle > 0.6 and jolt > 1.4: rise += (jolt - 1.1) * 0.24
	var over := bus.kmh - Route.allowed(bus.s)
	if over > 8.0: rise += (over - 3.0) * 0.007
	if bus.accel < -3.4: rise += 0.45
	if absf(bus.lat_accel) > 2.0: rise += (absf(bus.lat_accel) - 1.6) * 0.3
	if bus.d > 1.0 and bus.kmh > 15.0: rise += 0.12
	if bus.on_pavement and bus.kmh > 10.0: rise += 0.25
	# Inside the speed limit and on the right side of the road, hard driving bothers them much less.
	var fair := over <= 8.0 and bus.d < 1.0 and not bus.on_pavement
	if fair: rise *= 0.4 if fear < 0.55 else 0.0
	_grumble -= dt
	fear = clampf(fear + (rise * bus.stiff if rise > 0.0 else (-0.045 if fair else -0.03) * (1.0 + 0.7 * _part("tv"))) * dt, 0.0, 1.0)
	if finished or foot.state != "seat": return
	if rise > 0.0 and _hush < 0.0 and fear > 0.22 and (not fair or _grumble < 0.0):
		_grumble = _r.randf_range(28.0, 45.0)
		if bus.accel < -4.2 and riders.size(): ride(["ps_fall", "ps_brake"])
		else: ride(TERRIFIED if fear > 0.75 and not fair else (FRIGHTENED if fear > 0.42 else UNEASY))
		_hush += _r.randf_range(0.0, 4.0) if fear > 0.5 else _r.randf_range(5.0, 12.0)
	_warned -= dt
	if _frame % 5: return
	var ahead := cos(bus.yaw - Route.yaw(bus.s))
	for c in traffic.cars:
		if not c.active or absf(c.s - bus.s) > 45.0: continue
		var r := c.at - bus.middle()
		var u := r.dot(bus.ahead()) - BusPhysics.HALF_LENGTH - c.length / 2
		var gap := absf(r.dot(bus.right())) - BusPhysics.HALF_WIDTH - c.width / 2
		var rel := bus.vel - c.vel
		if ahead > 0.6 and u > 0.0 and gap < 0.1 and bus.v > 5.0:
			var closing := rel.dot(bus.ahead())
			if closing > 4.5 and u / closing < 1.5 and bus.brake < 0.35 and _warned < 0.0:
				_warned = 5.0
				ride(["con_brake"])
				_hush = maxf(_hush, 1.6)
				fear = minf(1.0, fear + 0.15)
		# Shaved past someone: they say what they think of it.
		if gap > 0.0 and gap < 0.55 and absf(r.dot(bus.ahead())) < 4.0 and rel.length() > 8.0 and c.body == null and c.mode != "parked" and time > _passed.get(c, 0.0):
			_passed[c] = time + 20.0
			fear = minf(1.0, fear + 0.15)
			honked(c)
			rival.provoke(c)
			if not c.kind.begins_with("police") and _r.randf() < 0.3: shout(choose(["dr_where2", "dr_huk", "dr_pako", "dr_blind", "sc_kari", "sc_huk2"]), c.model.position + Vector3(0, 1.3, 0))
	if bus.kmh > Route.limit(bus.s) and _warned < 0.0:
		for t in Route.TRAPS: if t - bus.s > Route.sight(t) and t - bus.s < Route.sight(t) + 110.0:
			_warned = 12.0
			ride(["con_police"])

func _prepare() -> void:
	_served = false
	_called = false
	_announced = false
	var s: float = Route.STOPS[next][2]
	var n := 0 if next == 8 else (14 if next == 0 else (22 if next == events.rush else _r.randi_range(4, 11)))
	for i in n:
		var home := Route.side(s - 5.5 + float(i) / n * 11 + _r.randf() * 0.6, -8.0 - _r.randf() * 1.9)
		if next == 0: home = Route.place(s - 7.5 + float(i) / n * 15 + _r.randf() * 0.5, Route.bay(Route.now) - 2.65 + _r.randf_range(-0.6, 0.6), Route.YARD_Y + 0.15)
		var p := Person.new()
		crowd.add_child(p)
		p.setup(People.random_name(_r), home, Route.yaw(s) - PI / 2 + _r.randf_range(-0.5, 0.5))
		p.reset_physics_interpolation()
		p.role = "wait"
		p.mood = "wait"
		p.home = home
		p.s = s
		p.d = -8.5 if next else Route.bay(Route.now) - 2.65
		p.nerve = _r.randf_range(0.25, 1.0)
		waiting.append({"p": p, "home": home, "boarding": false})

func _stops(dt: float) -> void:
	var st: Array = Route.STOPS[next]
	var last := next == 8
	prompt = ""
	if finished: return
	var halted := bus.kmh < 1
	var dist: float = st[2] - bus.s
	if dist < 170 and dist > 40 and not _announced and next > 0:
		_announced = true
		sfx("bell1", 0.35)
		say("con_halt_%s%d" % [Route.info.tag, next])
	if at_stop() and halted and doors and model.door_t > 0.85:
		if not _called:
			_called = true
			if riders.any(func(to: int) -> bool: return to <= next): say("con_off", true)
		_board -= dt
		var off := -1
		for i in riders.size():
			if riders[i] <= next:
				off = i
				break
		if off >= 0:
			prompt = "Passengers getting off"
			if _board <= 0:
				_board = 0.55
				riders.remove_at(off)
				_alight()
		else:
			prompt = "Passengers boarding"
			var boarding := 0
			var ready = null
			for w in waiting:
				if w.boarding: boarding += 1
				elif ready == null and w.p.mood == "wait": ready = w
			if ready != null and BusModel.CAPACITY - riders.size() - boarding > 0:
				if _board <= 0:
					_board = 0.7
					_let_on(ready)
			elif boarding == 0 and not _served:
				_served = true
				_late_at = lateness()
				if last:
					say("con_end" + Route.info.tag, true)
					_finish()
					return
				sfx("bell2", 0.5)
				rating = minf(100.0, rating + (3.0 if _late_at < 20 else 1.0))
				# Two bangs on the side: off we go.
				sfx("bang", 0.8)
				say("con_full" if riders.size() >= BusModel.CAPACITY else ["con_right1", "con_right2", "con_right3"][_r.randi() % 3], true)
				toast.emit("හරි, යං! All aboard: close the doors and go", "good")
			if _served: prompt = "Ready: close doors (O) and release parking brake (P)"
	else:
		for w in waiting:
			if w.boarding:
				w.boarding = false
				w.p.role = "wait"
				w.p.walk(w.home)
		if at_stop() and not _served: prompt = "Open the doors (O)" if halted else "Stop here"
		elif dist < 120 and dist > -WINDOW and not _served: prompt = "%s in %d m%s" % [st[0], maxi(0, roundi(dist)), ": pull in to the left kerb" if bus.d >= KERB_D else ""]
	for i in Route.MANNED:
		var u: float = Route.CROSSINGS[i] - 4.2 - _front
		if u > -1 and u < 70 and prompt == "": prompt = "Traffic police: STOP" if Route.light(i, time) > 0 else "Traffic police: go"
	if prompt == "": prompt = events.prompt
	if toll.prompt != "": prompt = toll.prompt
	var racing := rival.status()
	if racing != "" and bus.kmh > 5.0: prompt = racing + ("   ·   " + prompt if prompt != "" else "")
	if prompt == "" and not talk.open() and bus.kmh < 40.0 and foot.state == "seat" and talk.near(): prompt = "I: talk to the other bus"
	if fight.foe: prompt = "Click: punch   E: kick   Q: shove   Right button: block   Walk away to stop"
	elif fight.fallen: prompt = "You are down"
	elif talk.open() and not police.busy(): prompt = talk.prompt()
	elif foot.state == "out" and foot.free and not foot.near_door() and talk.near(): prompt = "I: talk to this bus driver"
	elif foot.state == "out" and foot.free: prompt = "G: get back in" if foot.near_door() else ("G: drive this bus: %s %s" % [Routes.ALL[_other_bus()[0]].no, Routes.ALL[_other_bus()[0]].to] if _other_bus() else ("Walk to the officer" if police.state == "down" else "Walk with W A S D, Shift to run"))
	elif police.prompt() != "": prompt = police.prompt()
	elif halted and crowd.others.any(func(p: Person) -> bool: return p.role == "driver" and p.position.distance_to(model.position) < 14.0): prompt = "G: get down and face the other driver"

	if bus.s > st[2] + (11.0 if _served else 28.0) and not last:
		if not _served: lose("Missed " + st[0], 8)
		elif waiting.size() and riders.size() < BusModel.CAPACITY: lose("Left passengers behind", 3)
		else: conductor.move_in()
		if not _served and waiting.size():
			# Left standing there: they have something to say about it.
			var w: Dictionary = waiting[_r.randi() % waiting.size()]
			crowd.shout(w.p, ["sc_bus"] if w.p.who.contains("Female") else ["sc_balla", "sc_father"], 0.9, true)
		next += 1
		indicator = 0
		for w in waiting:
			var p: Person = w.p
			if p.doll: continue
			leaving.append(p)
			p.role = "leave"
			p.mood = "leave"
			p.speed = 1.4
			p.walk(Route.side(st[2] - 14, -10) if next > 1 else p.home, _drop.bind(p))
		waiting.clear()
		_prepare()
		events.left(next - 1)
		toast.emit("Next stop: %s · %s%s" % [Route.STOPS[next][0], Route.STOPS[next][1], ": office rush, a crowd is waiting" if next == events.rush else ""], "info")
	elif last and bus.s > st[2] + 28: prompt = "You passed the terminus: select reverse (R) and back up"

func _drop(p: Person) -> void:
	leaving.erase(p)
	crowd.free_person(p)

func _let_on(w: Dictionary) -> void:
	w.boarding = true
	w.p.role = "board"
	var a := model.door_world(0)
	var b := model.door_world(1)
	var p: Person = w.p
	var at := a if a.distance_to(p.position) < b.distance_to(p.position) else b
	at.y = bus.y + 0.3
	p.walk(at, func() -> void:
		crowd.free_person(p)
		waiting.erase(w)
		take_in())
	p.speed = 2.0

## Someone gets on and pays.
func take_in() -> void:
	var to := mini(8, next + 1 + int(pow(_r.randf(), 0.8) * (8 - next)))
	riders.append(to)
	carried += 1
	cash += fare(next, to)
	sfx("coin", 0.15)
	model.set_passengers(riders.size())

## Air conditioning costs more to ride in.
func _comfy() -> float: return BusModel.K.fare

func _part(n: String) -> int: return Garage.level(opts.livery, n)
func fare(from: int, to: int) -> int: return roundi((Route.info.fare[0] + Route.info.fare[1] * (to - from)) * (1.0 + 0.1 * _part("seats")) * _comfy() / 5.0) * 5

func _alight() -> void:
	model.set_passengers(riders.size())
	var k := riders.size() % 2
	var at := model.door_world(k)
	at.y = bus.y + 0.2
	var p := Person.new()
	crowd.add_child(p)
	p.setup(People.random_name(_r), at, bus.yaw + PI / 2)
	p.reset_physics_interpolation()
	p.role = "leave"
	p.mood = "leave"
	leaving.append(p)
	var s := bus.s + (-4.0 if k else 4.0)
	p.walk(Route.side(s, -8.8 - _r.randf()), func() -> void:
		p.walk(Route.side(s + (1.0 if _r.randf() < 0.5 else -1.0) * _r.randf_range(10, 18), -9.4), _drop.bind(p)))
	if fear > 0.6 and _r.randf() < 0.15: crowd.shout(p, ["sc_w_road", "sc_w_fear"] if p.who.contains("Female") else ["sc_m_slow", "sc_m_see"])

## What putting the bus right will cost.
func repairs() -> int: return int((100.0 - condition) * 1500.0 / 500.0) * 500

func _finish() -> void:
	if finished: return
	finished = true
	parked = true
	finished_trip.emit({"cash": cash, "fines": fines, "carried": carried, "rating": roundi(rating), "late": _late_at, "counts": counts, "stops": police.stops, "repairs": repairs(), "hurt": hurt, "wrecked": condition <= 0.0})

# Drawing

func frame(dt: float) -> void:
	_frame += 1
	if timing: laps.frames = laps.get("frames", 0) + 1
	_lap("")
	_camera(dt)
	var seat := foot.state == "seat"
	var inside := 1 if camera_mode in [1, 4] and seat and not police.talking() else 0
	if inside + camera_mode * 2 != _inside:
		_inside = inside + camera_mode * 2
		model.from_cab(inside == 1 and camera_mode == 1)
	_lap("camera")
	world.update(time, model.position, cam.position)
	_lap("world")
	_shades()
	_lap("shades")
	model.update_mirrors(inside == 1 and camera_mode == 1 and opts.get("mirrors", true), _frame)
	if sound:
		sound.update(bus, inside == 1, opts.rain, dt)
		sound.horn(horn)
		sound.siren(police.wail())
	_lap("sound")

## Soft shadows under vehicles, and at night their headlights on the road.
func _shades() -> void:
	var m := crash.marks
	var night: bool = opts.time == "night"
	var dark := 0.42 if night else (0.5 if opts.rain else 0.72)
	m.begin()
	var x := model.get_global_transform_interpolated()
	m.shadow(x, bus.s, BusPhysics.HALF_LENGTH * 2.0, BusPhysics.HALF_WIDTH * 2.0, dark)
	if lights and int(model.light.w) % 4 < 3: m.beam(x, bus.s, Vector3(BusPhysics.HALF_WIDTH - 0.4, 0.9, -BusPhysics.HALF_LENGTH), 1.0)
	for c in traffic.cars:
		if not c.active or absf(c.s - bus.s) > (190.0 if night else 110.0) or absf(c.d) > 60.0: continue
		var at := c.model.get_global_transform_interpolated()
		if at.basis.y.y > 0.6: m.shadow(at, c.s, c.length, c.width, dark)
		if night and c.mode != "parked" and int(c.model.light.w) % 4 < 3 and at.basis.y.y > 0.6: m.beam(at, c.s, Vector3(0.0 if c.kind in ["tuk", "bike", "police_bike"] else c.width / 2 - 0.2, 0.75, -c.length / 2), 0.8)
	m.finish()

func _camera(dt: float) -> void:
	look_idle += dt
	cam.h_offset = randf_range(-1, 1) * shake * 0.13
	cam.v_offset = randf_range(-1, 1) * shake * 0.13
	if foot.state != "seat" or police.talking():
		cam.fov = 58.0
		if foot.state == "out" and (foot.free or fight.fallen) and not police.state == "talk": cam.global_transform = foot.view()
		else: _door_view()
		return
	# Outside views drift back behind the bus once the mouse has been still while driving.
	if look_idle > 2.5 and bus.kmh > 8 and camera_mode != 3: look = look.lerp(Vector2.ZERO, minf(1.0, dt * 1.5))
	var fov := 58.0
	var x := model.get_global_transform_interpolated()
	if camera_mode == 1 or camera_mode == 4:
		fov = 70.0 / clampf(zoom, 0.8, 1.6) if camera_mode == 1 else 65.0
		var eye: Vector3 = BusModel.EYE if camera_mode == 1 else BusModel.K.ride
		cam.global_transform = model.body.get_global_transform_interpolated() * Transform3D(Basis.from_euler(Vector3(-0.17 + look.y, (0.08 if camera_mode == 1 else 0.25) + look.x + bus.steer_angle * 0.35, 0)), eye)
	elif camera_mode == 3:
		if bus.s > _roadside + 28 or bus.s < _roadside - 90: _roadside = bus.s + 48
		var side := 9.4 if int(floorf(_roadside / 50)) % 2 else -9.4
		cam.position = Route.place(_roadside, side, 1.75)
		cam.look_at(x.origin + Vector3(0, 1.7, 0))
		fov = 42.0
	else:
		var kerb := camera_mode == 2
		_yaw = lerp_angle(_yaw, x.basis.get_euler().y, 1.0 - exp(-dt * 5.0))
		var yaw := _yaw + look.x + (-0.62 if kerb else 0.0)
		var tilt := clampf((0.17 if kerb else 0.19) - look.y, 0.02, 1.3)
		var dist := (11.5 if kerb else 14.5) * zoom
		var aim := x * Vector3(0, 2.1, 0 if kerb else -1.5)
		cam.position = aim + Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) * dist
		# Stay over the road and pavement, clear of trees and shops.
		var q := Route.project(cam.position.x, cam.position.z, bus.s)
		var free := maxf(q.y, -50.0) if Route.yard(q.x, -20.0) and q.y < 0.0 else clampf(q.y, -8.8, 8.8)
		if absf(q.y - free) > 0.0:
			var in_road := Route.place(q.x, free)
			cam.position.x = in_road.x
			cam.position.z = in_road.z
		cam.position.y = maxf(cam.position.y, bus.y + 0.6)
		cam.look_at(aim)
	cam.fov = fov

## The front door seen from the pavement: the driver gets down and talks to the officer.
func _door_view() -> void:
	var b := Basis(Vector3.UP, bus.yaw)
	var mid := Vector3(-2.3, 1.3, BusModel.DOORS[0].z - 0.15)
	var from := Vector3(-3.4 * cos(0.55 + look.x) - 0.2, 0.75 - look.y * 2.0, -4.6 * sin(0.75 + look.x))
	var at := Vector3(bus.x, bus.y, bus.z) + b * (mid + from)
	var q := Route.project(at.x, at.z, bus.s)
	if absf(q.y) > 10.1 and not Route.yard(q.x, q.y):
		var p := Route.place(q.x, signf(q.y) * 10.1)
		at.x = p.x
		at.z = p.z
	at.y = maxf(at.y, Route.height(q.x) + 0.5)
	cam.position = at
	cam.look_at(Vector3(bus.x, bus.y, bus.z) + b * mid)
