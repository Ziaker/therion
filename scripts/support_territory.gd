extends RefCounted
## Continuous U-shaped support territory around the opposing half.
## All distances describe player centers; world markings use court boundaries.
const COURT_HX := 18.0
## Largura da quadra +30% (era 9.0 / 10.5 / 13.0).
const COURT_HZ := 11.7
const FLOOR_HX := 22.0
const FLOOR_HZ := 15.7
const OUTER_X := 19.5
const OUTER_Z := 13.2
const MARGIN := 0.7
const PICKUP_REACH := 1.35
const EPS := 0.0001

static func side(team: int) -> float:
	return -1.0 if team == 0 else 1.0

static func spawn(team: int, index: int) -> Vector3:
	var s := side(team)
	# Corredores horizontais: os suportes ficam nos cantos (junto ao corredor
	# vertical), nao no meio do corredor. O terceiro fica no meio do corredor
	# traseiro, sem duplicar a coluna vertical.
	var corner_x := COURT_HX + MARGIN
	match index:
		0: return Vector3(s * corner_x, 0.03, -s * OUTER_Z)
		1: return Vector3(s * OUTER_X, 0.03, 0.0)
		_: return Vector3(s * corner_x, 0.03, s * OUTER_Z)

static func contains(p: Vector3, team: int) -> bool:
	var x := p.x * side(team)
	var z := absf(p.z)
	return x >= MARGIN - EPS and x <= OUTER_X + MARGIN + EPS and z <= OUTER_Z + MARGIN + EPS and (x >= COURT_HX + MARGIN - EPS or z >= COURT_HZ + MARGIN - EPS)

static func nearest(p: Vector3, team: int) -> Vector3:
	var s := side(team)
	var x := p.x * s
	var z := p.z
	var back := Vector3(s * clampf(x, COURT_HX + MARGIN, OUTER_X + MARGIN), p.y, clampf(z, -OUTER_Z - MARGIN, OUTER_Z + MARGIN))
	var top := Vector3(s * clampf(x, MARGIN, OUTER_X + MARGIN), p.y, clampf(z, COURT_HZ + MARGIN, OUTER_Z + MARGIN))
	var bottom := Vector3(top.x, p.y, clampf(z, -OUTER_Z - MARGIN, -COURT_HZ - MARGIN))
	var best := back
	for q in [top, bottom]:
		if p.distance_squared_to(q) < p.distance_squared_to(best):
			best = q
	return best

static func can_reach_ball(p: Vector3, team: int) -> bool:
	var q := nearest(p, team)
	q.y = 0.03
	return q.distance_to(p) <= PICKUP_REACH

## Exact segment test: intersect with the forbidden rectangular interior.
static func segment_allowed(a: Vector3, b: Vector3, team: int) -> bool:
	if not contains(a, team) or not contains(b, team):
		return false
	var s := side(team)
	var ax := a.x * s
	var bx := b.x * s
	var lo := 0.0
	var hi := 1.0
	# Restrict to times with x strictly below the rear corridor threshold.
	var edge := COURT_HX + MARGIN - EPS
	if ax >= edge and bx >= edge:
		return true
	if ax >= edge:
		lo = (edge - ax) / (bx - ax)
	elif bx >= edge:
		hi = (edge - ax) / (bx - ax)
	var za := lerpf(a.z, b.z, lo)
	var zb := lerpf(a.z, b.z, hi)
	var zedge := COURT_HZ + MARGIN - EPS
	return minf(za, zb) >= zedge or maxf(za, zb) <= -zedge

## Shortest visibility-graph path through the two inside corner portals.
static func route(from: Vector3, target: Vector3, team: int) -> Array[Vector3]:
	var a := nearest(from, team)
	var b := nearest(target, team)
	a.y = 0.0
	b.y = 0.0
	var x := side(team) * (COURT_HX + MARGIN + 0.08)
	var z := COURT_HZ + MARGIN + 0.08
	var upper := Vector3(x, 0.0, z)
	var lower := Vector3(x, 0.0, -z)
	var candidates := [[b], [upper, b], [lower, b], [upper, lower, b], [lower, upper, b]]
	var best: Array[Vector3] = []
	var best_cost := INF
	for candidate in candidates:
		var prev := a
		var cost := 0.0
		var valid := true
		for point: Vector3 in candidate:
			if not segment_allowed(prev, point, team):
				valid = false
				break
			cost += prev.distance_to(point)
			prev = point
		if valid and cost < best_cost:
			best_cost = cost
			best.assign(candidate)
	return best

static func distance(from: Vector3, target: Vector3, team: int) -> float:
	var prev := nearest(from, team)
	prev.y = 0.0
	var cost := 0.0
	var points := route(from, target, team)
	if points.is_empty():
		return INF
	for point in points:
		cost += prev.distance_to(point)
		prev = point
	return cost

static func direction(from: Vector3, target: Vector3, team: int) -> Vector3:
	var p := Vector3(from.x, 0.0, from.z)
	if not contains(p, team):
		return (nearest(p, team) - p).normalized()
	for point in route(p, target, team):
		if p.distance_to(point) > 0.06:
			return (point - p).normalized()
	return Vector3.ZERO

## No transform writes. Clip movement to the region, sliding along an edge.
static func constrain(p: Vector3, v: Vector3, delta: float, team: int, return_speed: float) -> Vector3:
	if delta <= 0.0:
		return v
	var flat := Vector3(v.x, 0.0, v.z)
	if not contains(p, team):
		var correction := nearest(p, team) - p
		flat = correction.limit_length(return_speed * delta) / delta
	else:
		var end := p + flat * delta
		if not segment_allowed(p, end, team):
			var x_step := Vector3(flat.x, 0.0, 0.0)
			var z_step := Vector3(0.0, 0.0, flat.z)
			var x_ok := segment_allowed(p, p + x_step * delta, team)
			var z_ok := segment_allowed(p, p + z_step * delta, team)
			if x_ok and (not z_ok or absf(flat.x) >= absf(flat.z)):
				flat = x_step
			elif z_ok:
				flat = z_step
			else:
				# Approach the edge without a teleport or crossing the interior.
				var low := 0.0
				var high := 1.0
				for i in range(12):
					var mid := (low + high) * 0.5
					if segment_allowed(p, p + flat * delta * mid, team):
						low = mid
					else:
						high = mid
				flat *= low
	return Vector3(flat.x, v.y, flat.z)
