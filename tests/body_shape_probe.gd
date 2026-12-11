extends Node
const AnimOverrides = preload("res://scripts/lab/anim_overrides.gd")
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
func _ready() -> void:
	AnimOverrides.persist = false
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.5)
	main.start_match()
	await _wait(1.0)
	for c in ["mummy", "ronin", "badboon", "block"]:
		main._select_human_character(c)
		await _wait(0.5)
		var h = main.human
		print("BODYSHAPE ", c, " default r=", h.body_radius, " h=", h.body_height, " shape r=", h._col_shape.radius, " h=", h._col_shape.height, " col_y=", h._col_node.position.y)
	main._select_human_character("ronin")
	await _wait(0.5)
	AnimOverrides.set_body("ronin", 0.7, 1.55)
	for p in main.players:
		if String(p.get("_character_id")) == "ronin":
			p.call("reload_character_visual")
	await _wait(0.5)
	var h2 = main.human
	var outer = null
	for p in main.players:
		if p.role == 1 and String(p.get("_character_id")) == "ronin":
			outer = p
	print("BODYSHAPE override ronin inner r=", h2.body_radius, " h=", h2.body_height, " outer r=", (outer.body_radius if outer else "n/a"))
	print("BODYSHAPE done")
	get_tree().quit()
