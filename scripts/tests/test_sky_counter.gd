extends SceneTree

## Suíte física do SKY COUNTER.
## Cobre: aparo (custo/janela/whiff/cooldown), |v_in| imutável, fórmula
## 2×|v_in|+STR, blink 0,15 s, Air Lock 1,5 s reais, pausa/hitstop, timeout,
## mira inválida, alcance, quique autorizado, segundo piso, KO após disparo,
## captura concorrente, três alvos e os dois lados.
##
## Uso: godot --headless --path <game> --script res://scripts/tests/test_sky_counter.gd

const MAIN_SCENE := "res://main.tscn"
const BALL_FLYING := 1
const BALL_GROUND := 0
const PROF_PARRY := 3
const PROF_VOLLEY := 4

var main = null
var results: Array = []
var failures: Array = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed = load(MAIN_SCENE)
	if packed == null:
		print("SKY_RESULT all_ok=false boot_load_failed")
		quit(1)
		return
	main = packed.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	main.start_match()
	await physics_frame
	await physics_frame
	if main.human == null or main.human.get("sky_counter") == null:
		print("SKY_RESULT all_ok=false sky_counter_null")
		quit(1)
		return

	await _scenario_parry_cost_and_lift()
	await _scenario_jump_buffer()
	await _scenario_whiff_and_cooldown()
	await _scenario_formula_and_strength()
	await _scenario_timing_timeout()
	await _scenario_pause_hitstop_and_invalid_aim()
	await _scenario_capture_interference()
	await _scenario_clash_and_reset()
	await _scenario_end_of_window()
	await _scenario_reach_loss()
	await _scenario_ko_during()
	await _scenario_obstacle()
	await _scenario_moving_target()
	await _scenario_three_targets_and_both_sides()
	await _scenario_second_floor_rule()
	await _scenario_first_second_bounce_and_ko()
	await _scenario_frame_rate_timing()
	await _scenario_camera_restore()

	var ok := failures.is_empty()
	print("SKY_RESULT all_ok=%s checks=%d failures=%s" % [str(ok), results.size(), str(failures)])
	main.force_release_sky_time()
	quit(0 if ok else 1)


# ============================================================
# Helpers
# ============================================================
func _check(name: String, cond: bool, data: Dictionary = {}) -> void:
	results.append(name)
	if not cond:
		failures.append(name)
	var extra := ""
	if not data.is_empty():
		extra = " " + JSON.stringify(data)
	print("SKY_CHECK %s=%s%s" % [name, str(cond), extra])


func _wait_until(cond: Callable, max_frames: int = 400) -> bool:
	for _i in range(max_frames):
		await physics_frame
		if bool(cond.call()):
			return true
	return false


func _prepare(parrier: Node, target: Node, speed: float, strength_override: float = 10.0) -> void:
	main._end_hitstop()
	main.force_release_sky_time()
	main._lock_aim = true
	for p in main.players:
		if not is_instance_valid(p):
			continue
		var home: Vector3 = p.get("_spawn_pos") if p.get("_spawn_pos") != null else Vector3.ZERO
		p.reset_for_match(home)
		p.set_physics_process(false)
		p.collision_layer = 0
		p.collision_mask = 0
		p.global_position = Vector3(0.0, 0.03, -11.5)
		p.sky_strength_override = -1.0
		p.set("is_human", p == parrier)
		p.set("_ai_jump_want", false)
	for b in main.balls:
		if not is_instance_valid(b):
			continue
		b.reset_to_spawn()
		b.collision_layer = 0
		b.collision_mask = 0
		b.global_position = Vector3(0.0, 6.0, -11.5)
		b.freeze = true
	var x := 4.0 if int(parrier.get("team")) == 0 else -4.0
	parrier.global_position = Vector3(x, 0.03, 0.0)
	parrier.velocity = Vector3.ZERO
	parrier.set_physics_process(true)
	parrier.collision_layer = 2
	parrier.collision_mask = 1 | 2 | 8
	parrier.special_points = 3
	parrier.parry_cd = 0.0
	parrier.parry_timer = 0.0
	parrier.catch_cd = 999.0
	parrier.catch_timer = 0.0
	parrier.hp = 100.0
	parrier.alive = true
	parrier.has_ball = false
	parrier.held_ball = null
	parrier.sky_strength_override = strength_override
	var tx := 4.0 if int(target.get("team")) == 0 else -4.0
	target.global_position = Vector3(tx, 0.03, 0.0)
	target.velocity = Vector3.ZERO
	target.set_physics_process(false)
	target.collision_layer = 2
	target.collision_mask = 1 | 2 | 8
	target.hp = 100.0
	target.alive = true
	target.special_points = 0
	target.parry_cd = 999.0
	target.catch_cd = 999.0
	target.parry_timer = 0.0
	target.catch_timer = 0.0
	await _wait_frames(4)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _make_incoming_ball(ball: Node, parrier: Node, speed: float) -> void:
	var side := 1.0 if int(parrier.get("team")) == 0 else -1.0
	var pos: Vector3 = parrier.global_position + Vector3(-1.0 * side, 1.2, 0.0)
	ball.reset_to_spawn()
	ball.freeze = false
	ball.state = BALL_FLYING
	ball.team = 1 - int(parrier.get("team"))
	ball.thrown_by = null
	ball.is_pass = false
	ball.pass_target = null
	ball.damage = 20.0
	ball.attack_profile = 0
	ball.pickable = false
	ball.ricochet_count = 0
	ball.curve_accel = Vector3.ZERO
	ball.linear_damp = 0.0
	ball.collision_layer = 4
	ball.collision_mask = 1 | 4
	ball.global_position = pos
	ball.linear_velocity = Vector3(speed * side, 0.0, 0.0)
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	ball.can_sleep = false
	ball._life = 0.0
	ball._last_pos = pos
	ball._frame_velocity = ball.linear_velocity
	ball._hit_history.clear()
	ball.sky_prep_active = false
	ball.sky_prep_session = 0
	ball.sky_first_bounce_pos = Vector3.ZERO


