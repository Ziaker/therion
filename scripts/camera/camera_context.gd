extends RefCounted
## Read-only gameplay snapshot consumed by the camera composer.
## Nothing here writes gameplay state.

const FOCUS_HEIGHT := 1.05
const FALLBACK_PIVOT := Vector3(0.0, 1.1, 0.0)
const THREAT_RADIUS := 24.0
const THREAT_MIN_SPEED_SQ := 16.0

var has_main := false
var playing := false

var has_focus := false
var focus: Node = null
var focus_id := 0
var focus_pos := Vector3.ZERO
var focus_velocity := Vector3.ZERO
var focus_planar_velocity := Vector3.ZERO
var pivot := FALLBACK_PIVOT
var on_floor := true
var has_ball := false
var team := -1
var throw_phase := 0
var alive := false
var is_human := false

var intent := Vector3.ZERO
var intent_available := false
var sprinting := false

var aim_point := Vector3.ZERO
var threat_count := 0
var threats: Array[Dictionary] = []
var threat_pos := Vector3.ZERO
var threat_risk := 0.0
var threat_ttc := 999.0
var threat_kind := ""


## Posicao como o render a ve: com physics interpolation ligada, global_position so muda a cada
## tick de fisica e a camera seguia em degraus enquanto os corpos eram desenhados suaves (snap/judder).
static func _render_pos(n: Node3D) -> Vector3:
	if n != null and n.is_inside_tree() and bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)):
		return n.get_global_transform_interpolated().origin
	return n.global_position


func capture(p_main: Node) -> void:
	has_main = p_main != null and is_instance_valid(p_main)
	playing = false
	has_focus = false
	focus = null
	focus_id = 0
	focus_pos = Vector3.ZERO
	focus_velocity = Vector3.ZERO
	focus_planar_velocity = Vector3.ZERO
	pivot = FALLBACK_PIVOT
	on_floor = true
	has_ball = false
	team = -1
	throw_phase = 0
	alive = false
	is_human = false
	intent = Vector3.ZERO
	intent_available = false
	sprinting = false
	aim_point = Vector3.ZERO
	threat_count = 0
	threats.clear()
	threat_pos = Vector3.ZERO
	threat_risk = 0.0
	threat_ttc = 999.0
	threat_kind = ""

	if not has_main:
		return

	if p_main.has_method("is_playing"):
		playing = bool(p_main.is_playing())

	var aim_v = p_main.get("aim_point")
	if aim_v is Vector3:
		var aim: Vector3 = aim_v
		if aim.is_finite():
			aim_point = aim

	var human: Node = null
	var human_v = p_main.get("human")
	if human_v is Node and is_instance_valid(human_v):
		human = human_v

	var selected: Node = null
	if p_main.has_method("_camera_focus"):
		var focused = p_main._camera_focus()
		if focused is Node3D and is_instance_valid(focused):
			selected = focused
	if selected == null and human != null and human is Node3D:
		selected = human

	if selected != null and is_instance_valid(selected) and selected is Node3D:
		focus = selected
		focus_id = selected.get_instance_id()
		var body := selected as Node3D
		focus_pos = _render_pos(body)
		if focus_pos.is_finite():
			has_focus = true
			pivot = focus_pos + Vector3(0.0, FOCUS_HEIGHT, 0.0)
		else:
			focus_pos = Vector3.ZERO
			pivot = FALLBACK_PIVOT

		var vel_v = body.get("velocity")
		if body.has_method("get_real_velocity"):
			vel_v = body.get_real_velocity()
		if vel_v is Vector3:
			var vel: Vector3 = vel_v
			if vel.is_finite():
				focus_velocity = vel
				focus_planar_velocity = Vector3(vel.x, 0.0, vel.z)

		if body.has_method("is_on_floor"):
			on_floor = bool(body.is_on_floor())
		var hb_v = body.get("has_ball")
		if hb_v != null:
			has_ball = bool(hb_v)
		var team_v = body.get("team")
		if typeof(team_v) == TYPE_INT:
			team = int(team_v)
		var alive_v = body.get("alive")
		alive = true if alive_v == null else bool(alive_v)
		var human_flag_v = body.get("is_human")
		if human_flag_v != null:
			is_human = bool(human_flag_v)
		var sprint_v = body.get("sprinting")
		if sprint_v != null:
			sprinting = bool(sprint_v)

	var control: Node = human
	if control == null or not is_instance_valid(control):
		control = focus
	if control != null and is_instance_valid(control):
		var phase_v = control.get("_throw_phase")
		if typeof(phase_v) == TYPE_INT:
			throw_phase = int(phase_v)
		if control.has_method("get_move_intent"):
			var intent_v = control.get_move_intent()
			if intent_v is Vector3:
				var raw: Vector3 = intent_v
				if raw.is_finite():
					var flat := Vector3(raw.x, 0.0, raw.z)
					if flat.length_squared() > 0.0001:
						intent = flat.normalized()
						intent_available = true
		if control != focus:
			var control_sprint_v = control.get("sprinting")
			if control_sprint_v != null:
				sprinting = bool(control_sprint_v)

	_capture_threats(p_main)


func _capture_threats(p_main: Node) -> void:
	var balls_v = p_main.get("balls")
	if not (balls_v is Array):
		return
	var balls: Array = balls_v
	var radius_sq := THREAT_RADIUS * THREAT_RADIUS
	for b_v in balls:
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var ball := b_v as Node3D
		if ball.has_method("is_flying") and not bool(ball.is_flying()):
			continue
		var vel_v = ball.get("linear_velocity")
		if not (vel_v is Vector3):
			continue
		var vel: Vector3 = vel_v
		if not vel.is_finite() or vel.length_squared() < THREAT_MIN_SPEED_SQ:
			continue
		var to_focus := pivot - _render_pos(ball)
		var distance := to_focus.length()
		if distance < 0.001 or distance * distance > radius_sq:
			continue
		var approach := vel.dot(to_focus / distance)
		if approach <= 0.05:
			continue
		var ttc := distance / approach
		if ttc > 3.0:
			continue

		var ball_team := int(ball.get("team")) if ball.get("team") != null else -1
		var is_pass := bool(ball.get("is_pass")) if ball.get("is_pass") != null else false
		var kind := "neutral"
		var base_risk := 0.25
		if team >= 0 and ball_team >= 0 and ball_team != team:
			kind = "attack"
			base_risk = 1.0
		elif is_pass or (team >= 0 and ball_team == team):
			kind = "pass"
			base_risk = 0.45
		var urgency := clampf(1.0 - ttc / 3.0, 0.0, 1.0)
		var speed_factor := clampf(vel.length() / 18.0, 0.35, 1.25)
		var risk := clampf(base_risk * (0.35 + 0.65 * urgency) * speed_factor, 0.0, 1.5)

		threat_count += 1
		var entry := {
			"position": _render_pos(ball),
			"velocity": vel,
			"team": ball_team,
			"kind": kind,
			"ttc": ttc,
			"risk": risk,
		}
		threats.append(entry)
		if risk > threat_risk:
			threat_risk = risk
			threat_pos = _render_pos(ball)
			threat_ttc = ttc
			threat_kind = kind
