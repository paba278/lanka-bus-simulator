class_name Arms
extends SkeletonModifier3D
## Points arms where the animations do not: traffic hand signals, a speed gun, the steering wheel, showing a licence.

var pose := "none"
## Steering wheel to hold, when driving.
var wheel: Node3D
var turn := 0.0
## Something the right hand holds on to.
var grip: Node3D
var _on := {}
var _t := 0.0

## Blows: how long each takes and when it lands, in seconds.
const BLOWS := {"jab": [0.36, 0.15], "cross": [0.44, 0.19], "hook": [0.52, 0.25], "kick": [0.78, 0.34], "shove": [0.62, 0.24]}
var _blow := ""
var _blow_t := 0.0
var _fist := "R"
func strike(kind: String, left := false) -> void:
	_blow = kind
	_blow_t = 0.0
	_fist = "L" if left else "R"
## Knocked about: how far the body is bent from where it should be (nod back, turn, sideways) and how fast that changes.
var _bend := Vector3.ZERO
var _bend_v := Vector3.ZERO
## from: which side the blow came from as this person sees it, -1 right to 1 left; low for one to the stomach.
func jolt(power: float, from: float, low := false) -> void:
	_bend_v += Vector3(-power * 0.9 if low else power, -from * power * 1.1, from * power * 0.5) * 9.0
## Feet stay where they are, knees bent.
var planted := false
var tired := 0.0
var _stance := 0.0

const ARM := {"R": People.R_ARM, "L": People.L_ARM}