func _start_lift(parrier: Node, speed: float, strength_override: float = 10.0) -> Dictionary:
	var ball = main.balls[0]
	var target = main.inner_team[1 - int(parrier.get("team"))][0]
	await _prepare(parrier, target, speed, strength_override)
	_make_incoming_ball(ball, parrier, speed)
	parrier.aim_target = target.global_position + Vector3(0.0, 1.0, 0.0)
	main.aim_point = target.global_position
	var opened: bool = bool(parrier.request_parry())
	ball.linear_damp = 0.25
	parrier.execute_parry(ball)
	var got := await _wait_until(func() -> bool: return int(parrier.sky_counter.state) == 2, 30)
	return {
		"opened": opened,
		"lifted": got,
		"ball": ball,
		"parrier": parrier,
		"target": target,
		"v_in": float(parrier.sky_counter.v_in),
		"session": int(parrier.sky_counter.session_id),
	}


func _jump_and_lock(parrier: Node) -> Dictionary:
	var sky = parrier.sky_counter
	var jumped := false
	var attempt_state := -1
	var attempt_error := ""
	var on_floor := false
	var lift_at := 0.0
	var jump_frame := 0
	for _i in range(160):
		await physics_frame
		if float(sky.lift_elapsed) >= 0.43:
			lift_at = float(sky.lift_elapsed)
			on_floor = bool(parrier.is_on_floor())
			jump_frame = Engine.get_physics_frames()
			jumped = bool(parrier.request_sky_jump())
			attempt_state = int(sky.state)
			attempt_error = str(sky.last_error)
			break
	var locked := await _wait_until(func() -> bool: return int(sky.state) == 4, 240)
	var lock_frame := Engine.get_physics_frames()
	return {"jumped": jumped, "locked": locked, "state": int(sky.state), "error": attempt_error, "final_error": str(sky.last_error), "on_floor": on_floor, "lift_at": lift_at, "attempt_state": attempt_state, "jump_frame": jump_frame, "lock_frame": lock_frame}


func _strike(parrier: Node, aim: Vector3) -> bool:
	parrier.sky_counter.set_aim_point(aim)
	await physics_frame
	return bool(parrier.request_sky_strike())


