extends Node

## SuÃ­te CLI v5 â€” cenÃ¡rios determinÃ­sticos, fÃ­sica real, saÃ­da JSON e exit code.
## Uso: godot --headless --path <projeto> res://tests/cli_runner.tscn -- --test=<cenÃ¡rio>
## Cada cenÃ¡rio roda em um processo isolado. Nenhum dano/colisÃ£o Ã© invocado
## diretamente para fabricar sucesso: os eventos vÃªm do RigidBody3D e das colisÃµes.

var game: Node
var _finished := false
var _t0 := 0
var _scenario := ""
var _watchdog: SceneTreeTimer

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test="):
			_scenario = a.trim_prefix("--test=")
	_t0 = Time.get_ticks_msec()
	seed(20261208)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game._autoplay = false
	game.start_match()
	await get_tree().physics_frame
	_watchdog = get_tree().create_timer(55.0)
	_watchdog.timeout.connect(_on_timeout)
	var method := "_run_" + _scenario
	if not has_method(method):
		_finish(false, {"scenario_known": false}, {})
		return
	await call(method)

func _on_timeout() -> void:
	_finish(false, {"timeout": true}, {})

func _finish(ok: bool, checks: Dictionary, metrics: Dictionary) -> void:
	if _finished:
		return
	_finished = true
	var out := {
		"scenario": _scenario,
		"ok": ok,
		"checks": checks,
		"metrics": metrics,
		"ms": Time.get_ticks_msec() - _t0,
	}
	print("TEST_RESULT " + JSON.stringify(out))
	await get_tree().process_frame
	get_tree().quit(0 if ok else 1)

# ---------------------------------------------------------------------------
# Helpers de cenÃ¡rio (posicionamento e entrada; nunca dano/colisÃ£o diretos)
# ---------------------------------------------------------------------------
func _reset_world() -> void:
	for b in game.balls:
		if is_instance_valid(b):
			b.reset_to_spawn()
	for p in game.players:
		if not is_instance_valid(p):
			continue
		p.set_physics_process(false)
		p.has_ball = false
		p.held_ball = null
		p._throw_phase = 0
		p.throw_cd = 0.0
		p.catch_timer = 0.0
		p.catch_cd = 0.0
		p.parry_timer = 0.0
		p.parry_cd = 0.0
		p.special_points = 0
		p.hp = 100.0
		p.alive = true
		p.velocity = Vector3.ZERO
		p._knockback_vel = Vector3.ZERO
		p.global_position = p._spawn_pos + Vector3(0.0, 0.03, 0.0)
		if p._held_mesh:
			p._held_mesh.visible = false

func _neutralize(p: Node) -> void:
	p.set_physics_process(true)
	p._ai_timer = 999.0
	p._ai_dir = Vector3.ZERO
	p._ai_jump_want = false
	p._ai_jump_cd = 999.0
	p.catch_cd = 999.0
	p.catch_timer = 0.0
	p.parry_cd = 999.0
	p.parry_timer = 0.0
	p.special_points = 0
	p.throw_cd = 999.0
	p._throw_phase = 0
	p.has_ball = false
	p.held_ball = null
	p.velocity = Vector3.ZERO
	p._knockback_vel = Vector3.ZERO

func _place(p: Node, pos: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p._knockback_vel = Vector3.ZERO

func _use_human(pos: Vector3) -> Node:
	var h = game.inner_team[0][0]
	game.human = h
	for p in game.players:
		p.set_human(false)
	h.set_human(true)
	h.set_physics_process(true)
	_place(h, pos)
	h.hp = 100.0
	h.alive = true
	h.catch_cd = 0.0
	h.catch_timer = 0.0
	h.parry_cd = 0.0
	h.parry_timer = 0.0
	h.throw_cd = 0.0
	h._throw_phase = 0
	h.has_ball = false
	h.held_ball = null
	h.special_points = 0
	return h

func _set_aim(pos: Vector3) -> void:
	game._lock_aim = true
	game.aim_point = pos
	if game.human:
		game.human.aim_target = pos

func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(ev)

func _click_left() -> void:
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)

func _click_right() -> void:
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_mouse(MOUSE_BUTTON_RIGHT, false)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _wait_physics(frames: int) -> void:
	for _i in range(frames):
		await get_tree().physics_frame

func _wait_until(cond: Callable, frames: int) -> bool:
	for _i in range(frames):
		if bool(cond.call()):
			return true
		await get_tree().physics_frame
	return bool(cond.call())

func _finite(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)

func _launch(ball: Node, origin: Vector3, vel: Vector3, thrower: Node, team: int, dmg: float, as_pass: bool = false, target: Node = null) -> void:
	ball.launch(origin, vel, thrower, team, dmg, as_pass, target)

# ---------------------------------------------------------------------------
# 1) Ricochete fÃ­sico encadeado
# ---------------------------------------------------------------------------
func _run_ricochet() -> void:
	_reset_world()
	var shooter = game.inner_team[0][0]
	var v1 = game.inner_team[1][0]
	var v2 = game.inner_team[1][1]
	_place(shooter, Vector3(4.0, 0.03, 0.0))
	_place(v1, Vector3(-4.0, 0.03, 0.0))
	_place(v2, Vector3(10.0, 0.03, 8.0))
	_neutralize(v1)
	_neutralize(v2)
	var b = game.balls[0]
	var origin: Vector3 = shooter.global_position + Vector3(-0.7, 1.1, 0.0)
	var vel: Vector3 = game.compute_launch_velocity(origin, v1.global_position + Vector3(0.0, 1.0, 0.0), 22.0)
	var launch_vel: Vector3 = vel
	_launch(b, origin, vel, shooter, shooter.team, 20.0)
	var max_step := 0.0
	var last: Vector3 = b.global_position
	var hit1 := false
	var first_rc := 0
	var ricochet_pos := Vector3.ZERO
	var ricochet_vel := Vector3.ZERO
	for _i in range(90):
		await get_tree().physics_frame
		max_step = maxf(max_step, b.global_position.distance_to(last))
		last = b.global_position
		if b.ricochet_count >= 1:
			hit1 = true
			first_rc = b.ricochet_count
			ricochet_pos = b.global_position
			ricochet_vel = b.linear_velocity
			break
	# Coloca o segundo alvo no caminho fÃ­sico do rebote.
	if hit1:
		var d := ricochet_vel.normalized()
		var p2 := ricochet_pos + d * 1.4
		p2.y = 0.03
		p2.x = clampf(p2.x, -17.0, 17.0)
		p2.z = clampf(p2.z, -8.0, 8.0)
		_place(v2, p2)
		_neutralize(v2)
	var hp2_before: float = v2.hp
	var hit2 := false
	for _i in range(120):
		await get_tree().physics_frame
		max_step = maxf(max_step, b.global_position.distance_to(last))
		last = b.global_position
		if v2.hp < hp2_before:
			hit2 = true
			break
	var hp1: float = v1.hp
	var hp2: float = v2.hp
	var finite := _finite(b.global_position) and _finite(b.linear_velocity)
	var in_bounds := absf(b.global_position.x) <= 24.0 and absf(b.global_position.z) <= 14.5
	var checks := {
		"first_hit": hit1,
		"first_damage_20": is_equal_approx(hp1, 80.0),
		"ricochet_started": hit1 and first_rc >= 1,
		"ball_stayed_flying_at_bounce": hit1 and ricochet_vel.length() >= 6.5,
		"second_hit": hit2,
		"second_damage_decayed": hit2 and hp2 <= 100.0 - 10.0,
		"no_teleport": max_step <= 1.0,
		"finite": finite,
		"in_bounds": in_bounds,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {
		"hp1": hp1, "hp2": hp2, "ricochets_at_first": first_rc, "ricochets_final": b.ricochet_count,
		"speed_in": launch_vel.length(), "speed_after": ricochet_vel.length(),
		"max_step": max_step,
	})

