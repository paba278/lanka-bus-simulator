class_name Mats
## What things are made of. Nearly everything shares a few materials, so a whole street block is drawn in one go;
## a Look says which picture, shine and lamp group one part uses.

enum {DULL, WINDOW, SHOP, STREET, HEAD, TAIL, AD, BOARD, BRAKE, LEFT, RIGHT, BEACON_A, BEACON_B, GREEN, AMBER, RED}

class Look:
	var to: Material            # null: the usual material of the mesh being built
	var data := 0               # picture layer, roughness, metal and lamp group, a byte each
	var at := Vector2.ZERO      # where the picture is in its layer
	var size := Vector2.ONE
	var tint := Color.WHITE

static var _c := {}

static func tex(p: String) -> Texture:
	return load("res://assets/" + p)

static func look(picture: String, rough := 1.0, metal := 0.0, group := DULL, tint := Color.WHITE, to: Material = null) -> Look:
	var l := Look.new()
	var a: Array = Atlas.SOLID[picture]
	l.data = int(a[0]) | roundi(clampf(rough, 0, 1) * 255) << 8 | roundi(clampf(metal, 0, 1) * 255) << 16 | group << 24
	l.at = Vector2(a[1], a[2])
	l.size = Vector2(a[3], a[4])
	l.tint = tint
	l.to = to
	return l

static func flat(name: String, color: Color, rough := 0.7, metal := 0.0) -> Look:
	if not _c.has(name): _c[name] = look("flat", rough, metal, DULL, color)
	return _c[name]
static func paint(color: Color) -> Look:
	return flat("paint" + color.to_html(), color, 0.24, 0.22)
## Photographic surface; the colour given to MB.use tints it.
static func photo(n: String) -> Look:
	if not _c.has(n): _c[n] = leaf(n) if n == "bark" else look(n)
	return _c[n]
static func facade(i: int) -> Look:
	if not _c.has(i): _c[i] = look("facade%d" % i, 1.0, 0.0, WINDOW)
	return _c[i]
## One of 16 shop fronts, each a quarter of a layer wide and high.
static func shop(i: int) -> Look:
	var k := "shop%d" % i
	if not _c.has(k):
		var l := look("shops%d" % (i % 4 / 2 + i / 8 * 2), 0.6, 0.0, SHOP)
		l.at = Vector2(i % 2, i / 4 % 2) / 2.0
		l.size = Vector2(0.5, 0.5)
		_c[k] = l
	return _c[k]
static func board(n: String, group := DULL) -> Look:
	if not _c.has(n): _c[n] = look(n, 0.9, 0.0, group)
	return _c[n]
static func lamp(name: String, color: Color, group: int, picture := "flat") -> Look:
	if not _c.has(name): _c[name] = look(picture, 0.2, 0.0, group, color)
	return _c[name]
static func leaf(n: String) -> Look:
	var l := Look.new()
	l.to = shared("foliage")
	l.data = Atlas.LEAF[n]
	return l

static func tyre() -> Look: return flat("tyre", Color("17171a"), 0.9)
static func rim() -> Look:
	if not _c.has("rim"): _c.rim = look("rim", 0.9, 0.55)
	return _c.rim
static func trim() -> Look: return flat("trim", Color("1d1e20"), 0.6)
static func chrome() -> Look: return flat("chrome", Color("c9ccce"), 0.16, 0.9)
static func dark_glass() -> Look: return flat("dglass", Color("0b1114"), 0.05, 0.3)
static func plain() -> Look: return flat("plain", Color.WHITE, 0.7)
static func metal() -> Look: return flat("metal", Color.WHITE, 0.45, 0.4)
static func concrete() -> Look: return photo("concrete")

## The few real materials.
static func shared(name: String) -> ShaderMaterial:
	if _c.has("to_" + name): return _c["to_" + name]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	var set := func(k: String, v) -> void: m.set_shader_parameter(k, v)
	match name:
		"solid", "vehicle", "glass":
			set.call("pic", tex("arr/solid_c.png"))
			if name != "glass": set.call("bump", tex("arr/solid_n.png"))
			if name != "solid": set.call("crack", float(Atlas.SOLID.crack[0]))
			if name == "vehicle": set.call("crumple", float(Atlas.SOLID.crumple[0]))
		"people":
			set.call("pic", tex("arr/people_c.png")); set.call("bump", tex("arr/people_n.png")); set.call("mark", tex("arr/marks.png"))
		"foliage": set.call("leaf", tex("arr/leaf.png"))
		"mark", "beam": set.call("shape", tex("arr/marks.png"))
		"road":
			for k in ["d", "n", "r"]: set.call("asphalt_" + k, tex("tex/asphalt_%s.jpg" % k))
		"paint": set.call("asphalt_d", tex("tex/asphalt_d.jpg"))
		"water": set.call("n", tex("tex/plaster_n.jpg"))
	_c["to_" + name] = m
	return m

## Lights up windows, shops and lamps after dark, and wets everything in the rain.
static func set_mood(night: bool, wet: bool) -> void:
	var g := PackedFloat32Array([0, 0.9 if night else 0.0, 1.5 if night else 0.14, 7.0 if night else 0.0, 6.0 if night else (2.5 if wet else 0.2),
		1.5 if night or wet else 0.12, 1.3 if night else 0.04, 1.5 if night else 0.9, 5.0, 5.0, 5.0, 12.0, 12.0, 4.0, 4.0, 4.0])
	for n in ["solid", "vehicle"]:
		shared(n).set_shader_parameter("glow", g)
		shared(n).set_shader_parameter("wet", 1.0 if wet else 0.0)
	shared("solid").set_shader_parameter("night", 1.0 if night else 0.0)
	var seen := ["0a0f1c", "1d2230", "0d0d10"] if night else (["7d8790", "a3abb0", "3c3e40"] if wet else ["5d86bd", "c3d2df", "4a4844"])
	for k in 3: shared("vehicle").set_shader_parameter(["above", "across", "below"][k], Color(seen[k]))
	shared("puff").set_shader_parameter("day", 0.16 if night else (0.7 if wet else 1.0))
	for n in ["road", "paint"]:
		shared(n).set_shader_parameter("wet", 1.0 if wet else 0.0)
		shared(n).set_shader_parameter("night", 1.0 if night else 0.0)
