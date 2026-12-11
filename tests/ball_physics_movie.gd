extends Node
## Video: atrito 60% na parede, bola rapida na parede, apoio pegando no ar e no chao, e partida IA.
const MainScene: PackedScene = preload("res://main.tscn")
var cam: Camera3D
var use_cam := true
var label: Label
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _process(_d: float) -> void:
	if cam != null and use_cam:
		cam.current = true
func _cap(t: String) -> void:
	label.text = t
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.6)
	main.set("_autoplay", true)
	main.set("countdown_enabled", false)
	main.call("start_match")
	await _wait(0.4)
	main.set("time_left", 99999.0)
	var cl := CanvasLayer.new(); cl.layer = 100; add_child(cl)
	label = Label.new(); label.position = Vector2(24, 120); label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_outline_color", Color.BLACK); label.add_theme_constant_override("outline_size", 8)
	cl.add_child(label)
	cam = Camera3D.new(); add_child(cam)
	cam.fov = 55.0
	cam.global_position = Vector3(9.0, 14.0, 1.0)
	cam.look_at(Vector3(9.0, 0.5, 11.0))
	var park := 0
	for p in main.players:
		p.set_physics_process(false)
		p.global_position = Vector3(60 + park * 3, 0, 60)
		park += 1
	var ball = main.balls[1]
	for b in main.balls:
		if b != ball:
			b.freeze = true
			b.global_position = Vector3(80, 1, 80)
	var thrower = main.inner_team[0][0]
	for k in range(2):
		_cap("Parede, 20 m/s em diagonal: perde 60% da velocidade ao longo da parede")
		ball.call("reset_to_spawn"); ball.freeze = false
		await _wait(0.4)
		ball.call("launch", Vector3(2, 1.4, 4.0), Vector3(14.0, 2.0, 14.0), thrower, 0, 10.0)
		await _wait(2.2)
	for k in range(2):
		_cap("Parede, 30 m/s: continua bola em jogo (antes virava 'chao' e morria)")
		ball.call("reset_to_spawn"); ball.freeze = false
		await _wait(0.4)
		ball.call("launch", Vector3(2, 1.4, 2.0), Vector3(21.0, 1.5, 21.0), thrower, 0, 10.0)
		await _wait(2.2)
	_cap("Rolando contra a parede")
	ball.call("reset_to_spawn"); ball.freeze = false
	await _wait(0.4)
	ball.call("launch", Vector3(4, 0.3, 6.0), Vector3(8.5, 0.0, 8.5), thrower, 0, 10.0)
	await _wait(2.4)
	# Apoio: pega no ar e no chao
	cam.global_position = Vector3(12.0, 9.0, 8.0)
	cam.look_at(Vector3(19.0, 0.8, 0.0))
	main.call("start_match")
	main.set("time_left", 99999.0)
	await _wait(0.3)
	park = 0
	for p in main.players:
		p.set_physics_process(p.role == 1)
		if p.role == 0:
			p.global_position = Vector3(60 + park * 3, 0, 60)
			park += 1
	for b2 in main.balls:
		if b2 != ball:
			b2.freeze = true
			b2.global_position = Vector3(80, 1, 80)
	await _wait(0.8)
	for k in range(3):
		_cap("Apoio pega a bola no ar")
		for q in main.players:
			q.has_ball = false; q.held_ball = null
		ball.call("reset_to_spawn"); ball.freeze = false
		await _wait(0.3)
		ball.call("launch", Vector3(6.0, 1.3, 0.0), Vector3(20.0, 0.6, randf_range(-1.0, 1.0)), thrower, 0, 10.0)
		await _wait(2.0)
	_cap("Apoio vai ate a bola solta e pega no chao")
	main.call("start_match")
	main.set("time_left", 99999.0)
	await _wait(0.3)
	park = 0
	for p in main.players:
		p.set_physics_process(p.role == 1)
		if p.role == 0:
			p.global_position = Vector3(60 + park * 3, 0, 60)
			park += 1
	for b2 in main.balls:
		if b2 != ball:
			b2.freeze = true
			b2.global_position = Vector3(80, 1, 80)
	ball.call("reset_to_spawn"); ball.freeze = false
	await _wait(0.3)
	ball.call("launch", Vector3(20.0, 0.4, 4.0), Vector3(0.0, 0.0, 1.5), thrower, 0, 10.0)
	await _wait(4.5)
	# Partida livre so com IA, camera do jogo
	for p in main.players:
		p.set_physics_process(true)
	main.call("start_match")
	main.set("time_left", 99999.0)
	for b in main.balls:
		b.freeze = false
	use_cam = false
	cam.current = false
	_cap("Partida so com IA (camera do jogo)")
	await _wait(14.0)
	get_tree().quit()
