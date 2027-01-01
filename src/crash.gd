class_name Crash
extends Node3D
## What happens when things hit each other: blows shared out by weight, dents, broken parts, flying glass, smoke, blood
## and people knocked down. Vehicles run on rails until something hits them; from then on the physics has them.

const BOUNCE := 0.13
const RUB := 0.45
## How hard a post is to break, in newton seconds.
const BREAKS := {"lamp": 4200.0, "signal": 5200.0, "sign": 700.0}
const FALLS := {"lamp": [110.0, 7.6], "signal": [130.0, 6.2], "sign": [22.0, 3.2]}

var g: Game
var marks: Marks
var wrecks: Array[Wreck] = []
## People on the ground: {p, doll, hurt, blood, smear, pool}.
var down := []
var _bus: AnimatableBody3D
var _loose := []
var _fx := {}
var _smoke := []
var _scrape := 0.0
var _skid := 0.0
var _skids := {}
var _quiet := 0.0
var _slide_from := {}

## A vehicle that has been hit.
class Wreck:
	extends RigidBody3D
	var car: Traffic.Car
	var home: Crash
	var still := 0.0
	var age := 0.0
	var bang := 0.0
	var bang_at := Vector3.ZERO
	var bang_by: Object
	var bang_j := Vector3.ZERO
	var on_bus := Vector3.ZERO
	var on_bus_at := Vector3.ZERO
	func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
		on_bus = Vector3.ZERO
		for i in st.get_contact_count():
			var j := st.get_contact_impulse(i)
			var o := st.get_contact_collider_object(i)
			var k := j.length()
			if o == home._bus:
				on_bus += j
				on_bus_at = st.get_contact_local_position(i)
			if k > bang:
				bang = k
				bang_j = j
				bang_at = st.get_contact_local_position(i)
				bang_by = o

func setup(game: Game) -> void:
	g = game
	marks = Marks.new()
	marks.world = g.world
	marks.blood = g.opts.get("blood", true)
	add_child(marks)
	_bus = AnimatableBody3D.new()
	_bus.sync_to_physics = false
	_bus.collision_layer = 4
	_bus.collision_mask = 0
	_bus.physics_material_override = PhysicsMaterial.new()
	_bus.physics_material_override.friction = 0.35
	for b in [[Vector3(2.44, 2.5, 10.4), Vector3(0, 1.75, 0)], [Vector3(2.4, 0.3, 10.7), Vector3(0, 0.5, 0)]]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = b[0]
		c.shape = s
		c.position = b[1]
		_bus.add_child(c)
	add_child(_bus)
	_place_bus()
	_bus.reset_physics_interpolation()

func _place_bus() -> void:
	var b := g.bus
	_bus.global_transform = Transform3D(Basis.from_euler(Vector3(b.pitch, b.yaw, 0), EULER_ORDER_YXZ), Vector3(b.x, b.y + b.bump, b.z))

static func corners(c: Vector2, yaw: float, hl: float, hw: float) -> PackedVector2Array:
	var f := Vector2(-sin(yaw), -cos(yaw)) * hl
	var r := Vector2(cos(yaw), -sin(yaw)) * hw
	return PackedVector2Array([c + f + r, c + f - r, c - f - r, c - f + r])

## Do two boxes touch? Gives [direction from a to b, how deep, where], choosing the side they met on by how fast a is closing on b.
static func overlap(ca: Vector2, ya: float, la: float, wa: float, cb: Vector2, yb: float, lb: float, wb: float, closing: Vector2) -> Array:
	var d := cb - ca
	var fa := Vector2(-sin(ya), -cos(ya))
	var ra := Vector2(cos(ya), -sin(ya))
	var fb := Vector2(-sin(yb), -cos(yb))
	var rb := Vector2(cos(yb), -sin(yb))
	var best := 1e9
	var n := Vector2.ZERO
	var deep := 0.0
	for ax: Vector2 in [fa, ra, fb, rb]:
		var p := d.dot(ax)
		var o := la * absf(fa.dot(ax)) + wa * absf(ra.dot(ax)) + lb * absf(fb.dot(ax)) + wb * absf(rb.dot(ax)) - absf(p)
		if o <= 0.0: return []
		var m := ax if p >= 0.0 else -ax
		var cost := o / maxf(0.4, closing.dot(m))
		if cost < best:
			best = cost
			n = m
			deep = o
	var at := (ca + cb) / 2.0
	var both := Geometry2D.intersect_polygons(corners(ca, ya, la, wa), corners(cb, yb, lb, wb))
	if both.size():
		at = Vector2.ZERO
		for q in both[0]: at += q
		at /= both[0].size()
	return [n, deep, at]

## The same for a box and a round post.
static func overlap_post(ca: Vector2, ya: float, la: float, wa: float, p: Vector2, radius: float, closing: Vector2) -> Array:
	var f := Vector2(-sin(ya), -cos(ya))
	var r := Vector2(cos(ya), -sin(ya))
	var d := p - ca
	var x := d.dot(r)
	var y := d.dot(f)
	var q := Vector2(clampf(x, -wa, wa), clampf(y, -la, la))
	var out := Vector2(x, y) - q
	var dist := out.length()
	if dist > radius: return []
	if dist > 0.001: return [(r * out.x + f * out.y) / dist, radius - dist, ca + r * q.x + f * q.y]
	var sx := signf(x) if x != 0.0 else 1.0
	var sy := signf(y) if y != 0.0 else 1.0
	var dx := wa - absf(x) + radius
	var dy := la - absf(y) + radius
	if dx / maxf(0.4, closing.dot(r * sx)) < dy / maxf(0.4, closing.dot(f * sy)): return [r * sx, dx, p]
	return [f * sy, dy, p]

func step(dt: float) -> void:
	_scrape = 0.0
	_skid = 0.0
	_quiet -= dt
	_strike_cars()
	_strike_solids(dt)
	_strike_people()
	_place_bus()
	_run_wrecks(dt)
	_run_people(dt)
	_run_loose(dt)
	_tyres(dt)
	marks.step(dt)
	g.world.solidify(g.bus.s)
	if g.sound: g.sound.scrape(clampf(_scrape * 0.09, 0.0, 0.7), clampf(_skid, 0.0, 0.6))

# Bus against vehicles

