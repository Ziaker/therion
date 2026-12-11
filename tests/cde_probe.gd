extends Node
## Antes/depois de B (momentum no pulo), C (embalo do sprint), D (invasao pelo chao) e E (dois toques).
## Nao abre o menu de opcoes e nao chama save: o arquivo de opcoes do criador nao e tocado.
const MainScene: PackedScene = preload("res://main.tscn")
var main
var h

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _ready() -> void:
	await _wait(0.3)
	main = MainScene.instantiate()
	add_child(main)
	await _wait(0.4)
	main.set("_autoplay", false)
	main.set("countdown_enabled", false)
	main.call("start_match")
	await _wait(0.5)
	main.set("time_left", 99999.0)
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
	await _test_b()
	await _test_c()
	await _test_d()
	await _test_e()
	_release_all()
	get_tree().quit()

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
	if d == Vector3.ZERO:
		return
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
	h.set("_knockback_vel", Vector3.ZERO)
	h.set("_sprint_bonus", 0.0)
	h._run_momentum = 0.0
	await _frames(20)

# B: pulo correndo em +z; sem input e com input para tras; AGI 0 e 10.
func _test_b() -> void:
	for agi in [0, 10]:
		_set_agi(agi)
		for mode in ["sem input", "input para tras"]:
			await _place(Vector3(8, 0.03, -10))
			h.debug_sprint = true
			_press_world(Vector3(0, 0, 1))
			await _frames(40)
			h.velocity.y = h.stat_jump_velocity()
			await _frames(2)
			if mode == "sem input":
				_release_all()
			else:
				_press_world(Vector3(0, 0, -1))
			var line := ""
			for i in range(80):
				await get_tree().physics_frame
				if i % 6 == 0:
					line += " %.2f" % h.velocity.z
				if i > 2 and h.is_on_floor():
					line += " | pousou vz=%.2f" % h.velocity.z
					break
			var ctrl := "%.0f%%" % (h.stat_air_control() * 100.0) if h.has_method("stat_air_control") else "100% (ACCEL inteiro)"
			print("PB AGI=%d controle=%s %s: vz a cada 6 quadros%s" % [agi, ctrl, mode, line])
			_release_all()
	_set_agi(5)

# C: curva da velocidade de sprint por segundo (AGI 0 e 10) e decaimento com 0,3 / 0,7 / 2 s.
func _test_c() -> void:
	for agi in [0, 10]:
		_set_agi(agi)
		await _place(Vector3(16, 0.03, -10))
		h.debug_sprint = true
		_press_world(Vector3(0, 0, 1))
		var line := ""
		for s in range(1, 6):
			for i in range(60):
				await get_tree().physics_frame
				# o sujeito volta ao inicio quando chega perto da borda (so no teste); a velocidade nao muda
				if h.global_position.z > 9.0:
					h.global_position.z = -10.0
			line += " t=%ds %.2f m/s (embalo %.0f%%)" % [s, Vector2(h.velocity.x, h.velocity.z).length(), float(h.get("_sprint_bonus") if h.get("_sprint_bonus") != null else 0.0) * 100.0]
		print("PC AGI=%d sprint base %.2f:%s" % [agi, h.stat_sprint_speed(), line])
	_set_agi(5)
	for decay in [0.3, 0.7, 2.0]:
		main.set("sprint_decay_time", decay)
		await _place(Vector3(16, 0.03, -10))
		h.debug_sprint = true
		_press_world(Vector3(0, 0, 1))
		for i in range(150):
			await get_tree().physics_frame
			if h.global_position.z > 9.0:
				h.global_position.z = -10.0
		var b0 = h.get("_sprint_bonus")
		h.debug_sprint = false
		var line := ""
		var t0 := -1
		for i in range(150):
			await get_tree().physics_frame
			if h.global_position.z > 9.0:
				h.global_position.z = -10.0
			var b = h.get("_sprint_bonus")
			if i % 6 == 5:
				line += " %.0f%%" % (float(b if b != null else 0.0) * 100.0)
			if t0 < 0 and b != null and float(b) <= 0.0:
				t0 = i + 1
		print("PC decaimento slider=%.1fs: embalo ao soltar o sprint %.0f%%, a cada 0,1 s:%s | zerou em %s" % [decay, float(b0 if b0 != null else 0.0) * 100.0, line, ("%.2f s" % (t0 / 60.0)) if t0 > 0 else "nunca"])
	main.set("sprint_decay_time", 0.7)
	_release_all()

