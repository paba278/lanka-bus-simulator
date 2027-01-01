class_name Police
extends Node3D
## Police at the roadside wave the bus down; after an accident a patrol comes. Either way the driver gets down, talks and
## is fined. Nobody on foot can follow a bus that drives on, and a patrol soon loses a fast one: but the next post is told.
## No two stops are alike: officers differ in temper and the driver chooses what to say. Posts also check papers, breath and
## footboards, wave the bus through or want a lift; and now and then a convoy wants the road.

const VOICE := {"speed": "pol_speed", "red": "pol_red", "signal": "pol_signal", "crash": "pol_crash", "side": "pol_side", "person": "pol_person", "vehicle": "pol_vehicle", "fight": "pol_person",
	"halt": "pol_halt", "toll": "pol_toll", "flee": "pol_flee", "papers": "pol_paper", "board": "pol_board"}
const CHECKS := {"papers": "Papers check", "breath": "Breath test", "board": "Footboard check", "lift": "The officer has a question", "wave": "Police ahead"}

var g: Game
## idle, flag, waved, called, chase, walk, lift, order, down, talk, seat, back, leave
var state := "idle"
var label := ""
var key := ""
var fine := 0
var car: Traffic.Car
var clock := 0.0
var warned := 0
var stops := 0
var officer: Person
var _d := 0.0
var _say := []
var _wait := 0.0
var _way := []
var _charged := false
## Which roadside post is dealing with the bus, or -1 for a patrol.
var post := -1
## The fine still waiting for a driver who got away.
var wanted := 0
## Why the bus was stopped: "offence" or one of CHECKS.
var why := "offence"
## strict, fair, greedy or tired
var mood := "strict"
## The officer comes to the door and the driver stays in the seat.
var window := false
## The driver may choose an answer now.
var asking := false
## What each roadside post is doing today: "gun" or one of CHECKS.
var plans := []
## An officer rides along to the next halt.
var aboard := false
## For tests: a mood, or whether to come to the window.
var fixed := {}
var _met := {}
var _from := 0.0
var _off: Person
## A patrol car waiting at the post for a bus that got away.
var block: Traffic.Car
## A convoy or a patrol in a hurry that wants to get by.
var convoy: Array[Traffic.Car] = []
var next_convoy := INF
var _held := 0.0
var _vip := false
var _told := false
var _age := 0.0
static var _last_mood := ""
static var _last_plans := []
const PATROL_TOP := 13.5
const LOST := 95.0

func busy() -> bool: return state != "idle"
## The driver has to be out of the seat, or on the way.
func talking() -> bool: return not window and state in ["order", "down", "talk", "seat"]

## What the posts do on this trip. Two of the four only have the speed gun; the others change from trip to trip.
func deal() -> void:
	plans = Route.TRAPS.map(func(_t) -> String: return "gun")
	if not g.opts.get("checks", false): return
	next_convoy = randf_range(80.0, 260.0)
	var bag := CHECKS.keys().filter(func(k: String) -> bool: return not k in _last_plans)
	bag.shuffle()
	if g.opts.time == "night" and not "breath" in _last_plans:
		bag.erase("breath")
		bag.push_front("breath")
	_last_plans = bag.slice(0, 2)
	var spots := range(plans.size())
	spots.shuffle()
	for i in mini(2, spots.size()): plans[spots[i]] = _last_plans[i]

func _meet() -> void:
	var all := ["strict", "strict", "fair", "fair", "greedy", "tired"].filter(func(m: String) -> bool: return m != _last_mood)
	mood = fixed.get("mood", all[randi() % all.size()])
	_last_mood = mood
	asking = false
	window = why in ["breath", "board"] or why == "papers" and randf() < 0.5 or why == "offence" and fine <= 3000 and key in ["speed", "side", "halt", "red"] and randf() < 0.3
	if fixed.has("window"): window = fixed.window
	if g.sound: g.sound.police_pitch = {"strict": 0.96, "fair": 1.08, "greedy": 1.02, "tired": 0.9}[mood] * randf_range(0.98, 1.02)

