class_name BusModel
extends Node3D
## The player's bus: shell, full interior, driver, passengers, working doors, mirrors, wipers and lights.

const LIVERIES := [
	{"name": "SLTB Red", "body": "a51218", "stripe": "f0e2ba", "accent": "e8ad1a", "real": "tata"},
	{"name": "Private Blue", "body": "efeee9", "stripe": "1757b5", "accent": "19a0dc", "real": "tata"},
	{"name": "Night Rider", "body": "14532d", "stripe": "ece5cc", "accent": "e2571b", "real": "tata"},
	{"name": "Leyland", "body": "9c1020", "stripe": "9c1020", "accent": "9c1020", "leyland": true},
	{"name": "Highway Coach", "body": "f3f4f5", "stripe": "1757b5", "accent": "19a0dc", "real": "coach"},
	{"name": "Rosa", "body": "f1ead8", "stripe": "8c1020", "accent": "d9a520", "real": "rosa"}]
## Sizes and places of each kind of bus. In the smaller one the driver's place is the same, moved back, narrower and lower.
const FULL := {"L": 5.3, "W": 1.25, "H": 3.2, "kg": 9500.0, "base": 5.6, "axle": 3.1, "turn": 98500.0, "seats": 52, "fare": 1.0, "r": 0.5,
	"wheels": [[-1.03, -2.5, 0.28, true], [1.03, -2.5, 0.28, true], [-1.0, 3.1, 0.42, false], [1.0, 3.1, 0.42, false]],
	"eye": Vector3(0.7, 2.24, -4.2), "doors": [Vector3(-1.25, 0, -4.25), Vector3(-1.25, 0, 4.5)], "seat": Vector3(0.72, 0.95, -3.93),
	"way": [Vector3(0.42, 0.96, -3.72), Vector3(-0.28, 0.96, -3.62), Vector3(-0.56, 0.94, -4.2), Vector3(-0.93, 0.53, -4.25)],
	"step": Vector3(-1.1, 0.53, 4.6), "kerb": Vector3(-1.95, 0.0, 3.55), "rail": Vector3(-1.27, 1.82, 4.02), "leaves": [-4.8, 3.98], "shut": 2,
	"cab": Transform3D(), "ride": Vector3(-0.96, 2.2, 0.2)}
## The real buses (tools/buses.py). mir: the mirrors; wipe: foot of the wipers and how far the windscreen leans; win: inner side of the windows and how much
## higher they are; sign: half width, bottom and place of the board in the windscreen; flag: the garland above it; name: where the owner's name goes.
const TATA := {"L": 5.3, "W": 1.25, "H": 3.11, "kg": 9200.0, "base": 5.89, "axle": 1.6, "turn": 98500.0, "seats": 52, "fare": 1.0, "r": 0.525,
	"wheels": [[-1.03, -4.29, 0.28, true], [1.03, -4.29, 0.28, true], [-1.0, 1.6, 0.42, false], [1.0, 1.6, 0.42, false]],
	"eye": Vector3(0.62, 2.3, -4.12), "doors": [Vector3(-1.25, 0, -3.165), Vector3(-1.25, 0, 3.35)], "seat": Vector3(0.66, 0.95, -3.85),
	"way": [Vector3(0.38, 0.96, -3.62), Vector3(-0.28, 0.96, -3.4), Vector3(-0.56, 0.94, -3.165), Vector3(-0.93, 0.53, -3.165)],
	"step": Vector3(-1.1, 0.53, 3.45), "kerb": Vector3(-1.95, 0.0, 2.4), "rail": Vector3(-1.27, 1.82, 2.87), "leaves": [-3.70, 2.82], "wide": [1.07, 1.03], "shut": 2,
	"cab": Transform3D(Vector3(0.93, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0, 0, 0.08)), "ride": Vector3(-0.92, 2.25, 0.2),
	"rows": [-2.3, 9], "wipe": Vector3(1.9, -5.22, 0.18), "win": Vector2(1.08, 0.0), "sign": Vector3(0.72, 2.63, -5.08), "flag": Vector2(2.6, -5.02), "led": Vector2(1.235, 2.76), "name": [Vector3(0, 1.72, -5.33), Vector3(0, 2.05, 5.3)]}
const COACH := {"L": 5.27, "W": 1.26, "H": 3.35, "kg": 10800.0, "base": 4.48, "axle": 1.68, "turn": 98500.0, "seats": 50, "fare": 1.3, "r": 0.49,
	"wheels": [[-1.03, -2.8, 0.28, true], [1.03, -2.8, 0.28, true], [-1.0, 1.68, 0.42, false], [1.0, 1.68, 0.42, false]],
	"eye": Vector3(0.68, 2.2, -3.72), "doors": [Vector3(-1.25, 0, -4.25), Vector3(-1.25, 0, 3.165)], "seat": Vector3(0.72, 0.95, -3.43),
	"way": [Vector3(0.42, 0.96, -3.3), Vector3(-0.28, 0.96, -3.4), Vector3(-0.56, 0.94, -4.2), Vector3(-0.93, 0.53, -4.25)],
	"step": Vector3(-1.1, 0.53, 3.2), "kerb": Vector3(-1.95, 0.0, 2.2), "rail": Vector3(-1.27, 1.82, 2.8), "leaves": [-4.72, 2.76], "wide": [0.94, 0.81], "shut": 2,
	"cab": Transform3D(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0, 0, 0.5)), "ride": Vector3(-0.96, 2.3, 0.2),
	"rows": [-2.4, 8], "wipe": Vector3(1.36, -5.1, 0.31), "win": Vector2(1.2, 0.27), "sign": Vector3(0.7, 2.56, -4.71), "flag": Vector2(2.74, -4.7), "led": Vector2(1.268, 3.02), "name": [Vector3(0, 1.2, -5.24), Vector3(0, 1.62, 5.3)],
	"mir": [Vector3(-1.31, 2.01, -5.08), Vector3(1.31, 2.01, -5.08)], "mir_size": Vector2(0.105, 0.2)}
const ROSA := {"L": 3.88, "W": 1.04, "H": 2.69, "kg": 4300.0, "base": 4.44, "axle": 1.59, "turn": 24000.0, "seats": 26, "fare": 1.5, "r": 0.4,
	"wheels": [[-0.86, -2.85, 0.22, true], [0.86, -2.85, 0.22, true], [-0.82, 1.59, 0.34, false], [0.82, 1.59, 0.34, false]],
	"eye": Vector3(0.54, 2.02, -2.62), "doors": [Vector3(-1.04, 0, -1.785), Vector3(-1.04, 0, -1.785)], "seat": Vector3(0.556, 0.75, -2.38),
	"way": [Vector3(0.24, 0.76, -2.15), Vector3(-0.3, 0.76, -2.0), Vector3(-0.5, 0.74, -1.785), Vector3(-0.76, 0.42, -1.785)],
	"step": Vector3(-0.9, 0.42, -1.64), "kerb": Vector3(-1.75, 0.0, -0.47), "rail": Vector3(-1.07, 1.6, -2.2), "leaves": [-2.24], "wide": [0.91], "shut": 0,
	"cab": Transform3D(Vector3(0.77, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0, -0.2, 1.55)), "ride": Vector3(-0.72, 1.98, 0.5),
	"rows": [-1.35, 6], "wipe": Vector3(1.46, -3.8, 0.43), "win": Vector2(0.95, -0.42), "sign": Vector3(0.48, 2.15, -3.47), "flag": Vector2(2.44, -5.0), "led": Vector2(0.95, 2.42), "name": [Vector3(0, 1.22, -3.87), Vector3(0, 1.3, 3.87)],
	"mir": [Vector3(-1.09, 1.58, -4.05), Vector3(1.13, 1.55, -3.4)], "mir_size": Vector2(0.09, 0.15)}
static func kind(i: int) -> Dictionary: return {"tata": TATA, "coach": COACH, "rosa": ROSA}.get(LIVERIES[i].get("real", ""), FULL)
## The bus being driven.
static var K: Dictionary = FULL
static var CAPACITY := 52
static var EYE: Vector3 = FULL.eye
static var DOORS: Array = FULL.doors
static var SEAT: Vector3 = FULL.seat
static func use(i: int) -> void:
	K = kind(i)
	CAPACITY = K.seats
	EYE = K.eye
	DOORS = K.doors
	SEAT = K.seat
	BusPhysics.HALF_LENGTH = K.L
	BusPhysics.HALF_WIDTH = K.W
	BusPhysics.WHEELBASE = K.base
	BusPhysics.REAR_AXLE = K.axle
	BusPhysics.EMPTY = K.kg
	BusPhysics.TURN = K.turn
