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
	for c in ["mummy", "ronin", "badboon"]:
		main._select_human_character(c)
		await _wait(1.0)
		var h = main.human
		h.set_physics_process(false)
		for yaw in [0.0, 1.0, 2.5]:
			h.visual.rotation.y = yaw
			h._update_body_collision()
			# centro do casco (mundo) vs centro dos vertices do mesh (mundo)
			var pts: PackedVector3Array = load("res://scripts/body_measure.gd").skinned_points(h, h._mummy_model)
			# pontos vem no referencial do visual: leva ao mundo girando pelo yaw atual
			var mc := Vector2.ZERO
			for p in pts:
				var w := Vector3(p.x, 0.0, p.z).rotated(Vector3.UP, h.visual.rotation.y)
				mc += Vector2(w.x, w.z)
			mc /= float(pts.size())
			var hc := Vector2.ZERO
			for v in h._hull_poly:
				var w := Vector3(v.x, 0.0, v.y).rotated(Vector3.UP, h._hurtbox.rotation.y)
				hc += Vector2(w.x, w.z)
			hc /= float(h._hull_poly.size())
			print("ALIGN ", c, " yaw=", yaw, " mesh_center=", mc.snappedf(0.01), " hull_center=", hc.snappedf(0.01), " cap_off=", Vector2(h._col_node.position.x, h._col_node.position.z).snappedf(0.01), " hurtbox_yaw=", snappedf(h._hurtbox.rotation.y, 0.01))
	print("ALIGN done")
	get_tree().quit()