## Police only act on what they can see.
func seen(k: String) -> bool:
	if aboard and not k in ["person", "vehicle"]: return false
	if k == "speed": return _post_near() >= 0
	if k == "signal" or g.traffic.police_near(g.bus.s, 110.0): return true
	for i in Route.MANNED: if absf(Route.CROSSINGS[i] - g.bus.s) < 60: return true
	for t in Route.TRAPS: if absf(t - g.bus.s) < 80: return true
	return false

func _post_near() -> int:
	for i in Route.TRAPS.size():
		var off: float = Route.TRAPS[i] - g.bus.s
		if off > -12.0 and off < 90.0 and not (aboard and i == post) and g.world.trap_officers[i][0].doll == null: return i
	return -1

func _guard() -> Person: return g.world.trap_officers[post][0]

## The officer at the roadside steps forward and holds up a hand.
func _flag(at: int) -> void:
	post = at
	state = "flag"
	clock = 0.0
	_guard().pose_arms().pose = "stop"
	g.sfx("whistle", 0.6)
	if why != "offence": g.toast.emit("Police wave you down: stop at the left kerb", "info")
	else: g.toast.emit("POLICE: stop at the left kerb", "bad")
	g.say("pol_block" if key == "flee" else ["pol_pull", "pol_pull2"][randi() % 2], true)

## The bus has gone: they write down the number and ring the next post.
func _lose_it() -> void:
	g.say(g.choose(["pol_run", "pol_run2"]), true)
	wanted += maxi(fine, 2500)
	g.lose("Did not stop for police", 6, false)
	if block and state == "flag" and absf(block.s - g.bus.s) < 80.0 and block.body == null:
		# This time there is a car, and it comes after the bus.
		var on := block
		var owed := wanted
		block = null
		_clear()
		wanted = 0
		label = "Fled from a police post"; key = "flee"; fine = owed; why = "offence"
		car = on
		state = "chase"
		clock = 0.0
		warned = 0
		_charged = false
		window = false
		g.traffic.make_room()
		g.toast.emit("The patrol car is coming after you", "bad")
		return
	g.toast.emit("You got away. The next police post has your number", "bad")
	_clear()

## after: seconds until they set off, when somebody had to ring them.
func offence(k: String, text: String, amount: int, after := 0.0) -> void:
	if state in ["idle", "leave"]:
		_clear()
		label = text; key = k; fine = amount; why = "offence"
		_meet()
		clock = -after
		warned = 0
		stops += 1
		_charged = false
		var near := _post_near() if after <= 0.0 and not k in ["person", "vehicle"] else -1
		if near >= 0:
			_flag(near)
			return
		state = "called"
		if after > 0.0: g.toast.emit("Someone is ringing the police", "info")
	elif state in ["called", "chase", "flag"] or (state in ["walk", "order"] and k != key):
		# Still going too fast while they catch up is the same offence, not another.
		if k == "speed" and key == "speed": return
		if why != "offence":
			# Stopped for a check, and then this.
			why = "offence"
			key = k; label = text; fine = amount
			window = false
			return
		fine += amount
		if k == "person" or key != "person" and k == "vehicle":
			key = k
			label = text

func _set_off() -> void:
	state = "chase"
	clock = 0.0
	g.traffic.make_room()
	car = g.traffic.make("police_bike" if randf() < 0.35 else "police_car", "", "police")
	car.model.siren = true
	car.active = true
	car.s = g.bus.s - 46.0
	car.d = -1.75
	car.v = maxf(g.bus.v, 9.0)
	g.traffic.place(car)
	car.model.reset_physics_interpolation()
	g.toast.emit("POLICE: stop the bus and wait" if key in ["person", "vehicle"] else "POLICE: pull over to the left kerb and stop", "bad")
	g.say("pol_pull", true)

