class_name Route
## Shape of the road of the route being driven. s is metres along the road, d metres right of its centre (negative is our side).

const ROAD_HALF := 7.0
const LANES := [1.75, 5.25]
const PAVEMENT_OUT := 10.6
const WALL := 10.2
## Which of Routes.ALL is laid out now, and what it is like: halts as [name, Sinhala name, place], signals, and the country.
static var now := -1
static var info := {}
static var STOPS := []
static var CROSSINGS := []
## Crossings run by a traffic police officer, each with a side road just beyond.
static var MANNED := []
static var CANAL_S := 0.0
static var PADDY0 := 0.0
static var PADDY1 := 0.0
static var SHRINE := 0.0
static var _head := PackedFloat32Array()
static var _high := PackedFloat32Array()
static var _km := PackedFloat32Array()
static var _hills := 0.035
const SIDE_ROAD := 13.0
const SIDE_HALF := 4.0
## Where police wait with a speed gun.
static var TRAPS := [1450.0, 2690.0, 3400.0, 3960.0]
## New places for every trip: nobody knows where they stand today.
static func hide_police(r: RandomNumberGenerator) -> void:
	var had := TRAPS.size()
	TRAPS = []
	for turn in 4000:
		if TRAPS.size() == had: break
		var s := r.randf_range(330.0, STOPS[8][2] - 180.0)
		var gap := 550.0 if turn < 2000 else 300.0
		var ok := TRAPS.all(func(t: float) -> bool: return absf(t - s) > gap) and absf(s - CANAL_S) > 45.0 and absf(s - SHRINE) > 60.0
		for q in STOPS: if s - q[2] > -45.0 and s - q[2] < 50.0: ok = false
		for c in CROSSINGS: if s - c > -30.0 and s - c < 45.0: ok = false
		for q: float in info.tolls: if absf(s - q) < 160.0: ok = false
		if ok: TRAPS.append(s)
	TRAPS.sort()
const CANAL_HALF := 13.0
const S_MIN := -300.0
static var S_MAX := 5200.0
const STEP := 2.0
const CYCLE := 36.0

static var _xs := PackedFloat64Array()
static var _zs := PackedFloat64Array()

static func _static_init() -> void: use(0)

## Lays out another route. The city has to be built again afterwards.
static func use(k: int) -> void:
	if k == now: return
	now = k
	info = Routes.ALL[k]
	STOPS = []
	for i in 9: STOPS.append([info.names[i][0], info.names[i][1], float(info.at[i])])
	CROSSINGS = info.crossings.map(func(x) -> float: return float(x))
	MANNED = info.manned.map(func(x) -> int: return int(x))
	CANAL_S = info.canal
	PADDY0 = info.paddy[0]
	PADDY1 = info.paddy[1]
	SHRINE = info.shrine
	S_MAX = info.end
	_head = PackedFloat32Array(Roads.ALL[k].head)
	_high = PackedFloat32Array(Roads.ALL[k].high)
	_km = PackedFloat32Array(Roads.ALL[k].km)
	_hills = info.hills
	var n := int((S_MAX - S_MIN) / STEP) + 1
	_xs.resize(n)
	_zs.resize(n)
	for i in range(1, n):
		var h := heading(S_MIN + (i - 0.5) * STEP)
		_xs[i] = _xs[i - 1] + sin(h) * STEP
		_zs[i] = _zs[i - 1] - cos(h) * STEP

static func heading(s: float) -> float:
	return _read(_head, (s - S_MIN) / Roads.STEP)
static func _read(a: PackedFloat32Array, f: float) -> float:
	var i := clampi(int(f), 0, a.size() - 2)
	return lerpf(a[i], a[i + 1], clampf(f - i, 0.0, 1.0))
static func height(s: float) -> float:
	return _read(_high, (s - S_MIN) / Roads.STEP)
## How many kilometres along the real road this is; between halts the game leaves out the long way.
static func km(s: float) -> float:
	return _read(_km, (s - S_MIN) / Roads.STEP / 5.0)
static func yaw(s: float) -> float:
	return -heading(s)
static func slope(s: float) -> float:
	return (height(s + 3.0) - height(s - 3.0)) / 6.0

static func place(s: float, d: float, y := 0.0) -> Vector3:
	var f := clampf((s - S_MIN) / STEP, 0.0, _xs.size() - 1.001)
	var i := int(f)
	var t := f - i
	var a := -heading(s)
	return Vector3(lerpf(_xs[i], _xs[i + 1], t) + cos(a) * d, height(s) + y, lerpf(_zs[i], _zs[i + 1], t) - sin(a) * d)

static func frame(s: float, d: float, y := 0.0, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw(s) + turn), place(s, d, y))

static func project(x: float, z: float, guess: float) -> Vector2:
	var s := guess
	for i in 6:
		var p := place(s, 0.0)
		var a := yaw(s)
		var along := (x - p.x) * -sin(a) + (z - p.z) * -cos(a)
		s = clampf(s + along, S_MIN + 5.0, S_MAX - 5.0)
		if absf(along) < 0.005: break
	var q := place(s, 0.0)
	var b := yaw(s)
	return Vector2(s, (x - q.x) * cos(b) - (z - q.z) * sin(b))

