class_name SkyCounterSolver
extends RefCounted

## Solver compartilhado entre a prévia do Air Lock e o lançamento do Sky Counter.
##
## Modelo calibrado no Godot real (scripts/tests/sky_calibration.gd):
##   g  = 4.9 m/s²   (default_gravity 9.8 × ball.gravity_scale 0.5)
##   d  = 0.351 1/s  (ball.linear_damp 0.25 + default_linear_damp 0.1)
##   e  = 0.32       (restituição efetiva do piso)
##   k  = 0.713      (retenção horizontal efetiva pós-quique a 240 Hz)
##   R  = 0.28 m     (raio da bola)
##
## O mesmo Plan.sample(t) desenha a prévia e o vetor de lançamento. A bola real
## voa com RigidBody3D; o solver não escreve posições.

const RADIUS := 0.28
const RESTITUTION := 0.32
const RETENTION := 0.713
const DEFAULT_GRAVITY := 9.8
const DEFAULT_GRAVITY_SCALE := 0.5
const DEFAULT_LINEAR_DAMP := 0.25
const DEFAULT_DEFAULT_DAMP := 0.1
const MIN_DIST := 0.75
const MAX_ANGLE := PI * 0.5 - 0.008


class Plan extends RefCounted:
	var origin := Vector3.ZERO
	var target := Vector3.ZERO
	var dir := Vector3.FORWARD
	var speed := 0.0
	var h := 0.0
	var vy := 0.0
	var g := 9.8
	var damp := 0.35
	var restitution := 0.32
	var retention := 0.713
	var t1 := 0.0
	var t2 := 0.0
	var bounce_pos := Vector3.ZERO
	var h1 := 0.0
	var v1 := 0.0
	var after := 0.0

	func duration() -> float:
		return t1 + t2

	func launch_velocity() -> Vector3:
		return Vector3(dir.x * h, vy, dir.z * h)

	func k_at(t: float) -> float:
		return (1.0 - exp(-damp * t)) / damp

	func sample(t: float) -> Dictionary:
		var tt := clampf(t, 0.0, duration())
		if tt <= t1:
			var kk := k_at(tt)
			var p := origin + dir * (h * kk)
			p.y = origin.y + (vy + g / damp) * kk - (g / damp) * tt
			var vv := Vector3(dir.x * h, vy, dir.z * h) * exp(-damp * tt)
			vv.y = (vy + g / damp) * exp(-damp * tt) - g / damp
			return {"pos": p, "vel": vv}
		var s := tt - t1
		var kk2 := k_at(s)
		var p2 := bounce_pos + dir * (h1 * retention * kk2)
		p2.y = RADIUS + (after + g / damp) * kk2 - (g / damp) * s
		var vv2 := Vector3(dir.x * h1 * retention, after, dir.z * h1 * retention) * exp(-damp * s)
		vv2.y = (after + g / damp) * exp(-damp * s) - g / damp
		return {"pos": p2, "vel": vv2}

	func post_bounce_velocity() -> Vector3:
		return Vector3(dir.x * h1 * retention, after, dir.z * h1 * retention)


static func default_params() -> Dictionary:
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", DEFAULT_GRAVITY)) * DEFAULT_GRAVITY_SCALE
	var damp := DEFAULT_LINEAR_DAMP + float(ProjectSettings.get_setting("physics/3d/default_linear_damp", DEFAULT_DEFAULT_DAMP))
	return {"gravity": maxf(gravity, 0.001), "damp": maxf(damp, 0.001)}


static func solve(origin: Vector3, target: Vector3, speed: float) -> Plan:
	var params := default_params()
	return solve_with(origin, target, speed, float(params["gravity"]), float(params["damp"]), RESTITUTION, RETENTION)


