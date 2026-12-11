extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _ev_btn(btn: int, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = btn
	e.pressed = pressed
	e.position = Vector2(300, 300)
	Input.parse_input_event(e)
func _ready() -> void:
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main.toggle_anim_lab()
	for i in range(8):
		await get_tree().process_frame
	var lab = main.anim_lab
	var y0: float = lab._orbit_yaw
	var d0: float = lab._orbit_dist
	_ev_btn(MOUSE_BUTTON_LEFT, true)
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(60, 20)
	m.position = Vector2(360, 320)
	Input.parse_input_event(m)
	await get_tree().process_frame
	_ev_btn(MOUSE_BUTTON_LEFT, false)
	_ev_btn(MOUSE_BUTTON_WHEEL_UP, true)
	await get_tree().process_frame
	print("LABCAM cam_livre=", lab._free_cam_check.button_pressed, " yaw_mudou=", not is_equal_approx(y0, lab._orbit_yaw), " zoom_mudou=", lab._orbit_dist < d0)
	get_tree().quit()
