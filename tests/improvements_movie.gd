extends Node
## Video das melhorias visiveis: telemetria F4, aviso de invasao pelo chao e IA freando na linha.
const MainScene: PackedScene = preload("res://main.tscn")
var main
var h
var title: Label
var cam: Camera3D = null

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _process(_d: float) -> void:
	if cam != null:
		cam.current = true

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
	bg.position = Vector2(0, 96); bg.size = Vector2(1280, 44); cl.add_child(bg)
	title = Label.new(); title.position = Vector2(20, 100)
	title.add_theme_font_size_override("font_size", 24)
	cl.add_child(title)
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
	# 1) Telemetria F4 (tecla real injetada)
	title.text = "Melhoria: F4 liga a telemetria de movimento (canto esquerdo)"
	var ev := InputEventKey.new(); ev.keycode = KEY_F4; ev.physical_keycode = KEY_F4; ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.2)
	var evu := InputEventKey.new(); evu.keycode = KEY_F4; evu.physical_keycode = KEY_F4; evu.pressed = false
	Input.parse_input_event(evu)
	h.global_position = Vector3(12, 0.03, -6)
	h.debug_sprint = true
	_press_world(Vector3(-0.3, 0, 1).normalized())
	await _wait(1.8)
	h.velocity.y = h.stat_jump_velocity()
	await _wait(1.2)
	_release_all()
	h.debug_sprint = false
	await _wait(0.8)
	# 2) Aviso de invasao pelo chao com a bola
	title.text = "Melhoria: aviso na tela ao perder a bola por invadir pelo chao"
	h.global_position = Vector3(8, 0.03, 0)
	h.velocity = Vector3.ZERO
	await _wait(0.4)
	var b = main.balls[0]
	b.freeze = false
	b.reset_to_spawn()
	b.capture(h)
	h.has_ball = true
	h.held_ball = b
	if h._held_mesh:
		h._held_mesh.visible = true
	h.debug_sprint = true
	_press_world(Vector3(-1, 0, 0))
	await _wait(2.6)
	_release_all()
	h.debug_sprint = false
	b.freeze = true
	b.global_position = Vector3(80, 1, 80)
	h.has_ball = false
	h.held_ball = null
	# 3) IA com a bola freia antes da linha
	title.text = "Melhoria: IA com a bola freia antes da linha central (nao perde a bola a toa)"
	var ai = main.inner_team[0][1]
	ai.set_physics_process(true)
	ai.global_position = Vector3(7, 0.03, 4)
	ai.velocity = Vector3.ZERO
	var b2 = main.balls[1]
	b2.freeze = false
	b2.reset_to_spawn()
	b2.capture(ai)
	ai.has_ball = true
	ai.held_ball = b2
	h.global_position = Vector3(10, 0.03, -6)
	cam = Camera3D.new(); cam.fov = 60.0; add_child(cam)
	cam.global_position = Vector3(3.0, 6.0, 13.0)
	cam.look_at(Vector3(2.0, 0.5, 4.0))
	for i in range(170):
		ai._ai_dir = Vector3(-1, 0, 0)
		ai._ai_timer = 999.0
		ai._ai_target = null
		ai.throw_cd = 999.0
		ai._ai_invade = false
		await get_tree().physics_frame
	title.text = "Fim"
	await _wait(0.6)
	get_tree().quit()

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