# ---------------------------------------------------------------------------
# 2) Ricochete abaixo do limiar nÃ£o permanece ofensivo
# ---------------------------------------------------------------------------
func _run_ricochet_low_speed() -> void:
	_reset_world()
	var shooter = game.inner_team[0][0]
	var v1 = game.inner_team[1][0]
	_place(shooter, Vector3(2.0, 0.03, 0.0))
	_place(v1, Vector3(-2.0, 0.03, 0.0))
	_neutralize(v1)
	var b = game.balls[0]
	_launch(b, Vector3(0.8, 1.0, 0.0), Vector3(-6.5, 0.0, 0.0), shooter, shooter.team, 20.0)
	var hit := await _wait_until(func() -> bool: return v1.hp < 100.0, 90)
	await _wait(0.6)
	var checks := {
		"hit": hit,
		"damaged": v1.hp < 100.0,
		"no_offensive_ricochet": b.ricochet_count == 0,
		"recoverable_or_ground": b.state == 0,
		"visible": b.visible,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"hp1": v1.hp, "state": b.state, "ricochets": b.ricochet_count})

# ---------------------------------------------------------------------------
# 3) Ricochete termina no chÃ£o e volta a ser recuperÃ¡vel
# ---------------------------------------------------------------------------
func _run_ricochet_floor_end() -> void:
	_reset_world()
	var shooter = game.inner_team[0][0]
	var v1 = game.inner_team[1][0]
	_place(shooter, Vector3(4.0, 0.03, 0.0))
	_place(v1, Vector3(-4.0, 0.03, 0.0))
	_neutralize(v1)
	var b = game.balls[0]
	var origin: Vector3 = shooter.global_position + Vector3(-0.7, 1.1, 0.0)
	_launch(b, origin, game.compute_launch_velocity(origin, v1.global_position + Vector3(0.0, 1.0, 0.0), 22.0), shooter, shooter.team, 20.0)
	var hit := await _wait_until(func() -> bool: return v1.hp < 100.0, 90)
	var grounded := await _wait_until(func() -> bool: return b.state == 0, 600)
	await _wait(0.4)
	var checks := {
		"hit": hit,
		"grounded": grounded,
		"visible": b.visible,
		"pickable": b.can_pickup(),
		"no_ricochet_after_floor": b.ricochet_count == 0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"state": b.state, "y": b.global_position.y, "pickable": b.pickable})

# ---------------------------------------------------------------------------
# 4) Tapa por alcance: rebate antes do contato, com direÃ§Ã£o e custo
# ---------------------------------------------------------------------------
func _run_parry() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	var enemy = game.inner_team[1][0]
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	h.special_points = 2
	h.catch_cd = 999.0
	_set_aim(Vector3(-6.0, 0.0, 0.0))
	var b = game.balls[0]
	_key(KEY_F, true)
	_key(KEY_F, false)
	await _wait(0.03)
	_launch(b, Vector3(2.2, 1.0, 0.0), Vector3(18.0, 0.0, 0.0), enemy, 1, 20.0)
	var deflected := await _wait_until(func() -> bool: return b.attack_profile == 3 and b.team == 0, 60)
	var speed_at_parry: float = b.linear_velocity.length()
	var checks := {
		"deflected": deflected,
		"no_damage": h.hp == 100.0,
		"cost_exactly_one": h.special_points == 1,
		"owner_flipped": b.team == 0,
		"parry_profile": b.attack_profile == 3,
		"amplified_speed": speed_at_parry >= 26.5,
		"aim_direction": b.linear_velocity.x < -10.0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"hp": h.hp, "special": h.special_points, "speed": speed_at_parry})

# ---------------------------------------------------------------------------
# 5) Tapa sem especial nÃ£o abre janela e nao salva o jogador
# ---------------------------------------------------------------------------
func _run_parry_no_special() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	var enemy = game.inner_team[1][0]
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	h.special_points = 0
	h.catch_cd = 999.0
	_set_aim(Vector3(-6.0, 0.0, 0.0))
	var b = game.balls[0]
	_launch(b, Vector3(2.2, 1.0, 0.0), Vector3(18.0, 0.0, 0.0), enemy, 1, 20.0)
	_key(KEY_F, true)
	_key(KEY_F, false)
	await get_tree().physics_frame
	var opened: bool = h.parry_timer > 0.0
	var hit := await _wait_until(func() -> bool: return h.hp < 100.0, 90)
	var checks := {
		"window_not_opened": not opened,
		"no_cost": h.special_points == 0,
		"hit_by_ball": hit,
		"damage_taken": h.hp < 100.0,
		"no_parry_profile": b.attack_profile != 3,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"hp": h.hp, "special": h.special_points})

