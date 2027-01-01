class_name World
extends Node3D
## The city along the route laid out by Route: ground, buildings, street furniture, signals, weather, and what is solid enough to crash into.

const CHUNK := 100.0
const CELL := 50.0
const LAMP_GAP := 40.0
const LAMP_D := -7.6
const TONES := ["efe6d2", "dcd3c4", "cfe0dc", "f0d9b8", "e3c1ae", "d7dde6", "f3efe4", "c9d3b8", "e9cf8e", "b9d0de", "e8b89c"]
const AWNINGS := ["a3262a", "1f5b8f", "2d7043", "c78a1e", "6d3a74"]

## Something fixed that vehicles hit: a box, or a round post when hw is 0.
class Solid:
	var kind := "wall"
	var at := Vector2.ZERO
	var yaw := 0.0
	var hl := 1.0       # half length along its own z, or the radius of a post
	var hw := 0.0
	var h := 3.0
	var y := 0.0
	var s := 0.0
	var gone := false
	var node: Node3D     # what falls over when it breaks
	var id := -1

var env := Environment.new()
var sun := DirectionalLight3D.new()
var time_of_day := "morning"
var raining := false
var officers := {}
var trap_officers := []
var solids := {}
## Parked vehicles: [kind, colour, s, d, turn].
var parking := []
var dark := []
var _signals := []
var _rain: GPUParticles3D
var _posts := {}
var _halos: MultiMesh
var _chunks := {}
var _bodies := {}
var _r := RandomNumberGenerator.new()
var _floor: MeshInstance3D
var _city := false

func _pick(a: Array):
	return a[_r.randi() % a.size()]

func solid(kind: String, s: float, d: float, hs: float, hd: float, h: float, turn := 0.0, y := 0.0) -> Solid:
	var o := Solid.new()
	var p := Route.place(s, d, y)
	o.kind = kind; o.at = Vector2(p.x, p.z); o.yaw = Route.yaw(s) + turn; o.hl = hs; o.hw = hd; o.h = h; o.y = p.y; o.s = s
	for c in range(floori((s - hs - 1.0) / CELL), floori((s + hs + 1.0) / CELL) + 1):
		if not solids.has(c): solids[c] = []
		solids[c].append(o)
	return o

func near_solids(s: float, reach := 9.0) -> Array:
	var o := []
	for c in range(floori((s - reach) / CELL), floori((s + reach) / CELL) + 1): o += solids.get(c, [])
	return o

## Milliseconds each part of the city took to build.
var laps := {}
var _lap_at := 0
func _lap(n: String) -> void:
	var t := Time.get_ticks_msec()
	if n: laps[n] = laps.get(n, 0) + t - _lap_at
	_lap_at = t

func build(city := true) -> void:
	_lap("")
	_r.seed = 1234
	_city = city
	_sky()
	for i in Route.CROSSINGS.size(): _signal(i)
	_lap("sky, signals")
	_people()
	_guards()
	_lap("people")
	var a := Route.S_MIN
	while a < Route.S_MAX:
		var base := MB.new()
		var near := MB.new()
		if city: _ground(base, a, a + CHUNK)
		_lap("ground")
		_buildings(base, near, a, a + CHUNK, city)
		_lap("buildings")
		if city:
			_furniture(near, a, a + CHUNK)
			_lap("furniture")
			_lamps_near(base.node(self, true, 1000.0), a)
			_lamps_near(near.node(self, true, 260.0), a)
			_lap("to meshes")
		a += CHUNK
	for i in range(1, Route.STOPS.size()): _stop(i)
	_stand(city)
	_barriers()
	_posts_build()
	if not city:
		_limits()
		return
	_lap("stops, posts")
	_markings()
	_side_roads()
	_lap("side roads")
	_landmarks()
	_lap("landmarks")
	_trees()
	_lap("trees")
	_bridge()
	_coast()
	_shrine()
	_limits()
	var m := MB.new().use(Mats.flat("far", Color("4d5e38"), 1.0))
	m.quad(Vector3(-3000, 0, 3000), Vector3(3000, 0, 3000), Vector3(3000, 0, -3000), Vector3(-3000, 0, -3000))
	_floor = m.node(self, false)

## Tells a block about the street lamps that light it.
func _lamps_near(n: GeometryInstance3D, a: float) -> void:
	# Lit shop fronts brighten the pavement in front of them.
	n.set_instance_shader_parameter("lit", Vector4(0, 0, 0, 0.55 if Route.dense(a + 50.0) else 0.08))
	var k := ceili((a - 10.0) / LAMP_GAP)
	for i in 3:
		var s := (k + i) * LAMP_GAP
		var p := Route.place(s, LAMP_D, 7.6)
		var on := s < a + CHUNK + 10.0 and s < Route.S_MAX - 30.0
		n.set_instance_shader_parameter("lamp_" + "abc"[i], Vector4(p.x, p.y, p.z, 2.2 if on else 0.0))
		if on:
			var key := k + i
			if not _chunks.has(key): _chunks[key] = []
			_chunks[key].append([n, "lamp_" + "abc"[i], p])

## How brightly the street lamps light something on the road at night.
func street(s: float, d: float) -> float:
	if time_of_day != "night": return 0.0
	var k := roundf(s / LAMP_GAP)
	if k in dark: return 0.08
	var q := (d - LAMP_D) * (d - LAMP_D) + (s - k * LAMP_GAP) * (s - k * LAMP_GAP)
	return 0.10 + 1.5 / pow(1.0 + q * 0.012, 1.6)

func _sky() -> void:
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.shadow_bias = 0.09
	sun.shadow_normal_bias = 2.2
	add_child(sun)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ShaderMaterial.new()
	env.sky.sky_material.shader = load("res://shaders/sky.gdshader")
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	_rain = GPUParticles3D.new()
	_rain.amount = 5000
	_rain.lifetime = 1.0
	_rain.local_coords = false
	# It follows the camera, which moves with every picture drawn.
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 4, 24)
	pm.direction = Vector3(0.05, -1, 0)
	pm.spread = 1.0
	pm.initial_velocity_min = 17.0
	pm.initial_velocity_max = 21.0
	_rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.75)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.86, 0.91, 0.96, 0.36)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	_rain.draw_pass_1 = q
	_rain.emitting = false
	add_child(_rain)

## Changes time and weather without rebuilding the city.
func set_mood(time: String, rain: bool) -> void:
	time_of_day = time
	raining = rain
	var night := time == "night"
	var mood := "night" if night else ("rain" if rain else ("sunset" if time == "evening" else "day"))
	env.sky.sky_material.set_shader_parameter("pic", Mats.tex("sky/%s.hdr" % mood))
	# Matches the sun painted in each sky: [compass turn, elevation, colour, strength, sky, ambient, exposure].
	var k: Array = {
		"day": [0.595, 48.0, Color("fff0dc"), 2.3, 1.55, 1.0, 1.15],
		"sunset": [0.6, 9.0, Color("ffb27a"), 2.0, 0.55, 1.2, 1.1],
		"rain": [0.582, 50.0, Color("dfe8f0"), 0.35, 0.95, 1.55, 1.25],
		"night": [0.783, 55.0, Color("9db4e0"), 0.2, 0.05, 1.6, 1.3]}[mood]
	var az: float = k[0] * TAU
	var el := deg_to_rad(k[1])
	sun.look_at_from_position(Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)), Vector3.ZERO)
	sun.light_color = k[2]
	sun.light_energy = k[3]
	env.background_energy_multiplier = k[4]
	env.ambient_light_energy = k[5]
	env.ambient_light_color = Color("7f8fb8")
	env.ambient_light_sky_contribution = 0.3 if night else 1.0
	if night: env.ambient_light_energy = 0.34
	env.tonemap_exposure = k[6]
	env.fog_density = 0.0045 if rain else (0.0014 if night else 0.0011)
	env.fog_light_color = {"day": Color("b4c6d6"), "sunset": Color("d9a581"), "rain": Color("9aa5ad"), "night": Color("1b1c27")}[mood]
	# The sky takes on the colour of the fog near the horizon.
	var f: Color = env.fog_light_color.srgb_to_linear() / float(k[4])
	env.sky.sky_material.set_shader_parameter("haze", Vector3(f.r, f.g, f.b))
	env.sky.sky_material.set_shader_parameter("amount", {"day": 0.9, "sunset": 0.5, "rain": 0.8, "night": 0.75}[mood])
	env.sky.sky_material.set_shader_parameter("falloff", {"day": 6.5, "sunset": 9.0, "rain": 5.0, "night": 5.0}[mood])
	env.fog_sky_affect = 0.6 if rain else 0.15
	env.fog_aerial_perspective = 0.3 if mood == "day" else 0.0
	_rain.emitting = rain
	_rain.visible = rain
	# Soft blobs under vehicles take over where the sun casts no sharp shadow.
	sun.shadow_enabled = mood in ["day", "sunset"]
	Mats.set_mood(night, rain)
	if _posts.has("halo"): _posts.halo.visible = night

func _ground(m: MB, a: float, b: float) -> void:
	if not Route.info.express.is_empty():
		# Pieces of the expressway and of ordinary road are laid separately.
		var at: Array = [a]
		for q in Route.info.express: for e: float in q: if e > a and e < b: at.append(e)
		at.append(b)
		if at.size() > 2:
			for i in at.size() - 1: _ground_part(m, at[i], at[i + 1])
			_country(m, a, b)
			return
	_ground_part(m, a, b)
	_country(m, a, b)

func _ground_part(m: MB, a: float, b: float) -> void:
	if Route.express((a + b) / 2.0):
		m.use(Mats.shared("road"), Color(1, 0, 1)).ribbon(a, b, -10.62, 10.62, 0.0, 0.0, 1.0)
		m.use(Mats.photo("concrete"), Color("a09a8e"))
		m.ribbon(a, b, -10.64, -10.62, -1.3, 0.0, 2.0)
		m.ribbon(a, b, 10.62, 10.64, 0.0, -1.3, 2.0)
		# The barrier between the carriageways.
		var n := maxi(1, roundi((b - a) / 10.0))
		var len_ := (b - a) / n
		for i in n:
			var mid := a + (i + 0.5) * len_
			m.xf = Route.frame(mid, 0.0)
			m.use(Mats.photo("concrete"), Color("d9d6cc"))
			m.box(Vector3(0, 0.14, 0), Vector3(0.62, 0.28, len_ + 0.04), 2.0)
			m.box(Vector3(0, 0.6, 0), Vector3(0.24, 0.72, len_ + 0.04), 2.0)
			m.use(Mats.flat("cat", Color("f0b71c"), 0.4)).box(Vector3(0, 1.0, 0), Vector3(0.06, 0.1, 0.12))
		m.xf = Transform3D()
		return
	m.use(Mats.shared("road")).ribbon(a, b, -Route.ROAD_HALF, Route.ROAD_HALF, 0.0, 0.0, 1.0)
	# Pavement, leaving gaps where side roads join.
	var cuts := [a]
	for i in Route.MANNED:
		var c: float = Route.CROSSINGS[i] + Route.SIDE_ROAD
		if c > a and c < b: cuts += [c - Route.SIDE_HALF, c + Route.SIDE_HALF]
	cuts.append(b)
	for k in range(0, cuts.size(), 2):
		var s0: float = cuts[k]
		var s1: float = cuts[k + 1]
		for side in [-1.0, 1.0]:
			var strip := func(x0: float, x1: float, h0: float, h1: float, uv: float) -> void:
				if side < 0: m.ribbon(s0, s1, -x1, -x0, h1, h0, uv)
				else: m.ribbon(s0, s1, x0, x1, h0, h1, uv)
			m.use(Mats.photo("concrete"), Color("d8d4c8"))
			strip.call(7.0, 7.03, 0.0, 0.16, 2.0)
			strip.call(7.03, 7.28, 0.16, 0.16, 2.0)
			m.use(Mats.photo("pave"), Color("e8dccb"))
			strip.call(7.28, 10.6, 0.16, 0.16, 2.6)
			m.use(Mats.photo("concrete"), Color("a09a8e"))
			strip.call(10.6, 10.62, 0.16, -1.3, 2.0)
			if Route.dense(s0) and Route.dense(s1):
				m.use(Mats.photo("concrete"), Color("c8beb0"))
				strip.call(10.6, 15.0, 0.1, 0.1, 3.0)

## The land on both sides.
func _country(m: MB, a: float, b: float) -> void:
	var cols := [10.6, 14.9, 15.2, 26.0, 45.0, 75.0, 110.0, 170.0]
	for side in [-1.0, 1.0]:
		for i in cols.size() - 1:
			var x0: float = -cols[i + 1] if side < 0 else cols[i]
			var x1: float = -cols[i] if side < 0 else cols[i + 1]
			if side < 0 and i >= 2 and a >= Route.PADDY0 - 1 and b <= Route.PADDY1 + 11:
				m.use(Mats.photo("grass"), Color("b6e858")).ribbon(a, b, x0, x1, null, null, 3.0, 10.0)
				m.use(Mats.photo("ground"), Color("b99a70"))
				var s := a
				while s < b:
					m.ribbon(s, s + 0.9, x0, x1, -0.42, -0.42, 3.0)
					s += 25.0
			else:
				var beach: bool = side > 0 and maxf(Route.sea(a + 25.0), Route.sea(b - 25.0)) > 0.0 and i < 5
				var hill := Route.cliff((a + b) / 2.0).x > 0.0 or Route.cliff(a + 1.0).x > 0.0 or Route.cliff(b - 1.0).x > 0.0
				var way := Route.closed((a + b) / 2.0)
				m.use(Mats.photo("ground" if (i < 2 and not way) or beach else "grass"), Color("ead9b4") if beach else (Color("a8906c") if hill and i < 2 else (Color("8aa862") if hill else (Color("d6c3a0") if i < 2 and not way else Color("9fb87e")))))
				m.ribbon(a, b, x0, x1, null, null, 4.0, 10.0)

