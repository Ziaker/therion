class_name SkyCounter
extends Node

## SKY COUNTER — aparo ascendente, blink vertical, Air Lock e voleio de quique.
##
## Máquina de estados por jogador:
##   ARMED -> LIFT -> BLINK -> AIR_LOCK -> RELEASED
##   qualquer falha/interrupção -> CANCELLED
##
## Regras duras:
## - |v_in| é congelado no contato e nunca recalculado na subida/slow motion.
## - O blink é 0,15 s reais ativos; o Air Lock é 1,5 s reais ativos a 0,16×.
## - O voleio usa 2 × |v_in| + STR (STR experimental 10 quando o jogo não tem STR).
## - A bola é física o tempo todo: nada de parenting, freeze ou escrita de posição.
## - O solver é o mesmo da prévia e do lançamento; o disparo usa a solução validada.

const SolverScript = preload("res://scripts/sky_counter/sky_counter_solver.gd")
const FXScript = preload("res://scripts/fx/sky_counter_fx.gd")

enum State { IDLE, ARMED, LIFT, BLINK, AIR_LOCK, RELEASED, CANCELLED }

const BLINK_TIME := 0.15
const AIR_LOCK_TIME := 1.5
const SLOW_SCALE := 0.16
const SLOW_TICKS := 360
const SHOT_TICKS := 480
const JUMP_WINDOW_MIN := 0.24
const JUMP_WINDOW_MAX := 0.94
const JUMP_BUFFER_TIME := 0.16
const BLINK_CLEAR_RADIUS := 0.36
const LIFT_SPEED := 14.0
const SKY_GRAVITY := 16.0
const HAND_OFFSET := 1.42
const REACH := 2.1
const MAX_FEET_HEIGHT := 6.2
const MAX_BLINK_SPEED := 60.0
const DEFAULT_STRENGTH := 10.0
const VOLLEY_DAMAGE := 26.0
const BALL_FLYING := 1

var player: CharacterBody3D = null
var state: int = State.IDLE
var session_id := 0
var match_id := 0
var ball: Node = null
var ball_id := 0
var v_in := 0.0
var lift_elapsed := 0.0
var blink_elapsed := 0.0
var air_elapsed := 0.0
var aim_point := Vector3.ZERO
var aim_valid := false
var plan = null
var last_release_speed := 0.0
var last_error := ""
var sky_strength := DEFAULT_STRENGTH
var lock_camera_for_capture := false

var _blink_start := Vector3.ZERO
var _blink_target := Vector3.ZERO
var _blink_velocity := Vector3.ZERO
var _jump_buffered := false
var _jump_buffer_timer := 0.0
var _snapshots: Array[Dictionary] = []
var _slow_ok := false
var _fallback_scale := 1.0
var _shot_boost_ok := false
var _camera_active := false
var _camera_engine_was := false
var _camera_saved_fov := 72.0
var _camera_saved_transform := Transform3D.IDENTITY

var _preview_root: Node3D = null
var _preview_key := ""
var _last_preview_aim := Vector3.ZERO
var _last_preview_ball := Vector3.ZERO
var _preview_invalid: MeshInstance3D = null

var _hud_layer: CanvasLayer = null
var _hud_fill: ColorRect = null
var _hud_label: Label = null
var _hud_sub: Label = null
var _hud_energy: Label = null
var _hud_bg: ColorRect = null
var _vignette: TextureRect = null

var _last_plan_time := -1.0


func setup(owner: CharacterBody3D) -> void:
	player = owner
	process_mode = Node.PROCESS_MODE_INHERIT
	set_process(true)
	set_physics_process(true)


func _ready() -> void:
	if player == null:
		var p := get_parent()
		if p is CharacterBody3D:
			player = p


func _exit_tree() -> void:
	cleanup()


# ============================================================
# API pública
# ============================================================
func begin_armed() -> void:
	if player == null or not is_instance_valid(player):
		return
	if state in [State.LIFT, State.BLINK, State.AIR_LOCK]:
		return
	_reset_visual_state()
	session_id += 1
	match_id = _current_match_id()
	state = State.ARMED
	ball = null
	ball_id = 0
	v_in = 0.0
	lift_elapsed = 0.0
	blink_elapsed = 0.0
	air_elapsed = 0.0
	_jump_buffered = false
	_jump_buffer_timer = 0.0
	plan = null
	aim_valid = false
	last_error = ""
	last_release_speed = 0.0
	_last_plan_time = -1.0


func begin_lift(b: Node, in_speed: float) -> bool:
	if player == null or not is_instance_valid(player) or not bool(player.get("alive")):
		return false
	if b == null or not is_instance_valid(b) or not b.has_method("sky_lift"):
		return false
	if int(b.get("state")) != BALL_FLYING:
		return false
	if int(b.get("team")) == int(player.get("team")):
		return false
	if bool(b.get("_clash_active")) or bool(b.get("_clash_pending")):
		return false
	if state == State.ARMED:
		if match_id != _current_match_id():
			begin_armed()
	elif state in [State.IDLE, State.CANCELLED, State.RELEASED]:
		begin_armed()
	else:
		return false
	ball = b
	ball_id = b.get_instance_id()
	v_in = maxf(in_speed, 0.0)
	lift_elapsed = 0.0
	blink_elapsed = 0.0
	air_elapsed = 0.0
	_jump_buffered = false
	_jump_buffer_timer = 0.0
	plan = null
	aim_valid = false
	last_error = ""
	var flat: Vector3 = b.linear_velocity
	flat.y = 0.0
	var drift := flat.normalized() if flat.length_squared() > 0.01 else Vector3(-1.0 if int(player.get("team")) == 0 else 1.0, 0.0, 0.0)
	b.call("sky_lift", player, session_id, v_in, LIFT_SPEED, SKY_GRAVITY, drift)
	state = State.LIFT
	FXScript.parry_crown(_host(), b.global_position, Vector3.UP, session_id)
	_announce("APARO! −1 ENERGIA · ESPAÇO PARA SUBIR", 0.75)
	_build_hud()
	_update_hud()
	return true


