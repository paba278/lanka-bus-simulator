class_name Vehicles
## Everything else on the road: real models (tools/vehicles.py), and lorries and buses built from smooth lofted bodies. Bumpers, bonnets, mirrors, wheels and windows are
## numbered parts, so a crash can bend, crack or knock them off (see shaders/vehicle.gdshader).

const SPECS := {
	"tuk": {"L": 2.7, "W": 1.4, "H": 1.72, "top": 10.5, "share": 28, "kg": 450.0, "paint": ["tuk:b3161b", "tuk:1b7a35", "tuk:1d4fa3", "tuk:b3161b", "tuk:1b7a35", "tuk:1c1d20", "tuk:e0a90c"]},
	"hatch": {"L": 3.75, "W": 1.68, "H": 1.58, "top": 14.0, "share": 18, "kg": 980.0, "paint": ["wagonr:ececee", "wagonr:b9bdc2", "wagonr:2c3f63", "wagonr:ececee", "wagonr:7d1a22", "swift:8e1b20", "swift:ececee", "swift:1f5a8a", "swift05:9aa0a6", "swift05:b5301c", "swift05:24272c"]},
	"car": {"L": 4.3, "W": 1.72, "H": 1.46, "top": 14.5, "share": 15, "kg": 1200.0, "paint": ["prius:ececee", "prius:23262b", "prius:9aa0a6", "prius:274a78", "corolla:ececee", "corolla:8f9aa3", "corolla:5b2027", "corolla80:a8431f", "corolla80:d9d3bf", "corolla80:3d5a4a"]},
	"van": {"L": 4.65, "W": 1.76, "H": 1.96, "top": 13.5, "share": 10, "kg": 1750.0, "paint": ["hiace:f0f0ee", "hiace:c9cdd0", "hiace:e4dcc4", "hiace:35506b"]},
	"bike": {"L": 2.0, "W": 0.7, "H": 1.5, "top": 14.0, "share": 20, "kg": 230.0, "paint": ["pulsar:15181d", "pulsar:b01717", "pulsar:1c3f8f", "cb400:17307a", "cb400:9c1a1a", "dio:b01717", "dio:20242a", "dio:e8e8ea", "dio:1d5fae", "vespa:ffffff"]},
	"lorry": {"L": 7.6, "W": 2.5, "H": 3.05, "top": 11.0, "share": 5, "kg": 9000.0, "paint": ["truck:ffffff"]},
	"batta": {"L": 3.9, "W": 1.74, "H": 2.0, "top": 12.0, "share": 7, "kg": 1500.0, "paint": ["batta:ececee", "batta:1f5a8a", "batta:b3161b", "batta:2f6b45"]},
	"jeep": {"L": 4.9, "W": 1.95, "H": 1.88, "top": 14.5, "share": 4, "kg": 2500.0, "paint": ["jeep:ececee", "jeep:1c1f23", "jeep:b9bdc2"]},
	"bus": {"L": 10.6, "W": 2.5, "H": 3.2, "top": 11.5, "share": 5, "kg": 9500.0, "paint": ["0", "1", "2", "3", "4"]},
	"coaster": {"L": 7.7, "W": 2.08, "H": 2.69, "top": 12.5, "share": 4, "kg": 4300.0, "paint": ["5"]},
	"police_car": {"L": 4.4, "W": 1.75, "H": 1.62, "top": 13.0, "share": 0, "kg": 1400.0, "paint": ["prius:f2f3f4"]},
	"police_bike": {"L": 2.1, "W": 0.8, "H": 1.5, "top": 13.0, "share": 0, "kg": 290.0, "paint": ["cb400:f2f3f4"]},
}
## Wheels: [half track, height, z, radius] for each axle, front first.
const AXLES := {
	"tuk": [[0.0, 0.22, -1.08, 0.22], [0.56, 0.22, 0.86, 0.22]], "hatch": [[0.72, 0.3, -1.2, 0.3], [0.72, 0.3, 1.22, 0.3]],
	"car": [[0.74, 0.31, -1.28, 0.31], [0.74, 0.31, 1.28, 0.31]], "police_car": [[0.74, 0.31, -1.28, 0.31], [0.74, 0.31, 1.28, 0.31]],
	"van": [[0.79, 0.33, -1.42, 0.33], [0.79, 0.33, 1.38, 0.33]], "bike": [[0.0, 0.3, -0.76, 0.3], [0.0, 0.3, 0.64, 0.3]],
	"police_bike": [[0.0, 0.3, -0.76, 0.3], [0.0, 0.3, 0.64, 0.3]], "lorry": [[1.0, 0.43, -2.58, 0.43], [1.03, 0.43, 1.5, 0.43]],
	"batta": [[0.5, 0.307, -1.45, 0.307], [0.5, 0.307, 1.0, 0.307]], "jeep": [[0.8, 0.39, -1.55, 0.39], [0.8, 0.39, 1.28, 0.39]],
	"bus": [[1.03, 0.52, -4.29, 0.52], [1.0, 0.52, 1.6, 0.52]], "coaster": [[0.86, 0.4, -2.85, 0.4], [0.82, 0.4, 1.59, 0.4]],
}
enum {BODY, BUMPER, REAR_BUMPER, BONNET, MIRROR_L, MIRROR_R, EXTRA, BOOT, WHEEL_FL, WHEEL_FR, WHEEL_RL, WHEEL_RR, SCREEN, REAR_SCREEN, GLASS_L, GLASS_R}
static var _cache := {}
## The real model for a kind when the colour does not say which.
const USUAL := {"tuk": "tuk", "hatch": "wagonr", "car": "corolla", "van": "hiace", "bike": "pulsar", "batta": "batta", "jeep": "jeep", "lorry": "truck", "police_car": "prius", "police_bike": "cb400"}
## Number plates: height and place at the front, then at the back.
const PLATES := {"wagonr": [0.418, -1.8, 0.874, 1.7], "swift": [0.488, -1.94, 0.481, 1.91], "swift05": [0.39, -1.86, 0.482, 1.85], "prius": [0.5, -2.225, 0.8, 2.215], "corolla": [0.42, -2.12, 0.62, 2.1], "corolla80": [0.4, -2.08, 0.62, 2.0],
	"hiace": [0.5, -2.32, 0.62, 2.32], "batta": [0.585, -1.965, 0.62, 1.95], "jeep": [0.68, -2.47, 0.913, 2.37], "tuk": [0.0, 0.0, 0.52, 1.36], "truck": [0.72, -3.86, 0.75, 3.86]}