func _markings() -> void:
	for s: float in Route.CROSSINGS:
		var m := MB.new().use(Mats.shared("paint"), Color("e6e3d8").srgb_to_linear())
		var d := -6.6
		while d < 6.5:
			m.ribbon(s - 1.7, s + 1.7, d, d + 0.55, 0.012, 0.012, 1.0)
			d += 1.1
		m.ribbon(s - 4.4, s - 4.05, -6.7, -0.3, 0.012, 0.012, 1.0)
		m.ribbon(s + 4.05, s + 4.4, 0.3, 6.7, 0.012, 0.012, 1.0)
		m.node(self, false, 300.0)
	for b in Route.STOPS.slice(1):
		var m := MB.new().use(Mats.shared("paint"), Color("eab51a").srgb_to_linear())
		var s: float = b[2]
		m.ribbon(s - 9, s + 9, -3.75, -3.6, 0.012, 0.012, 1.0)
		m.ribbon(s - 9, s - 8.8, -6.9, -3.7, 0.012, 0.012, 1.0)
		m.ribbon(s + 8.8, s + 9, -6.9, -3.7, 0.012, 0.012, 1.0)
		m.node(self, false, 300.0)

func _side_roads() -> void:
	for i in Route.MANNED:
		var c: float = Route.CROSSINGS[i] + Route.SIDE_ROAD
		var m := MB.new()
		for side in [-1.0, 1.0]:
			m.use(Mats.shared("road"), Color.BLACK).ribbon(c - 4, c + 4, -100.0 if side < 0 else 7.0, -7.0 if side < 0 else 100.0, 0.015, 0.015, 1.0, 2.0)
			m.use(Mats.shared("paint"), Color("e6e3d8").srgb_to_linear())
			m.ribbon(c - 3.6, c - 0.2, side * 8.4 - 0.2, side * 8.4 + 0.2, 0.03, 0.03, 1.0)
			for k in 10: m.ribbon(c - 0.06, c + 0.06, side * (11.0 + k * 6) - 1.2, side * (11.0 + k * 6) + 1.2, 0.03, 0.03, 1.0)
			m.use(Mats.photo("pave"), Color("e8dccb"))
			for q in [-1.0, 1.0]:
				m.ribbon(c + q * 5.0 - 1.0, c + q * 5.0 + 1.0, -90.0 if side < 0 else 10.6, -10.6 if side < 0 else 90.0, 0.12, 0.12, 2.6, 2.0)
		m.node(self, false, 500.0)
		# Buildings along each side road and across its far end.
		for side in [-1.0, 1.0]:
			var g := MB.new()
			solid("wall", c, side * 112.0, 14.0, 6.0, 15.0)
			_block(g, g, Route.frame(c, side * 112.0, -0.5, PI / 2 if side < 0 else -PI / 2), 28.0, 12.0, 5, Color("dcd3c4"), 1, true, false)
			for q in [-1.0, 1.0]:
				for k in 5:
					solid("wall", c + q * 12.5, side * (32.0 + k * 15.5), 5.0, 7.5, 9.0)
					# Frame +z points back down the main road, so the far side already faces the side road.
					_block(g, g, Route.frame(c + q * 12.5, side * (32.0 + k * 15.5), -0.5, 0.0 if q > 0 else PI), 15.0, 10.0, 2 + _r.randi() % 4, Color(_pick(TONES)), _r.randi() % 4, true, true)
			g.node(self, true, 600.0)

## Half the width each landmark takes up.
const ROOM := {"falls": 20, "arches": 50, "hall": 55, "stupa": 50, "church": 26, "temple": 34, "airport": 80, "mosque2": 23}
func _blocked(s: float, side: float, w: float) -> bool:
	for e: float in [s - w / 2.0, s, s + w / 2.0]: if Route.closed(e) or Route.cliff(e).x > 0.0: return true
	var hit := func(a: float, b: float) -> bool: return s + w / 2 > a and s - w / 2 < b
	if hit.call(Route.CANAL_S - 21, Route.CANAL_S + 21): return true
	for i in Route.MANNED:
		var c: float = Route.CROSSINGS[i] + Route.SIDE_ROAD
		if hit.call(c - 6.2, c + 6.2): return true
	if side < 0: return hit.call(Route.PADDY0 - 8, Route.PADDY1 + 8) or hit.call(Route.YARD0 - 6, Route.YARD1 + 8) or hit.call(Route.SHRINE - 9, Route.SHRINE + 9) or (Route.now == 0 and hit.call(1590, 1720))
	for q in Route.info.sea: if hit.call(q[0] - 4, q[1] + 4): return true
	for q in Route.info.marks: if hit.call(q[1] - ROOM[q[0]], q[1] + ROOM[q[0]]): return true
	return Route.now != EX and hit.call(150, 196)

func _shopfront(b: MB, m: MB, tone: Color, w: float, z: float, near: bool) -> void:
	var units := maxi(1, int(w / 5.0))
	var uw := w / units
	for k in units:
		var cell := _r.randi() % 16
		var x0 := -w / 2 + k * uw + 0.14
		var x1 := x0 + uw - 0.28
		var cx := (x0 + x1) / 2
		# The sign stands proud of a recessed shop front.
		b.use(Mats.shop(cell))
		b.quad(Vector3(x0, 3.2, z + 0.16), Vector3(x1, 3.2, z + 0.16), Vector3(x1, 4.35, z + 0.16), Vector3(x0, 4.35, z + 0.16), Rect2(0.004, 0.004, 0.992, 0.288))
		b.quad(Vector3(x0, 0.6, z + 0.02), Vector3(x1, 0.6, z + 0.02), Vector3(x1, 3.2, z + 0.02), Vector3(x0, 3.2, z + 0.02), Rect2(0.016, 0.3, 0.968, 0.692))
		if not near: continue
		m.use(Mats.photo("plaster"), tone.darkened(0.12))
		m.box(Vector3(x0 - 0.14, 2.4, z + 0.1), Vector3(0.28, 3.7, 0.34), 3.0)
		m.use(Mats.trim())
		m.box(Vector3(cx, 3.77, z + 0.08), Vector3(x1 - x0, 1.18, 0.14))
		m.use(Mats.photo("concrete"), Color("bdb5a8"))
		m.box(Vector3(cx, 0.55, z + 0.5), Vector3(uw, 0.22, 1.0), 2.0)
		if _r.randf() < 0.55:
			m.use(Mats.flat("aw", Color.WHITE, 0.75), Color(_pick(AWNINGS)))
			m.quad(Vector3(x0, 2.72, z + 1.5), Vector3(x1, 2.72, z + 1.5), Vector3(x1, 3.16, z + 0.1), Vector3(x0, 3.16, z + 0.1))
			m.quad(Vector3(x1, 2.70, z + 1.5), Vector3(x0, 2.70, z + 1.5), Vector3(x0, 3.14, z + 0.1), Vector3(x1, 3.14, z + 0.1))
			m.quad(Vector3(x0, 2.52, z + 1.5), Vector3(x1, 2.52, z + 1.5), Vector3(x1, 2.72, z + 1.5), Vector3(x0, 2.72, z + 1.5))
			m.use(Mats.chrome())
			for x in [x0 + 0.05, x1 - 0.05]: m.tube(Vector3(x, 2.6, z + 1.48), Vector3(x, 2.75, z + 0.1), 0.015, -1, 5, false)
		if _r.randf() < 0.45:
			# Goods stacked outside.
			for g in 5:
				m.use(Mats.flat("goods", Color.WHITE, 0.8), Color(_pick(["b5452c", "3f7f3a", "d9a22b", "2f5f9c", "8a6a45", "c9c4b6"])))
				m.box(Vector3(lerpf(x0, x1, 0.25) + (g % 3) * 0.44, 0.84 + (0.34 if g > 2 else 0.0), z + 0.6), Vector3(0.4, 0.32, 0.4))

## One building; local +z is its front.
func _block(m: MB, n: MB, at: Transform3D, w: float, depth: float, floors: int, tone: Color, kind: int, shop: bool, near: bool) -> void:
	m.xf = at
	n.xf = at
	m.floor_y = 0.4
	var base := 4.1 if shop else 0.6
	var h := maxf(0.8, (floors - 1) * 3.0) if shop else floors * 3.0
	var z := depth / 2.0
	if shop:
		m.use(Mats.photo("plaster"), tone).box(Vector3(0, base / 2, 0), Vector3(w, base, depth), 3.0)
		_shopfront(m, n, tone, w, z, near)
	m.use(Mats.facade(kind), tone if kind != 4 else Color.WHITE).box(Vector3(0, base + h / 2, 0), Vector3(w, h, depth), 12.0)
	var top := base + h
	if not shop and floors <= 3: _tiled_roof(m, w, depth, top)
	else: _flat_roof(m, n, w, depth, top, floors, base, kind, near)
	m.xf = Transform3D()
	n.xf = Transform3D()
	m.floor_y = -1e9

func _tiled_roof(m: MB, w: float, depth: float, top: float) -> void:
	var X := w / 2 + 0.8
	var Z := depth / 2 + 0.8
	var R := maxf(0.2, w / 2 - 2.5)
	var T := func(x: float, y: float, zz: float) -> Vector3: return Vector3(x, top + y, zz)
	m.use(Mats.photo("roof"), Color(_pick(["ffffff", "e8d0c0", "f0dcc8"])))
	var long := Rect2(0, 0, w / 3.0, depth / 4.0)
	var short := Rect2(0, 0, depth / 3.0, 2)
	m.quad(T.call(-X, -0.2, Z), T.call(X, -0.2, Z), T.call(R, 2.6, 0), T.call(-R, 2.6, 0), long)
	m.quad(T.call(X, -0.2, -Z), T.call(-X, -0.2, -Z), T.call(-R, 2.6, 0), T.call(R, 2.6, 0), long)
	m.quad(T.call(X, -0.2, Z), T.call(X, -0.2, -Z), T.call(R, 2.6, -0.01), T.call(R, 2.6, 0.01), short)
	m.quad(T.call(-X, -0.2, -Z), T.call(-X, -0.2, Z), T.call(-R, 2.6, 0.01), T.call(-R, 2.6, -0.01), short)
	m.use(Mats.trim())
	m.box(Vector3(0, top - 0.24, 0), Vector3(X * 2, 0.1, Z * 2))

func _flat_roof(m: MB, n: MB, w: float, depth: float, top: float, floors: int, base: float, kind: int, near: bool) -> void:
	var z := depth / 2
	m.use(Mats.photo("concrete"), Color("cfc8ba"))
	m.box(Vector3(0, top + 0.1, 0), Vector3(w + 0.5, 0.2, depth + 0.5), 3.0)
	for sd in [-1.0, 1.0]:
		m.box(Vector3(0, top + 0.6, sd * z), Vector3(w, 0.9, 0.18), 3.0)
		m.box(Vector3(sd * w / 2, top + 0.6, 0), Vector3(0.18, 0.9, depth), 3.0)
	if _r.randf() < 0.6:
		# Rooftop water tank.
		var t := Vector3((_r.randf() - 0.5) * (w - 3), top + 0.2, (_r.randf() - 0.5) * 4)
		m.use(Mats.photo("concrete"), Color("b9b2a5"))
		m.box(t + Vector3(0, 0.6, 0), Vector3(1.7, 1.2, 1.7), 3.0)
		m.use(Mats.flat("tank", Color("1b1d20"), 0.5))
		m.tube(t + Vector3(0, 1.2, 0), t + Vector3(0, 2.6, 0), 0.75, 0.75, 14)
		m.tube(t + Vector3(0, 2.6, 0), t + Vector3(0, 2.85, 0), 0.75, 0.25, 14)
	if near and floors >= 3 and kind in [0, 1]:
		for f in range(1, floors):
			if _r.randf() < 0.45: continue
			var y := base + (f - 1) * 3.0 + 0.12
			var bx := -w / 2 + 1.5 + 3.0 * (_r.randi() % maxi(1, int(w / 3.0)))
			n.use(Mats.photo("concrete"), Color("d8d2c6"))
			n.box(Vector3(bx, y, z + 0.55), Vector3(2.7, 0.16, 1.1), 3.0)
			n.use(Mats.flat("rail", Color("3a3d40"), 0.5, 0.4))
			n.box(Vector3(bx, y + 1.0, z + 1.06), Vector3(2.7, 0.05, 0.05))
			for sd in [-1.33, 1.33]: n.box(Vector3(bx + sd, y + 1.0, z + 0.55), Vector3(0.05, 0.05, 1.05))
			for g in 13: n.box(Vector3(bx - 1.32 + g * 0.22, y + 0.54, z + 1.06), Vector3(0.025, 0.92, 0.025))
	if near and _r.randf() < 0.13 and w > 9:
		# Billboard.
		n.use(Mats.board("ad%d" % (_r.randi() % 4), Mats.AD))
		n.quad(Vector3(-4, top + 1.6, z), Vector3(4, top + 1.6, z), Vector3(4, top + 5.6, z), Vector3(-4, top + 5.6, z))
		n.use(Mats.trim())
		n.box(Vector3(0, top + 3.6, z - 0.1), Vector3(8.2, 4.2, 0.12))
		for x in [-3.0, 0.0, 3.0]:
			n.tube(Vector3(x, top, z - 0.2), Vector3(x, top + 1.6, z - 0.2), 0.08)
			n.tube(Vector3(x, top, z - 2.0), Vector3(x, top + 4.5, z - 0.2), 0.06)