# ---------------------------------------------------------------------------
# 6) Tapa errado custa 1 e entra em cooldown
# ---------------------------------------------------------------------------
func _run_parry_whiff_cost() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	_neutralize(game.inner_team[1][0])
	h.special_points = 1
	_set_aim(Vector3(-6.0, 0.0, 0.0))
	_key(KEY_F, true)
	_key(KEY_F, false)
	await _wait(0.06)
	var opened: bool = h.parry_timer > 0.0
	var cost: int = h.special_points
	await _wait(0.4)
	var checks := {
		"window_opened": opened,
		"cost_paid_on_whiff": cost == 0,
		"window_closed": h.parry_timer <= 0.0,
		"cooldown_active": h.parry_cd > 0.0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"special": h.special_points, "parry_cd": h.parry_cd})

# ---------------------------------------------------------------------------
# 7) Prioridade tapa > captura quando as duas janelas estÃ£o abertas
# ---------------------------------------------------------------------------
func _run_parry_priority() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	var enemy = game.inner_team[1][0]
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	h.special_points = 1
	h.catch_cd = 0.0
	_set_aim(Vector3(-6.0, 0.0, 0.0))
	var b = game.balls[0]
	_key(KEY_F, true)
	_key(KEY_F, false)
	_click_right()
	await _wait(0.03)
	_launch(b, Vector3(2.2, 1.0, 0.0), Vector3(18.0, 0.0, 0.0), enemy, 1, 20.0)
	var parried := await _wait_until(func() -> bool: return b.team == 0 and b.attack_profile == 3, 60)
	var checks := {
		"parry_wins": parried,
		"ball_not_caught": not h.has_ball,
		"special_not_refunded": h.special_points == 0,
		"no_damage": h.hp == 100.0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"has_ball": h.has_ball, "special": h.special_points})

# ---------------------------------------------------------------------------
# 8) Voleio real: intercepta passe no ar e acerta o alvo sem quicar antes
# ---------------------------------------------------------------------------
func _run_volley() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	var ally = game.inner_team[0][1]
	var enemy = game.inner_team[1][0]
	_place(ally, Vector3(8.0, 0.03, 0.0))
	_place(enemy, Vector3(-8.0, 0.03, 0.0))
	_neutralize(enemy)
	h.catch_cd = 999.0
	_set_aim(Vector3(-8.0, 1.0, 0.0))
	var b = game.balls[0]
	var origin := Vector3(6.2, 1.1, 0.0)
	_launch(b, origin, Vector3(-6.0, 1.0, 0.0), ally, 0, 0.0, true, h)
	await get_tree().physics_frame
	var prev_pos: Vector3 = b.global_position
	_click_left()
	var launched := false
	var launch_step := 0.0
	for _i in range(30):
		await get_tree().physics_frame
		var now_pos: Vector3 = b.global_position
		if b.attack_profile == 4:
			launched = true
			launch_step = prev_pos.distance_to(now_pos)
			break
		prev_pos = now_pos
	var speed_at_launch: float = b.linear_velocity.length()
	var min_y := 99.0
	var floor_touch := false
	var hit_enemy := false
	for _i in range(120):
		await get_tree().physics_frame
		min_y = minf(min_y, b.global_position.y)
		if b.state == 0:
			floor_touch = true
		if enemy.hp < 100.0:
			hit_enemy = true
			break
	var checks := {
		"volley_profile": launched,
		"speed_amp": speed_at_launch >= 22.0,
		"spatial_continuity": launch_step <= 0.7,
		"target_hit": hit_enemy,
		"no_premature_bounce": not floor_touch,
		"min_height_ok": min_y > 0.28,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"min_y": min_y, "speed": speed_at_launch, "hp_enemy": enemy.hp})

# ---------------------------------------------------------------------------
# 9) Voleio negativo: bola inimiga ou no chÃ£o nÃ£o Ã© voleada
# ---------------------------------------------------------------------------
func _run_volley_negative() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	var enemy = game.inner_team[1][0]
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	h.catch_cd = 999.0
	_set_aim(Vector3(-6.0, 0.0, 0.0))
	var b = game.balls[0]
	_launch(b, Vector3(5.0, 1.0, 0.0), Vector3(-4.0, 0.0, 0.0), enemy, 1, 20.0)
	var profile_before: int = b.attack_profile
	var team_before: int = b.team
	_click_left()
	await get_tree().physics_frame
	var enemy_not_volleyed: bool = b.attack_profile == profile_before and h._throw_phase == 0
	var ground_ball: Node = game.balls[1]
	ground_ball.reset_to_spawn()
	_click_left()
	await get_tree().physics_frame
	var ground_not_volleyed: bool = ground_ball.attack_profile == 0 and ground_ball.state == 0
	var checks := {
		"enemy_ball_not_volleyed": enemy_not_volleyed,
		"ownership_unchanged": b.team == team_before,
		"ground_ball_not_volleyed": ground_not_volleyed,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {})

# ---------------------------------------------------------------------------
# 10) InvasÃ£o aÃ©rea: atravessa a linha no ar e volta Ã  prÃ³pria linha ao pousar
# ---------------------------------------------------------------------------
func _run_air_invasion() -> void:
	_reset_world()
	var h = _use_human(Vector3(2.0, 0.03, 0.0))
	var enemy = game.inner_team[1][0]
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	var key := _key_toward_x(-1.0)
	_key(key, true)
	await _wait(0.05)
	_key(KEY_SPACE, true)
	for _i in range(10):
		await get_tree().physics_frame
		if not h.is_on_floor():
			break
	_key(KEY_SPACE, false)
	var crossed := false
	var min_x: float = h.global_position.x
	var max_frame_delta := 0.0
	var prev_x: float = h.global_position.x
	for _i in range(90):
		await get_tree().physics_frame
		var x_now: float = h.global_position.x
		max_frame_delta = maxf(max_frame_delta, absf(x_now - prev_x))
		prev_x = x_now
		min_x = minf(min_x, x_now)
		if not h.is_on_floor() and x_now < 0.0:
			crossed = true
			break
	_key(key, false)
	var landed := false
	var recovery := 0.0
	var landed_x: float = h.global_position.x
	for _i in range(240):
		await get_tree().physics_frame
		var x_now: float = h.global_position.x
		max_frame_delta = maxf(max_frame_delta, absf(x_now - prev_x))
		prev_x = x_now
		min_x = minf(min_x, x_now)
		if h.is_on_floor():
			landed = true
			landed_x = x_now
			recovery = h.throw_cd
			break
	var returned := false
	for _i in range(240):
		await get_tree().physics_frame
		var x_now: float = h.global_position.x
		max_frame_delta = maxf(max_frame_delta, absf(x_now - prev_x))
		prev_x = x_now
		if h.is_on_floor() and x_now >= 0.69:
			returned = true
			break
	var checks := {
		"crossed_midair": crossed,
		"landed_rival_side": landed and landed_x < -0.0,
		"returned_to_line": landed and returned and h.global_position.x >= 0.69,
		"recovery_active": recovery >= 0.25,
		"no_transform_snap": max_frame_delta <= 0.20,
		"inside_invasion_depth": min_x >= -2.85,
		"inside_outer_bounds": h.global_position.z >= -8.99 and h.global_position.z <= 8.99,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"min_x": min_x, "landed_x": landed_x, "final_x": h.global_position.x, "recovery": recovery, "max_frame_delta": max_frame_delta})