## Windows that crack or fall out, as part numbers (see Vehicles).
const SCREEN_L := 12
const SCREEN_R := 13
const REAR := 14
const LEFT := 15
const RIGHT := 19

var body := Node3D.new()
var shell_mesh: MeshInstance3D
var glass: MeshInstance3D
var door_t := 0.0
var driver: Person
var who := People.DRIVER
## Stands on the footboard; see Conductor.
var conductor: Person
var rail := Node3D.new()
var mirrors := []
var lamps := Vector4.ZERO
var state := Vector4.ZERO
var light := Vector4.ZERO
var dents := []
var _wipe := 0.0
var _leaves := []
var _wipers := []
var _steer := Node3D.new()
var _needles := []
var _seated := []
var _cab_only := []
var _livery := 0
var _beam := SpotLight3D.new()
var _cabin := OmniLight3D.new()

## Outside of the bus. Panes go to g, which may be the same builder.
static func shell(m: MB, g: MB, i: int, glass_look, closed: bool, l: Dictionary = LIVERIES[i], route := Route.now) -> void:
	var to := "" if route == 0 else "_%d" % route
	m.floor_y = 0.2
	m.rise = 1.3
	if l.has("real"):
		_real(m, g, i, closed, l, to)
		return
	var P := Mats.paint(Color(l.body))
	var S := Mats.paint(Color(l.stripe))
	var A := Mats.paint(Color(l.accent))
	var T := Mats.trim()
	var ley: bool = l.has("leyland")
	const CUT := 0.32
	var panel := func(x: float, z0: float, z1: float, y0 := 0.42) -> void:
		var c := (z0 + z1) / 2.0
		var w := z1 - z0
		m.use(P); m.box(Vector3(x, (y0 + 1.12) / 2.0, c), Vector3(0.06, 1.12 - y0, w), 1.0, CUT); m.box(Vector3(x, 1.525, c), Vector3(0.06, 0.35, w), 1.0, CUT)
		m.use(S); m.box(Vector3(x, 1.2, c), Vector3(0.068, 0.16, w), 1.0, CUT)
		m.use(A); m.box(Vector3(x, 1.315, c), Vector3(0.068, 0.07, w), 1.0, CUT)
		m.use(Mats.chrome()); m.box(Vector3(x * 1.027, 1.11, c), Vector3(0.012, 0.018, w), 1.0, CUT); m.box(Vector3(x * 1.027, 1.69, c), Vector3(0.012, 0.018, w), 1.0, CUT)
	for x in [-1.22, 1.22]:
		var z := -3.7 if x < 0 and not closed else -5.12
		var end := 3.95 if x < 0 and not closed else 5.12
		for cut in [[-3.12, -1.88], [2.48, 3.72]]:
			panel.call(x, z, cut[0])
			# Rounded wheel arch.
			var c: float = (cut[0] + cut[1]) / 2.0
			m.use(P)
			for k in 10:
				var a0 := PI * k / 10.0
				var a1 := PI * (k + 1) / 10.0
				var p0 := Vector3(x + signf(x) * 0.031, 0.5 + sin(a0) * 0.6, c - cos(a0) * 0.62)
				var p1 := Vector3(x + signf(x) * 0.031, 0.5 + sin(a1) * 0.6, c - cos(a1) * 0.62)
				var q0 := Vector3(p0.x, 1.12, p0.z)
				var q1 := Vector3(p1.x, 1.12, p1.z)
				if x < 0: m.quad(p0, p1, q1, q0)
				else: m.quad(p1, p0, q0, q1)
			m.use(T)
			var arch := []
			for k in 13: arch.append(m.circle(Vector3(x * 1.02, 0.5 + sin(PI * k / 12.0) * 0.6, c - cos(PI * k / 12.0) * 0.62), 0.024, Vector3.RIGHT, Vector3(0, sin(PI * k / 12.0), -cos(PI * k / 12.0)), 6))
			m.loft(arch, false)
			m.box(Vector3(x * 0.55, 0.75, c), Vector3(0.9, 0.7, 0.05))
			m.use(P); m.box(Vector3(x, 1.525, c), Vector3(0.06, 0.35, 1.24), 1.0, CUT)
			m.use(S); m.box(Vector3(x, 1.2, c), Vector3(0.068, 0.16, 1.24), 1.0, CUT)
			m.use(A); m.box(Vector3(x, 1.315, c), Vector3(0.068, 0.07, 1.24), 1.0, CUT)
			z = cut[1]
		panel.call(x, z, end)
		if x < 0 and not closed: panel.call(x, -5.12, -4.8); panel.call(x, 5.05, 5.12)
	for x in [-1.21, 1.21]:
		m.use(P)
		var zz := -3.65
		while zz < 3.96:
			m.box(Vector3(x, 2.2, zz), Vector3(0.07, 1.02, 0.09), 1.0, CUT); zz += 1.27
		for z in ([-4.8, 5.05] if x < 0 else [5.0]): m.box(Vector3(x, 2.2, z), Vector3(0.07, 1.02, 0.09), 1.0, CUT)
		m.use(S); m.box(Vector3(x, 2.78, 0), Vector3(0.075, 0.2, 10.24), 1.0, CUT)
		m.use(T)
		for z in range(-3, 4): m.box(Vector3(x * 1.012, 2.24, z * 1.27 + 0.2), Vector3(0.02, 0.9, 0.03))
	# Corner posts and rounded roof.
	m.use(P)
	for x in [-1.0, 1.0]:
		for z in [-5.12, 5.12]:
			var post := []
			for k in 9: post.append(m.circle(Vector3(x * 1.175, 0.42 + k * 0.305, z), 0.07, Vector3.RIGHT, Vector3.FORWARD, 12))
			m.loft(post, true)
	var rings := []
	for k in 25:
		var t := k / 24.0
		var e := pow(absf(2 * t - 1), 8.0)
		rings.append(Vehicles.section(lerpf(5.25, -5.25, t), 1.25 - 0.06 * e, 2.86, 3.2 - 0.17 * e, 0.0, [[0.98, 0.0], [1.0, 0.15], [0.985, 0.42], [0.92, 0.7], [0.78, 0.88], [0.45, 0.98], [0.0, 1.0]]))
	m.loft(rings, true)
	if ley: _leyland(m, P, closed)
	m.use(P)
	# Front.
	m.box(Vector3(0, 0.94, -5.2), Vector3(2.26, 0.92, 0.07), 1.0, 0.2); m.box(Vector3(0, 2.8, -5.18), Vector3(2.3, 0.3, 0.1), 1.0, CUT)
	m.use(S); m.box(Vector3(0, 1.36, -5.205), Vector3(2.28, 0.12, 0.075), 1.0, 0.2)
	m.use(Mats.chrome())
	if not ley:
		m.part = Vehicles.BUMPER
		var ring := []
		for k in 17:
			var t := k / 16.0 * 2.0 - 1.0
			ring.append(m.circle(Vector3(t * 1.24, 0.5, -5.36 + pow(absf(t), 5.0) * 0.18), 0.11, Vector3.FORWARD, Vector3.UP, 10))
		m.loft(ring, true)
		m.use(Mats.board("plate_f")); m.quad(Vector3(0.28, 0.43, -5.475), Vector3(-0.28, 0.43, -5.475), Vector3(-0.28, 0.57, -5.475), Vector3(0.28, 0.57, -5.475))
	m.part = Vehicles.EXTRA
	if not ley: m.use(T); m.box(Vector3(0, 0.95, -5.225), Vector3(1.18, 0.46, 0.04), 1.0, 0.2)
	m.use(Mats.chrome()); if not ley: for k in 6: m.box(Vector3(0, 0.76 + k * 0.075, -5.25), Vector3(1.14, 0.022, 0.03), 1.0, 0.2)
	m.part = 0
	if not ley: for x in [-0.86, 0.86]: m.loft([m.circle(Vector3(x, 0.9, -5.22), 0.2, Vector3.LEFT, Vector3.UP, 20), m.circle(Vector3(x, 0.9, -5.27), 0.185, Vector3.LEFT, Vector3.UP, 20)], true)
	m.use(T); m.box(Vector3(0, 2.03, -5.17), Vector3(0.05, 1.25, 0.06), 1.0, CUT); m.box(Vector3(0, 1.4, -5.19), Vector3(2.2, 0.05, 0.05), 1.0, 0.2)
	# Back with roof ladder.
	m.use(P); m.box(Vector3(0, 1.08, 5.2), Vector3(2.26, 1.35, 0.07), 1.0, 0.25); m.box(Vector3(0, 2.78, 5.18), Vector3(2.3, 0.34, 0.08), 1.0, CUT)
	m.use(S); m.box(Vector3(0, 1.2, 5.205), Vector3(2.27, 0.16, 0.075), 1.0, 0.25)
	m.use(T)
	m.part = Vehicles.REAR_BUMPER; m.box(Vector3(0, 0.5, 5.28), Vector3(2.4, 0.22, 0.12), 1.0, 0.25); m.part = 0
	m.box(Vector3(0, 0.42, 0), Vector3(2.0, 0.25, 9.6))
	m.use(Mats.chrome())
	for x in [0.65, 1.0]: m.tube(Vector3(x, 0.8, 5.36), Vector3(x, 3.1, 5.36), 0.02)
	for k in 6: m.tube(Vector3(0.65, 1.0 + k * 0.38, 5.36), Vector3(1.0, 1.0 + k * 0.38, 5.36), 0.014)
	for x in [-0.95, 0.95]: m.tube(Vector3(x, 3.25, -3.0), Vector3(x, 3.25, 4.6), 0.018)
	for k in 6:
		m.tube(Vector3(-0.95, 3.25, -3.0 + k * 1.52), Vector3(0.95, 3.25, -3.0 + k * 1.52), 0.014)
		for x in [-0.95, 0.95]: m.tube(Vector3(x, 3.05, -3.0 + k * 1.52), Vector3(x, 3.25, -3.0 + k * 1.52), 0.014)
	# Glass, in panes.
	g.use(glass_look)
	g.part = SCREEN_L; g.sheet(Vector3(-0.02, 1.42, -5.18), Vector3(-1.13, 1.42, -5.18), Vector3(-1.12, 2.66, -5.13), Vector3(-0.02, 2.66, -5.13), 0.3)
	g.part = SCREEN_R; g.sheet(Vector3(1.13, 1.42, -5.18), Vector3(0.02, 1.42, -5.18), Vector3(0.02, 2.66, -5.13), Vector3(1.12, 2.66, -5.13), 0.3)
	g.part = REAR; g.quad(Vector3(-1.12, 1.76, 5.18), Vector3(1.12, 1.76, 5.18), Vector3(1.12, 2.62, 5.18), Vector3(-1.12, 2.62, 5.18))
	var f := -5.1 if closed else -3.68
	var r := 5.1 if closed else 3.93
	for k in 4:
		g.part = LEFT + k
		g.quad(Vector3(-1.215, 1.71, lerpf(f, r, k / 4.0)), Vector3(-1.215, 1.71, lerpf(f, r, (k + 1) / 4.0)), Vector3(-1.215, 2.69, lerpf(f, r, (k + 1) / 4.0)), Vector3(-1.215, 2.69, lerpf(f, r, k / 4.0)))
	for k in 5:
		g.part = RIGHT + k
		var a := lerpf(-5.1, 5.1, k / 5.0)
		var b := lerpf(-5.1, 5.1, (k + 1) / 5.0)
		g.quad(Vector3(1.215, 1.71, b), Vector3(1.215, 1.71, a), Vector3(1.215, 2.69, a), Vector3(1.215, 2.69, b))
	g.part = 0
	# Lettering.
	m.use(Mats.board("dest_front" + to, Mats.BOARD)); m.quad(Vector3(0.9, 2.66, -5.24), Vector3(-0.9, 2.66, -5.24), Vector3(-0.9, 2.95, -5.24), Vector3(0.9, 2.95, -5.24))
	m.use(Mats.board("dest_rear" + to, Mats.BOARD)); m.quad(Vector3(-0.75, 2.66, 5.225), Vector3(0.75, 2.66, 5.225), Vector3(0.75, 2.92, 5.225), Vector3(-0.75, 2.92, 5.225))
	if not ley: for sd in [-1.0, 1.0]: Vehicles.text(m, "side%d" % i, Vector3(sd * 1.256, 0.79, 0.3), 2.9, 0.46, sd)
	Vehicles.text(m, "wish%d" % i, Vector3(-0.25, 1.52, 5.24), 1.7, 0.3, 2)
	m.use(Mats.board("plate_r")); m.quad(Vector3(-0.25, 0.66, 5.24), Vector3(0.25, 0.66, 5.24), Vector3(0.25, 0.785, 5.24), Vector3(-0.25, 0.785, 5.24))
	_mirror_arms(m, ley)

