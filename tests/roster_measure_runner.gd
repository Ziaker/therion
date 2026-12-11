extends Node
const PATHS := {"mummy": "res://assets/tact_units/glb/Tact_Mummy.glb","badboon": "res://assets/dq_tact_units/glb/Badboon.glb","ronin": "res://assets/dq_tact_units/glb/RoninRaccoon.glb"}
const IDLE := {"mummy": "0137_00", "badboon": "0319_00", "ronin": "0295_00"}
func _ready() -> void:
	for id in PATHS:
		var model := (load(PATHS[id]) as PackedScene).instantiate() as Node3D
		add_child(model)
		var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
		for a in ap.get_animation_list():
			if String(a).contains(String(IDLE[id])):
				ap.play(a)
				ap.seek(0.0, true)
		for i in range(4):
			await get_tree().process_frame
		var lo := 1e9
		var hi := -1e9
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var baked := m.bake_mesh_from_current_skeleton_pose()
			if baked == null:
				print("MEASURE ", id, " bake null ", m.name)
				continue
			var bb: AABB = m.global_transform * baked.get_aabb()
			lo = minf(lo, bb.position.y)
			hi = maxf(hi, bb.end.y)
		print("MEASURE ", id, " y_min=", snappedf(lo, 0.001), " y_max=", snappedf(hi, 0.001), " height=", snappedf(hi - lo, 0.001))
		model.queue_free()
	get_tree().quit()