func request_jump() -> bool:
	if state != State.LIFT:
		return false
	if player == null or not is_instance_valid(player) or not bool(player.get("alive")):
		return false
	if lift_elapsed > JUMP_WINDOW_MAX:
		last_error = "jump_window"
		return false
	if lift_elapsed < JUMP_WINDOW_MIN:
		# Buffer curto: apertar um pouco antes da janela não perde o input.
		if lift_elapsed >= JUMP_WINDOW_MIN - JUMP_BUFFER_TIME:
			_jump_buffered = true
			_jump_buffer_timer = JUMP_BUFFER_TIME
			last_error = ""
		else:
			last_error = "jump_window"
		return false
	return _try_begin_blink()


func _try_begin_blink() -> bool:
	if state != State.LIFT:
		return false
	if player == null or not is_instance_valid(player) or not bool(player.get("alive")):
		return false
	if lift_elapsed < JUMP_WINDOW_MIN or lift_elapsed > JUMP_WINDOW_MAX:
		last_error = "jump_window"
		return false
	if not _ball_valid():
		cancel("ball_invalid")
		return false
	if not player.is_on_floor():
		last_error = "not_grounded"
		return false
	var predicted := _predict_ball(BLINK_TIME)
	var target_feet := predicted.y - HAND_OFFSET
	if target_feet < 0.2 or target_feet > MAX_FEET_HEIGHT:
		last_error = "unreachable"
		return false
	var start := player.global_position
	var hand_at_target := Vector3(start.x, target_feet + HAND_OFFSET, start.z)
	if hand_at_target.distance_to(predicted) > REACH:
		last_error = "unreachable"
		return false
	_blink_start = start
	_blink_target = Vector3(start.x, target_feet, start.z)
	var delta := _blink_target - _blink_start
	var speed := delta.length() / BLINK_TIME
	if speed > MAX_BLINK_SPEED:
		last_error = "unreachable"
		return false
	if not _path_clear_capsule(_blink_start, _blink_target):
		last_error = "blink_blocked"
		return false
	var meshes := _meshes()
	if meshes.is_empty():
		last_error = "no_mesh"
		return false
	_snapshots = SmearFX.capture_pose_snapshots(meshes, false)
	if _snapshots.is_empty():
		last_error = "no_snapshot"
		return false
	_blink_velocity = delta / BLINK_TIME
	blink_elapsed = 0.0
	_jump_buffered = false
	_jump_buffer_timer = 0.0
	state = State.BLINK
	var vis = player.get("visual")
	if vis is Node3D:
		(vis as Node3D).visible = false
	FXScript.vertical_departure(_host(), _blink_start, _blink_target, _snapshots, _base_color(), session_id)
	_announce("SALTO!", 0.45)
	return true


func request_strike() -> bool:
	if state != State.AIR_LOCK:
		last_error = "not_air_lock"
		return false
	if player == null or not is_instance_valid(player) or not bool(player.get("alive")):
		last_error = "player_invalid"
		return false
	if not _ball_valid():
		cancel("ball_invalid")
		return false
	if air_elapsed > AIR_LOCK_TIME + 0.001:
		last_error = "window_expired"
		return false
	var hand := player.global_position + Vector3(0.0, HAND_OFFSET, 0.0)
	if hand.distance_to(ball.global_position) > REACH:
		cancel("reach_lost")
		return false
	if not bool(ball.call("can_volley_by", player, ball)):
		last_error = "not_volleyable"
		return false
	var final_plan = SolverScript.solve(ball.global_position, aim_point, strike_speed())
	if final_plan == null or not _path_clear_plan(final_plan):
		aim_valid = false
		last_error = "invalid_aim"
		_announce("MIRA INVÁLIDA", 0.5)
		_update_preview()
		return false
	if not bool(ball.call("sky_release_volley", final_plan, player, session_id, VOLLEY_DAMAGE)):
		last_error = "release_failed"
		return false
	plan = final_plan
	last_release_speed = final_plan.speed
	state = State.RELEASED
	FXScript.release_crown(_host(), ball.global_position, final_plan.launch_velocity().normalized(), session_id)
	_release_slow_motion()
	_restore_camera()
	_clear_hud()
	_clear_preview()
	var g := _game()
	if g != null:
		if g.has_method("begin_sky_shot_boost"):
			_shot_boost_ok = bool(g.call("begin_sky_shot_boost", self, session_id, SHOT_TICKS))
		if g.has_method("on_volley_executed"):
			g.call("on_volley_executed", player, ball)
		if g.has_method("play_sfx"):
			g.call("play_sfx", "volley")
		_announce("SKY VOLLEY — 2×%.1f + %.0f = %.1f m/s" % [v_in, get_strength(), final_plan.speed], 0.9)
		var bus = player.call("_hud_bus") if player.has_method("_hud_bus") else null
		if bus != null:
			bus.call("volley_released", player, ball, VOLLEY_DAMAGE)
	player.set("_throw_phase", 2)
	player.set("_throw_timer", 0.16)
	player.set("throw_cd", 0.30)
	return true


