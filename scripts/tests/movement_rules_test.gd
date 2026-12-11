extends SceneTree
## Regressao das regras de movimento decididas pelo criador em 2026-12-11:
## B momentum no pulo (30% + 5%/AGI de controle aereo; sem input nao freia),
## C embalo do sprint (2%/s + 2%/s por AGI; decai a zero no tempo do slider; congela no ar),
## D invasao pelo chao (forca de volta 15 m/s2; solta a bola ao cruzar pelo chao),
## E dois toques (janela 0,25 s; toggle), IA freia antes da linha com a bola,
## bola contida pelo cercado invisivel (sem teleporte).
## Run: godot --headless --path game --script res://scripts/tests/movement_rules_test.gd
## Arquivos user:// vao para user://test_* (scripts/core/user_paths.gd).

var main = null
var h = null
var failures: Array[String] = []
var checks := 0
var notes: Array[String] = []

func _init() -> void:
	_run.call_deferred()

func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame

func _set_agi(agi: int) -> void:
	var rt = h.get("stats_runtime")
	if rt != null:
		var b: Vector4i = rt.get("_base")
		rt.set("_base", Vector4i(b.x, b.y, agi, b.w))

func _release_all() -> void:
	for a in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)

func _press_world(d: Vector3) -> void:
	_release_all()
	var basis: Basis = main.get_camera_movement_basis()
	var r := Vector3(basis.x.x, 0, basis.x.z).normalized()
	var f := Vector3(-basis.z.x, 0, -basis.z.z).normalized()
	var ix := d.dot(r)
	var iy := -d.dot(f)
	if ix > 0.01: Input.action_press(&"move_right", ix)
	if ix < -0.01: Input.action_press(&"move_left", -ix)
	if iy > 0.01: Input.action_press(&"move_down", iy)
	if iy < -0.01: Input.action_press(&"move_up", -iy)

func _place(pos: Vector3) -> void:
	_release_all()
	h.debug_sprint = false
	h.global_position = pos
	h.velocity = Vector3.ZERO
	h._knockback_vel = Vector3.ZERO
	h._sprint_bonus = 0.0
	h._run_momentum = 0.0
	await _frames(20)

func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	main.settings.persist = false
	main._autoplay = false
	main.countdown_enabled = false
	main.start_match()
	await _frames(3)
	main.time_left = 99999.0
	h = main.human
	var park := 0
	for p in main.players:
		if p == h:
			continue
		p.set_physics_process(false)
		p.global_position = Vector3(60 + park * 3, 0, 60)
		park += 1
	for b in main.balls:
		b.freeze = true
		b.global_position = Vector3(80, 1, 80 + b.get_index())
	await _test_air()
	await _test_sprint_bonus()
	await _test_ground_invasion()
	await _test_double_tap()
	await _test_jump_while_invaded()
	await _test_ai_stops_at_line()
	await _test_enclosure()
	_release_all()
	print("MOVE_TEST checks=%d failures=%s" % [checks, str(failures)])
	for n in notes:
		print("MOVE_NOTE " + n)
	quit(0 if failures.is_empty() else 1)

func _test_air() -> void:
	_check(is_equal_approx(StatsRules_air(0), 0.30) and is_equal_approx(StatsRules_air(10), 0.80), "controle_aereo_30_80")
	for agi in [0, 10]:
		_set_agi(agi)
		for mode in ["solto", "tras"]:
			await _place(Vector3(8, 0.03, -10))
			h.debug_sprint = true
			_press_world(Vector3(0, 0, 1))
			await _frames(40)
			h.velocity.y = h.stat_jump_velocity()
			await _frames(2)
			if mode == "solto":
				_release_all()
			else:
				_press_world(Vector3(0, 0, -1))
			var v0: float = h.velocity.z
			await _frames(12)
			var v1: float = h.velocity.z
			var airborne: bool = not h.is_on_floor()
			if mode == "solto":
				_check(airborne and absf(v1 - v0) < 0.01, "ar_sem_input_conserva_agi%d" % agi)
			else:
				var expected: float = h.ACCEL * h.stat_air_control() * (12.0 / 60.0)
				_check(airborne and absf((v0 - v1) - expected) < 0.15, "ar_controle_proporcional_agi%d" % agi)
				notes.append("AGI %d: no ar, 12 quadros para tras tiraram %.2f m/s (esperado %.2f)" % [agi, v0 - v1, expected])
			_release_all()
			await _frames(60)
	_set_agi(5)