# ============================================================
# T01 — custo, janela, whiff, cooldown, mesma bola, uma sessão
# ============================================================
func _scenario_parry_cost_and_lift() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var sp_before := 3
	_check("T01_request_opened", bool(setup["opened"]))
	_check("T01_lift_started", bool(setup["lifted"]))
	_check("T01_one_charge_spent", int(h.special_points) == sp_before - 1, {"special": int(h.special_points)})
	_check("T01_match_id", int(h.sky_counter.match_id) == int(main._match_id), {"match": int(h.sky_counter.match_id), "game": int(main._match_id)})
	_check("T01_same_ball", ball.get_instance_id() == main.balls[0].get_instance_id())
	_check("T01_no_possession", not bool(h.has_ball))
	_check("T01_ball_prep_active", bool(ball.sky_prep_active) and int(ball.sky_prep_session) == int(setup["session"]))
	_check("T01_ball_rising", float(ball.linear_velocity.y) > 8.0, {"vy": float(ball.linear_velocity.y)})
	var sid := int(setup["session"])
	var v_before := float(setup["v_in"])
	h.execute_parry(ball)
	await physics_frame
	_check("T01_no_second_session", int(h.sky_counter.session_id) == sid and absf(float(h.sky_counter.v_in) - v_before) < 0.001)
	var sp_second := int(h.special_points)
	h.parry_cd = 0.0
	var second := bool(h.request_parry())
	_check("T01_active_blocks_second_charge", not second and int(h.special_points) == sp_second)
	# custo não é cobrado de novo no salto/voleio
	var sp_after_lift := int(h.special_points)
	var jump := await _jump_and_lock(h)
	_check("T01_jump_locked", bool(jump["jumped"]) and bool(jump["locked"]), jump)
	_check("T01_no_extra_charge_on_jump", int(h.special_points) == sp_after_lift)
	h.sky_counter.cancel("test_cleanup")


func _scenario_jump_buffer() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var sky = h.sky_counter
	while float(sky.lift_elapsed) < 0.12:
		await physics_frame
	var early := bool(h.request_sky_jump())
	_check("T08_buffer_early", not early and bool(sky._jump_buffered), {"early": early, "buffered": bool(sky._jump_buffered), "lift": float(sky.lift_elapsed)})
	var locked := await _wait_until(func() -> bool: return int(sky.state) == 4, 180)
	_check("T08_buffer_fires", locked, {"state": int(sky.state), "error": str(sky.last_error), "lift": float(sky.lift_elapsed)})
	sky.cancel("buffer_test")
	main.force_release_sky_time()


func _scenario_whiff_and_cooldown() -> void:
	var h = main.human
	await _prepare(h, main.inner_team[1][0], 40.0, 10.0)
	h.special_points = 2
	h.parry_cd = 0.0
	var opened: bool = bool(h.request_parry())
	var spent: int = int(h.special_points)
	var armed := int(h.sky_counter.state) == 1
	var expired := await _wait_until(func() -> bool: return int(h.sky_counter.state) == 6, 40)
	_check("T01_whiff_window_opened", opened and armed)
	_check("T01_whiff_cost_paid", spent == 1)
	_check("T01_whiff_cancelled", expired)
	var again: bool = bool(h.request_parry())
	_check("T01_cooldown_blocks", not again and int(h.special_points) == 1)
	await _wait_frames(2)
	main.force_release_sky_time()


# ============================================================
# T02 — |v_in| congelado e fórmula 2×|v_in| + STR
# ============================================================
func _scenario_formula_and_strength() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var v_in := float(setup["v_in"])
	_check("T02_v_in_40", absf(v_in - 40.0) <= 0.1, {"v_in": v_in})
	_check("T02_strength_10", absf(float(h.sky_counter.get_strength()) - 10.0) < 0.001)
	_check("T02_strike_speed_90", absf(float(h.sky_counter.strike_speed()) - 90.0) <= 0.1, {"speed": float(h.sky_counter.strike_speed())})
	# permanece 40 durante subida
	for _i in range(20):
		await physics_frame
	_check("T02_v_in_immutable_lift", absf(float(h.sky_counter.v_in) - v_in) < 0.001)
	var jump := await _jump_and_lock(h)
	_check("T02_air_lock", bool(jump["locked"]))
	await _wait_frames(10)
	_check("T02_v_in_immutable_air", absf(float(h.sky_counter.v_in) - v_in) < 0.001)
	var max_reach := 0.0
	for _i in range(30):
		await physics_frame
		max_reach = maxf(max_reach, (h.global_position + Vector3(0.0, 1.42, 0.0)).distance_to(ball.global_position))
	_check("T02_reach_window", max_reach <= 2.1, {"max_reach": max_reach})
	var aim: Vector3 = target.global_position + Vector3(0.0, 1.0, 0.0)
	var ok: bool = await _strike(h, aim)
	var released_speed := float(h.sky_counter.last_release_speed)
	var instant_speed := float(ball.linear_velocity.length())
	_check("T02_release_ok", ok, {"error": str(h.sky_counter.last_error), "state": int(h.sky_counter.state), "aim_valid": bool(h.sky_counter.aim_valid), "air": float(h.sky_counter.air_elapsed), "dist": (h.global_position + Vector3(0.0, 1.42, 0.0)).distance_to(ball.global_position)})
	_check("T02_release_90", absf(released_speed - 90.0) <= 0.1 and absf(instant_speed - 90.0) <= 0.1, {"released": released_speed, "instant": instant_speed})
	_check("T02_profile_volley", int(ball.attack_profile) == PROF_VOLLEY)
	_check("T02_damage_26", absf(float(ball.damage) - 26.0) < 0.01)
	_check("T02_owner_team", int(ball.team) == int(h.team) and ball.thrown_by == h)
	# STR real: sem override, perfil equilibrado STR 5
	h.sky_counter.cancel("test_end")
	main.force_release_sky_time()
	var setup2 := await _start_lift(h, 40.0, -1.0)
	var real_str := float(h.sky_counter.get_strength())
	var v2 := float(setup2["v_in"])
	_check("T02_real_strength_used", absf(real_str - 5.0) < 0.001, {"str": real_str})
	_check("T02_real_formula", absf(float(h.sky_counter.strike_speed()) - (2.0 * v2 + real_str)) <= 0.1)
	h.sky_counter.cancel("test_end")
	main.force_release_sky_time()
	# outra combinação: 30 m/s + STR 10 = 70
	var setup3 := await _start_lift(h, 30.0, 10.0)
	_check("T02_other_combo", absf(float(h.sky_counter.strike_speed()) - 70.0) <= 0.1, {"v_in": float(setup3["v_in"]), "speed": float(h.sky_counter.strike_speed())})
	h.sky_counter.cancel("test_end")
	main.force_release_sky_time()


