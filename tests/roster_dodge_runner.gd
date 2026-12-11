extends Node
## Esquiva real de Badboon/Ronin: mede escala/altura do modelo a cada frame e salva frames.
const MainScene: PackedScene = preload("res://main.tscn")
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
		var m: Node3D = h._mummy_model
		var base: float = m.global_transform.basis.get_scale().y
		for mode in ["mummy", "block"]:
			var lo := 99.0
			var hi := 0.0
			if mode == "mummy":
				h.dodge.start_mummy(Vector3(0, 0, 1))
			else:
				h.dodge.begin_block(Vector3(0, 0, -1))
			for f in range(45):
				await get_tree().process_frame
				var sc: float = m.global_transform.basis.get_scale().y
				lo = minf(lo, sc)
				hi = maxf(hi, sc)
				if f == 6 or f == 14:
					get_viewport().get_texture().get_image().save_png("res://captures/dodge_%s_%s_%d.png" % [id, mode, f])
			print("DODGE_SCALE ", id, " ", mode, " base=", snappedf(base, 0.01), " min=", snappedf(lo, 0.01), " max=", snappedf(hi, 0.01))
			for f in range(30):
				await get_tree().process_frame
	get_tree().quit()
