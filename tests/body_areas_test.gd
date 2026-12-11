extends Node
## Teste: catch automatico (bola no chao) e acerto da bola nas areas de cada personagem.
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
func _edge_point(h, ang: float, out_dist: float) -> Vector3:
	# ponto no mundo a out_dist da borda do casco, na direcao ang a partir do centro do corpo
	var c := Vector2(h._body_center.x, h._body_center.y)
	var dir := Vector2(cos(ang), sin(ang))
	var far := c + dir * 4.0
	var best := far
	var poly: PackedVector2Array = h._hull_poly
	# anda do centro para fora ate sair do poligono
	var t := 0.0
	while t < 4.0 and Geometry2D.is_point_in_polygon(c + dir * t, poly):
		t += 0.02
	var edge := c + dir * (t + out_dist)
	var w := Vector3(edge.x, 0.0, edge.y).rotated(Vector3.UP, h._hurtbox.rotation.y)
	return h.global_position + Vector3(w.x, 0.0, w.z)
func _ready() -> void:
	var fails := 0
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.5)
	main.start_match()
	await _wait(1.0)
	for p in main.players:
		if p != main.human:
			p.set_physics_process(false)
	for c in ["mummy", "ronin", "badboon"]:
		main._select_human_character(c)
		await _wait(1.2)
		var h = main.human
		h.global_position = Vector3(8.0, 0.0, 0.0)
		h.velocity = Vector3.ZERO
		await _wait(0.2)
		var pick_in := 0
		var pick_out := 0
		var hit_ok := 0
		var n := 8
		var ball = main.balls[0]
		for a in range(n):
			var ang := a * TAU / float(n)
			for case in [0.7, 1.7]:
				var pos: Vector3 = _edge_point(h, ang, case)
				pos.y = 0.3
				h.has_ball = false
				h.held_ball = null
				ball.freeze = false
				ball.state = 0
				ball.pickable = true
				ball.visible = true
				ball.linear_velocity = Vector3.ZERO
				ball.angular_velocity = Vector3.ZERO
				ball.global_position = pos
				await _wait(0.3)
				var got: bool = h.has_ball or ball.state == 2
				if case < 1.0 and got:
					pick_in += 1
				if case > 1.0 and got:
					pick_out += 1
				if got:
					ball.call("drop_at", Vector3(-8, 2, 6))
					h.has_ball = false
					h.held_ball = null
					await _wait(0.2)
		# acerto: bola inimiga mirando um ponto do casco 0,1 m para dentro da borda
		var enemy = main.inner_team[1][0]
		for a in range(n):
			var ang := a * TAU / float(n)
			h.global_position = Vector3(8.0, 0.0, 0.0)
			h.velocity = Vector3.ZERO
			h._knockback_vel = Vector3.ZERO
			await _wait(0.5)
			var target: Vector3 = _edge_point(h, ang, -0.1)
			target.y = 0.8
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var origin: Vector3 = target + dir * 3.5
			origin.y = 0.8
			h.hp = 100.0
			ball.freeze = false
			ball.global_position = origin
			ball.call("launch", origin, (target - origin).normalized() * 16.0, enemy, int(enemy.team), 12.0)
			await _wait(0.9)
			if h.hp < 100.0 or h.is_knocked():
				hit_ok += 1
			else:
				print("BODYAREAS miss ", c, " ang=", snappedf(ang, 0.01), " ball=", ball.global_position, " state=", ball.state, " target=", target, " human=", h.global_position)
		var ok: bool = pick_in == n and pick_out == 0 and hit_ok == n
		if not ok:
			fails += 1
		print("BODYAREAS ", c, " pegou_dentro=", pick_in, "/", n, " pegou_fora=", pick_out, "/", n, " acertos=", hit_ok, "/", n, " ", "OK" if ok else "FALHOU")
	print("BODYAREAS_RESULT fails=", fails)
	get_tree().quit()
