extends Node
## Video dos itens 1 (bonus de corrida por direcao), 3 (sem controle no ar) e 4 (knockback no ar).
## Camera do proprio jogo seguindo o humano; entrada injetada pelas acoes de movimento.
const MainScene: PackedScene = preload("res://main.tscn")
var main
var h
var title: Label
var live: Label
var last_throw := ""
var watch_ball: Node = null
var dir_txt := "-"
var watch5: Node = null
var cam5: Camera3D = null
func _process(_d: float) -> void:
	if cam5 != null:
		cam5.current = true
func _cam_at(from: Vector3, to: Vector3) -> void:
	if cam5 == null:
		cam5 = Camera3D.new()
		cam5.fov = 60.0
		add_child(cam5)
	cam5.global_position = from
	cam5.look_at(to)
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _ready() -> void:
	await _wait(0.3)
	main = MainScene.instantiate()
	add_child(main)
	await _wait(0.6)
	main.set("_autoplay", false)
	main.set("countdown_enabled", false)
	main.set("auto_pause", false) # a janela de gravacao perde o foco; sem isso o jogo pausa
	main.call("start_match")
	await _wait(0.6)
	main.set("time_left", 99999.0)
	h = main.human
	var cl := CanvasLayer.new(); cl.layer = 100; add_child(cl)
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0.72)
	bg.position = Vector2(0, 96); bg.size = Vector2(1280, 132); cl.add_child(bg)
	title = _mk_label(cl, Vector2(20, 100), 26)
	live = _mk_label(cl, Vector2(20, 136), 19)
	# Somente o humano e um alvo inimigo parado em quadra; o resto fica fora.
	var target_p = main.inner_team[1][0]
	var park := 0
	for p in main.players:
		if p == h or p == target_p:
			continue
		p.set_physics_process(false)
		p.global_position = Vector3(60 + park * 3, 0, 60)
		park += 1
	target_p.set_physics_process(false)
	target_p.global_position = Vector3(-8, 0.03, 0)
	for b in main.balls:
		b.freeze = true
		b.global_position = Vector3(80, 1, 80 + b.get_index())
	await _item1(target_p)
	await _item3()
	await _item4(target_p)
	await _item5()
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
	var s := "humano: vel. horizontal %.1f m/s (x %.1f)   %s   direcional: %s   acumulo de corrida %.0f%%" % [hv.length(), h.velocity.x, "NO CHAO" if h.is_on_floor() else "NO AR", dir_txt, float(h.get("_run_momentum")) * 100.0]
	s += "\nknockback: %.1f m/s   controle no ar: %.0f%% do ACCEL (AGI %d)" % [(h.get("_knockback_vel") as Vector3).length(), h.stat_air_control() * 100.0, h.stats_effective().z]
	if watch5 != null:
		s += "\nbola: pos (%.1f, %.1f, %.1f)  |v| %.1f m/s" % [watch5.global_position.x, watch5.global_position.y, watch5.global_position.z, watch5.linear_velocity.length()]
	if last_throw != "":
		s += "\n" + last_throw
	live.text = s

func _press_world(d: Vector3, label: String) -> void:
	dir_txt = label
	_release_all(false)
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

func _release_all(clear_txt: bool = true) -> void:
	for a in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)
	if clear_txt:
		dir_txt = "solto"

func _give_ball() -> void:
	var b = main.balls[0]
	b.freeze = false
	b.reset_to_spawn()
	b.capture(h)
	h.has_ball = true
	h.held_ball = b
	if h._held_mesh:
		h._held_mesh.visible = true
	watch_ball = b

func _throw_at(target: Vector3) -> void:
	main._lock_aim = true
	main.aim_point = target
	h.aim_target = target
	h.throw_cd = 0.0
	h._throw_phase = 0
	var mom: float = h._run_momentum
	var with_run: float = float(h.get_throw_solution(target, 0.0).nominal_speed)
	h._run_momentum = 0.0
	var no_run: float = float(h.get_throw_solution(target, 0.0).nominal_speed)
	h._run_momentum = mom
	h.request_throw()
	for i in range(30):
		await get_tree().physics_frame
		if h._throw_phase == 1 and h._throw_timer <= 0.0:
			h.release_throw_input()
		if not h.has_ball:
			break
	await get_tree().physics_frame
	await get_tree().physics_frame
	last_throw = "ultimo arremesso (acumulo %.0f%%): velocidade nominal %.1f m/s = %.1f parado + bonus de corrida %.1f" % [mom * 100.0, with_run, no_run, with_run - no_run]

func _place(pos: Vector3) -> void:
	_release_all()
	h.global_position = pos
	h.velocity = Vector3.ZERO
	h.set("_knockback_vel", Vector3.ZERO)
	h._run_momentum = 0.0
	await _wait(0.5)

