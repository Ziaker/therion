extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _case(main, ball, thrower, label: String, origin: Vector3, vel: Vector3) -> void:
	ball.freeze = false
	ball.call("reset_to_spawn")
	await get_tree().physics_frame
	ball.call("launch", origin, vel, thrower, 0, 10.0)
	var prev := Vector3.ZERO
	var prev_state := -1
	for i in range(90):
		await get_tree().physics_frame
		var v: Vector3 = ball.linear_velocity
		if prev != Vector3.ZERO and prev.z > 0.5 and v.z < 0.0:
			print("WF %s: antes vx=%.2f vz=%.2f (estado %d) | depois vx=%.2f vz=%.2f (estado %d) y=%.2f | razao tangencial=%.2f" % [label, prev.x, prev.z, prev_state, v.x, v.z, ball.state, ball.global_position.y, v.x / maxf(prev.x, 0.001)])
			return
		prev = v
		prev_state = ball.state
	print("WF %s: sem contato com a parede" % label)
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
		p.set_physics_process(false)
		p.global_position = Vector3(60 + park * 3, 0, 60)
		park += 1
	var ball = main.balls[1]
	for b in main.balls:
		if b != ball:
			b.freeze = true
			b.global_position = Vector3(80, 1, 80)
	var thrower = main.inner_team[0][0]
	await _case(main, ball, thrower, "voando 20m/s", Vector3(0, 1.4, 11.0), Vector3(14.0, 2.0, 14.0))
	await _case(main, ball, thrower, "voando 30m/s", Vector3(0, 1.4, 9.0), Vector3(21.0, 1.5, 21.0))
	await _case(main, ball, thrower, "rolando 12m/s", Vector3(0, 0.3, 11.0), Vector3(8.5, 0.0, 8.5))
	get_tree().quit()