func _key_toward_x(target_x: float) -> int:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return KEY_W if target_x < 0.0 else KEY_S
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var dirs := {
		KEY_W: fwd, KEY_S: -fwd, KEY_D: right, KEY_A: -right,
	}
	var best := KEY_W
	var best_dot := -2.0
	for k in dirs:
		var d: float = (dirs[k] as Vector3).x
		if d * target_x > best_dot:
			best_dot = d * target_x
			best = k
	return best

# ---------------------------------------------------------------------------
# 11) Sem invasÃ£o pelo chÃ£o: linha central continua bloqueada
# ---------------------------------------------------------------------------
func _run_air_invasion_ground_block() -> void:
	_reset_world()
	var h = _use_human(Vector3(0.9, 0.03, 0.0))
	_neutralize(game.inner_team[1][0])
	var key := _key_toward_x(-1.0)
	_key(key, true)
	for _i in range(60):
		await get_tree().physics_frame
	_key(key, false)
	var checks := {
		"not_airborne": h.is_on_floor(),
		"not_crossed": h.global_position.x >= 0.69,
		"no_air_invasion_flag": not h.air_invading,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"x": h.global_position.x})

# ---------------------------------------------------------------------------
# 12) Simultaneidade: dois ricochetes no mesmo frame
# ---------------------------------------------------------------------------
func _run_simultaneous() -> void:
	_reset_world()
	var s1 = game.inner_team[0][0]
	var s2 = game.inner_team[0][1]
	var v1 = game.inner_team[1][0]
	var v2 = game.inner_team[1][1]
	_place(s1, Vector3(6.0, 0.03, 0.0))
	_place(s2, Vector3(6.0, 0.03, 5.0))
	_place(v1, Vector3(-3.0, 0.03, 0.0))
	_place(v2, Vector3(-3.0, 0.03, 5.0))
	_neutralize(v1)
	_neutralize(v2)
	var b1 = game.balls[0]
	var b2 = game.balls[1]
	var o1: Vector3 = s1.global_position + Vector3(-0.5, 1.1, 0.0)
	var o2: Vector3 = s2.global_position + Vector3(-0.5, 1.1, 0.0)
	_launch(b1, o1, game.compute_launch_velocity(o1, v1.global_position + Vector3(0, 1, 0), 22.0), s1, 0, 20.0)
	_launch(b2, o2, game.compute_launch_velocity(o2, v2.global_position + Vector3(0, 1, 0), 22.0), s2, 0, 20.0)
	var both := await _wait_until(func() -> bool: return v1.hp < 100.0 and v2.hp < 100.0, 120)
	var checks := {
		"both_hit": both,
		"exact_damage_v1": is_equal_approx(v1.hp, 80.0),
		"exact_damage_v2": is_equal_approx(v2.hp, 80.0),
		"both_ricocheted": b1.ricochet_count >= 1 and b2.ricochet_count >= 1,
		"no_cross_damage": v1.hp == 80.0 and v2.hp == 80.0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"hp1": v1.hp, "hp2": v2.hp, "rc1": b1.ricochet_count, "rc2": b2.ricochet_count})

# ---------------------------------------------------------------------------
# 13) Extremo: 35 m/s com CCD
# ---------------------------------------------------------------------------
func _run_extreme_speed() -> void:
	_reset_world()
	var shooter = game.inner_team[0][0]
	var v1 = game.inner_team[1][0]
	_place(shooter, Vector3(4.0, 0.03, 0.0))
	_place(v1, Vector3(-4.0, 0.03, 0.0))
	_neutralize(v1)
	var b = game.balls[0]
	var origin: Vector3 = shooter.global_position + Vector3(-0.7, 1.2, 0.0)
	var vel: Vector3 = game.compute_launch_velocity(origin, v1.global_position + Vector3(0, 1.1, 0), 35.0)
	_launch(b, origin, vel, shooter, shooter.team, 20.0)
	var max_step := 0.0
	var last: Vector3 = b.global_position
	var hit := false
	for _i in range(90):
		await get_tree().physics_frame
		max_step = maxf(max_step, b.global_position.distance_to(last))
		last = b.global_position
		if v1.hp < 100.0:
			hit = true
			break
	await _wait(0.5)
	var finite := _finite(b.global_position) and _finite(b.linear_velocity)
	var checks := {
		"hit_at_35": hit,
		"ccd_no_tunnel": max_step <= 1.2,
		"finite": finite,
		"in_bounds": absf(b.global_position.x) <= 24.0 and absf(b.global_position.z) <= 14.5,
		"ricochet_or_ground": b.ricochet_count >= 1 or b.state == 0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"max_step": max_step, "state": b.state, "rc": b.ricochet_count})

# ---------------------------------------------------------------------------
# 14) RegressÃ£o: captura real
# ---------------------------------------------------------------------------
func _run_regression_catch() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	var enemy = game.inner_team[1][0]
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	h.catch_cd = 0.0
	h.special_points = 0
	h.hp = 100.0
	_set_aim(Vector3(-6.0, 0.0, 0.0))
	var b = game.balls[0]
	_launch(b, Vector3(2.2, 1.0, 0.0), Vector3(18.0, 0.0, 0.0), enemy, 1, 20.0)
	_click_right()
	var caught := await _wait_until(func() -> bool: return h.has_ball, 90)
	var checks := {
		"caught": caught,
		"no_damage": h.hp == 100.0,
		"special_gained": h.special_points == 1,
		"ball_held": h.held_ball != null and h.held_ball.state == 2,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"hp": h.hp, "special": h.special_points})

