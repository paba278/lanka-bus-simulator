extends Node3D
## Menu, display, controls. Pass "-- --test" for the autopilot (see autotest.gd).

const KEYS := [["W / S", "Accelerate, brake"], ["A / D", "Steer"], ["Mouse", "Look around, wheel zooms"], ["Space", "Handbrake (hold)"], ["P", "Parking brake"], ["O", "Doors"],
	["R", "Reverse / forward"], ["H", "Horn (hold)"], ["J", "Musical horn"], ["Q / E", "Indicators"], ["F", "Hazard lights"], ["L", "Headlights"], ["K", "Wipers"],
	["C", "Change camera"], ["Tab", "Route map"], ["G", "Get down / back in"], ["T / Y", "Radio, next song"], ["I", "Talk to another bus, answer police (1-4)"], ["B", "Shout at others"], ["Click", "Punch (on foot)"], ["E / Q / V", "Kick, shove, block (on foot)"], ["M", "Manual gears"], ["X / Z", "Gear up / down"], ["N", "Mute"], ["Esc", "Pause"]]
const CHOICES := {
	"route": ["Bus stand", ["138 Maharagama", "100 Panadura", "120 Horana", "187 Airport", "1 Kandy", "2 Matara", "EX 1-74 Badulla"], [0, 1, 2, 3, 4, 5, 6]],
	"livery": ["Bus", ["SLTB Red", "Private Blue", "Night Rider", "Leyland", "Highway Coach", "Rosa"], [0, 1, 2, 3, 4, 5]],
	"driver": ["Driver", ["Sunil", "Kamal (strong)", "Nimal", "Kumari"], [0, 1, 2, 3]],
	"power": ["Bus speed", ["Normal", "Fast", "Racing"], [1.0, 1.6, 2.4]],
	"time": ["Time of day", ["Morning", "Sunset", "Night"], ["morning", "evening", "night"]],
	"rain": ["Weather", ["Clear", "Monsoon rain"], [false, true]],
	"traffic": ["Traffic", ["Light", "Normal", "Rush hour"], [20, 36, 56]],
	"raw": ["Blood and swearing", ["On", "Off"], [true, false]],
	"quality": ["Graphics", ["Auto (smooth)", "Fast", "Balanced", "High"], [3, 0, 1, 2]]}

var world := World.new()
var sound := Sound.new()
var game: Game
var running := false
var opts := {"route": 0, "livery": 0, "time": "morning", "rain": false, "traffic": 36, "raw": true, "quality": 3, "driver": 0, "power": 1.6}
var ui := CanvasLayer.new()
var menu: Control
var pause: Control
var result: Control
var garage: Control
var hud: Control
var loading: Label
var h := {}
var toasts: VBoxContainer
var subs: VBoxContainer
var bold: Font
var show_bus: BusModel
var show_driver: Person
var show_cam := Camera3D.new()
var _t := 0.0
## The browser gave us the pointer; when it is taken away again the game pauses.
var _locked := false

func _ready() -> void:
	# Pausing stops the world but not the menus.
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	var sinhala: Font = load("res://assets/font/NotoSansSinhala.ttf")
	var font: FontFile = load("res://assets/font/Barlow-Medium.ttf")
	bold = load("res://assets/font/Barlow-SemiBold.ttf")
	font.fallbacks = [sinhala]
	(bold as FontFile).fallbacks = [sinhala]
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 17
	ui.layer = 5
	add_child(ui)
	var root := Control.new()
	root.name = "root"
	root.theme = th
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	loading = _label("Building Colombo…", 30)
	loading.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	root.add_child(loading)
	await get_tree().process_frame
	await get_tree().process_frame
	add_child(world)
	add_child(sound)
	sound.spoke.connect(_subtitle)
	var args := OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	world.build(not args.has("--nocity"))
	if _dev: print("city built in ", Time.get_ticks_msec() - t0, " ms: ", world.laps)
	_build_ui(root)
	loading.hide()
	if args.has("--test"):
		var t: Node = load("res://src/autotest.gd").new()
		t.set("main", self)
		add_child(t)
		return
	# Everything that a trip will need, so that it starts without a pause.
	for k in Vehicles.SPECS: for c in Vehicles.SPECS[k].paint: Vehicles.body(k, c)
	for n in People.MEN + People.WOMEN + [People.POLICE, People.TRAFFIC]: People.make(n).free()
	_quality(opts.quality)
	to_menu()
	if OS.has_feature("web"):
		for i in 3: await get_tree().process_frame
		JavaScriptBridge.eval("window.gameReady && gameReady()")