func set_aim_point(p: Vector3) -> void:
	aim_point = Vector3(p.x, clampf(p.y, 0.6, 2.2), p.z)
	if state == State.AIR_LOCK:
		_recompute_plan()


func get_strength() -> float:
	if player != null and is_instance_valid(player):
		var override = player.get("sky_strength_override")
		if override != null and float(override) >= 0.0:
			return clampf(float(override), 0.0, 10.0)
		if player.has_method("stats_effective"):
			var v = player.call("stats_effective")
			if v is Vector4i:
				return float((v as Vector4i).x)
		if "sky_strength" in player:
			return float(player.get("sky_strength"))
	return sky_strength


func strike_speed() -> float:
	return 2.0 * v_in + get_strength()


func get_window_left() -> float:
	return maxf(0.0, AIR_LOCK_TIME - air_elapsed)


func is_active() -> bool:
	return state in [State.ARMED, State.LIFT, State.BLINK, State.AIR_LOCK]


func is_air_lock() -> bool:
	return state == State.AIR_LOCK


func is_camera_active() -> bool:
	return _camera_active


func is_lift() -> bool:
	return state == State.LIFT


func controls_movement() -> bool:
	return state == State.BLINK or state == State.AIR_LOCK


func suppresses_jump() -> bool:
	return state in [State.LIFT, State.BLINK, State.AIR_LOCK]


func get_state_name() -> String:
	return ["IDLE", "ARMED", "LIFT", "BLINK", "AIR_LOCK", "RELEASED", "CANCELLED"][clampi(state, 0, 6)]


func cancel(reason: String = "") -> void:
	if state == State.RELEASED:
		# O ataque já foi lançado: não cancela a bola, mas descarta a referência
		# para KO/troca não segurarem uma sessão viva.
		ball = null
		ball_id = 0
		last_error = reason
		return
	if state == State.IDLE or state == State.CANCELLED:
		return
	var b := ball
	if b != null and is_instance_valid(b) and bool(b.get("sky_prep_active")) and int(b.get("sky_prep_session")) == session_id:
		if b.has_method("sky_clear_prep"):
			b.call("sky_clear_prep")
	if state == State.BLINK or state == State.AIR_LOCK:
		var vis = player.get("visual") if player != null else null
		if vis is Node3D:
			(vis as Node3D).visible = true
		# O impulso de tracking/blink não pode vazar para a locomoção normal.
		if player != null and is_instance_valid(player):
			player.velocity = Vector3(0.0, minf(player.velocity.y, 0.0), 0.0)
	_release_slow_motion()
	if _shot_boost_ok:
		var g0 := _game()
		if g0 != null and g0.has_method("release_sky_shot_boost"):
			g0.call("release_sky_shot_boost", self, session_id)
		_shot_boost_ok = false
	_restore_camera()
	_clear_hud()
	_clear_preview()
	FXScript.clear_session(_host(), session_id)
	if b != null and is_instance_valid(b):
		last_error = reason
	ball = null
	ball_id = 0
	state = State.CANCELLED
	last_error = reason


func cleanup() -> void:
	if state in [State.LIFT, State.BLINK, State.AIR_LOCK]:
		cancel("cleanup")
	if state == State.ARMED:
		state = State.CANCELLED
	_release_slow_motion()
	if _shot_boost_ok:
		var g := _game()
		if g != null and g.has_method("release_sky_shot_boost"):
			g.call("release_sky_shot_boost", self, session_id)
		_shot_boost_ok = false
	_restore_camera()
	_clear_hud()
	_clear_preview()
	FXScript.clear_session(_host(), session_id)
	ball = null
	ball_id = 0
	state = State.IDLE
	match_id = 0


func on_ball_interfered(b: Node, reason: String = "interfered") -> void:
	if b == ball:
		cancel(reason)


# ============================================================
# Ciclo
# ============================================================
func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if state == State.ARMED:
		if float(player.get("parry_timer")) <= 0.0:
			cancel("parry_whiff")
		return
	if state == State.LIFT:
		if not bool(player.get("alive")) or not _game_playing():
			cancel("player_inactive")
			return
		if not _ball_valid():
			cancel("ball_invalid")
			return
		lift_elapsed += delta
		if _jump_buffered:
			_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
			if lift_elapsed >= JUMP_WINDOW_MIN:
				if _try_begin_blink():
					return
				if str(last_error) != "not_grounded":
					_jump_buffered = false
			if _jump_buffer_timer <= 0.0:
				_jump_buffered = false
		if lift_elapsed > JUMP_WINDOW_MAX:
			cancel("jump_window_expired")
			return
		_update_hud()
		return
	if state == State.BLINK:
		_step_blink(delta)
		return
	if state == State.AIR_LOCK:
		_step_air_lock(delta)
		return


