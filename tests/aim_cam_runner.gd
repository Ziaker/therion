extends Node
## Evidencia em video: mira automatica + TAB + camera suave por mouse.
## godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie captures/aim_cam.avi --quit-after 360 res://tests/aim_cam_runner.tscn

const MainScene: PackedScene = preload("res://main.tscn")

func _motion(dx: float, dy: float) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(dx, dy)
	main._unhandled_input(ev)

func _tab() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_TAB
	e.pressed = true
	main._unhandled_input(e)

var main

func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	for i in range(8):
		await get_tree().process_frame
	main = MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main.settings.persist = false
	main.start_match()
	main._countdown_left = 0.0
	main.time_left = 90.0
	# 0-1.5s: mira automatica parada; 1.5s TAB; 3s TAB; 4.5s TAB(auto); 5.5-8s camera gira; 9s recentra
	for f in range(360):
		await get_tree().process_frame
		if f == 45 or f == 90 or f == 135 or f == 160:
			_tab()
		if f >= 165 and f < 225:
			_motion(7.0, 0.0)
		if f >= 225 and f < 270:
			_motion(-9.0, -2.0)
		if f >= 270 and f < 300:
			_motion(0.0, 6.0)
		if f == 310:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_MIDDLE
			mb.pressed = true
			main._unhandled_input(mb)
		if f % 30 == 0:
			var im := get_viewport().get_texture().get_image()
			im.save_png("res://captures/aimcam_%03d.png" % f)
