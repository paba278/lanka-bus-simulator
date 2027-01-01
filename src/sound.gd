class_name Sound
extends Node
## Engine, street, crashes and voices. Only one person speaks at a time: whoever matters most is heard, the rest wait
## their turn or keep quiet, and the engine and the street drop back so that every word is clear.

signal spoke(line: String)

const LOOPS := ["engine_idle", "engine_load", "turbo", "road", "rain", "city", "siren", "horn", "scrape", "skid", "panic"]

static var _kept := {}

var _todo := []
var _p := {}
var _voice := AudioStreamPlayer.new()
var _inside := AudioStreamPlayer.new()
## The conductor, heard from where he is hanging.
var _con := AudioStreamPlayer3D.new()
var con_at: Node3D
## Below 1 for a deeper engine.
var engine_tone := 1.0
var _shouts: Array[AudioStreamPlayer3D] = []
var _bangs: Array[AudioStreamPlayer] = []
## Who has the floor: how much the line matters, how long it still takes, and how long nobody else may start.
var _rank := 0
var _left := 0.0
var _gap := 0.0
var _speaker: Node
## Lines worth waiting for: [line, rank, how to play it, seconds until it is too late].
var _waiting := []
var _duck := 1.0
var _panic := 0.0
## The voice of the driver who was chosen, and whether it is a woman.
var driver_pitch := 1.0
var driver_woman := false
## Every officer sounds a little different.
var police_pitch := 1.0
var on := true

## A sound, kept once it has been loaded.
static func get_wav(path: String) -> AudioStreamWAV:
	if not _kept.has(path): _kept[path] = load("res://assets/%s.wav" % path)
	return _kept[path]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in Lines.TEXT: _todo.append("voice/" + n)
	for f in ResourceLoader.list_directory("res://assets/sfx"):
		var n := f.get_basename()
		if f.ends_with(".wav") and not n in LOOPS: _todo.append("sfx/" + n)
	for n in LOOPS:
		var a := AudioStreamPlayer.new()
		var w: AudioStreamWAV = load("res://assets/sfx/%s.wav" % n).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
		a.stream = w
		a.volume_db = -80.0
		add_child(a)
		_p[n] = a
	for a in [_voice, _inside]:
		add_child(a)
		a.volume_db = 3.0
	_con.unit_size = 16.0
	_con.max_distance = 200.0
	_con.max_db = 6.0
	_con.attenuation_filter_db = 0.0
	_con.volume_db = 4.0
	add_child(_con)
	if true:
		var a := AudioStreamPlayer3D.new()
		a.unit_size = 15.0
		a.max_distance = 120.0
		a.max_db = 6.0
		a.attenuation_filter_db = 0.0
		add_child(a)
		_shouts.append(a)
	for i in 14:
		var a := AudioStreamPlayer.new()
		add_child(a)
		_bangs.append(a)

## Fetches the sounds one by one before they are needed; in the browser each has to be handed to it first.
func _process(_dt: float) -> void:
	if _todo.is_empty():
		set_process(false)
		return
	var w := get_wav(_todo.pop_back())
	if OS.has_feature("web") and not AudioServer.is_stream_registered_as_sample(w): AudioServer.register_stream_as_sample(w)

func run(yes: bool) -> void:
	for k in _p:
		if yes and not k in ["scrape", "skid", "panic", "horn", "siren"]: _p[k].play()
		else: _p[k].stop()
	if not yes:
		_waiting.clear()
		_left = 0.0
		_gap = 0.0
		_rank = 0
		_con.stop()
		_panic = 0.0
		for a in [_voice, _inside] + _shouts + _bangs: a.stop()

## Sets how loud a loop is; silent ones do not run at all.
func level(n: String, v: float) -> void:
	var a: AudioStreamPlayer = _p[n]
	if n in ["scrape", "skid", "panic", "horn", "siren"]:
		if v < 0.004:
			if a.playing: a.stop()
			return
		if not a.playing: a.play(randf() * 0.8 if n != "horn" else 0.0)
	if not n in ["horn", "siren"]: v *= _duck
	a.volume_db = linear_to_db(maxf(0.0001, v))

func update(b: BusPhysics, inside: bool, rain: bool, dt: float) -> void:
	_turns(dt)
	var k := b.rpm / 1200.0 * engine_tone
	if is_instance_valid(con_at) and con_at.is_inside_tree(): _con.global_position = con_at.global_position + Vector3(0, 1.5, 0)
	_p.engine_idle.pitch_scale = clampf(k, 0.3, 2.5)
	_p.engine_load.pitch_scale = clampf(k, 0.3, 2.5)
	var m := 1.0 if inside else 0.75
	level("engine_idle", (0.34 - b.throttle * 0.12) * m)
	level("engine_load", (0.05 + b.throttle * 0.5) * m)
	_p.turbo.pitch_scale = clampf(b.rpm / 1900.0, 0.3, 2.0)
	level("turbo", b.throttle * clampf((b.rpm - 900.0) / 1500.0, 0.0, 1.0) * 0.1)
	level("road", minf(0.35, absf(b.v) * 0.02))
	level("rain", (0.3 if inside else 0.22) if rain else 0.0)
	level("city", 0.16 if inside else 0.28)
	_panic = maxf(0.0, _panic - dt * 0.14)
	level("panic", minf(0.22, _panic * 0.4))