func _strike_cars() -> void:
	var b := g.bus
	for c: Traffic.Car in g.traffic.cars:
		if not c.active or c.body: continue
		if c.at.distance_squared_to(b.middle()) > pow(6.0 + c.length / 2, 2): continue
		var o := overlap(b.middle(), b.yaw, BusPhysics.HALF_LENGTH, BusPhysics.HALF_WIDTH, c.at, c.yaw, c.length / 2, c.width / 2, b.vel - c.vel)
		if o.is_empty(): continue
		var n: Vector2 = o[0]
		var p: Vector2 = o[2]
		var rel := b.at_point(p) - c.vel
		var closing := rel.dot(n)
		if closing < 0.02: continue
		var ra := p - b.middle()
		var rb := p - c.at
		var spun := c.kg * (c.length * c.length + c.width * c.width) / 12.0
		var give := 1.0 / b.mass() + 1.0 / c.kg + pow(ra.cross(n), 2) / BusPhysics.TURN + pow(rb.cross(n), 2) / spun
		var j := (1.0 + BOUNCE) * closing / give
		var t := rel - n * closing
		var push := n * j + t.normalized() * minf(t.length() / give * 0.6, RUB * j)
		# Whose fault: the bus ran into it with its front or side, rather than being run into.
		var mine := b.vel.dot(n) > maxf(0.6, -c.vel.dot(n) * 0.8)
		b.knock(-push, p)
		var w := release(c)
		_shove(w, push, Vector3(p.x, b.y + 0.72, p.y))
		harm_car(c, p, push, closing, b.y)
		harm_bus(p, -push / b.mass(), closing * sqrt(minf(1.6, c.kg / 1200.0)), 0.85, false, closing * sqrt(c.kg / b.mass()) * 1.8)
		_noise(closing * sqrt(c.kg / 1100.0), p, b.y + 0.7, n)
		if closing > 2.0: _throw_rider(c, Vector3(c.vel.x, 0, c.vel.y))
		g.hit_vehicle(c, closing, mine)

## Lets the physics have a vehicle, moving as it was.
func release(c: Traffic.Car) -> Wreck:
	var w := Wreck.new()
	w.car = c
	w.home = self
	w.mass = c.kg
	w.collision_layer = 2
	w.collision_mask = 1 | 2 | 4
	w.contact_monitor = true
	w.max_contacts_reported = 6
	w.linear_damp = 0.05
	w.angular_damp = 0.35
	w.can_sleep = false
	w.continuous_cd = true
	if not Mats._c.has("tyres"):
		Mats._c.tyres = PhysicsMaterial.new()
		Mats._c.tyres.friction = 0.62
		Mats._c.tyres.bounce = 0.05
	w.physics_material_override = Mats._c.tyres
	w.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	w.center_of_mass = Vector3(0, c.high * 0.32, 0)
	var box := func(size: Vector3, at: Vector3) -> void:
		var q := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		q.shape = s
		q.position = at
		w.add_child(q)
	var W := c.width - 0.06
	var L := c.length - 0.05
	var H := c.high
	if c.kind in ["bike", "police_bike"]:
		box.call(Vector3(0.2, 0.7, L * 0.95), Vector3(0, 0.45, 0)); box.call(Vector3(0.68, 0.12, 0.14), Vector3(0, 1.05, -0.48)); box.call(Vector3(0.36, 0.3, 0.6), Vector3(0, 0.55, 0.2))
	else:
		var low: float = {"lorry": 0.45, "bus": 0.4, "coaster": 0.35, "van": 0.3, "batta": 0.35, "jeep": 0.35}.get(c.kind, 0.2)
		var belt: float = {"tuk": H * 0.55, "lorry": 1.5, "bus": 1.7, "coaster": 1.3, "van": 1.05, "batta": 1.0, "jeep": 1.15}.get(c.kind, 0.95)
		box.call(Vector3(W, belt - low, L), Vector3(0, (low + belt) / 2, 0))
		var roof: Array = {"tuk": [0.92, 0.9, 0.1], "lorry": [0.97, 0.98, 0.0], "bus": [0.97, 0.99, 0.0], "coaster": [0.97, 0.98, 0.0], "van": [0.86, 0.9, 0.05], "batta": [0.86, 0.34, -1.2], "jeep": [0.8, 0.62, 0.45]}.get(c.kind, [0.74, 0.42, 0.25])
		box.call(Vector3(W * roof[0], H - belt, L * roof[1]), Vector3(0, (H + belt) / 2, roof[2]))
		for a in Vehicles.AXLES[c.kind]:
			for sd in ([-1.0, 1.0] if a[0] > 0.0 else [0.0]):
				var q := CollisionShape3D.new()
				var s := SphereShape3D.new()
				s.radius = a[3]
				q.shape = s
				q.position = Vector3(sd * (a[0] - 0.06), a[1], a[2])
				w.add_child(q)
	add_child(w)
	w.global_transform = c.model.global_transform
	w.linear_velocity = Vector3(c.vel.x, 0, c.vel.y)
	w.reset_physics_interpolation()
	c.body = w
	c.mode_before = c.mode
	c.mode = "wreck"
	wrecks.append(w)
	return w

func _shove(w: Wreck, push: Vector2, at: Vector3) -> void:
	var c := w.car
	var x := w.global_transform
	var mid := x * w.center_of_mass
	var j := Vector3(push.x, push.length() * 0.05, push.y)
	w.linear_velocity += j / c.kg
	var turn := x.basis.inverse() * (at - mid).cross(j)
	var size := Vector3(c.width, c.high * 0.8, c.length)
	var i := Vector3(size.y * size.y + size.z * size.z, size.x * size.x + size.z * size.z, size.x * size.x + size.y * size.y) * c.kg / 12.0
	w.angular_velocity = (w.angular_velocity + x.basis * (turn / i)).limit_length(9.0)

