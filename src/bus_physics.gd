class_name BusPhysics
## Diesel engine, six-speed box, air brakes and grip-limited steering for a 10.6 m bus, and what a knock does to it.

const GEARS := [6.9, 4.1, 2.5, 1.6, 1.0, 0.78]
const REVERSE := 6.5
const FINAL := 5.0
const WHEEL_R := 0.5
static var WHEELBASE := 5.6
static var REAR_AXLE := 3.1
static var EMPTY := 9500.0
const IDLE := 600.0
const REDLINE := 2600.0
## The size of the bus being driven; see BusModel.KINDS.
static var HALF_LENGTH := 5.3
static var HALF_WIDTH := 1.25
## Resistance to being spun round, kg m².
static var TURN := 98500.0

var x := 0.0
var y := 0.0
var z := 0.0
var yaw := 0.0
var v := 0.0
var steer_angle := 0.0
var rpm := IDLE
var gear := 1
var reverse := false
var manual := false
var passengers := 0
var s := 0.0
var d := 0.0
var pitch := 0.0
var roll := 0.0
var body_pitch := 0.0
var accel := 0.0
var lat_accel := 0.0
var pressure := 0.0
var bump := 0.0
var tilt := 0.0
## Movement left over from a collision, until the tyres stop it: sideways (to the right) and spinning.
var side := 0.0
var spin := 0.0
## How the middle of the bus really moves: x and z in metres a second, and turning.
var vel := Vector2.ZERO
var omega := 0.0
## How much stronger than standard the engine is.
var boost := 1.0
## Better brakes, from the garage.
var stopping := 1.0
var stiff := 1.0
## 0 is a healthy engine, 1 a dead one.
var wear := 0.0
## Tried to leave the ends of the route.
var ended := false
var on_pavement := false
var shift := 0.0
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var handbrake := false

var kmh: float:
	get: return absf(v) * 3.6

func reset(at: float, off: float) -> void:
	var p := Route.place(at, off)
	x = p.x; y = p.y; z = p.z
	yaw = Route.yaw(at); v = 0.0; s = at; d = off; gear = 1; reverse = false
	steer_angle = 0.0; accel = 0.0; lat_accel = 0.0; body_pitch = 0.0; roll = 0.0; rpm = IDLE; shift = 0.0; pressure = 0.0
	side = 0.0; spin = 0.0; vel = Vector2.ZERO; omega = 0.0; bump = 0.0; tilt = 0.0

func mass() -> float: return EMPTY + passengers * 62.0
func ahead() -> Vector2: return Vector2(-sin(yaw), -cos(yaw))
func right() -> Vector2: return Vector2(cos(yaw), -sin(yaw))
func middle() -> Vector2: return Vector2(x, z)

## Velocity of one point of the bus.
func at_point(p: Vector2) -> Vector2:
	var r := p - middle()
	return vel + Vector2(omega * r.y, -omega * r.x)

## A blow of so many newton seconds at a point.
func knock(j: Vector2, p: Vector2) -> void:
	var r := p - middle()
	var dv := j / mass()
	v += dv.dot(ahead())
	side += dv.dot(right())
	var turn := (r.y * j.x - r.x * j.y) / TURN
	spin += turn
	vel += dv
	omega += turn
	accel += dv.dot(ahead()) * 4.0
	lat_accel -= dv.dot(right()) * 4.0

func shift_by(by: Vector2) -> void:
	x += by.x
	z += by.y

func change_gear(by: int) -> void:
	var g := clampi(gear + by, 1, 6)
	if g == gear or reverse: return
	gear = g
	shift = 0.45

func toggle_reverse() -> bool:
	if absf(v) > 0.5: return false
	reverse = not reverse
	gear = 1
	return true

