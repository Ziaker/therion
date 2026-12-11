extends Node
## Salva quadros consecutivos da esquiva real (echo) para auditoria visual.
const MainScene: PackedScene = preload("res://main.tscn")
func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	var id := "mummy"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--char="):
			id = a.substr(7)
	main._select_human_character(id)
	main.start_match()
	for i in range(40):
		await get_tree().process_frame
	var h = main.human
	var d := Vector3(0, 0, 1)
	if h._mummy_ap != null:
		h.dodge.start_mummy(d)
	else:
		h.dodge.begin_block(d)
	for i in range(24):
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://captures/frames/%s_%02d.png" % [id, i])
	print("frames saved pos=", h.global_position)
	get_tree().quit()