# ============================================================
# T03 — 0,15 s; 1,5 s reais; timeout não dispara
# ============================================================
func _scenario_timing_timeout() -> void:
	var h = main.human
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var jump := await _jump_and_lock(h)
	var blink_measured := float(h.sky_counter.blink_elapsed)
	var t_lock := Time.get_ticks_msec()
	_check("T03_blink_015", bool(jump["locked"]) and blink_measured >= 0.145 and blink_measured <= 0.175, {"blink": blink_measured})
	_check("T03_hud_visible", h.sky_counter._hud_layer != null and h.sky_counter._hud_layer.visible)
	var state_before := int(h.sky_counter.state)
	var timeout := await _wait_until(func() -> bool: return int(h.sky_counter.state) == 6, 700)
	var wall := (Time.get_ticks_msec() - t_lock) / 1000.0
	var air_end := float(h.sky_counter.air_elapsed)
	_check("T03_timeout_cancelled", timeout and state_before == 4, {"error": str(h.sky_counter.last_error), "state": int(h.sky_counter.state), "air": air_end, "wall": wall, "slow_ok": bool(h.sky_counter.get("_slow_ok"))})
	_check("T03_air_lock_15_real", air_end >= 1.49 and air_end <= 1.53, {"air": air_end, "wall": wall})
	_check("T03_wall_clock_15", wall >= 1.40 and wall <= 2.20, {"wall": wall})
	_check("T03_timeout_did_not_fire", int(ball.attack_profile) != PROF_VOLLEY or not bool(ball.sky_bounce_authorized))
	_check("T03_scale_restored", absf(Engine.time_scale - 1.0) < 0.001, {"scale": Engine.time_scale, "ticks": Engine.physics_ticks_per_second})
	_check("T03_ticks_restored", Engine.physics_ticks_per_second == 60)
	_check("T03_player_visible", bool(h.visual.visible))
	_check("T03_ball_free", not bool(ball.sky_prep_active) and int(ball.state) != 2)
	_check("T03_velocity_reset", absf(h.velocity.x) < 0.1 and absf(h.velocity.z) < 0.1)
	var outside := bool(h.request_sky_strike())
	_check("T03_outside_click", not outside and str(h.sky_counter.last_error) == "not_air_lock")
	main.force_release_sky_time()