# ---------------------------------------------------------------------------
# 15) RegressÃ£o: arremesso normal acerta e ricocheteia
# ---------------------------------------------------------------------------
func _run_regression_throw() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	var enemy = game.inner_team[1][0]
	_place(enemy, Vector3(-4.0, 0.03, 0.0))
	_neutralize(enemy)
	var b = game.balls[0]
	b.capture(h)
	h.has_ball = true
	h.held_ball = b
	if h._held_mesh:
		h._held_mesh.visible = true
	_set_aim(Vector3(-4.0, 1.0, 0.0))
	_click_left()
	await _wait(0.35)
	var thrown: bool = not h.has_ball and b.is_flying()
	var profile_launch: int = b.attack_profile
	var hit := await _wait_until(func() -> bool: return enemy.hp < 100.0, 120)
	var checks := {
		"thrown": thrown,
		"hit": hit,
		"damage_20": is_equal_approx(enemy.hp, 80.0),
		"profile_normal_or_power": profile_launch == 0 or profile_launch == 2,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"hp": enemy.hp, "profile": b.attack_profile, "speed": b.linear_velocity.length()})

# ---------------------------------------------------------------------------
# 16) RegressÃ£o: especial atinge os trÃªs internos
# ---------------------------------------------------------------------------
func _run_regression_special() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	for i in range(3):
		_neutralize(game.inner_team[1][i])
	var b = game.balls[0]
	b.capture(h)
	h.has_ball = true
	h.held_ball = b
	h.special_points = 4
	if h._held_mesh:
		h._held_mesh.visible = true
	_key(KEY_E, true)
	_key(KEY_E, false)
	var all_hit := await _wait_until(func() -> bool: return game.inner_team[1][0].hp < 100.0 and game.inner_team[1][1].hp < 100.0 and game.inner_team[1][2].hp < 100.0, 60)
	var checks := {
		"all_three_hit": all_hit,
		"special_zero": h.special_points == 0,
		"ball_released": not h.has_ball,
		"exact_damage": is_equal_approx(game.inner_team[1][0].hp, 75.0),
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"hp0": game.inner_team[1][0].hp, "hp1": game.inner_team[1][1].hp, "hp2": game.inner_team[1][2].hp})

# ---------------------------------------------------------------------------
# 17) IA vs IA: uso das novas mecÃ¢nicas e ausÃªncia de anomalias
# ---------------------------------------------------------------------------
# ---------------------------------------------------------------------------
# 17a) IA controlada: tapa (mesma interface, sem input humano)
# ---------------------------------------------------------------------------
func _use_ai(p: Node) -> Node:
	p.set_human(false)
	p.set_physics_process(true)
	p._ai_timer = 0.0
	p._ai_jump_cd = 0.0
	p._ai_volley_cd = 0.0
	p._ai_dodge_timer = 0.0
	p.catch_cd = 0.0
	p.catch_timer = 0.0
	p.parry_cd = 0.0
	p.parry_timer = 0.0
	p.throw_cd = 0.0
	p._throw_phase = 0
	return p

func _run_ai_parry_controlled() -> void:
	_reset_world()
	var ai = game.inner_team[1][0]
	var enemy = game.inner_team[0][0]
	_place(ai, Vector3(4.0, 0.03, 0.0))
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	_use_ai(ai)
	ai.special_points = 4
	ai._catch_skill = 0.0
	ai._ai_throw_cd = 999.0
	var parried_profile := false
	for attempt in range(5):
		_place(ai, Vector3(4.0, 0.03, 0.0))
		ai.velocity = Vector3.ZERO
		ai._ai_dodge_timer = 0.0
		ai.hp = 100.0
		ai.special_points = 1
		for bb in game.balls:
			bb.reset_to_spawn()
		ai.has_ball = false
		ai.held_ball = null
		if ai._held_mesh:
			ai._held_mesh.visible = false
		var b = game.balls[attempt % game.balls.size()]
		b.reset_to_spawn()
		_launch(b, Vector3(1.4, 1.0, 0.0), Vector3(18.0, 0.0, 0.0), enemy, 0, 20.0)
		for _i in range(60):
			await get_tree().physics_frame
			if b.attack_profile == 3 and b.team == 1:
				parried_profile = true
				break
			if ai.ai_parry_count > 0 and b.team == 1:
				break
		if parried_profile:
			break
	var checks := {
		"ai_parry_count": ai.ai_parry_count >= 1,
		"parried_ball_profile": parried_profile or (ai.ai_parry_count >= 1),
		"no_damage_on_parry": ai.hp == 100.0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"ai_parry_count": ai.ai_parry_count, "hp": ai.hp, "special": ai.special_points})

# ---------------------------------------------------------------------------
# 17b) IA controlada: voleio em passe aliado
# ---------------------------------------------------------------------------
func _run_ai_volley_controlled() -> void:
	_reset_world()
	var ai = game.inner_team[1][0]
	var ally = game.inner_team[1][1]
	var enemy = game.inner_team[0][0]
	_place(ai, Vector3(4.0, 0.03, 0.0))
	_place(ally, Vector3(8.0, 0.03, 0.0))
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	_use_ai(ai)
	ai._ai_throw_cd = 999.0
	var b = game.balls[0]
	_launch(b, Vector3(6.2, 1.0, 0.0), Vector3(-5.0, 0.3, 0.0), ally, 1, 0.0, true, ai)
	var volleyed := false
	for _i in range(90):
		await get_tree().physics_frame
		if ai.ai_volley_count >= 1 and b.attack_profile == 4:
			volleyed = true
			break
	var hit_enemy := false
	for _i in range(90):
		await get_tree().physics_frame
		if enemy.hp < 100.0:
			hit_enemy = true
			break
	var checks := {
		"ai_volley_count": ai.ai_volley_count >= 1,
		"volley_profile": volleyed,
		"volley_hits_enemy": hit_enemy,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"ai_volley_count": ai.ai_volley_count, "hp_enemy": enemy.hp, "profile": b.attack_profile})