func _buildings(m: MB, n: MB, a: float, b: float, city: bool) -> void:
	for side in [-1.0, 1.0]:
		var s := a
		var open := a     # where the last building ended
		while s < b:
			var dense := Route.dense(s)
			var leafy := Route.leafy(s)
			var tall := dense and s < 1000.0
			var w := (1 + _r.randi() % 3) * 5.0
			var mid := s + w / 2
			if dense: s += w + (3.0 if _r.randf() < 0.2 else 0.4)
			else: s += w + 5.0 + _r.randf() * (26.0 if leafy else 18.0)
			if s > b + 6.0 or _blocked(mid, side, w): continue
			var depth := 9.0 + _r.randf() * 6.0
			var floors := 1 + _r.randi() % 2
			if dense: floors = 2 + _r.randi() % (7 if tall else 4)
			# The towns up-country are low.
			if dense and Route.now == EX and s > 3000.0: floors = 1 + _r.randi() % 3
			elif leafy: floors = 2 + _r.randi() % 3
			var front := 13.3 + _r.randf() * (0.8 if dense else 5.0)
			var turn := PI / 2 if side < 0 else -PI / 2
			var kind: int = 2 if leafy else (_pick([0, 1, 3, 4, 0]) if tall else _pick([0, 0, 1, 2, 3]))
			var shop: bool = dense or _r.randf() < 0.35
			var tone := Color(_pick(TONES))
			var state := _r.state
			if city: _block(m, n, Route.frame(mid, side * (front + depth / 2), -0.6, turn), w, depth, floors, tone, kind, shop, true)
			_r.state = state + 77
			var step := 1.0 if shop else 0.0
			solid("wall", mid, side * (front + depth / 2 - step / 2), w / 2, (depth + step) / 2, 4.0 + floors * 3.0)
			if dense and mid - w / 2 - open > 1.2: _garden(m, open, mid - w / 2, side, city)
			open = mid + w / 2
			if city and dense and _r.randf() < (0.2 if Route.now == EX and s > 3000.0 else 0.7) and not _blocked(mid, side, w + 40):
				_block(m, n, Route.frame(mid, side * (front + depth + 16 + _r.randf() * 14), -1.0, turn), w + 4, 12.0, 3 + _r.randi() % (11 if tall else (2 if Route.now == EX else 5)), Color(_pick(TONES)), _pick([0, 1, 3, 4]), false, false)
			if _r.randf() < 0.2:
				var ok := true
				for q in Route.STOPS:
					if side < 0 and absf(q[2] - mid) < 11: ok = false
				for c in Route.CROSSINGS: if absf(c - mid) < 9: ok = false
				if ok: parking.append([_pick(["tuk", "tuk", "bike"]), _pick(["b3161b", "1b7a35", "1d4fa3"]), mid, side * 11.35, 0.0 if side < 0 else PI])
		# Away from the shops, gardens have walls with gates.
		if not Route.dense(a + 50.0): _garden(m, a, b, side, city)

## Wall along the pavement, left out where something else is in the way.
func _garden(m: MB, a: float, b: float, side: float, city: bool) -> void:
	var s := a
	var tone := Color(_pick(TONES)).darkened(0.08)
	while s < b - 0.6:
		var e := minf(b, s + 5.0)
		var mid := (s + e) / 2
		var len_ := e - s
		var way := Route.closed(mid)
		var hill := Route.cliff(mid)
		var paddy: bool = (side < 0 and mid > Route.PADDY0 - 8 and mid < Route.PADDY1 + 8) or (side > 0 and Route.sea(mid) > 0.0) or way or (hill.x > 0.0 and side != hill.y)
		var out := 10.95 if way else (11.2 if paddy else 12.25)
		var skip := absf(mid - Route.CANAL_S) < 17
		for i in Route.MANNED: if absf(Route.CROSSINGS[i] + Route.SIDE_ROAD - mid) < 7.5: skip = true
		for q in Route.STOPS: if side < 0 and absf(q[2] - mid) < 6: skip = true
		if side < 0 and ((mid > Route.YARD0 - 3 and mid < Route.YARD1 + 3) or absf(mid - Route.SHRINE) < 7): skip = true
		if not skip:
			var at := Route.frame(mid, side * out)
			solid("rail" if paddy else "wall", mid, side * out, len_ / 2, 0.08, 0.8 if paddy else 1.35)
			if city:
				m.xf = at
				if paddy:
					m.use(Mats.flat("wbeam", Color("a9afb2"), 0.4, 0.6))
					for y in [0.52, 0.72]: m.box(Vector3(0, y, 0), Vector3(0.05, 0.13, len_), 1.0)
					for z in [-1.25, 1.25]: m.box(Vector3(-0.09, 0.35, z), Vector3(0.1, 0.8, 0.14))
				else:
					var gate := _r.randf() < 0.16 and hill.x == 0.0
					if hill.x > 0.0: tone = Color("9c978c")
					m.floor_y = 0.0; m.rise = 1.0
					if gate:
						m.use(Mats.flat("gate", Color.WHITE, 0.5, 0.4), Color(_pick(["2b4d3a", "33373c", "5a2222", "24405c"])))
						m.box(Vector3(0, 0.72, 0), Vector3(0.05, 1.2, len_ - 0.5))
						for y in [0.25, 0.72, 1.2]: m.box(Vector3(0, y, 0), Vector3(0.09, 0.05, len_ - 0.5))
					else: m.use(Mats.photo("plaster"), tone).box(Vector3(0, 0.6, 0), Vector3(0.16, 1.25, len_ + 0.04), 3.0)
					m.use(Mats.concrete(), Color("cfc8ba"))
					if not gate: m.box(Vector3(0, 1.26, 0), Vector3(0.28, 0.08, len_ + 0.04), 2.0)
					m.box(Vector3(0, 0.72, -len_ / 2), Vector3(0.34, 1.5, 0.34), 2.0); m.box(Vector3(0, 1.5, -len_ / 2), Vector3(0.42, 0.07, 0.42), 2.0)
					m.floor_y = -1e9
				m.xf = Transform3D()
		if _r.randf() < 0.05: tone = Color(_pick(TONES)).darkened(0.08)
		s = e

func _furniture(m: MB, a: float, b: float) -> void:
	var wires := PackedVector3Array()
	var s := ceilf((a - 20.0) / 40.0) * 40.0 + 20.0
	while s < b and s < Route.S_MAX - 45:
		if Route.closed(s) or Route.closed(s + 40.0):
			s += 40.0
			continue
		m.xf = Route.frame(s, 0)
		m.use(Mats.concrete(), Color("c4bdb1"))
		m.tube(Vector3(10.95, 0, 0), Vector3(10.95, 9.0, 0), 0.17, 0.11, 8)
		solid("post", s, 10.95, 0.17, 0.0, 9.0)
		m.use(Mats.flat("arm", Color("55483a"), 0.8))
		m.box(Vector3(10.95, 8.5, 0), Vector3(1.9, 0.1, 0.1))
		m.box(Vector3(10.95, 7.7, 0), Vector3(1.3, 0.08, 0.08))
		m.use(Mats.flat("ceramic", Color("d8d5cc"), 0.3))
		for off in [-0.85, -0.3, 0.3, 0.85]: m.tube(Vector3(10.95 + off, 8.55, 0), Vector3(10.95 + off, 8.7, 0), 0.035, 0.03, 6)
		if roundi((s - 20.0) / 40.0) % 5 == 0: m.use(Mats.flat("pole", Color("7b8388"), 0.45, 0.5)); m.tube(Vector3(11.4, 6.2, 0), Vector3(11.4, 7.3, 0), 0.32, 0.32, 14)
		for off in [[-0.85, 8.68, 0.8], [-0.3, 8.68, 0.7], [0.3, 8.68, 0.75], [0.85, 8.68, 0.85], [-0.5, 7.72, 1.2], [0.5, 7.7, 1.0], [0.1, 7.6, 1.5]]:
			for k in 8:
				for e in 2:
					var t: float = (k + e) / 8.0
					wires.append(Route.place(s + t * 40.0, 10.95 + off[0], off[1] - off[2] * 4 * t * (1 - t)))
		s += 40.0
	m.xf = Transform3D()
	if wires.is_empty(): return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = wires
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	if not Mats._c.has("wire"):
		var wm := StandardMaterial3D.new()
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.albedo_color = Color("141416")
		Mats._c.wire = wm
	am.surface_set_material(0, Mats._c.wire)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.visibility_range_end = 220.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Street lamps: one mesh drawn many times, so a single one can be knocked down.
func _posts_build() -> void:
	var m := MB.new()
	m.use(Mats.flat("pole", Color("7b8388"), 0.45, 0.5))
	m.tube(Vector3(0, 0.1, 0), Vector3(0, 7.2, 0), 0.09, 0.06)
	m.tube(Vector3(0, 7.2, 0), Vector3(0.8, 7.95, 0), 0.05)
	m.tube(Vector3(0.8, 7.95, 0), Vector3(2.4, 8.1, 0), 0.045)
	m.box(Vector3(2.5, 8.1, 0), Vector3(0.75, 0.1, 0.28))
	m.use(Mats.lamp("street", Color("ffc27a"), Mats.STREET))
	m.box(Vector3(2.5, 8.04, 0), Vector3(0.6, 0.03, 0.22))
	_posts.mesh = m.mesh()
	_posts.of = {}
	var first := ceili((Route.S_MIN + 10) / LAMP_GAP)
	var last := floori((Route.S_MAX - 45) / LAMP_GAP)
	var groups := {}
	for k in range(first, last + 1):
		# None across the way out of the bus stand.
		if _in_stand(k): continue
		var o := solid("lamp", k * LAMP_GAP, -10.4, 0.09, 0.0, 7.5)
		o.id = k
		var g := floori(k / 5.0)
		if not groups.has(g): groups[g] = []
		groups[g].append(k)
	for g in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _posts.mesh
		mm.instance_count = groups[g].size()
		for i in groups[g].size():
			mm.set_instance_transform(i, Route.frame(groups[g][i] * LAMP_GAP, -10.4))
			_posts.of[groups[g][i]] = [mm, i]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 550.0
		add_child(mi)
	_halos = MultiMesh.new()
	_halos.transform_format = MultiMesh.TRANSFORM_3D
	_halos.use_colors = true
	_halos.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_halos.mesh = q
	_halos.instance_count = last - first + 1
	for k in range(first, last + 1):
		_halos.set_instance_transform(k - first, Transform3D(Basis().scaled(Vector3.ONE * (0.0001 if _in_stand(k) else 3.2)), Route.place(k * LAMP_GAP, -7.9, 8.0)))
		_halos.set_instance_color(k - first, Color(1.0, 0.66, 0.32, 0.5))
		_halos.set_instance_custom_data(k - first, Color(Atlas.MARK.halo, 0, 0, 0))
	_posts.first = first
	var hi := MultiMeshInstance3D.new()
	hi.multimesh = _halos
	hi.material_override = Mats.shared("beam")
	hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hi.visible = false
	add_child(hi)
	_posts.halo = hi
	_dark()

## Removes a lamp from the street and its light from everything around. Returns the mesh, so it can fall.
func break_lamp(k: int) -> Mesh:
	var q: Array = _posts.of[k]
	q[0].set_instance_transform(q[1], Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -500, 0)))
	_halos.set_instance_transform(k - _posts.first, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -500, 0)))
	dark.append(float(k))
	_dark()
	for c in _chunks.get(k, []): c[0].set_instance_shader_parameter(c[1], Vector4(c[2].x, c[2].y, c[2].z, 0.0))
	return _posts.mesh

func _in_stand(k: int) -> bool: return k * LAMP_GAP > 0.0 and k * LAMP_GAP < Route.YARD1 + 1.0

func _dark() -> void:
	var a := PackedFloat32Array()
	for i in 8: a.append(dark[-1 - i] * LAMP_GAP if i < dark.size() else -9999.0)
	Mats.shared("road").set_shader_parameter("dark", a)

## Mends everything that was broken in the last game.
func mend() -> void:
	for k in dark:
		var q: Array = _posts.of[int(k)]
		q[0].set_instance_transform(q[1], Route.frame(k * LAMP_GAP, -10.4))
		_halos.set_instance_transform(int(k) - _posts.first, Transform3D(Basis().scaled(Vector3.ONE * 3.2), Route.place(k * LAMP_GAP, -7.9, 8.0)))
		for c in _chunks.get(int(k), []): c[0].set_instance_shader_parameter(c[1], Vector4(c[2].x, c[2].y, c[2].z, 2.2))
	dark = []
	_dark()
	for c in solids: for o: Solid in solids[c]:
		o.gone = false
		if o.node: o.node.show()
	for k in _bodies: _bodies[k].queue_free()
	_bodies = {}
	var r := RandomNumberGenerator.new()
	r.randomize()
	Route.hide_police(r)
	var n := 0
	for q in parking: if q[0] == "police_bike":
		q[2] = Route.TRAPS[n] + 4.0
		n += 1
	_guards()

## Real shapes for wrecks, debris and people to land on, kept only around the bus. Makes at most one stretch a call.
func solidify(s: float) -> void:
	var mid := floori(s / CELL)
	for k in _bodies.keys():
		if absi(k - mid) > 4:
			_bodies[k].queue_free()
			_bodies.erase(k)
			return
	for k in [mid, mid + 1, mid - 1, mid + 2, mid - 2, mid + 3]:
		if _bodies.has(k) or k * CELL < Route.S_MIN or (k + 1) * CELL > Route.S_MAX: continue
		_bodies[k] = _ground_body(k)
		return