func _step_blink(delta: float) -> void:
	if player == null or not is_instance_valid(player) or not bool(player.get("alive")):
		cancel("player_inactive")
		return
	if not _ball_valid():
		cancel("ball_invalid")
		return
	blink_elapsed += delta
	player.velocity = _blink_velocity
	player.move_and_slide()
	if _hud_label != null:
		_hud_label.text = "SALTO - blink vertical 0,15 s"
	if _hud_fill != null:
		_hud_fill.visible = false
	if blink_elapsed < BLINK_TIME:
		return
	var vis = player.get("visual")
	if vis is Node3D:
		(vis as Node3D).visible = true
	var hand := player.global_position + Vector3(0.0, HAND_OFFSET, 0.0)
	if hand.distance_to(ball.global_position) > REACH:
		cancel("reach_lost")
		return
	player.velocity = Vector3.ZERO
	state = State.AIR_LOCK
	air_elapsed = 0.0
	FXScript.vertical_arrival(_host(), player.global_position, _meshes(), session_id)
	_begin_camera()
	if not _acquire_slow_motion():
		cancel("time_unavailable")
		return
	_build_hud()
	_recompute_plan()
	_show_vignette()
	_announce("AIR LOCK — MIRE E LMB", 0.9)
	set_process(true)


func _step_air_lock(delta: float) -> void:
	if player == null or not is_instance_valid(player) or not bool(player.get("alive")):
		cancel("player_inactive")
		return
	if not _ball_valid():
		cancel("ball_invalid")
		return
	var g := _game()
	if g == null or (g.has_method("is_clash_clock_running") and not bool(g.call("is_clash_clock_running"))):
		return
	var ts := maxf(Engine.time_scale, 0.0001)
	air_elapsed += delta / ts
	var desired_feet: float = float(ball.global_position.y) - HAND_OFFSET
	var dy := desired_feet - player.global_position.y
	var vy := clampf(dy * 16.0, -30.0, 30.0)
	var flat := Vector3.ZERO
	if bool(player.get("is_human")):
		flat = player.call("_human_input_dir") * 4.0
	var to_ball := Vector3(ball.global_position.x - player.global_position.x, 0.0, ball.global_position.z - player.global_position.z)
	if to_ball.length() > 0.85:
		flat += to_ball.normalized() * minf((to_ball.length() - 0.85) * 8.0, 6.0)
	player.velocity = Vector3(flat.x, vy, flat.z)
	player.move_and_slide()
	var hand := player.global_position + Vector3(0.0, HAND_OFFSET, 0.0)
	if hand.distance_to(ball.global_position) > REACH:
		cancel("reach_lost")
		return
	var vis = player.get("visual")
	if vis is Node3D:
		var vis3 := vis as Node3D
		var look := Vector3(aim_point.x - player.global_position.x, 0.0, aim_point.z - player.global_position.z)
		if look.length_squared() > 0.0001:
			var target_yaw := atan2(look.x, look.z)
			vis3.rotation.y = lerp_angle(vis3.rotation.y, target_yaw, clampf(delta * 12.0, 0.0, 1.0))
	player.call("_animate", delta, Vector2(player.velocity.x, player.velocity.z).length())
	_maybe_recompute_plan()
	_update_hud()
	if air_elapsed >= AIR_LOCK_TIME:
		cancel("window_timeout")


# ============================================================
# Mira / solver / prévia
# ============================================================
func _maybe_recompute_plan() -> void:
	if plan != null and _last_plan_time >= 0.0:
		if air_elapsed - _last_plan_time < 0.03 and aim_point.distance_to(_last_preview_aim) < 0.06 and ball.global_position.distance_to(_last_preview_ball) < 0.08:
			return
	_recompute_plan()


func _recompute_plan() -> void:
	if state != State.AIR_LOCK or not _ball_valid():
		plan = null
		aim_valid = false
		_clear_preview()
		return
	plan = SolverScript.solve(ball.global_position, aim_point, strike_speed())
	if plan == null:
		aim_valid = false
		last_error = "no_solution"
	else:
		aim_valid = _path_clear_plan(plan)
		last_error = "" if aim_valid else "obstacle"
	_last_plan_time = air_elapsed
	_update_preview()


func _path_clear_plan(p) -> bool:
	if p == null:
		return false
	var ignore := _intended_target_rids()
	var g := _game()
	if g != null and player != null:
		# Aliados do arremessador não são obstáculo: a bola não os atinge.
		for mate in g.inner_team[int(player.get("team"))]:
			if is_instance_valid(mate) and mate is CollisionObject3D:
				ignore.append((mate as CollisionObject3D).get_rid())
	var b: Vector3 = p.bounce_pos + Vector3(0.0, 0.04, 0.0)
	return _path_clear_point(p.origin, b, ignore, 1 | 2 | 4) \
		and _path_clear_point(b, p.target, ignore, 1 | 2 | 4)


func _intended_target_rids() -> Array[RID]:
	var out: Array[RID] = []
	var best := _aimed_enemy()
	if best is CollisionObject3D:
		out.append((best as CollisionObject3D).get_rid())
	return out


func _aimed_enemy() -> Node:
	var g := _game()
	if g == null or player == null:
		return null
	var enemy_team := 1 - int(player.get("team"))
	var best = null
	var best_d := 1.6
	for e in g.inner_team[enemy_team]:
		if not is_instance_valid(e) or not bool(e.get("alive")):
			continue
		var d: float = e.global_position.distance_to(aim_point)
		if d < best_d:
			best_d = d
			best = e
	return best