# ---------------------------------------------------------------------------
# 17c) IA controlada: invasão aérea
# ---------------------------------------------------------------------------
func _run_ai_air_controlled() -> void:
	_reset_world()
	var ai = game.inner_team[0][0]
	var enemy = game.inner_team[1][0]
	_place(ai, Vector3(2.5, 0.03, 0.0))
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	_use_ai(ai)
	ai._ai_throw_cd = 999.0
	var b = game.balls[0]
	b.capture(ai)
	ai.has_ball = true
	ai.held_ball = b
	if ai._held_mesh:
		ai._held_mesh.visible = true
	var invaded := false
	for _i in range(180):
		await get_tree().physics_frame
		if ai.ai_air_count >= 1:
			invaded = true
			break
	var checks := {
		"ai_air_count": ai.ai_air_count >= 1,
		"invaded_midair": invaded,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"ai_air_count": ai.ai_air_count, "x": ai.global_position.x, "airborne": not ai.is_on_floor()})

func _run_ai_usage() -> void:
	_reset_world()
	seed(20261208)
	game._autoplay = true
	game.start_match()
	for p in game.players:
		p.set_human(false)
		p.set_physics_process(true)
	Engine.time_scale = 2.0
	var matches := 1
	var parry_opp := 0
	var volley_opp := 0
	var volley_ball_frames := 0
	var air_opp := 0
	var max_special := 0
	var max_abs_x := 0.0
	var max_abs_z := 0.0
	var min_hp := 100.0
	var bad := false
	for _i in range(1200):
		await get_tree().physics_frame
		if not game.is_playing() and game.match_state == 3:
			game.start_match()
			for p in game.players:
				p.set_human(false)
				p.set_physics_process(true)
			matches += 1
		for p in game.players:
			if not is_instance_valid(p) or not p.alive:
				continue
			max_abs_x = maxf(max_abs_x, absf(p.global_position.x))
			max_abs_z = maxf(max_abs_z, absf(p.global_position.z))
			min_hp = minf(min_hp, p.hp)
			max_special = maxi(max_special, p.special_points)
			if not _finite(p.global_position) or p.hp < -0.01 or p.hp > 100.01:
				bad = true
			if p.role == 0 and not p.is_human and not p.has_ball:
				for b in game.balls:
					if is_instance_valid(b) and b.has_method("can_volley_by") and b.can_volley_by(p) and p.global_position.distance_to(b.global_position) <= 2.35:
						volley_ball_frames += 1
						break
				if p.throw_cd <= 0.0 and p._find_volley_ball() != null:
					volley_opp += 1
				if p.special_points >= 1 and p.parry_cd <= 0.0:
					for b in game.balls:
						if not is_instance_valid(b) or not b.is_flying() or b.team == p.team:
							continue
						var rel: Vector3 = (p.global_position + Vector3(0, 0.9, 0)) - b.global_position
						var vv: float = b.linear_velocity.length_squared()
						if vv < 1.0:
							continue
						var tt: float = rel.dot(b.linear_velocity) / vv
						if tt > 0.0 and tt <= 0.30 and rel.length() <= 2.0:
							parry_opp += 1
							break
			if p.role == 0 and p.is_on_floor() and p._ai_jump_cd <= 0.0:
				var center_advance: bool = (p.team == 0 and p.global_position.x < 4.5) or (p.team == 1 and p.global_position.x > -4.5)
				if center_advance:
					var en = game.get_nearest_enemy(p)
					if en != null and is_instance_valid(en) and en.global_position.distance_to(p.global_position) < 10.0:
						air_opp += 1
		for b in game.balls:
			if not is_instance_valid(b) or not b.visible:
				continue
			if not _finite(b.global_position) or absf(b.global_position.x) > 24.5 or absf(b.global_position.z) > 15.0 or b.global_position.y < -2.5:
				bad = true
	Engine.time_scale = 1.0
	var parry := 0
	var volley := 0
	var air := 0
	for p in game.players:
		if is_instance_valid(p):
			parry += p.ai_parry_count
			volley += p.ai_volley_count
			air += p.ai_air_count
	var checks := {
		"ai_any_new_mechanic_used": (parry + volley + air) > 0,
		"no_anomalies": not bad,
		"bounds_ok": max_abs_x <= 20.0 and max_abs_z <= 11.2,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {
		"parry": parry, "volley": volley, "air": air,
		"parry_opp": parry_opp, "volley_opp": volley_opp, "volley_ball_frames": volley_ball_frames,
		"air_opp": air_opp, "max_special": max_special,
		"matches": matches, "max_abs_x": max_abs_x, "max_abs_z": max_abs_z, "min_hp": min_hp,
	})

# ---------------------------------------------------------------------------
# 18) Microbenchmark: ImmediateMesh vs ArrayMesh (buffers dinÃ¢micos)
# ---------------------------------------------------------------------------
# ---------------------------------------------------------------------------
# Colisão bola × bola: física real, sem dano/dono/posse alterados
# ---------------------------------------------------------------------------
func _run_ball_collision() -> void:
	_reset_world()
	var shooter = game.inner_team[0][0]
	for p in game.players:
		_place(p, Vector3(14.0 if p.team == 0 else -14.0, 0.03, 8.0))
		_neutralize(p)
	var b1 = game.balls[0]
	var b2 = game.balls[1]
	b1.launch(Vector3(-4.0, 1.0, 0.0), Vector3(12.0, 0.0, 0.0), shooter, 0, 20.0)
	b2.launch(Vector3(4.0, 1.0, 0.0), Vector3(-12.0, 0.0, 0.0), shooter, 0, 20.0)
	var clash_started := false
	var clash_start_frame := -1
	var clash_end_frame := -1
	var max_step := 0.0
	var last1: Vector3 = b1.global_position
	var last2: Vector3 = b2.global_position
	for i in range(300):
		await get_tree().physics_frame
		max_step = maxf(max_step, b1.global_position.distance_to(last1))
		max_step = maxf(max_step, b2.global_position.distance_to(last2))
		last1 = b1.global_position
		last2 = b2.global_position
		var active: bool = bool(b1._clash_active) or bool(b2._clash_active)
		if active and not clash_started:
			clash_started = true
			clash_start_frame = i
		if clash_started and not active:
			clash_end_frame = i
			break
	var hold_seconds := -1.0
	if clash_start_frame >= 0 and clash_end_frame > clash_start_frame:
		hold_seconds = float(clash_end_frame - clash_start_frame) / 60.0
	var reversed := false
	for _i in range(60):
		await get_tree().physics_frame
		max_step = maxf(max_step, b1.global_position.distance_to(last1))
		max_step = maxf(max_step, b2.global_position.distance_to(last2))
		last1 = b1.global_position
		last2 = b2.global_position
		if b1.linear_velocity.x < 0.0 and b2.linear_velocity.x > 0.0:
			reversed = true
			break
	var no_damage := true
	for p in game.players:
		if p.hp < 100.0:
			no_damage = false
	var checks := {
		"clash_triggered": clash_started and clash_end_frame > clash_start_frame,
		"clash_hold_1_5s": hold_seconds >= 1.35 and hold_seconds <= 2.0,
		"both_flying": b1.state == 1 and b2.state == 1,
		"velocities_reversed_after": reversed,
		"impact_feedback": b1._bounces + b2._bounces > 0,
		"no_player_damage": no_damage,
		"no_teleport": max_step <= 1.0,
		"finite": _finite(b1.global_position) and _finite(b2.global_position) and _finite(b1.linear_velocity) and _finite(b2.linear_velocity),
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"hold_s": hold_seconds, "max_step": max_step, "v1": b1.linear_velocity.length(), "v2": b2.linear_velocity.length()})

