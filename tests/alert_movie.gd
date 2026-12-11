extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _windup(main, e, pos: Vector3) -> void:
	var h = main.human
	e.global_position = pos
	e.velocity = Vector3.ZERO
	main.balls[0].freeze = false
	e.receive_pass(main.balls[0])
	e._throw_target = h.global_position + Vector3(0, 1, 0)
	e._throw_phase = 1
	e._throw_timer = 0.3
	e.set_physics_process(true)
func _ready() -> void:
	await _wait(0.5)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.6)
	main.start_match()
	await _wait(6.0)
	var h = main.human
	var cam: Camera3D = main.camera
	var e = main.inner_team[1][1]
	for p in main.players:
		if p != h and p != e:
			p.set_physics_process(false)
	e.set_physics_process(false)
	var fwd: Vector3 = -cam.global_basis.z
	var rgt: Vector3 = cam.global_basis.x
	var spots := {
		"atras-esq": cam.global_position - fwd * 4.0 - rgt * 6.0,
		"atras-dir": cam.global_position - fwd * 4.0 + rgt * 6.0,
		"lado-esq": h.global_position - rgt * 16.0,
		"lado-dir": h.global_position + rgt * 16.0,
	}
	for k in spots:
		var pos: Vector3 = spots[k]
		pos.y = 0.0
		pos.x = clampf(pos.x, -17.0, 17.0)
		pos.z = clampf(pos.z, -11.0, 11.0)
		_windup(main, e, pos)
		for i in range(6):
			await get_tree().process_frame
		var t0 := Time.get_ticks_msec()
		while main.offscreen_alert._age >= 0.0 and Time.get_ticks_msec() - t0 < 5000:
			await get_tree().process_frame
		print("AL ", k, " seen=", main.offscreen_alert._is_seen(cam, e), " alerta durou(ms, real)=", Time.get_ticks_msec() - t0 + 6 * 33, " ball_released=", e._throw_phase != 1)
		await _wait(1.2)
		main.balls[0].reset_to_spawn()
		e._throw_phase = 0
		for i in range(24):
			await get_tree().process_frame
	# controle: inimigo visivel na frente -> nao alerta
	var front: Vector3 = h.global_position + (-cam.global_basis.z) * 6.0
	front.y = 0.0
	_windup(main, e, front)
	await _wait(0.1)
	print("AL control (visible) hold=", main.offscreen_alert._age)
	await _wait(2.0)
	get_tree().quit()