## Mirror arms and backs.
static func _mirror_arms(m: MB, ley: bool) -> void:
	var T := Mats.trim()
	var w := 1.18 if ley else 1.09
	var y := 2.62
	var z := -5.15 if ley else -5.05
	for sd in [-1.0, 1.0]:
		var at := _mirror_at(sd, FULL)
		m.part = Vehicles.MIRROR_L if sd < 0 else Vehicles.MIRROR_R
		m.use(Mats.chrome() if ley else T); m.box(at + Vector3(0, 0, -0.035), Vector3(0.3, 0.5, 0.05))
		if ley: m.use(T); m.box(at + Vector3(0, 0, -0.058), Vector3(0.24, 0.44, 0.012)); m.use(Mats.chrome())
		m.tube(Vector3(sd * w, y, z), Vector3(at.x, y, at.z - 0.04), 0.016); m.tube(Vector3(at.x, y, at.z - 0.04), Vector3(at.x, y - 0.22, at.z - 0.04), 0.016)
	m.part = 0

## A real bus, with its signs and number plates.
static func _real(m: MB, g: MB, i: int, closed: bool, l: Dictionary, to: String) -> void:
	var k := kind(i)
	var tata: bool = l.real == "tata"
	m.graft(l.real if closed else l.real + "_o", Color(l.body), Color(l.stripe), Color(l.stripe if tata else l.accent))
	if not closed: g.graft(l.real + "_g", Color.WHITE)
	# The board leans with the windscreen.
	var q: Vector3 = k.sign
	var lean: float = tan(k.wipe.z)
	var h := q.x * 0.29
	m.use(Mats.board("dest_front" + to, Mats.BOARD)); m.quad(Vector3(q.x, q.y, q.z), Vector3(-q.x, q.y, q.z), Vector3(-q.x, q.y + h, q.z + h * lean), Vector3(q.x, q.y + h, q.z + h * lean))
	m.use(Mats.trim()); m.quad(Vector3(-q.x, q.y, q.z + 0.02), Vector3(q.x, q.y, q.z + 0.02), Vector3(q.x, q.y + h, q.z + h * lean + 0.02), Vector3(-q.x, q.y + h, q.z + h * lean + 0.02))
	match l.real:
		"tata":
			_sign(m, "dest_rear" + to, Vector3(0.1, 2.5, 5.31), 0.62, 0.2, 1.0)
			_sign(m, "plate_f", Vector3(0, 0.8, -5.44), 0.28, 0.14, -1.0)
			_sign(m, "plate_r", Vector3(0.0, 1.1, 5.345), 0.25, 0.125, 1.0)
			_sign(m, "wish%d" % i, Vector3(0.1, 1.5, 5.33), 0.6, 0.23, 1.0)
			for sd in [-1.0, 1.0]: _lettering(m, "side%d" % i, Vector3(sd * 1.262, 1.18, -0.75), 2.9, 0.46, sd)
			m.use(Mats.trim()); for sd in [-1.0, 1.0]: m.box(Vector3(sd * 0.96, 1.15, 5.31), Vector3(0.36, 0.4, 0.05))
			Vehicles.tails(m, 0.96, 1.2, 5.34, 0.24, 0.26, 0.0)
			Vehicles.blinkers(m, 0.96, 0.99, 5.345, 0.05)
			_mirror_arms(m, false)
		"coach":
			_sign(m, "dest_rear" + to, Vector3(0, 2.6, 5.29), 0.62, 0.2, 1.0)
			_sign(m, "plate_f", Vector3(0, 0.47, -5.3), 0.28, 0.14, -1.0)
			_sign(m, "plate_r", Vector3(0, 0.95, 5.31), 0.25, 0.125, 1.0)
			for sd in [-1.0, 1.0]: _lettering(m, "yut_side", Vector3(sd * 1.268, 1.56, -1.35), 2.7, 0.42, sd)
		"rosa":
			_sign(m, "dest_rear" + to, Vector3(0, 2.03, 3.8), 0.5, 0.16, 1.0)
			_sign(m, "plate_f", Vector3(0, 0.43, -3.93), 0.28, 0.14, -1.0)
			_sign(m, "plate_r", Vector3(0, 0.8, 3.9), 0.25, 0.125, 1.0)
			for sd in [-1.0, 1.0]: _lettering(m, "coa_side", Vector3(sd * 1.045, 1.1, 0.35), 2.2, 0.34, sd)

