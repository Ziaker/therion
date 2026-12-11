extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.5)
	main.start_match()
	await _wait(1.0)
	for c in ["mummy", "ronin", "badboon", "block"]:
		main._select_human_character(c)
		await _wait(1.0)
		var h = main.human
		var poly: PackedVector2Array = h._hull_poly
		var xs := []
		var zs := []
		for v in poly:
			xs.append(v.x)
			zs.append(v.y)
		xs.sort()
		zs.sort()
		print("HULL ", c, " active=", h._hull_active, " verts=", poly.size(), " equiv_r=", snappedf(h.body_radius, 0.01), " h=", snappedf(h.body_height, 0.01), " x=[", snappedf(xs[0] if xs.size() else 0, 0.01), ",", snappedf(xs[-1] if xs.size() else 0, 0.01), "] z=[", snappedf(zs[0] if zs.size() else 0, 0.01), ",", snappedf(zs[-1] if zs.size() else 0, 0.01), "]")
	# colisao entre jogadores: normal atravessa, knockback colide
	var a = main.inner_team[0][0]
	var b = main.inner_team[1][0]
	for p in main.players:
		if p != a and p != b:
			p.set_physics_process(false)
	a.set_physics_process(false)
	b.set_physics_process(false)
	a.global_position = Vector3(2.0, 0.0, 0.0)
	b.global_position = Vector3(2.0, 0.0, 0.0)
	await _wait(0.2)
	print("HULL overlap_allowed=", a.global_position.distance_to(b.global_position) < 0.2, " mask_a=", a.collision_mask)
	a.set_physics_process(true)
	b.set_physics_process(true)
	await _wait(0.3)
	print("HULL mask_normal=", a.collision_mask, " knocked=", a.is_knocked())
	a.call("apply_knockback", Vector3(6, 0, 0))
	await _wait(0.1)
	print("HULL mask_knocked=", a.collision_mask, " knocked=", a.is_knocked())
	print("HULL done")
	get_tree().quit()