static func solve_with(
	origin: Vector3,
	target: Vector3,
	speed: float,
	gravity: float,
	damp: float,
	restitution: float,
	retention: float
) -> Plan:
	if speed <= 0.0 or gravity <= 0.0 or damp <= 0.0:
		return null
	if origin.y <= RADIUS + 0.02:
		return null
	var flat := Vector3(target.x - origin.x, 0.0, target.z - origin.z)
	var dist := flat.length()
	if dist < MIN_DIST:
		return null
	var dir := flat / dist
	var g := gravity
	var d := damp
	var e := restitution
	var k := retention

	var prev: Dictionary = {}
	var lo_theta := -1.0
	var hi_theta := -1.0
	var prev_sign := 0.0
	for i in range(181):
		var theta := MAX_ANGLE * float(i) / 180.0
		var v := _values(origin, target, dist, dir, speed, theta, g, d, e, k)
		if not bool(v.get("valid", false)):
			prev = {}
			continue
		var dy: float = float(v["dy"])
		var sign_now := 1.0 if dy >= 0.0 else -1.0
		if not prev.is_empty() and prev_sign != 0.0 and prev_sign != sign_now:
			lo_theta = float(prev["theta"])
			hi_theta = theta
			break
		prev = v
		prev_sign = sign_now
	if lo_theta < 0.0:
		return null

	var lo := lo_theta
	var hi := hi_theta
	var sign_lo := float(_values(origin, target, dist, dir, speed, lo, g, d, e, k)["dy"])
	for _i in range(52):
		var mid := (lo + hi) * 0.5
		var vm := _values(origin, target, dist, dir, speed, mid, g, d, e, k)
		if not bool(vm.get("valid", false)):
			hi = mid
			continue
		if float(vm["dy"]) * sign_lo > 0.0:
			lo = mid
		else:
			hi = mid
	var chosen := _values(origin, target, dist, dir, speed, (lo + hi) * 0.5, g, d, e, k)
	if not bool(chosen.get("valid", false)):
		return null
	if absf(float(chosen["dy"])) > 0.02:
		return null
	if float(chosen["t2"]) <= 0.0 or float(chosen["t1"]) <= 0.01:
		return null

	var plan := Plan.new()
	plan.origin = origin
	plan.target = target
	plan.dir = dir
	plan.speed = speed
	plan.h = float(chosen["h"])
	plan.vy = float(chosen["vy"])
	plan.g = g
	plan.damp = d
	plan.restitution = e
	plan.retention = k
	plan.t1 = float(chosen["t1"])
	plan.t2 = float(chosen["t2"])
	plan.bounce_pos = chosen["bp"]
	plan.h1 = float(chosen["h1"])
	plan.v1 = float(chosen["v1"])
	plan.after = float(chosen["after"])
	return plan


static func _values(
	origin: Vector3,
	target: Vector3,
	dist: float,
	dir: Vector3,
	speed: float,
	theta: float,
	g: float,
	d: float,
	e: float,
	k: float
) -> Dictionary:
	var h := speed * cos(theta)
	var vy := -speed * sin(theta)
	if h <= 0.01:
		return {"valid": false}
	# tempo até o centro tocar o piso (y = R)
	var t1 := _time_to_floor(origin.y, vy, g, d)
	if t1 <= 0.0:
		return {"valid": false}
	var K1 := (1.0 - exp(-d * t1)) / d
	var d1 := h * K1
	var remaining := dist - d1
	if remaining <= 0.05:
		return {"valid": false}
	var h1 := h * exp(-d * t1)
	var v1 := (vy + g / d) * exp(-d * t1) - g / d
	var after := -e * v1
	var horizontal2 := h1 * k
	if horizontal2 <= 0.05 or after <= 0.0:
		return {"valid": false}
	var k2_needed := remaining / horizontal2
	if k2_needed * d >= 0.999:
		return {"valid": false}
	var t2 := -log(1.0 - d * k2_needed) / d
	if t2 <= 0.0:
		return {"valid": false}
	var K2 := (1.0 - exp(-d * t2)) / d
	var y2 := RADIUS + (after + g / d) * K2 - (g / d) * t2
	var bp := origin + dir * d1
	bp.y = RADIUS
	return {
		"valid": true,
		"theta": theta,
		"h": h,
		"vy": vy,
		"t1": t1,
		"t2": t2,
		"h1": h1,
		"v1": v1,
		"after": after,
		"dy": y2 - target.y,
		"bp": bp,
	}


static func _time_to_floor(y0: float, vy: float, g: float, d: float) -> float:
	# y(t) = y0 + (vy + g/d)K - (g/d)t ; procura a primeira raiz y=R.
	var target_y := RADIUS
	var lo := 0.0
	var hi := 0.05
	var f_lo := _height_at(lo, y0, vy, g, d) - target_y
	for _i in range(24):
		var f_hi := _height_at(hi, y0, vy, g, d) - target_y
		if f_hi <= 0.0:
			for _j in range(52):
				var mid := (lo + hi) * 0.5
				var fm := _height_at(mid, y0, vy, g, d) - target_y
				if fm > 0.0:
					lo = mid
				else:
					hi = mid
			return (lo + hi) * 0.5
		lo = hi
		hi *= 1.7
		if hi > 8.0:
			break
	return -1.0


static func _height_at(t: float, y0: float, vy: float, g: float, d: float) -> float:
	var K := (1.0 - exp(-d * t)) / d
	return y0 + (vy + g / d) * K - (g / d) * t
