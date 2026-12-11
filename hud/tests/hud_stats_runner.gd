extends Node
## Partida real com cada tema de HUD: confirma a linha de atributos no card e captura a tela.
const MainScene: PackedScene = preload("res://main.tscn")
func _ready() -> void:
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._autoplay = false
	main.start_match()
	for i in range(30):
		await get_tree().process_frame
	main.hud_controller.apply_theme("panel", false)
	for st in [3]:
		HudThemeView.hp_style = st
		for hp in [62.0, 22.0]:
			main.human.hp = hp
			for i in range(40):
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("res://captures/hpopt_%d_%d.png" % [st, int(hp)])
	print("HP_OPTIONS done")
	get_tree().quit()