func _box(c: Color, r := 10, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	return s

func _label(t: String, size := 17, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	if size > 20: l.add_theme_font_override("font", bold)
	l.add_theme_color_override("font_color", c)
	return l

func _button(t: String, main := false) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	var col := Color("d8372b") if main else Color(1, 1, 1, 0.1)
	b.add_theme_stylebox_override("normal", _box(col, 8, 9))
	b.add_theme_stylebox_override("hover", _box(col.lightened(0.15) if main else Color(1, 1, 1, 0.2), 8, 9))
	b.add_theme_stylebox_override("pressed", _box(Color("e8ad1a"), 8, 9))
	b.add_theme_stylebox_override("hover_pressed", _box(Color("f0bb35"), 8, 9))
	b.add_theme_color_override("font_pressed_color", Color("1a1408"))
	b.add_theme_color_override("font_hover_pressed_color", Color("1a1408"))
	if main: b.add_theme_font_size_override("font_size", 22)
	return b

func _card(root: Control, width: float) -> Array:
	var full := Control.new()
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.add_child(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = width
	p.add_theme_stylebox_override("panel", _box(Color(0.05, 0.07, 0.09, 0.86), 16, 26))
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	root.add_child(full)
	full.hide()
	return [full, v, cc]

func _keys() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 0)
	for k in KEYS:
		g.add_child(_label(k[0], 12, Color("ffd36b")))
		g.add_child(_label(k[1], 12, Color(1, 1, 1, 0.8)))
	return g

func _build_ui(root: Control) -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	_build_hud()
	var m := _card(root, 760)
	menu = m[0]
	var v: VBoxContainer = m[1]
	m[2].anchor_right = 0.66
	v.add_theme_constant_override("separation", 6)
	# The way of the route that is chosen, beside the choices.
	h.way = RouteMap.new(true)
	h.way.brief = true
	h.way.custom_minimum_size = Vector2(440, 176)
	var wp := PanelContainer.new()
	wp.add_theme_stylebox_override("panel", _box(Color(0.05, 0.07, 0.09, 0.82), 12, 8))
	wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var maps := VBoxContainer.new()
	maps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	maps.add_child(h.way)
	h.home = IslandMap.new()
	h.home.custom_minimum_size = Vector2(440, 330)
	maps.add_child(h.home)
	wp.add_child(maps)
	menu.add_child(wp)
	wp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	wp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	wp.position += Vector2(-14, 14)
	v.add_child(_label("Lanka Bus Simulator", 34))
	h.route = _label("", 18, Color("ffd36b"))
	h.about = _label("", 15, Color(1, 1, 1, 0.7))
	v.add_child(h.route)
	v.add_child(h.about)
	for k in CHOICES:
		var beside: bool = k in ["rain", "raw"]
		var row: HBoxContainer = v.get_child(-1) if beside else HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		var l := _label(("     " if beside else "") + CHOICES[k][0], 16, Color(1, 1, 1, 0.7))
		if not beside: l.custom_minimum_size.x = 110
		row.add_child(l)
		var grp := ButtonGroup.new()
		var to: Container = row
		if k == "route":
			to = GridContainer.new()
			(to as GridContainer).columns = 4
			to.add_theme_constant_override("h_separation", 7)
			to.add_theme_constant_override("v_separation", 5)
			row.add_child(to)
		for i in CHOICES[k][1].size():
			var b := _button(CHOICES[k][1][i])
			b.toggle_mode = true
			b.button_group = grp
			b.button_pressed = opts[k] == CHOICES[k][2][i]
			b.pressed.connect(_choose.bind(k, CHOICES[k][2][i]))
			h["%s%d" % [k, i]] = b
			if k == "route": b.custom_minimum_size.x = 136
			to.add_child(b)
		if not beside: v.add_child(row)
	var shop := _button("Garage")
	shop.pressed.connect(open_garage)
	h.shop = shop
	v.add_child(shop)
	var go := _button("Start driving", true)
	go.pressed.connect(start)
	v.add_child(go)
	v.add_child(_keys())
	if not OS.has_feature("web"):
		var q := _button("Exit")
		q.pressed.connect(func() -> void: get_tree().quit())
		v.add_child(q)
	var p := _card(root, 700)
	pause = p[0]
	p[1].add_child(_label("Paused", 32))
	p[1].add_child(_keys())
	var r := _button("Resume", true)
	r.pressed.connect(set_pause.bind(false))
	p[1].add_child(r)
	var bm := _button("Back to menu")
	bm.pressed.connect(to_menu)
	p[1].add_child(bm)
	var gc := _card(root, 700)
	garage = gc[0]
	gc[2].anchor_right = 0.66
	gc[1].add_theme_constant_override("separation", 5)
	h.garage = gc[1]
	var e := _card(root, 520)
	result = e[0]
	h.result = e[1]

func open_garage() -> void:
	_fill_garage()
	_screen(garage)

func _fill_garage() -> void:
	var v: VBoxContainer = h.garage
	for c in v.get_children(): c.free()
	var bus: int = opts.livery
	var ley: bool = BusModel.LIVERIES[bus].has("leyland")
	v.add_child(_label("ගරාජය · Garage", 30))
	v.add_child(_label("%s     Savings  Rs. %s" % [CHOICES.livery[1][bus], Game.money(Garage.money)], 19, Color("ffd36b")))
	for k in Garage.PARTS:
		if k == "paint" and ley: continue
		var q: Array = Garage.PARTS[k]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var n := _label(q[0], 17)
		n.custom_minimum_size.x = 125
		row.add_child(n)
		var a := _label(q[1], 14, Color(1, 1, 1, 0.65))
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(a)
		var have := Garage.level(bus, k)
		for i in q[2].size():
			var pip := ColorRect.new()
			pip.color = Color("ffd36b") if i < have else Color(1, 1, 1, 0.18)
			pip.custom_minimum_size = Vector2(12, 12)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(pip)
		var cost := Garage.price(bus, k)
		var b := _button("Fitted" if cost < 0 else "Rs. " + Game.money(cost))
		b.custom_minimum_size.x = 110
		b.disabled = cost < 0 or cost > Garage.money
		b.add_theme_color_override("font_disabled_color", Color("a9f0b4") if cost < 0 else Color(1, 1, 1, 0.35))
		b.pressed.connect(func() -> void:
			if Garage.buy(bus, k):
				sound.play("coin", 0.5)
				_show_bus()
				_fill_garage.call_deferred())
		row.add_child(b)
		v.add_child(row)
	if not ley and Garage.level(bus, "paint"):
		for part in [["body", "Body colour"], ["stripe", "Stripe colour"]]:
			var row := HBoxContainer.new()
			var n := _label(part[1], 15, Color(1, 1, 1, 0.7))
			n.custom_minimum_size.x = 125
			row.add_child(n)
			for c in Garage.COLOURS:
				var b := Button.new()
				b.focus_mode = Control.FOCUS_NONE
				b.custom_minimum_size = Vector2(38, 30)
				for st in ["normal", "hover", "pressed"]:
					var box := _box(Color(c), 6, 4)
					box.set_border_width_all(3 if st == "hover" or Garage.mods(bus).get(part[0]) == c else 1)
					box.border_color = Color.WHITE
					b.add_theme_stylebox_override(st, box)
				b.pressed.connect(func() -> void:
					Garage.choose(bus, part[0], c)
					_show_bus()
					_fill_garage.call_deferred())
				row.add_child(b)
			v.add_child(row)
	if Garage.level(bus, "name"):
		var row := HBoxContainer.new()
		var n := _label("Name", 15, Color(1, 1, 1, 0.7))
		n.custom_minimum_size.x = 125
		row.add_child(n)
		var t := LineEdit.new()
		t.max_length = 24
		t.text = str(Garage.mods(bus).get("name_text", ""))
		t.placeholder_text = "Type a name and press Enter"
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.text_submitted.connect(func(s: String) -> void:
			Garage.choose(bus, "name_text", s.strip_edges())
			_show_bus())
		t.focus_exited.connect(func() -> void:
			if str(Garage.mods(bus).get("name_text", "")) == t.text.strip_edges(): return
			Garage.choose(bus, "name_text", t.text.strip_edges())
			_show_bus())
		row.add_child(t)
		v.add_child(row)
	var back := _button("Back to menu", true)
	back.pressed.connect(func() -> void:
		_money()
		_screen(menu))
	v.add_child(back)

func _money() -> void: h.shop.text = "Garage   ·   Savings Rs. " + Game.money(Garage.money)

## Puts what has been earned since the last time into the savings.
var _banked := 0
func _bank() -> void:
	if game == null: return
	var net: int = game.cash - game.fines - game.repairs()
	if net != _banked: Garage.earn(net - _banked)
	_banked = net

## Builds the city along another route.
func lay_out(k: int) -> void:
	_bank()
	if show_bus: show_bus.free()
	if show_driver: show_driver.free()
	show_bus = null
	show_driver = null
	if game: game.free()
	game = null
	world.free()
	Route.use(k)
	opts.route = k
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build(not OS.get_cmdline_user_args().has("--nocity"))
	world.set_mood(opts.time, opts.rain)
	_quality(opts.quality)

var _busy := false
func change_route(k: int) -> void:
	if _busy or k == Route.now: return
	_busy = true
	menu.hide()
	hud.hide()
	running = false
	loading.text = "Route %s to %s…" % [Routes.ALL[k].no, Routes.ALL[k].to]
	loading.show()
	for i in 3: await get_tree().process_frame
	lay_out(k)
	loading.hide()
	_busy = false

## On foot at the stand, the driver got into another bus: same as picking it in the menu.
func _take_bus(route: int, livery: int) -> void:
	if _busy: return
	opts.livery = livery
	await change_route(route)
	h["route%d" % route].button_pressed = true
	h["livery%d" % livery].button_pressed = true
	start()

func _choose(k: String, val) -> void:
	if k == "route":
		if _busy or val == Route.now: return
		await change_route(val)
		to_menu()
		return
	opts[k] = val
	if k in ["time", "rain"]: world.set_mood(opts.time, opts.rain)
	elif k == "quality": _quality(val)
	elif k in ["livery", "driver"]: _show_bus()

## Auto graphics: how sharp the picture is, from 0 (full) down, changed until the game runs smoothly.
const SCALES := [1.0, 0.86, 0.74, 0.64, 0.56, 0.5]
var _level := 3
var _span := 0.0
var _count := 0
var _good := 0
var _hold := 0.0
func _adapt(dt: float) -> void:
	# A single long pause says nothing about how heavy the picture is.
	if opts.quality != 3 or dt > 0.25: return
	_hold -= dt
	_span += dt
	_count += 1
	if _span < 1.5: return
	var ms := _span / _count * 1000.0
	_span = 0.0
	_count = 0
	_good = _good + 1 if ms < 17.4 else 0
	var to := _level
	if ms > 21.0: to = mini(SCALES.size() - 1, _level + (2 if ms > 30.0 else 1))
	elif _good >= 5 and _hold <= 0.0: to = maxi(0, _level - 1)
	if to == _level: return
	# After it had to give way, it waits a good while before trying again.
	if to > _level: _hold = 45.0
	_good = 0
	_level = to
	_quality(3)

func _quality(q: int) -> void:
	var weak := q == 3 and _level >= 3
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.6, 0.8, 1.0, SCALES[_level]][q]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_2X if _level < 3 else Viewport.MSAA_DISABLED][q]
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 4.5 if weak else 3.0][q]
	world.env.ssao_enabled = q == 2
	world.env.glow_enabled = q > 0 and (q < 3 or _level < 4)
	world.sun.directional_shadow_max_distance = [50.0, 85.0, 140.0, 42.0 if weak else 55.0][q]
	world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q in [0, 3] else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 1024 if weak else 2048][q], true)
	world.reach(0.62 if weak or q == 0 else 1.0)
	# Movement is smoothed between steps, so fewer of them do not show.
	Engine.physics_ticks_per_second = 40 if weak or q == 0 else 60