func step(dt: float) -> void:
	_watch(dt)
	if state == "idle": return
	var b := g.bus
	clock += dt
	if state == "called":
		if clock >= 0.0: _set_off()
		return
	if state == "flag":
		var guard := _guard()
		if guard.doll:
			_clear()
			return
		if why == "wave" and Route.TRAPS[post] - b.s < 34.0:
			# A good look at the bus, and on it goes.
			state = "waved"
			clock = 0.0
			guard.pose_arms().pose = "go"
			g.say("pol_wave", true)
			g.toast.emit("The officer waves you through", "good")
			return
		guard.position = guard.position.lerp(Route.side(Route.TRAPS[post], -7.25), minf(1.0, dt * 2.0))
		if b.kmh < 1.0 and b.d < -3.4 and absf(b.s - Route.TRAPS[post]) < Route.sight(Route.TRAPS[post]) + 15.0: _arrive()
		elif b.s > Route.TRAPS[post] + 20.0 + Route.sight(Route.TRAPS[post]) or clock > 60.0: _lose_it()
		return
	if state == "waved":
		if clock > 5.0 or b.s > Route.TRAPS[post] + 12.0: _clear()
		return
	if post < 0 and (car == null or car.body or not car.active):
		# The bus ran into the police.
		if state in ["called", "chase", "walk", "order"]:
			var more := fine + 50000
			_clear()
			offence("vehicle", "Hit a police vehicle", more, 7.0)
			return
	match state:
		"chase":
			var stopped := b.kmh < 1.0 and (b.d < -3.4 or key in ["person", "vehicle"])
			var goal := b.s - (10.8 if stopped else 14.5)
			for q in g.traffic.blockers:
				# Stops short of wrecks.
				if q[4] == 0.0 and q[0] > car.s + 1.0 and q[0] < b.s and absf(q[1] - car.d) < q[3] + 1.2: goal = minf(goal, q[0] - q[2] - 3.4)
			var off := goal - car.s
			var was := car.v
			car.v = move_toward(car.v, clampf(b.v + off * 0.55, 0.0, PATROL_TOP) if not stopped else clampf(off * 0.6, 0.0, 16.0), 8.0 * dt)
			car.a = (car.v - was) / dt
			_steer(clampf(b.d + 0.1, -5.15, -1.75) if stopped else -2.2, 1.7, dt)
			if stopped and absf(off) < 1.2 and car.v < 0.7: _arrive()
			elif b.s - car.s > LOST:
				_lose_it()
				return
			elif clock > 35.0 * (warned + 1):
				warned += 1
				if warned > 2:
					_charge(fine * 2, "Fled from police")
					state = "leave"
				else:
					g.lose("Failing to stop for police", 8)
					g.say("pol_pull", true)
		"walk", "back":
			officer.step(dt)
		"lift": _lift(dt)
		"order":
			officer.face(g.model.door_world(0), dt)
			if clock > 9.0 and g.foot.state == "seat": get_down()
			elif g.foot.state != "seat": state = "down"
		"down":
			officer.face(g.foot.me.global_position, dt)
			if g.foot.state == "out" and not g.foot.free: pass
			elif g.foot.state == "out" and g.foot.me.position.distance_to(officer.position) < 4.0: _talk()
			elif g.foot.state == "seat": get_down()
		"talk": _speak(dt)
		"seat":
			if g.foot.state == "seat": _finish()
		"leave":
			# Out from behind the bus first, turning sharply.
			var tight := b.s > car.s and b.s - car.s < 14.0 and absf(b.d - car.d) < 2.4
			car.v = move_toward(car.v, 1.6 if tight else 14.0, 2.5 * dt)
			car.a = 1.0
			_steer(-1.75, 1.4 if tight else 1.2, dt, 0.95 if tight else 0.3)
			if absf(car.s - b.s) > 220.0: _clear()
	if state in ["walk", "lift", "order", "down", "talk", "back"]:
		if car:
			car.v = 0.0
			car.a = 0.0
		if post >= 0:
			if state == "lift" and b.kmh > 5.0:
				g.lose("Left a police officer standing", 3)
				_clear()
			elif state != "back" and b.kmh > 5.0:
				g.lose("Driving away from police", 12)
				_lose_it()
			elif officer: officer.lit(g.world.street(g.bus.s + 4.0, -7.5))
			return
		if state != "back" and (b.kmh > 5.0 or b.s - car.s > 60.0):
			g.lose("Driving away from police", 12)
			g.say("pol_wait", true)
			_dismiss()
			fine *= 2
			state = "chase"
			clock = 0.0
	if state == "idle" or post >= 0 or car == null or car.body: return
	_move(car, dt, state != "leave")
	if officer: officer.lit(g.world.street(g.bus.s + 4.0, -7.5))

