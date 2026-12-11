extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _wait(8)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(10)
	main.toggle_anim_lab()
	var lab = main.anim_lab
	await _wait(20)
	lab._orbit_dist = 6.5
	lab._cam_target = Vector3(-4.0, 0.8, 0.0)
	lab._body_show.button_pressed = true
	lab._panel.visible = false
	lab._orbit_pitch = 0.55
	for c in ["mummy", "ronin", "badboon"]:
		lab._set_character(c)
		await _wait(45)
		lab._orbit_yaw = 0.9
		lab._cam_target = lab._subject.global_position + Vector3(0, 0.8, 0)
		await _wait(10)
		get_viewport().get_texture().get_image().save_png("res://captures/lab_body_%s.png" % c)
		await _wait(15)
	print("BODYR done")
