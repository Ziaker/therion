extends RefCounted
## Collision, distance, angle and screen-space guards for the camera.
## The ray query is allocated once and reused every frame.

const FOV_MIN := 71.0
const FOV_MAX := 84.0
const MAX_YAW_DEG := 4.0
const MAX_PITCH_DEG := 3.0
const MAX_ROLL_DEG := 0.75

const COLLISION_MASK := 1
const COLLISION_MARGIN := 0.35
const MIN_DISTANCE := 1.15
const BLOCKED_MIN_DISTANCE := 0.55
const NEAR_CLEARANCE := 0.08
const NEAR_VOLUME_MARGIN := 0.12
const FINAL_PUSH_MARGIN := 0.04
const FINAL_MAX_ITERATIONS := 4
const RECOVERY_RATE := 5.0
const SCREEN_MARGIN := 0.085
const LOOK_BIAS_MAX := 0.45

const FALLBACK_DIR := Vector3(0.8728716, 0.4364358, 0.2182179)

var blocked := false
var aim_blocked := false
var final_blocked := false
var final_correction := 0.0
var near_volume_radius := 0.18
var position := Vector3.ZERO
var aim_position := Vector3.ZERO

var focus_screen := Vector2(0.5, 0.5)
var focus_on_screen := true
var screen_severity := 0.0

var _main: Node = null
var _camera: Camera3D = null
var _query: PhysicsRayQueryParameters3D = null
var _volume_query: PhysicsShapeQueryParameters3D = null
var _volume_shape: SphereShape3D = null

var _has_visible := false
var _has_aim := false
var _distance_visible := 0.0
var _distance_aim := 0.0
var _last_visible := Vector3.ZERO
var _last_aim := Vector3.ZERO


func setup(p_main: Node, p_camera: Camera3D) -> void:
	_main = p_main
	_camera = p_camera
	_query = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ONE, COLLISION_MASK)
	_query.collide_with_areas = false
	_query.collide_with_bodies = true
	_query.hit_from_inside = false
	_volume_shape = SphereShape3D.new()
	_volume_shape.radius = 0.18
	_volume_query = PhysicsShapeQueryParameters3D.new()
	_volume_query.shape = _volume_shape
	_volume_query.collision_mask = COLLISION_MASK
	_volume_query.collide_with_areas = false
	_volume_query.collide_with_bodies = true
	reset()


func reset() -> void:
	blocked = false
	aim_blocked = false
	_has_visible = false
	_has_aim = false
	_distance_visible = 0.0
	_distance_aim = 0.0
	focus_screen = Vector2(0.5, 0.5)
	focus_on_screen = true
	screen_severity = 0.0


static func clamp_fov(value: float) -> float:
	if not is_finite(value):
		return 72.0
	return clampf(value, FOV_MIN, FOV_MAX)


static func clamp_yaw(value: float) -> float:
	if not is_finite(value):
		return 0.0
	return clampf(value, -MAX_YAW_DEG, MAX_YAW_DEG)


static func clamp_pitch(value: float) -> float:
	if not is_finite(value):
		return 0.0
	return clampf(value, -MAX_PITCH_DEG, MAX_PITCH_DEG)


static func clamp_roll(value: float) -> float:
	if not is_finite(value):
		return 0.0
	return clampf(value, -MAX_ROLL_DEG, MAX_ROLL_DEG)


## Resolve the visible camera position against world geometry.
func resolve(pivot: Vector3, desired: Vector3, delta: float) -> Vector3:
	position = _resolve_internal(pivot, desired, delta, false)
	return position


## Resolve the hidden aim camera position with its own smoothing state.
func resolve_aim(pivot: Vector3, desired: Vector3, delta: float) -> Vector3:
	aim_position = _resolve_internal(pivot, desired, delta, true)
	return aim_position


