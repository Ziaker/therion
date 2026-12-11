extends SceneTree
## Testa melhorias de game feel do humano: buffer de arremesso/catch, assistencia
## de mira, alcance de coleta e hitstop proporcional ao dano.
## Run: godot --headless --path game --script res://scripts/tests/feel_test.gd

var main = null
var failures: Array[String] = []
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	main.settings.persist = false
	main.start_match()
	await physics_frame
	await physics_frame
	var h = main.human
	for p in main.players:
		if p != h:
			p.set_physics_process(false)
	var ball = main.balls[0]
	ball.global_position = h.global_position + Vector3(0.5, 0.3, 0.0)
	_check(ball.pick_up(h), "pega_bola")
	h.has_ball = true
	h.held_ball = ball
	h._held_mesh.visible = true

	# Buffer de arremesso: pressionar durante o cooldown dispara ao liberar.
	h.throw_cd = 0.2
	h.request_throw()
	_check(h._throw_phase == 0 and h._buf_throw_until > 0.0, "throw_bufferizado")
	h.throw_cd = 0.0
	h._consume_input_buffers()
	_check(h._throw_phase == 1, "throw_dispara_do_buffer")
	h._throw_phase = 0
	h._throw_hold_active = false

	# Buffer expirado nao dispara.
	h.throw_cd = 0.2
	h.request_throw()
	h._buf_throw_until = h._now_s() - 0.01
	h.throw_cd = 0.0
	h._consume_input_buffers()
	_check(h._throw_phase == 0, "buffer_expirado_ignorado")

	# Buffer de catch.
	h.has_ball = false
	h.held_ball = null
	h.catch_cd = 0.3
	h.request_catch()
	_check(h.catch_timer <= 0.0 and h._buf_catch_until > 0.0, "catch_bufferizado")
	h.catch_cd = 0.0
	h._consume_input_buffers()
	_check(h.catch_timer > 0.0, "catch_dispara_do_buffer")

	# Assistencia de mira.
	var enemy = main.inner_team[1][1]
	enemy.global_position = Vector3(-8.0, 0.03, 2.0)
	var raw := Vector3(-8.0, 1.0, 3.2)
	main.aim_assist = true
	var assisted: Vector3 = h._assist_aim(raw)
	_check(Vector2(assisted.x - enemy.global_position.x, assisted.z - enemy.global_position.z).length() < 1.2, "mira_puxa_para_rival")
	_check(assisted.y == raw.y, "mira_preserva_altura")
	var far := Vector3(-8.0, 1.0, 9.0)
	_check(h._assist_aim(far).is_equal_approx(far), "mira_longe_nao_puxa")
	main.aim_assist = false
	_check(h._assist_aim(raw).is_equal_approx(raw), "mira_desligada")
	main.aim_assist = true

	# Passe inteligente: escolhe o aliado alinhado com a mira, nao o mais proximo.
	h.has_ball = false
	var near_ally = main.inner_team[0][1]
	var far_ally = main.inner_team[0][2]
	near_ally.global_position = h.global_position + Vector3(-3.0, 0.0, 0.0)
	far_ally.global_position = h.global_position + Vector3(5.0, 0.0, 9.0)
	for o in main.outer_team[0]:
		o.global_position = Vector3(30.0, 0.0, 30.0)
	main.aim_point = h.global_position + Vector3(2.0, 0.0, 6.0)
	_check(h._pick_pass_target() == far_ally, "passe_segue_a_mira")
	main.aim_point = h.global_position + Vector3(-6.0, 0.0, 0.0)
	_check(h._pick_pass_target() == near_ally, "passe_mira_oposta")

	# Hitstop proporcional.
	main.hitstop_enabled = true
	main.hitstop_ticks = 4
	main._start_hitstop(4, 3)
	_check(main._hitstop_ticks == 7, "hitstop_ko_mais_longo")
	main._end_hitstop()
	main._start_hitstop(4, -1)
	_check(main._hitstop_ticks == 3, "hitstop_leve_mais_curto")
	main._end_hitstop()

	print("FEEL_TEST checks=%d failures=%s" % [checks, failures])
	quit(0 if failures.is_empty() else 1)