## Bends and breaks a vehicle where it was hit. push is what moved it, in newton seconds.
func harm_car(c: Traffic.Car, p: Vector2, push: Vector2, closing: float, y: float) -> void:
	var m := c.model
	var x := m.global_transform.affine_inverse()
	var at := x * Vector3(p.x, y + 0.65, p.y)
	at.x = clampf(at.x, -c.width / 2, c.width / 2)
	at.z = clampf(at.z, -c.length / 2, c.length / 2)
	var dir := (x.basis * Vector3(push.x, 0, push.y)).normalized()
	var felt := push.length() / c.kg
	var hit := minf(closing, felt * 1.4)
	c.hurt += hit
	if hit < 0.7: return
	var deep := clampf((hit - 0.6) * 0.05, 0.03, 0.62 if c.kg > 600 else 0.34)
	m.dent(at, dir * deep + Vector3(0, -deep * 0.18, 0), 0.5 + deep * 1.7, clampf(hit / 7.0, 0.25, 1.0))
	if hit > 5.0 and c.high > 1.3: m.dent(at + Vector3(0, minf(0.65, c.high - 0.9), 0) + dir * 0.15, dir * deep * 0.75, 0.7 + deep, clampf(hit / 9.0, 0.3, 1.0))
	var front := at.z < -c.length * 0.28
	var back := at.z > c.length * 0.28
	var left := at.x < 0.0
	var world_at := Vector3(p.x, y + 0.65, p.y)
	var fly := Vector3(push.x, 0, push.y).normalized() * minf(hit, 9.0)
	var v := Vehicles
	if front:
		if hit > 1.8: m.light.w = float(int(m.light.w) | (3 if hit > 5.0 or absf(at.x) < 0.25 else (1 if left else 2))); m._put("light", m.light); burst("glass", world_at, fly * 0.4, 0.4)
		if hit > 3.4 and randf() < hit * 0.13: knock_off(c, v.BUMPER, fly)
		if hit > 6.0 and randf() < hit * 0.08: knock_off(c, v.BONNET, fly + Vector3(0, 3, 0))
		if hit > 3.0: _pane(c, v.SCREEN, hit > 7.5, world_at, fly)
	elif back:
		if hit > 1.8: burst("glass", world_at, fly * 0.4, 0.4)
		if hit > 3.2 and randf() < hit * 0.13: knock_off(c, v.REAR_BUMPER, fly)
		if hit > 6.0 and randf() < hit * 0.07: knock_off(c, v.BOOT, fly + Vector3(0, 2, 0))
		if hit > 3.0: _pane(c, v.REAR_SCREEN, hit > 6.0, world_at, fly)
	else:
		if hit > 2.6: _pane(c, v.GLASS_L if left else v.GLASS_R, hit > 4.5, world_at, fly)
	if not back and hit > 1.6 and randf() < 0.6: knock_off(c, v.MIRROR_L if left else v.MIRROR_R, fly)
	if hit > 7.0 and randf() < 0.5: knock_off(c, v.WHEEL_FL + (0 if at.z < 0.0 else 2) + (0 if left else 1), fly)
	if hit > 7.0:
		for q in [v.SCREEN, v.REAR_SCREEN, v.GLASS_L, v.GLASS_R]: if randf() < 0.55: _pane(c, q, randf() < 0.6, world_at, fly)
	if hit > 5.5 and front and c.kg > 300: _smoke_on(c.body, Vector3(0, minf(1.0, c.high * 0.6), -c.length * 0.36), "steam" if hit < 9.0 else "smoke")

func _pane(c: Traffic.Car, pane: int, gone: bool, at: Vector3, fly: Vector3) -> void:
	if c.kind in ["tuk", "bike", "police_bike", "bus", "coaster"]: return
	var had := c.model.has(pane)
	if not c.model.crack(pane, gone): return
	if had and not c.model.has(pane):
		burst("glass", at + Vector3(0, 0.45, 0), fly * 0.5, 1.0)
		marks.shards(at.x + randf_range(-0.6, 0.6), at.z + randf_range(-0.6, 0.6), randf_range(1.4, 2.4), g.bus.s)
		sfx("glass%d" % randi_range(1, 3), at, 0.6)

## A part comes off and flies: the same mesh with everything else hidden.
func knock_off(c: Traffic.Car, part: int, fly: Vector3) -> void:
	if not c.model.has(part) or _loose.size() > 16: return
	var mesh: ArrayMesh = c.model.body.mesh
	var box: AABB = mesh.get_meta("parts", {}).get(part, AABB())
	if box.size == Vector3.ZERO: return
	c.model.lose(part)
	var r := RigidBody3D.new()
	r.mass = clampf(box.size.x * box.size.y * box.size.z * 90.0, 1.5, 22.0)
	r.collision_layer = 16
	r.collision_mask = 1 | 4
	r.angular_damp = 0.5
	var q := CollisionShape3D.new()
	if part >= Vehicles.WHEEL_FL and part <= Vehicles.WHEEL_RR:
		var s := CylinderShape3D.new()
		s.radius = box.size.y / 2
		s.height = box.size.x
		q.shape = s
		q.rotation.z = PI / 2
	else:
		var s := BoxShape3D.new()
		s.size = box.size.max(Vector3.ONE * 0.06)
		q.shape = s
	r.add_child(q)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = -box.get_center()
	r.add_child(mi)
	add_child(r)
	mi.set_instance_shader_parameter("state", Vector4(0, 0, float(0xFFFF & ~(1 << part)), 0))
	var x := c.model.global_transform
	r.global_transform = Transform3D(x.basis, x * box.get_center())
	r.reset_physics_interpolation()
	var carried := c.body.linear_velocity if c.body else Vector3(c.vel.x, 0, c.vel.y)
	r.linear_velocity = carried + fly * randf_range(0.25, 0.7) + Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 3.2), randf_range(-1.5, 1.5))
	r.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
	_loose.append({"r": r, "t": 0.0, "v": r.linear_velocity, "loud": 0.5 if r.mass > 5.0 else 0.25})

# Bus damage

## Bends the player's bus at a point; dv is how much it was slowed, to show which way the metal goes.
## felt is how hard the whole bus was hit, for its condition.
func harm_bus(p: Vector2, dv: Vector2, hit: float, height: float, narrow := false, felt := hit) -> void:
	var b := g.bus
	var m := g.model
	if hit < 0.8: return
	var r := p - b.middle()
	var at := Vector3(r.dot(b.right()), height, -r.dot(b.ahead()))
	var dir := Vector3(dv.dot(b.right()), 0, -dv.dot(b.ahead())).normalized()
	var deep := clampf((hit - 0.5) * (0.034 if narrow else 0.024), 0.02, 0.5 if narrow else 0.34)
	m.dent(at, dir * deep, 0.42 + deep if narrow else 0.6 + deep * 1.6, clampf(hit / 8.0, 0.25, 1.0))
	var L := BusPhysics.HALF_LENGTH
	var front := at.z < -L + 0.6
	var there := Vector3(p.x, b.y + height, p.y)
	if front:
		if hit > 2.6 and absf(at.x) > 0.35:
			var bit := 1 if at.x < 0.0 else 2
			if not int(m.light.w) & bit:
				m.light.w = float(int(m.light.w) | bit)
				m._all("light", m.light)
				burst("glass", there, Vector3(dv.x, 0, dv.y) * 0.5, 0.5)
		if hit > 4.5: crack_screen(at.x, hit > 8.5)
		if hit > 6.0 and randf() < 0.6: _bus_part(Vehicles.BUMPER, Vector3(2.5, 0.22, 0.3), Vector3(0, 0.5, -L))
		if hit > 5.0 and absf(at.x) < 0.8 and randf() < 0.6: _bus_part(Vehicles.EXTRA, Vector3(1.18, 0.46, 0.06), Vector3(0, 0.95, -L + 0.06))
		if hit > 3.0 and randf() < 0.3: _bus_part(Vehicles.MIRROR_L if at.x < 0.0 else Vehicles.MIRROR_R, Vector3(0.35, 0.6, 0.5), BusModel._mirror_at(signf(at.x)))
	elif at.z > L - 0.4:
		if hit > 5.0 and m.crack(BusModel.REAR, at + Vector3(0, 1.3, 0), 1.0, hit > 7.0): burst("glass", there + Vector3(0, 1.2, 0), Vector3.ZERO, 0.7)
	elif hit > 4.0:
		var k := clampi(int((at.z + L - 0.2) / (L * 2.0 - 0.4) * (5.0 if at.x > 0.0 else 4.6)), 0, 4 if at.x > 0.0 else 3)
		if m.crack((BusModel.RIGHT if at.x > 0.0 else BusModel.LEFT) + k, at + Vector3(0, 1.2, 0), 0.9, hit > 6.0): burst("glass", there + Vector3(0, 1.3, 0), Vector3.ZERO, 0.8)
	g.wear_out(felt * felt * 0.2 + felt * 0.5)
	g.shake = maxf(g.shake, clampf(hit * 0.11, 0.1, 1.0))

