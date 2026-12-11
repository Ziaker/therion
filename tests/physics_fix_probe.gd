extends Node
## Antes/depois dos itens 1, 2 e 4 (bonus de corrida, gravidade da mira, knockback no ar).
const MainScene: PackedScene = preload("res://main.tscn")
const FXC = preload("res://scripts/fx/ball_fx_config.gd")
var main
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
	main.set("_autoplay", true)
	main.set("countdown_enabled", false)
	main.call("start_match")
	await _wait(0.5)
	main.set("time_left", 99999.0)
	var park := 0
	for p in main.players:
		p.set_physics_process(false)
		p.global_position = Vector3(60 + park * 3, 0, 60)
		park += 1
	for b in main.balls:
		b.freeze = true
		b.global_position = Vector3(80, 1, 80 + b.get_index())
	await _item1()
	await _item2()
	await _item4()
	await _chain_and_knockdown()
	get_tree().quit()

func _item1() -> void:
	var p = main.inner_team[0][0]
	p.global_position = Vector3(-8, 0, 0)
	await _frames(2)
	var sprint: float = p.INNER_SPEED * p.SPRINT_MULT
	p.set("_run_momentum", 0.0)
	p.velocity = Vector3.ZERO
	var o: Vector3 = p.global_position + Vector3(0, 1.3, 0)
	var base: float = float(p.get_throw_solution(o + Vector3(10, 0, 0), 0.0).nominal_speed)
	p.set("_run_momentum", 1.0)
	p.velocity = Vector3(sprint, 0, 0)
	p.set("_run_dir", Vector3(1, 0, 0))
	for c in [["frente", Vector3(10, 0, 0)], ["diagonal 45", Vector3(7.07, 0, 7.07)], ["lado", Vector3(0, 0, 10)], ["tras", Vector3(-10, 0, 0)]]:
		var s: float = float(p.get_throw_solution(o + c[1], 0.0).nominal_speed)
		print("I1 correndo +x a %.1f m/s, arremesso para %s: velocidade %.2f (parado %.2f, bonus %.2f)" % [sprint, c[0], s, base, s - base])

func _item2() -> void:
	var thrower = main.inner_team[0][0]
	thrower.global_position = Vector3(60, 0, 60)
	var ball = main.balls[0]
	var origin := Vector3(-8, 1.3, 0)
	var target := Vector3(8, 1.0, 3)
	for gs in [0.5, 1.0, 1.5]:
		FXC.set_n("gravity_scale", gs)
		for b in main.balls:
			b.gravity_scale = gs
		ball.freeze = false
		ball.call("reset_to_spawn")
		await _frames(1)
		var v: Vector3 = main.compute_launch_velocity(origin, target, 22.0)
		ball.call("launch", origin, v, thrower, 0, 10.0)
		var best := INF
		for i in range(150):
			await get_tree().physics_frame
			best = minf(best, ball.global_position.distance_to(target))
		print("I2 gravity_scale=%.1f: menor distancia da bola ao alvo = %.3f m" % [gs, best])
	FXC.set_n("gravity_scale", 0.5)
	for b in main.balls:
		b.gravity_scale = 0.5
	ball.freeze = true
	ball.global_position = Vector3(80, 1, 80)

func _item4() -> void:
	var p = main.inner_team[0][1]
	p.set_physics_process(true)
	p.set("is_human", false)
	# no chao
	p.global_position = Vector3(4, 0.05, 0)
	p.velocity = Vector3.ZERO
	await _frames(20)
	p.set("_knockback_vel", Vector3(10, 0, 0))
	var line := ""
	for i in range(13):
		await get_tree().physics_frame
		if i % 3 == 0:
			line += " q%d=%.2f%s" % [i, p.velocity.x, "" if p.is_on_floor() else "(ar)"]
	print("I4 chao, knockback 10 m/s: vel.x ", line)
	p.set("_knockback_vel", Vector3.ZERO)
	await _frames(30)
	# no ar: corpo a 3 m subindo, knockback horizontal de 10 m/s
	p.global_position = Vector3(4, 3.0, 0)
	p.velocity = Vector3(0, 4.0, 0)
	await _frames(1)
	p.set("_knockback_vel", Vector3(10, 0, 0))
	line = ""
	for i in range(60):
		await get_tree().physics_frame
		if i % 6 == 0 or (p.is_on_floor() and line.find("pousou") < 0):
			line += " q%d=%.2f%s" % [i, p.velocity.x, " pousou" if p.is_on_floor() else ""]
			if p.is_on_floor():
				break
	print("I4 ar, knockback 10 m/s: vel.x", line)
	p.set("_knockback_vel", Vector3.ZERO)
	await _frames(40)
	# knockback real no chao (apply_knockback com o pulinho de impacto): distancia deslizada
	for imp in [6.0, 10.0, 16.0]:
		p.global_position = Vector3(4, 0.05, 0)
		p.velocity = Vector3.ZERO
		await _frames(20)
		p.global_position = Vector3(4, p.global_position.y, 0)
		var x0: float = p.global_position.x
		p.apply_knockback(Vector3(imp, 0, 0), {}, 10.0, imp / 0.52)
		var air := 0
		var n := 0
		while n < 240:
			await get_tree().physics_frame
			n += 1
			if not p.is_on_floor():
				air += 1
			if (p.get("_knockback_vel") as Vector3).length_squared() <= 0.01:
				break
		print("I4 apply_knockback %.0f m/s no chao: deslizou %.2f m em %d quadros (%d no ar)" % [imp, p.global_position.x - x0, n, air])
		await _frames(30)

func _chain_and_knockdown() -> void:
	var a = main.inner_team[0][1]
	var b = main.inner_team[0][2]
	for q in [a, b]:
		q.set_physics_process(true)
		q.set("_knockback_vel", Vector3.ZERO)
	a.global_position = Vector3(4, 0.05, 0)
	b.global_position = Vector3(5.6, 0.05, 0)
	a.velocity = Vector3.ZERO
	b.velocity = Vector3.ZERO
	await _frames(20)
	a.global_position = Vector3(4, a.global_position.y, 0)
	b.global_position = Vector3(5.6, b.global_position.y, 0)
	a.apply_knockback(Vector3(14, 0, 0), {}, 20.0, 20.0)
	var got := 0.0
	for i in range(40):
		await get_tree().physics_frame
		got = maxf(got, (b.get("_knockback_vel") as Vector3).length())
	print("CHAIN aliado recebeu knockback em cadeia: max %.2f m/s (precisa > %.1f)" % [got, a.KNOCKBACK_CHAIN_MIN])
	b.global_position = Vector3(60, 0, 70)
	b.set_physics_process(false)
	await _frames(40)
	a.global_position = Vector3(2, 0.05, 0)
	a.velocity = Vector3.ZERO
	await _frames(20)
	a.apply_knockback(Vector3(20, 0, 0), {}, 30.0, 60.0)
	var kd := 0.0
	var landed_x := 0.0
	for i in range(240):
		await get_tree().physics_frame
		var t: float = float(a.get("_knockdown_timer"))
		if t > kd:
			kd = t
			landed_x = a.global_position.x
	print("KNOCKDOWN impacto 60 m/s: knockdown max %.2f s, pousou em x=%.2f (saiu de x=2)" % [kd, landed_x])
