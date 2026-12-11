extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _drag(btn: int, dx: float, dy: float) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = btn
	down.pressed = true
	down.position = Vector2(500, 400)
	Input.parse_input_event(down)
	await get_tree().process_frame
	for i in range(5):
		var mm := InputEventMouseMotion.new()
		mm.position = Vector2(500 + dx * (i + 1) / 5.0, 400 + dy * (i + 1) / 5.0)
		mm.relative = Vector2(dx / 5.0, dy / 5.0)
		mm.button_mask = 1 << (btn - 1)
		Input.parse_input_event(mm)
		await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = btn
	up.pressed = false
	up.position = Vector2(500, 400)
	Input.parse_input_event(up)
	await get_tree().process_frame
func _ready() -> void:
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main.toggle_anim_lab()
	for i in range(10):
		await get_tree().process_frame
	var lab = main.anim_lab
	print("CAM free=", lab._free_cam_check.button_pressed, " current=", lab._cam.current)
	var p0: Vector3 = lab._cam.global_position
	await _drag(MOUSE_BUTTON_LEFT, 200, 0)
	for i in range(3): await get_tree().process_frame
	var p1: Vector3 = lab._cam.global_position
	print("CAM left-drag moved=", snappedf(p0.distance_to(p1), 0.01))
	await _drag(MOUSE_BUTTON_RIGHT, 0, 120)
	for i in range(3): await get_tree().process_frame
	var p2: Vector3 = lab._cam.global_position
	print("CAM right-drag moved=", snappedf(p1.distance_to(p2), 0.01))
	await _drag(MOUSE_BUTTON_MIDDLE, 100, 0)
	for i in range(3): await get_tree().process_frame
	print("CAM middle-drag moved=", snappedf(p2.distance_to(lab._cam.global_position), 0.01))
	get_tree().quit()