func _path_clear_point(a: Vector3, b: Vector3, ignore_rids: Array[RID] = [], mask: int = 1 | 2 | 8) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var world := player.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var q := PhysicsRayQueryParameters3D.new()
	q.from = a
	q.to = b
	q.collision_mask = mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	q.hit_from_inside = false
	var exclude: Array[RID] = [player.get_rid()]
	if ball != null and is_instance_valid(ball) and ball is CollisionObject3D:
		exclude.append((ball as CollisionObject3D).get_rid())
	for r in ignore_rids:
		exclude.append(r)
	q.exclude = exclude
	var hit: Dictionary = world.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var pos: Vector3 = hit.get("position", a)
	return a.distance_to(pos) >= a.distance_to(b) - 0.12


func _path_clear_capsule(a: Vector3, b: Vector3) -> bool:
	var r := BLINK_CLEAR_RADIUS
	var offsets: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(r, 0.0, 0.0), Vector3(-r, 0.0, 0.0),
		Vector3(0.0, 0.0, r), Vector3(0.0, 0.0, -r),
		Vector3(r * 0.7071, 0.0, r * 0.7071),
		Vector3(-r * 0.7071, 0.0, r * 0.7071),
		Vector3(r * 0.7071, 0.0, -r * 0.7071),
		Vector3(-r * 0.7071, 0.0, -r * 0.7071),
	]
	for off in offsets:
		if not _path_clear_point(a + off + Vector3(0.0, 0.9, 0.0), b + off + Vector3(0.0, 0.9, 0.0), [], 1):
			return false
	return true


func _predict_ball(t: float) -> Vector3:
	if ball == null or not is_instance_valid(ball):
		return player.global_position
	var p: Vector3 = ball.global_position + ball.linear_velocity * t
	p.y -= 0.5 * SKY_GRAVITY * t * t
	return p


func _update_preview() -> void:
	if state != State.AIR_LOCK:
		return
	if plan == null or not aim_valid:
		_clear_preview()
		_build_invalid_reticle()
		return
	var aimed := _aimed_enemy()
	var reticle_pos: Vector3 = aimed.global_position if aimed != null else Vector3.ZERO
	var key := "%.3f:%.3f:%.3f:%.3f:%.3f:%.3f:%.2f:%.2f:%.2f" % [
		plan.bounce_pos.x, plan.bounce_pos.y, plan.bounce_pos.z,
		plan.target.x, plan.target.y, plan.target.z,
		reticle_pos.x, reticle_pos.y, reticle_pos.z
	]
	if key == _preview_key and _preview_root != null and is_instance_valid(_preview_root):
		return
	_preview_key = key
	_last_preview_aim = aim_point
	_last_preview_ball = ball.global_position
	_clear_preview()
	var root := Node3D.new()
	root.name = "SkyAimPreview"
	_host().add_child(root)
	_preview_root = root
	var pre_points: Array[Vector3] = []
	var post_points: Array[Vector3] = []
	var steps_pre := 28
	var steps_post := 24
	for i in range(steps_pre + 1):
		var t: float = float(plan.t1) * float(i) / float(steps_pre)
		pre_points.append(plan.sample(t)["pos"])
	for i in range(steps_post + 1):
		var t: float = float(plan.t1) + float(plan.t2) * float(i) / float(steps_post)
		post_points.append(plan.sample(t)["pos"])
	var yellow := Color("#ffe066")
	var ivory := Color("#fff5dc")
	_add_ribbon(root, pre_points, yellow, 0.032, true)
	_add_ribbon(root, post_points, ivory, 0.030, true)
	_add_ring_node(root, plan.bounce_pos, yellow, 0.53, 0.035)
	_add_ring_node(root, plan.bounce_pos, yellow, 0.86, 0.018)
	_add_cross_node(root, plan.target, yellow, 0.34)
	if aimed != null:
		_add_reticle_node(root, aimed.global_position + Vector3(0.0, 1.0, 0.0), yellow, 0.62)
	var label := Label3D.new()
	label.text = "QUIQUE"
	label.font_size = 30
	label.outline_size = 8
	label.modulate = yellow
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.006
	label.position = plan.bounce_pos + Vector3(0.0, 0.62, 0.0)
	root.add_child(label)


func _build_invalid_reticle() -> void:
	if _preview_invalid != null and is_instance_valid(_preview_invalid):
		return
	var mi := MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := aim_point
	var r := 0.34
	var col := Color(1.0, 0.32, 0.24, 0.9)
	for i in range(4):
		var ang := PI * 0.25 + PI * 0.5 * float(i)
		var d := Vector3(cos(ang), 0.0, sin(ang))
		var s := Vector3(-d.z, 0.0, d.x) * 0.035
		var a := c + d * (r * 0.45)
		var b := c + d * r
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(a - s)
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(a + s)
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(b)
	mesh.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_host().add_child(mi)
	_preview_invalid = mi


func _clear_preview() -> void:
	if _preview_root != null and is_instance_valid(_preview_root):
		_preview_root.queue_free()
	_preview_root = null
	_preview_key = ""
	if _preview_invalid != null and is_instance_valid(_preview_invalid):
		_preview_invalid.queue_free()
	_preview_invalid = null


