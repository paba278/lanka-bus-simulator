class_name MB
## Builds meshes from simple parts, one surface for each real material, with normals, tangents and vertex colours.

class Buf:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	var x := PackedInt32Array()      # which picture, roughness, metal, lamp group
	var q := PackedFloat32Array()    # vehicles: axle height, axle z, wheel, part number
	var far := []                    # real models: where their triangles begin and end, and what to draw instead from further off

var bufs := {}
var b: Buf
var col := Color.WHITE
var xf := Transform3D()
## Material for ordinary parts.
var main: Material
## Shade where things meet the ground: darkest at height floor_y, gone by floor_y + rise.
var floor_y := -1e9
var rise := 2.5
var ao := 1.0
## Vehicles only: the part being built and the wheel it turns with (axle height, axle z, 1 for back wheels or 3 + x for steered ones).
var car := false
var part := 0.0
## Vehicles only: the space each part takes up, by number.
var parts := {}
var axle := Vector3.ZERO
var _x := 0
var _at := Vector2.ZERO
var _size := Vector2.ONE

func _init(vehicle := false, usual: Material = null) -> void:
	car = vehicle
	main = usual if usual else Mats.shared("vehicle" if vehicle else "solid")

func use(m, color := Color.WHITE) -> MB:
	var to: Material = main
	col = color
	_at = Vector2.ZERO
	_size = Vector2.ONE
	if m is Mats.Look:
		if m.to: to = m.to
		col = m.tint * color
		_x = m.data
		_at = m.at
		_size = m.size
	else:
		to = m
		_x = 0
	if not bufs.has(to): bufs[to] = Buf.new()
	b = bufs[to]
	return self

func vert(p: Vector3, n: Vector3, t: Vector3, uv: Vector2) -> int:
	b.p.append(xf * p)
	b.n.append((xf.basis * n).normalized())
	var tt := (xf.basis * t).normalized()
	b.t.append(tt.x); b.t.append(tt.y); b.t.append(tt.z); b.t.append(1.0)
	b.u.append(_at + uv * _size)
	b.c.append(Color(col.r, col.g, col.b, col.a * ao * clampf((p.y - floor_y) / rise * 0.55 + 0.45, 0.45, 1.0)))
	b.x.append(_x)
	if car:
		b.q.append_array(PackedFloat32Array([axle.x, axle.y, axle.z, part]))
		if part > 0.0:
			var k := int(part)
			parts[k] = parts[k].expand(xf * p) if parts.has(k) else AABB(xf * p, Vector3.ZERO)
	return b.p.size() - 1

## Corners run anticlockwise from bottom left as seen from the front; uv is the rect (left, top, width, height).
func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv := Rect2(0, 0, 1, 1)) -> void:
	var n := (p2 - p0).cross(p3 - p1).normalized()
	var t := p1 - p0
	if t.length_squared() < 1e-9: t = p2 - p3
	var a := vert(p0, n, t, Vector2(uv.position.x, uv.end.y))
	vert(p1, n, t, uv.end)
	vert(p2, n, t, Vector2(uv.end.x, uv.position.y))
	vert(p3, n, t, uv.position)
	b.i.append_array(PackedInt32Array([a, a + 2, a + 1, a, a + 3, a + 2]))

## The same, cut into pieces of about step metres so that it can be dented.
func sheet(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, step: float, uv := Rect2(0, 0, 1, 1)) -> void:
	var nx := clampi(roundi(maxf(p0.distance_to(p1), p3.distance_to(p2)) / step), 1, 80)
	var ny := clampi(roundi(maxf(p0.distance_to(p3), p1.distance_to(p2)) / step), 1, 80)
	var n := (p2 - p0).cross(p3 - p1).normalized()
	var a := b.p.size()
	for j in ny + 1:
		var v := float(j) / ny
		var l := p0.lerp(p3, v)
		var r := p1.lerp(p2, v)
		for i in nx + 1:
			var u := float(i) / nx
			vert(l.lerp(r, u), n, p1 - p0, uv.position + Vector2(u, 1.0 - v) * uv.size)
	for j in ny: for i in nx:
		var q := a + j * (nx + 1) + i
		b.i.append_array(PackedInt32Array([q, q + nx + 2, q + 1, q, q + nx + 1, q + nx + 2]))