func _ground_body(k: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.8
	var tris := PackedVector3Array()
	var side := false
	for i in Route.MANNED: if absf(Route.CROSSINGS[i] + Route.SIDE_ROAD - (k + 0.5) * CELL) < CELL: side = true
	var up := Route.kerb((k + 0.5) * CELL)
	var cols := [[-45.0, null], [-15.0, null], [-10.62, 0.75 * up], [-7.05, up], [-7.0, 0.0], [0.0, 0.0], [7.0, 0.0], [7.05, up], [10.62, 0.75 * up], [15.0, null], [45.0, null]]
	if side: cols = [[-45.0, 0.0], [0.0, 0.0], [45.0, 0.0]]
	var n := 8
	for i in n:
		var s0 := (k + float(i) / n) * CELL
		var s1 := (k + float(i + 1) / n) * CELL
		for j in cols.size() - 1:
			var P := func(s: float, c: Array) -> Vector3: return Route.place(s, c[0], c[1] if c[1] != null else maxf(Route.terrain(s, c[0]), -40.0))
			var p0: Vector3 = P.call(s0, cols[j])
			var p1: Vector3 = P.call(s0, cols[j + 1])
			var p2: Vector3 = P.call(s1, cols[j + 1])
			var p3: Vector3 = P.call(s1, cols[j])
			tris.append_array([p0, p2, p1, p0, p3, p2])
	var g := ConcavePolygonShape3D.new()
	g.set_faces(tris)
	g.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.shape = g
	b.add_child(cs)
	for o: Solid in solids.get(k, []):
		if floori(o.s / CELL) != k or o.gone: continue
		var c := CollisionShape3D.new()
		if o.hw > 0.0:
			var bx := BoxShape3D.new()
			bx.size = Vector3(o.hw * 2, o.h, o.hl * 2)
			c.shape = bx
		else:
			var cy := CylinderShape3D.new()
			cy.radius = o.hl
			cy.height = o.h
			c.shape = cy
		c.transform = Transform3D(Basis(Vector3.UP, o.yaw), Vector3(o.at.x, o.y + o.h / 2, o.at.y))
		c.set_meta("solid", o)
		b.add_child(c)
	add_child(b)
	return b

## Takes a broken thing out of the physics too.
func forget(o: Solid) -> void:
	var b: Node = _bodies.get(floori(o.s / CELL))
	if b == null: return
	for c in b.get_children(): if c.has_meta("solid") and c.get_meta("solid") == o: c.set_deferred("disabled", true)

func _signal(i: int) -> void:
	_signals.append([])
	for dir in [1.0, -1.0]:
		var m := MB.new()
		m.use(Mats.flat("sig", Color("d3a915"), 0.5))
		m.tube(Vector3(0, 0, 0), Vector3(0, 6.2, 0), 0.1, 0.08)
		m.tube(Vector3(0, 6.1, 0), Vector3(6.6, 6.25, 0), 0.07, 0.05)
		for q in [Vector2(6.4, 5.0), Vector2(0, 2.4)]:
			m.use(Mats.trim())
			m.box(Vector3(q.x, q.y + 0.72, 0.05), Vector3(0.46, 1.45, 0.22))
			for k in 3:
				var c := Vector3(q.x, q.y + 0.27 + k * 0.45, 0.165)
				m.use(Mats.lamp("sig%d" % k, Color(["22ff6a", "ffb01c", "ff2b1c"][k]).darkened(0.35), Mats.GREEN + k))
				m.disc(c, Vector3(0.165, 0, 0), Vector3(0, 0.165, 0), 16, Vector3(0, 0, 0.03))
				m.use(Mats.trim())
				m.box(c + Vector3(0, 0.19, 0.1), Vector3(0.34, 0.025, 0.22))
				for sd in [-0.17, 0.17]: m.box(c + Vector3(sd, 0.11, 0.08), Vector3(0.025, 0.17, 0.17))
		var n := m.node(self, true, 350.0)
		var turn := 0.0 if dir > 0 else PI
		n.transform = Route.frame(Route.CROSSINGS[i] + dir * 3.6, -10.3 * dir, 0.0, turn)
		_signals[i].append(n)
		var o := solid("signal", Route.CROSSINGS[i] + dir * 3.6, -10.3 * dir, 0.1, 0.0, 6.0)
		o.node = n

func _people() -> void:
	for i in Route.MANNED:
		var c: float = Route.CROSSINGS[i]
		var m := MB.new()
		m.xf = Route.frame(c - 3.0, 0)
		for k in 3:
			m.use(Mats.flat("pod%d" % (k % 2), Color("f2f2ee") if k % 2 == 0 else Color("b3161b"), 0.6))
			m.tube(Vector3(0, k * 0.07, 0), Vector3(0, k * 0.07 + 0.07, 0), 0.4, 0.4, 20)
		m.xf = Transform3D()
		m.node(self, true, 200.0)
	for s: float in Route.TRAPS: parking.append(["police_bike", "", s + 4.0, -9.4, -0.5])

## Traffic police and speed traps. Made again after a game in which one was run down.
func _guards() -> void:
	for i in Route.MANNED:
		if officers.has(i):
			if officers[i][0].doll == null and officers[i][0].look.y == 0.0: continue
			officers[i][0].queue_free()
		var c: float = Route.CROSSINGS[i]
		officers[i] = _officer(People.TRAFFIC, Route.place(c - 3.0, 0, 0.21), Route.yaw(c) + PI, "stop")
		officers[i][0].s = c - 3.0
	for k in Route.TRAPS.size():
		if trap_officers.size() > k:
			trap_officers[k][0].queue_free()
		else: trap_officers.append(null)
		var s: float = Route.TRAPS[k]
		var o := _officer([People.POLICE, People.TRAFFIC][randi() % 2], Route.side(s, -7.7), Route.yaw(s) + PI, "gun")
		o[0].s = s
		o[0].d = -7.7
		trap_officers[k] = o
		var ba := BoneAttachment3D.new()
		ba.bone_name = "Bip01 R Hand"
		o[0].skel.add_child(ba)
		var g := MB.new().use(Mats.trim())
		g.box(Vector3(0.1, 0, 0.0), Vector3(0.16, 0.05, 0.09))
		g.tube(Vector3(0.1, 0, 0), Vector3(0.26, 0.0, 0), 0.045)
		g.node(ba, false, 60.0)

func _officer(who: String, at: Vector3, face: float, pose: String) -> Array:
	var p := Person.new()
	add_child(p)
	p.setup(who, at, face)
	p.role = "officer"
	p.nerve = 0.5
	p.idle = "idle"
	p.play("idle")
	p.pose_arms().pose = pose
	return [p, p.arms]

func _landmarks() -> void:
	for q in Route.info.marks: call("_" + q[0], float(q[1]))
	if Route.now != EX:
		_mosque(173.0, false)
		_tower()
	_tolls()
	_gantries()
	_peaks()

func _stupa(s: float) -> void:
	var white := Mats.photo("plaster")
	var gold := Mats.flat("gold", Color("e0ac2c"), 0.25, 0.9)
	var W := Color("fbfaf5")
	var m := MB.new()
	m.xf = Route.frame(s, 40, -0.5)
	m.use(white, Color("e2dccd")).tube(Vector3.ZERO, Vector3(0, 1.2, 0), 15.5, 15, 48)
	m.use(white, W)
	m.tube(Vector3(0, 1.2, 0), Vector3(0, 2.2, 0), 12.6, 12.3, 48)
	m.tube(Vector3(0, 2.2, 0), Vector3(0, 3.2, 0), 11.9, 11.6, 48)
	m.ball(Vector3(0, 3.2, 0), 10.8, 0.95, 48, true)
	m.box(Vector3(0, 14, 0), Vector3(3.4, 2, 3.4), 3.0)
	for k in 9: m.tube(Vector3(0, 15 + k * 0.78, 0), Vector3(0, 15.78 + k * 0.78, 0), 1.4 - k * 0.14, 1.25 - k * 0.14, 24)
	for k in 24: m.box(Vector3(cos(TAU * k / 24) * 14.7, 1.7, sin(TAU * k / 24) * 14.7), Vector3(0.35, 1.0, 0.35), 3.0)
	m.use(gold).tube(Vector3(0, 22, 0), Vector3(0, 24.4, 0), 0.3, 0.02, 12)
	m.node(self, true, 900.0)

## Town hall with dome and columns.
func _hall(s: float) -> void:
	var white := Mats.photo("plaster")
	var gold := Mats.flat("gold", Color("e0ac2c"), 0.25, 0.9)
	var W := Color("fbfaf5")
	var m := MB.new()
	m.xf = Route.frame(s, 46, -0.5, -PI / 2)
	m.use(Mats.facade(3), Color("fffdf6")).box(Vector3(0, 6, 0), Vector3(48, 12, 18), 12.0)
	m.use(white, W)
	for q in [[Vector3(0, 12.3, 0), Vector3(49.5, 0.7, 19.5)], [Vector3(0, 13.9, 0), Vector3(16, 3, 10)], [Vector3(0, 11.6, 11), Vector3(25, 1.3, 4.4)], [Vector3(0, 0.4, 11.5), Vector3(26, 0.8, 5.5)]]: m.box(q[0], q[1], 3.0)
	for k in 8:
		var x := -10.5 + k * 3
		m.tube(Vector3(x, 0.8, 11.8), Vector3(x, 11, 11.8), 0.62, 0.52, 18)
		m.box(Vector3(x, 10.9, 11.8), Vector3(1.4, 0.3, 1.4), 3.0)
		m.box(Vector3(x, 0.9, 11.8), Vector3(1.5, 0.3, 1.5), 3.0)
	var apex := Vector3(0, 15.6, 13.2)
	var back := Vector3(0, 15.6, 8)
	m.quad(Vector3(-12.5, 12.2, 13.2), Vector3(12.5, 12.2, 13.2), apex, apex)
	m.quad(Vector3(12.5, 12.2, 13.2), Vector3(12.5, 12.2, 8), back, apex)
	m.quad(Vector3(-12.5, 12.2, 8), Vector3(-12.5, 12.2, 13.2), apex, back)
	m.tube(Vector3(0, 15.4, 0), Vector3(0, 19, 0), 5, 5, 32)
	for k in 12: m.tube(Vector3(cos(TAU * k / 12) * 5.2, 15.4, sin(TAU * k / 12) * 5.2), Vector3(cos(TAU * k / 12) * 5.2, 19, sin(TAU * k / 12) * 5.2), 0.25)
	m.ball(Vector3(0, 19, 0), 5.5, 1.0, 36, true)
	m.use(gold).tube(Vector3(0, 24.4, 0), Vector3(0, 27.5, 0), 0.4, 0.03)
	m.node(self, true, 900.0)

## The red and white mosque of Pettah, or a white and green one.
func _mosque2(s: float) -> void: _mosque(s, true)
func _mosque(s: float, green: bool) -> void:
	var white := Mats.photo("plaster")
	var gold := Mats.flat("gold", Color("e0ac2c"), 0.25, 0.9)
	var m := MB.new()
	m.xf = Route.frame(s, 20, -0.5, -PI / 2)
	var red := Color("2f7d57") if green else Color("a82a25")
	var cream := Color("f3ece0")
	for k in 14: m.use(white, cream if k % 2 else red).box(Vector3(0, k + 0.5, 0), Vector3(36, 1, 12), 3.0)
	m.use(Mats.dark_glass())
	for f in 3:
		for x in range(-16, 17, 4):
			m.box(Vector3(x, 2.4 + f * 4.2, 6.02), Vector3(1.5, 2.2, 0.06))
			m.loft([m.circle(Vector3(x, 3.5 + f * 4.2, 6.0), 0.75, Vector3.RIGHT, Vector3.UP, 18), m.circle(Vector3(x, 3.5 + f * 4.2, 6.05), 0.74, Vector3.RIGHT, Vector3.UP, 18)], true)
	for q in [[-16, 8], [-8, 5], [0, 10], [8, 5], [16, 8]]:
		for k in q[1]: m.use(white, cream if k % 2 else red).tube(Vector3(q[0], 14 + k, 3), Vector3(q[0], 15 + k, 3), 1.7, 1.7, 20)
		m.use(white, red).ball(Vector3(q[0], 15 + q[1], 3), 2.2, 1.15, 24)
		m.use(gold).tube(Vector3(q[0], 17.3 + q[1], 3), Vector3(q[0], 19.5 + q[1], 3), 0.25, 0.02)
	m.node(self, true, 700.0)

## Lotus Tower on the skyline.
func _tower() -> void:
	var white := Mats.photo("plaster")
	var W := Color("fbfaf5")
	var m := MB.new()
	m.xf = Route.frame(640, -260, -4)
	m.use(white, Color("b9c4b6")).tube(Vector3.ZERO, Vector3(0, 14, 0), 22, 16, 32)
	m.use(Mats.flat("lotusstem", Color("5f8f5a"), 0.5)).tube(Vector3(0, 7, 0), Vector3(0, 157, 0), 9, 5.5, 32)
	m.use(Mats.flat("lotus", Color("a34a86"), 0.3, 0.2))
	var prof := []
	for q in [[156, 5.5], [160, 9], [166, 14.5], [172, 18], [178, 19.5], [183, 18.5], [187, 15], [189, 11]]: prof.append(m.circle(Vector3(0, q[0], 0), q[1], Vector3.RIGHT, Vector3.FORWARD, 32))
	m.loft(prof, true)
	for k in 12: m.ball(Vector3(cos(TAU * k / 12) * 14, 176, sin(TAU * k / 12) * 14), 5.5, 1.9, 12)
	m.use(Mats.dark_glass()).tube(Vector3(0, 189, 0), Vector3(0, 194, 0), 10, 9, 32)
	m.use(white, W)
	m.tube(Vector3(0, 194, 0), Vector3(0, 205, 0), 4, 2, 20)
	m.tube(Vector3(0, 205, 0), Vector3(0, 246, 0), 1.2, 0.1, 10)
	m.node(self, false)

func _palm() -> Mesh:
	var m := MB.new().use(Mats.photo("bark"), Color(1.0, 0.93, 0.82))
	var rings := []
	for i in 12:
		var y := i * 0.86
		rings.append(m.circle(Vector3(1.5 * pow(y / 9.5, 2), y, 0), 0.24 - 0.012 * i + (0.1 if i == 0 else 0.0), Vector3.RIGHT, Vector3.FORWARD, 9))
	m.loft(rings, true, Vector2(1, 0.5))
	var top := Vector3(1.5, 9.45, 0)
	m.use(Mats.leaf("frond"))
	for i in 20:
		var an := i * 2.4
		var lift := 0.95 - i * 0.075
		var out := Vector3(cos(an), 0, sin(an))
		var sd := Vector3(-sin(an), 0, cos(an))
		var L := 3.9 + 0.5 * sin(i * 1.7)
		var P := func(t: float) -> Vector3: return top + out * L * t * (1.0 - 0.18 * t) + Vector3(0, lift * L * t * 0.75 - t * t * L * 0.72, 0)
		for k in 6:
			var t0 := k / 6.0
			var t1 := (k + 1) / 6.0
			m.col = Color(0.95, 0.95, 0.85, t0)
			var a: Vector3 = P.call(t0)
			var b: Vector3 = P.call(t1)
			# Two halves drooping from the midrib.
			var o0 := sd * 0.62 + Vector3(0, -0.26, 0)
			var o1 := sd * -0.62 + Vector3(0, -0.26, 0)
			m.quad(a, a + o0, b + o0, b, Rect2(0.5, 1.0 - t1, 0.5, t1 - t0))
			m.quad(a + o1, a, b, b + o1, Rect2(0.0, 1.0 - t1, 0.5, t1 - t0))
	m.use(Mats.flat("coconut", Color("9a7a2c"), 0.6))
	for i in 6: m.ball(top + Vector3(cos(i * 1.05) * 0.32, -0.3, sin(i * 1.05) * 0.32), 0.16, 1.15, 8)
	return m.mesh()

func _tree(seed_: int, spread: float) -> Mesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var m := MB.new().use(Mats.photo("bark"))
	m.tube(Vector3(0, -0.2, 0), Vector3(0.1, 2.9, 0), 0.38, 0.25, 10, false)
	var tips := [Vector3(0, 6.8, 0)]
	for i in 6:
		var an := i * 1.05 + r.randf() * 0.5
		var e := Vector3(cos(an) * spread * r.randf_range(0.5, 0.85), r.randf_range(4.6, 6.4), sin(an) * spread * r.randf_range(0.5, 0.85))
		var md := Vector3(e.x * 0.4, 4.1, e.z * 0.4)
		m.tube(Vector3(0.1, 2.8, 0), md, 0.17, 0.12, 7, false)
		m.tube(md, e, 0.12, 0.05, 6, false)
		tips.append(e)
	m.use(Mats.leaf("leaves"))
	for c: Vector3 in tips:
		for i in 17:
			var dir := Vector3(r.randfn(), r.randfn() * 0.6 + 0.15, r.randfn()).normalized()
			var p := c + dir * r.randf_range(0.5, 1.75) * Vector3(1.25, 0.75, 1.25)
			var x := Vector3(r.randfn(), r.randfn() * 0.5, r.randfn()).normalized()
			var y := x.cross(dir).normalized()
			var h := r.randf_range(0.85, 1.35)
			var sh := clampf(0.55 + (p.y - 4.2) * 0.13 + r.randf() * 0.15, 0.45, 1.05)
			m.col = Color(sh, sh, sh * 0.9, 1.0)
			var from := m.b.p.size()
			m.quad(p - x * h - y * h, p + x * h - y * h, p + x * h + y * h, p - x * h + y * h)
			# Normals follow the crown so it shades as one soft mass.
			var nn := (p - Vector3(0, 4.2, 0)).normalized()
			for k in 4: m.b.n[from + k] = (nn + dir * 0.4).normalized()
	return m.mesh()

func _trees() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 555
	var kinds := [_palm(), _tree(3, 3.6), _tree(8, 4.4)]
	var spots := {}
	var put := func(kind: int, s: float, d: float) -> void:
		for i in Route.MANNED:
			if absf(Route.CROSSINGS[i] + Route.SIDE_ROAD - s) < 26 and absf(d) < 112: return
		var k := Vector2i(int((s - Route.S_MIN) / 120.0), kind)
		if not spots.has(k): spots[k] = []
		spots[k].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.8, 1.3)), Route.place(s, d, Route.terrain(s, d) - 0.1)))
	var s := Route.S_MIN + 5.0
	while s < Route.S_MAX - 5:
		var leafy := Route.leafy(s)
		var rural := Route.rural(s)
		for side in [-1.0, 1.0]:
			var paddy: bool = side < 0 and s > Route.PADDY0 and s < Route.PADDY1
			if absf(s - Route.CANAL_S) < Route.CANAL_HALF + 1: continue
			if side < 0 and s > Route.YARD0 - 5.0 and s < Route.YARD1 + 5.0: continue
			if side > 0 and Route.sea(s) > 0.0:
				# Coconut palms leaning over the beach.
				if r.randf() < 0.55: put.call(0, s, 13.5 + r.randf() * 7.0)
				continue
			if Route.closed(s):
				# Coconut groves and jungle in turn, some of it close to the fence.
				var grove := 0.75 if sin(s / 170.0 + side) > 0.0 else 0.15
				for q in 3: if r.randf() < 0.75: put.call(0 if r.randf() < grove else 1 + r.randi() % 2, s + r.randf() * 6.0, side * (17.0 + pow(r.randf(), 1.4) * 75.0))
				continue
			var hill := Route.cliff(s)
			if hill.x > 0.0:
				# Tea on some of the slopes, jungle on the others.
				var tea: bool = hill.y > 0.0 and side > 0.0
				if absf(s - 5130.0) < 26.0 and Route.now == EX and side < 0.0: continue
				if absf(s - 6470.0) < 75.0 and Route.now == EX and side > 0.0: continue
				if not tea or r.randf() < 0.2: put.call(0 if r.randf() < 0.2 else 1 + r.randi() % 2, s, side * (18 + r.randf() * 30))
				if r.randf() < 0.7: put.call(0 if r.randf() < 0.2 else 1 + r.randi() % 2, s, side * (50 + r.randf() * 55))
				continue
			if leafy and r.randf() < 0.3: put.call(1 + r.randi() % 2, s, side * (13.4 + r.randf() * 0.6))
			if r.randf() < (0.25 if paddy else (0.8 if rural else 0.35)):
				put.call(0 if r.randf() < (0.8 if rural else 0.45) else 1 + r.randi() % 2, s, side * (100 + r.randf() * 30 if paddy else 36 + r.randf() * 65))
			if rural and not paddy and r.randf() < 0.16: put.call(0, s, side * 13.4)
			if not leafy and not rural and r.randf() < 0.035: put.call(1, s, side * 13.2)
		s += 7.0
	for k in spots:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kinds[k.y]
		mm.instance_count = spots[k].size()
		for i in spots[k].size(): mm.set_instance_transform(i, spots[k][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 420.0
		add_child(mi)
	_tea(r)

func _stop(i: int) -> void:
	var m := MB.new()
	var at := Route.frame(Route.STOPS[i][2], 0)
	var steel := Mats.flat("steel", Color("7d888e"), 0.35, 0.6)
	m.use(Mats.concrete(), Color("d6d0c2")).box(Vector3(-11.6, 0.1, 0), Vector3(2, 0.17, 7), 2.0)
	m.use(steel)
	for z in [-3.3, 0.0, 3.3]:
		m.tube(Vector3(-12.4, 0.1, z), Vector3(-12.4, 2.7, z), 0.05)
		m.tube(Vector3(-12.4, 2.6, z), Vector3(-10.7, 2.85, z), 0.035)
	m.use(Mats.paint(Color("b3121a")))
	var R := func(k: int, z: float) -> Vector3: return Vector3(-12.7 + k / 8.0 * 2.3, 2.72 + sin(k / 8.0 * PI * 0.6) * 0.25, z)
	var dn := Vector3(0, -0.05, 0)
	for k in 8:
		m.quad(R.call(k, 3.7), R.call(k + 1, 3.7), R.call(k + 1, -3.7), R.call(k, -3.7))
		m.quad(R.call(k + 1, 3.7) + dn, R.call(k, 3.7) + dn, R.call(k, -3.7) + dn, R.call(k + 1, -3.7) + dn)
	m.use(Mats.board("ad%d" % (i % 4), Mats.AD))
	m.quad(Vector3(-12.33, 0.75, 1.5), Vector3(-12.33, 0.75, -1.5), Vector3(-12.33, 2.25, -1.5), Vector3(-12.33, 2.25, 1.5))
	m.use(steel)
	m.box(Vector3(-12.38, 1.5, 0), Vector3(0.05, 1.7, 6.6))
	m.box(Vector3(-11.95, 0.62, 0), Vector3(0.42, 0.05, 5.6))
	for z in [-2.4, 0.0, 2.4]: m.box(Vector3(-11.95, 0.38, z), Vector3(0.06, 0.45, 0.3))
	var n := m.node(self, true, 400.0)
	n.transform = at
	_lamps_near(n, Route.STOPS[i][2] - 50.0)
	solid("wall", Route.STOPS[i][2], -11.55, 3.6, 1.1, 2.7)
	var sign_ := MB.new()
	sign_.use(steel).tube(Vector3(0, 0, 0), Vector3(0, 3.4, 0), 0.045)
	sign_.use(Mats.board("stop%d" % i if Route.now == 0 else "stop_%d_%d" % [Route.now, i], Mats.BOARD))
	sign_.quad(Vector3(-1, 2.35, 0.06), Vector3(1, 2.35, 0.06), Vector3(1, 3.35, 0.06), Vector3(-1, 3.35, 0.06))
	sign_.quad(Vector3(1, 2.35, -0.06), Vector3(-1, 2.35, -0.06), Vector3(-1, 3.35, -0.06), Vector3(1, 3.35, -0.06))
	var sn := sign_.node(self, true, 400.0)
	sn.transform = Route.frame(Route.STOPS[i][2] - 8.5, -10.2, 0.1)
	solid("sign", Route.STOPS[i][2] - 8.5, -10.2, 0.06, 0.0, 3.4).node = sn

## A round sign on both sides of the road wherever the speed limit changes.
func _limits() -> void:
	var steel := Mats.flat("steel", Color("7d888e"), 0.35, 0.6)
	var all: Array = Route.info.limits
	for i in range(1, all.size()):
		for side in [-1.0, 1.0]:
			# Coming the other way the old limit begins here.
			var kmh: int = all[i][1] if side < 0.0 else all[i - 1][1]
			var s := float(all[i][0])
			for turn in 12:
				var here := Route.place(s, side * 8.1)
				var clear := not near_solids(s, 3.0).any(func(o: Solid) -> bool: return o.at.distance_to(Vector2(here.x, here.z)) < 1.3 + minf(o.hl, 3.0))
				if clear and not Route.CROSSINGS.any(func(c: float) -> bool: return absf(s - c - Route.SIDE_ROAD) < Route.SIDE_HALF + 3.0): break
				s += 1.5
			var m := MB.new()
			m.use(steel).tube(Vector3.ZERO, Vector3(0, 3.1, 0), 0.045)
			m.use(Mats.board("speed%d" % kmh, Mats.BOARD))
			m.quad(Vector3(-0.5, 2.3, 0.06), Vector3(0.5, 2.3, 0.06), Vector3(0.5, 3.3, 0.06), Vector3(-0.5, 3.3, 0.06))
			m.use(steel)
			m.quad(Vector3(0.5, 2.3, 0.04), Vector3(-0.5, 2.3, 0.04), Vector3(-0.5, 3.3, 0.04), Vector3(0.5, 3.3, 0.04))
			var n := m.node(self, true, 260.0)
			n.transform = Route.frame(s, side * 8.1, 0.16, 0.0 if side < 0.0 else PI)
			solid("sign", s, side * 8.1, 0.06, 0.0, 3.1).node = n

## A roadside shrine: buses stop to put a coin in the box and ask for a safe journey.
func _shrine() -> void:
	var m := MB.new()
	m.xf = Route.frame(Route.SHRINE, -12.6, 0.05, PI / 2)
	var white := Mats.photo("plaster")
	m.use(white, Color("fbfaf5"))
	m.box(Vector3(0, 0.15, 0), Vector3(5.6, 0.3, 3.4), 3.0)
	m.box(Vector3(0, 0.75, -0.3), Vector3(2.2, 1.0, 1.6), 3.0)
	for x in [-1.0, 1.0]: for z in [-1.0, 0.4]: m.tube(Vector3(x, 1.25, z), Vector3(x, 3.2, z), 0.1, 0.1, 12)
	m.box(Vector3(0, 3.28, -0.3), Vector3(2.7, 0.16, 2.1), 3.0)
	m.ball(Vector3(0, 3.36, -0.3), 0.85, 0.9, 24, true)
	var gold := Mats.flat("gold", Color("e0ac2c"), 0.25, 0.9)
	m.use(gold).tube(Vector3(0, 4.1, -0.3), Vector3(0, 4.8, -0.3), 0.1, 0.01, 10)
	# The seated statue.
	m.box(Vector3(0, 1.32, -0.3), Vector3(1.1, 0.14, 0.8))
	m.ball(Vector3(0, 1.5, -0.24), 0.46, 0.38, 20)
	m.tube(Vector3(0, 1.5, -0.34), Vector3(0, 2.1, -0.34), 0.27, 0.2, 18)
	m.ball(Vector3(0, 2.1, -0.34), 0.21, 0.5, 16)
	m.ball(Vector3(0, 2.36, -0.32), 0.17, 1.2, 18)
	m.tube(Vector3(0, 2.52, -0.32), Vector3(0, 2.66, -0.32), 0.07, 0.01, 10)
	# Till box, flowers and flags.
	m.use(Mats.flat("till", Color("c78a1e"), 0.5)).box(Vector3(1.9, 0.75, 1.1), Vector3(0.45, 0.9, 0.4))
	for k in 14: m.use(Mats.flat("fl%d" % (k % 3), Color(["f4f0ea", "e8b0c8", "f0c030"][k % 3]), 0.8)).ball(Vector3(-0.8 + k * 0.123, 1.3, 0.42), 0.055, 0.8, 6)
	for k in 10: m.use(Mats.flat("bf%d" % (k % 5), Color(["1f4fa8", "f0c818", "c8202a", "f4f4f0", "e8761e"][k % 5]), 0.8)).box(Vector3(-2.7 + k * 0.6, 3.6 - sin(k / 9.0 * PI) * 0.35, 1.5), Vector3(0.42, 0.3, 0.02))
	m.use(Mats.flat("pole", Color("7b8388"), 0.45, 0.5))
	for x in [-2.8, 2.8]: m.tube(Vector3(x, 0, 1.5), Vector3(x, 3.8, 1.5), 0.04, 0.04, 8)
	m.xf = Transform3D()
	m.node(self, true, 400.0)
	solid("wall", Route.SHRINE, -13.0, 1.5, 1.1, 3.4)

## Sea along the right of the road, with the beach running down into it.
func _coast() -> void:
	for q in Route.info.sea:
		var m := MB.new()
		m.use(Mats.shared("water")).ribbon(q[0] - 70.0, q[1] + 70.0, 20.0, 700.0, -1.0, -1.0, 4.0, 12.0)
		m.node(self, false)
		var f := MB.new()
		# Fishing boats pulled up on the sand.
		for k in int((q[1] - q[0]) / 45.0):
			var s: float = q[0] + 25.0 + k * 45.0
			if s > q[1] - 10.0: break
			var d := 19.0 + (k % 3) * 1.5
			f.xf = Route.frame(s, d, Route.terrain(s, d) + 0.1, PI / 2 + 0.3 * sin(k * 2.0))
			var hull := []
			for j in 9:
				var t := j / 8.0
				var w := 0.55 * sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)) + 0.03
				hull.append(f.circle(Vector3(0, 0.42 + 0.35 * pow(absf(t * 2 - 1), 3.0), -3.0 + t * 6.0), w, Vector3.RIGHT, Vector3.UP * 0.8, 12))
			f.use(Mats.flat("boat%d" % (k % 4), Color(["1b6fa8", "d8b02a", "c8402a", "2d8a5a"][k % 4]), 0.5)).loft(hull, true)
			f.use(Mats.photo("bark"))
			f.tube(Vector3(-2.2, 0.3, -1.6), Vector3(-2.2, 0.3, 1.6), 0.12, 0.12, 8)
			for z in [-0.9, 0.9]: f.tube(Vector3(0, 0.75, z), Vector3(-2.2, 0.35, z), 0.045, 0.045, 6)
		f.xf = Transform3D()
		f.node(self, true, 260.0)