## Where the chosen bus stands in the menu, and which way it is seen from.
const AT := 16.0
const AT_D := -27.0
const LOOK := 2.45
func _show_bus() -> void:
	h.way.queue_redraw()
	h.home.queue_redraw()
	h.route.text = "Route %s · %s – %s · %s to %s" % [Route.info.no, Route.STOPS[0][1], Route.info.si, Route.STOPS[0][0], Route.info.to]
	h.about.text = "%s. %s" % [Route.info.road, Route.info.about]
	if show_bus: show_bus.queue_free()
	show_bus = BusModel.new()
	world.add_child(show_bus)
	show_bus.who = People.DRIVERS[opts.driver][1]
	show_bus.build(opts.livery)
	show_bus.transform = Route.frame(AT, AT_D, Route.YARD_Y)
	show_bus.from_cab(false)
	# The chosen driver stands in front of it, in view beside the menu.
	if show_driver: show_driver.queue_free()
	show_driver = Person.new()
	world.add_child(show_driver)
	var a := Route.yaw(AT) + LOOK
	var at := show_bus.position + Vector3(sin(a), 0, cos(a)) * 5.4 + Vector3(cos(a), 0, -sin(a)) * 4.5
	var q := Route.project(at.x, at.z, AT)
	at.y = Route.height(q.x) + Marks.ground(q.x, q.y)
	show_driver.setup(People.DRIVERS[opts.driver][1], at, a + PI)
	show_driver.lit(world.street(q.x, q.y))
	show_driver.reset_physics_interpolation()