# ============================================================
# T03b — pausa/hitstop suspendem; clique inválido não dispara; fim da janela dispara
# ============================================================
func _scenario_pause_hitstop_and_invalid_aim() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var jump := await _jump_and_lock(h)
	_check("T03b_locked", bool(jump["locked"]))
	await _wait_frames(6)
	var a0 := float(h.sky_counter.air_elapsed)
	var saved_hitstop := int(main.hitstop_ticks)
	main.hitstop_ticks = 30
	main._start_hitstop(30)
	var dbg_hit := {"hit": int(main._hitstop_ticks), "enabled": bool(main.hitstop_enabled), "match": int(main.match_state), "pm": int(h.process_mode), "spm": int(h.sky_counter.process_mode), "clock": bool(main.is_clash_clock_running())}
	await _wait_frames(8)
	var a1 := float(h.sky_counter.air_elapsed)
	_check("T03b_hitstop_suspends", absf(a1 - a0) < 0.005, {"before": a0, "after": a1, "dbg": dbg_hit})
	await _wait_until(func() -> bool: return main._hitstop_ticks <= 0, 80)
	main.hitstop_ticks = saved_hitstop
	main._set_paused(true)
	await _wait_frames(12)
	var a2 := float(h.sky_counter.air_elapsed)
	main._set_paused(false)
	await _wait_frames(2)
	var a3 := float(h.sky_counter.air_elapsed)
	_check("T03b_pause_suspends", absf(a2 - a1) < 0.03 and absf(a3 - a2) < 0.10, {"before": a1, "paused": a2, "after": a3})
	# mira impossível: distância zero -> solver null
	var invalid := await _strike(h, Vector3(ball.global_position.x, 0.6, ball.global_position.z))
	_check("T03b_invalid_aim_no_fire", not invalid and int(h.sky_counter.state) == 4 and not bool(ball.sky_bounce_authorized), {"invalid": invalid, "state": int(h.sky_counter.state), "aim_valid": bool(h.sky_counter.aim_valid), "error": str(h.sky_counter.last_error), "aim": str(h.sky_counter.aim_point), "ball": str(ball.global_position)})
	var valid := await _strike(h, target.global_position + Vector3(0.0, 1.0, 0.0))
	_check("T03b_valid_aim_fires", valid and int(ball.attack_profile) == PROF_VOLLEY, {"state": int(h.sky_counter.state)})
	main.force_release_sky_time()


# ============================================================
# T01b — captura concorrente cancela a preparação
# ============================================================
func _scenario_capture_interference() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	target.global_position = Vector3(ball.global_position.x + 0.30, 0.03, 0.0)
	target.set_physics_process(false)
	target.collision_layer = 2
	target.collision_mask = 1 | 2 | 8
	target.catch_timer = 0.28
	target.catch_cd = 0.0
	target.hp = 100.0
	var caught := await _wait_until(func() -> bool: return bool(target.has_ball), 30)
	_check("T01b_capture_cancels", caught and int(h.sky_counter.state) == 6, {"state": int(h.sky_counter.state)})
	_check("T01b_capture_owns", bool(target.has_ball) and target.held_ball == ball)
	_check("T01b_ball_not_prep", not bool(ball.sky_prep_active))
	main.force_release_sky_time()


# ============================================================
# T03c — clash e reset limpam a preparação
# ============================================================
func _scenario_clash_and_reset() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var other = main.balls[1]
	await _wait_until(func() -> bool: return main._hitstop_ticks <= 0, 60)
	var freeze_before := bool(ball.freeze)
	ball.clash_provisional_begin(other)
	await _wait_frames(3)
	_check("T03c_clash_cancels", int(h.sky_counter.state) == 6 and not bool(ball.sky_prep_active), {"state": int(h.sky_counter.state)})
	ball.clash_provisional_abort(true)
	await _wait_frames(2)
	_check("T03c_clash_abort_restores", not bool(ball.freeze) and int(ball.state) == BALL_FLYING,
		{"freeze": bool(ball.freeze), "state": int(ball.state), "pending": bool(ball._clash_pending), "active": bool(ball._clash_active), "freeze_before": freeze_before, "prev": bool(ball._clash_prev_freeze)})
	main._reset_all()
	await _wait_frames(3)
	_check("T03c_reset_clears", int(h.sky_counter.state) == 0 and not bool(ball.sky_prep_active), {"session": int(h.sky_counter.state)})
	main.force_release_sky_time()


# ============================================================
# T03d — clique no fim da janela
# ============================================================
func _scenario_end_of_window() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var jump := await _jump_and_lock(h)
	var aim: Vector3 = target.global_position + Vector3(0.0, 1.05, 0.0)
	var at := 0.0
	for _i in range(720):
		await physics_frame
		at = float(h.sky_counter.air_elapsed)
		if at >= 1.45 or int(h.sky_counter.state) != 4:
			break
	var ok: bool = await _strike(h, aim)
	_check("T03d_end_click", ok and at >= 1.44 and at <= 1.50, {"air": at, "state": int(h.sky_counter.state), "error": str(h.sky_counter.last_error)})
	_check("T03d_released", int(ball.attack_profile) == PROF_VOLLEY)
	main.force_release_sky_time()