## Lettering that shines like the paint round it.
static func _lettering(m: MB, picture: String, at: Vector3, wide: float, tall: float, sd: float) -> void:
	var k := "gloss_" + picture
	if not Mats._c.has(k): Mats._c[k] = Mats.look(picture, 0.5, 0.22)
	m.use(Mats._c[k])
	var z := wide / 2.0 * sd
	# As much in the shade as the panel it is painted on.
	var was := m.ao
	m.ao = 0.5 if picture.begins_with("side") else 0.8
	m.quad(at + Vector3(0, -tall / 2.0, z), at + Vector3(0, -tall / 2.0, -z), at + Vector3(0, tall / 2.0, -z), at + Vector3(0, tall / 2.0, z))
	m.ao = was

## A picture facing forwards (way -1) or back (1): its middle, half its width, and its height.
static func _sign(m: MB, picture: String, at: Vector3, half: float, tall: float, way: float) -> void:
	m.use(Mats.board(picture, Mats.BOARD if picture.begins_with("dest") else Mats.DULL))
	var x := half * way
	m.quad(at + Vector3(-x, -tall / 2.0, 0), at + Vector3(x, -tall / 2.0, 0), at + Vector3(x, tall / 2.0, 0), at + Vector3(-x, tall / 2.0, 0))

## Glossy paintwork from the photo of the real bus.
static func _art(n: String) -> Mats.Look:
	if not Mats._c.has(n): Mats._c[n] = Mats.look(n, 0.62, 0.0)
	return Mats._c[n]
static func cover(i: int) -> Mats.Look: return _art("ley_rim") if LIVERIES[i].has("leyland") else null

## The dressed-up Ashok Leyland: painted sides, slatted front, deep bumper, lit roof sign and plenty of chrome.
static func _leyland(m: MB, paint: Mats.Look, closed: bool) -> void:
	var chrome := Mats.chrome()
	var red := Mats.lamp("redlamp", Color("d0121c"), Mats.HEAD)
	# Sides, cut round the wheel arches. The picture runs from the back of the bus to the front, 200 dots to the metre.
	for sd in [-1.0, 1.0]:
		for run in ([[-5.12, 5.12]] if sd > 0 or closed else [[-5.12, -4.8], [-3.7, 3.95], [5.05, 5.12]]):
			var cuts := [run[0], run[1], 0.0 if sd > 0 else 0.49]
			for c in [-2.5, 3.1]: for k in 13: cuts.append(c - cos(PI * k / 12.0) * 0.62)
			for k in 33: cuts.append(-5.12 + k * 0.32)
			cuts = cuts.filter(func(z): return z >= run[0] and z <= run[1])
			cuts.sort()
			for k in cuts.size() - 1:
				if cuts[k + 1] - cuts[k] > 0.004: _strip(m, sd, cuts[k], cuts[k + 1])
			m.use(chrome)
			if run[1] - run[0] > 1.0:
				m.box(Vector3(sd * 1.262, 1.19, (run[0] + run[1]) / 2.0), Vector3(0.022, 0.035, run[1] - run[0]), 1.0, 0.4)
				for y in [1.9, 2.08]: m.tube(Vector3(sd * 1.262, y, maxf(run[0], -3.6)), Vector3(sd * 1.262, y, run[1] - 0.1), 0.011, -1, 5, false)
		m.use(red)
		for k in 14: m.ball(Vector3(sd * 1.262, 2.8, -4.9 + k * 0.75), 0.022, 1.0, 6)
	# Front.
	m.use(_art("ley_front")); m.sheet(Vector3(1.2, 0.36, -5.246), Vector3(-1.2, 0.36, -5.246), Vector3(-1.2, 1.44, -5.246), Vector3(1.2, 1.44, -5.246), 0.2)
	m.use(chrome)
	for q in [[0.43, 1.006, 0.456, 0.774], [-1.135, -0.61, 0.456, 0.754]]:
		var c := Vector3((q[0] + q[1]) / 2.0, (q[2] + q[3]) / 2.0, -5.262)
		for y in [q[2], q[3]]: m.box(Vector3(c.x, y, c.z), Vector3(q[1] - q[0] + 0.03, 0.035, 0.05))
		for x in [q[0], q[1]]: m.box(Vector3(x, c.y, c.z), Vector3(0.03, q[3] - q[2], 0.05))
	m.box(Vector3(0, 1.452, -5.25), Vector3(2.36, 0.025, 0.03), 1.0, 0.3)
	# Windscreen frame and the sticker along its top.
	m.use(Mats.flat("leyframe", Color("d48a1c"), 0.4))
	for x in [-1.155, 1.155]: m.box(Vector3(x, 2.05, -5.2), Vector3(0.07, 1.2, 0.05), 1.0, 0.4)
	m.use(_art("ley_band")); m.quad(Vector3(1.11, 2.49, -5.155), Vector3(-1.11, 2.49, -5.155), Vector3(-1.11, 2.66, -5.155), Vector3(1.11, 2.66, -5.155))
	# Deep bumper that sweeps back at the ends.
	m.part = Vehicles.BUMPER
	var at := func(t: float, y: float, back: float) -> Vector3: return Vector3(1.25 * (1.0 - 2.0 * t), y, -5.43 + pow(absf(2.0 * t - 1.0), 5.0) * 0.12 + back)
	for k in 12:
		var a := k / 12.0
		var b := (k + 1) / 12.0
		m.use(_art("ley_bumper")); m.quad(at.call(a, 0.13, 0.05), at.call(b, 0.13, 0.05), at.call(b, 0.45, 0.0), at.call(a, 0.45, 0.0), Rect2(a, 0, b - a, 1))
		m.use(paint); m.quad(at.call(a, 0.45, 0.0), at.call(b, 0.45, 0.0), at.call(b, 0.45, 0.2), at.call(a, 0.45, 0.2))
	for sd in [-1.0, 1.0]:
		var p: Array = [Vector3(sd * 1.25, 0.13, -5.26), Vector3(sd * 1.25, 0.45, -5.31), Vector3(sd * 1.25, 0.45, -4.95), Vector3(sd * 1.25, 0.13, -4.95)]
		if sd > 0: m.quad(p[0], p[3], p[2], p[1])
		else: m.quad(p[3], p[0], p[1], p[2])
	m.use(Mats.board("plate_f")); m.quad(Vector3(0.12, 0.14, -5.445), Vector3(-0.32, 0.14, -5.445), Vector3(-0.32, 0.25, -5.455), Vector3(0.12, 0.25, -5.455))
	m.part = 0
	# Roof sign with its arched top, joined back to the roof, and a row of red lamps.
	var top := func(u: float) -> float: return 0.02 + (0.5 * pow((0.22 - u) / 0.22, 1.6) if u < 0.22 else (0.5 * pow((u - 0.76) / 0.24, 1.8) if u > 0.76 else 0.0))
	var edge := func(u: float) -> Vector3: return Vector3(1.22 * (1.0 - 2.0 * u), 3.38 - 0.42 * float(top.call(u)), -5.27)
	for k in 24:
		var a := k / 24.0
		var b := (k + 1) / 24.0
		var p: Vector3 = edge.call(a)
		var q: Vector3 = edge.call(b)
		m.use(_art("ley_top"))
		var n := m.b.p.size()
		for v in [[Vector3(p.x, 2.96, p.z), a, 1.0], [Vector3(q.x, 2.96, q.z), b, 1.0], [q, b, top.call(b)], [p, a, top.call(a)]]: m.vert(v[0], Vector3(0, 0.05, -1), Vector3.LEFT, Vector2(v[1], v[2]))
		m.b.i.append_array(PackedInt32Array([n, n + 2, n + 1, n, n + 3, n + 2]))
		m.use(paint)
		var pb := Vector3(p.x * 0.96, 2.95 + 0.25 * (1.0 - pow(absf(1.0 - 2.0 * a), 4.0)), -2.6)
		var qb := Vector3(q.x * 0.96, 2.95 + 0.25 * (1.0 - pow(absf(1.0 - 2.0 * b), 4.0)), -2.6)
		m.quad(p, q, qb, pb)
	for sd in [-1.0, 1.0]:
		var p: Array = [Vector3(sd * 1.22, 2.9, -5.27), edge.call(0.0 if sd > 0 else 1.0), Vector3(sd * 1.171, 2.95, -2.6), Vector3(sd * 1.171, 2.9, -2.6)]
		m.use(paint)
		if sd > 0: m.quad(p[3], p[0], p[1], p[2])
		else: m.quad(p[0], p[3], p[2], p[1])
	m.use(chrome); m.box(Vector3(0, 2.965, -5.29), Vector3(2.46, 0.045, 0.06), 1.0, 0.3); m.box(Vector3(0, 2.65, -5.25), Vector3(2.3, 0.022, 0.03), 1.0, 0.3)
	m.use(red)
	for k in 9: m.ball(Vector3(edge.call(0.1 + k * 0.1)) + Vector3(0, 0.02, 0.06), 0.042, 1.1, 8)