func _move(c: Traffic.Car, dt: float, blink: bool) -> void:
	c.s += c.v * dt
	g.traffic.place(c)
	c.model.signals(1.0 if c.v < 0.5 or c.a < -1.0 else 0.0, 1.0 if blink and fmod(g.time, 0.6) < 0.3 else 0.0, 0.0)
	c.model.roll(c.v * dt / c._radius)
	c.model.lit(g.world.street(c.s, c.d))

# What happens without any offence

func _watch(dt: float) -> void:
	_ride_along(dt)
	_convoy(dt)
	if block and (block.body or absf(block.s - g.bus.s) > 320.0):
		if block.body == null:
			block.active = false
			block.model.hide()
		block = null
	if g.finished or busy() or aboard or g.foot.state != "seat" or not g.opts.get("checks", false): return
	var b := g.bus
	for i in Route.TRAPS.size():
		var t: float = Route.TRAPS[i]
		var away := t - b.s
		if wanted > 0:
			if block == null and away > 150.0 and away < 280.0:
				block = g.traffic.make("police_car", "", "police")
				block.model.siren = true
				block.active = true
				block.s = t + 9.0
				block.d = -8.2
				g.traffic.place(block)
				block.model.reset_physics_interpolation()
		elif plans[i] != "gun" and not _met.has(i) and not g._trap_done.has(t) and away > 45.0 and away < 85.0 and b.kmh > 8.0 and b.kmh <= Route.allowed(b.s) + 6 and not Route.express(t) and not g.rival.busy() and g.fight.foe == null and g.world.trap_officers[i][0].doll == null:
			_met[i] = true
			g._trap_done[t] = true
			start_check(plans[i], i)
			return

func start_check(what: String, at: int) -> void:
	_clear()
	why = what; key = what; label = CHECKS[what]; fine = 0
	warned = 0
	_charged = false
	_meet()
	_flag(at)

## The officer wants to get on: the doors have to be opened.
func _lift(dt: float) -> void:
	var door := g.model.door_world(0)
	if officer.target != null:
		officer.step(dt)
		# The side of the bus keeps people out, so the doorstep is near enough.
		if officer and state == "lift" and Vector2(officer.position.x - door.x, officer.position.z - door.z).length() < 0.7: _on_board()
		return
	officer.face(door, dt)
	if g.doors and g.model.door_t > 0.85:
		officer.pose_arms().pose = "none"
		door.y = officer.position.y
		g.say("drv_sure")
		officer.walk(door, _on_board)
	elif clock > 30.0:
		g.lose("Left a police officer standing", 3)
		_finish()

func _on_board() -> void:
	_dismiss()
	aboard = true
	_from = g.bus.s
	state = "idle"
	g.say("pol_lift2", true)
	g.toast.emit("The officer rides along to the next halt. Nobody will stop you on the way", "good")

func _ride_along(dt: float) -> void:
	if _off:
		_off.step(dt)
		_off.lit(g.world.street(g.bus.s, -8.0))
		if _off.position.distance_to(g.model.position) > 90.0:
			g.crowd.free_person(_off)
			_off = null
	if not aboard or g.bus.kmh > 1.0 or not g.doors or g.model.door_t < 0.85 or g.bus.s < _from + 60.0 or g.bus.d > Game.KERB_D: return
	aboard = false
	var who := _guard().who
	_clear()
	_off = Person.new()
	add_child(_off)
	var at := g.model.door_world(0)
	var q := Route.project(at.x, at.z, g.bus.s)
	at.y = Route.height(q.x) + Marks.ground(q.x, q.y)
	_off.setup(who, at, g.bus.yaw)
	_off.role = "guard"
	_off.reset_physics_interpolation()
	_off.walk(Route.side(q.x + 1.0, -8.9), func() -> void: _off.walk(Route.side(q.x + 14.0, -8.9)))
	g.rating = minf(100.0, g.rating + 3.0)
	g.say("pol_f_go", true)
	g.toast.emit("The officer gets off and thanks you", "good")

## A colleague by the road sees who is standing in the front of the bus.
func salute() -> void:
	g.toast.emit("The officer on board waves to the police outside", "good")
	g.say("pol_f_why", true)

