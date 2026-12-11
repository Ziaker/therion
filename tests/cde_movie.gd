extends Node
## Video de B (momentum no pulo), C (embalo do sprint), D (invasao pelo chao) e E (dois toques).
## Camera do proprio jogo seguindo o humano; entrada injetada nas acoes de movimento.
## Nao abre opcoes nem salva nada no arquivo de opcoes do criador.
const MainScene: PackedScene = preload("res://main.tscn")
var main
var h
var title: Label
var live: Label
var dir_txt := "solto"
var extra := ""

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _ready() -> void:
	await _wait(0.3)
	main = MainScene.instantiate()
	add_child(main)
	await _wait(0.6)
	main.set("_autoplay", false)
	main.set("countdown_enabled", false)
	main.call("start_match")
	await _wait(0.6)
	main.set("time_left", 99999.0)
	h = main.human
	var cl := CanvasLayer.new(); cl.layer = 100; add_child(cl)
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0.72)
	bg.position = Vector2(0, 96); bg.size = Vector2(1280, 120); cl.add_child(bg)
	title = _mk_label(cl, Vector2(20, 100), 26)
	live = _mk_label(cl, Vector2(20, 136), 19)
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
	await _seg_b()
	await _seg_c()
	await _seg_d()
	await _seg_e()
	_release_all()
	title.text = "Fim"
	await _wait(0.8)
	get_tree().quit()

func _mk_label(cl: CanvasLayer, pos: Vector2, size: int) -> Label:
	var l := Label.new(); l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	cl.add_child(l)
	return l

func _physics_process(_d: float) -> void:
	if h == null or live == null:
		return
	var hv := Vector2(h.velocity.x, h.velocity.z)
	live.text = "vel. horizontal %.2f m/s  %s  correndo=%s  direcional: %s\nAGI %d  controle no ar %.0f%%  embalo do sprint %.0f%% (sprint base %.2f m/s)  bola na mao=%s  x=%.2f\n%s" % [
		hv.length(), "NO CHAO" if h.is_on_floor() else "NO AR", "sim" if h.sprinting else "nao", dir_txt,
		h.stats_effective().z, h.stat_air_control() * 100.0, float(h.get("_sprint_bonus")) * 100.0, h.stat_sprint_speed(),
		"sim" if h.has_ball else "nao", h.global_position.x, extra]

func _set_agi(agi: int) -> void:
	var rt = h.get("stats_runtime")
	if rt != null:
		var b: Vector4i = rt.get("_base")
		rt.set("_base", Vector4i(b.x, b.y, agi, b.w))

func _release_all() -> void:
	for a in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)
	dir_txt = "solto"

func _press_world(d: Vector3, label: String) -> void:
	_release_all()
	dir_txt = label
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
	extra = ""
	await _wait(0.6)

func _seg_b() -> void:
	for agi in [0, 10]:
		_set_agi(agi)
		for mode in ["solto no ar", "para tras no ar"]:
			title.text = "B - pulo correndo, AGI %d, direcional %s" % [agi, mode]
			await _place(Vector3(8, 0.03, -10))
			h.debug_sprint = true
			_press_world(Vector3(0, 0, 1), "para frente (+z)")
			await _wait(0.7)
			h.velocity.y = h.stat_jump_velocity()
			await _frames(2)
			if mode == "solto no ar":
				_release_all()
			else:
				_press_world(Vector3(0, 0, -1), "para tras (-z)")
			await _wait(1.6)
			_release_all()
	_set_agi(5)

func _seg_c() -> void:
	title.text = "C - sprint longo: a velocidade sobe 2%/s + 2%/s por AGI (AGI 5 = 12%/s)"
	await _place(Vector3(16.5, 0.03, -10.5))
	h.debug_sprint = true
	_press_world(Vector3(-0.62, 0, 0.78).normalized(), "diagonal")
	await _wait(2.6)
	title.text = "C - soltou o sprint: o embalo cai a zero em 0,7 s (slider em Opcoes)"
	h.debug_sprint = false
	await _wait(1.4)
	_release_all()
	await _wait(0.6)

func _seg_d() -> void:
	for mode in ["segurando para o campo rival", "soltando o direcional ao cruzar"]:
		title.text = "D - invasao pelo chao com a bola (%s): solta a bola e e puxado de volta a 15 m/s2" % mode
		await _place(Vector3(9, 0.03, 0))
		var b = main.balls[0]
		b.freeze = false
		b.reset_to_spawn()
		b.capture(h)
		h.has_ball = true
		h.held_ball = b
		if h._held_mesh:
			h._held_mesh.visible = true
		h.debug_sprint = true
		_press_world(Vector3(-1, 0, 0), "para o campo rival (-x)")
		var crossed := false
		for i in range(210):
			await get_tree().physics_frame
			if not crossed and h.global_position.x < 0.7:
				crossed = true
				extra = "cruzou o centro pelo chao: soltou a bola"
				if mode == "soltando o direcional ao cruzar":
					_release_all()
		_release_all()
		await _wait(0.4)
		b.freeze = true
		b.global_position = Vector3(80, 1, 80)
		h.has_ball = false
		h.held_ball = null

func _seg_e() -> void:
	for gap in [0.2, 0.3]:
		title.text = "E - dois toques em W com %.1f s entre eles, segurando o segundo (janela: 0,25 s)" % gap
		await _place(Vector3(9, 0.03, -10))
		Input.action_press(&"move_up")
		dir_txt = "W (1o toque)"
		await _frames(4)
		Input.action_release(&"move_up")
		dir_txt = "solto"
		await _frames(int(round(gap * 60.0)) - 4)
		Input.action_press(&"move_up")
		dir_txt = "W segurado (2o toque)"
		await _wait(1.5)
		_release_all()
		await _wait(0.6)
