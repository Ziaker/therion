extends Node
## Confere que Badboon/Ronin mantem a escala em partida real (start_match, esquiva, reinicio) e captura a tela do jogo.
const MainScene: PackedScene = preload("res://main.tscn")
func _gs(p) -> float:
	return (p._mummy_model as Node3D).global_transform.basis.get_scale().y
func _ready() -> void:
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	for id in ["ronin", "badboon"]:
		main._select_human_character(id)
		main.start_match()
		for i in range(40):
			await get_tree().process_frame
		var h = main.human
		var s0 := _gs(h)
		h.dodge.begin_block(Vector3(0, 0, 1))
		for i in range(40):
			await get_tree().process_frame
		var s1 := _gs(h)
		main.start_match()
		for i in range(40):
			await get_tree().process_frame
		var s2 := _gs(main.human)
		print("SCALE_CHECK ", id, " inicio=", snappedf(s0, 0.01), " apos_dodge=", snappedf(s1, 0.01), " apos_restart=", snappedf(s2, 0.01))
		get_viewport().get_texture().get_image().save_png("res://captures/game_%s.png" % id)
	get_tree().quit()