## Box centred on c. uvm is how many metres one picture covers; cut makes it dentable.
func box(c: Vector3, s: Vector3, uvm := 1.0, cut := 0.0) -> void:
	var x := Vector3(s.x / 2, 0, 0)
	var y := Vector3(0, s.y / 2, 0)
	var z := Vector3(0, 0, s.z / 2)
	_side(c + z, x, y, uvm, cut); _side(c - z, -x, y, uvm, cut)
	_side(c + x, -z, y, uvm, cut); _side(c - x, z, y, uvm, cut)
	_side(c + y, x, -z, uvm, cut)
	# Nobody sees under things that stand on the ground.
	if car or c.y - s.y / 2 > 0.8: _side(c - y, x, z, uvm, cut)

func _side(c: Vector3, r: Vector3, u: Vector3, uvm: float, cut: float) -> void:
	var w := r.length() * 2.0 / uvm
	var h := u.length() * 2.0 / uvm
	if cut > 0.0: sheet(c - r - u, c + r - u, c + r + u, c - r + u, cut, Rect2(0, -h, w, h))
	else: quad(c - r - u, c + r - u, c + r + u, c - r + u, Rect2(0, -h, w, h))

## Smooth surface through rings of points; each ring runs anticlockwise seen from the end the rings advance towards.
func loft(rings: Array, caps := true, uvs := Vector2(1, 1)) -> void:
	var m := rings.size()
	var k: int = rings[0].size()
	var base := b.p.size()
	var len_v := 0.0
	for j in m:
		var r: PackedVector3Array = rings[j]
		var r0: PackedVector3Array = rings[maxi(j - 1, 0)]
		var r1: PackedVector3Array = rings[mini(j + 1, m - 1)]
		if j > 0: len_v += (r[0] - rings[j - 1][0]).length()
		var along := 0.0
		var closed := r[0].distance_squared_to(r[k - 1]) < 1e-8
		for i in k:
			if i > 0: along += (r[i] - r[i - 1]).length()
			var du := r[mini(i + 1, k - 1)] - r[maxi(i - 1, 0)]
			if closed and (i == 0 or i == k - 1): du = r[1] - r[k - 2]
			var n := du.cross(r1[i] - r0[i])
			if n.length_squared() < 1e-12: n = Vector3.UP
			vert(r[i], n, du, Vector2(along, -len_v) * uvs)
	var idx := PackedInt32Array()
	for j in m - 1:
		for i in k - 1:
			var a := base + j * k + i
			idx.append_array(PackedInt32Array([a, a + k + 1, a + 1, a, a + k, a + k + 1]))
	b.i.append_array(idx)
	if caps:
		for e in [0, m - 1]:
			var r: PackedVector3Array = rings[e]
			var c := Vector3.ZERO
			for q in r: c += q
			c /= k
			var out: Vector3 = (c - (rings[1][0] + rings[1][k / 2]) / 2.0) if e == 0 else (c - (rings[m - 2][0] + rings[m - 2][k / 2]) / 2.0)
			var nn := (r[1] - r[0]).cross(r[k / 2] - r[0]).normalized()
			if nn.dot(out) < 0.0: nn = -nn
			var ci := vert(c, nn, Vector3.RIGHT, Vector2(0.5, 0.5))
			for q in r: vert(q, nn, Vector3.RIGHT, Vector2.ZERO)
			for i in k - 1:
				if e == 0: b.i.append_array(PackedInt32Array([ci, ci + 1 + i, ci + 2 + i]))
				else: b.i.append_array(PackedInt32Array([ci, ci + 2 + i, ci + 1 + i]))

func circle(c: Vector3, r: float, ax: Vector3, ay: Vector3, seg: int) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in seg + 1:
		var a := TAU * i / seg
		o.append(c + (ax * cos(a) + ay * sin(a)) * r)
	return o