## Where the rider sits on each motorcycle.
const SADDLE := {"pulsar": Vector3(0, 0.36, 0.2), "cb400": Vector3(0, 0.32, 0.28), "dio": Vector3(0, 0.3, 0.3), "vespa": Vector3(0, 0.34, 0.3)}
static func which(kind: String, color: String) -> String: return color.get_slice(":", 0) if color.contains(":") else USUAL.get(kind, "")
static func saddle(kind: String, color: String) -> Vector3: return TUK_RIDER if kind == "tuk" else SADDLE.get(which(kind, color), RIDER)

## Mirrored cross section, left to right, for lofts that run from back to front; y never drops into a wheel arch.
static func section(z: float, w: float, y0: float, y1: float, arch: float, shape: Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for q in shape: o.append(Vector3(-w * q[0], maxf(arch, lerpf(y0, y1, q[1])), z))
	for i in range(shape.size() - 2, -1, -1): o.append(Vector3(w * shape[i][0], maxf(arch, lerpf(y0, y1, shape[i][1])), z))
	return o

const CAR := [[0.86, 0.0], [0.97, 0.08], [1.0, 0.24], [1.0, 0.48], [0.99, 0.6], [0.965, 0.76], [0.94, 0.88], [0.87, 0.96], [0.74, 1.0], [0.4, 1.02], [0.0, 1.03]]
const SLAB := [[0.96, 0.0], [1.0, 0.04], [1.0, 0.3], [1.0, 0.6], [1.0, 0.86], [0.97, 0.94], [0.9, 0.99], [0.45, 1.01], [0.0, 1.015]]
const LID := [[1.0, 0.0], [1.0, 0.5], [0.94, 1.0], [0.6, 1.25], [0.0, 1.35]]

static func _at(keys: Array, z: float) -> Array:
	var j := 0
	while j < keys.size() - 2 and keys[j + 1][0] < z: j += 1
	var t := clampf((z - keys[j][0]) / (keys[j + 1][0] - keys[j][0]), 0.0, 1.0)
	return [lerpf(keys[j][1], keys[j + 1][1], t), lerpf(keys[j][2], keys[j + 1][2], t), lerpf(keys[j][3], keys[j + 1][3], t)]

## Body from key stations [z, half width, bottom, top], with arches cut around the axles.
static func hull(m: MB, keys: Array, axles: Array, r: float, shape: Array, step := 0.13) -> void:
	var rings := []
	var z0: float = keys[0][0]
	var z1: float = keys[-1][0]
	var zs := []
	for k in keys: zs.append(k[0])
	var n := int((z1 - z0) / step)
	for i in n + 1: zs.append(lerpf(z0, z1, float(i) / n))
	for a in axles:
		for i in 11: zs.append(a + cos(PI * i / 10.0) * r * 1.001)
	zs.sort()
	var last := -99.0
	for i in range(zs.size() - 1, -1, -1):
		var z: float = zs[i]
		if absf(z - last) < 0.02: continue
		last = z
		var arch := 0.0
		for a in axles:
			if absf(z - a) < r: arch = maxf(arch, r * 0.86 + sqrt(r * r - (z - a) * (z - a)))
		var k := _at(keys, z)
		rings.append(section(z, k[0], k[1], k[2], arch, shape))
	m.loft(rings, true)

## Thin dark gap around a door, following the side of the body.
static func seam(m: MB, keys: Array, shape: Array, z: float, from := 1, to := 7) -> void:
	var k := _at(keys, z)
	for sd in [-1.0, 1.0]:
		for i in range(from, to):
			var P := func(j: int) -> Vector3: return Vector3(sd * (k[0] * shape[j][0] + 0.001), lerpf(k[1], k[2], shape[j][1]), z)
			m.tube(P.call(i), P.call(i + 1), 0.005, -1, 4, false)

## Glass cabin: base front/back z, roof front/back z, base and roof heights and half widths, then post positions.
static func cabin(m: MB, paint: Mats.Look, zf: float, zb: float, rf: float, rb: float, y0: float, y1: float, w0: float, w1: float, posts: Array) -> void:
	var P := func(z: float, t: float, sd: float, o := 0.0) -> Vector3: return Vector3(sd * (lerpf(w0, w1, t) + o), lerpf(y0, y1, t), z)
	# Seats and floor, seen once a window has gone.
	m.use(Mats.flat("dark", Color("121314"), 0.95))
	m.quad(P.call(zf, 0, -1), P.call(zf, 0, 1), P.call(zb, 0, 1), P.call(zb, 0, -1))
	m.use(Mats.flat("seat", Color("3a3c40"), 0.8))
	for sd in [-0.36, 0.36]: m.box(Vector3(sd, y0 + 0.16, lerpf(rf, rb, 0.3)), Vector3(0.4, 0.5, 0.12))
	m.use(Mats.dark_glass())
	m.part = SCREEN; m.sheet(P.call(zf, 0, 1), P.call(zf, 0, -1), P.call(rf, 1, -1), P.call(rf, 1, 1), 0.3)
	m.part = REAR_SCREEN; m.sheet(P.call(zb, 0, -1), P.call(zb, 0, 1), P.call(rb, 1, 1), P.call(rb, 1, -1), 0.4)
	m.part = GLASS_R; m.sheet(P.call(zb, 0, 1), P.call(zf, 0, 1), P.call(rf, 1, 1), P.call(rb, 1, 1), 0.4)
	m.part = GLASS_L; m.sheet(P.call(zf, 0, -1), P.call(zb, 0, -1), P.call(rb, 1, -1), P.call(rf, 1, -1), 0.4)
	m.part = BODY
	for sd in [-1.0, 1.0]:
		m.use(paint)
		m.tube(P.call(zf, 0, sd, -0.02), P.call(rf, 1, sd, -0.02), 0.042, 0.035, 6, false)
		m.tube(P.call(zb, 0, sd, -0.02), P.call(rb, 1, sd, -0.02), 0.07, 0.055, 6, false)
		m.use(Mats.trim())
		for q in posts: m.tube(P.call(q, 0, sd, -0.005), P.call(clampf(q, rf, rb), 1, sd, -0.005), 0.032, 0.028, 6, false)
		m.tube(P.call(zf, 0, sd, 0.004), P.call(zb, 0, sd, 0.004), 0.012, -1, 5, false)
	m.use(paint)
	var rings := []
	for i in 9:
		var t := i / 8.0
		var z := lerpf(rb + 0.07, rf - 0.07, t)
		var h := 0.05 + 0.045 * sin(PI * t)
		rings.append(section(z, w1 + 0.03 - 0.05 * pow(absf(t * 2 - 1), 4.0), y1 - 0.02, y1 + h, 0.0, [[0.98, 0.0], [1.0, 0.3], [0.93, 0.75], [0.6, 0.97], [0.0, 1.0]]))
	m.loft(rings, true)

## Lamps on both sides (or one in the middle), facing the way z points and turned outwards a little.
static func lights(m: MB, l: Mats.Look, x: float, y: float, z: float, r: float, squash := 1.0, out := 0.25) -> void:
	m.use(l)
	for sd in ([-1.0, 1.0] if x > 0.0 else [0.0]):
		var f := Vector3(sd * out, 0.06, signf(z)).normalized()
		var ax := Vector3.UP.cross(f).normalized()
		m.disc(Vector3(sd * x, y, z), ax * r, f.cross(ax) * r * squash, 14, f * r * 0.3)

## Tail lamps as upright or lying strips.
static func tails(m: MB, x: float, y: float, z: float, w: float, h: float, out := 0.3) -> void:
	m.use(Mats.lamp("tail", Color.WHITE, Mats.BRAKE, "taillamp"))
	for sd in [-1.0, 1.0]:
		var f := Vector3(sd * out, 0.0, 1.0).normalized()
		var ax := Vector3.UP.cross(f).normalized() * w / 2
		var c := Vector3(sd * x, y, z)
		var u := Vector3(0, h / 2, 0)
		m.quad(c - ax - u, c + ax - u, c + ax + u, c - ax + u)

static func blinkers(m: MB, x: float, y: float, z: float, r := 0.04) -> void:
	for sd in [-1.0, 1.0]:
		m.use(Mats.lamp("ind%d" % sd, Color("e07a10"), Mats.LEFT if sd < 0 else Mats.RIGHT))
		m.ball(Vector3(sd * x, y, z), r, 0.9, 8)

static func plate(m: MB, y: float, z: float, tex: String) -> void:
	m.use(Mats.board(tex))
	var s := signf(z)
	m.quad(Vector3(-0.25 * s, y - 0.0625, z), Vector3(0.25 * s, y - 0.0625, z), Vector3(0.25 * s, y + 0.0625, z), Vector3(-0.25 * s, y + 0.0625, z))

## Lettering, on a patch of body colour. Side -1/1 faces left/right, 2 faces back, -2 faces forward.
static func text(m: MB, tex: String, c: Vector3, w: float, h: float, side: float) -> void:
	if not Mats._c.has("text" + tex): Mats._c["text" + tex] = Mats.look(tex, 0.51, 0.22)
	m.use(Mats._c["text" + tex])
	var r := Vector3(0, 0, -side) if absf(side) < 1.5 else Vector3(signf(side), 0, 0)
	r *= w / 2.0
	var u := Vector3(0, h / 2.0, 0)
	m.sheet(c - r - u, c + r - u, c + r + u, c - r + u, 0.3)

static func _wheels(m: MB, at: Array, w: float, seg := 18, cover: Mats.Look = null) -> void:
	for a in 2:
		var q: Array = at[a]
		for sd in ([-1.0, 1.0] if q[0] > 0.0 else [0.0]):
			m.part = WHEEL_FL + a * 2 + (1 if sd > 0 else 0)
			m.wheel(Vector3(sd * q[0], q[1], q[2]), q[3], w, a == 0, seg, cover)
	m.part = BODY

static func body(kind: String, color: String) -> ArrayMesh:
	# A bus shows where it is going: "2@4" is livery 2 on route 4.
	if kind in ["bus", "coaster"] and not color.contains("@"): color += "@%d" % Route.now
	var paint_no := int(color.get_slice("@", 0))
	var key := kind + color
	if _cache.has(key): return _cache[key]
	var m := MB.new(true)
	m.floor_y = 0.05
	m.rise = 0.8
	var model := which(kind, color)
	var head := Mats.lamp("head", Color.WHITE, Mats.HEAD, "headlamp")
	var number := "plate%d" % (absi(hash(key)) % 4)
	var trim := Mats.trim()
	if model != "":
		m.graft(model, Color(color.get_slice(":", 1) if color.contains(":") else color))
		if PLATES.has(model):
			var q: Array = PLATES[model]
			if q[0]: plate(m, q[0], q[1], number)
			plate(m, q[2], q[3], number)
	match kind:
		"police_car":
			m.use(Mats.flat("pblue", Color("12337a"), 0.3))
			for sd in [-1.0, 1.0]:
				text(m, "police_clear", Vector3(sd * 0.885, 0.62, -0.02), 1.3, 0.25, sd)
			m.part = EXTRA
			m.use(trim); m.box(Vector3(0, 1.5, 0.1), Vector3(1.0, 0.05, 0.22))
			for sd in [-1.0, 1.0]:
				m.use(Mats.lamp("beacon%d" % sd, Color("2350d8"), Mats.BEACON_A if sd < 0 else Mats.BEACON_B)); m.box(Vector3(sd * 0.27, 1.57, 0.1), Vector3(0.44, 0.11, 0.2))
			m.part = BODY
		"bike", "police_bike":
			var pol := kind == "police_bike"
			if pol:
				m.use(Mats.paint(Color("f2f3f4")))
				for sd in [-0.33, 0.33]: m.box(Vector3(sd, 0.68, 0.72), Vector3(0.2, 0.34, 0.46))
				for sd in [-1.0, 1.0]: m.use(Mats.lamp("beacon%d" % sd, Color("2350d8"), Mats.BEACON_A if sd < 0 else Mats.BEACON_B)); m.ball(Vector3(sd * 0.2, 1.0, -0.62), 0.055)
			# The helmet of whoever is riding (see People.RIDER_HEAD).
			m.part = EXTRA
			helmet(m, saddle(kind, color) + People.RIDER_HEAD * RIDER_SIZE, "f2f3f4" if pol else ["b01717", "e0e0e0", "2b2b2b"][absi(hash(color)) % 3])
			m.part = BODY
		"lorry":
			Vehicles.lights(m, head, 0.8, 0.98, -3.62, 0.1); tails(m, 1.0, 0.95, 3.82, 0.2, 0.12, 0.0); blinkers(m, 1.05, 1.15, -3.6)
		"bus", "coaster":
			BusModel.shell(m, m, paint_no, Mats.dark_glass(), true, BusModel.LIVERIES[paint_no], int(color.get_slice("@", 1)))
			if not BusModel.LIVERIES[paint_no].has("real"):
				var old := [[1.03, 0.5, -2.5, 0.5], [1.0, 0.5, 3.1, 0.5]]
				_wheels(m, old, 0.34, 22, BusModel.cover(paint_no))
			BusModel.lamps_on(m, paint_no)
	_cache[key] = m.mesh()
	return _cache[key]

static func _mirror(m: MB, trim: Mats.Look, x: float, y: float, z: float, tall := 1.0) -> void:
	for sd in [-1.0, 1.0]:
		m.part = MIRROR_L if sd < 0 else MIRROR_R
		m.use(trim)
		m.ball(Vector3(sd * x, y, z), 0.1, 0.62 * tall, 8)
		m.tube(Vector3(sd * (x - 0.17), y - 0.03, z + 0.02), Vector3(sd * x, y - 0.02, z), 0.02, -1, 5, false)
	m.part = BODY

static func helmet(m: MB, at: Vector3, color: String) -> void:
	m.use(Mats.paint(Color(color))); m.ball(at, 0.142, 1.06, 16)
	m.use(Mats.dark_glass())
	var on := func(i: int, up: float) -> Vector3:
		var a := lerpf(1.15, -1.15, i / 8.0)
		return at + Vector3(-sin(a) * cos(up), sin(up) * 1.06, -cos(a) * cos(up)) * 0.147
	for i in 8:
		for j in 2: m.quad(on.call(i + 1, -0.3 + j * 0.33), on.call(i, -0.3 + j * 0.33), on.call(i, 0.03 + j * 0.33), on.call(i + 1, 0.03 + j * 0.33))

## Where riders sit: tuk-tuk and motorcycle.
const TUK_RIDER := Vector3(0, 0.17, -0.1)
const RIDER_SIZE := 0.9
const RIDER := Vector3(0, 0.36, 0.33)

## A vehicle with its rider, lamps and damage.
class Model:
	extends Node3D
	var kind := ""
	var paint := ""
	var body: MeshInstance3D
	var rider: MeshInstance3D
	var who := ""
	var siren := false
	var lamps := Vector4.ZERO
	var state := Vector4.ZERO
	var light := Vector4.ZERO
	var dents := []
	func _put(n: String, v: Vector4) -> void: body.set_instance_shader_parameter(n, v)
	func braking(on: bool) -> void: signals(1.0 if on else 0.0, lamps.y, lamps.z)
	func signals(brake: float, left: float, right: float) -> void:
		var l := Vector4(brake, left, right, 1.0 if siren else 0.0)
		if l == lamps: return
		lamps = l
		_put("lamps", l)
	func roll(by: float, steer := 0.0) -> void:
		state.x = fposmod(state.x - by, TAU)
		state.y = steer
		_put("state", state)
	func lit(v: float) -> void:
		if absf(light.x - v) < 0.02: return
		light.x = v
		_put("light", light)
		if rider: rider.set_instance_shader_parameter("look", Vector4(v, 0, 0, 0))
	func has(part: int) -> bool: return not (int(state.z) >> part) & 1
	func lose(part: int) -> void:
		state.z = float(int(state.z) | 1 << part)
		_put("state", state)
	## Window by window: cracked first, gone if hit again or hard.
	func crack(pane: int, gone := false) -> bool:
		if not has(pane): return false
		var bit := 1 << (pane - SCREEN)
		if gone or int(state.w) & bit:
			lose(pane)
			return true
		state.w = float(int(state.w) | bit)
		_put("state", state)
		return true
	## Pushes the metal in at a point of the vehicle. The four worst dents are kept.
	func dent(at: Vector3, push: Vector3, radius: float, tear := 1.0) -> void: Vehicles.dent(dents, body, at, push, radius, tear)

static func dent(dents: Array, body: GeometryInstance3D, at: Vector3, push: Vector3, radius: float, tear: float) -> void:
	var k := -1
	for i in dents.size():
		if dents[i][0].distance_to(at) < maxf(radius, dents[i][2]) * 0.45: k = i
	if k >= 0:
		# Hit in the same place again: deeper, up to a point.
		var d: Array = dents[k]
		d[0] = d[0].lerp(at, 0.4)
		d[1] = (d[1] + push * 0.6).limit_length(maxf(maxf(d[1].length(), push.length()), 0.75))
		d[2] = maxf(d[2], radius)
		d[3] = minf(1.0, maxf(d[3], tear) + 0.1)
	else:
		if dents.size() < 4:
			dents.append(null)
			k = dents.size() - 1
		else:
			k = 0
			for i in 4: if dents[i][1].length() < dents[k][1].length(): k = i
			if dents[k][1].length() > push.length(): return
		dents[k] = [at, push, radius, tear]
	var q: Array = dents[k]
	body.set_instance_shader_parameter("hit%d" % k, Vector4(q[0].x, q[0].y, q[0].z, q[2]))
	body.set_instance_shader_parameter("push%d" % k, Vector4(q[1].x, q[1].y, q[1].z, q[3]))

static func make(kind: String, color := "", crew := true) -> Model:
	var n := Model.new()
	n.kind = kind
	if color == "": color = SPECS[kind].paint[0]
	n.paint = color
	n.body = MeshInstance3D.new()
	n.body.mesh = body(kind, color)
	n.body.visibility_range_end = 450.0
	# Dented metal can move a little outside the original outline.
	n.body.extra_cull_margin = 0.5
	n.add_child(n.body)
	if kind in ["tuk", "bike", "police_bike"]:
		if crew:
			n.who = People.POLICE if kind == "police_bike" else People.RIDERS[randi() % People.RIDERS.size()]
			n.rider = MeshInstance3D.new()
			n.rider.mesh = People.still(n.who, "sit")
			n.rider.position = saddle(kind, color)
			n.rider.scale = Vector3.ONE * RIDER_SIZE
			n.rider.visibility_range_end = 160.0
			n.add_child(n.rider)
		elif kind != "tuk": n.state.z = float(1 << EXTRA)
	n._put("state", n.state)
	return n