## One upright strip of the painted side between z0 and z1.
static func _strip(m: MB, sd: float, z0: float, z1: float) -> void:
	var mid := (z0 + z1) / 2.0
	var dots := func(z: float) -> float: return (5.12 - z) * 200.0 if sd > 0 else clampf(550.0 + (z + 1.88) * 200.0, 2.0, 2046.0)
	var fore: bool = dots.call(mid) > 1024.0
	m.use(_art("ley_side_f" if fore else "ley_side_r"))
	var n := m.b.p.size()
	for z in [z0, z1]:
		var low := 0.42
		for c in [-2.5, 3.1]:
			if absf(mid - c) < 0.62: low = 0.5 + 0.6 * sqrt(maxf(0.0, 1.0 - pow((z - c) / 0.62, 2.0)))
		for j in 5:
			var y := lerpf(low, 1.7, j / 4.0)
			m.vert(Vector3(sd * 1.2575, y, z), Vector3(sd, 0, 0), Vector3(0, 0, -sd), Vector2(clampf(dots.call(z) / 1024.0 - (1.0 if fore else 0.0), 0.001, 0.999), (1.7 - y) / 1.28))
	for j in 4:
		var a := n + j
		var b := n + j + 5
		if sd > 0: m.b.i.append_array(PackedInt32Array([a, b + 1, a + 1, a, b, b + 1]))
		else: m.b.i.append_array(PackedInt32Array([a, a + 1, b + 1, a, b + 1, b]))

static func _mirror_at(sd: float, k: Dictionary = K) -> Vector3:
	if k.has("mir"): return k.mir[0 if sd < 0 else 1]
	return Vector3(-1.45, 2.25, -6.0) if sd < 0 else Vector3(1.8, 2.2, -5.75)

static func lamps_on(m: MB, i: int) -> void:
	var ley: bool = LIVERIES[i].has("leyland")
	var head := Mats.lamp("head", Color.WHITE, Mats.HEAD, "headlamp")
	if LIVERIES[i].has("real"): return
	if ley:
		m.use(head)
		for x in [0.852, 0.624, -0.734, -0.965]: m.disc(Vector3(x, 0.61, -5.254), Vector3.LEFT * 0.095, Vector3.UP * 0.095, 16, Vector3(0, 0, -0.025))
		m.use(_art("ley_side_f")); m.quad(Vector3(-0.85, 0.87, 5.243), Vector3(0.85, 0.87, 5.243), Vector3(0.85, 1.28, 5.243), Vector3(-0.85, 1.28, 5.243), Rect2(0.025, 0.09, 0.51, 0.285))
	else: Vehicles.lights(m, head, 0.86, 0.9, -5.272, 0.15, 1.0, 0.0)
	Vehicles.tails(m, 1.02, 1.08, 5.245, 0.15, 0.5, 0.0)
	Vehicles.blinkers(m, 1.17 if ley else 1.1, 0.66 if ley else 0.72, -5.24, 0.07); Vehicles.blinkers(m, 1.02, 0.7, 5.25, 0.07); Vehicles.blinkers(m, 1.26, 1.55, -3.4, 0.05)

func build(livery: int) -> void:
	use(livery)
	rotation_order = EULER_ORDER_YXZ
	_livery = livery
	add_child(body)
	var m := MB.new(true)
	var g := MB.new(true, Mats.shared("glass"))
	var look := Garage.colours(livery, LIVERIES[livery])
	shell(m, g, livery, Mats.shared("glass"), false, look)
	lamps_on(m, livery)
	if not LIVERIES[livery].has("real"): for q in K.wheels:
		m.part = Vehicles.WHEEL_FL + (0 if q[3] else 2) + (1 if q[0] > 0 else 0)
		m.wheel(Vector3(q[0], K.r, q[1]), K.r, q[2], q[3], 26, Mats.flat("spin", Color("f2f4f6"), 0.08, 0.95) if Garage.level(livery, "rims") else cover(livery))
	m.part = 0
	_extras(m, livery)
	_interior(m)
	shell_mesh = m.node(body)
	shell_mesh.lod_bias = 6.0    # always near the camera
	shell_mesh.extra_cull_margin = 0.6
	glass = g.node(body, false)
	glass.lod_bias = 6.0
	_cab()
	_doors(look)
	_mirrors()
	_lights()
	_passengers()
	conductor = Person.new()
	body.add_child(conductor)
	conductor.setup(People.CONDUCTOR, K.step, 0.0)
	conductor.scale = Vector3.ONE
	conductor.role = "conductor"
	conductor.transform = Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.UP, 0.75), K.step)
	conductor.play("idle", 0.0)
	rail.position = K.rail
	body.add_child(rail)
	conductor.pose_arms().grip = rail
	conductor.pose_arms().pose = "ride"
	driver = Person.new()
	body.add_child(driver)
	driver.setup(who, SEAT, 0.0)
	driver.scale = Vector3.ONE
	sit()
	_all("state", state)