## Flat round plate with a picture on it; ax and ay point right and up as seen from the front.
func disc(c: Vector3, ax: Vector3, ay: Vector3, seg := 20, bulge := Vector3.ZERO) -> void:
	var n := ax.cross(ay).normalized()
	var a := vert(c + bulge, n, ax, Vector2(0.5, 0.5))
	for i in seg + 1:
		var q := TAU * i / seg
		vert(c + ax * cos(q) + ay * sin(q), (n + (ax * cos(q) + ay * sin(q)).normalized() * bulge.length() * 4.0).normalized(), ax, Vector2(0.5 + cos(q) * 0.5, 0.5 - sin(q) * 0.5))
	for i in seg: b.i.append_array(PackedInt32Array([a, a + 2 + i, a + 1 + i]))

## Tube from a to b.
func tube(p0: Vector3, p1: Vector3, r0: float, r1 := -1.0, seg := 8, caps := true) -> void:
	if r1 < 0.0: r1 = r0
	var f := (p1 - p0).normalized()
	var ax := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized()
	var ay := f.cross(ax)
	loft([circle(p0, r0, ax, ay, seg), circle(p1, r1, ax, ay, seg)], caps)

func ball(c: Vector3, r: float, squash := 1.0, seg := 12, half := false) -> void:
	var rings := []
	var m := maxi(3, seg / 2)
	for j in m + 1:
		var a := lerpf(0.0 if half else -PI / 2.0, PI / 2.0, float(j) / m)
		rings.append(circle(c + Vector3(0, sin(a) * r * squash, 0), maxf(0.0005, cos(a) * r), Vector3.RIGHT, Vector3.FORWARD, seg))
	loft(rings, false)

## Tyre and rim with the axle along x. Steered wheels turn about their own middle.
func wheel(c: Vector3, r: float, w: float, steered := false, seg := 20, cover: Mats.Look = null) -> void:
	axle = Vector3(c.y, c.z, 3.0 + c.x if steered else 1.0)
	use(Mats.tyre())
	var rings := []
	for q in [[-0.36, 0.6], [-0.5, 0.7], [-0.5, 0.92], [-0.4, 1.0], [0.4, 1.0], [0.5, 0.92], [0.5, 0.7], [0.36, 0.6]]: rings.append(circle(c + Vector3(q[0] * w, 0, 0), q[1] * r, Vector3.UP, Vector3.BACK, seg))
	loft(rings, false)
	use(cover if cover else Mats.rim())
	for sd in [-1.0, 1.0]: disc(c + Vector3(sd * w * 0.36, 0, 0), Vector3(0, 0, -sd * r * 0.66), Vector3(0, r * 0.66, 0), seg, Vector3(sd * w * 0.1, 0, 0))
	axle = Vector3.ZERO

## Strip that follows the road.
func ribbon(s0: float, s1: float, d0: float, d1: float, h0, h1, uvm := 4.0, step := 5.0) -> void:
	var n := maxi(1, ceili((s1 - s0) / step))
	var prev := -1
	for i in n + 1:
		var s := lerpf(s0, s1, float(i) / n)
		var y0: float = h0 if h0 != null else Route.terrain(s, d0)
		var y1: float = h1 if h1 != null else Route.terrain(s, d1)
		var a := Route.place(s, d0, y0)
		var c := Route.place(s, d1, y1)
		var fw := Route.place(s + 1.0, d0, y0) - Route.place(s - 1.0, d0, y0)
		var nn := (c - a).cross(fw).normalized()
		var va := vert(a, nn, c - a, Vector2(d0, -s) / uvm)
		vert(c, nn, c - a, Vector2(d1 + (absf(y1 - y0) if d1 - d0 < 0.1 else 0.0), -s) / uvm)
		if prev >= 0: b.i.append_array(PackedInt32Array([prev, va + 1, prev + 1, prev, va, va + 1]))
		prev = va

