extends RefCounted
## Aquecimento do jogo (uma vez por execucao), escondido atras de uma tela de carregamento.
##
## Medido: na 1a passada de uma partida ha ~23 quadros lentos (ate 126 ms); na 2a passada, 1; na 3a, 0.
## Toda a travada e "primeiro uso" de efeitos (compilacao de shader/pipeline, criacao de recursos).
## Aqui o jogo executa de verdade cada efeito uma vez, com a tela coberta, e so depois comeca a partida.

const LoadingScreen := preload("res://scripts/ui/loading_screen.gd")

static var done := false
## A passada roda em velocidade dupla (a fisica e as animacoes andam 2x; os efeitos sao os mesmos).
static var speed := 2.0
## Fator sobre as esperas da sequencia (menor = loading mais curto).
static var wait_scale := 0.5


static func _wait(main: Node, secs: float) -> void:
	await main.get_tree().create_timer(secs * wait_scale / speed, true, false, true).timeout


static func _poll(main: Node, secs: float, cond: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < secs and not cond.call():
		await main.get_tree().physics_frame


static func _fire(main: Node, ball: Node, target: Node, speed: float, attacker: Node) -> void:
	if ball == null or not is_instance_valid(ball) or target == null or not is_instance_valid(target):
		return
	var origin: Vector3 = target.global_position + Vector3(10.0, 1.3, 0.0)
	var aim: Vector3 = target.global_position + Vector3(0.0, 1.0, 0.0)
	var vel: Vector3 = (aim - origin).normalized() * speed
	ball.call("launch", origin, vel, attacker, int(attacker.get("team")), 10.0)


static func run(main: Node) -> void:
	if done:
		return
	done = true
	var layer := CanvasLayer.new()
	layer.layer = 300
	main.add_child(layer)
	var ls := LoadingScreen.new()
	layer.add_child(ls)

	var bus := AudioServer.get_bus_index("Master")
	var was_muted := AudioServer.is_bus_mute(bus)
	AudioServer.set_bus_mute(bus, true)
	var saved_countdown: bool = main.countdown_enabled
	var saved_scale := Engine.time_scale
	Engine.time_scale = speed
	main.countdown_enabled = false

	main.start_match()
	if int(main.match_state) == 1:
		await _sequence(main, ls)

	Engine.time_scale = saved_scale
	main.countdown_enabled = saved_countdown
	AudioServer.set_bus_mute(bus, was_muted)
	layer.queue_free()


static func _sequence(main: Node, ls: Control) -> void:
	ls.set_progress(0.02)
	# 1) a IA joga sozinha: arremessos, impactos, esquivas, capturas, tapas, bloqueios
	await _wait(main, 1.6)
	var h = main.human
	var d = main.inner_team[1][0]
	var mate = main.inner_team[0][1]
	var ball = main.balls[0] if main.balls.size() > 0 else null
	if h == null or d == null or ball == null or not bool(h.is_human):
		return
	main._lock_aim = true
	h.set_physics_process(true)
	h.global_position = Vector3(-4.0, 0.0, 0.0)
	h.velocity = Vector3.ZERO

	ls.set_progress(0.14)
	# 2) arremesso carregado + voo + impacto
	h.receive_pass(ball)
	await _wait(main, 0.15)
	main.aim_point = Vector3(d.global_position.x, 0.0, d.global_position.z)
	h.aim_target = main.aim_point
	h.request_throw()
	await _wait(main, 0.5)
	h.release_throw_input()
	await _wait(main, 0.9)

	ls.set_progress(0.28)
	# 2b) variantes do arremesso (rapido, potente, voleio, tapa): cada perfil monta seus proprios efeitos
	for prof in range(5):
		var o: Vector3 = d.global_position + Vector3(-9.0, 1.3, float(prof) - 2.0)
		var v: Vector3 = (d.global_position + Vector3(0, 1.0, 0) - o).normalized() * (20.0 + 6.0 * float(prof))
		ball.call("launch", o, v, h, int(h.get("team")), 10.0, prof == 1, null, prof)
		await _wait(main, 0.3)

	# 3) esquiva do humano
	h.stats_runtime.dodge.clear()
	h.request_dodge(Vector3(0, 0, 1))
	await _wait(main, 0.7)

	ls.set_progress(0.36)
	# 4) captura de uma bola inimiga
	h.global_position = Vector3(-4.0, 0.0, 0.0)
	h.catch_cd = 0.0
	_fire(main, ball, h, 18.0, d)
	await _poll(main, 0.9, func() -> bool: return ball.global_position.distance_to(h.global_position + Vector3(0, 1, 0)) < 5.0)
	h.request_catch()
	await _wait(main, 0.6)

	ls.set_progress(0.48)
	# 5) Sky Counter completo: tapa -> pulo -> smash
	h.global_position = Vector3(-4.0, 0.0, 0.0)
	h.special_points = 4
	h.parry_cd = 0.0
	if ball.get("state") == 2:
		pass
	main._lock_aim = true
	_fire(main, ball, h, 18.0, d)
	await _poll(main, 0.9, func() -> bool: return ball.global_position.distance_to(h.global_position + Vector3(0, 1, 0)) < 5.0)
	h.request_parry()
	var sky = h.sky_counter
	if sky != null:
		await _poll(main, 1.0, func() -> bool: return int(sky.get("state")) == 2 and float(sky.get("lift_elapsed")) >= 0.27)
		h.request_sky_jump()
		await _poll(main, 0.9, func() -> bool: return bool(sky.call("is_air_lock")))
		sky.call("set_aim_point", Vector3(d.global_position.x, 1.05, d.global_position.z))
		await _wait(main, 0.35)
		h.request_sky_strike()
	await _wait(main, 1.2)

	ls.set_progress(0.64)
	# 6) especial
	h.global_position = Vector3(-4.0, 0.0, 0.0)
	h.special_points = 4
	h.receive_pass(ball)
	main.aim_point = Vector3(d.global_position.x, 0.0, d.global_position.z)
	h.aim_target = main.aim_point
	h.request_special()
	await _wait(main, 2.2)

	ls.set_progress(0.80)
	# 7) passe e finta
	main._lock_aim = true
	if h.receive_pass(ball) and mate != null and is_instance_valid(mate):
		h.request_pass()
		await _wait(main, 0.8)
	if h.receive_pass(ball):
		h.request_throw()
		await _wait(main, 0.12)
		h.request_feint()
		await _wait(main, 0.3)

	ls.set_progress(0.90)
	# 8) dano forte + knockback + KO
	if is_instance_valid(d):
		d.apply_knockback(Vector3(8.0, 0.0, 0.0), {}, 40.0, 30.0)
		d.take_damage(999.0, h, ball, Vector3(8.0, 0.0, 0.0))
		await _wait(main, 1.2)

	main._lock_aim = false
	ls.set_progress(1.0)
	await _wait(main, 0.3)
