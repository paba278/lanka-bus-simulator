class_name Ragdoll
extends SkeletonModifier3D
## Hands a person over to the physics: eleven limbs whose knees and elbows only bend the way real ones do.

## Bone it moves, bone at its far end, thickness, weight, part it hangs from, joint, how far it may swing.
const PARTS := [
	[People.ROOT, People.SPINE1, 0.12, 13.0, -1, "", 0.0], [People.SPINE1, People.NECK, 0.13, 22.0, 0, "cone", 0.5], [People.NECK, People.HEAD, 0.095, 5.0, 1, "cone", 0.7],
	[People.L_ARM, People.L_FOREARM, 0.045, 2.3, 1, "cone", 1.35], [People.L_FOREARM, People.L_HAND, 0.04, 1.9, 3, "hinge", 2.4],
	[People.R_ARM, People.R_FOREARM, 0.045, 2.3, 1, "cone", 1.35], [People.R_FOREARM, People.R_HAND, 0.04, 1.9, 5, "hinge", 2.4],
	[People.L_THIGH, People.L_CALF, 0.07, 8.5, 0, "cone", 0.95], [People.L_CALF, People.L_FOOT, 0.052, 4.5, 7, "hinge", 2.3],
	[People.R_THIGH, People.R_CALF, 0.07, 8.5, 0, "cone", 0.95], [People.R_CALF, People.R_FOOT, 0.052, 4.5, 9, "hinge", 2.3]]

var bodies: Array[RigidBody3D] = []
var joints := []
var from: Person
var age := 0.0
var still := 0.0
var _off := []
var _at := []
var _last := Vector3.ZERO

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _off.is_empty(): return
	var inv := sk.global_transform.affine_inverse()
	for i in PARTS.size():
		var x: Transform3D = bodies[i].get_global_transform_interpolated() if bodies.size() and is_instance_valid(bodies[i]) else _at[i]
		sk.set_bone_global_pose(PARTS[i][0], inv * x * _off[i])

## Takes the limbs from wherever the animation left them. speed is the person's own movement, blow what the hit adds.
func fall(p: Person, home: Node3D, speed: Vector3, blow: Vector3, spin: Vector3) -> void:
	from = p
	var sk := p.skel
	sk.force_update_all_bone_transforms()
	var g := sk.global_transform
	var pose := []
	for i in sk.get_bone_count(): pose.append(g * sk.get_bone_global_pose(i))
	var mid: Vector3 = pose[People.SPINE1].origin
	for q in PARTS:
		var a: Vector3 = pose[q[0]].origin
		var b: Vector3 = pose[q[1]].origin
		if q[0] == People.ROOT: a -= Vector3(0, 0.06, 0)
		elif q[0] == People.NECK: b += (b - a).normalized() * 0.13
		elif q[5] == "hinge": b += (b - a).normalized() * (0.08 if q[3] < 3.0 else 0.03)
		var y := (b - a).normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		var at := Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2)
		var r := RigidBody3D.new()
		r.mass = q[3]
		r.collision_layer = 8
		r.collision_mask = 1 | 2 | 4
		r.linear_damp = 0.05
		r.angular_damp = 1.6
		r.continuous_cd = q[3] > 4.6
		r.physics_material_override = _skin()
		var c := CollisionShape3D.new()
		var s := CapsuleShape3D.new()
		s.radius = q[2]
		s.height = maxf(q[2] * 2.02, a.distance_to(b) + q[2] * (0.6 if q[3] > 4.6 else 1.2))
		c.shape = s
		r.add_child(c)
		home.add_child(r)
		r.global_transform = at
		r.reset_physics_interpolation()
		var arm := at.origin - mid
		r.linear_velocity = speed + blow + spin.cross(arm)
		r.angular_velocity = spin
		bodies.append(r)
		_off.append(at.affine_inverse() * pose[q[0]])
	var right := -g.basis.x.normalized()
	for i in PARTS.size():
		var q: Array = PARTS[i]
		if q[4] < 0: continue
		var at: Vector3 = pose[q[0]].origin
		var along := bodies[i].global_basis.y
		var j: Joint3D
		if q[5] == "hinge":
			var above := bodies[q[4]].global_basis.y
			var bend := above.angle_to(along)
			# Knees fold backwards, elbows forwards.
			var axis := above.cross(along).normalized() if bend > 0.2 else (right * (1.0 if q[3] < 3.0 else -1.0))
			axis = (axis - along * axis.dot(along)).normalized()
			var h := HingeJoint3D.new()
			h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -bend)
			h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, maxf(0.1, q[6] - bend))
			j = h
			home.add_child(j)
			j.global_transform = Transform3D(Basis(along, axis.cross(along), axis), at)
		else:
			var c := ConeTwistJoint3D.new()
			c.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, q[6])
			c.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, 0.45)
			j = c
			home.add_child(j)
			var z := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
			j.global_transform = Transform3D(Basis(along, z.cross(along), z), at)
		j.node_a = j.get_path_to(bodies[q[4]])
		j.node_b = j.get_path_to(bodies[i])
		joints.append(j)
	_last = bodies[1].linear_velocity
	sk.add_child(self)

static func _skin() -> PhysicsMaterial:
	if not Mats._c.has("skin"):
		var m := PhysicsMaterial.new()
		m.friction = 0.75
		m.bounce = 0.02
		Mats._c.skin = m
	return Mats._c.skin

func chest() -> Vector3: return bodies[1].global_position if bodies.size() else (_at[1].origin as Vector3)
func head() -> Vector3: return bodies[2].global_position if bodies.size() else (_at[2].origin as Vector3)
func speed() -> Vector3: return bodies[1].linear_velocity if bodies.size() else Vector3.ZERO

## Returns how hard the body has just hit something, in metres a second.
func step(dt: float) -> float:
	age += dt
	if bodies.is_empty(): return 0.0
	var v := bodies[1].linear_velocity
	var bang := (v - _last).length()
	_last = v
	var fastest := 0.0
	for b in bodies: fastest = maxf(fastest, b.linear_velocity.length())
	still = still + dt if fastest < 0.25 else 0.0
	if (still > 0.7 and age > 1.5) or age > 14.0: settle()
	return bang

## Once nothing moves, the limbs stay where they are and cost nothing.
func settle() -> void:
	_at = []
	for b in bodies: _at.append(b.global_transform)
	drop()

func drop() -> void:
	for j in joints: j.queue_free()
	for b in bodies: b.queue_free()
	joints = []
	bodies = []