## Adds a real vehicle from assets/veh, painted. Made by tools/vehicles.py, which also names its parts.
static var _models := {}
func graft(name: String, paint: Color, paint2 := Color.WHITE, paint3 := Color.WHITE) -> Dictionary:
	if not _models.has(name):
		var f := FileAccess.get_file_as_bytes("res://assets/veh/%s.bin" % name)
		var raw := f.slice(4).decompress(f.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
		var h := raw.decode_u32(0)
		var o: Dictionary = JSON.parse_string(raw.slice(4, 4 + h).get_string_from_utf8())
		var at := [4 + h + (-h & 3)]
		var next := func(bytes: int) -> PackedByteArray:
			at[0] += bytes
			return raw.slice(at[0] - bytes, at[0])
		var n := int(o.nv)
		o.p = next.call(n * 12).to_vector3_array()
		o.n = next.call(n * 12).to_vector3_array()
		o.t = next.call(n * 16).to_float32_array()
		o.u = next.call(n * 8).to_vector2_array()
		o.c = next.call(n * 16).to_color_array()
		o.x = next.call(n * 4).to_int32_array()
		o.q = next.call(n * 16).to_float32_array()
		o.i = o.lods.map(func(k: float) -> PackedInt32Array: return next.call(int(k) * 4).to_int32_array())
		# Which layers its own pictures ended up in.
		if o.get("pics", []).size():
			for k in n:
				var l: int = o.x[k] & 255
				if l: o.x[k] = (o.x[k] & ~255) | int(Atlas.SOLID[o.pics[l - 1]][0])
		_models[name] = o
	var o: Dictionary = _models[name]
	if not bufs.has(main): bufs[main] = Buf.new()
	b = bufs[main]
	var base := b.p.size()
	var colors: PackedColorArray = o.c.duplicate()
	var ends := [int(o.paint), int(o.get("paint2", o.paint)), int(o.get("paint3", o.paint))]
	for k in ends[2]:
		var c := paint if k < ends[0] else (paint2 if k < ends[1] else paint3)
		colors[k] = Color(c.r, c.g, c.b, colors[k].a)
	b.p.append_array(o.p); b.n.append_array(o.n); b.t.append_array(o.t); b.u.append_array(o.u); b.c.append_array(colors); b.x.append_array(o.x); b.q.append_array(o.q)
	var lists := []
	for l: PackedInt32Array in o.i:
		if base:
			l = l.duplicate()
			for k in l.size(): l[k] += base
		lists.append(l)
	b.far.append([b.i.size(), b.i.size() + lists[0].size(), lists[1], lists[2]])
	b.i.append_array(lists[0])
	for k: String in o.parts:
		var a: Array = o.parts[k]
		var box := AABB(Vector3(a[0], a[1], a[2]), Vector3(a[3] - a[0], a[4] - a[1], a[5] - a[2]))
		parts[int(k)] = parts[int(k)].merge(box) if parts.has(int(k)) else box
	return o

## The same surface with fewer triangles, for further off: by how big an error it makes, in metres.
## Too small a number here shows a crumpled car from close by when the game runs at its lowest sharpness.
func _lods(f: Buf) -> Dictionary:
	var o := {}
	if f.far.is_empty(): return o
	for k in 2:
		var l := PackedInt32Array()
		var from := 0
		for r in f.far:
			l.append_array(f.i.slice(from, r[0]))
			l.append_array(r[2 + k])
			from = r[1]
		l.append_array(f.i.slice(from))
		o[[0.07, 0.28][k]] = l
	return o

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if car: m.set_meta("parts", parts)
	for k: Material in bufs:
		var f: Buf = bufs[k]
		if f.i.is_empty(): continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.p; a[Mesh.ARRAY_NORMAL] = f.n; a[Mesh.ARRAY_TANGENT] = f.t
		a[Mesh.ARRAY_TEX_UV] = f.u; a[Mesh.ARRAY_COLOR] = f.c; a[Mesh.ARRAY_INDEX] = f.i
		a[Mesh.ARRAY_CUSTOM0] = f.x.to_byte_array()
		var flags := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if car:
			a[Mesh.ARRAY_CUSTOM1] = f.q
			flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], _lods(f), flags)
		m.surface_set_material(m.get_surface_count() - 1, k)
	return m

func node(parent: Node, shadow := true, reach := 0.0) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh()
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if reach > 0.0: i.visibility_range_end = reach
	parent.add_child(i)
	return i