# ============================================================
# T03e — perda de alcance
# ============================================================
func _scenario_reach_loss() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var jump := await _jump_and_lock(h)
	await _wait_frames(4)
	h.global_position.y -= 3.0
	await _wait_frames(6)
	_check("T03e_reach_loss", int(h.sky_counter.state) == 6 and str(h.sky_counter.last_error) == "reach_lost", {"state": int(h.sky_counter.state), "error": str(h.sky_counter.last_error)})
	_check("T03e_ball_free", not bool(ball.sky_prep_active))
	_check("T03e_velocity_reset", absf(h.velocity.x) < 0.1 and absf(h.velocity.z) < 0.1, {"vel": str(h.velocity)})
	main.force_release_sky_time()


# ============================================================
# T03f — KO durante a sessão
# ============================================================
func _scenario_ko_during() -> void:
	var h = main.human
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	h.knock_out(Vector3(0.0, 0.0, 1.0))
	await _wait_frames(4)
	_check("T03f_ko_cancels", int(h.sky_counter.state) == 6 and not bool(ball.sky_prep_active), {"state": int(h.sky_counter.state)})
	main.force_release_sky_time()


# ============================================================
# T04b — obstáculo real no trajeto
# ============================================================
func _scenario_obstacle() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var obstacle = main.inner_team[1][1]
	var setup := await _start_lift(h, 40.0, 10.0)
	var jump := await _jump_and_lock(h)
	obstacle.global_position = Vector3(-3.5, 0.03, 0.0)
	obstacle.collision_layer = 2
	obstacle.collision_mask = 1 | 2 | 8
	obstacle.set_physics_process(false)
	obstacle.hp = 100.0
	obstacle.alive = true
	obstacle.special_points = 0
	obstacle.parry_timer = 0.0
	obstacle.catch_timer = 0.0
	obstacle.parry_cd = 999.0
	obstacle.catch_cd = 999.0
	var aim: Vector3 = target.global_position + Vector3(0.0, 1.05, 0.0)
	h.sky_counter.set_aim_point(aim)
	await _wait_frames(15)
	_check("T04b_obstacle_invalid", not bool(h.sky_counter.aim_valid), {"error": str(h.sky_counter.last_error)})
	obstacle.global_position = Vector3(-2.0, 0.03, 0.0)
	await _wait_frames(15)
	_check("T04b_moving_obstacle_invalid", not bool(h.sky_counter.aim_valid), {"error": str(h.sky_counter.last_error)})
	var blocked: bool = await _strike(h, aim)
	_check("T04b_obstacle_no_fire", not blocked and int(h.sky_counter.state) == 4, {"state": int(h.sky_counter.state), "error": str(h.sky_counter.last_error)})
	obstacle.global_position = Vector3(0.0, 0.03, -11.0)
	obstacle.collision_layer = 0
	await physics_frame
	var ok: bool = await _strike(h, aim)
	_check("T04b_obstacle_cleared", ok and int(h.sky_counter.state) == 5)
	main.force_release_sky_time()


# ============================================================
# T04c — alvo móvel, sem homing
# ============================================================
func _scenario_moving_target() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var jump := await _jump_and_lock(h)
	var aim: Vector3 = target.global_position + Vector3(0.0, 1.05, 0.0)
	h.sky_counter.set_aim_point(aim)
	await physics_frame
	var planned: Vector3 = h.sky_counter.plan.bounce_pos if h.sky_counter.plan != null else Vector3.ZERO
	var ok: bool = await _strike(h, aim)
	target.global_position = Vector3(target.global_position.x, 0.03, target.global_position.z + 4.0)
	target.set_physics_process(false)
	var bounced := await _wait_until(func() -> bool: return int(ball.sky_first_bounce_profile) == PROF_VOLLEY, 240)
	var err := planned.distance_to(ball.sky_first_bounce_pos) if bool(bounced) else 999.0
	await _wait_frames(60)
	var hit := float(target.hp) < 100.0
	_check("T04c_no_homing", ok and bool(bounced) and err <= 0.28 and not hit, {"err": err, "target_hp": float(target.hp)})
	main.force_release_sky_time()