func _item1(target_p) -> void:
	h.debug_sprint = true
	var tgt: Vector3 = target_p.global_position + Vector3(0, 1.0, 0)
	title.text = "Item 1 - correndo PARA o alvo e arremessando para frente"
	await _place(Vector3(15, 0.03, 0))
	_give_ball()
	_press_world(Vector3(-1, 0, 0), "para o alvo (-x)")
	await _wait(1.5)
	await _throw_at(tgt)
	_release_all()
	await _wait(1.6)
	title.text = "Item 1 - correndo DE COSTAS para o alvo e arremessando para tras"
	await _place(Vector3(3, 0.03, 0))
	_give_ball()
	_press_world(Vector3(1, 0, 0), "para longe do alvo (+x)")
	await _wait(1.5)
	await _throw_at(tgt)
	_release_all()
	await _wait(1.6)
	title.text = "Item 1 - correndo DE LADO e arremessando no alvo"
	await _place(Vector3(10, 0.03, -8))
	_give_ball()
	_press_world(Vector3(0, 0, 1), "de lado (+z)")
	await _wait(1.5)
	await _throw_at(tgt)
	_release_all()
	await _wait(1.6)
	last_throw = ""
	h.debug_sprint = false

func _item3() -> void:
	h.debug_sprint = true
	for c in [["Item 3 - pulo correndo, direcional SOLTO no ar (mantem a velocidade)", Vector3.ZERO, "solto"], ["Item 3 - pulo correndo, direcional PARA TRAS no ar (30% + 5% por AGI)", Vector3(0, 0, -1), "para tras (-z)"]]:
		title.text = c[0]
		await _place(Vector3(8, 0.03, -10))
		_press_world(Vector3(0, 0, 1), "para frente (+z)")
		await _wait(1.0)
		h.velocity.y = h.stat_jump_velocity()
		await get_tree().physics_frame
		await get_tree().physics_frame
		if c[1] == Vector3.ZERO:
			_release_all()
		else:
			_press_world(c[1], c[2])
		await _wait(1.6)
		_release_all()
		await _wait(0.6)
	h.debug_sprint = false

func _item4(target_p) -> void:
	var thrower = target_p
	for k in range(2):
		title.text = "Item 4 - bola forte (55 m/s): knockback aereo, sem freio no ar ate pousar"
		await _place(Vector3(3, 0.03, 2))
		var b = main.balls[1]
		b.freeze = false
		b.reset_to_spawn()
		var origin := Vector3(-6, 1.2, 2)
		b.launch(origin, main.compute_launch_velocity(origin, h.global_position + Vector3(0, 1.0, 0), 55.0), thrower, 1, 20.0)
		await _wait(2.6)
	title.text = "Item 4 - acerto durante o pulo: knockback no ar mantem a velocidade"
	await _place(Vector3(3, 0.03, 2))
	h.velocity.y = h.stat_jump_velocity()
	await _wait(0.18)
	var b2 = main.balls[1]
	b2.freeze = false
	b2.reset_to_spawn()
	var o2 := Vector3(-4, 1.6, 2)
	b2.launch(o2, main.compute_launch_velocity(o2, h.global_position + Vector3(0, 1.6, 0), 30.0), thrower, 1, 20.0)
	await _wait(2.6)

func _item5() -> void:
	var b = main.balls[1]
	watch5 = b
	var thrower = main.inner_team[1][0]
	title.text = "Item 5 - lob alto contra a muralha: bate na extensao invisivel e volta (antes saia e teleportava)"
	await _place(Vector3(9, 0.03, 4))
	_cam_at(Vector3(-1.0, 5.0, 4.0), Vector3(10.0, 4.5, 14.0))
	for k in range(2):
		b.freeze = false
		b.reset_to_spawn()
		await get_tree().physics_frame
		b.launch(Vector3(9, 1.5, 8), Vector3(1.0, 10.0, 12.0), thrower, 1, 10.0)
		await _wait(3.0)
	title.text = "Item 5 - bola parada no canto: rola pela rampa invisivel ate o alcance (antes teleportava)"
	await _place(Vector3(15.5, 0.03, 9.5))
	_cam_at(Vector3(15.0, 3.2, 9.0), Vector3(20.8, 0.3, 14.6))
	b.drop_at(Vector3(21.3, 1.0, 15.0))
	await _wait(3.5)
	title.text = "Item 5 - bola parada no meio da muralha, fora de alcance: empurrao fisico para dentro apos 1,5 s"
	await _place(Vector3(2.5, 0.03, 9.0))
	_cam_at(Vector3(0.0, 3.0, 9.5), Vector3(0.0, 0.3, 14.8))
	b.drop_at(Vector3(0.0, 0.3, 15.1))
	await _wait(4.5)
	watch5 = null