const CONVOY_TOP := 19.0
func start_convoy(vip: bool) -> void:
	_vip = vip
	_held = 0.0
	_told = false
	_age = 0.0
	g.traffic.make_room()
	var at := g.bus.s - 75.0
	for q in ([["police_bike", ""], ["jeep", "jeep:1c1f23"], ["car", "prius:23262b"], ["police_car", ""]] if vip else [["police_car", ""]]):
		var c := g.traffic.make(q[0], q[1], "police")
		if q[0].begins_with("police"): c.model.siren = true
		c.active = true
		c.s = at
		c.d = -1.75
		c.v = maxf(g.bus.v, 8.0) + 2.0
		g.traffic.place(c)
		c.model.reset_physics_interpolation()
		convoy.append(c)
		at -= 12.0
	g.say("con_vip", true)
	g.toast.emit("VIP convoy behind you: keep to the left lane" if vip else "Police car in a hurry behind you: keep to the left lane", "info")

func _convoy(dt: float) -> void:
	var b := g.bus
	if convoy.is_empty():
		if b.kmh > 15.0 and not busy(): next_convoy -= dt
		if next_convoy > 0.0 or g.finished or busy() or aboard or g.foot.state != "seat" or b.kmh < 15.0 or g.rival.busy() or b.s < 250.0 or b.s > Route.STOPS[8][2] - 500.0 or Route.closed(b.s) or Route.closed(b.s + 350.0): return
		next_convoy = INF
		start_convoy(randf() < 0.65)
		return
	_age += dt
	if g.traffic._tick % 20 == 0: g.traffic.give_way(convoy[0].s)
	var blocked := false
	for i in convoy.size():
		var c := convoy[i]
		if c.body or not c.active: continue
		var v := CONVOY_TOP
		for o in g.traffic.cars:
			if o == c or not o.active or o.dir < 0 or o.mode in ["parked", "cross"] or o.s <= c.s or o.s > c.s + 70.0 or absf(o.d - c.d) > (o.width + c.width) / 2 + 0.3: continue
			v = minf(v, maxf(0.0, (o.v if o.body == null else 0.0) + (o.s - c.s - (o.length + c.length) / 2 - 4.0) * 0.6))
		for p in g.crowd.on_road(): if p.x > c.s and p.x < c.s + 40.0 and absf(p.y - c.d) < 1.6: v = minf(v, maxf(0.0, (p.x - c.s - 6.0) * 0.6))
		var off := b.s - c.s
		if off > 0.0 and off < 70.0 and absf(b.d - c.d) < BusPhysics.HALF_WIDTH + c.width / 2 + 0.3:
			var room := maxf(0.0, b.v + (off - BusPhysics.HALF_LENGTH - c.length / 2 - 4.0) * 0.6)
			if i == 0 and room < v and off < 30.0: blocked = true
			v = minf(v, room)
		var was := c.v
		c.v = move_toward(c.v, v, (7.0 if v < c.v else 3.0) * dt)
		c.a = (c.v - was) / dt
		_move(c, dt, true)
	if blocked:
		_held += dt
		if _held > 12.0 and not _told:
			_told = true
			g.lose("Blocked a police convoy", 8)
			wanted += 5000
			g.toast.emit("They have your number: the next post will stop you", "bad")
	var last := convoy[-1]
	if not _told and last.s > b.s + 25.0 and last.body == null:
		_told = true
		g.rating = minf(100.0, g.rating + 2.0)
		g.toast.emit("You let them pass. Well done", "good")
	if last.s > b.s + 260.0 or _age > 100.0 or last.s > Route.S_MAX - 40.0 or convoy.any(func(c: Traffic.Car) -> bool: return c.body != null):
		for c in convoy: if c.body == null:
			c.active = false
			c.model.hide()
		convoy.clear()

## How loud a siren is heard.
func wail() -> float:
	var v := clampf(1.0 - (g.bus.s - car.s) / 130.0, 0.05, 0.4) if state == "chase" and car else 0.0
	if convoy.size(): v = maxf(v, clampf(1.0 - absf(g.bus.s - convoy[0].s) / 150.0, 0.0, 0.32))
	return v