## Church with a bell tower, as along the Negombo and Galle roads.
func _church(s: float) -> void:
	var white := Mats.photo("plaster")
	var W := Color("fbf6ea")
	var trim := Color("5d86ad")
	var m := MB.new()
	m.xf = Route.frame(s, 30, -0.4, -PI / 2)
	m.use(white, W).box(Vector3(0, 4.5, -6), Vector3(14, 9, 24), 3.0)
	var a := [Vector3(-7.4, 9, 6.2), Vector3(7.4, 9, 6.2), Vector3(0, 14, 6.2), Vector3(-7.4, 9, -18.2), Vector3(7.4, 9, -18.2), Vector3(0, 14, -18.2)]
	m.quad(a[0], a[1], a[2], a[2])
	m.use(Mats.photo("roof"), Color("e8c8b8"))
	m.quad(a[1], a[4], a[5], a[2], Rect2(0, 0, 8, 3))
	m.quad(a[3], a[0], a[2], a[5], Rect2(0, 0, 8, 3))
	m.use(white, W)
	for x in [-7.0, 7.0]:
		m.box(Vector3(x, 8, 7.4), Vector3(4, 16, 4), 3.0)
		m.use(white, trim)
		for y in [5.4, 10.6, 15.9]: m.box(Vector3(x, y, 7.4), Vector3(4.4, 0.3, 4.4), 3.0)
		m.use(Mats.flat("spire", Color("7d3b2c"), 0.7)).tube(Vector3(x, 16, 7.4), Vector3(x, 21, 7.4), 2.7, 0.05, 4)
		m.use(Mats.flat("gold", Color("e0ac2c"), 0.25, 0.9)).box(Vector3(x, 21.9, 7.4), Vector3(0.14, 1.9, 0.14)); m.box(Vector3(x, 22.2, 7.4), Vector3(0.95, 0.14, 0.14))
		m.use(Mats.dark_glass()).box(Vector3(x, 13.2, 9.42), Vector3(1.4, 2.6, 0.06)); m.box(Vector3(x, 8.0, 9.42), Vector3(1.0, 2.2, 0.06))
		m.use(white, W)
	m.use(Mats.flat("door", Color("4a2c1a"), 0.7)).box(Vector3(0, 1.9, 6.1), Vector3(2.8, 3.8, 0.12))
	m.use(Mats.dark_glass()).loft([m.circle(Vector3(0, 8.2, 6.16), 1.5, Vector3.RIGHT, Vector3.UP, 28), m.circle(Vector3(0, 8.2, 6.22), 1.48, Vector3.RIGHT, Vector3.UP, 28)], true)
	m.use(white, W).box(Vector3(0, 0.3, 11), Vector3(9, 0.5, 5), 3.0)
	m.xf = Transform3D()
	m.node(self, true, 700.0)