## Lets the page know, which prepares things in the background only while nobody is driving.
func _tell(driving: bool) -> void:
	if OS.has_feature("web"): JavaScriptBridge.eval("window.driving = %s; window.radio && radio.hush(%s)" % [driving, not driving])

func to_menu() -> void:
	running = false
	_tell(false)
	get_tree().paused = false
	sound.run(false)
	_bank()
	_money()
	if game: game.queue_free()
	game = null
	for c in subs.get_children(): c.queue_free()
	world.set_mood(opts.time, opts.rain)
	if show_cam.get_parent() == null: add_child(show_cam)
	show_cam.fov = 45
	show_cam.make_current()
	_show_bus()
	_screen(menu)

func _screen(s: Control) -> void:
	for x in [menu, pause, result, garage]: x.visible = x == s
	hud.visible = game != null and s != menu
	# While driving, the mouse looks around without any click.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if s == null else Input.MOUSE_MODE_VISIBLE
	_locked = false

func start(at := 0) -> void:
	_tell(true)
	# The bus in the menu is the one that gets driven: building another would stop the game for a moment.
	var mine := show_bus
	if mine: world.remove_child(mine)
	show_bus = null
	if show_driver: show_driver.queue_free()
	show_driver = null
	if game: game.free()
	world.set_mood(opts.time, opts.rain)
	game = Game.new()
	game.timing = _dev
	_banked = 0
	_bank_at = 0
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	game.toast.connect(_toast)
	game.finished_trip.connect(_finished)
	game.take_bus.connect(_take_bus)
	var o := opts.duplicate()
	o.crowd = [14, 22, 30, 18][opts.quality]
	o.mirrors = opts.quality > 0
	o.blood = opts.raw
	o.rude = opts.raw
	o.checks = true
	game.setup(world, o, sound, at, mine)
	for c in toasts.get_children(): c.queue_free()
	show_map(false)
	sound.run(true)
	running = true
	_screen(null)
	_toast("Press O to open the doors and let people board", "info")