func _add_ribbon(root: Node3D, pts: Array[Vector3], color: Color, width: float, dashed: bool) -> void:
	if pts.size() < 2:
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var side_prev := Vector3(width, 0.0, 0.0)
	var added := false
	for i in range(pts.size() - 1):
		if dashed and i % 2 == 1:
			continue
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var d := p1 - p0
		var flat := Vector3(d.x, 0.0, d.z)
		var side := side_prev
		if flat.length_squared() > 0.0001:
			side = Vector3(-flat.z, 0.0, flat.x).normalized() * width
			side_prev = side
		if side.length_squared() < 0.0001:
			side = Vector3(width, 0.0, 0.0)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p0 - side)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p0 + side)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p1 + side)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p0 - side)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p1 + side)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p1 - side)
		added = true
	if not added:
		return
	mesh.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _add_ring_node(root: Node3D, pos: Vector3, color: Color, radius: float, width: float) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 48
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var r0 := radius
		var r1 := radius + width
		var p0 := pos + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
		var p1 := pos + Vector3(cos(a0) * r1, 0.0, sin(a0) * r1)
		var p2 := pos + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)
		var p3 := pos + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p0)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p1)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p2)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p0)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p2)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(p3)
	mesh.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _add_cross_node(root: Node3D, pos: Vector3, color: Color, size: float) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4):
		var ang := PI * 0.5 * float(i)
		var d := Vector3(cos(ang), 0.0, sin(ang))
		var s := Vector3(-d.z, 0.0, d.x) * 0.025
		var a := pos + d * (size * 0.55)
		var b := pos + d * size
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(a - s)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(a + s)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(b)
	mesh.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _mesh_tri(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(a)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(b)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(c)


## Retículo billboard no adversário mirado (4 cantos + ponto central).
func _add_reticle_node(root: Node3D, pos: Vector3, color: Color, size: float) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var t := 0.022
	for i in range(4):
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sy := -1.0 if i < 2 else 1.0
		var corner := Vector3(sx * size, sy * size, 0.0)
		var h_end := corner + Vector3(-sx * size * 0.46, 0.0, 0.0)
		var v_end := corner + Vector3(0.0, -sy * size * 0.46, 0.0)
		var nh := Vector3(0.0, t, 0.0)
		var nv := Vector3(t, 0.0, 0.0)
		_mesh_tri(mesh, corner + nh, h_end + nh, h_end - nh, color)
		_mesh_tri(mesh, corner + nh, h_end - nh, corner - nh, color)
		_mesh_tri(mesh, corner + nv, v_end + nv, v_end - nv, color)
		_mesh_tri(mesh, corner + nv, v_end - nv, corner - nv, color)
	var dot := 0.045
	var dc := Vector3.ZERO
	_mesh_tri(mesh, dc + Vector3(-dot, 0.0, 0.0), dc + Vector3(dot, 0.0, 0.0), dc + Vector3(0.0, dot, 0.0), color)
	_mesh_tri(mesh, dc + Vector3(-dot, 0.0, 0.0), dc + Vector3(0.0, -dot, 0.0), dc + Vector3(dot, 0.0, 0.0), color)
	mesh.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = pos


# ============================================================
# Tempo, câmera e HUD
# ============================================================
func _acquire_slow_motion() -> bool:
	var g := _game()
	if g != null and g.has_method("acquire_slow_motion"):
		_slow_ok = bool(g.call("acquire_slow_motion", self, SLOW_SCALE, SLOW_TICKS))
		return _slow_ok
	_fallback_scale = Engine.time_scale
	Engine.time_scale = SLOW_SCALE
	_slow_ok = true
	return true


func _release_slow_motion() -> void:
	if not _slow_ok:
		return
	var g := _game()
	if g != null and g.has_method("release_slow_motion"):
		g.call("release_slow_motion", self)
	else:
		Engine.time_scale = _fallback_scale
	_slow_ok = false


func _begin_camera() -> void:
	if lock_camera_for_capture:
		return
	if not _is_human():
		return
	var g := _game()
	if g == null:
		return
	var cam = g.get("camera")
	if not (cam is Camera3D) or not is_instance_valid(cam):
		return
	_camera_saved_fov = (cam as Camera3D).fov
	_camera_saved_transform = (cam as Camera3D).global_transform
	_camera_engine_was = false
	var engine = g.get("camera_engine")
	if engine != null and is_instance_valid(engine) and engine.has_method("is_enabled"):
		_camera_engine_was = bool(engine.call("is_enabled"))
		if _camera_engine_was:
			engine.call("set_enabled", false)
	_camera_active = true
	set_process(true)


func _update_camera(real_delta: float) -> void:
	if not _camera_active:
		return
	var g := _game()
	if g == null:
		return
	var cam = g.get("camera")
	if not (cam is Camera3D) or not is_instance_valid(cam):
		return
	if ball == null or not is_instance_valid(ball):
		return
	var p := player.global_position + Vector3(0.0, 1.2, 0.0)
	var b: Vector3 = ball.global_position
	var t := aim_point
	if t.length_squared() < 0.001:
		t = p
	var center := (p + b + t) / 3.0
	var span := maxf(p.distance_to(b), maxf(b.distance_to(t), p.distance_to(t)))
	var dir := t - p
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = Vector3(-1.0 if int(player.get("team")) == 0 else 1.0, 0.0, 0.0)
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var cam3 := cam as Camera3D
	if (cam3.global_position - center).dot(side) < 0.0:
		side = -side
	var dist := clampf(8.0 + span * 1.15, 10.0, 23.0)
	var height := clampf(2.8 + span * 0.35, 4.0, 10.0)
	var desired := center + side * dist + Vector3.UP * height - dir * 2.0
	desired.x = clampf(desired.x, -21.0, 21.0)
	desired.z = clampf(desired.z, -12.0, 12.0)
	desired.y = maxf(desired.y, 1.4)
	var k := 1.0 - exp(-7.0 * maxf(real_delta, 0.001))
	cam3.global_position = cam3.global_position.lerp(desired, k)
	cam3.look_at(center + Vector3(0.0, 0.25, 0.0), Vector3.UP)
	cam3.fov = lerpf(cam3.fov, 66.0, k)


func _restore_camera() -> void:
	if not _camera_active:
		return
	_camera_active = false
	var g := _game()
	if g == null:
		return
	var cam = g.get("camera")
	if cam is Camera3D and is_instance_valid(cam):
		(cam as Camera3D).fov = _camera_saved_fov
		if not _camera_engine_was:
			# Sem engine ativa, a câmera foi movida por nós: devolve a pose original.
			(cam as Camera3D).global_transform = _camera_saved_transform
	var engine = g.get("camera_engine")
	if engine != null and is_instance_valid(engine):
		if _camera_engine_was and engine.has_method("set_enabled"):
			engine.call("set_enabled", true)
			if engine.has_method("snap"):
				engine.call("snap")


func _process(delta: float) -> void:
	if state == State.AIR_LOCK:
		_update_camera(delta / maxf(Engine.time_scale, 0.0001))
		_update_hud()


func _build_hud() -> void:
	if not _is_human():
		return
	if _hud_layer != null and is_instance_valid(_hud_layer):
		return
	var g := _game()
	if g == null:
		return
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "SkyCounterHUD"
	_hud_layer.layer = 45
	g.add_child(_hud_layer)
	var root := Control.new()
	root.name = "SkyCounterRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_layer.add_child(root)
	# Vinheta discreta de Air Lock (não cobre o alvo nem captura mouse).
	var grad := Gradient.new()
	grad.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	grad.set_color(1, Color(0.01, 0.02, 0.03, 0.55))
	grad.add_point(0.55, Color(0.01, 0.02, 0.03, 0.07))
	var vtex := GradientTexture2D.new()
	vtex.gradient = grad
	vtex.width = 256
	vtex.height = 256
	vtex.fill = GradientTexture2D.FILL_RADIAL
	vtex.fill_from = Vector2(0.5, 0.5)
	vtex.fill_to = Vector2(0.5, 0.0)
	_vignette = TextureRect.new()
	_vignette.texture = vtex
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.modulate.a = 0.0
	root.add_child(_vignette)
	root.move_child(_vignette, 0)
	_hud_bg = ColorRect.new()
	_hud_bg.color = Color(0.03, 0.05, 0.06, 0.82)
	_hud_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_bg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hud_bg.offset_left = -232.0
	_hud_bg.offset_right = 232.0
	_hud_bg.offset_top = -96.0
	_hud_bg.offset_bottom = -66.0
	root.add_child(_hud_bg)
	_hud_fill = ColorRect.new()
	_hud_fill.color = Color("#ffe066")
	_hud_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_fill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hud_fill.offset_left = -230.0
	_hud_fill.offset_right = 230.0
	_hud_fill.offset_top = -94.0
	_hud_fill.offset_bottom = -80.0
	root.add_child(_hud_fill)
	_hud_label = Label.new()
	_hud_label.text = "AIR LOCK 1.50 s"
	_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_label.add_theme_font_size_override("font_size", 20)
	_hud_label.add_theme_color_override("font_color", Color("#fff4df"))
	_hud_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.95))
	_hud_label.add_theme_constant_override("shadow_offset_x", 2)
	_hud_label.add_theme_constant_override("shadow_offset_y", 2)
	_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hud_label.offset_left = -232.0
	_hud_label.offset_right = 232.0
	_hud_label.offset_top = -130.0
	_hud_label.offset_bottom = -100.0
	root.add_child(_hud_label)
	_hud_energy = Label.new()
	_hud_energy.text = "−1 ENERGIA"
	_hud_energy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_energy.add_theme_font_size_override("font_size", 14)
	_hud_energy.add_theme_color_override("font_color", Color("#ffcf8a"))
	_hud_energy.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.95))
	_hud_energy.add_theme_constant_override("shadow_offset_x", 2)
	_hud_energy.add_theme_constant_override("shadow_offset_y", 2)
	_hud_energy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_energy.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hud_energy.offset_left = -232.0
	_hud_energy.offset_right = 232.0
	_hud_energy.offset_top = -162.0
	_hud_energy.offset_bottom = -142.0
	root.add_child(_hud_energy)
	_hud_sub = Label.new()
	_hud_sub.text = "LMB — VOLEIO   ·   ESPAÇO NÃO"
	_hud_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_sub.add_theme_font_size_override("font_size", 13)
	_hud_sub.add_theme_color_override("font_color", Color("#c8d4dc"))
	_hud_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hud_sub.offset_left = -232.0
	_hud_sub.offset_right = 232.0
	_hud_sub.offset_top = -62.0
	_hud_sub.offset_bottom = -46.0
	root.add_child(_hud_sub)