func step(dt: float, held: bool, wet: bool) -> void:
	var kg := mass()
	var x0 := x
	var z0 := z
	var yaw0 := yaw
	var grip := 0.55 if wet else 0.78
	var speed := absf(v)
	var max_steer := 0.72 / (1.0 + pow(speed / 8.5, 2.0))
	steer_angle = move_toward(steer_angle, steer * max_steer, (1.3 if steer == 0.0 else 0.95) * dt)

	var ratio: float = (REVERSE if reverse else GEARS[gear - 1]) * FINAL
	var wheel_rpm := speed / WHEEL_R * ratio * 9.549
	shift = maxf(0.0, shift - dt)
	var clutch := shift <= 0.0
	var target := IDLE + 300.0
	if clutch: target = maxf(wheel_rpm, minf(IDLE + throttle * 1100.0, 1250.0) if wheel_rpm < 1100.0 else IDLE)
	rpm += (minf(target, REDLINE + 150.0) - rpm) * minf(1.0, dt * 7.0)
	if not manual and not reverse and clutch:
		if wheel_rpm > 1500.0 + throttle * 750.0 and gear < 6: change_gear(1)
		elif wheel_rpm < 850.0 and gear > 1: change_gear(-1)

	var drive := 0.0
	if clutch and wheel_rpm < REDLINE:
		var torque := maxf(0.0, 700.0 - 230.0 * pow((rpm - 1400.0) / 1000.0, 2.0))
		drive = minf(torque * EMPTY / 9500.0 * boost * throttle * ratio * 0.86 / WHEEL_R, kg * minf(3.0 * sqrt(boost), 9.81 * grip * 0.6)) * (1.0 - 0.75 * wear)
	var engine_brake := 55.0 * ratio * EMPTY / 9500.0 if clutch and throttle < 0.05 and speed > 0.5 else 0.0
	var wanted := maxf(brake, 0.8 if handbrake or held else 0.0)
	pressure += (wanted - pressure) * minf(1.0, dt * (5.0 if wanted > pressure else 8.0))

	var stand := Route.yard(s, d)
	var rough := absf(d) + HALF_WIDTH > (10.4 if Route.express(s) else 7.25) and not stand
	var sl := Route.slope(s) * cos(yaw - Route.yaw(s))
	var push := drive * (-1.0 if reverse else 1.0) - kg * 9.81 * sl
	var resist := kg * 9.81 * (0.03 if rough else 0.009) + 3.1 * speed * speed + engine_brake + pressure * minf(5.8 * stopping, grip * 9.81) * kg
	var before := v
	v = move_toward(v + push / kg * dt, 0.0, resist / kg * dt)
	accel += ((v - before) / dt - accel) * minf(1.0, dt * 6.0)

	var limit := grip * 0.75 * 9.81 / maxf(speed, 0.1)
	var rate := clampf(v * tan(steer_angle) / WHEELBASE, -limit, limit)
	var mid := yaw + rate * dt / 2.0
	var rx := x + sin(yaw) * REAR_AXLE - sin(mid) * v * dt
	var rz := z + cos(yaw) * REAR_AXLE - cos(mid) * v * dt
	yaw += rate * dt
	x = rx - sin(yaw) * REAR_AXLE
	z = rz - cos(yaw) * REAR_AXLE
	lat_accel += (rate * v - lat_accel) * minf(1.0, dt * 5.0)
	# After a knock the tyres scrub the bus back into line.
	x += cos(yaw) * side * dt
	z -= sin(yaw) * side * dt
	yaw += spin * dt
	side = move_toward(side, 0.0, grip * 8.0 * dt)
	spin = move_toward(spin, 0.0, grip * 2.2 * dt)
	var at := Route.project(x, z, s)
	var rel := yaw - Route.yaw(at.x)
	ended = (at.x < -120.0 and v * cos(rel) < 0.0) or (at.x > Route.STOPS[8][2] + 190.0 and v * cos(rel) > 0.0)
	if ended:
		v = 0.0
		x = x0
		z = z0
	s = at.x
	d = at.y
	vel = Vector2(x - x0, z - z0) / dt
	omega = wrapf(yaw - yaw0, -PI, PI) / dt
	# Wheels climb the kerb one side at a time.
	var l := smoothstep(6.98, 7.12, absf(d - 1.05 * cos(rel))) * Route.kerb(s)
	var r := smoothstep(6.98, 7.12, absf(d + 1.05 * cos(rel))) * Route.kerb(s)
	for i in Route.MANNED: if absf(Route.CROSSINGS[i] + Route.SIDE_ROAD - s) < Route.SIDE_HALF: l = 0.0; r = 0.0
	bump = move_toward(bump, (l + r) / 2.0, dt * 1.3)
	tilt = move_toward(tilt, (r - l) / 2.1, dt * 0.9)
	y = Route.height(s)
	var k := minf(1.0, dt * 4.0)
	body_pitch += (accel * 0.009 - body_pitch) * k
	roll += (-lat_accel * 0.016 * stiff - roll) * k
	pitch = atan(sl)
	# Pulling out of the stand crosses the pavement, and so it may.
	on_pavement = absf(d) + HALF_WIDTH > (10.4 if Route.express(s) else 7.35) and not (d < 0.0 and s > Route.YARD0 and s < Route.YARD1 + 25.0)