func set_pause(on: bool) -> void:
	if game == null or game.finished or menu.visible: return
	running = not on
	# Wrecks and falling people stop in mid-air too.
	get_tree().paused = on
	AudioServer.set_bus_mute(0, on or not sound.on)
	_hush(on or not sound.on)
	_screen(pause if on else null)

func _finished(r: Dictionary) -> void:
	_bank()
	await get_tree().create_timer(4.0).timeout
	if game == null or not game.finished: return
	sound.run(false)
	var v: VBoxContainer = h.result
	for c in v.get_children(): c.queue_free()
	v.add_child(_label("The bus is wrecked: end of the trip" if r.wrecked else Route.info.to + ": end of the route", 26))
	v.add_child(_label("A" if r.rating >= 90 else ("B" if r.rating >= 75 else ("C" if r.rating >= 60 else ("D" if r.rating >= 40 else "F"))), 64, Color("ffd36b")))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	var rows := [["Passengers carried", str(r.carried)], ["Fares collected", "Rs. " + Game.money(r.cash)], ["Police fines", "Rs. " + Game.money(r.fines)], ["Repairs to the bus", "Rs. " + Game.money(r.repairs)], ["Net takings", "Rs. " + Game.money(r.cash - r.fines - r.repairs)],
		["Times pulled over", str(r.stops)], ["Rating", "%d / 100" % r.rating], ["Arrival", "Did not arrive" if r.wrecked else (_clock(r.late) + " late" if r.late > 20 else "On time")]]
	if r.hurt: rows.append(["People hurt", str(r.hurt)])
	for k in r.counts: rows.append([k, "× %d" % r.counts[k]])
	for q in rows:
		g.add_child(_label(q[0], 17, Color(1, 1, 1, 0.75)))
		g.add_child(_label(q[1], 17))
	v.add_child(g)
	v.add_child(_label("Savings now: Rs. " + Game.money(Garage.money), 20, Color("ffd36b")))
	var b := _button("Back to menu", true)
	b.pressed.connect(to_menu)
	v.add_child(b)
	running = false
	_screen(result)

func _clock(s: float) -> String:
	return "%d:%02d" % [int(absf(s)) / 60, int(absf(s)) % 60]

func _panel(preset: int, off: Vector2) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.05, 0.07, 0.09, 0.72), 12, 13))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(p)
	p.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN if off.x < 0 else Control.GROW_DIRECTION_END
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN if off.y < 0 else Control.GROW_DIRECTION_END
	p.position += off
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	return v

func _build_hud() -> void:
	var a := _panel(Control.PRESET_TOP_LEFT, Vector2(16, 16))
	h.stop = _label("", 22)
	h.si = _label("", 17, Color("ffd36b"))
	h.dist = _label("", 19)
	h.bar = ProgressBar.new()
	h.bar.custom_minimum_size = Vector2(250, 8)
	h.bar.show_percentage = false
	h.bar.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.18), 4, 0))
	h.bar.add_theme_stylebox_override("fill", _box(Color("d8372b"), 4, 0))
	for x in [h.stop, h.si, h.dist, h.bar]: a.add_child(x)
	var b := _panel(Control.PRESET_TOP_RIGHT, Vector2(-16, 16))
	h.stats = _label("", 17)
	h.stats.custom_minimum_size.x = 190
	b.add_child(h.stats)
	b.add_child(_label("Passengers' mood", 14, Color(1, 1, 1, 0.65)))
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 10)
	h.face = Face.new()
	h.face.custom_minimum_size = Vector2(44, 44)
	mr.add_child(h.face)
	h.mood = _label("", 17)
	h.mood.custom_minimum_size.x = 140
	h.mood.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.mood.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mr.add_child(h.mood)
	b.add_child(mr)
	var c := _panel(Control.PRESET_BOTTOM_RIGHT, Vector2(-16, -16))
	h.speed = _label("", 46)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 14)
	h.limit = LimitSign.new()
	h.limit.custom_minimum_size = Vector2(58, 58)
	h.lamps = _label("", 15, Color("ffd36b"))
	h.lamps.custom_minimum_size.x = 210
	h.speed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(h.speed)
	sr.add_child(h.limit)
	c.add_child(sr)
	h.ahead = _label("", 15, Color(1, 1, 1, 0.75))
	c.add_child(h.ahead)
	c.add_child(h.lamps)
	var mp := _panel(Control.PRESET_BOTTOM_LEFT, Vector2(16, -16))
	h.corner = mp.get_parent()
	h.map = RouteMap.new()
	h.map.custom_minimum_size = Vector2(210, 230)
	mp.add_child(h.map)
	mp.add_child(_label("Tab: whole route", 13, Color(1, 1, 1, 0.55)))
	var big := _panel(Control.PRESET_CENTER, Vector2.ZERO)
	h.big = big.get_parent()
	# In front of the messages at the top.
	h.big.z_index = 1
	h.big.add_theme_stylebox_override("panel", _box(Color(0.05, 0.07, 0.09, 0.95), 14, 16))
	h.big.grow_horizontal = Control.GROW_DIRECTION_BOTH
	h.big.grow_vertical = Control.GROW_DIRECTION_BOTH
	h.title = _label("", 21, Color("ffd36b"))
	big.add_child(h.title)
	h.whole = RouteMap.new(true)
	h.whole.custom_minimum_size = Vector2(800, 400)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 16)
	h.island = IslandMap.new()
	h.island.custom_minimum_size = Vector2(290, 400)
	both.add_child(h.island)
	both.add_child(h.whole)
	big.add_child(both)
	big.add_child(_label("Green: driven   ·   Yellow ring: next stop   ·   Violet: expressway   ·   Coloured dots: traffic lights   ·   Round signs: speed limit changes   ·   Tab: close   ·   Roads © OpenStreetMap contributors", 14, Color(1, 1, 1, 0.65)))
	h.big.visible = false
	h.prompt = _label("", 23)
	h.prompt.add_theme_stylebox_override("normal", _box(Color(0.05, 0.07, 0.09, 0.75), 10, 10))
	h.prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(h.prompt)
	h.prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	h.prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	h.prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	h.prompt.position.y -= 30
	# In a fight: how much each of the two can still take.
	h.fight = VBoxContainer.new()
	hud.add_child(h.fight)
	for i in 2:
		h["who%d" % i] = _label("", 17)
		var br := ProgressBar.new()
		br.custom_minimum_size = Vector2(300, 12)
		br.show_percentage = false
		br.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.55), 5, 0))
		br.add_theme_stylebox_override("fill", _box(Color("3fae5a") if i == 0 else Color("d8372b"), 5, 0))
		h["hp%d" % i] = br
		h.fight.add_child(h["who%d" % i])
		h.fight.add_child(br)
	h.fight.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	h.fight.position.x += 24
	subs = VBoxContainer.new()
	subs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(subs)
	subs.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	subs.grow_horizontal = Control.GROW_DIRECTION_BOTH
	subs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	subs.position.y -= 86
	toasts = VBoxContainer.new()
	hud.add_child(toasts)
	toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toasts.position.y += 18