func _show_vignette() -> void:
	if _vignette == null or not is_instance_valid(_vignette) or _hud_layer == null:
		return
	var vtw := _hud_layer.create_tween()
	vtw.tween_property(_vignette, "modulate:a", 1.0, 0.18)


func _update_hud() -> void:
	if _hud_layer == null or not is_instance_valid(_hud_layer):
		return
	if _hud_fill != null:
		_hud_fill.visible = true
	if state == State.LIFT:
		if _hud_label != null:
			_hud_label.text = "APARO OK — ESPAÇO (0.24–0.94 s)"
			_hud_label.add_theme_color_override("font_color", Color("#fff4df"))
		if _hud_energy != null:
			_hud_energy.text = "−1 ENERGIA · ESPECIAL %d/%d" % [_special_points(), _special_max()]
		if _hud_sub != null:
			_hud_sub.text = "F — APARO   ·   ESPAÇO — SUBIR"
		if _hud_fill != null:
			_hud_fill.color = Color("#ffe066")
			_hud_fill.offset_right = _hud_fill.offset_left + 460.0 * clampf((lift_elapsed - JUMP_WINDOW_MIN) / (JUMP_WINDOW_MAX - JUMP_WINDOW_MIN), 0.0, 1.0)
		return
	if state != State.AIR_LOCK:
		return
	var left := get_window_left()
	if _hud_label != null:
		_hud_label.text = "AIR LOCK  %.2f s" % left
		_hud_label.add_theme_color_override("font_color", Color("#ffe066") if left > 0.35 else Color("#ff8a3d"))
	if _hud_energy != null:
		_hud_energy.text = "ESPECIAL %d/%d" % [_special_points(), _special_max()]
	if _hud_sub != null:
		if not aim_valid:
			var why := "SEM SOLUÇÃO" if str(last_error) == "no_solution" else ("OBSTÁCULO" if str(last_error) == "obstacle" else "MIRA INVÁLIDA")
			_hud_sub.text = "MIRA INVÁLIDA — %s" % why
		else:
			_hud_sub.text = "LMB — VOLEIO   ·   ESPAÇO BLOQUEADO"
	if _hud_fill != null:
		_hud_fill.color = Color("#ffe066") if left > 0.35 else Color("#ff8a3d")
		_hud_fill.offset_right = _hud_fill.offset_left + 460.0 * clampf(left / AIR_LOCK_TIME, 0.0, 1.0)


