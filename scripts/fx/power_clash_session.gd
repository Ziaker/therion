class_name PowerClashSession
extends RefCounted

## One authoritative Power Clash session.
##
## A ball can participate in at most one session. The session owns:
## - the contact snapshot (point, axis, pre/post velocities);
## - the physical hold and the single impulse application;
## - the visual lifetime (sustain -> release/normal -> clear);
## - the camera envelope and HUD end reason.
##
## Ball.gd never runs a second clash timer. The director ticks this object.

const SUSTAIN := 1.0
const REFERENCE_SUSTAIN := 1.5
const RELEASE := 0.36
const NORMAL := 0.22
const RESTITUTION := 0.36
const COOLDOWN := 0.35

var director: Node = null
var game: Node = null
var id := 0
var match_id := 0
var ball_a: Node = null
var ball_b: Node = null
var contact_point := Vector3.ZERO
var axis := Vector3.RIGHT
var basis_up := Vector3.UP
var basis_side := Vector3.FORWARD
var tint_a := Color("#66ecdd")
var tint_b := Color("#ff8551")
var comic := true
var camera: Camera3D = null

var time := 0.0
var ticks := 0
var phase := 0 # 0 none, 1 sustain, 2 release, 3 normal
var phase_time := 0.0
var end_reason := ""
var ended := false
var visual_done := false
var impulse_applied := false

var v_a_pre := Vector3.ZERO
var v_b_pre := Vector3.ZERO
var v_a_post := Vector3.ZERO
var v_b_post := Vector3.ZERO
var angular_a := Vector3.ZERO
var angular_b := Vector3.ZERO
var relative_speed := 0.0
var impulse := 0.0
var normal := Vector3.LEFT

var renderer: Control = null
var _ended_emitted := false


func setup(p_director: Node, p_game: Node, p_id: int, p_match_id: int,
		p_a: Node, p_b: Node, p_contact: Vector3, p_axis: Vector3,
		p_v_a: Vector3, p_v_b: Vector3, p_ang_a: Vector3, p_ang_b: Vector3,
		p_relative: float, p_renderer: Control) -> void:
	director = p_director
	game = p_game
	id = p_id
	match_id = p_match_id
	ball_a = p_a
	ball_b = p_b
	contact_point = p_contact
	axis = p_axis.normalized() if p_axis.length_squared() > 0.0001 else Vector3.RIGHT
	basis_up = Vector3.UP
	basis_side = axis.cross(Vector3.UP)
	if basis_side.length_squared() < 0.000001:
		basis_side = axis.cross(Vector3.FORWARD)
	basis_side = basis_side.normalized()
	basis_up = basis_side.cross(axis).normalized()
	tint_a = Color("#66ecdd")
	tint_b = Color("#ff8551")
	camera = p_game.camera if p_game != null and "camera" in p_game else null
	renderer = p_renderer
	v_a_pre = p_v_a
	v_b_pre = p_v_b
	angular_a = p_ang_a
	angular_b = p_ang_b
	relative_speed = p_relative
	normal = (ball_b.global_position - ball_a.global_position)
	if normal.length_squared() < 0.0001:
		normal = -axis
	normal = normal.normalized()
	var vn := (v_a_pre - v_b_pre).dot(normal)
	if vn <= 0.01:
		vn = (ball_a.linear_velocity - ball_b.linear_velocity).dot(normal)
	var j := (1.0 + RESTITUTION) * maxf(vn, 0.0) * 0.5
	impulse = j
	v_a_post = v_a_pre - normal * j
	v_b_post = v_b_pre + normal * j
	phase = 1
	time = 0.0
	phase_time = 0.0
	ball_a.call("clash_hold_begin", self)
	ball_b.call("clash_hold_begin", self)
	ball_a.call("clash_set_basis", 0, basis_up, basis_side, axis)
	ball_b.call("clash_set_basis", 1, basis_up, basis_side, axis)
	_configure_renderer()
	if ball_a.has_method("_impact"):
		ball_a.call("_impact", 0.42, normal)
	if ball_b.has_method("_impact"):
		ball_b.call("_impact", 0.42, normal)
	ball_a.set("_bounces", int(ball_a.get("_bounces")) + 1)
	ball_b.set("_bounces", int(ball_b.get("_bounces")) + 1)
	ball_a.set("_last_impact_speed", relative_speed)
	ball_b.set("_last_impact_speed", relative_speed)
	if ball_a.has_signal("bounced"):
		ball_a.emit_signal("bounced", contact_point, relative_speed, false)


func _configure_renderer() -> void:
	if renderer == null or not is_instance_valid(renderer):
		return
	renderer.call("configure", id, match_id, contact_point, axis,
		tint_a, tint_b, comic, camera, basis_up, basis_side)
	renderer.call("set_phase", 1, 0.0, "")


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	if not ended:
		time += delta
		ticks += 1
		if ball_a != null and is_instance_valid(ball_a):
			ball_a.set("_clash_visual_time", time)
			ball_a.set("_clash_timer", maxf(0.0, SUSTAIN - time))
		if ball_b != null and is_instance_valid(ball_b):
			ball_b.set("_clash_visual_time", time)
			ball_b.set("_clash_timer", maxf(0.0, SUSTAIN - time))
		if time + 0.000001 >= SUSTAIN:
			time = SUSTAIN
			end("natural", "release")
		return
	# Visual tail (release or normal impact) after the physical release.
	if phase == 2 or phase == 3:
		phase_time += delta
		var life := RELEASE if phase == 2 else NORMAL
		if phase_time + 0.000001 >= life:
			phase_time = life
			_finish_visual()