## The whole route over the middle of the screen, while the bus goes on.
func show_map(on: bool) -> void:
	h.title.text = "%s   %s to %s   ·   %s   ·   %s   ·   %d km" % [Route.info.no, Route.STOPS[0][0], Route.info.to, Route.info.si, Route.info.road, roundi(Route.km(Route.STOPS[8][2]))]
	h.big.visible = on
	h.whole.queue_redraw()
	h.corner.visible = not on

func _hush(yes: bool) -> void:
	if OS.has_feature("web"): JavaScriptBridge.eval("window.radio && radio.hush(%s)" % yes)

func _toast(t: String, tone: String) -> void:
	var l := _label(t, 18, {"bad": Color("ffb3a8"), "good": Color("a9f0b4")}.get(tone, Color.WHITE))
	l.add_theme_stylebox_override("normal", _box(Color(0.05, 0.07, 0.09, 0.8), 8, 8))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toasts.add_child(l)
	if toasts.get_child_count() > 4: toasts.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(4.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)

## What is being said, for as long as it takes to say it.
func _subtitle(n: String) -> void:
	var t: String = Lines.TEXT.get(n, "")
	if t == "" or game == null: return
	var who := Lines.who(n)
	var shout := who == ""
	var l := _label(("" if shout else who + ": ") + t, 21, Color("ffe08a") if shout or n.begins_with("ps_") or n.begins_with("dr_") else Color.WHITE)
	l.add_theme_constant_override("outline_size", 7)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subs.add_child(l)
	if subs.get_child_count() > 3: subs.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(Sound.length(n) + 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)