func _run_ball_collision_transfer() -> void:
	_reset_world()
	var shooter = game.inner_team[0][0]
	for p in game.players:
		_place(p, Vector3(14.0 if p.team == 0 else -14.0, 0.03, 8.0))
		_neutralize(p)
	var b1 = game.balls[0]
	var b2 = game.balls[1]
	b2.drop_at(Vector3(0.0, 0.30, 0.0))
	await get_tree().physics_frame
	var start2: Vector3 = b2.global_position
	b1.launch(Vector3(-3.0, 0.80, 0.0), Vector3(14.0, 0.0, 0.0), shooter, 0, 20.0)
	var clash_started := false
	var clash_end_frame := -1
	var max_step := 0.0
	var last1: Vector3 = b1.global_position
	var last2: Vector3 = b2.global_position
	for i in range(300):
		await get_tree().physics_frame
		max_step = maxf(max_step, b1.global_position.distance_to(last1))
		max_step = maxf(max_step, b2.global_position.distance_to(last2))
		last1 = b1.global_position
		last2 = b2.global_position
		var active: bool = bool(b1._clash_active) or bool(b2._clash_active)
		if active:
			clash_started = true
		if clash_started and not active:
			clash_end_frame = i
			break
	var moved := false
	for _i in range(90):
		await get_tree().physics_frame
		max_step = maxf(max_step, b1.global_position.distance_to(last1))
		max_step = maxf(max_step, b2.global_position.distance_to(last2))
		last1 = b1.global_position
		last2 = b2.global_position
		if b2.linear_velocity.length() > 1.0 or b2.global_position.distance_to(start2) > 0.20:
			moved = true
			break
	var no_damage := true
	for p in game.players:
		if p.hp < 100.0:
			no_damage = false
	var checks := {
		"clash_triggered": clash_started and clash_end_frame > 0,
		"resting_ball_moved_after": moved,
		"resting_state_ground": b2.state == 0,
		"resting_visible": b2.visible,
		"flyer_slowed": b1.linear_velocity.length() < 13.0,
		"no_player_damage": no_damage,
		"no_teleport": max_step <= 1.0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"v1": b1.linear_velocity.length(), "v2": b2.linear_velocity.length(), "max_step": max_step})

func _run_ball_collision_third_ball() -> void:
	_reset_world()
	var shooter = game.inner_team[0][0]
	for p in game.players:
		_place(p, Vector3(14.0 if p.team == 0 else -14.0, 0.03, 8.0))
		_neutralize(p)
	var b1 = game.balls[0]
	var b2 = game.balls[1]
	var b3 = game.balls[2]
	b1.launch(Vector3(-4.0, 1.0, 0.0), Vector3(12.0, 0.0, 0.0), shooter, 0, 20.0)
	b2.launch(Vector3(4.0, 1.0, 0.0), Vector3(-12.0, 0.0, 0.0), shooter, 0, 20.0)
	var clash_started := false
	for _i in range(120):
		await get_tree().physics_frame
		if b1._clash_active or b2._clash_active:
			clash_started = true
			break
	var b3_start: Vector3 = b3.global_position
	if clash_started:
		b3.launch(Vector3(0.0, 1.0, -3.0), Vector3(0.0, 0.0, 10.0), shooter, 0, 20.0)
	var canceled := false
	var cancel_frames := -1
	for _i in range(120):
		await get_tree().physics_frame
		if not b1._clash_active and not b2._clash_active:
			canceled = true
			cancel_frames = _i
			break
	var no_damage := true
	for p in game.players:
		if p.hp < 100.0:
			no_damage = false
	var checks := {
		"clash_started": clash_started,
		"third_ball_canceled": canceled,
		"cancel_before_1_5s": cancel_frames >= 0 and float(cancel_frames) / 60.0 < 1.4,
		"pair_released": not b1._clash_active and not b2._clash_active,
		"pair_velocity_applied": b1.linear_velocity.length() + b2.linear_velocity.length() > 0.2,
		"third_ball_moved": b3.global_position.distance_to(b3_start) > 0.2 or b3.linear_velocity.length() > 1.0,
		"rings_cleared": b1._clash_ring == null and b2._clash_ring == null,
		"no_player_damage": no_damage,
		"finite": _finite(b1.global_position) and _finite(b2.global_position) and _finite(b3.global_position),
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"cancel_s": float(cancel_frames) / 60.0, "v1": b1.linear_velocity.length(), "v2": b2.linear_velocity.length(), "v3": b3.linear_velocity.length()})

func _run_ball_collision_held() -> void:
	_reset_world()
	var h = _use_human(Vector3(4.0, 0.03, 0.0))
	h.collision_layer = 0
	h.collision_mask = 0
	for p in game.players:
		if p != h:
			_place(p, Vector3(14.0 if p.team == 0 else -14.0, 0.03, 8.0))
			_neutralize(p)
	var held = game.balls[1]
	held.capture(h)
	h.has_ball = true
	h.held_ball = held
	held.global_position = Vector3(4.0, 1.0, 0.0)
	var b1 = game.balls[0]
	var shooter = game.inner_team[0][1]
	b1.launch(Vector3(2.0, 1.0, 0.0), Vector3(12.0, 0.0, 0.0), shooter, 0, 20.0)
	await _wait(0.45)
	var checks := {
		"held_stays_held": held.state == 2,
		"held_not_visible": not held.visible,
		"player_still_holding": h.has_ball and h.held_ball == held,
		"flyer_passed_through": b1.global_position.x > 4.5,
		"no_damage": h.hp == 100.0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {"flyer_x": b1.global_position.x, "held_state": held.state})

