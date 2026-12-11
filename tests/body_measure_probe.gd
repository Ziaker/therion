extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
func _skels(n: Node, out: Array) -> void:
	if n is Skeleton3D:
		out.append(n)
	for c in n.get_children():
		_skels(c, out)
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.5)
	main.start_match()
	await _wait(1.2)
	for c in ["ronin", "badboon", "mummy"]:
		main._select_human_character(c)
		await _wait(0.8)
		var h = main.human
		var model = h.get("_mummy_model")
		var r: Dictionary = load("res://scripts/body_measure.gd").measure(h, model)
		print("BODY ", c, " scale=", snappedf(model.scale.x, 0.01), " ", r)
	print("BODY done")
	get_tree().quit()