## What was bought in the garage.
func _extras(m: MB, livery: int) -> void:
	var has := func(p: String) -> bool: return Garage.level(livery, p) > 0
	if has.call("bull"):
		m.use(Mats.chrome())
		m.part = Vehicles.BUMPER
		m.xf = Transform3D(Basis.from_scale(Vector3(K.W / 1.25, 1, 1)), Vector3(0, 0, 5.3 - K.L))
		for y in [0.62, 0.86, 1.1]: m.tube(Vector3(-1.05 if y < 1.0 else -0.62, y, -5.62), Vector3(1.05 if y < 1.0 else 0.62, y, -5.62), 0.04)
		for x in [-1.05, -0.55, 0.55, 1.05]:
			m.tube(Vector3(x, 0.4, -5.6), Vector3(x if absf(x) > 1.0 else x * 1.1, 0.88 if absf(x) > 1.0 else 1.14, -5.62), 0.04)
			m.tube(Vector3(x, 0.5, -5.3), Vector3(x, 0.55, -5.62), 0.035)
		m.xf = Transform3D()
		m.part = 0
	if has.call("rims"):
		m.use(Mats.chrome())
		for q in K.wheels: m.tube(Vector3(signf(q[0]) * (K.W - 0.07), K.r, q[1]), Vector3(signf(q[0]) * (K.W + 0.06), K.r, q[1]), 0.05, 0.01, 10)
	if has.call("led"):
		var c := [Mats.lamp("led0", Color("ff2a4a"), Mats.HEAD), Mats.lamp("led1", Color("2ad4ff"), Mats.HEAD), Mats.lamp("led2", Color("ffe14a"), Mats.HEAD), Mats.lamp("led3", Color("5aff6a"), Mats.HEAD)]
		var strip: Vector2 = K.get("led", Vector2(K.W + 0.012, K.H - 0.3))
		for x in [-1.0, 1.0]: for k in int((K.L * 2.0 - 0.5) / 0.204): m.use(c[(k / 2) % 4]).box(Vector3(x * strip.x, strip.y, -K.L + 0.3 + k * 0.204), Vector3(0.018, 0.035, 0.14))
		for k in 11: m.use(c[k % 4]).box(Vector3((-1.05 + k * 0.21) * K.W / 1.25 * 0.8, K.sign.y - 0.05 if K.has("sign") else K.H - 0.215, K.sign.z - 0.02 if K.has("sign") else -K.L + 0.04), Vector3(0.15, 0.035, 0.018))
	if has.call("curtains"):
		var cloth := Mats.flat("curtain", Color("a3203a"), 0.9)
		var gold := Mats.flat("fringe", Color("e0b040"), 0.7)
		var win: Vector2 = K.get("win", Vector2(K.W - 0.08, 0.0))
		var low := -win.y
		for x in [-win.x, win.x]:
			for k in 6:
				var z := (-3.55 if K.L > 5.0 else -1.2) + k * 1.27
				if z > K.L - 1.7 or x < 0 and K.leaves.any(func(d): return z > d - 1.2 and z < d + 1.05): continue
				# Gathered at one side of each window, with a pelmet above.
				for n in 5: m.use(cloth).tube(Vector3(x, 1.75 - low, z + 0.1 + n * 0.055), Vector3(x, 2.66 - low, z + 0.1 + n * 0.07), 0.034, 0.034, 6)
				m.use(cloth).box(Vector3(x, 2.6 - low, z + 0.6), Vector3(0.03, 0.16, 1.16))
				m.use(gold).box(Vector3(x, 2.51 - low, z + 0.6), Vector3(0.034, 0.025, 1.16))
	var own := str(Garage.mods(livery).get("name_text", ""))
	if has.call("name") and own != "":
		for back in [false, true]:
			var l := Label3D.new()
			l.text = own
			l.font = load("res://assets/font/NotoSansSinhala.ttf")
			l.font_size = 72
			l.outline_size = 18
			l.modulate = Color("ffd21e")
			l.outline_modulate = Color("5a0a10")
			l.pixel_size = minf(0.0024, 1.9 / maxf(1.0, l.font.get_string_size(own, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x))
			l.position = Vector3(0, 1.9, 5.21) if back else Vector3(0, 1.56, -5.23)
			if K.has("name"): l.position = K.name[1 if back else 0]
			l.rotation.y = 0.0 if back else PI
			l.double_sided = false
			body.add_child(l)

## Puts the driver back at the wheel.
func sit() -> void:
	driver.target = null
	driver.idle = "sit"
	driver.play("sit", 0.0)
	driver.position = SEAT
	driver.rotation = Vector3.ZERO
	driver.pose_arms().wheel = _steer
func stand() -> void:
	driver.idle = "idle"
	driver.pose_arms().wheel = null

func _all(n: String, v: Vector4) -> void:
	shell_mesh.set_instance_shader_parameter(n, v)
	if n == "state": glass.set_instance_shader_parameter(n, v)

func has(part: int) -> bool: return not (int(state.z) >> part) & 1
func lose(part: int) -> void:
	state.z = float(int(state.z) | 1 << part)
	_all("state", state)
	for q in mirrors: if part == (Vehicles.MIRROR_L if q[3] < 0 else Vehicles.MIRROR_R): q[4].hide()
func crack(pane: int, at := Vector3.ZERO, size := 0.8, gone := false) -> bool:
	if not has(pane): return false
	var bit := 1 << (pane - SCREEN_L)
	if gone or (int(state.w) & bit and size > 0.9):
		lose(pane)
		return true
	state.w = float(int(state.w) | bit)
	_all("state", state)
	glass.set_instance_shader_parameter("burst", Vector4(at.x, at.y, at.z, size))
	return true
func dent(at: Vector3, push: Vector3, radius: float, tear := 1.0) -> void: Vehicles.dent(dents, shell_mesh, at, push, radius, tear)

func seats() -> Array:
	var o := []
	var small: bool = K.L < 5.0
	var rows: Array = K.get("rows", [-2.75, 9])
	var gap := 0.7 if small else 0.76
	for r in rows[1]:
		var z: float = rows[0] + r * gap
		# Nobody sits in a doorway.
		var door: bool = K.leaves.any(func(d): return z > d - 0.3 and z < d + K.get("wide", [1.07])[0] + 0.3)
		for x in ([-0.74, 0.34, 0.76] if small else [-0.96, -0.52, 0.52, 0.96]):
			if not (door and x < 0): o.append(Vector3(x, -0.2 if small else 0.0, z))
	var back: float = K.L - (0.62 if small else 0.7)
	if K.leaves[-1] + 1.1 < back: for x in ([-0.74, -0.32, 0.1, 0.52] if small else [-0.96, -0.48, 0.0, 0.48, 0.96]): o.append(Vector3(x, -0.2 if small else 0.0, back))
	else: for x in [0.52, 0.96]: o.append(Vector3(x, 0, 4.6))
	return o

func _interior(m: MB) -> void:
	m.floor_y = -1e9
	m.ao = 0.62
	var G := func(c: String, rough := 0.7) -> void: m.use(Mats.flat("in" + c, Color(c), rough))
	if K.L < 5.0:
		_interior_small(m)
		return
	var real: bool = K.has("rows")
	if real:
		# The floor stops at the doorways, where the steps are.
		G.call("4d5053"); m.box(Vector3(0.36, 0.92, 0.15), Vector3(1.66, 0.08, 9.9))
		var from: float = -K.L + 0.5
		for d in K.leaves + [K.L - 0.15]:
			if d - from > 0.05: m.box(Vector3(-0.83, 0.92, (from + d) / 2.0), Vector3(0.74, 0.08, d - from))
			from = d + 1.05
	else:
		G.call("4d5053"); m.box(Vector3(0, 0.92, 0.45), Vector3(2.38, 0.08, 9))
		G.call("d9d4c4"); m.box(Vector3(0, 2.88, 0), Vector3(2.3, 0.03, 10.1))
		for x in [-1.15, 1.15]: m.box(Vector3(x, 2.77, 0), Vector3(0.03, 0.22, 10.1))
		G.call("8d8b84"); m.box(Vector3(1.17, 1.42, 0), Vector3(0.03, 0.6, 9.8)); m.box(Vector3(0, 1.42, 5.13), Vector3(2.3, 0.62, 0.03))
	for d in K.leaves:
		G.call("3c3e41"); m.box(Vector3(-0.86, 0.5, d + 0.53), Vector3(0.7, 0.06, 1.03)); m.box(Vector3(-0.5, 0.72, d + 0.53), Vector3(0.03 if real else 0.35, 0.42, 1.03))
	m.use(Mats.chrome())
	for z in [K.leaves[1] + 0.04, K.leaves[1] + K.get("wide", [1.07, 1.07])[1] - 0.03]: m.tube(Vector3(-1.27, 1.2, z), Vector3(-1.27, 2.45, z), 0.017)
	_seats(m)
	m.use(Mats.chrome())
	for x in [-0.32, 0.32]:
		m.tube(Vector3(x, 2.68, -3.4), Vector3(x, 2.68, 4.8), 0.018)
		for z in [-3.2, 0.0, 3.4]: m.tube(Vector3(x, 0.95, z), Vector3(x, 2.86, z), 0.018)
	if not real: for x in [-1.19, 1.19]: for y in [1.88, 2.05]: m.tube(Vector3(x, y, -3.65), Vector3(x, y, 3.95), 0.01, -1, 5, false)
	m.xf = K.cab
	_cabin_front(m)
	m.xf = Transform3D()

func _interior_small(m: MB) -> void:
	var G := func(c: String, rough := 0.7) -> void: m.use(Mats.flat("in" + c, Color(c), rough))
	var d: float = K.leaves[0]
	G.call("4d5053"); m.box(Vector3(0.24, 0.72, 0.2), Vector3(1.5, 0.08, 6.9)); m.box(Vector3(-0.75, 0.72, (d + 0.91 + K.L - 0.15) / 2.0), Vector3(0.5, 0.08, K.L - 1.06 - d)); m.box(Vector3(-0.75, 0.72, (d - K.L + 0.5) / 2.0), Vector3(0.5, 0.08, d + K.L - 0.5))
	G.call("3c3e41"); m.box(Vector3(-0.76, 0.38, d + 0.46), Vector3(0.52, 0.06, 0.92)); m.box(Vector3(-0.5, 0.56, d + 0.46), Vector3(0.03, 0.34, 0.92))
	m.use(Mats.chrome())
	for z in [d + 0.04, d + 0.87]: m.tube(Vector3(-1.05, 1.05, z), Vector3(-1.02, 2.1, z), 0.017)
	m.tube(Vector3(-0.1, 2.24, -1.6), Vector3(-0.1, 2.24, 3.2), 0.016)
	_seats(m)
	m.xf = K.cab
	_cabin_front(m)
	m.xf = Transform3D()

func _seats(m: MB) -> void:
	var blue := Mats.flat("seatred", Color("7c1c2a"), 0.62) if K.L < 5.0 else Mats.flat("seatblue", Color("1d4a84"), 0.62)
	for s in seats():
		m.use(blue)
		m.box(s + Vector3(0, 1.32, 0), Vector3(0.42, 0.1, 0.42))
		m.box(s + Vector3(0, 1.64, 0.22), Vector3(0.42, 0.6, 0.07))
		m.use(Mats.chrome()); m.tube(s + Vector3(-0.2, 1.96, 0.24), s + Vector3(0.2, 1.96, 0.24), 0.016, -1, 5, false); m.box(s + Vector3(0, 1.12, 0), Vector3(0.05, 0.36, 0.3))

## Engine cover, driver's seat and dashboard.
func _cabin_front(m: MB) -> void:
	var G := func(c: String, rough := 0.7) -> void: m.use(Mats.flat("in" + c, Color(c), rough))
	G.call("4d5053"); m.box(Vector3(0.44, 0.92, -4.6), Vector3(1.5, 0.08, 1.2))
	if not K.has("rows"): G.call("8d8b84"); m.box(Vector3(0, 2.77, -5.1), Vector3(2.3, 0.3, 0.03))
	G.call("6a4a35"); m.box(Vector3(0, 1.15, -4.5), Vector3(0.62, 0.42, 1.1))
	G.call("8f2320"); m.box(Vector3(0, 1.375, -4.5), Vector3(0.64, 0.03, 1.12))
	m.use(Mats.chrome())
	m.tube(Vector3(0.35, 0.95, -3.35), Vector3(0.35, 1.9, -3.35), 0.018); m.tube(Vector3(0.35, 1.9, -3.35), Vector3(1.18, 1.9, -3.35), 0.018)
	G.call("26282b"); m.box(Vector3(0.72, 1.32, -3.95), Vector3(0.5, 0.14, 0.5)); m.box(Vector3(0.72, 1.66, -3.69), Vector3(0.5, 0.66, 0.1)); m.box(Vector3(0.72, 1.12, -3.95), Vector3(0.3, 0.3, 0.3))
	var fl := ["f0a818", "e8e4dc", "d8322a"]
	var flag: Vector2 = K.get("flag", Vector2(2.62, -5.05))
	for k in 48:
		m.use(Mats.flat("fl" + fl[k % 3], Color(fl[k % 3]), 0.8))
		m.ball(Vector3((-1.08 + k * 0.046) * (0.88 if K.has("mir") else 1.0), flag.x - sin((k % 12) / 12.0 * PI) * 0.07, flag.y), 0.024, 0.8, 6)
	# Dashboard and gear lever.
	m.use(Mats.flat("dash", Color("25272a"), 0.75)); m.box(Vector3(0, 1.36, -4.99), Vector3(2.25, 0.3, 0.3), 1.0, 0.3)
	# A shelf fills the space up to the windscreen.
	if K.has("wipe"):
		var far: float = K.wipe.y - K.cab.origin.z + 0.1
		if far < -5.1: m.box(Vector3(0, K.wipe.x - K.cab.origin.y - 0.08, (far - 5.0) / 2.0), Vector3(1.75, 0.05, -5.0 - far))
	var rings := []
	for k in 9:
		var t := k / 8.0
		var e := pow(absf(2 * t - 1), 4.0)
		rings.append(m.circle(Vector3(0.2 + t * 1.0, 1.55 - e * 0.04, -4.95), 0.17 - e * 0.05, Vector3.FORWARD, Vector3.UP, 14))
	m.loft(rings, true)
	m.use(Mats.chrome()); m.tube(Vector3(0.28, 1.3, -4.1), Vector3(0.28, 1.84, -4.2), 0.012)
	m.use(Mats.trim()); m.ball(Vector3(0.28, 1.86, -4.2), 0.045)
	m.ao = 1.0

func _lights() -> void:
	_beam.position = Vector3(0, 0.95, -K.L - 0.2)
	_beam.rotation.x = -0.075
	_beam.spot_range = 60.0; _beam.spot_angle = 38.0; _beam.spot_attenuation = 0.8; _beam.light_color = Color("fff0cf"); _beam.light_energy = 14.0
	body.add_child(_beam)
	_cabin.position = Vector3(0, K.H - 0.6, 0.5); _cabin.omni_range = 6.5; _cabin.light_energy = 0.7; _cabin.light_color = Color("ffe2b0")
	body.add_child(_cabin)

func _cab() -> void:
	for i in 2:
		var dial := Node3D.new()
		dial.position = K.cab * Vector3(0.56 + i * 0.28, 1.72, -4.77)
		dial.rotation.x = -0.35
		body.add_child(dial)
		var g := MB.new().use(Mats.board("dial_speed" if i == 0 else "dial_rpm", Mats.BOARD))
		g.disc(Vector3.ZERO, Vector3(0.115, 0, 0), Vector3(0, 0.115, 0), 24)
		g.node(dial, false)
		var nd := MB.new().use(Mats.lamp("needle", Color("ff4b2b"), Mats.BOARD))
		nd.box(Vector3(0.035, 0, 0.004), Vector3(0.09, 0.006, 0.003))
		_needles.append(nd.node(dial, false))
		_cab_only.append(dial)
	var mount := Node3D.new()
	mount.position = K.cab * Vector3(0.7, 1.62, -4.5)
	mount.rotation.x = -1.0
	body.add_child(mount)
	mount.add_child(_steer)
	var w := MB.new().use(Mats.flat("wheelrim", Color("121214"), 0.45))
	var rr := []
	for k in 33:
		var a := -TAU * k / 32.0
		var o := Vector3(cos(a), sin(a), 0)
		rr.append(w.circle(o * 0.255, 0.018, o, Vector3.BACK, 8))
	w.loft(rr, false)
	w.box(Vector3.ZERO, Vector3(0.48, 0.035, 0.02)); w.box(Vector3(0, -0.12, 0), Vector3(0.035, 0.25, 0.02)); w.tube(Vector3(0, 0, -0.02), Vector3(0, 0, 0.03), 0.055, -1, 18)
	w.tube(Vector3(0, 0, -0.5), Vector3(0, 0, -0.02), 0.03)
	w.node(_steer, false, 40.0)
	for x in [-0.6, 0.55]:
		var p := Node3D.new()
		p.position = Vector3(x * K.W / 1.25, K.wipe.x, K.wipe.y) if K.has("wipe") else Vector3(x, 1.42, -5.24)
		p.rotation = Vector3(K.wipe.z if K.has("wipe") else 0.0, 0, -1.35)
		p.scale = Vector3.ONE * (0.8 if K.L < 5.0 else 1.0)
		# These two have wipers of their own, at rest.
		p.set_meta("spare", K.has("mir"))
		var g := MB.new().use(Mats.trim())
		g.box(Vector3(0, 0.36, 0), Vector3(0.022, 0.72, 0.02)); g.box(Vector3(0, 0.5, 0.012), Vector3(0.035, 0.6, 0.012))
		g.node(p, false, 40.0)
		body.add_child(p)
		_wipers.append(p)

func _doors(l: Dictionary) -> void:
	var at := -1
	for z in K.leaves:
		at += 1
		var wide: float = K.get("wide", [1.07, 1.07])[at]
		for k in 2:
			var n := Node3D.new()
			var s := -1.0 if k else 1.0
			n.position = Vector3(-K.W + 0.04, 0, z + wide if k else z)
			n.scale = Vector3(1, 0.83 if K.L < 5.0 else (1.07 if l.get("real", "") == "coach" else 1.0), wide / 1.07)
			n.set_meta("s", s)
			var m := MB.new(true)
			m.floor_y = 0.2; m.rise = 1.3
			var dark: bool = l.get("real", "") == "coach"
			m.use(Mats.paint(Color("1b1d20" if dark else l.body)))
			m.box(Vector3(0, 0.98, s * 0.265), Vector3(0.05, 1.0, 0.52)); m.box(Vector3(0, 2.06, s * 0.03), Vector3(0.05, 1.22, 0.05)); m.box(Vector3(0, 2.06, s * 0.5), Vector3(0.05, 1.22, 0.05)); m.box(Vector3(0, 2.66, s * 0.265), Vector3(0.05, 0.06, 0.52))
			m.use(Mats.paint(Color("1b1d20" if dark else l.stripe))); m.box(Vector3(0, 1.2 if l.get("real", "") != "tata" else 1.7, s * 0.265), Vector3(0.056, 0.16, 0.52))
			m.use(Mats.shared("glass")); m.quad(Vector3(0, 1.48, s * 0.265 - 0.22), Vector3(0, 1.48, s * 0.265 + 0.22), Vector3(0, 2.63, s * 0.265 + 0.22), Vector3(0, 2.63, s * 0.265 - 0.22))
			m.node(n)
			body.add_child(n)
			_leaves.append(n)

func _mirrors() -> void:
	for sd in [-1.0, 1.0]:
		var at := _mirror_at(sd)
		var vp := SubViewport.new()
		vp.size = Vector2i(180, 300)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.positional_shadow_atlas_size = 0
		vp.mesh_lod_threshold = 6.0
		add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 34.0; cam.near = 0.3; cam.far = 160.0
		vp.add_child(cam)
		var mat := StandardMaterial3D.new()
		var g := MB.new().use(mat)
		var z: Vector2 = K.get("mir_size", Vector2(0.135, 0.23))
		g.quad(at + Vector3(-z.x, -z.y, 0), at + Vector3(z.x, -z.y, 0), at + Vector3(z.x, z.y, 0), at + Vector3(-z.x, z.y, 0))
		var face := g.node(body, false, 60.0)
		face.layers = 2
		cam.cull_mask = 1
		# Without its own picture the mirror reflects the sky.
		mat.metallic = 1.0
		mat.roughness = 0.08
		mirrors.append([vp, cam, at, sd, face, mat])

func _passengers() -> void:
	var list := seats()
	var who := ["Male_Adult_08", "Female_Adult_02", "Male_Adult_14", "Female_Adult_05", "Business_Male_06"]
	var groups := {}
	for i in CAPACITY:
		var key: String
		var at: Transform3D
		if i < list.size():
			key = who[(i * 7) % 5] + "/sit"
			at = Transform3D(Basis(), list[(i * 17) % list.size()] + Vector3(0, 0.93, 0.02))
		else:
			key = ["Male_Adult_14", "Female_Adult_05", "Business_Male_06"][i % 3] + "/idle"
			at = Transform3D(Basis(Vector3.UP, PI / 2 if i % 2 else -PI / 2), Vector3(0.12 if i % 2 else -0.12, 0.96, -2.5 + (i - list.size()) * 0.5) if K.L > 5.0 else Vector3(-0.2, 0.76, -0.3 + (i - list.size()) * 0.45))
		at.basis = at.basis.scaled(Vector3.ONE * 0.94)
		if not groups.has(key): groups[key] = [[], []]
		groups[key][0].append(at); groups[key][1].append(i)
	for key in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = People.still(key.get_slice("/", 0), key.get_slice("/", 1))
		mm.instance_count = groups[key][0].size()
		for i in mm.instance_count: mm.set_instance_transform(i, groups[key][0][i])
		mm.custom_aabb = AABB(Vector3(-1.2, 0.9, -5), Vector3(2.4, 2, 10))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 60.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
		_seated.append([mi, groups[key][1]])
	set_passengers(0)

func set_passengers(n: int) -> void:
	for q in _seated:
		var k := 0
		for i in q[1]: if i < n: k += 1
		q[0].multimesh.visible_instance_count = k
		q[0].visible = k > 0

func door_world(i: int) -> Vector3:
	return global_transform * DOORS[i] if is_inside_tree() else transform * DOORS[i]

## Moves the bus and everything on it. Runs with the physics clock; drawing smooths it out.
func pose(dt: float, p: BusPhysics, g: Dictionary) -> void:
	position = Vector3(p.x, p.y, p.z)
	rotation = Vector3(p.pitch, p.yaw, 0)
	var shake := 0.0011 if absf(p.v) < 0.5 else 0.0004
	body.rotation = Vector3(p.body_pitch, 0, p.roll + p.tilt + sin(g.time * 60.0) * shake * g.get("engine", 1.0))
	# The body leans on its springs; the wheels stay on the road.
	shell_mesh.set_instance_shader_parameter("lean", Vector4(p.body_pitch, p.roll, 0, 0))
	body.position.y = sin(p.s * 0.9) * sin(p.s * 0.37) * minf(0.016, absf(p.v) * 0.002) + p.bump
	state.x = fposmod(state.x - p.v / K.r * dt, TAU)
	state.y = p.steer_angle
	_all("state", state)
	_steer.rotation.z = p.steer_angle * 9.0
	if driver.arms: driver.arms.turn = _steer.rotation.z
	door_t = move_toward(door_t, 1.0 if g.doors else 0.0, dt * 1.3)
	# The back door is tied open, for the conductor.
	for i in _leaves.size(): _leaves[i].rotation.y = (door_t if i < K.shut else 1.0) * 1.45 * _leaves[i].get_meta("s")
	if g.wipers or fmod(_wipe, 1.0) > 0.03: _wipe += dt * 0.85
	for w in _wipers:
		w.visible = g.wipers or not w.get_meta("spare")
		w.rotation.z = -1.35 + (1.0 - cos(fmod(_wipe, 1.0) * TAU)) / 2.0 * 1.75
	var on: bool = g.blink
	var l := Vector4(1.0 if g.brake else 0.0, 1.0 if on and g.indicator in [-1, 2] else 0.0, 1.0 if on and g.indicator in [1, 2] else 0.0, 0.0)
	if l != lamps:
		lamps = l
		_all("lamps", l)
	var broken := int(light.w) % 4
	var k := Vector4(g.get("street", 0.0), light.y, light.z, broken + (8 if g.lights else 4))
	if not k.is_equal_approx(light):
		light = k
		_all("light", k)
		for q in _seated: q[0].set_instance_shader_parameter("look", Vector4(k.x + (0.25 if g.night else 0.0), 0, 0, 0))
	_beam.visible = g.lights and broken < 3
	_beam.light_energy = 14.0 if broken == 0 else 7.0
	_cabin.visible = g.night
	_needles[0].rotation.z = -(2.36 + minf(1.0, p.kmh / 100.0) * 4.71)
	_needles[1].rotation.z = -(2.36 + minf(1.0, p.rpm / 3000.0) * 4.71)

## Things only the driver can see, and the driver's own head, which the driver cannot.
func from_cab(yes: bool) -> void:
	for n in _cab_only: n.visible = yes
	driver.shade(Vector4(light.x, driver.look.y, 1.0 if yes else 0.0, driver.look.w))

func update_mirrors(on: bool, frame: int) -> void:
	for i in mirrors.size():
		var q: Array = mirrors[i]
		var mat: StandardMaterial3D = q[5]
		if on != (mat.albedo_texture != null):
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
			mat.albedo_texture = q[0].get_texture() if on else null
			mat.uv1_scale = Vector3(-1, 1, 1)
		q[0].render_target_update_mode = SubViewport.UPDATE_ONCE if on and frame % 4 == i * 2 else SubViewport.UPDATE_DISABLED
		if on: q[1].global_transform = body.global_transform * Transform3D(Basis.from_euler(Vector3(-0.09, PI + q[3] * 0.11, 0)), q[2] + Vector3(q[3] * 0.05, 0, 0.1))
