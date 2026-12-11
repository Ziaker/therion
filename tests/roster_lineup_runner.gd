extends Node

## Alinha mummy/badboon/ronin lado a lado (camera frontal baixa) para conferir escala e pes no chao.
## godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie x.avi --quit-after 150 res://tests/roster_lineup_runner.tscn

const MainScene: PackedScene = preload("res://main.tscn")


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._autoplay = true
	main.start_match()
	main.hud_root.visible = false
	if main.menu_root:
		main.menu_root.visible = false
	for i in range(6):
		await get_tree().process_frame
	if "--match" in OS.get_cmdline_user_args():
		var ids2 := ["mummy", "badboon", "ronin"]
		for i in range(3):
			main.players[i].set_character_visual(ids2[i])
			main.players[3 + i].set_character_visual(ids2[(i + 1) % 3])
		main.time_left = 60.0
		var mc := Camera3D.new()
		add_child(mc)
		mc.current = true
		mc.fov = 54.0
		mc.position = Vector3(0.0, 29.0, 21.0)
		mc.look_at(Vector3(0, 0, 0))
		for i in range(240):
			await get_tree().process_frame
		var im := get_viewport().get_texture().get_image()
		im.save_png("res://captures/roster_match.png")
		return
	var ids := ["mummy", "badboon", "ronin"]
	var xs := [-3.0, 0.0, 3.0]
	for i in range(3):
		var p = main.players[i]
		p.set_character_visual(ids[i])
		p.set_physics_process(false)
		p.global_position = Vector3(xs[i], 0.0, 0.0)
		p.rotation.y = 0.0
		if p.has_method("reset_physics_interpolation"):
			p.reset_physics_interpolation()
	for i in range(3, main.players.size()):
		main.players[i].global_position = Vector3(40, 0, 40 + i)
	var ball = main.get("ball")
	if ball != null:
		ball.global_position = Vector3(0, -50, 0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 40.0
	cam.position = Vector3(0.0, 5.0, 9.0)
	cam.look_at(Vector3(0.0, 1.0, 0.0))
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var label := Label.new()
	label.text = "MUMMY  |  BADBOON  |  RONIN"
	label.add_theme_font_size_override("font_size", 28)
	label.position = Vector2(380, 20)
	layer.add_child(label)
	for i in range(40):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://captures/roster_lineup.png")
	print("saved lineup")