func crack_screen(x: float, gone := false) -> void:
	var m := g.model
	var pane := BusModel.SCREEN_L if x < 0.0 else BusModel.SCREEN_R
	var had := m.has(pane)
	if m.crack(pane, Vector3(clampf(x, -0.95, 0.95), BusModel.K.H - 1.35, -BusPhysics.HALF_LENGTH + 0.14), 0.75, gone) and had:
		sfx("glass%d" % randi_range(1, 3), g.model.global_position, 0.7)
		if gone: burst("glass", g.model.body.global_transform * Vector3(x, BusModel.K.H - 1.3, -BusPhysics.HALF_LENGTH), Vector3.ZERO, 1.2)

func _bus_part(part: int, size: Vector3, at: Vector3) -> void:
	if not g.model.has(part) or _loose.size() > 16: return
	var mesh: ArrayMesh = g.model.shell_mesh.mesh
	g.model.lose(part)
	var r := RigidBody3D.new()
	r.mass = 9.0
	r.collision_layer = 16
	r.collision_mask = 1
	var q := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	q.shape = s
	r.add_child(q)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = -at
	r.add_child(mi)
	add_child(r)
	mi.set_instance_shader_parameter("state", Vector4(0, 0, float(0xFFFF & ~(1 << part)), 0))
	var x := g.model.global_transform
	r.global_transform = Transform3D(x.basis, x * at)
	r.reset_physics_interpolation()
	r.linear_velocity = Vector3(g.bus.vel.x, 1.5, g.bus.vel.y) * 0.8 + x.basis * Vector3(randf_range(-1, 1), 0, -1.5)
	r.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
	_loose.append({"r": r, "t": 0.0, "v": r.linear_velocity, "loud": 0.6})

# Bus against fixed things

func _strike_solids(dt: float) -> void:
	var b := g.bus
	for turn in 2:
		for o: World.Solid in g.world.near_solids(b.s):
			if o.gone or o.at.distance_squared_to(b.middle()) > pow(5.6 + maxf(o.hl, o.hw) * 1.1, 2): continue
			var hit: Array = overlap_post(b.middle(), b.yaw, BusPhysics.HALF_LENGTH, BusPhysics.HALF_WIDTH, o.at, o.hl, b.vel) if o.hw == 0.0 \
				else overlap(b.middle(), b.yaw, BusPhysics.HALF_LENGTH, BusPhysics.HALF_WIDTH, o.at, o.yaw, o.hl, o.hw, b.vel)
			if hit.is_empty(): continue
			var n: Vector2 = hit[0]
			var p: Vector2 = hit[2]
			var v := b.at_point(p)
			var closing := v.dot(n)
			var give := 1.0 / b.mass() + pow((p - b.middle()).cross(n), 2) / BusPhysics.TURN
			if BREAKS.has(o.kind) and closing / give > BREAKS[o.kind] * 0.5 and closing > 0.35:
				b.knock(-n * minf(closing / give, BREAKS[o.kind]), p)
				_topple(o, v)
				harm_bus(p, -n, minf(closing * 0.8, 6.0) if o.kind != "sign" else closing * 0.3, 0.8, true, 3.0 if o.kind != "sign" else 0.5)
				_noise(clampf(closing * 0.7, 1.0, 6.0), p, b.y + 0.8, n)
				g.hit_thing(o.kind, closing)
				continue
			b.shift_by(-n * (hit[1] + 0.002))
			if closing <= 0.0: continue
			var j := (1.0 + BOUNCE * 0.6) * closing / give
			var t := v - n * closing
			b.knock(-n * j - t.normalized() * minf(t.length() / give, RUB * j), p)
			if closing > 0.9:
				harm_bus(p, -n, closing, 0.85, o.hw == 0.0)
				_noise(closing * 1.3, p, b.y + 0.8, n)
				burst("dust", Vector3(p.x, b.y + 0.8, p.y), Vector3(-n.x, 0.5, -n.y), clampf(closing * 0.15, 0.3, 1.0))
				g.hit_thing(o.kind, closing)
			if t.length() > 1.2:
				_scrape = maxf(_scrape, t.length())
				if randf() < dt * 25.0: burst("spark", Vector3(p.x, b.y + randf_range(0.5, 1.4), p.y), Vector3(t.x, 1, t.y) * 0.4, 0.25)