func end(reason: String, visual: String = "release") -> void:
	if ended:
		return
	ended = true
	end_reason = reason
	_apply_impulse_once()
	_end_participants()
	_set_cooldowns()
	if visual == "release":
		phase = 2
		phase_time = 0.0
		if renderer != null and is_instance_valid(renderer):
			renderer.call("set_phase", 2, 0.0, reason)
	elif visual == "normal":
		phase = 3
		phase_time = 0.0
		if renderer != null and is_instance_valid(renderer):
			renderer.call("set_phase", 3, 0.0, reason)
	else:
		phase = 0
		_finish_visual()
	_emit_ended()


func _apply_impulse_once() -> void:
	if impulse_applied:
		return
	impulse_applied = true
	if ball_a != null and is_instance_valid(ball_a):
		ball_a.call("clash_hold_end", v_a_post, angular_a, true)
	if ball_b != null and is_instance_valid(ball_b):
		ball_b.call("clash_hold_end", v_b_post, angular_b, true)


func _end_participants() -> void:
	# clash_hold_end already clears the mirrors; this exists as a separate
	# atomic step so a future operation cannot leave one ball frozen.
	if ball_a != null and is_instance_valid(ball_a) and bool(ball_a.get("_clash_active")):
		ball_a.call("clash_hold_end", v_a_post, angular_a, true)
	if ball_b != null and is_instance_valid(ball_b) and bool(ball_b.get("_clash_active")):
		ball_b.call("clash_hold_end", v_b_post, angular_b, true)


func _set_cooldowns() -> void:
	if ball_a != null and is_instance_valid(ball_a):
		ball_a.set("_clash_cooldown", COOLDOWN)
	if ball_b != null and is_instance_valid(ball_b):
		ball_b.set("_clash_cooldown", COOLDOWN)


func _finish_visual() -> void:
	if visual_done:
		return
	visual_done = true
	phase = 0
	if renderer != null and is_instance_valid(renderer):
		renderer.call("clear_visual")
		var parent := renderer.get_parent()
		if parent != null:
			parent.remove_child(renderer)
		renderer.queue_free()
	renderer = null


func _emit_ended() -> void:
	if _ended_emitted:
		return
	_ended_emitted = true
	if director != null and is_instance_valid(director) and director.has_method("on_session_ended"):
		director.call("on_session_ended", self)


func camera_envelope() -> float:
	if not ended:
		var x := clampf(time / 0.13, 0.0, 1.0)
		return x * x * (3.0 - 2.0 * x)
	if phase == 2 or phase == 3:
		var x := clampf(phase_time / 0.35, 0.0, 1.0)
		return 1.0 - x * x * (3.0 - 2.0 * x)
	return 0.0


## The renderer keeps the approved HTML timeline (1.5 s). The mechanical hold
## is 1.0 s, so sustain time is mapped to the reference timeline. Release and
## normal durations stay at their approved 0.36 s / 0.22 s.
func visual_reference_time(frac: float, dt: float) -> float:
	match phase:
		1:
			var mapped := (time / SUSTAIN) * REFERENCE_SUSTAIN
			var step := maxf(dt, 0.0) * (REFERENCE_SUSTAIN / SUSTAIN)
			return minf(mapped + clampf(frac, 0.0, 1.0) * step, REFERENCE_SUSTAIN)
		2:
			return minf(phase_time + clampf(frac, 0.0, 1.0) * maxf(dt, 0.0), RELEASE)
		3:
			return minf(phase_time + clampf(frac, 0.0, 1.0) * maxf(dt, 0.0), NORMAL)
		_:
			return phase_time


func contains(ball: Node) -> bool:
	return ball != null and (ball == ball_a or ball == ball_b)


func time_left() -> float:
	return maxf(0.0, SUSTAIN - time)


func is_finished() -> bool:
	return visual_done


func dispose() -> void:
	_finish_visual()


func debug_state() -> Dictionary:
	return {
		"id": id,
		"match_id": match_id,
		"time": time,
		"ticks": ticks,
		"phase": phase,
		"ended": ended,
		"visual_done": visual_done,
		"end_reason": end_reason,
		"impulse_applied": impulse_applied,
		"relative_speed": relative_speed,
		"impulse": impulse,
		"v_a_pre": v_a_pre,
		"v_b_pre": v_b_pre,
		"v_a_post": v_a_post,
		"v_b_post": v_b_post,
		"axis": axis,
		"basis_up": basis_up,
		"basis_side": basis_side,
		"ball_a": String(ball_a.name) if ball_a != null and is_instance_valid(ball_a) else "",
		"ball_b": String(ball_b.name) if ball_b != null and is_instance_valid(ball_b) else "",
	}