## The octagon and moat wall of the Temple of the Tooth.
func _temple(s: float) -> void:
	var white := Mats.photo("plaster")
	var W := Color("fdfaf2")
	var roof := Mats.photo("roof")
	var m := MB.new()
	m.xf = Route.frame(s, 38, -0.4, -PI / 2)
	m.use(white, W).box(Vector3(6, 4, -4), Vector3(40, 8, 14), 3.0)
	for q in [[Vector3(6, 8, -4), 42.0, 16.0, 5.0], [Vector3(6, 11.5, -4), 24.0, 9.0, 4.0]]:
		var c: Vector3 = q[0]
		var X: float = q[1] / 2.0
		var Z: float = q[2] / 2.0
		var p := [c + Vector3(-X, 0, Z), c + Vector3(X, 0, Z), c + Vector3(X, 0, -Z), c + Vector3(-X, 0, -Z), c + Vector3(-X + Z, q[3], 0), c + Vector3(X - Z, q[3], 0)]
		m.use(roof, Color("e6b8a2"))
		m.quad(p[0], p[1], p[5], p[4], Rect2(0, 0, 14, 3)); m.quad(p[2], p[3], p[4], p[5], Rect2(0, 0, 14, 3))
		m.quad(p[1], p[2], p[5], p[5], Rect2(0, 0, 5, 3)); m.quad(p[3], p[0], p[4], p[4], Rect2(0, 0, 5, 3))
		m.use(white, W)
	m.box(Vector3(6, 10, -4), Vector3(22, 4, 7), 3.0)
	# The octagon.
	m.tube(Vector3(-17, 0, 4), Vector3(-17, 10, 4), 6.2, 6.0, 8)
	m.use(roof, Color("e6b8a2")).tube(Vector3(-17, 10, 4), Vector3(-17, 14.5, 4), 7.6, 0.3, 8)
	m.use(Mats.flat("gold", Color("e0ac2c"), 0.25, 0.9)).tube(Vector3(-17, 14.4, 4), Vector3(-17, 16.4, 4), 0.25, 0.02, 10)
	m.use(Mats.dark_glass())
	for k in 9: m.box(Vector3(-8 + k * 3.6, 3.4, 3.03), Vector3(1.5, 3.2, 0.06))
	# Cloud wall with its triangular lamp niches.
	m.use(white, W)
	for k in 34:
		var x := -28.0 + k * 1.75
		if absf(x - 6.0) < 3.0: continue
		m.box(Vector3(x, 0.8, 14), Vector3(1.77, 1.6, 0.5), 3.0)
		m.loft([m.circle(Vector3(x, 1.6, 14.24), 0.85, Vector3.RIGHT, Vector3.UP, 16), m.circle(Vector3(x, 1.6, 13.76), 0.85, Vector3.RIGHT, Vector3.UP, 16)], true)
	m.xf = Transform3D()
	m.node(self, true, 900.0)

## Airport terminal, control tower and an airliner at the gate.
func _airport(s: float) -> void:
	var white := Mats.photo("plaster")
	var m := MB.new()
	m.xf = Route.frame(s, 62, -0.4, -PI / 2)
	m.use(Mats.facade(4), Color.WHITE).box(Vector3(0, 6, 0), Vector3(120, 12, 24), 12.0)
	m.use(white, Color("eef0f2")).box(Vector3(0, 12.5, 3), Vector3(126, 1.0, 34), 3.0)
	for k in 9: m.tube(Vector3(-56 + k * 14, 0, 18), Vector3(-56 + k * 14, 12.2, 18), 0.45, 0.45, 14)
	m.tube(Vector3(48, 0, -34), Vector3(48, 34, -34), 4, 3, 20)
	m.use(Mats.dark_glass()).tube(Vector3(48, 34, -34), Vector3(48, 39, -34), 5, 6.5, 20)
	m.use(white, Color("eef0f2")).tube(Vector3(48, 39, -34), Vector3(48, 40.5, -34), 7, 6, 20)
	# Airliner seen over the roof line at the side.
	var P := Mats.flat("plane", Color("f4f6f8"), 0.3, 0.2)
	var hull := []
	for k in 15:
		var t := k / 14.0
		hull.append(m.circle(Vector3(-82 + (2.0 * pow(maxf(0, t - 0.7) / 0.3, 2.0)) * 0, 5.4 + 1.4 * pow(maxf(0.0, t - 0.7) / 0.3, 1.6), 22 - t * 52), 2.3 * pow(sin(PI * clampf(t * 0.93 + 0.05, 0.0, 1.0)), 0.35) * (1.0 if t < 0.7 else 1.0 - (t - 0.7) * 2.4), Vector3.RIGHT, Vector3.UP, 20))
	m.use(P).loft(hull, true)
	m.quad(Vector3(-82, 5, 4), Vector3(-82, 5, -4), Vector3(-104, 6, -11), Vector3(-104, 6, -8)); m.quad(Vector3(-82, 4.9, -4), Vector3(-82, 4.9, 4), Vector3(-104, 5.9, -8), Vector3(-104, 5.9, -11))
	m.quad(Vector3(-82, 5, -4), Vector3(-82, 5, 4), Vector3(-60, 6, -8), Vector3(-60, 6, -11)); m.quad(Vector3(-82, 4.9, 4), Vector3(-82, 4.9, -4), Vector3(-60, 5.9, -11), Vector3(-60, 5.9, -8))
	m.use(Mats.flat("tail", Color("1c3f8f"), 0.35)).box(Vector3(-82, 11, -28), Vector3(0.35, 8, 4.5))
	m.xf = Transform3D()
	m.node(self, true, 900.0)

# The expressway and the hill country

const EX := 6
## From where mountains stand all round, for the routes that climb to them.
const PEAKS := {4: 2900.0, 6: 4350.0}
var _near := 0.0
var _low := 0.0
var _ring: MeshInstance3D

const GANTRIES := [[680.0, "ex0"], [1300.0, "ex1"], [1950.0, "ex2"], [2620.0, "ex3"]]
## What there is to run into on the expressway: the barrier, the toll booths and the posts of the signs.
func _barriers() -> void:
	for q in Route.info.express:
		var s: float = q[0]
		while s < q[1]:
			solid("wall", s + 5.0, 0.0, 5.05, 0.28, 0.95)
			s += 10.0
		for p in GANTRIES: solid("post", p[0], -11.3, 0.2, 0.0, 9.0)
	for s: float in Route.info.tolls:
		for x in [-8.3, 0.0, 8.3]: solid("wall", s, x, 3.7, 0.52, 2.5)
		for x in [-11.6, 11.6]: for z in [-3.2, 3.2]: solid("post", s - z, x, 0.16, 0.0, 6.0)

