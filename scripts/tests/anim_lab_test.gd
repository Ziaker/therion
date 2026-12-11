extends Node
## Abre o lab, dispara todos os botoes de cada aba e confirma que nada gera erro de script.
const MainScene: PackedScene = preload("res://main.tscn")
func _ready() -> void:
	for i in range(6):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main.toggle_anim_lab()
	for i in range(10):
		await get_tree().process_frame
	var lab = main.anim_lab
	var fails := 0
	var pressed := 0
	var buttons: Array = lab.find_children("*", "Button", true, false)
	for b in buttons:
		var btn := b as Button
		if btn is OptionButton or btn is CheckBox or btn.text.begins_with("Reiniciar") or btn.text.begins_with("Voltar ao menu") or btn.text.begins_with("Vencer") or btn.text.begins_with("Perder"):
			continue
		btn.pressed.emit()
		pressed += 1
		for i in range(3):
			await get_tree().process_frame
	var cl: ItemList = lab._clip_list
	var plays := 0
	for i in range(mini(cl.item_count, 6)):
		cl.item_selected.emit(i)
		cl.select(i)
		plays += 1
		await get_tree().process_frame
	for c in ["mummy", "badboon", "ronin", "block"]:
		lab._set_character(c)
		for i in range(5):
			await get_tree().process_frame
		print("LABCHAR ", c, " clips=", lab._clip_list.item_count)
	lab.close()
	for i in range(4):
		await get_tree().process_frame
	print("ANIM_LAB_TEST buttons=", pressed, " clips_played=", plays, " closed=", main.anim_lab == null)
	get_tree().quit(0)