func horn(yes: bool) -> void: level("horn", 0.45 if yes else 0.0)
func siren(v: float) -> void: level("siren", v)
func scrape(metal: float, tyres: float) -> void:
	level("scrape", metal)
	level("skid", tyres)
## A crowd screaming, which dies away.
func panic(v: float) -> void: _panic = maxf(_panic, v)

func play(n: String, vol := 0.6, pitch := 1.0) -> void:
	if vol < 0.01: return
	var a := _bangs[0]
	for q in _bangs: if not q.playing: a = q
	a.stream = get_wav("sfx/" + n)
	a.volume_db = linear_to_db(vol)
	a.pitch_scale = pitch
	a.play()

static func length(n: String) -> float:
	return get_wav("voice/" + n).get_length()

## 3: police and the most urgent; 2: what the trip needs to be told, and people in an argument; 1: everyone else.
static func rank(n: String) -> int:
	if n.begins_with("pol_") or n.begins_with("tp_") or n == "con_brake": return 3
	for k in ["drv_", "dr_", "ow_", "rv_turn", "rv_mine", "rv_lost", "rv_block", "con_halt", "con_right", "con_end", "con_off", "con_crash", "con_amb", "con_police", "con_vip", "con_lift", "by_hit"]: if n.begins_with(k): return 2
	return 1

## Asks for the floor. Gives false if the line will not be heard.
func _offer(n: String, play_it: Callable) -> bool:
	var r := rank(n)
	if _left <= 0.0 and _gap <= 0.0 and _waiting.is_empty():
		_start(n, r, play_it)
		return true
	if r == 3 and _rank < 3:
		# Cuts in.
		if is_instance_valid(_speaker) and _left > 0.0: _speaker.stop()
		_waiting = _waiting.filter(func(q: Array) -> bool: return q[1] > 1)
		_start(n, r, play_it)
		return true
	if r == 1 or _waiting.size() >= 2 or _waiting.any(func(q: Array) -> bool: return q[0] == n): return false
	_waiting.append([n, r, play_it, 5.0 if r == 3 else 3.0])
	return true

func _start(n: String, r: int, play_it: Callable) -> void:
	_rank = r
	_speaker = play_it.call()
	_left = length(n) / maxf(0.5, _speaker.pitch_scale)
	# After the police have spoken nobody interrupts the conversation.
	_gap = 0.9 if r == 3 else 0.45
	spoke.emit(n)

func _turns(dt: float) -> void:
	if _left > 0.0: _left -= dt
	elif _gap > 0.0: _gap -= dt
	for q in _waiting.duplicate():
		q[3] -= dt
		if q[3] < 0.0: _waiting.erase(q)
	if _left <= 0.0 and _waiting.size() and (_gap <= 0.0 or _waiting[0][1] == 3):
		_waiting.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
		var q: Array = _waiting.pop_front()
		_start(q[0], q[1], q[2])
	_duck = move_toward(_duck, 0.42 if _left > 0.0 else 1.0, dt * (5.0 if _left > 0.0 else 1.4))

func speaking() -> bool: return _left > 0.0

func _on(a: Node, n: String, db: float, pitch := 1.0) -> Node:
	a.stream = get_wav("voice/" + n)
	a.volume_db = db
	a.pitch_scale = pitch
	a.play()
	return a

## Police and the driver.
func say(n: String, _urgent := false) -> bool:
	var mine := n.begins_with("drv_")
	var file := n + "_w" if mine and driver_woman else n
	return _offer(n, func() -> Node: return _on(_voice, file, 4.0, driver_pitch if mine else (police_pitch if n.begins_with("pol_") else 1.0)))

## The conductor, from where he is.
func conductor(n: String, _urgent := false) -> bool:
	return _offer(n, func() -> Node: return _on(_con, n, 4.0))

## Someone on the street.
func shout(n: String, at: Vector3, vol := 1.0) -> bool:
	return _offer(n, func() -> Node:
		_shouts[0].global_position = at
		return _on(_shouts[0], n, linear_to_db(vol) + (5.0 if rank(n) > 1 else 1.0)))

## Someone on the bus.
func passenger(n: String, vol := 1.0) -> bool:
	return _offer(n, func() -> Node: return _on(_inside, n, linear_to_db(vol)))

func toggle() -> bool:
	on = not on
	AudioServer.set_bus_mute(0, not on)
	return on