## Validação FINAL da câmera visível, depois de aplicar shake.
## Consulta um volume esférico do tamanho do near plane e empurra a câmera
## para fora de geometria, mantendo o enquadramento mecânico estável.
func resolve_final(pivot: Vector3, desired: Vector3, fov_deg: float, aspect: float) -> Vector3:
	final_blocked = false
	final_correction = 0.0
	if not pivot.is_finite() or not desired.is_finite():
		return desired
	var space := _get_space()
	if space == null or _volume_query == null or _volume_shape == null:
		return desired

	near_volume_radius = _near_radius(fov_deg, aspect)
	_volume_shape.radius = near_volume_radius
	var min_distance := maxf(NEAR_CLEARANCE, near_volume_radius * 0.5)

	var pos := desired
	var offset := pos - pivot
	var distance := offset.length()
	if distance <= 0.0001:
		return pos
	var direction := offset / distance

	for _i in FINAL_MAX_ITERATIONS:
		_volume_query.transform = Transform3D(Basis.IDENTITY, pos)
		var hits := space.intersect_shape(_volume_query, 8)
		if hits.is_empty():
			break
		final_blocked = true
		var current_distance := (pos - pivot).length()
		if current_distance <= min_distance + 0.001:
			break
		var next_distance := maxf(min_distance, current_distance - (near_volume_radius + FINAL_PUSH_MARGIN))
		pos = pivot + direction * next_distance

	final_correction = desired.distance_to(pos)
	position = pos
	return pos


func _near_radius(fov_deg: float, aspect: float) -> float:
	var near := 0.05
	if _camera != null and is_instance_valid(_camera):
		near = maxf(_camera.near, 0.01)
	var half_h := near * tan(deg_to_rad(clampf(fov_deg, 1.0, 179.0) * 0.5))
	var half_w := half_h * maxf(aspect, 0.1)
	return maxf(0.12, sqrt(near * near + half_h * half_h + half_w * half_w) + NEAR_VOLUME_MARGIN)


func _resolve_internal(pivot: Vector3, desired: Vector3, delta: float, aim_mode: bool) -> Vector3:
	var has_state := _has_aim if aim_mode else _has_visible
	var safe_distance := _distance_aim if aim_mode else _distance_visible
	var last_position := _last_aim if aim_mode else _last_visible

	if not pivot.is_finite() or not desired.is_finite():
		_set_blocked(aim_mode, true)
		var fallback := pivot + FALLBACK_DIR * MIN_DISTANCE if pivot.is_finite() else last_position
		_store(aim_mode, true, safe_distance, fallback)
		return fallback

	var offset := desired - pivot
	var distance := offset.length()
	var direction := FALLBACK_DIR
	if distance > 0.0001:
		direction = offset / distance

	var target_distance := maxf(distance, MIN_DISTANCE)
	var hit_blocked := false
	var space := _get_space()
	if space != null and _query != null:
		_query.collision_mask = COLLISION_MASK
		_query.from = pivot
		_query.to = desired
		var hit := space.intersect_ray(_query)
		if not hit.is_empty():
			var hit_position: Vector3 = hit.get("position", desired)
			var hit_normal: Vector3 = hit.get("normal", -direction)
			if hit_position.is_finite() and hit_normal.is_finite():
				var corrected: Vector3 = hit_position + hit_normal * COLLISION_MARGIN
				var along: float = (corrected - pivot).dot(direction)
				if not is_finite(along):
					along = NEAR_CLEARANCE
				along = maxf(along, NEAR_CLEARANCE)
				target_distance = minf(along, distance)
				hit_blocked = true

	if hit_blocked:
		# A blocked camera may come closer than the normal framing distance,
		# but never behind the pivot or inside the near plane.
		target_distance = maxf(target_distance, NEAR_CLEARANCE)
	else:
		# Unblocked framing keeps the original minimum distance.
		target_distance = maxf(target_distance, MIN_DISTANCE)

	var minimum_distance := MIN_DISTANCE
	if hit_blocked:
		# Normally 0.55 m is the floor. If the wall is closer than that,
		# the closest margin-corrected point wins instead.
		minimum_distance = minf(BLOCKED_MIN_DISTANCE, target_distance)
	minimum_distance = maxf(minimum_distance, NEAR_CLEARANCE)

	if not has_state or delta <= 0.0:
		safe_distance = target_distance
	elif target_distance < safe_distance:
		safe_distance = target_distance
	else:
		var k := 1.0 - exp(-RECOVERY_RATE * delta)
		safe_distance = lerpf(safe_distance, target_distance, k)

	if not is_finite(safe_distance):
		safe_distance = minimum_distance
	safe_distance = clampf(
		safe_distance,
		minimum_distance,
		maxf(minimum_distance, target_distance)
	)

	var resolved := pivot + direction * safe_distance
	_store(aim_mode, hit_blocked, safe_distance, resolved)
	return resolved