func StatsRules_air(agi: int) -> float:
	return load("res://scripts/stats/stat_rules.gd").air_control(agi)

func _test_sprint_bonus() -> void:
	_set_agi(10)
	await _place(Vector3(16, 0.03, -10))
	h.debug_sprint = true
	_press_world(Vector3(0, 0, 1))
	for i in range(120):
		await physics_frame
		if h.global_position.z > 9.0:
			h.global_position.z = -10.0
	var b2: float = h._sprint_bonus
	_check(absf(b2 - 0.44) < 0.02, "embalo_agi10_2s_44pct")
	# no ar nao cresce nem decai
	h.velocity.y = h.stat_jump_velocity()
	await _frames(3)
	var ba: float = h._sprint_bonus
	await _frames(10)
	_check(not h.is_on_floor() and is_equal_approx(ba, h._sprint_bonus), "embalo_congela_no_ar")
	await _frames(60)
	# decai no tempo do slider
	main.sprint_decay_time = 0.3
	h.debug_sprint = false
	var t := 0
	while h._sprint_bonus > 0.0 and t < 200:
		await physics_frame
		t += 1
	_check(absf(t / 60.0 - 0.3) < 0.04, "embalo_decai_em_0_3s")
	main.sprint_decay_time = 0.7
	_release_all()
	_set_agi(5)

func _test_ground_invasion() -> void:
	# Regra do criador: invadido pelo chao o direcional age normal (ACCEL 38) e a forca de volta
	# de 15 m/s2 soma por cima. Segurando para o rival ele avanca; soltando, volta ao proprio campo.
	await _place(Vector3(9, 0.03, 0))
	var b = main.balls[0]
	b.freeze = false
	b.reset_to_spawn()
	b.capture(h)
	h.has_ball = true
	h.held_ball = b
	h.debug_sprint = true
	_press_world(Vector3(-1, 0, 0))
	var dropped_at := 99.0
	var steady := []
	for i in range(150):
		await physics_frame
		if dropped_at > 50.0 and not h.has_ball:
			dropped_at = h.global_position.x
		if h.global_position.x < -1.0 and h.global_position.x > -10.0 and h.is_on_floor():
			# alvo no mesmo quadro: sprint x (1 + embalo); com a forca, o regime fica 0,25 m/s abaixo
			steady.append(h.velocity.x + h.stat_sprint_speed() * (1.0 + h._sprint_bonus))
	_check(dropped_at < 1.0, "solta_bola_ao_cruzar")
	var lag := 0.0
	for v in steady:
		lag = maxf(lag, v)
	# Com a forca de volta, a velocidade fica ate 15/60 m/s abaixo do alvo (a ACCEL repoe a cada quadro).
	_check(steady.size() > 5 and lag > 0.0 and lag < 0.3, "forca_de_volta_soma_a_accel")
	var depth: float = 0.7 - h.global_position.x
	h.debug_sprint = false
	_release_all()
	for i in range(60):
		await physics_frame # frenagem normal ao soltar (ACCEL 38)
	var x_rel: float = h.global_position.x
	for i in range(120):
		await physics_frame
	var drift: float = (h.global_position.x - x_rel) / 2.0
	_check(drift > 0.1 and h.velocity.x > 0.0, "solto_deriva_para_casa")
	notes.append("invasao pelo chao: soltou a bola em x=%.2f; segurando para o rival, atraso max %.2f m/s em relacao ao alvo; entrou %.2f m; com o direcional solto deriva para casa a %.2f m/s" % [dropped_at, lag, depth, drift])
	b.freeze = true
	b.global_position = Vector3(80, 1, 80)
	h.has_ball = false
	h.held_ball = null

