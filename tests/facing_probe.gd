extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
func _key(k: int, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = pressed
	Input.parse_input_event(e)
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.5)
	main.start_match()
	await _wait(1.0)
	var h = main.human
	for p in main.players:
		if p != h:
			p.set_physics_process(false)
	h.global_position = Vector3(8.0, 0.0, 0.0)
	await _wait(0.8)
	var y0: float = h.visual.rotation.y
	await _wait(1.0)
	var y1: float = h.visual.rotation.y
	print("FACING idle_stays_put=", absf(angle_difference(y0, y1)) < 0.02, " yaw=", snappedf(y1, 0.01))
	# anda com a bola na mao: deve olhar para onde anda, nao para a mira
	h.has_ball = true
	_key(KEY_W, true)
	await _wait(0.8)
	var mv := Vector3(h.velocity.x, 0.0, h.velocity.z)
	var want := atan2(mv.x, mv.z)
	print("FACING moving_with_ball yaw_err=", snappedf(absf(angle_difference(h.visual.rotation.y, want)), 0.01), " speed=", snappedf(mv.length(), 0.1))
	_key(KEY_W, false)
	print("FACING done")
	get_tree().quit()
