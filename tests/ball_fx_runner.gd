extends Node
## Grava os 15 extras de FX da bola em sequencia (lab, camera livre, HUD oculto).
## godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie x.avi --quit-after 900 res://tests/ball_fx_runner.tscn
const MainScene: PackedScene = preload("res://main.tscn")
var main: Node
var lab

func _wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _shot(name: String) -> void:
	var b = lab._ball
	print("PROBE ", name, " ballpos=", b.global_position, " vel=", b.linear_velocity, " landing_vis=", b._landing_node.visible, " landing=", b._landing_node.global_position, " state=", b.state, " threat=", b._threat, " human=", main.human, " subj=", lab._subject)
	get_viewport().get_texture().get_image().save_png("res://captures/ballfx_%s.png" % name)

func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _wait(8)
	main = MainScene.instantiate()
	add_child(main)
	await _wait(8)
	main.toggle_anim_lab()
	lab = main.anim_lab
	await _wait(10)
	lab._free_cam_check.button_pressed = true
	lab._orbit_dist = 7.5
	lab._set_character("mummy")
	await _wait(10)
	lab.visible = false
	var ball = lab._ball
	# 1) quiques seguidos
	ball.call("drop_at", lab._subject.global_position + Vector3(0.0, 5.0, 3.0))
	await _wait(25)
	_shot("bounce_a")
	await _wait(35)
	_shot("bounce_b")
	await _wait(40)
	# 2) reta
	lab._ball_speed.value = 20.0
	lab._ball_launch(1.0)
	await _wait(6)
	_shot("throw_straight")
	await _wait(40)
	# 3) super
	lab._ball_launch(1.6)
	await _wait(5)
	_shot("throw_super")
	await _wait(45)
	# 4) curva
	lab._ball_launch(1.0, Vector3(0, 0, 14.0))
	await _wait(4)
	_shot("throw_curve")
	await _wait(50)
	# 5) lob alto
	lab._orbit_dist = 15.0
	ball.call("launch", lab._subject.global_position + Vector3(0.8, 1.2, 0.0), Vector3(6.0, 9.5, 0.0), lab._subject, 0, 10.0)
	await _wait(18)
	_shot("lob_up")
	await _wait(14)
	_shot("lob_mid")
	await _wait(40)
	_shot("lob_down")
	await _wait(40)
	# 6) bola do oponente em mim
	lab._orbit_dist = 7.5
	var dummy = lab._dummy
	var subj = lab._subject
	var from: Vector3 = dummy.global_position + Vector3(-0.8, 1.2, 0.0)
	var dir: Vector3 = (subj.global_position + Vector3(0, 1.0, 0) - from).normalized()
	ball.call("launch", from, dir * 18.0, dummy, int(dummy.get("team")), 10.0)
	await _wait(8)
	_shot("threat")
	await _wait(40)
	# 7) especial cheio
	subj.set("special_points", 4)
	ball.call("pick_up", subj)
	await _wait(10)
	_shot("special_a")
	await _wait(20)
	_shot("special_b")
	await _wait(40)
	print("BALLFX recorded threat_state=", ball.get("_threat"))