func _topple(o: World.Solid, v: Vector2) -> void:
	o.gone = true
	g.world.forget(o)
	var mesh: Mesh
	var from := Transform3D(Basis(Vector3.UP, o.yaw), Vector3(o.at.x, o.y, o.at.y))
	if o.kind == "lamp": mesh = g.world.break_lamp(o.id)
	elif o.node:
		mesh = (o.node as MeshInstance3D).mesh
		from = o.node.global_transform
		o.node.hide()
	if mesh == null: return
	var r := RigidBody3D.new()
	r.mass = FALLS[o.kind][0]
	r.collision_layer = 16
	r.collision_mask = 1 | 4 | 2
	r.angular_damp = 0.4
	var tall: float = FALLS[o.kind][1]
	var q := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.09
	s.height = tall
	q.shape = s
	q.position.y = tall / 2
	r.add_child(q)
	if o.kind != "sign":
		var arm := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.6, 0.12, 0.25) if o.kind == "lamp" else Vector3(6.6, 0.15, 0.2)
		arm.shape = bx
		arm.position = Vector3(bx.size.x / 2, tall + 0.3 if o.kind == "lamp" else tall, 0)
		r.add_child(arm)
	r.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	r.center_of_mass = Vector3(0.3 if o.kind != "sign" else 0.0, tall * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	r.add_child(mi)
	add_child(r)
	r.global_transform = from.translated(Vector3(v.x, 0, v.y).normalized() * 0.12 + Vector3(0, 0.05, 0))
	r.reset_physics_interpolation()
	# Struck low down: the foot is swept away and the top comes back over the bus.
	r.linear_velocity = Vector3(v.x, 0, v.y) * 0.55 + Vector3(0, 0.4, 0)
	r.angular_velocity = Vector3(v.y, 0, -v.x).normalized() * -minf(1.6, v.length() * 0.16)
	_loose.append({"r": r, "t": 0.0, "v": r.linear_velocity, "loud": 0.8, "keep": true, "pole": true})
	burst("spark", from.origin + Vector3(0, 0.5, 0), Vector3(v.x, 2, v.y) * 0.4, 0.8)
	if o.kind != "sign": burst("bits", from.origin + Vector3(0, 0.3, 0), Vector3(v.x, 2, v.y) * 0.3, 0.7)

# Wrecks

func _run_wrecks(dt: float) -> void:
	var b := g.bus
	for w: Wreck in wrecks.duplicate():
		var c := w.car
		w.age += dt
		var x := w.global_transform
		c.model.global_transform = x
		c.at = Vector2(x.origin.x, x.origin.z)
		c.yaw = atan2(x.basis.z.x, x.basis.z.z)
		c.vel = Vector2(w.linear_velocity.x, w.linear_velocity.z)
		var q := Route.project(c.at.x, c.at.y, c.s)
		c.s = q.x
		c.d = q.y
		var fast := w.linear_velocity.length()
		# The bus feels what it pushes.
		if w.on_bus.length_squared() > 1.0 and w.age > 0.05:
			var j := Vector2(w.on_bus.x, w.on_bus.z).limit_length(c.kg * 1.2)
			b.knock(-j, Vector2(w.on_bus_at.x, w.on_bus_at.z))
			if b.kmh > 6.0: _scrape = maxf(_scrape, b.vel.length() * 0.6)
		if w.bang > c.kg * 0.9 and w.age > 0.12 and w.bang_by != _bus: _second_hit(w)
		w.bang = 0.0
		# Runs into the rest of the traffic.
		if fast > 0.6:
			for o: Traffic.Car in g.traffic.cars:
				if o == c or not o.active or o.body or o.at.distance_squared_to(c.at) > pow((o.length + c.length) / 2 + 1.0, 2): continue
				var hit := overlap(c.at, c.yaw, c.length / 2 + 0.06, c.width / 2 + 0.06, o.at, o.yaw, o.length / 2, o.width / 2, c.vel - o.vel)
				if hit.is_empty(): continue
				var rel: float = (c.vel - o.vel).dot(hit[0])
				if rel < 0.3: continue
				var j := (1.0 + BOUNCE) * rel / (1.0 / c.kg + 1.0 / o.kg)
				var rider := Vector3(o.vel.x, 0, o.vel.y)
				var ow := release(o)
				var at := Vector3(hit[2].x, x.origin.y + 0.65, hit[2].y)
				_shove(ow, hit[0] * j, at)
				_shove(w, -hit[0] * j, at)
				harm_car(o, hit[2], hit[0] * j, rel, x.origin.y)
				harm_car(c, hit[2], -hit[0] * j, rel, x.origin.y)
				_noise(rel * 0.9, hit[2], at.y, hit[0])
				if rel > 2.0: _throw_rider(o, rider)
			_knock_people(c, fast)
			if fast > 1.5 and absf(x.origin.y - Route.height(c.s)) < 0.5: _drag(w, fast, dt)
		w.still = w.still + dt if fast < 0.2 and w.angular_velocity.length() < 0.15 else 0.0
		if absf(c.s - b.s) > 210.0: remove(w)
		elif w.still > 1.2: _rest(w)

## A wreck thrown against a wall, a pole or another wreck.
func _second_hit(w: Wreck) -> void:
	var c := w.car
	var v := w.bang / c.kg
	var j := w.bang_j
	if absf(j.normalized().y) > 0.75 and v < 3.5: return
	harm_car(c, Vector2(w.bang_at.x, w.bang_at.z), Vector2(j.x, j.z), v, w.bang_at.y - 0.65)
	_noise(v, Vector2(w.bang_at.x, w.bang_at.z), w.bang_at.y, Vector2(j.x, j.z).normalized())

## Skid marks, sparks and noise from something sliding along the road.
func _drag(w: Wreck, fast: float, dt: float) -> void:
	var c := w.car
	var near := clampf(18.0 / maxf(8.0, c.at.distance_to(g.bus.middle())), 0.0, 1.0)
	var up := w.global_basis.y.y
	if up > 0.8 and c.kg > 300.0:
		_skid = maxf(_skid, clampf(fast * 0.05, 0.0, 0.5) * near)
		for i in 4:
			var a: Array = Vehicles.AXLES[c.kind][i / 2]
			if a[0] == 0.0 and i % 2: continue
			var p := w.global_transform * Vector3(a[0] * (1.0 if i % 2 else -1.0), 0, a[2])
			_track("%d/%d" % [w.get_instance_id(), i], p, 0.17, clampf(fast * 0.09, 0.25, 0.75), c.s)
	else:
		_scrape = maxf(_scrape, fast * near)
		if randf() < dt * 30.0: burst("spark", w.global_position + Vector3(randf_range(-0.6, 0.6), 0.05, randf_range(-0.6, 0.6)), w.linear_velocity * 0.6 + Vector3(0, 1, 0), 0.3)

## Lays tyre marks between where a wheel was and where it is now.
func _track(key: String, p: Vector3, width: float, strength: float, near: float) -> void:
	var now := Time.get_ticks_msec()
	var was = _skids.get(key)
	if was == null or now - was[1] > 200 or was[0].distance_to(p) > 3.0:
		_skids[key] = [p, now]
		return
	was[1] = now
	var d := p - (was[0] as Vector3)
	d.y = 0.0
	if d.length() < 0.5: return
	marks.skid((p.x + was[0].x) / 2, (p.z + was[0].z) / 2, atan2(-d.x, -d.z), width, d.length(), strength, near)
	was[0] = p

## Comes to rest: a lightly damaged vehicle drives on after a moment, a bad one stays where it is.
func _rest(w: Wreck) -> void:
	var c := w.car
	var up := w.global_basis.y.y
	var off := absf(angle_difference(c.yaw, Route.yaw(c.s) + (PI if c.dir < 0 else 0.0)))
	var fit := not c.called and up > 0.97 and c.hurt < 5.0 and c.model.has(Vehicles.WHEEL_FL) and c.model.has(Vehicles.WHEEL_FR) and (c.model.rider or not c.kind in ["bike", "police_bike", "tuk"])
	if fit and c.mode_before == "rail" and off < 1.1 and absf(c.d) < 9.0 and w.still > 2.5 + c.hurt:
		if g.bus.middle().distance_to(c.at) < BusPhysics.HALF_LENGTH + c.length / 2 + 0.4 and overlap(g.bus.middle(), g.bus.yaw, BusPhysics.HALF_LENGTH + 0.2, BusPhysics.HALF_WIDTH + 0.15, c.at, c.yaw, c.length / 2 + 0.15, c.width / 2 + 0.15, Vector2.ZERO).size(): return
		c.mode = "rail"
		c.turn = angle_difference(Route.yaw(c.s) + (PI if c.dir < 0 else 0.0), c.yaw)
		c.v = 0.0
		c.stun = 0.3
		c.body = null
		wrecks.erase(w)
		w.queue_free()

func remove(w: Wreck) -> void:
	w.car.body = null
	w.car.active = false
	w.car.spoilt = true
	w.car.model.hide()
	wrecks.erase(w)
	w.queue_free()

# People

## The bus against everyone near it.
func _strike_people() -> void:
	var b := g.bus
	var fast := b.vel.length() + absf(b.omega) * 4.0
	for p: Person in g.people():
		if p.doll or p.role == "you": continue
		# People may use the doors of a standing bus.
		if fast < 0.3 and p.role in ["board", "leave"]: continue
		var at := Vector2(p.position.x, p.position.z)
		if at.distance_squared_to(b.middle()) > 45.0: continue
		var r := at - b.middle()
		var lx := r.dot(b.right())
		var lz := -r.dot(b.ahead())
		if absf(lx) > BusPhysics.HALF_WIDTH + 0.22 or absf(lz) > BusPhysics.HALF_LENGTH + 0.22: continue
		var gx := BusPhysics.HALF_WIDTH + 0.22 - absf(lx)
		var gz := BusPhysics.HALF_LENGTH + 0.22 - absf(lz)
		var v := b.at_point(at)
		var side := b.right() * (1.0 if lx >= 0.0 else -1.0)
		var end := b.ahead() * (-1.0 if lz > 0.0 else 1.0)
		var facing := gz / maxf(0.3, v.dot(end)) < gx / maxf(0.3, v.dot(side))
		var n := end if facing else side
		var push := v.dot(n)
		var closing := push + maxf(0.0, -p.vel().dot(n)) * 0.3
		if fast < 0.3 or closing < 1.4:
			# Slow enough to be pushed aside.
			var by := n * ((gz if facing else gx) + 0.02)
			p.position += Vector3(by.x, 0, by.y)
			if push > 0.5: g.nudged(p)
			continue
		var there := Vector3(at.x, b.y + 1.0, at.y)
		if facing and lz < 0.0:
			g.model.light.z = minf(1.0, g.model.light.z + (0.3 + closing * 0.05 if marks.blood else 0.0))
			g.model._all("light", g.model.light)
			if closing > 5.5: crack_screen(lx, closing > 13.0)
			harm_bus(at, -b.ahead(), minf(closing * 0.35, 3.2), 1.05, true, closing * 0.12)
		knock_down(p, Vector3(v.x, 0, v.y), Vector3(n.x, 0, n.y), closing, there)
		b.knock(-n * minf(75.0 * closing, 900.0), at)
		g.hit_person(p, closing)

func _knock_people(c: Traffic.Car, fast: float) -> void:
	if fast < 2.0: return
	for p: Person in g.people():
		if p.doll or p.role == "you": continue
		var at := Vector2(p.position.x, p.position.z)
		if at.distance_squared_to(c.at) > 12.0: continue
		var hit := overlap_post(c.at, c.yaw, c.length / 2, c.width / 2, at, 0.25, c.vel)
		if hit.is_empty(): continue
		knock_down(p, Vector3(c.vel.x, 0, c.vel.y), Vector3(hit[0].x, 0, hit[0].y), fast, Vector3(at.x, p.position.y + 0.9, at.y))
		g.hit_person(p, fast)

## Turns someone into a ragdoll, thrown with what hit them.
func knock_down(p: Person, carried: Vector3, n: Vector3, hit: float, at: Vector3) -> void:
	p.stop()
	p.ap.active = false
	# Limbs are placed in the world directly, so nothing else may smooth the movement.
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var doll := Ragdoll.new()
	p.doll = doll
	var up := clampf(hit * 0.16, 0.2, 2.4)
	var me := Vector3(p.vel().x, 0, p.vel().y)
	doll.fall(p, self, me.lerp(carried, 0.92), n * hit * 0.18 + Vector3(0, up, 0), Vector3(randf_range(-1, 1), randf_range(-1.5, 1.5), randf_range(-1, 1)) * clampf(hit * 0.35, 0.5, 3.5) + Vector3.UP.cross(n) * minf(hit * 0.25, 2.2))
	var bad := hit > 5.0
	down.append({"p": p, "doll": doll, "hurt": hit, "bad": bad, "from": Vector2(at.x, at.z), "wait": randf_range(2.5, 5.0), "pooled": false, "up": 0.0, "moan": randf_range(2.0, 4.0)})
	sfx("thud%d" % randi_range(1, 3), at, clampf(0.35 + hit * 0.07, 0.4, 1.0))
	if hit > 2.4:
		sfx("splat%d" % randi_range(1, 3), at, 0.4)
		bleed(at, carried * 0.55 + n * hit * 0.25, clampf(hit / 9.0, 0.3, 1.0))
		p.stain(clampf(hit * 0.065, 0.2, 0.62) if marks.blood else 0.0)
		var yaw := atan2(-carried.x, -carried.z) if carried.length() > 0.5 else 0.0
		for i in clampi(int(hit * 0.55), 1, 6):
			var k := carried * randf_range(0.02, 0.34)
			marks.splash(at.x + k.x + randf_range(-0.5, 0.5), at.z + k.z + randf_range(-0.5, 0.5), yaw, clampf(hit * 0.16, 0.5, 1.9) * randf_range(0.5, 1.1), g.bus.s)

func bleed(at: Vector3, fly: Vector3, size: float) -> void:
	if not marks.blood: return
	burst("blood", at, fly, size)
	burst("mist", at, fly * 0.6, size)

func _run_people(dt: float) -> void:
	for e in down.duplicate():
		# Checked before it gets a type: a person who is gone cannot be assigned to one.
		if not is_instance_valid(e.p) or not is_instance_valid(e.doll):
			down.erase(e)
			continue
		var p: Person = e.p
		var doll: Ragdoll = e.doll
		if e.up > 0.0:
			_get_up(e, dt)
			continue
		var bang := doll.step(dt)
		var c := doll.chest()
		var q := Route.project(c.x, c.z, g.bus.s)
		var low := c.y - Route.height(q.x) < 0.6
		p.position = Vector3(c.x, Route.height(q.x) + Marks.ground(q.x, q.y), c.z)
		p.s = q.x
		p.d = q.y
		p.lit(g.world.street(q.x, q.y))
		var v := doll.speed()
		if bang > 2.2 and low:
			sfx("thud%d" % randi_range(1, 3), c, clampf(bang * 0.08, 0.2, 0.7))
			if e.hurt > 3.0 and bang > 3.0: marks.splash(c.x, c.z, atan2(-v.x, -v.z), randf_range(0.5, 1.2), g.bus.s)
		if e.hurt > 3.5 and low and v.length() > 1.2:
			var here := Vector2(c.x, c.z)
			if here.distance_to(e.from) > 0.75:
				marks.smear((here.x + e.from.x) / 2, (here.y + e.from.y) / 2, atan2(-v.x, -v.z), minf(1.3, here.distance_to(e.from)) * 1.25, g.bus.s)
				e.from = here
		if doll.bodies.size(): continue
		if not e.pooled:
			e.pooled = true
			if e.hurt > 3.2:
				var h := doll.head()
				marks.pool(lerpf(c.x, h.x, 0.6), lerpf(c.z, h.z, 0.6), clampf(e.hurt * 0.2, 0.7, 2.3), 14.0, g.bus.s)
				p.stain(minf(0.95, p.look.y + 0.2) if marks.blood else 0.0)
		e.wait -= dt
		e.moan -= dt
		if e.hurt < 9.0 and e.moan < 0.0:
			e.moan = randf_range(7.0, 14.0)
			g.shout_at(p, ["ow_w"] if p.who.contains("Female") else ["ow_leg", "ow_help"], 0.8)
		if not e.bad and e.wait < 0.0:
			# Not badly hurt: gets back on their feet.
			e.up = 0.001
			p.ap.active = true
			p.rotation.y = atan2(doll._at[1].basis.y.x, doll._at[1].basis.y.z)
			p.play("kneel", 0.0)

func _get_up(e: Dictionary, dt: float) -> void:
	var p: Person = e.p
	e.up += dt
	e.doll.influence = 1.0 - smoothstep(0.0, 1.3, e.up)
	if e.up > 2.6: p.play("idle", 0.7)
	if e.up > 3.4:
		p.skel.remove_child(e.doll)
		e.doll.queue_free()
		p.doll = null
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		p.reset_physics_interpolation()
		down.erase(e)
		g.got_up(p)

## Whoever was riding goes on flying when the bike stops.
func _throw_rider(c: Traffic.Car, was: Vector3) -> void:
	var m := c.model
	if m.rider == null: return
	var x := m.rider.global_transform.orthonormalized()
	m.rider.queue_free()
	m.rider = null
	var p := Person.new()
	g.crowd.add_child(p)
	p.setup(m.who, x.origin, 0.0)
	p.global_transform = x
	p.role = "rider"
	p.play("sit", 0.0)
	p.ap.advance(0.1)
	if c.kind != "tuk" and m.has(Vehicles.EXTRA):
		m.lose(Vehicles.EXTRA)
		var hm := MB.new(true)
		Vehicles.helmet(hm, Vector3.ZERO, "f2f3f4" if c.kind == "police_bike" else "b01717")
		var ba := BoneAttachment3D.new()
		ba.bone_name = "Bip01 Head"
		p.skel.add_child(ba)
		var hn := hm.node(ba, false, 80.0)
		hn.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), Vector3(0.08, 0.015, 0))
	g.crowd.others.append(p)
	var now := c.body.linear_velocity if c.body else was
	var hit := (now - was).length()
	knock_down(p, was.lerp(now, 0.55), (now - was).normalized(), maxf(2.0, hit * 0.75), x * Vector3(0, 0.9, 0))
	g.hit_person(p, hit * 0.75)