func _process_modification_with_delta(delta: float) -> void:
	_t += delta
	if _blow != "":
		_blow_t += delta
		if _blow_t > BLOWS[_blow][0]: _blow = ""
	_bend_v += (-_bend * 130.0 - _bend_v * 13.0) * minf(delta, 0.033)
	_bend += _bend_v * minf(delta, 0.033)
	_bend = _bend.clamp(Vector3.ONE * -0.9, Vector3.ONE * 0.9)
	var sk := get_skeleton()
	if sk == null: return
	if wheel:
		for side in ["R", "L"]:
			var sd := 1.0 if side == "R" else -1.0
			# Hands slide back along the rim when the wheel goes past what arms can follow.
			var a := PI / 2 - sd * 1.15 + sin(turn) * 0.55
			var grip := wheel.global_transform * Vector3(cos(a) * 0.265, sin(a) * 0.265, 0.035)
			reach(sk, side, sk.global_transform.affine_inverse() * grip, Vector3(-sd * 0.5, -1, -0.35), 1.0)
		return
	var swing := _swing()
	_stance = move_toward(_stance, 1.0 if pose in ["guard", "block"] else 0.0, delta * 4.0)
	if _stance > 0.0 or _bend.length_squared() > 0.0002: _body(sk, swing)
	var w := {}
	# Skeleton space: +z ahead, -x is the person's right.
	match pose:
		"stop":
			w = {"R": [Vector3(-0.35, 0.55, 0.75), Vector3(-0.05, 0.98, 0.2), Vector3(0, 1, 0.05)]}
		"go":
			var k := (sin(_t * 5.0) + 1.0) / 2.0
			w = {"L": [Vector3(1, 0.02, 0.05), Vector3(1, 0.04, 0.05), Vector3(1, 0, 0)], "R": [Vector3(-0.85, -0.05, 0.5), Vector3(lerpf(-0.9, 0.7, k), 0.75, 0.45), Vector3(lerpf(-0.8, 0.9, k), 0.5, 0.3)]}
		"gun":
			w = {"R": [Vector3(-0.1, -0.1, 1), Vector3(0.18, 0.18, 1), Vector3(0.1, 0.05, 1)], "L": [Vector3(0.1, -0.25, 1), Vector3(-0.5, 0.25, 1), Vector3(-0.4, 0.1, 1)]}
		"give":
			w = {"R": [Vector3(-0.25, -0.75, 0.6), Vector3(0.12, 0.12, 1), Vector3(0.1, 0.1, 1)]}
		"beckon":
			var k := (sin(_t * 6.0) + 1.0) / 2.0
			w = {"R": [Vector3(-0.3, -0.35, 0.9), Vector3(0.05, lerpf(0.1, 1.2, k), lerpf(1.0, 0.3, k)), Vector3(0, lerpf(0.0, 1.0, k), lerpf(1.0, -0.2, k))]}
		"guard", "block":
			var up := 1.6 if pose == "block" else 1.0
			w = {"R": [Vector3(-0.3, -0.75, 0.6), Vector3(0.3, up, 0.5), Vector3(0.3, up, 0.4)], "L": [Vector3(0.3, -0.7, 0.7), Vector3(-0.25, up, 0.7), Vector3(-0.3, up, 0.5)]}
		"ride":
			w = {"L": [Vector3(0.55, -0.8, 0.2), Vector3(0.35, -0.75, 0.55), Vector3(0.1, -0.6, 0.8)]}
		"wave":
			# Sweeps people in with the free arm.
			var k := (sin(_t * 7.0) + 1.0) / 2.0
			w = {"L": [Vector3(0.95, 0.05, 0.4), Vector3(lerpf(0.95, 0.1, k), lerpf(0.35, 0.95, k), 0.5), Vector3(lerpf(0.9, -0.4, k), 0.5, 0.4)]}
		"point":
			w = {"R": [Vector3(-0.35, -0.05, 1), Vector3(-0.2, 0.05, 1), Vector3(-0.2, 0.0, 1)]}
	if _blow in ["jab", "cross", "hook"]:
		var x := -1.0 if _fist == "R" else 1.0
		var was: Array = w.get(_fist, [Vector3(x * 0.3, -0.75, 0.6), Vector3(-x * 0.3, 1, 0.5), Vector3(0, 1, 0.4)])
		var out := [Vector3(-x * 0.12, 0.1, 1), Vector3(-x * 0.14, 0.12, 1), Vector3(-x * 0.1, 0.06, 1)]
		if _blow == "hook":
			# Elbow out, round from the side.
			var turn_ := clampf(swing, 0.0, 1.0)
			out = [Vector3(x * lerpf(0.95, 0.35, turn_), 0.0, lerpf(0.1, 0.95, turn_)), Vector3(-x * lerpf(-0.1, 0.95, turn_), 0.12, 0.75), Vector3(-x, 0.05, 0.5)]
		# Drawn back a little first, then out.
		var back := clampf(-swing, 0.0, 1.0)
		var on_ := 1.0 if _blow == "hook" and swing > 0.02 else clampf(swing, 0.0, 1.0)
		w[_fist] = [was[0].lerp(Vector3(x * 0.35, -0.55, -0.75), back * 0.6).lerp(out[0], on_), was[1].lerp(out[1], on_), was[2].lerp(out[2], on_)]
		_on[_fist] = 1.0
	elif _blow == "shove":
		var k := clampf(swing, 0.0, 1.0)
		for side in ["R", "L"]:
			var x := -1.0 if side == "R" else 1.0
			w[side] = [Vector3(x * 0.25, -0.6, 0.5).lerp(Vector3(x * 0.1, -0.05, 1), k), Vector3(0, 0.6, 0.8).lerp(Vector3(0, 0.05, 1), k), Vector3(0, 1, 0.5)]
			_on[side] = 1.0
	for side in ["R", "L"]:
		var on: float = move_toward(_on.get(side, 0.0), 1.0 if w.has(side) else 0.0, delta * 3.5)
		_on[side] = on
		if on <= 0.0 or not w.has(side): continue
		for i in 3: aim(sk, ARM[side] + i, w[side][i].normalized(), smoothstep(0.0, 1.0, on))
	if grip: reach(sk, "R", sk.global_transform.affine_inverse() * grip.global_position, Vector3(-0.6, -1, -0.3), 1.0)

## How far a blow is on its way: below 0 while drawing back, 1 at the moment it lands, then back to 0.
func _swing() -> float:
	if _blow == "": return 0.0
	var lands: float = BLOWS[_blow][1]
	if _blow_t < lands * 0.5: return -sin(_blow_t / (lands * 0.5) * PI)
	if _blow_t < lands: return smoothstep(lands * 0.5, lands, _blow_t)
	return 1.0 - smoothstep(lands + 0.04, BLOWS[_blow][0], _blow_t)

