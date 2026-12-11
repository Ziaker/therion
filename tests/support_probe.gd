extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.4)
	main.set("_autoplay", false)
	main.set("countdown_enabled", false)
	main.call("start_match")
	await _wait(0.5)
	main.set("time_left", 99999.0)
	var park := 0
	for p in main.players:
		if p.role == 0:
			p.set_physics_process(false)
			p.global_position = Vector3(60 + park * 3, 0, 60)
			park += 1
	var ball = main.balls[1]
	for b in main.balls:
		if b != ball:
			b.freeze = true
			b.global_position = Vector3(80, 1, 80)
	var thrower = main.inner_team[0][0]
	# 1) apoio pega no ar
	var caught := 0
	var trials := 12
	for k in range(trials):
		ball.freeze = false
		for q in main.players:
			q.has_ball = false
			q.held_ball = null
		ball.call("reset_to_spawn")
		var zt := randf_range(-2.0, 2.0)
		ball.call("launch", Vector3(2.0, 1.2, 0.0), Vector3(20, 0.5, zt * 0.6), thrower, 0, 10.0)
		var info := ""
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 2500:
			await get_tree().physics_frame
			if ball.state == 2:
				for q in main.players:
					if q.has_ball:
						info = "by role=%d team=%d at (%.1f,%.1f) ball=(%.1f,%.1f,%.1f)" % [q.role, q.team, q.global_position.x, q.global_position.z, ball.global_position.x, ball.global_position.y, ball.global_position.z]
				break
		if info != "":
			caught += 1
		print("SP air trial ", k, ": ", info if info != "" else "ninguem pegou (state=%d)" % ball.state)
	print("SP air caught ", caught, "/", trials)
	# 2) ricochete em personagem: tangencial mantem 40%
	ball.freeze = false
	var victim = main.inner_team[1][0]
	victim.global_position = Vector3(-6, 0, 0)
	ball.global_position = Vector3(-5.2, 1.0, 0.3)
	var incoming := Vector3(-14.0, 0.0, 6.0)
	ball.call("bounce_off_hit", ball.global_position, incoming, victim)
	var n: Vector3 = (ball.global_position - (victim.global_position + Vector3(0, 0.9, 0)))
	n.y = 0
	n = n.normalized()
	var vt_in: Vector3 = incoming - n * incoming.dot(n)
	var v_out: Vector3 = ball.linear_velocity
	var vt_out: Vector3 = v_out - n * v_out.dot(n)
	print("SP ricochete: tangencial in=%.2f out=%.2f razao=%.2f (esperado ~0.40 ou 0.18 se virou GROUND*0.45)" % [vt_in.length(), vt_out.length(), vt_out.length() / maxf(vt_in.length(), 0.001)])
	# 3) parede: velocidade tangencial
	ball.call("reset_to_spawn")
	for q in main.players:
		q.set_physics_process(false)
		q.global_position = Vector3(60, 0, 60)
	ball.freeze = false
	ball.call("launch", Vector3(0, 1.2, 9.0), Vector3(14.0, 0.0, 14.0), thrower, 0, 10.0)
	var vprev := Vector3.ZERO
	var logw := ""
	for i in range(60):
		await get_tree().physics_frame
		var v: Vector3 = ball.linear_velocity
		if i > 8 and i < 40:
			logw += " (%d z=%.1f vx=%.1f vz=%.1f)" % [i, ball.global_position.z, v.x, v.z]
	print("SP parede:", logw)
	get_tree().quit()