# Bits and pieces

func _run_loose(dt: float) -> void:
	for e in _loose.duplicate():
		var r: RigidBody3D = e.r
		e.t += dt
		var v := r.linear_velocity
		if (v - e.v).length() > 2.0 and e.t > 0.1 and e.get("last", -1.0) < e.t - 0.25:
			e.last = e.t
			sfx("pole" if e.has("pole") else "debris%d" % randi_range(1, 3), r.global_position, clampf((v - e.v).length() * 0.1, 0.15, 0.8) * e.loud)
			if v.length() > 2.0: burst("spark", r.global_position, v * 0.5, 0.2)
		e.v = v
		if v.length() < 0.15 and e.t > 2.0 and not r.freeze: r.freeze = true
		if Vector2(r.global_position.x, r.global_position.z).distance_to(g.bus.middle()) > 160.0 or r.global_position.y < g.bus.y - 25.0:
			_loose.erase(e)
			r.queue_free()

## Black marks and squeal when the bus itself brakes hard or slides.
func _tyres(_dt: float) -> void:
	var b := g.bus
	if b.kmh < 9.0 and absf(b.side) < 1.0: return
	var hard := clampf((b.pressure - 0.72) * 3.0, 0.0, 1.0) * clampf(b.kmh / 30.0, 0.0, 1.0)
	var slide := clampf(absf(b.side) * 0.35 + absf(b.spin) * 0.9, 0.0, 1.0)
	var k := maxf(hard, slide)
	if k < 0.15 or g.opts.rain: return
	_skid = maxf(_skid, k * 0.5)
	var x := g.model.global_transform
	for q in [[-1.0, 3.1], [1.0, 3.1], [-1.03, -2.5], [1.03, -2.5]]: _track("bus%s" % [q], x * Vector3(q[0], 0, q[1]), 0.34 if q[1] > 0 else 0.26, k * 0.7, b.s)