func _steer(to: float, rate: float, dt: float, sharp := 0.3) -> void:
	var was := car.d
	car.d = move_toward(car.d, to, minf(rate, car.v * sharp) * dt)
	car.turn = lerp_angle(car.turn, -atan2((car.d - was) / dt, maxf(car.v, 3.0 if sharp < 0.5 else 1.6)), minf(1.0, dt * 4.0))

## Places beside the front door where the two of them stand: the driver, then the officer.
func spots() -> Array:
	var b := g.bus
	var P := func(x: float, z: float) -> Vector3:
		var at := b.middle() + b.right() * x - b.ahead() * z
		var q := Route.project(at.x, at.y, b.s)
		return Vector3(at.x, Route.height(q.x) + Marks.ground(q.x, q.y), at.y)
	var left := Route.project(P.call(-3.2, BusModel.DOORS[0].z).x, P.call(-3.2, BusModel.DOORS[0].z).z, b.s)
	# With a wall beside the door they meet in front of the bus.
	if absf(left.y) > 11.0: return [P.call(-0.9, -BusPhysics.HALF_LENGTH - 1.6), P.call(0.5, -BusPhysics.HALF_LENGTH - 1.8)]
	return [P.call(-2.45, BusModel.DOORS[0].z + 0.5), P.call(-2.55, BusModel.DOORS[0].z - 0.95)]

func _arrive() -> void:
	state = "walk"
	clock = 0.0
	officer = Person.new()
	add_child(officer)
	if post >= 0:
		var guard := _guard()
		officer.setup(guard.who, guard.position, guard.rotation.y)
		guard.hide()
	else:
		car.v = 0.0
		var x := car.model.global_transform
		officer.setup([People.POLICE, People.TRAFFIC][randi() % 2], x * Vector3(-car.width / 2 - 0.5, 0, 0), car.yaw)
		officer.position.y = Route.height(car.s) + Marks.ground(car.s, car.d - 1.4)
	officer.role = "guard"
	officer.reset_physics_interpolation()
	officer.speed = 1.75
	var to: Vector3 = spots()[1]
	var clear_d := minf(g.bus.d - 2.4, -7.9)
	if post >= 0:
		_way = [Route.side(Route.TRAPS[post], clear_d), Route.side(g.bus.s + (7.5 if Route.TRAPS[post] > g.bus.s + 5.0 else 2.0), clear_d), to]
	else: _way = [Route.side(car.s + 1.5, clear_d), Route.side(g.bus.s + 2.0, clear_d), to] if clear_d > -11.0 else [Route.place(car.s + 3.0, g.bus.d + 2.6), Route.place(g.bus.s + 7.5, g.bus.d + 2.0), to]
	_next()
	g.toast.emit("Stay stopped: the officer is coming", "info")

func _next() -> void:
	if _way.is_empty():
		clock = 0.0
		if why == "lift":
			state = "lift"
			officer.idle = "talk"
			officer.play("talk")
			officer.pose_arms().pose = "point"
			g.say("pol_lift", true)
			g.say("con_lift")
			return
		if window:
			state = "talk"
			_wait = 0.3
			_say = _script()
			return
		state = "order"
		clock = 0.0
		officer.idle = "talk"
		officer.play("talk")
		officer.pose_arms().pose = "beckon"
		if mood == "fair" or why != "offence": g.say("pol_f_hello", true)
		else:
			g.say("pol_hello", true)
			if mood == "strict": g.say("pol_down")
		return
	var to: Vector3 = _way.pop_front()
	# Nobody wants to wait while an officer strolls the length of a street.
	var far := to.distance_to(officer.position) > 11.0
	officer.walk(to, _next, "run" if far else "walk")
	if not far: officer.speed = 1.75

## The driver leaves the seat and walks up to the officer.
func get_down() -> void:
	if g.foot.state != "seat": return
	g.say("drv_yes")
	state = "down"
	g.foot.down(func() -> void:
		g.foot.me.speed = 1.3
		g.foot.me.walk(spots()[0], _talk), false)

func _talk() -> void:
	if state != "down" or officer == null: return
	state = "talk"
	clock = 0.0
	g.foot.free = false
	officer.pose_arms().pose = "none"
	g.foot.me.idle = "listen"
	g.foot.me.play("listen")
	_wait = 0.5
	_say = _script()