func _tap_twice(gap: float) -> int:
	await _place(Vector3(9, 0.03, -10))
	await _frames(30)
	Input.action_press(&"move_up")
	await _frames(4)
	Input.action_release(&"move_up")
	await _frames(int(round(gap * 60.0)) - 4)
	Input.action_press(&"move_up")
	var sf := 0
	for i in range(30):
		await physics_frame
		if h.sprinting:
			sf += 1
	Input.action_release(&"move_up")
	await _frames(2)
	_check(not h.sprinting, "dois_toques_para_ao_soltar_%.1f" % gap)
	return sf

func _test_double_tap() -> void:
	main.double_tap_sprint = true
	_check(await _tap_twice(0.2) == 30, "dois_toques_0_2_corre")
	_check(await _tap_twice(0.3) == 0, "dois_toques_0_3_nao_corre")
	main.double_tap_sprint = false
	_check(await _tap_twice(0.2) == 0, "dois_toques_desligado")
	main.double_tap_sprint = true

func _test_ai_stops_at_line() -> void:
	var ai = main.inner_team[0][1]
	ai.set_physics_process(true)
	ai.global_position = Vector3(6, 0.03, 4)
	ai.velocity = Vector3.ZERO
	var b = main.balls[1]
	b.freeze = false
	b.reset_to_spawn()
	b.capture(ai)
	ai.has_ball = true
	ai.held_ball = b
	ai._ai_timer = 999.0
	ai._ai_dir = Vector3(-1, 0, 0)
	ai._ai_invade = false
	var min_x := 99.0
	for i in range(180):
		await physics_frame
		ai._ai_dir = Vector3(-1, 0, 0)
		ai._ai_timer = 999.0
		ai._ai_target = null
		ai.throw_cd = 999.0
		min_x = minf(min_x, ai.global_position.x)
	_check(ai.has_ball and min_x >= 0.7 - 0.05, "ia_freia_antes_da_linha_com_bola")
	notes.append("IA com a bola andando para o centro parou em x min %.2f (linha do time em 0,70), bola na mao=%s" % [min_x, str(ai.has_ball)])
	ai.set_physics_process(false)
	ai.global_position = Vector3(70, 0, 70)
	b.freeze = true
	b.global_position = Vector3(80, 1, 82)

func _test_enclosure() -> void:
	var b = main.balls[1]
	var thrower = main.inner_team[1][0]
	b.freeze = false
	b.reset_to_spawn()
	await physics_frame
	b.launch(Vector3(9, 1.5, 8), Vector3(1.0, 10.0, 12.0), thrower, 1, 10.0)
	var max_jump := 0.0
	var prev: Vector3 = b.global_position
	var max_y := 0.0
	var outside := false
	for i in range(240):
		await physics_frame
		var p: Vector3 = b.global_position
		max_jump = maxf(max_jump, p.distance_to(prev) - b.linear_velocity.length() / 60.0 * 1.5)
		max_y = maxf(max_y, p.y)
		if absf(p.x) > 22.0 or absf(p.z) > 15.7:
			outside = true
		prev = p
	_check(max_y > 2.61 and not outside, "lob_acima_da_muralha_fica_dentro")
	_check(max_jump < 0.25, "bola_sem_teleporte")
	notes.append("lob contra a muralha: altura max %.2f m, saiu=%s, maior salto %.3f m" % [max_y, str(outside), max_jump])

func _test_jump_while_invaded() -> void:
	# Invadiu pelo chao alem de AIR_INVASION_DEPTH (2,8 m) e pulou: sem tranco de velocidade.
	await _place(Vector3(-4.0, 0.03, 0))
	h.velocity = Vector3.ZERO
	h.velocity.y = h.stat_jump_velocity()
	var prev_vx: float = h.velocity.x
	var max_dv := 0.0
	for i in range(40):
		await physics_frame
		if not h.is_on_floor():
			max_dv = maxf(max_dv, absf(h.velocity.x - prev_vx))
		prev_vx = h.velocity.x
	_check(max_dv < 0.3, "pulo_invadido_sem_tranco")
	notes.append("pulo a 4,7 m dentro do campo rival: maior variacao de vel. x por quadro no ar %.2f m/s" % max_dv)
