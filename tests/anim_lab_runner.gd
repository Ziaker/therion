extends Node
## Grava o lab em uso: clipe, smear, esquiva, bola.
## godot --path . --resolution 1600x900 --fixed-fps 30 --write-movie x.avi --quit-after 330 res://tests/anim_lab_runner.tscn
const MainScene: PackedScene = preload("res://main.tscn")
func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main.toggle_anim_lab()
	var lab = main.anim_lab
	for i in range(10):
		await get_tree().process_frame
	lab._free_cam_check.button_pressed = true
	lab._orbit_dist = 11.0
	lab._set_character("mummy")
	for i in range(15):
		await get_tree().process_frame
	var cl: ItemList = lab._clip_list
	cl.select(1)
	cl.item_selected.emit(1)
	for i in range(45):
		await get_tree().process_frame
	lab._dir_pick.select(0)
	for m in lab._fx_meshes():
		lab._SmearFX.apply_character_smear(m, lab._fx_dir(), 0.5, 1.5)
	for i in range(30):
		await get_tree().process_frame
	lab._SmearFX.play_dodge_afterimage_origin(lab._fx_meshes(), lab._fx_dir(), main, 0.6, 1.3)
	for i in range(40):
		await get_tree().process_frame
	lab._set_character("badboon")
	for i in range(20):
		await get_tree().process_frame
	lab._ball_launch(1.0)
	for i in range(40):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("res://captures/anim_lab.png")
	lab._ball_launch(1.6)
	for i in range(60):
		await get_tree().process_frame
	print("lab recorded")