## Toll gates: a roof across the road with a booth for each lane. Toll (toll.gd) works the arms.
func _tolls() -> void:
	for s: float in Route.info.tolls:
		var m := MB.new()
		m.xf = Route.frame(s, 0.0)
		var steel := Mats.flat("steel", Color("7d888e"), 0.35, 0.6)
		m.use(Mats.paint(Color("0c5a34"))).box(Vector3(0, 6.3, 0), Vector3(25.0, 0.7, 9.0))
		m.use(Mats.photo("plaster"), Color("f2f2ec")).box(Vector3(0, 5.9, 0), Vector3(24.6, 0.12, 8.6), 3.0)
		m.use(steel)
		for x in [-11.6, 0.0, 11.6]: for z in [-3.2, 3.2]: m.tube(Vector3(x, 0, z), Vector3(x, 6.0, z), 0.16, 0.16, 12)
		for x in [-8.3, 0.0, 8.3]:
			m.use(Mats.concrete(), Color("e2c23a")).box(Vector3(x, 0.12, 0), Vector3(1.05, 0.24, 7.4), 2.0)
			m.use(Mats.photo("plaster"), Color("e8ece8")).box(Vector3(x, 0.8, 0), Vector3(0.95, 1.2, 2.3), 3.0)
			m.use(Mats.dark_glass()).box(Vector3(x, 1.85, 0), Vector3(0.9, 0.9, 2.2))
			m.use(Mats.paint(Color("0c5a34"))).box(Vector3(x, 2.4, 0), Vector3(1.2, 0.16, 2.7))
		m.use(Mats.board("toll", Mats.BOARD))
		for q in [1.0, -1.0]:
			var z: float = q * 4.56
			m.quad(Vector3(-4.8 * q, 5.75, z), Vector3(4.8 * q, 5.75, z), Vector3(4.8 * q, 7.65, z), Vector3(-4.8 * q, 7.65, z))
		m.xf = Transform3D()
		m.node(self, true, 700.0)

## Green signs over the expressway.
func _gantries() -> void:
	if Route.now != EX: return
	for q in GANTRIES:
		var m := MB.new()
		m.xf = Route.frame(q[0], 0.0)
		m.use(Mats.flat("steel", Color("7d888e"), 0.35, 0.6))
		m.tube(Vector3(-11.3, 0, 0), Vector3(-11.3, 9.2, 0), 0.2, 0.17, 12)
		for y in [8.9, 6.1]: m.box(Vector3(-6.3, y, 0), Vector3(10.4, 0.16, 0.16))
		for k in 6: m.box(Vector3(-11.0 + k * 1.9, 7.5, 0), Vector3(0.08, 2.8, 0.08))
		m.use(Mats.trim()).box(Vector3(-4.7, 7.5, 0.16), Vector3(6.9, 3.5, 0.08))
		m.use(Mats.board(q[1], Mats.BOARD))
		m.quad(Vector3(-8.1, 5.8, 0.21), Vector3(-1.3, 5.8, 0.21), Vector3(-1.3, 9.2, 0.21), Vector3(-8.1, 9.2, 0.21))
		m.xf = Transform3D()
		m.node(self, true, 700.0)

## Mountains on the horizon, carried along with the eye.
func _peaks() -> void:
	if not PEAKS.has(Route.now): return
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.5
	n.fractal_octaves = 4
	n.fractal_gain = 0.42
	var m := MB.new()
	for ring in 2:
		var R := 1250.0 + ring * 650.0
		m.use(Mats.flat("peak%d" % ring, Color("35552f") if ring == 0 else Color("3f5a68"), 1.0))
		var top := func(a: float) -> Vector3:
			var h := 60.0 + ring * 110.0 + (n.get_noise_2d(cos(a) * 3.4 + ring * 9.0, sin(a) * 3.4) + 0.3) * (210.0 + ring * 190.0)
			return Vector3(cos(a) * R, maxf(40.0, h), sin(a) * R)
		for i in 260:
			var a := TAU * i / 260.0
			var b := TAU * (i + 1) / 260.0
			var p: Vector3 = top.call(a)
			var q: Vector3 = top.call(b)
			m.quad(Vector3(p.x, -60, p.z) * Vector3(0.75, 1, 0.75), Vector3(q.x, -60, q.z) * Vector3(0.75, 1, 0.75), q, p)
			m.quad(Vector3(q.x, -60, q.z) * Vector3(0.75, 1, 0.75), Vector3(p.x, -60, p.z) * Vector3(0.75, 1, 0.75), p, q)
	_ring = m.node(self, false)
	_ring.visible = false

