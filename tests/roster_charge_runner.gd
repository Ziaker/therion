extends Node
## Badboon/Ronin segurando a forca da bola (clipe 02) ao lado do Mummy.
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
	main._countdown_left = 0.0
	main.hud_root.visible = false
	if main.menu_root:
		main.menu_root.visible = false
	for i in range(6):
		await get_tree().process_frame
	var ids := ["mummy", "badboon", "ronin"]
	var xs := [-3.5, 0.0, 3.5]
	var ps := []
	for i in range(3):
		var p = main.players[i]
		p.set_character_visual(ids[i])
		p.set_physics_process(false)
		p.global_position = Vector3(xs[i], 0.0, 0.0)
		p.rotation.y = 0.0
		ps.append(p)
	for i in range(3, main.players.size()):
		main.players[i].set_physics_process(false)
		main.players[i].global_position = Vector3(40, 0, 40 + i)
	for b in main.balls:
		b.global_position = Vector3(0, -50, 0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 40.0
	cam.position = Vector3(0.0, 1.8, 10.0)
	cam.look_at(Vector3(0.0, 1.0, 0.0))
	for i in range(30):
		await get_tree().process_frame
	# entra em carga (fase 1) e anima manualmente
	for p in ps:
		p.has_ball = true
		p._throw_phase = 1
		p._throw_timer = 99.0
	for f in range(150):
		for p in ps:
			p._mummy_update_anim(0.0)
		await get_tree().process_frame
		if f % 30 == 0:
			var names := []
			for p in ps:
				names.append(String(p._mummy_anim).get_slice("|", 2))
			print("CHARGE f=", f, " clips=", names)
			get_viewport().get_texture().get_image().save_png("res://captures/charge_%03d.png" % f)
	for p in ps:
		p._throw_phase = 2
		p._mummy_update_anim(0.0)
	await get_tree().process_frame
	var n2 := []
	for p in ps:
		n2.append(String(p._mummy_anim).get_slice("|", 2))
	print("RELEASE clips=", n2)
	get_tree().quit()