func _store(aim_mode: bool, is_blocked: bool, safe_distance: float, resolved: Vector3) -> void:
	if aim_mode:
		_has_aim = true
		_distance_aim = safe_distance
		_last_aim = resolved
		aim_blocked = is_blocked
		aim_position = resolved
	else:
		_has_visible = true
		_distance_visible = safe_distance
		_last_visible = resolved
		blocked = is_blocked
		position = resolved


func _set_blocked(aim_mode: bool, value: bool) -> void:
	if aim_mode:
		aim_blocked = value
	else:
		blocked = value


func _get_space() -> PhysicsDirectSpaceState3D:
	if _main == null or not is_instance_valid(_main):
		return null
	if not (_main is Node3D):
		return null
	var world := (_main as Node3D).get_world_3d()
	if world == null:
		return null
	return world.direct_space_state


## Screen-space focus visibility, normalized to [0, 1] viewport coordinates.
## Quando focus_node é fornecido, valida o VOLUME do personagem (pés, cabeça, laterais),
## não apenas o ponto central.
func update_screen(cam: Camera3D, focus_point: Vector3, focus_node: Node3D = null) -> void:
	if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		focus_screen = Vector2(0.5, 0.5)
		focus_on_screen = true
		screen_severity = 0.0
		return
	var viewport := cam.get_viewport()
	if viewport == null:
		focus_screen = Vector2(0.5, 0.5)
		focus_on_screen = true
		screen_severity = 0.0
		return
	var size := viewport.get_visible_rect().size
	if size.x <= 1.0 or size.y <= 1.0:
		focus_screen = Vector2(0.5, 0.5)
		focus_on_screen = true
		screen_severity = 0.0
		return

	var points: Array[Vector3] = [focus_point]
	if focus_node != null and is_instance_valid(focus_node):
		var base := focus_node.global_position
		var right := focus_node.global_transform.basis.x.normalized()
		points = [
			base + Vector3(0.0, 0.12, 0.0),
			base + Vector3(0.0, 1.78, 0.0),
			base + right * 0.46 + Vector3(0.0, 0.92, 0.0),
			base - right * 0.46 + Vector3(0.0, 0.92, 0.0),
			focus_point,
		]

	var any_behind := false
	var all_inside := true
	var worst_severity := 0.0
	for p in points:
		if not p.is_finite():
			continue
		var behind := cam.is_position_behind(p)
		var projected := cam.unproject_position(p)
		var screen := Vector2(projected.x / size.x, projected.y / size.y)
		var inside := (
			not behind
			and screen.x >= SCREEN_MARGIN
			and screen.x <= 1.0 - SCREEN_MARGIN
			and screen.y >= SCREEN_MARGIN
			and screen.y <= 1.0 - SCREEN_MARGIN
		)
		any_behind = any_behind or behind
		all_inside = all_inside and inside
		var dx := maxf(SCREEN_MARGIN - screen.x, screen.x - (1.0 - SCREEN_MARGIN))
		var dy := maxf(SCREEN_MARGIN - screen.y, screen.y - (1.0 - SCREEN_MARGIN))
		var severity := maxf(dx, dy)
		if behind:
			severity = maxf(severity, 1.0)
		worst_severity = maxf(worst_severity, severity)

	var projected_focus := cam.unproject_position(focus_point)
	focus_screen = Vector2(projected_focus.x / size.x, projected_focus.y / size.y)
	focus_on_screen = all_inside and not any_behind
	screen_severity = clampf(worst_severity / SCREEN_MARGIN, 0.0, 1.0)


## Cosmetic look correction toward the focus, visible camera only.
func bias_look(look_target: Vector3, focus_point: Vector3) -> Vector3:
	if focus_on_screen or screen_severity <= 0.0:
		return look_target
	var weight := minf(screen_severity * LOOK_BIAS_MAX, LOOK_BIAS_MAX)
	return look_target.lerp(focus_point, weight)


func get_camera() -> Camera3D:
	return _camera