func _clear_hud() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.visible = false
		_hud_layer.queue_free()
	_hud_layer = null
	_hud_bg = null
	_hud_fill = null
	_hud_label = null
	_hud_sub = null
	_hud_energy = null
	_vignette = null


# ============================================================
# Utilidades
# ============================================================
func _reset_visual_state() -> void:
	_release_slow_motion()
	_restore_camera()
	_clear_hud()
	_clear_preview()
	if player != null and is_instance_valid(player):
		var vis = player.get("visual")
		if vis is Node3D:
			(vis as Node3D).visible = true


func _ball_valid() -> bool:
	if ball == null or not is_instance_valid(ball):
		return false
	if ball.get_instance_id() != ball_id:
		return false
	if match_id != _current_match_id():
		return false
	if not bool(ball.get("sky_prep_active")):
		return false
	if int(ball.get("sky_prep_session")) != session_id:
		return false
	if int(ball.get("state")) != BALL_FLYING:
		return false
	if bool(ball.get("_clash_active")) or bool(ball.get("_clash_pending")):
		return false
	return true


func _ball_is_valid() -> bool:
	return _ball_valid()


func _game() -> Node:
	if player == null or not is_instance_valid(player):
		return null
	return player.get("game")


func _current_match_id() -> int:
	var g := _game()
	if g == null or not is_instance_valid(g):
		return 0
	var raw = g.get("_match_id")
	return int(raw) if raw != null else 0


func _game_playing() -> bool:
	var g := _game()
	return g != null and g.has_method("is_playing") and bool(g.call("is_playing"))


func _host() -> Node:
	return _game()


func _is_human() -> bool:
	return player != null and is_instance_valid(player) and bool(player.get("is_human"))


func _meshes() -> Array:
	if player == null or not is_instance_valid(player):
		return []
	var mm = player.get("_mummy_meshes")
	if mm is Array and not mm.is_empty():
		var out: Array = []
		for m in mm:
			if m is MeshInstance3D and is_instance_valid(m):
				out.append(m)
		if not out.is_empty():
			return out
	var block = player.get("block_mesh")
	if block is MeshInstance3D and is_instance_valid(block):
		return [block]
	return []


func _base_color() -> Color:
	if player == null:
		return Color("#62c4b5")
	var mm = player.get("_mummy_meshes")
	if mm is Array and not mm.is_empty():
		return Color("#ef9a78")
	var block = player.get("block_mesh")
	if block is MeshInstance3D and block.material_override is StandardMaterial3D:
		return (block.material_override as StandardMaterial3D).albedo_color
	return Color("#62c4b5")


func _special_points() -> int:
	if player == null or not is_instance_valid(player):
		return 0
	return int(player.get("special_points"))


func _special_max() -> int:
	if player == null or not is_instance_valid(player):
		return 4
	var direct = player.get("SPECIAL_MAX")
	if direct != null:
		return int(direct)
	var alt = player.get("special_max")
	if alt != null:
		return int(alt)
	return 4


func _announce(text: String, seconds: float) -> void:
	var g := _game()
	if g != null and g.has_method("_announce"):
		g.call("_announce", text, seconds)
