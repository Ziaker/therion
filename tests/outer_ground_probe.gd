extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.4)
	main.set("_autoplay", true)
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
	for spot in [Vector3(20.0, 0.4, 4.0), Vector3(19.0, 0.4, -7.0), Vector3(10.0, 0.4, 12.8), Vector3(-20.0, 0.4, 3.0)]:
		for q in main.players:
			q.has_ball = false; q.held_ball = null
		ball.call("reset_to_spawn"); ball.freeze = false
		await get_tree().physics_frame
		ball.call("launch", spot, Vector3(0.0, 0.0, 1.5), thrower, 0, 10.0)
		var got := ""
		for i in range(360):
			await get_tree().physics_frame
			if i % 60 == 30:
				var o = main.outer_team[1 if spot.x > 0 else 0][1]
				print("OG t=%d ball=%s st=%d can=%s pick=%s nearest_for_o=%s o_pos=%s o_dir=%s" % [i, str(ball.global_position), ball.state, str(ball.can_pickup()), str(ball.get("pickable")), str(main.get_nearest_pickable_ball(o.global_position, o, true)), str(o.global_position), str(o.get("_ai_dir"))])
			if ball.state == 2:
				got = "pega por role=%d team=%d em %s" % [ball.thrown_by.role, ball.thrown_by.team, str(ball.thrown_by.global_position)]
				break
		print("OG spot ", spot, ": ", got if got != "" else "NINGUEM PEGOU em 6s")
	get_tree().quit()