## Weight on bent knees, shoulders turned, the whole body behind each blow, and thrown about by those that land.
func _body(sk: Skeleton3D, swing: float) -> void:
	var on := smoothstep(0.0, 1.0, _stance)
	var x := -1.0 if _fist == "R" else 1.0
	var power: float = {"jab": 0.25, "cross": 0.6, "hook": 0.75, "shove": 0.0, "kick": -0.3}.get(_blow, 0.0)
	var twist := -0.32 * on + x * -power * swing
	var fore := (0.16 + tired * 0.16) * on + ({"shove": 0.4, "kick": -0.38}.get(_blow, 0.12) as float) * maxf(0.0, swing)
	if pose == "block": fore += 0.14
	var breath := sin(_t * (3.0 + tired * 4.0)) * (0.012 + tired * 0.03)
	var feet := [sk.get_bone_global_pose(People.L_FOOT), sk.get_bone_global_pose(People.R_FOOT)]
	# Bouncing lightly from foot to foot.
	var p := sk.get_bone_global_pose(People.PELVIS)
	p.origin += Vector3(sin(_t * 2.6) * 0.03, -0.075 - absf(sin(_t * 5.2)) * 0.018 * (1.0 - tired), 0.03 + 0.09 * maxf(0.0, swing) * (1.0 if _blow != "kick" else -0.3)) * on
	p.basis = Basis(Vector3.UP, twist * 0.5) * p.basis
	sk.set_bone_global_pose(People.PELVIS, p)
	for q in [[People.SPINE1, 0.5], [People.SPINE2, 0.5]]:
		_turn(sk, q[0], Vector3((fore + breath - _bend.x * 0.75) * q[1], (twist * 0.5 - _bend.y * 0.5) * q[1], _bend.z * 0.6 * q[1]))
	# The head keeps looking ahead, unless it was just hit.
	_turn(sk, People.HEAD, Vector3(-fore * 0.7 + 0.12 * on - _bend.x * 0.7, -twist * 0.8 - _bend.y * 0.8, _bend.z * 0.5))
	if not planted: return
	var ground: float = (feet[0].origin.y + feet[1].origin.y) / 2.0
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var thigh: int = [People.L_THIGH, People.R_THIGH][k]
		# Left foot in front, right one behind.
		var to := (feet[k] as Transform3D).origin.lerp(Vector3(side * 0.15, ground, 0.2 if k == 0 else -0.2), on)
		if _blow == "kick" and k == 1 and swing != 0.0:
			var u := maxf(0.0, swing)
			to = to.lerp(Vector3(0.02, ground + 0.85, 0.86), u) + Vector3(0, 0.3 * sin(PI * u), 0)
		_leg(sk, thigh, to, Vector3(side * 0.2, 0.15, 1.0))
		var f := sk.get_bone_global_pose(thigh + 2)
		f.basis = (feet[k] as Transform3D).basis
		sk.set_bone_global_pose(thigh + 2, f)

static func _turn(sk: Skeleton3D, bone: int, by: Vector3) -> void:
	var g := sk.get_bone_global_pose(bone)
	g.basis = Basis(Vector3.UP, by.y) * Basis(Vector3.RIGHT, by.x) * Basis(Vector3.BACK, by.z) * g.basis
	sk.set_bone_global_pose(bone, g)

static func _leg(sk: Skeleton3D, u: int, to: Vector3, pole: Vector3) -> void:
	var a := sk.get_bone_global_pose(u).origin
	var knee := sk.get_bone_global_pose(u + 1).origin
	var l1 := a.distance_to(knee)
	var l2 := knee.distance_to(sk.get_bone_global_pose(u + 2).origin)
	var n := (to - a).normalized()
	var d := clampf(a.distance_to(to), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var out := (pole - n * pole.dot(n)).normalized()
	aim(sk, u, (n * x + out * sqrt(maxf(0.0, l1 * l1 - x * x))).normalized(), 1.0)
	aim(sk, u + 1, (a + n * d - sk.get_bone_global_pose(u + 1).origin).normalized(), 1.0)

## Every bone runs along its own x axis.
static func aim(sk: Skeleton3D, bone: int, dir: Vector3, on: float) -> void:
	var g := sk.get_bone_global_pose(bone)
	var q := Quaternion.IDENTITY.slerp(Quaternion(g.basis.x.normalized(), dir), on)
	g.basis = Basis(q) * g.basis
	sk.set_bone_global_pose(bone, g)

## Bends the arm so that the palm is at a point in skeleton space, elbow towards pole.
static func reach(sk: Skeleton3D, side: String, to: Vector3, pole: Vector3, on: float) -> void:
	var u: int = ARM[side]
	var a := sk.get_bone_global_pose(u).origin
	var l1 := a.distance_to(sk.get_bone_global_pose(u + 1).origin)
	var l2 := sk.get_bone_global_pose(u + 1).origin.distance_to(sk.get_bone_global_pose(u + 2).origin)
	var n := (to - a).normalized()
	# The wrist stops a palm's length short.
	var d := clampf(a.distance_to(to) - 0.07, absf(l1 - l2) + 0.02, (l1 + l2) * 0.995)
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var out := (pole - n * pole.dot(n)).normalized()
	var elbow := a + n * x + out * sqrt(maxf(0.0, l1 * l1 - x * x))
	aim(sk, u, (elbow - a).normalized(), on)
	aim(sk, u + 1, (a + n * d - sk.get_bone_global_pose(u + 1).origin).normalized(), on)
	aim(sk, u + 2, (to - sk.get_bone_global_pose(u + 2).origin).normalized(), on * 0.8)
