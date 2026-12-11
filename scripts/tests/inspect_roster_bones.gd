extends SceneTree
const PATHS := {"mummy": "res://assets/tact_units/glb/Tact_Mummy.glb","badboon": "res://assets/dq_tact_units/glb/Badboon.glb","ronin": "res://assets/dq_tact_units/glb/RoninRaccoon.glb"}
const IDLE := {"mummy": "0137_00", "badboon": "0319_00", "ronin": "0295_00"}
func _init() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	for id in PATHS:
		var model := (load(PATHS[id]) as PackedScene).instantiate() as Node3D
		root.add_child(model)
		var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
		for a in ap.get_animation_list():
			if String(a).contains(String(IDLE[id])):
				ap.play(a); ap.seek(0.0, true)
		await process_frame
		await process_frame
		var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		var rows := []
		for i in range(sk.get_bone_count()):
			var p := (sk.global_transform * sk.get_bone_global_pose(i)).origin
			rows.append([p.y, sk.get_bone_name(i), p])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		print("== ", id, " bones=", sk.get_bone_count())
		for k in range(0):
			print("  top ", rows[k][1], " y=", snappedf(rows[k][0], 0.001))
		for r in rows:
			var n: String = r[1]
			if n in ["j_head","j_kosi","n_hara","j_ashi_L","j_ashi_R","j_foot_L","j_foot_R","j_toe_L","j_toe_R","j_asi_l","j_asi_r","j_kosi","eff_floor","n_root","j_ear_L"] or n.contains("foot") or n.contains("toe") or n.contains("ankle") or n.contains("head") or n.contains("kosi") or n.contains("atama") or n.contains("kubi") or n.contains("neck") or n.contains("mune") or n.contains("spine"):
				print("  ", n, " y=", snappedf(r[0], 0.001))
		model.queue_free()
	quit(0)