func _smoke_on(on: Node3D, at: Vector3, kind: String) -> void:
	if on == null or _smoke.size() > 3: return
	var e := _emitter(kind)
	on.add_child(e)
	e.position = at
	e.emitting = true
	_smoke.append(e)
	e.tree_exited.connect(func() -> void: _smoke.erase(e))
	get_tree().create_timer(18.0 if kind == "steam" else 40.0).timeout.connect(func() -> void: if is_instance_valid(e): e.emitting = false)

func bus_smoke(on: bool) -> void:
	if not _fx.has("engine"):
		if not on: return
		_fx.engine = _emitter("smoke")
		g.model.body.add_child(_fx.engine)
		_fx.engine.position = Vector3(0, 1.0, -BusPhysics.HALF_LENGTH)
	_fx.engine.emitting = on

## Makes one emitter of each kind beforehand, so the first crash does not stutter.
func ready_effects() -> void:
	for kind in ["glass", "bits", "spark", "blood", "drip", "mist", "dust"]:
		var e := _emitter(kind)
		add_child(e)
		_fx[kind] = [e]

## A short burst of something. Emitters are kept and used again.
func burst(kind: String, at: Vector3, fly: Vector3, size: float) -> void:
	if at.distance_squared_to(g.cam.global_position) > 10000.0: return
	if not _fx.has(kind): _fx[kind] = []
	var pool: Array = _fx[kind]
	var e: CPUParticles3D
	for q: CPUParticles3D in pool: if not q.emitting: e = q
	if e == null:
		if pool.size() >= 4: e = pool[randi() % 4]
		else:
			e = _emitter(kind)
			add_child(e)
			pool.append(e)
	e.global_position = at
	var full: int = e.get_meta("full")
	e.amount = maxi(3, int(full * clampf(size, 0.15, 1.3)))
	var v := fly.length()
	e.direction = (fly.normalized() if v > 0.2 else Vector3.ZERO) + Vector3(0, 0.45, 0)
	var top: float = e.get_meta("speed")
	e.initial_velocity_min = v * 0.35 + top * 0.15
	e.initial_velocity_max = v * 1.05 + top
	e.restart()