## Rows of clipped tea bushes on the slopes that rise on the right.
func _tea(r: RandomNumberGenerator) -> void:
	var m := MB.new().use(Mats.flat("tea", Color("4f7d2a"), 0.95))
	m.ball(Vector3(0, 0.25, 0), 0.85, 0.55, 7, true)
	var bush := m.mesh()
	for q in Route.info.cliffs:
		if q[2] < 0: continue
		var s: float = q[0] + 25.0
		while s < q[1] - 25.0:
			var at := []
			for i in 32: for j in 13:
				if j % 6 == 5: continue
				var u := s + i * 1.55 + r.randf_range(-0.15, 0.15)
				var d := 16.0 + j * 2.1
				if u < q[1] - 25.0: at.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(1.0, r.randf_range(0.8, 1.15), 1.0)), Route.place(u, d, Route.terrain(u, d) - 0.15)))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = bush
			mm.instance_count = at.size()
			for i in at.size(): mm.set_instance_transform(i, at[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.visibility_range_end = 190.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			s += 49.6

## Ravana Falls beside the road below Ella.
func _falls(s: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.11
	n.fractal_octaves = 4
	# A rock face in steps: how far back and how high it is at a share of the way up, a little different everywhere.
	const STEPS := 5.0
	var face := func(u: float, v: float) -> Vector3:
		var k := v * STEPS
		var f := k - floorf(k)
		var back := (floorf(k) + smoothstep(0.55, 1.0, f)) * 6.0
		var up := (floorf(k) + smoothstep(0.0, 0.72, f)) * 8.0
		var rough := clampf(absf(u) / 5.0, 0.25, 1.0)
		back += n.get_noise_2d(u * 1.3, v * 60.0) * 5.0 * rough
		up += n.get_noise_2d(u * 1.7 + 50.0, v * 50.0) * 4.0 * rough * minf(1.0, v * 6.0)
		# The stream has cut a channel; at the sides the rock goes back into the hill.
		back += 1.6 * exp(-u * u / 14.0) + pow(absf(u) / 26.0, 3.0) * 16.0
		return Route.place(s + u, -(14.2 + back), up - 0.8)
	var m := MB.new().use(Mats.photo("ground"))
	const NU := 44
	const NV := 40
	for j in NV: for i in NU:
		var u0 := lerpf(-27.0, 27.0, i / float(NU))
		var u1 := lerpf(-27.0, 27.0, (i + 1) / float(NU))
		var v0 := j / float(NV)
		var v1 := (j + 1) / float(NV)
		var shade := 0.95 + 0.4 * n.get_noise_2d(u0 * 3.0, v0 * 120.0)
		# Moss on the ledges, dark wet stone beside the water.
		var flat_ := fmod(v0 * STEPS, 1.0) > 0.7
		m.col = (Color(0.62, 0.78, 0.38) if flat_ and absf(u0) > 5.0 else Color(shade, shade * 0.96, shade * 0.9)) * (0.6 if absf(u0) < 5.0 else 1.0)
		m.col.a = 1.0
		m.quad(face.call(u0, v0), face.call(u1, v0), face.call(u1, v1), face.call(u0, v1), Rect2(u0 / 5.0, v0 * 10.0, (u1 - u0) / 5.0, 10.0 / NV))
	# Three streams of white water that join and part on the way down.
	m.use(Mats.flat("foam", Color("ffffff"), 0.9))
	for q in [[0.0, 2.1, 0.0], [-3.1, 0.8, 1.3], [2.9, 0.9, 2.6]]:
		for j in NV * 2:
			var v0 := j / (NV * 2.0)
			var v1 := (j + 1) / (NV * 2.0)
			var P := func(v: float, sd: float) -> Vector3:
				var mid: float = q[0] * (0.6 + 0.4 * sin(v * 9.0 + q[2])) + 0.35 * sin(v * 31.0 + q[2])
				var wide: float = q[1] * (0.75 + 0.35 * sin(v * 23.0 + q[2] * 2.0))
				var at: Vector3 = face.call(mid + sd * wide, v)
				return at + (Route.place(s, 0.0) - Route.place(s, -1.0)) * 0.45 + Vector3(0, 0.22, 0)
			var white := 0.95 + 0.05 * sin(j * 1.7 + q[2] * 3.0)
			m.col = Color(white, white, white)
			m.quad(P.call(v0, -1.0), P.call(v0, 1.0), P.call(v1, 1.0), P.call(v1, -1.0))
	m.col = Color.WHITE
	m.node(self, true, 700.0)
	var p := MB.new()
	p.use(Mats.shared("water")).ribbon(s - 9.0, s + 9.0, -14.6, -11.6, 0.05, 0.05, 4.0)
	p.node(self, false, 300.0)
	# Spray.
	var g := GPUParticles3D.new()
	g.amount = 60
	g.lifetime = 2.2
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.5, 2.0, 3.5)
	pm.direction = Vector3.UP
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, -0.5, 0)
	pm.scale_min = 1.5
	pm.scale_max = 4.0
	g.process_material = pm
	var q := QuadMesh.new()
	var fog := StandardMaterial3D.new()
	fog.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fog.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fog.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var soft := GradientTexture2D.new()
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	fog.albedo_texture = soft
	fog.albedo_color = Color(0.92, 0.96, 1.0, 0.09)
	q.material = fog
	g.draw_pass_1 = q
	g.visibility_range_end = 160.0
	add_child(g)
	g.position = Route.place(s, -14.0, 1.5)

## The Nine Arch Bridge at Demodara, down in the valley, with a train on it.
func _arches(s: float) -> void:
	var m := MB.new()
	m.xf = Route.frame(s, 58.0, -36.0, PI / 2)
	var stone := Mats.photo("concrete")
	var H := 24.0
	m.use(stone, Color("b7a68c"))
	for k in 10:
		m.box(Vector3(-46.0 + k * 10.2, H / 2.0 - 6.0, 0), Vector3(2.3, H + 6.0, 6.4), 3.0)
	for k in 9:
		var c := -40.9 + k * 10.2
		for i in 12:
			var x := -3.95 + (i + 0.5) * 7.9 / 12.0
			var y := H - 6.2 + sqrt(maxf(0.0, 3.95 * 3.95 - x * x))
			m.box(Vector3(c + x, (y + H) / 2.0, 0), Vector3(0.67, H - y, 6.0), 3.0)
	m.box(Vector3(0, H + 0.3, 0), Vector3(110.0, 0.7, 7.0), 3.0)
	for z in [-3.3, 3.3]: m.box(Vector3(0, H + 1.1, z), Vector3(110.0, 1.0, 0.4), 3.0)
	m.use(Mats.flat("rail", Color("3a3d40"), 0.5, 0.4))
	for z in [-0.8, 0.8]: m.box(Vector3(0, H + 0.75, z), Vector3(110.0, 0.14, 0.1))
	# The blue hill train.
	for k in 4:
		var x := -24.0 + k * 15.2
		m.use(Mats.paint(Color("1f4f9c"))).box(Vector3(x, H + 2.7, 0), Vector3(14.6, 2.6, 2.9))
		m.use(Mats.flat("cream", Color("e9dfc0"), 0.5)).box(Vector3(x, H + 2.1, 0), Vector3(14.62, 0.4, 2.94))
		m.use(Mats.dark_glass())
		for i in 7: for z in [-1.47, 1.47]: m.box(Vector3(x - 6.0 + i * 2.0, H + 3.2, z), Vector3(1.2, 0.9, 0.04))
		m.use(Mats.trim()).box(Vector3(x, H + 1.15, 0), Vector3(13.6, 0.6, 2.2))
		m.use(Mats.flat("roofg", Color("8d9498"), 0.6)).box(Vector3(x, H + 4.1, 0), Vector3(14.6, 0.25, 2.6))
	m.xf = Transform3D()
	m.node(self, true, 900.0)

# The central bus stand

## Buses in the other bays: [route, livery, where to get on].
var stand := []
const STAND_BUS := [0, 1, 5, 2, 4, 3, 4]
func _stand(city: bool) -> void:
	var Y := Route.YARD_Y
	var grey := Mats.photo("concrete")
	var steel := Mats.flat("steel", Color("7d888e"), 0.35, 0.6)
	for k in Routes.ALL.size():
		if k == Route.now: continue
		var i: int = STAND_BUS[k]
		var size := BusModel.kind(i)
		solid("wall", -10.0, Route.bay(k), size.L, size.W, size.H, 0.0, Y)
		stand.append([k, i, Route.place(-10.0 - size.doors[0].z, Route.bay(k) - size.W, Y)])
		if not city: continue
		var v := Vehicles.make("coaster" if size.L < 5.0 else "bus", "%d@%d" % [i, k])
		add_child(v)
		v.transform = Route.frame(-10.0, Route.bay(k), Y)
		v.body.lod_bias = 0.5
		if absi(k - Route.now) > 1: v.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in Routes.ALL.size():
		var c := Route.bay(k) - 2.65
		for q in 4: solid("post", -18.0 + q * 5.8, c, 0.09, 0.0, 3.6)
	# Walls round the yard, and the terminal building at the back.
	for k in 3: solid("wall", -58.0 + k * 21.0, Route.YARD_D - 6.0, 10.0, 6.0, 12.0)
	for k in 7: solid("wall", 9.0 + k * 6.2, Route.YARD_D - 0.3, 3.2, 0.2, 2.0)
	for k in 7: solid("wall", Route.YARD1 + 0.6, -13.5 - k * 5.0, 0.2, 2.6, 2.0)
	for k in 7: solid("wall", Route.YARD0 - 0.6, -13.5 - k * 5.0, 0.2, 2.6, 2.0)
	solid("wall", 42.0, -40.0, 5.5, 5.5, 5.0)
	solid("wall", -55.0, -38.0, 3.0, 1.7, 3.0)
	for q in [[-44.0, -22.0], [-44.5, -27.0], [-60.0, -22.5]]: solid("wall", q[0], q[1], 5.3, 1.25, 3.2, 0.0, Y)
	solid("wall", -30.0, -12.3, 1.5, 1.1, 2.8)
	if not city: return
	var m := MB.new()
	m.use(grey, Color("a9a59b")).ribbon(Route.YARD0, Route.YARD1, Route.YARD_D, -10.58, Y, Y, 4.0)
	m.use(grey, Color("8e8a80")).ribbon(Route.YARD0, Route.YARD1, Route.YARD_D - 0.02, Route.YARD_D, -1.0, Y, 3.0)
	for s in [Route.YARD0, Route.YARD1]: m.ribbon(s - 0.05, s + 0.05, Route.YARD_D, -10.6, Y - 0.02, Y - 0.02, 3.0, 0.05)
	for k in Routes.ALL.size():
		var c := Route.bay(k) - 2.65
		m.use(grey, Color("d5d0c4")).ribbon(-19.0, 0.0, c - 0.95, c + 0.95, Y + 0.15, Y + 0.15, 2.0)
		m.use(grey, Color("e0b21e")).ribbon(-19.0, 0.0, c + 0.94, c + 0.96, Y + 0.15, Y - 0.02, 2.0)
		m.ribbon(-19.0, 0.0, c - 0.96, c - 0.94, Y - 0.02, Y + 0.15, 2.0)
	m.node(self, true, 420.0)
	var pm := MB.new().use(Mats.shared("paint"), Color("e6e3d8").srgb_to_linear())
	for k in Routes.ALL.size():
		for x in [-1.55, 1.55]: pm.ribbon(-18.0, 2.0, Route.bay(k) + x - 0.06, Route.bay(k) + x + 0.06, Y + 0.012, Y + 0.012, 1.0)
	pm.node(self, false, 200.0)
	# Roofs over the platforms, with the number of the route hanging at the front.
	m = MB.new()
	for k in Routes.ALL.size():
		var c := Route.bay(k) - 2.65
		for q in 4:
			m.xf = Route.frame(-18.0 + q * 5.8, c, Y + 0.15)
			m.use(steel).tube(Vector3.ZERO, Vector3(0, 3.6, 0), 0.07, 0.07, 10)
			m.box(Vector3(0, 3.55, 0), Vector3(2.1, 0.08, 0.08))
			if q < 3:
				m.use(Mats.paint(Color("a51f24"))).box(Vector3(-0.55, 3.72, -2.9), Vector3(1.2, 0.05, 6.0)); m.box(Vector3(0.55, 3.72, -2.9), Vector3(1.2, 0.05, 6.0))
				m.use(steel).box(Vector3(0, 0.45, -2.9), Vector3(0.4, 0.05, 2.6)); m.box(Vector3(0, 0.22, -2.9), Vector3(0.08, 0.44, 1.8))
		m.xf = Route.frame(0.3, c, Y)
		m.use(Mats.trim()).box(Vector3(0, 3.1, 0), Vector3(1.9, 1.24, 0.08))
		m.use(Mats.board("bay%d" % k, Mats.BOARD))
		m.quad(Vector3(0.9, 2.52, -0.05), Vector3(-0.9, 2.52, -0.05), Vector3(-0.9, 3.68, -0.05), Vector3(0.9, 3.68, -0.05))
		m.quad(Vector3(-0.9, 2.52, 0.05), Vector3(0.9, 2.52, 0.05), Vector3(0.9, 3.68, 0.05), Vector3(-0.9, 3.68, 0.05))
	m.xf = Transform3D()
	_lamps_near(m.node(self, true, 300.0), -50.0)
	m = MB.new()
	var far := MB.new()
	for k in 3: _block(m, far, Route.frame(-58.0 + k * 21.0, Route.YARD_D - 7.0, -0.1, PI / 2), 20.6, 12.0, 3, Color("efe2c8"), 3, true, true)
	m.xf = Route.frame(-37.0, Route.YARD_D - 0.55, 0.0, PI / 2)
	m.use(Mats.trim()).box(Vector3(0, 8.4, -0.1), Vector3(19.4, 3.9, 0.2))
	m.use(Mats.board("stand_6" if Route.now == EX else "stand", Mats.BOARD)).quad(Vector3(-9.5, 6.55, 0.03), Vector3(9.5, 6.55, 0.03), Vector3(9.5, 10.25, 0.03), Vector3(-9.5, 10.25, 0.03))
	# Yard walls.
	m.xf = Transform3D()
	m.use(Mats.photo("plaster"), Color("d9cdb2"))
	for q in [[Route.YARD_D - 0.32, Route.YARD_D - 0.3, 2.0, 0.0], [Route.YARD_D - 0.5, Route.YARD_D - 0.3, 2.0, 2.0], [Route.YARD_D - 0.5, Route.YARD_D - 0.48, 0.0, 2.0]]: m.ribbon(4.0, Route.YARD1 + 0.6, q[0], q[1], q[2], q[3], 3.0)
	# Tea and short eats.
	m.xf = Route.frame(-55.0, -38.0, Y, PI / 2)
	m.use(Mats.photo("plaster"), Color("7fb3a0")).box(Vector3(0, 1.4, -1.5), Vector3(6, 2.8, 0.2), 3.0); m.box(Vector3(-2.9, 1.4, 0), Vector3(0.2, 2.8, 3), 3.0); m.box(Vector3(2.9, 1.4, 0), Vector3(0.2, 2.8, 3), 3.0); m.box(Vector3(0, 0.55, 1.4), Vector3(6, 1.1, 0.25), 3.0)
	m.use(Mats.paint(Color("a51f24"))).box(Vector3(0, 2.86, 0.3), Vector3(6.6, 0.1, 4.2))
	m.use(Mats.board("canteen", Mats.BOARD)).quad(Vector3(-2.8, 2.92, 2.3), Vector3(2.8, 2.92, 2.3), Vector3(2.8, 3.85, 2.3), Vector3(-2.8, 3.85, 2.3))
	m.use(Mats.flat("stool", Color("c8402a"), 0.5))
	for k in 6: m.tube(Vector3(-2.5 + k, 0, 2.6 + (k % 2) * 0.7), Vector3(-2.5 + k, 0.45, 2.6 + (k % 2) * 0.7), 0.17, 0.14, 10)
	# Buses resting between trips.
	for q in [["1@5", -44.0, -22.0], ["0@4", -44.5, -27.0], ["3@0", -60.0, -22.5]]:
		var v := Vehicles.make("bus", q[0])
		add_child(v)
		v.transform = Route.frame(q[1], q[2], Y)
		v.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.body.visibility_range_end = 130.0
	for s in [Route.YARD0 - 0.6, Route.YARD1 + 0.6]:
		for k in 7:
			m.xf = Route.frame(s, -13.5 - k * 5.0, 0.0)
			m.use(Mats.photo("plaster"), Color("d9cdb2")).box(Vector3(0, 1.0, 0), Vector3(5.1, 2.0, 0.25), 3.0)
	# Garage in the corner: an open shed with a pit, tools and tyres.
	m.xf = Route.frame(42.0, -40.0, Y)
	m.use(Mats.photo("plaster"), Color("8f9aa0")).box(Vector3(0, 2.2, -5.4), Vector3(11, 4.4, 0.25), 3.0); m.box(Vector3(-5.4, 2.2, 0), Vector3(0.25, 4.4, 11), 3.0); m.box(Vector3(5.4, 2.2, 0), Vector3(0.25, 4.4, 11), 3.0)
	m.use(Mats.paint(Color("40505c"))).box(Vector3(0, 4.5, 0), Vector3(12, 0.14, 12))
	m.use(Mats.trim()).box(Vector3(0, 5.3, 5.6), Vector3(10.4, 1.6, 0.12))
	m.use(Mats.board("garage", Mats.BOARD)).quad(Vector3(-5, 4.6, 5.68), Vector3(5, 4.6, 5.68), Vector3(5, 6.0, 5.68), Vector3(-5, 6.0, 5.68))
	m.use(Mats.tyre())
	for k in 9: m.tube(Vector3(-4.2 + (k / 3) * 1.1, 0.02 + (k % 3) * 0.3, -4.2), Vector3(-4.2 + (k / 3) * 1.1, 0.3 + (k % 3) * 0.3, -4.2), 0.5, 0.5, 18)
	m.use(Mats.paint(Color("b3121a"))).box(Vector3(3.6, 0.6, -4.4), Vector3(1.6, 1.2, 0.7)); m.box(Vector3(4.6, 1.4, -1.5), Vector3(0.6, 0.12, 2.8))
	# The time keeper's booth.
	m.xf = Route.frame(-30.0, -12.3, Y, PI / 2)
	m.use(Mats.photo("plaster"), Color("e9cf8e")).box(Vector3(0, 0.55, 0), Vector3(3, 1.1, 2.2), 3.0)
	for x in [-1.4, 1.4]: for z in [-1.0, 1.0]: m.box(Vector3(x, 1.7, z), Vector3(0.14, 1.3, 0.14), 3.0)
	m.use(Mats.paint(Color("40505c"))).box(Vector3(0, 2.42, 0), Vector3(3.5, 0.12, 2.8))
	m.use(Mats.board("timekeeper", Mats.BOARD)).quad(Vector3(-1.5, 2.5, 1.35), Vector3(1.5, 2.5, 1.35), Vector3(1.5, 3.06, 1.35), Vector3(-1.5, 3.06, 1.35))
	m.xf = Transform3D()
	_lamps_near(m.node(self, true, 500.0), -50.0)
	far.xf = Transform3D()
	far.node(self, true, 200.0)
	# People waiting for the other buses.
	var who := ["Male_Adult_14/idle", "Female_Adult_05/idle", "Business_Male_06/idle", "Male_Adult_20/idle2"]
	for w in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = People.still(who[w].get_slice("/", 0), who[w].get_slice("/", 1))
		var at := []
		for k in Routes.ALL.size():
			if k == Route.now: continue
			# Only near the player: they are the heaviest thing here.
			if absi(k - Route.now) > 2: continue
			for n in 1: at.append(Route.frame(-17.0 + _r.randf() * 13.0, Route.bay(k) - 2.65 + _r.randf_range(-0.55, 0.55), Y + 0.15, _r.randf_range(-0.9, 0.9) - PI / 2))
		mm.instance_count = at.size()
		for n in at.size(): mm.set_instance_transform(n, at[n])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 60.0
		mi.lod_bias = 0.3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _bridge() -> void:
	var m := MB.new()
	var c := Route.CANAL_S
	m.use(Mats.shared("water")).ribbon(c - 13, c + 13, -170, 170, -2.6, -2.6, 4.0)
	for d in [-10.75, 10.75]:
		for i in 16:
			m.xf = Route.frame(c - 15 + i * 2, d)
			if i % 2 == 0: solid("wall", c - 14 + i * 2, d, 2.0, 0.15, 1.15)
			m.use(Mats.photo("concrete"), Color("f1f1ec") if i % 2 else Color("2a2a2c")).box(Vector3(0, 0.6, 0), Vector3(0.3, 1.1, 2.02), 2.0)
	m.xf = Transform3D()
	m.node(self, true, 500.0)

## Draws everything up to this share of its usual distance.
func reach(share: float) -> void:
	for n in get_children():
		var v := n as GeometryInstance3D
		if v == null or v.visibility_range_end <= 0.0: continue
		if not v.has_meta("far"): v.set_meta("far", v.visibility_range_end)
		v.visibility_range_end = (v.get_meta("far") as float) * share

func update(t: float, focus: Vector3, eye: Vector3) -> void:
	_near = Route.project(focus.x, focus.z, _near).x
	for i in Route.CROSSINGS.size():
		var on := Route.light(i, t)
		var manned: bool = officers.has(i)
		# Where an officer is in charge the signal just blinks amber.
		var l := Vector4(0, 1.0 if fmod(t, 1.0) < 0.5 else 0.0, 0, 0) if manned else Vector4(1.0 if on == 0 else 0.0, 1.0 if on == 1 else 0.0, 1.0 if on == 2 else 0.0, 0)
		for n: MeshInstance3D in _signals[i]:
			if n.get_meta("lit", Vector4.ZERO) == l: continue
			n.set_meta("lit", l)
			n.set_instance_shader_parameter("lit", l)
		if manned: officers[i][1].pose = "go" if on == 0 else "stop"
	_low = lerpf(_low, maxf(Route.cliff(_near).x, maxf(Route.cliff(_near + 170.0).x, Route.cliff(_near - 120.0).x)), 0.02)
	if _floor: _floor.position = Vector3(eye.x, focus.y - 14 - 44.0 * _low, eye.z)
	if _ring:
		var up := smoothstep(0.0, 1.0, inverse_lerp(PEAKS[Route.now], PEAKS[Route.now] + 700.0, _near))
		_ring.visible = up > 0.01
		_ring.transform = Transform3D(Basis().scaled(Vector3(1.0, maxf(0.01, up), 1.0)), Vector3(eye.x, focus.y - 70.0, eye.z))
	if raining: _rain.position = eye + Vector3(0, 11, 0)