## 0 green, 1 amber, 2 red.
static func light(i: int, t: float) -> int:
	var p := fmod(t + i * 11.0, CYCLE)
	return 0 if p < 20.0 else (1 if p < 23.0 else 2)
static func light_time(i: int, t: float) -> float:
	return fmod(t + i * 11.0, CYCLE)

static func within(s: float, ranges: Array) -> bool:
	for q in ranges: if s > q[0] and s < q[1]: return true
	return false
## The speed limit in km/h, which changes along the road.
static func limit(s: float) -> int:
	var v := 50
	for q in info.limits: if s >= q[0]: v = q[1]
	return v
## What nobody is stopped for: just past a sign with a lower limit there is still time to slow down.
static func allowed(s: float) -> int: return maxi(limit(s), limit(s - 70.0))
## The next change ahead as [place, km/h], or nothing.
static func next_limit(s: float) -> Array:
	for q in info.limits: if q[0] > s: return q
	return []
static func dense(s: float) -> bool: return within(s, info.dense)
static func leafy(s: float) -> bool: return within(s, info.leafy)
## On the expressway: two carriageways with a barrier between, no crossings, nobody on foot.
static func express(s: float) -> bool: return within(s, info.express)
## The expressway with its slip roads and toll gates, where nobody walks and nothing is built.
static func closed(s: float) -> bool: return info.express.size() > 0 and s > info.tolls[0] - 40.0 and s < info.tolls[1] + 40.0
## From how far a speed gun reads the speed: on the expressway a bus needs far longer to stop.
static func sight(trap: float) -> float: return 210.0 if limit(trap) >= 80 else 60.0
## Height of the pavement; the expressway has a hard shoulder level with the road instead.
static func kerb(s: float) -> float: return 0.0 if express(s) else 0.16
static func side(s: float, d: float) -> Vector3: return place(s, d, kerb(s))
## How far the road is into a hillside, 0 to 1, and which side rises: -1 left, 1 right.
static func cliff(s: float) -> Vector2:
	for q in info.cliffs: if s > q[0] and s < q[1]: return Vector2(smoothstep(0.0, 1.0, minf(1.0, minf(s - q[0], q[1] - s) / 105.0)), q[2])
	return Vector2.ZERO
static func rural(s: float) -> bool: return within(s, info.rural)
## How much of the sea there is beside the road on the right, 0 to 1.
static func sea(s: float) -> float:
	var most := 0.0
	for q in info.sea: most = maxf(most, 1.0 - clampf((absf(s - (q[0] + q[1]) / 2.0) - (q[1] - q[0]) / 2.0 + 25.0) / 25.0, 0.0, 1.0))
	return most

# The central bus stand in Pettah: a paved yard on the left with a bay for each route.
const YARD0 := -72.0
const YARD1 := 52.0
const YARD_D := -52.4
const YARD_Y := 0.165
static func bay(k: int) -> float: return -13.4 - 5.4 * k
static func yard(s: float, d: float) -> bool: return s > YARD0 and s < YARD1 and d < -7.03 and d > YARD_D
## On one of the platforms between the bays.
static func platform(s: float, d: float) -> bool:
	if s < -19.0 or s > 0.0: return false
	var u := fposmod(-d - 13.4, 5.4)
	return d < -13.4 and d > -50.4 and u > 1.7 and u < 3.6

static func terrain(s: float, d: float) -> float:
	var a := absf(d)
	var canal := maxf(0.0, 1.0 - maxf(0.0, absf(s - CANAL_S) - CANAL_HALF + 5.0) / 5.0)
	var h := -0.02 + maxf(0.0, a - 45.0) * _hills * (sin(s / 90.0 + d / 40.0) + sin(s / 47.0 - d / 60.0))
	if d < -15.0 and s > PADDY0 and s < PADDY1: h = -0.7
	if d > 14.0:
		var w := sea(s)
		if w > 0.0: h = lerpf(h, maxf(-4.0, -0.1 - (d - 14.0) * 0.1), w)
	var c := cliff(s)
	if c.x > 0.0 and a > 11.0:
		var u := a - 11.0
		var wave := sin(s / 23.0 + a / 19.0) * minf(u * 0.12, 4.0)
		if signf(d) == c.y:
			h = lerpf(h, maxf(0.0, u - 2.0) * (0.95 if u < 34.0 else 0.6) + (13.0 if u >= 34.0 else 0.0) * 0.9 + wave, c.x)
			# The hillside is cut back behind the falls.
			for q in info.marks: if q[0] == "falls": h = lerpf(h, minf(h, 46.0 * smoothstep(44.0, 72.0, a)), 1.0 - smoothstep(19.0, 27.0, absf(s - q[1])))
		else: h = lerpf(h, -minf(u * 0.62, 26.0 + u * 0.16) + wave * 0.5, c.x)
	return h * (1.0 - canal) - 4.5 * canal
