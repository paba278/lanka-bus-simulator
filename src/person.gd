class_name Person
extends Node3D
## Someone who stands, waits, or walks and runs to places.

var who := ""
var target = null
var speed := 1.4
var pace := "walk"
var on_arrive := Callable()
var body: Node3D
var mesh: MeshInstance3D
var skel: Skeleton3D
var ap: AnimationPlayer
var arms: Arms
var idle := "idle"
## Street light, blood, no head (for the driver's own view), a number of their own.
var look := Vector4.ZERO
## Set while the physics has the body.
var doll: Ragdoll
var role := ""
## For the crowd: what they are doing and for how long, their place on the route, how easily they take fright.
var mood := "walk"
var clock := 0.0
var s := 0.0
var d := 0.0
var along := 1.0
var nerve := 0.7
var alarm := 0.0
var cool := 0.0
var home := Vector3.ZERO
var _v := Vector2.ZERO
var _now := ""
var _owed := 0.0
var _skip := 0

func setup(name_: String, at: Vector3, face: float) -> Person:
	who = name_
	body = People.make(who)
	add_child(body)
	ap = body.get_node("AP")
	skel = body.get_node("Skeleton3D")
	mesh = skel.get_node("M")
	mesh.visibility_range_end = 130.0
	position = at
	rotation.y = face
	idle = "idle" if randf() < 0.5 else "idle2"
	speed = randf_range(1.25, 1.6)
	look.w = randf()
	if not who.begins_with("Police"): scale = Vector3.ONE * randf_range(0.94, 1.0)
	play(idle)
	ap.seek(randf() * 5.0, true)
	return self

func pose_arms() -> Arms:
	if arms == null:
		arms = Arms.new()
		skel.add_child(arms)
	return arms

func shade(v: Vector4) -> void:
	if v == look: return
	look = v
	mesh.set_instance_shader_parameter("look", v)
func lit(v: float) -> void:
	if absf(v - look.x) > 0.03: shade(Vector4(v, look.y, look.z, look.w))

func stain(by: float) -> void: shade(Vector4(look.x, maxf(look.y, by), look.z, look.w))
func vel() -> Vector2: return _v
func flat() -> Vector2: return Vector2(position.x, position.z)

func play(a: String, blend := 0.25) -> void:
	if a == _now: return
	_now = a
	var clip := ap.get_animation(a)
	ap.play(a, blend, speed / clip.get_meta("speed") if clip.has_meta("speed") else 1.0)

func walk(to: Vector3, then := Callable(), how := "walk") -> void:
	target = to
	on_arrive = then
	pace = how
	# Run at the speed the legs were filmed at, so feet do not slide.
	if how != "walk": speed = ap.get_animation(how).get_meta("speed") * randf_range(0.92, 1.08)

func stop(pose := "") -> void:
	target = null
	_v = Vector2.ZERO
	on_arrive = Callable()
	if pose != "": idle = pose
	play(idle)

func face(at: Vector3, dt: float, rate := 6.0) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(position.x - at.x, position.z - at.z), minf(1.0, dt * rate))

func step(dt: float) -> void:
	if target == null or doll: return
	play(pace)
	var to: Vector3 = target
	var off := Vector2(to.x - position.x, to.z - position.z)
	var dist := off.length()
	var go := speed * dt
	if dist <= go:
		position = to
		target = null
		_v = Vector2.ZERO
		play(idle)
		var f := on_arrive
		on_arrive = Callable()
		if f.is_valid(): f.call()
		return
	_v = off / dist * speed
	position.x += _v.x * dt
	position.z += _v.y * dt
	position.y += (to.y - position.y) * minf(1.0, go / dist * 3.0)
	rotation.y = lerp_angle(rotation.y, atan2(-off.x, -off.y), minf(1.0, dt * 9.0))

## People far away move their limbs less often, which nobody can see but the processor can.
func _process(dt: float) -> void:
	_owed += dt
	_skip -= 1
	if _skip > 0 or not is_visible_in_tree(): return
	var c := get_viewport().get_camera_3d()
	var far := c.global_position.distance_squared_to(global_position) if c else 0.0
	_skip = 1 if far < 500.0 else (2 if far < 2500.0 else (4 if far < 17000.0 else 20))
	if ap.active: ap.advance(_owed)
	_owed = 0.0