# D: invasao pelo chao com a bola na mao, correndo para o campo rival.
func _test_d() -> void:
	for mode in ["segurando para o rival", "solta ao cruzar"]:
		await _place(Vector3(9, 0.03, 0))
		var b = main.balls[0]
		b.freeze = false
		b.reset_to_spawn()
		b.capture(h)
		h.has_ball = true
		h.held_ball = b
		h.debug_sprint = true
		_press_world(Vector3(-1, 0, 0))
		var min_x := 99.0
		var drop_info := "nao soltou"
		var crossed_at := -1
		var back_at := -1
		for i in range(360):
			await get_tree().physics_frame
			min_x = minf(min_x, h.global_position.x)
			if crossed_at < 0 and h.global_position.x < 0.7:
				crossed_at = i
				if mode == "solta ao cruzar":
					_release_all()
			if drop_info == "nao soltou" and not h.has_ball:
				drop_info = "soltou no quadro %d em x=%.2f, bola em (%.2f, %.2f, %.2f) estado %d" % [i, h.global_position.x, b.global_position.x, b.global_position.y, b.global_position.z, b.state]
			if crossed_at >= 0 and back_at < 0 and h.global_position.x >= 0.7:
				back_at = i
		print("PD %s: invasao max %.2f m alem do centro (x min %.2f), voltou ao campo em %s; %s; bola ao fim em (%.2f, %.2f, %.2f) estado %d" % [mode, 0.7 - min_x, min_x, ("%.2f s" % ((back_at - crossed_at) / 60.0)) if back_at >= 0 else "nao voltou", drop_info, b.global_position.x, b.global_position.y, b.global_position.z, b.state])
		_release_all()
		b.freeze = true
		b.global_position = Vector3(80, 1, 80)

# E: dois toques com 0,2 s e 0,3 s entre os toques (press a press), segurando o segundo.
func _test_e() -> void:
	for gap in [0.2, 0.3]:
		await _place(Vector3(9, 0.03, -10))
		await _frames(30)
		Input.action_press(&"move_up")
		await _frames(4)
		Input.action_release(&"move_up")
		await _frames(int(round(gap * 60.0)) - 4)
		Input.action_press(&"move_up")
		var sprint_frames := 0
		var vmax := 0.0
		for i in range(60):
			await get_tree().physics_frame
			if h.sprinting:
				sprint_frames += 1
			vmax = maxf(vmax, Vector2(h.velocity.x, h.velocity.z).length())
		Input.action_release(&"move_up")
		await _frames(3)
		var after_release: bool = h.sprinting
		print("PE intervalo %.1fs: correu %d de 60 quadros, vel max %.2f m/s (andar %.2f, correr %.2f); soltou a tecla -> correndo=%s" % [gap, sprint_frames, vmax, h.stat_run_speed(), h.stat_sprint_speed(), str(after_release)])
	main.set("double_tap_sprint", false)
	await _place(Vector3(9, 0.03, -10))
	await _frames(30)
	Input.action_press(&"move_up")
	await _frames(4)
	Input.action_release(&"move_up")
	await _frames(8)
	Input.action_press(&"move_up")
	var sf := 0
	for i in range(60):
		await get_tree().physics_frame
		if h.sprinting:
			sf += 1
	Input.action_release(&"move_up")
	print("PE toggle desligado, intervalo 0,2s: correu %d de 60 quadros" % sf)
	main.set("double_tap_sprint", true)
