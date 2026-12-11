extends Node
## Grava a esquiva com echo (Mummy dash + Badboon/Ronin) e o lab na aba ACOES.
const MainScene: PackedScene = preload("res://main.tscn")
func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	for id in ["mummy", "badboon", "ronin"]:
		main._select_human_character(id)
		main.start_match()
		for i in range(40):
			await get_tree().process_frame
		for rep in range(2):
			var dir := Vector3(0, 0, 1) if rep == 0 else Vector3(0, 0, -1)
			if main.human._mummy_ap != null:
				main.human.dodge.start_mummy(dir)
			else:
				main.human.dodge.begin_block(dir)
			for i in range(40):
				await get_tree().process_frame
	main.toggle_anim_lab()
	for i in range(8):
		await get_tree().process_frame
	var lab = main.anim_lab
	var tabs: TabContainer = lab.find_children("*", "TabContainer", true, false)[0]
	tabs.current_tab = 1
	for i in range(10):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("res://captures/lab_acoes.png")
	for i in range(20):
		await get_tree().process_frame
	print("echo recorded")