func _emitter(kind: String) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.emitting = false
	e.one_shot = true
	e.explosiveness = 0.96
	e.local_coords = false
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hard := kind in ["glass", "bits", "blood", "drip", "spark"]
	var full := 40
	var top := 4.0
	var size := Vector2(0.05, 0.05)
	if hard:
		e.gravity = Vector3(0, -9.8, 0)
		e.particle_flag_rotate_y = false
		e.angle_max = 360.0
		e.spread = 55.0
	match kind:
		"glass": full = 70; e.lifetime = 1.1; e.color = Color(0.72, 0.84, 0.86); size = Vector2(0.045, 0.035); e.scale_amount_min = 0.4; e.scale_amount_max = 1.5; top = 4.5
		"bits": full = 26; e.lifetime = 1.3; e.color = Color(0.09, 0.09, 0.1); size = Vector2(0.11, 0.05); e.scale_amount_min = 0.4; e.scale_amount_max = 1.7; top = 4.0
		"spark": full = 46; e.lifetime = 0.45; e.color = Color(7.0, 3.6, 1.0); size = Vector2(0.035, 0.035); e.scale_amount_min = 0.5; e.scale_amount_max = 1.4; top = 6.0; e.spread = 40.0
		"blood": full = 80; e.lifetime = 0.8; e.color = Color(0.16, 0.005, 0.005); size = Vector2(0.05, 0.05); e.scale_amount_min = 0.35; e.scale_amount_max = 1.7; top = 3.2; e.spread = 48.0
		"drip": full = 60; e.lifetime = 0.7; e.color = Color(0.2, 0.005, 0.005); size = Vector2(0.014, 0.014); e.scale_amount_min = 0.4; e.scale_amount_max = 1.4; top = 1.8; e.spread = 40.0
		"mist": full = 9; e.lifetime = 0.5; e.color = Color(0.22, 0.01, 0.01, 0.42); size = Vector2(0.7, 0.7); e.gravity = Vector3(0, -2, 0); e.spread = 60.0; top = 1.4
		"dust": full = 16; e.lifetime = 1.7; e.color = Color(0.52, 0.47, 0.4, 0.34); size = Vector2(1.1, 1.1); e.gravity = Vector3(0, 0.25, 0); e.spread = 80.0; top = 2.0; e.damping_min = 1.0; e.damping_max = 2.0
		"smoke", "steam":
			full = 26 if kind == "smoke" else 18
			e.lifetime = 2.8
			e.one_shot = false
			e.explosiveness = 0.0
			e.color = Color(0.12, 0.12, 0.125, 0.4) if kind == "smoke" else Color(0.86, 0.88, 0.9, 0.24)
			size = Vector2(0.8, 0.8)
			e.gravity = Vector3(0.25, 0.9, 0.1)
			e.direction = Vector3.UP
			e.spread = 25.0
			e.initial_velocity_min = 0.4
			e.initial_velocity_max = 1.2
	if not hard:
		# Clouds swell and fade.
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.35)); grow.add_point(Vector2(1, 1.0))
		e.scale_amount_curve = grow
		e.scale_amount_min = 0.8
		e.scale_amount_max = 2.0
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]) if not hard else PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	e.color_ramp = fade
	var q := QuadMesh.new()
	q.size = size
	e.mesh = q
	if hard and kind != "spark":
		if not Mats._c.has("bit"):
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.2
			m.metallic_specular = 0.6
			Mats._c.bit = m
		e.material_override = Mats._c.bit
	else: e.material_override = Mats.shared("puff")
	e.set_meta("full", full)
	e.set_meta("speed", top)
	e.amount = full
	return e

func _noise(hit: float, p: Vector2, y: float, n: Vector2) -> void:
	var at := Vector3(p.x, y, p.y)
	var name := "crash_small%d" % randi_range(1, 2)
	if hit > 6.0: name = "crash_big%d" % randi_range(1, 3)
	elif hit > 2.6: name = "crash_mid%d" % randi_range(1, 2)
	if _quiet <= 0.0 or hit > 2.6:
		_quiet = 0.18
		sfx(name, at, clampf(0.25 + hit * 0.1, 0.3, 1.0))
	if hit > 1.5: burst("bits", at, Vector3(n.x, 0.6, n.y) * hit * 0.35, clampf(hit / 9.0, 0.2, 1.0))
	if hit > 3.0:
		burst("spark", at, Vector3(n.x, 0.5, n.y) * hit * 0.3, clampf(hit / 9.0, 0.3, 1.0))
		burst("dust", at - Vector3(0, 0.4, 0), Vector3(n.x, 0.2, n.y), clampf(hit / 9.0, 0.3, 1.0))

func sfx(name: String, at: Vector3, vol: float) -> void:
	if g.sound: g.sound.play(name, vol * clampf(14.0 / maxf(10.0, at.distance_to(g.cam.global_position)), 0.04, 1.0), randf_range(0.92, 1.07))