## What is said this time: o the officer, d the driver, ? the driver chooses, $ the bill.
func _script() -> Array:
	var hand := ["d", "drv_here", "give"]
	match why:
		"breath": return [["o", "pol_breath", "give"], ["d", "drv_blow"], ["o", "pol_breath2"], ["$"], ["o", "pol_clean"]]
		"papers":
			if randf() > 0.25: return [["o", "pol_check"], hand, ["$"], ["o", "pol_ok"], ["d", "drv_ok"]]
			fine = 1500
			label = "Emission certificate out of date"
			return [["o", "pol_check"], hand, ["o", "pol_paper", "point"], ["?"]]
		"board":
			fine = 1000
			label = "Conductor hanging from the footboard"
			return [["o", "pol_board", "point"], ["?"]]
	var l := []
	if stops > 2: l.append(["o", "pol_again"])
	l.append(["o", "pol_window" if window else ("pol_f_lic" if mood in ["fair", "tired"] else "pol_licence")])
	l.append(hand)
	l.append(["o", "pol_f_why" if key == "speed" and mood in ["fair", "tired"] else VOICE.get(key, "pol_crash"), "point"])
	# With somebody hurt there is nothing to discuss, and a tired officer has no wish to.
	if key in ["person", "fight"]: l += [["d", "drv_sorry", "sorry"], ["$"], ["o", "pol_next"], ["d", "drv_ok"]]
	elif mood == "tired": l += [["$"], ["o", "pol_ticket", "give"], ["d", "drv_ok"]]
	else:
		if mood == "greedy": l.append(["o", "pol_hint"])
		l.append(["?"])
	return l

## The driver's answer: 1 say sorry, 2 argue, 3 offer tea money, 4 ask for a chance.
func pick(i: int) -> void:
	if not asking or i < 1 or i > 4: return
	asking = false
	_wait = 0.0
	var pay := ["$"]
	# Few officers forgive the third time, or a wreck.
	var kind := (1.0 if stops <= 2 else 0.3) * (1.0 if fine <= 5000 else 0.0)
	var full := [["o", "pol_ticket" if mood == "fair" else "pol_next"], pay, ["d", "drv_ok"]]
	match i:
		1:
			_say = [["d", "drv_sorry", "sorry"]]
			if mood == "fair" and fine > 0:
				fine = roundi(fine / 200.0) * 100
				_say += [["o", "pol_f_half"], pay, ["d", "drv_ok"]]
			else: _say += full
		2:
			_say = [["d", "drv_argue"]]
			if mood == "fair" and randf() < 0.5 * kind:
				fine = 0
				_say += [["o", "pol_argue2"], pay, ["d", "drv_ok"]]
			else:
				fine = roundi(fine * 0.015) * 100
				_say += [["o", "pol_argue", "point"], pay, ["d", "drv_sorry", "sorry"]]
		3:
			_say = [["d", "drv_tea", "give"]]
			if mood == "greedy" and fine <= 10000:
				var tea := maxi(500, roundi(fine / 300.0) * 100)
				_say += [["o", "pol_take"], ["tea", tea]]
			else:
				fine *= 2
				g.lose("Tried to bribe an officer", 6)
				_say += [["o", "pol_bribe", "point"], pay, ["d", "drv_sorry", "sorry"]]
		4:
			_say = [["d", "drv_plead", "sorry"]]
			if randf() < (0.7 if mood == "fair" else (0.25 if mood == "strict" else 0.0)) * kind:
				fine = 0
				_say += [["o", "pol_f_warn"], pay, ["d", "drv_ok"]]
			else: _say += [["o", "pol_no"], pay, ["d", "drv_ok"]]