func update_hud() -> void:
	var g := game
	var b := g.bus
	# Saved at every halt, so closing the page loses nothing.
	if g.next != _bank_at:
		_bank_at = g.next
		_bank()
	var st: Array = Route.STOPS[g.next]
	h.stop.text = st[0]
	h.si.text = st[1]
	var dist: float = st[2] - b.s
	var late := g.lateness()
	h.dist.text = "%s   ·   %s" % ["At stop" if absf(dist) < 9 else ("%.1f km" % (dist / 1000) if dist > 1000 else "%d m%s" % [absi(roundi(dist)), " behind" if dist < 0 else ""]), _clock(late) + " late" if late > 0 else "due in " + _clock(late)]
	h.bar.value = inverse_lerp(Route.STOPS[0][2], Route.STOPS[8][2], b.s) * 100.0
	var mood := g.mood()
	h.face.show_mood(mood[1], g.riders.size() > 0)
	h.mood.text = mood[0] if g.riders.size() else "Nobody on board"
	h.mood.add_theme_color_override("font_color", h.face.tone if g.riders.size() else Color(1, 1, 1, 0.6))
	h.stats.text = "Passengers  %d / %d\nFares  Rs. %s\nFines  Rs. %s\nRating  %d\nBus  %d%%" % [g.riders.size(), BusModel.CAPACITY, Game.money(g.cash), Game.money(g.fines), roundi(g.rating), ceili(g.condition)]
	h.speed.text = "%d km/h  %s" % [roundi(b.kmh), "R" if b.reverse else ("M" if b.manual else "D") + str(b.gear)]
	h.speed.add_theme_color_override("font_color", Color("ff7a6b") if b.kmh > Route.limit(b.s) + 1 else Color.WHITE)
	h.limit.show_limit(Route.limit(b.s))
	var change := Route.next_limit(b.s)
	h.ahead.text = "Limit %d in %d m" % [change[1], ceili((change[0] - b.s) / 10.0) * 10] if change and change[0] - b.s < 250.0 else "Speed limit"
	h.map.follow(g)
	h.whole.follow(g)
	h.island.follow(g)
	var on := fmod(g.time, 0.72) < 0.36
	var l := []
	if on and g.indicator in [-1, 2]: l.append("«")
	if g.doors: l.append("DOOR")
	if g.parked or b.handbrake: l.append("PARK")
	if g.lights: l.append("LIGHTS")
	if on and g.indicator in [1, 2]: l.append("»")
	h.lamps.text = "  ".join(l)
	var hint := "Parking brake is on: press P" if g.parked and b.kmh < 1 and b.throttle > 0.2 and not g.prompt.contains("(P)") else g.prompt
	if h.prompt.text != hint: h.prompt.text = hint
	h.fight.visible = g.fight.foe != null
	if g.fight.foe:
		h.who0.text = People.DRIVERS[opts.driver][0]
		h.who1.text = "Other driver"
		h.hp0.value = g.fight.hp
		h.hp1.value = g.fight.foe_hp / g.fight.foe_full * 100.0
	h.prompt.visible = h.prompt.text != ""

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if e.keycode == KEY_ESCAPE:
			set_pause(running)
			return
		if not running or game == null: return
		if e.physical_keycode == KEY_G: game.toggle_foot()
		elif e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]: game.police.hurry()
		elif game.police.asking and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_4: game.police.pick(e.physical_keycode - KEY_0)
		elif game.police.asking and e.physical_keycode >= KEY_KP_1 and e.physical_keycode <= KEY_KP_4: game.police.pick(e.physical_keycode - KEY_KP_0)
		elif e.physical_keycode == KEY_T: radio("toggle")
		elif e.physical_keycode == KEY_TAB:
			show_map(not h.big.visible)
			get_viewport().set_input_as_handled()
		elif e.physical_keycode == KEY_Y: radio("next")
		elif e.physical_keycode == KEY_I: game.talk.toggle()
		elif game.talk.open() and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_4: game.talk.pick(e.physical_keycode - KEY_0)
		elif game.talk.open() and e.physical_keycode >= KEY_KP_1 and e.physical_keycode <= KEY_KP_4: game.talk.pick(e.physical_keycode - KEY_KP_0)
		elif e.physical_keycode == KEY_B: game.curse()
		elif e.physical_keycode == KEY_SPACE and game.foot.state == "out": game.fight.punch()
		elif e.physical_keycode == KEY_E and game.foot.state == "out": game.fight.punch("kick")
		elif e.physical_keycode == KEY_Q and game.foot.state == "out": game.fight.punch("shove")
		elif e.physical_keycode == KEY_N: 
			_toast("Sound on" if sound.toggle() else "Sound off", "info")
			_hush(not sound.on)
		if game.foot.state != "seat": return
		match e.physical_keycode:
			KEY_O: game.toggle_doors()
			KEY_P: game.toggle_parking()
			KEY_R: game.toggle_reverse()
			KEY_Q: game.set_indicator(-1)
			KEY_E: game.set_indicator(1)
			KEY_F: game.set_indicator(2)
			KEY_L: game.lights = not game.lights
			KEY_K: game.wipers = not game.wipers
			KEY_J: sound.play("melody", 0.5)
			KEY_C:
				game.next_camera()
				_toast(Game.CAMERAS[game.camera_mode] + " camera", "info")
			KEY_M:
				game.bus.manual = not game.bus.manual
				_toast("Manual gears: X up, Z down" if game.bus.manual else "Automatic gears", "info")
			KEY_X: if game.bus.manual: game.bus.change_gear(1)
			KEY_Z: if game.bus.manual: game.bus.change_gear(-1)
	elif running and game and e is InputEventMouseMotion:
		look(e.screen_relative)
	elif running and game and e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT: game.fight.punch()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: game.zoom = maxf(0.55, game.zoom * 0.92)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: game.zoom = minf(2.2, game.zoom * 1.08)

## The bus radio is played by the web page, from the folder "music" (see web/shell.html).
func radio(what: String) -> void:
	if not OS.has_feature("web"):
		if what != "off" and what != "volume": _toast("The radio works in the browser version", "info")
		return
	var t = JavaScriptBridge.eval("window.radio ? radio.%s() : ''" % what)
	if t: _toast(str(t), "info")