# ============================================================
# T04 — três alvos, dois lados, plano x quique real
# ============================================================
func _scenario_three_targets_and_both_sides() -> void:
	for side in [0, 1]:
		var parrier = main.inner_team[side][0]
		if side == 0:
			parrier = main.human
		var enemies: Array = main.inner_team[1 - side]
		for ti in range(3):
			var target = enemies[ti]
			var setup := await _start_lift(parrier, 40.0, 10.0)
			# alvo específico
			var tx: float = -6.0 - 3.0 * ti if side == 0 else 6.0 + 3.0 * ti
			var tz: float = [0.0, 4.0, -4.0][ti]
			target.global_position = Vector3(tx, 0.03, tz)
			target.set_physics_process(false)
			target.collision_layer = 2
			target.collision_mask = 1 | 2 | 8
			target.hp = 100.0
			var aim: Vector3 = target.global_position + Vector3(0.0, 1.05, 0.0)
			var jump := await _jump_and_lock(parrier)
			if not bool(jump["locked"]):
				_check("T04_side%d_target%d_locked" % [side, ti], false)
				continue
			parrier.sky_counter.set_aim_point(aim)
			await physics_frame
			var planned: Vector3 = parrier.sky_counter.plan.bounce_pos if parrier.sky_counter.plan != null else Vector3.ZERO
			var aim_valid: bool = bool(parrier.sky_counter.aim_valid)
			var ok: bool = await _strike(parrier, aim)
			var ball = setup["ball"]
			var bounce_wait := await _wait_until(func() -> bool: return int(ball.sky_first_bounce_profile) == PROF_VOLLEY, 240)
			var err := 999.0
			if bool(bounce_wait):
				err = planned.distance_to(ball.sky_first_bounce_pos)
			_check("T04_side%d_target%d_plan" % [side, ti], aim_valid and ok, {"plan": str(planned), "aim_valid": aim_valid})
			_check("T04_side%d_target%d_bounce_le_radius" % [side, ti], bool(bounce_wait) and err <= 0.28, {"err": err, "planned": str(planned), "real": str(ball.sky_first_bounce_pos), "plan_t1": float(parrier.sky_counter.plan.t1) if parrier.sky_counter.plan != null else -1.0, "real_life": float(ball.sky_first_bounce_life)})
			_check("T04_side%d_target%d_keeps_flying" % [side, ti], int(ball.sky_first_bounce_profile) == PROF_VOLLEY and int(ball.sky_first_bounce_team) == side and ball.sky_first_bounce_owner == parrier)
			await _wait_frames(30)
			_check("T04_side%d_target%d_real_hit" % [side, ti], float(target.hp) < 100.0, {"hp": float(target.hp), "profile": int(ball.attack_profile)})
			main.force_release_sky_time()
			parrier.sky_counter.cancel("next_target")
			await _wait_frames(2)
	main.force_release_sky_time()


# ============================================================
# T05 — primeiro quique, segundo piso, KO após disparo
# ============================================================
func _scenario_first_second_bounce_and_ko() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	var setup := await _start_lift(h, 40.0, 10.0)
	var ball = setup["ball"]
	var jump := await _jump_and_lock(h)
	# mira longe e sem alvo no caminho; o segundo piso deve cair dentro da quadra
	var aim := Vector3(-14.0, 1.05, 8.0)
	var ok: bool = await _strike(h, aim)
	_check("T05_released", ok)
	# troca de controle após o disparo não anula a bola
	main._switch_controlled()
	await physics_frame
	_check("T05_switch_does_not_cancel", bool(ball.sky_bounce_authorized) and int(ball.state) == BALL_FLYING, {"state": int(ball.state)})
	# KO do executor após o disparo não anula a bola
	h.knock_out(Vector3(0.0, 0.0, 1.0))
	_check("T05_ko_detaches_ref", h.sky_counter.ball == null and int(h.sky_counter.ball_id) == 0,
		{"ball": str(h.sky_counter.ball), "state": int(h.sky_counter.state)})
	target.global_position = Vector3(0.0, 0.03, -11.5)
	target.collision_layer = 0
	target.collision_mask = 0
	var first := await _wait_until(func() -> bool: return bool(ball.sky_second_floor), 240)
	_check("T05_ko_does_not_cancel", first and int(ball.state) == BALL_FLYING, {"state": int(ball.state)})
	_check("T05_first_bounce_flying", int(ball.sky_first_bounce_profile) == PROF_VOLLEY and int(ball.sky_first_bounce_team) == int(h.team), {"profile": int(ball.sky_first_bounce_profile)})
	main.force_release_sky_time()


