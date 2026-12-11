extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _ready() -> void:
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._autoplay = true
	main.start_match()
	var ids := ["mummy", "badboon", "ronin"]
	for i in range(3):
		main.players[i].set_character_visual(ids[i])
	for i in range(240):
		await get_tree().process_frame
		if i == 60 or i == 150 or i == 235:
			get_viewport().get_texture().get_image().save_png("res://captures/shadow_%d.png" % i)
	get_tree().quit()