func look(by: Vector2) -> void:
	game.look_idle = 0.0
	if game.foot.state == "out" and game.foot.free:
		game.foot.yaw = wrapf(game.foot.yaw - by.x * 0.004, -PI, PI)
		game.foot.tilt = clampf(game.foot.tilt + by.y * 0.003, -0.25, 1.2)
		return
	var inside := game.camera_mode in [1, 4]
	game.look.x = clampf(game.look.x - by.x * 0.003, -2.4, 2.4) if inside else wrapf(game.look.x - by.x * 0.004, -PI, PI)
	game.look.y = clampf(game.look.y - by.y * 0.0025, -1.0, 0.8)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and get_node_or_null("Autotest") == null: set_pause(true)

func _controls(dt: float) -> void:
	var b := game.bus
	var K := func(a: int, c: int) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(c) else 0.0
	game.wish = Vector2(K.call(KEY_D, KEY_RIGHT) - K.call(KEY_A, KEY_LEFT), K.call(KEY_W, KEY_UP) - K.call(KEY_S, KEY_DOWN))
	game.run = Input.is_physical_key_pressed(KEY_SHIFT)
	game.fight.blocking = Input.is_physical_key_pressed(KEY_V) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if game.foot.state != "seat": return
	var thr: float = maxf(K.call(KEY_W, KEY_UP), Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT))
	var brk: float = maxf(K.call(KEY_S, KEY_DOWN) * (0.68 if b.kmh > 12 else 0.5), Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT))
	# Keys are on or off, so pedals ease in like a foot would.
	b.throttle = move_toward(b.throttle, thr, (1.6 if thr > b.throttle else 4.0) * dt)
	b.brake = move_toward(b.brake, brk, (1.3 if brk > b.brake else 4.0) * dt)
	var st := -Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	b.steer = st if absf(st) > 0.08 else K.call(KEY_A, KEY_LEFT) - K.call(KEY_D, KEY_RIGHT)
	b.handbrake = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_B)
	game.horn = Input.is_physical_key_pressed(KEY_H) or Input.is_joy_button_pressed(0, JOY_BUTTON_Y)

func _physics_process(dt: float) -> void:
	if running and game:
		_controls(dt)
		game.step(dt)
	elif show_bus:
		show_bus.pose(dt, _idle_bus(), {"time": _t, "doors": false, "lights": opts.time == "night" or opts.rain, "wipers": opts.rain, "brake": false, "indicator": 0, "blink": false, "night": opts.time == "night", "street": world.street(AT, AT_D)})

## Developer mode (#--dev in the address): prints performance and runs expressions sent from the browser console.
var _lab: Node
## Sets up accidents by hand, for tests in the browser.
func lab() -> Node:
	if _lab == null: _lab = load("res://src/autotest.gd").new()
	_lab.main = self
	_lab.g = game
	return _lab
var _dev := OS.get_cmdline_user_args().has("--dev")
var _stat_at := 0.0
var _stat := [0, 0.0, 0.0]
func _stats(dt: float) -> void:
	if OS.has_feature("web"):
		var c: String = JavaScriptBridge.eval("(window.cmds ??= []).shift() ?? ''")
		if c:
			var e := Expression.new()
			print("CMD ", c, " = ", e.execute([], self) if e.parse(c) == OK else e.get_error_text())
	_stat[0] += 1
	_stat[1] += Performance.get_monitor(Performance.TIME_PROCESS)
	_stat[2] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	_stat_at += dt
	if _stat_at < 2.0: return
	var n: float = _stat[0]
	print("STATS fps %.0f process %.1f ms physics %.1f ms draws %d tris %dk objects %d mem %d MB" % [n / _stat_at, _stat[1] / n * 1000.0, _stat[2] / n * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	_stat = [0, 0.0, 0.0]
	_stat_at = 0.0

func _process(dt: float) -> void:
	_t += dt
	if _dev: _stats(dt)
	if running and OS.has_feature("web"):
		# Esc gives the pointer back to the browser without telling the game.
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: _locked = true
		elif _locked: set_pause(true)
	if running and game:
		game.frame(dt)
		_adapt(dt)
		update_hud()
	elif show_bus:
		var a := Route.yaw(AT) + LOOK + sin(_t * 0.2) * 0.05
		var c := show_bus.position + Vector3(0, 1.9, 0)
		show_cam.position = c + Vector3(sin(a), 0.1, cos(a)) * 14.0
		# Looks past the bus, so that it stands beside the menu and not behind it.
		show_cam.look_at(c - (c - show_cam.position).normalized().cross(Vector3.UP) * 4.3)
		world.update(_t, show_bus.position, show_cam.position)

var _bank_at := 0
var _idle: BusPhysics
func _idle_bus() -> BusPhysics:
	if _idle == null:
		_idle = BusPhysics.new()
	_idle.reset(AT, AT_D)
	_idle.bump = Route.YARD_Y
	return _idle