# ============================================================
# T05b — regra dos dois pisos em física real (bola armada de baixo)
# ============================================================
func _scenario_second_floor_rule() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	await _prepare(h, target, 40.0, 10.0)
	h.set_physics_process(false)
	h.collision_layer = 0
	h.collision_mask = 0
	h.global_position = Vector3(0.0, 0.03, -11.5)
	var ball = main.balls[0]
	ball.reset_to_spawn()
	ball.freeze = false
	ball.state = BALL_FLYING
	ball.team = int(h.team)
	ball.thrown_by = h
	ball.attack_profile = PROF_VOLLEY
	ball.damage = 26.0
	ball.is_pass = false
	ball.pickable = false
	ball.visible = true
	ball.collision_layer = 4
	ball.collision_mask = 1 | 4
	ball.global_position = Vector3(0.0, 2.2, 0.0)
	ball.linear_velocity = Vector3(10.0, -8.0, 0.0)
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	ball.can_sleep = false
	ball._life = 0.0
	ball._last_pos = ball.global_position
	ball._frame_velocity = ball.linear_velocity
	ball._hit_history.clear()
	ball.arm_sky_bounce(h, 1)
	var first := await _wait_until(func() -> bool: return bool(ball.sky_second_floor), 120)
	_check("T05b_first_bounce_flying", first and int(ball.state) == BALL_FLYING, {"state": int(ball.state)})
	_check("T05b_first_bounce_profile", int(ball.sky_first_bounce_profile) == PROF_VOLLEY and int(ball.sky_first_bounce_team) == int(h.team))
	var second := await _wait_until(func() -> bool: return ball.sky_second_bounce_pos != Vector3.ZERO or int(ball.state) == BALL_GROUND, 180)
	_check("T05b_second_floor_ground", second and int(ball.state) == BALL_GROUND and ball.sky_second_bounce_pos != Vector3.ZERO, {"state": int(ball.state), "second": str(ball.sky_second_bounce_pos)})
	main.force_release_sky_time()


# ============================================================
# T07 — blink e Air Lock em 30/120/240 Hz
# ============================================================
func _scenario_frame_rate_timing() -> void:
	var h = main.human
	var target = main.inner_team[1][0]
	for hz in [30, 120, 240]:
		main._end_hitstop()
		main.force_release_sky_time()
		Engine.physics_ticks_per_second = hz
		await _wait_frames(2)
		var setup := await _start_lift(h, 40.0, 10.0)
		var jump := await _jump_and_lock(h)
		var blink_ticks := int(jump["lock_frame"]) - int(jump["jump_frame"])
		var blink_time := float(blink_ticks) / float(hz)
		_check("T07_blink_hz%d" % hz, bool(jump["locked"]) and blink_time >= 0.13 and blink_time <= 0.20,
			{"blink": blink_time, "ticks": blink_ticks, "hz": hz, "state": int(h.sky_counter.state)})
		var timed_out := await _wait_until(func() -> bool: return int(h.sky_counter.state) == 6, 1400)
		var air := float(h.sky_counter.air_elapsed)
		_check("T07_air_hz%d" % hz, timed_out and air >= 1.48 and air <= 1.54,
			{"air": air, "hz": hz, "state": int(h.sky_counter.state), "error": str(h.sky_counter.last_error)})
		main.force_release_sky_time()
		Engine.physics_ticks_per_second = 60
		main._end_hitstop()
		await _wait_frames(2)


# ============================================================
# T07b — câmera restaura a pose mesmo sem CameraEngine ativa
# ============================================================
func _scenario_camera_restore() -> void:
	var h = main.human
	var cam = main.get("camera")
	var engine = main.get("camera_engine")
	if not (cam is Camera3D):
		_check("T07b_camera_restore", false, {"reason": "no_camera"})
		return
	var cam3 := cam as Camera3D
	if engine != null and engine.has_method("set_enabled"):
		engine.call("set_enabled", false)
	h.sky_counter._restore_camera()
	var before := cam3.global_transform
	var fov_before := cam3.fov
	var lock_was := bool(h.sky_counter.lock_camera_for_capture)
	h.sky_counter.lock_camera_for_capture = false
	h.sky_counter._begin_camera()
	cam3.global_position += Vector3(2.0, 1.0, 1.5)
	cam3.fov = 50.0
	h.sky_counter._restore_camera()
	var after := cam3.global_transform
	_check("T07b_camera_transform_restored", before.origin.distance_to(after.origin) < 0.01,
		{"before": str(before.origin), "after": str(after.origin)})
	_check("T07b_camera_fov_restored", absf(cam3.fov - fov_before) < 0.01, {"fov": cam3.fov, "expected": fov_before})
	h.sky_counter.lock_camera_for_capture = lock_was