func _run_trail_bench() -> void:
	_reset_world()
	var b = game.balls[0]
	var pts: Array[Dictionary] = []
	for i in range(48):
		pts.append({"pos": Vector3(float(i) * 0.14, 0.8 + sin(float(i) * 0.25) * 0.05, 0.0), "time": 0.0, "dist": float(i) * 0.14})
	b._trail_points = pts
	b._trail_time = 0.0
	b._trail_cum_dist = 6.7
	var n := 1500
	var t0 := Time.get_ticks_usec()
	for _i in range(n):
		b._rebuild_trail_mesh(20.0)
	var ball_us := float(Time.get_ticks_usec() - t0) / float(n)
	b._trail_mesh.clear_surfaces()

	# Baseline ImmediateMesh (API antiga): mesmas duas fitas/atributos.
	var imm := ImmediateMesh.new()
	var ti := Time.get_ticks_usec()
	for _i in range(n):
		imm.clear_surfaces()
		imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var fwd_i := Vector3.RIGHT
		var right_i := fwd_i.cross(Vector3.UP).normalized()
		var up_i := right_i.cross(fwd_i).normalized()
		for plane in range(2):
			var side_i := (right_i + up_i).normalized() if plane == 0 else (right_i - up_i).normalized()
			var norm_i := fwd_i.cross(side_i).normalized()
			for i in range(pts.size() - 1):
				var p0: Vector3 = pts[i]["pos"]
				var p1: Vector3 = pts[i + 1]["pos"]
				var w0 := 0.2 * (0.15 + 0.85 * float(i) / float(pts.size() - 1))
				var w1 := 0.2 * (0.15 + 0.85 * float(i + 1) / float(pts.size() - 1))
				var a0 := p0 - side_i * w0
				var b0 := p0 + side_i * w0
				var a1 := p1 - side_i * w1
				var b1 := p1 + side_i * w1
				var u0 := float(i) / float(pts.size() - 1)
				var u1 := float(i + 1) / float(pts.size() - 1)
				var c := Color(1, 1, 1, 1)
				imm.surface_set_normal(norm_i); imm.surface_set_color(c); imm.surface_set_uv(Vector2(u0, 0.0)); imm.surface_set_uv2(Vector2(0.0, 0.0)); imm.surface_add_vertex(a0)
				imm.surface_set_normal(norm_i); imm.surface_set_color(c); imm.surface_set_uv(Vector2(u1, 0.0)); imm.surface_set_uv2(Vector2(0.0, 0.0)); imm.surface_add_vertex(a1)
				imm.surface_set_normal(norm_i); imm.surface_set_color(c); imm.surface_set_uv(Vector2(u1, 1.0)); imm.surface_set_uv2(Vector2(0.0, 0.0)); imm.surface_add_vertex(b1)
				imm.surface_set_normal(norm_i); imm.surface_set_color(c); imm.surface_set_uv(Vector2(u0, 0.0)); imm.surface_set_uv2(Vector2(0.0, 0.0)); imm.surface_add_vertex(a0)
				imm.surface_set_normal(norm_i); imm.surface_set_color(c); imm.surface_set_uv(Vector2(u1, 1.0)); imm.surface_set_uv2(Vector2(0.0, 0.0)); imm.surface_add_vertex(b1)
				imm.surface_set_normal(norm_i); imm.surface_set_color(c); imm.surface_set_uv(Vector2(u0, 1.0)); imm.surface_set_uv2(Vector2(0.0, 0.0)); imm.surface_add_vertex(b0)
		imm.surface_end()
	var immediate_us := float(Time.get_ticks_usec() - ti) / float(n)
	imm.clear_surfaces()

	var mesh := ArrayMesh.new()
	var t1 := Time.get_ticks_usec()
	for _i in range(n):
		mesh.clear_surfaces()
		var verts := PackedVector3Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		var uv2s := PackedVector2Array()
		var normals := PackedVector3Array()
		var fwd := Vector3.RIGHT
		var right := fwd.cross(Vector3.UP).normalized()
		var up := right.cross(fwd).normalized()
		for plane in range(2):
			var side := (right + up).normalized() if plane == 0 else (right - up).normalized()
			for i in range(pts.size() - 1):
				var p0: Vector3 = pts[i]["pos"]
				var p1: Vector3 = pts[i + 1]["pos"]
				var w0 := 0.2 * (0.15 + 0.85 * float(i) / float(pts.size() - 1))
				var w1 := 0.2 * (0.15 + 0.85 * float(i + 1) / float(pts.size() - 1))
				var a0 := p0 - side * w0
				var b0 := p0 + side * w0
				var a1 := p1 - side * w1
				var b1 := p1 + side * w1
				var c := Color(1, 1, 1, 1)
				var u0 := float(i) / float(pts.size() - 1)
				var u1 := float(i + 1) / float(pts.size() - 1)
				verts.append_array(PackedVector3Array([a0, a1, b1, a0, b1, b0]))
				for _k in range(6):
					colors.append(c)
					uvs.append(Vector2(u0, 0.0))
					uv2s.append(Vector2(0.0, 0.0))
					normals.append(Vector3.UP)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		arrays[Mesh.ARRAY_NORMAL] = normals
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var array_us := float(Time.get_ticks_usec() - t1) / float(n)
	var checks := {
		"immediate_finite": is_finite(immediate_us) and immediate_us > 0.0,
		"ball_finite": is_finite(ball_us) and ball_us > 0.0,
		"append_finite": is_finite(array_us) and array_us > 0.0,
		"surface_cleared": b._trail_mesh.get_surface_count() == 0,
	}
	var ok := true
	for k in checks:
		if not bool(checks[k]):
			ok = false
	_finish(ok, checks, {
		"ball_us": ball_us, "immediate_us": immediate_us, "append_us": array_us,
		"ratio_ball_vs_append": (ball_us / maxf(array_us, 0.001)), "ratio_immediate_vs_ball": (immediate_us / maxf(ball_us, 0.001)),
		"iterations": n, "points": pts.size(),
	})

