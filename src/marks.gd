class_name Marks
extends Node3D
## Flat things on the road: blood, skid marks, leaks, broken glass and soft shadows; at night also pools of headlight and halos.

const MAX := 600
const RED := Color(0.17, 0.0035, 0.0012)

var world: World
var blood := true
var _mm: MultiMesh
var _next := 0
var _growing := []
var _data := PackedColorArray()
var _shade: MultiMesh
var _glow: MultiMesh
var _n := 0
var _k := 0

func _layer(count: int, mat: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000)
	for i in count: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -500, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Mats.shared(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mm = _layer(MAX, "mark")
	_data.resize(MAX)
	_shade = _layer(90, "mark")
	_glow = _layer(200, "beam")

## Lies flat on the road however it slopes.
static func flat(at: Vector3, s: float, yaw: float, size: Vector2, lift := 0.02) -> Transform3D:
	var h := Route.yaw(s)
	var n := (Vector3.UP - Vector3(-sin(h), 0, -cos(h)) * Route.slope(s)).normalized()
	var z := Vector3(sin(yaw), 0, cos(yaw))
	z = (z - n * z.dot(n)).normalized()
	return Transform3D(Basis(n.cross(z) * size.x, n, z * size.y), at + n * lift)

## Height of whatever a mark lies on: road or pavement.
static func ground(s: float, d: float) -> float:
	if absf(d) > 7.03:
		if Route.yard(s, d) and d < -10.6: return Route.YARD_Y + (0.15 if Route.platform(s, d) else 0.0)
		for i in Route.MANNED: if absf(Route.CROSSINGS[i] + Route.SIDE_ROAD - s) < Route.SIDE_HALF: return 0.015
		return Route.kerb(s) if absf(d) < 10.6 else maxf(Route.terrain(s, d), 0.0) + 0.1
	return 0.0

func put(shape: String, x: float, z: float, yaw: float, size: Vector2, color: Color, spread := 1.0, shine := 0.0, near := 0.0) -> int:
	var q := Route.project(x, z, near)
	var i := _next
	_next = (_next + 1) % MAX
	_growing = _growing.filter(func(e: Array) -> bool: return e[0] != i)
	var at := Vector3(x, Route.height(q.x) + ground(q.x, q.y), z)
	_mm.set_instance_transform(i, flat(at, q.x, yaw, size, 0.012 + (i % 40) * 0.0004))
	_mm.set_instance_color(i, color)
	_data[i] = Color(Atlas.MARK[shape], spread, shine, world.street(q.x, q.y) * 0.8)
	_mm.set_instance_custom_data(i, _data[i])
	return i

## Blood on the road: a splash thrown the way the blow went.
func splash(x: float, z: float, yaw: float, size: float, near: float) -> void:
	if blood: put("splat%d" % (randi() % 4), x, z, yaw + PI + randf_range(-0.35, 0.35), Vector2(size * randf_range(0.75, 1.0), size * randf_range(1.0, 1.5)), Color(RED, 0.93), 1.0, 0.75, near)
func smear(x: float, z: float, yaw: float, length: float, near: float) -> void:
	if blood: put("smear", x, z, yaw, Vector2(randf_range(0.28, 0.42), length), Color(RED, 0.75), 1.0, 0.5, near)
## A pool that keeps spreading for a while.
func pool(x: float, z: float, size: float, secs: float, near: float) -> void:
	if not blood: return
	var i := put("pool%d" % (randi() % 2), x, z, randf() * TAU, Vector2(size, size * randf_range(0.75, 1.0)), Color(RED, 0.97), 0.02, 0.9, near)
	_growing.append([i, 0.02, randf_range(0.72, 0.9), 0.9 / secs])

func skid(x: float, z: float, yaw: float, width: float, length: float, strength: float, near: float) -> void:
	put("tyre", x, z, yaw, Vector2(width, length * 1.06), Color(0.012, 0.012, 0.013, strength), 1.0, 0.0, near)
func leak(x: float, z: float, size: float, near: float) -> void:
	var i := put("pool%d" % (randi() % 2), x, z, randf() * TAU, Vector2(size, size), Color(0.012, 0.013, 0.01, 0.8), 0.02, 0.85, near)
	_growing.append([i, 0.02, 0.8, 0.05])
func shards(x: float, z: float, size: float, near: float) -> void:
	put("glass", x, z, randf() * TAU, Vector2(size, size), Color(0.62, 0.7, 0.72, 0.85), 1.0, 0.7, near)

func step(dt: float) -> void:
	for e in _growing.duplicate():
		# Fast at first, then slower and slower.
		e[1] = minf(e[2], e[1] + e[3] * dt * (1.15 - e[1] / e[2]))
		_data[e[0]].g = e[1]
		_mm.set_instance_custom_data(e[0], _data[e[0]])
		if e[1] >= e[2] * 0.995: _growing.erase(e)

## Shadows and lights are laid out afresh every tick: begin, then shadow and beam for each vehicle, then finish.
func begin() -> void:
	_n = 0
	_k = 0
func shadow(at: Transform3D, s: float, length: float, width: float, strength: float) -> void:
	if _n >= _shade.instance_count: return
	var yaw := atan2(at.basis.z.x, at.basis.z.z)
	_shade.set_instance_transform(_n, flat(Vector3(at.origin.x, Route.height(s), at.origin.z), s, yaw, Vector2(width * 1.35, length * 1.12), 0.008))
	_shade.set_instance_color(_n, Color(0, 0, 0, strength))
	_shade.set_instance_custom_data(_n, Color(Atlas.MARK.shadow, 1, 0, 0))
	_n += 1
## Headlight on the road and the glare around each lamp. at faces the way the vehicle does.
func beam(at: Transform3D, s: float, front: Vector3, strength := 1.0) -> void:
	if _k + 3 > _glow.instance_count: return
	var yaw := atan2(at.basis.z.x, at.basis.z.z)
	var c := at * Vector3(0, 0, front.z - 7.5)
	_glow.set_instance_transform(_k, flat(Vector3(c.x, Route.height(Route.project(c.x, c.z, s).x), c.z), s, yaw, Vector2(5.5, 15.0), 0.03))
	_glow.set_instance_color(_k, Color(1.0, 0.93, 0.78, 0.16 * strength))
	_glow.set_instance_custom_data(_k, Color(Atlas.MARK.beam, 0, 0, 0))
	_k += 1
	for sd in ([-1.0, 1.0] if front.x > 0.0 else [0.0]):
		_glow.set_instance_transform(_k, Transform3D(Basis().scaled(Vector3.ONE * 1.5), at * Vector3(sd * front.x, front.y, front.z - 0.05)))
		_glow.set_instance_color(_k, Color(1.0, 0.94, 0.8, 0.55 * strength))
		_glow.set_instance_custom_data(_k, Color(Atlas.MARK.halo, 0, 0, 0))
		_k += 1
func finish() -> void:
	_shade.visible_instance_count = _n
	_glow.visible_instance_count = _k
