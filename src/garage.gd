class_name Garage
## The money that has been earned and what has been done to each bus with it. Kept between games.

const FILE := "user://garage.json"
## What can be bought, in the order shown: name, what it does, and the price of each step.
const PARTS := {
	"engine": ["Engine", "Pulls harder, climbs better", [8000, 20000, 45000]],
	"brakes": ["Brakes", "Stops in a shorter distance", [5000, 12000, 25000]],
	"springs": ["Suspension", "Softer ride, less fright in corners", [5000, 12000, 25000]],
	"seats": ["Seats", "People pay 10% more for each step", [6000, 15000, 30000]],
	"tv": ["TV and sound", "Passengers calm down faster", [5000, 12000]],
	"bull": ["Bull bar", "A third less damage in a crash", [8000]],
	"led": ["LED strips", "Coloured lights along the roof", [4000]],
	"rims": ["Chrome wheels", "Polished covers with spikes", [3500]],
	"curtains": ["Curtains", "Hung at every window", [2000]],
	"paint": ["Paint", "Your own colours", [6000]],
	"name": ["Name board", "Your own name on the front and back", [1500]]}
## Free to change once they have been bought.
const COLOURS := ["a51218", "efeee9", "14532d", "1757b5", "e8ad1a", "6a1b8a", "111316", "0e8f8f", "e2571b", "d64f8c"]

static var money := 0
static var trips := 0
static var _mods := {}

static func _static_init() -> void:
	# The tests keep their hands off the player's savings.
	if OS.get_cmdline_user_args().has("--test") or not FileAccess.file_exists(FILE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not d is Dictionary: return
	money = maxi(0, int(d.get("money", 0)))
	trips = int(d.get("trips", 0))
	if d.get("mods") is Dictionary: _mods = d.mods

static func save() -> void:
	if OS.get_cmdline_user_args().has("--test"): return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"money": money, "trips": trips, "mods": _mods}))

static func mods(bus: int) -> Dictionary:
	if not _mods.has(str(bus)): _mods[str(bus)] = {}
	return _mods[str(bus)]
static func level(bus: int, part: String) -> int: return int(mods(bus).get(part, 0))
## Price of the next step, or -1 when there is none.
static func price(bus: int, part: String) -> int:
	var p: Array = PARTS[part][2]
	var n := level(bus, part)
	return p[n] if n < p.size() else -1
static func buy(bus: int, part: String) -> bool:
	var cost := price(bus, part)
	if cost < 0 or cost > money: return false
	money -= cost
	mods(bus)[part] = level(bus, part) + 1
	save()
	return true
static func choose(bus: int, what: String, val) -> void:
	mods(bus)[what] = val
	save()
## Takings of a trip after fines and repairs. A bad trip can cost savings, but never more than there are.
static func earn(net: int) -> void:
	money = maxi(0, money + net)
	trips += 1
	save()

## Colours of a bus: its own, or those it was painted.
static func colours(bus: int, l: Dictionary) -> Dictionary:
	var m := mods(bus)
	if level(bus, "paint") == 0 or l.has("leyland"): return l
	var o := l.duplicate()
	if m.has("body"): o.body = m.body
	if m.has("stripe"): o.stripe = m.stripe
	return o