func _speak(dt: float) -> void:
	var me := g.foot.me
	if window: officer.face(g.model.door_world(0), dt)
	else:
		me.face(officer.position, dt)
		officer.face(me.position, dt)
	_wait -= dt
	if _wait > 0.0: return
	if asking:
		# Saying nothing is as good as saying sorry.
		pick(1)
		return
	if not window: me.pose_arms().pose = "none"
	officer.pose_arms().pose = "none"
	if _say.is_empty():
		if not _charged: _pay()
		officer.play("idle")
		if window:
			_finish()
			return
		state = "seat"
		g.foot.up()
		return
	var q: Array = _say.pop_front()
	match q[0]:
		"$":
			_pay()
			return
		"tea":
			_charged = true
			g.fines += q[1]
			g.toast.emit("Tea money: Rs. %s, and no ticket" % Game.money(q[1]), "info")
			return
		"?":
			asking = true
			_wait = 12.0
			return
	_wait = g.say(q[1], true) / (g.sound.police_pitch if g.sound and q[0] == "o" else 1.0) + 0.4
	var speaker: Person = officer if q[0] == "o" else me
	var other: Person = me if q[0] == "o" else officer
	if window:
		if q[0] == "o": officer.play("talk")
		else: officer.play("listen")
		if q[0] == "o" and q.size() > 2: officer.pose_arms().pose = q[2]
		return
	speaker.play("sorry" if q.size() > 2 and q[2] == "sorry" else "talk")
	other.play("listen")
	if q.size() > 2 and q[2] in ["give", "point"]: speaker.pose_arms().pose = q[2]

func _pay() -> void:
	_charged = true
	if fine > 0: _charge(fine, label)
	elif why == "offence": g.toast.emit("Only a warning this time: no fine", "good")
	else:
		g.rating = minf(100.0, g.rating + 1.0)
		g.toast.emit("%s: everything in order" % CHECKS[why], "good")

## Skips the rest of the conversation.
func hurry() -> void:
	if asking: pick(1)
	elif state == "talk":
		_say.clear()
		_wait = 0.0

func _finish() -> void:
	state = "back"
	asking = false
	g.say("pol_f_go" if mood in ["fair", "greedy"] or why != "offence" else "pol_go", true)
	officer.idle = "idle"
	if post >= 0:
		var k := post
		officer.walk(Route.side(Route.TRAPS[k], -7.9), _depart)
		officer.speed = 1.75
		return
	var home := car.model.global_transform * Vector3(-car.width / 2 - 0.5, 0, 0)
	home.y = Route.height(car.s) + Marks.ground(car.s, car.d - 1.4)
	officer.walk(Route.side(g.bus.s - 2.0, minf(g.bus.d - 2.4, -7.9)), func() -> void: officer.walk(home, _depart))
	officer.speed = 1.75

func _charge(amount: int, text: String) -> void:
	g.fines += amount
	g.toast.emit("Police fine, %s: Rs. %s" % [text.to_lower(), Game.money(amount)], "bad")

func _dismiss() -> void:
	if officer: g.crowd.free_person(officer)
	officer = null

func _depart() -> void:
	_dismiss()
	if post >= 0:
		_clear()
		return
	car.model.siren = false
	state = "leave"

func _clear() -> void:
	_dismiss()
	if post >= 0:
		var guard := _guard()
		if guard.doll == null:
			guard.show()
			guard.position = Route.side(Route.TRAPS[post], -7.7)
			guard.pose_arms().pose = "gun"
	post = -1
	if car: car.active = false
	car = null
	state = "idle"
	asking = false
	window = false

func prompt() -> String:
	match state:
		"idle":
			if convoy.size() and convoy[-1].s < g.bus.s + 8.0: return "%s: keep to the left lane and let them pass" % ("VIP convoy" if _vip else "Police car behind")
		"flag": return "Police: stop at the left kerb"
		"waved": return "The officer waves you through"
		"lift": return "Officer: take me to the next halt.   Open the doors (O)"
		"called": return "Stay where you are: the police have been called" if clock < 0.0 else ""
		"chase": return "Police behind you: stop and wait" if key in ["person", "vehicle"] else "Police behind you: pull in to the left kerb and stop"
		"walk": return "Stay stopped, the officer is coming"
		"order": return "Officer: get down from the bus (G)"
		"down": return "Getting down"
		"talk":
			if asking: return "1: Say sorry   2: Argue   3: Offer tea money   4: Ask for a chance"
			return "Officer: %s   (Enter to skip)" % label
		"seat": return "Getting back in"
		"back": return "You may go"
	return ""
