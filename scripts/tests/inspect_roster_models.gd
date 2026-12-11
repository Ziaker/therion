extends SceneTree

## Mede escala e altura dos pes de cada personagem do roster (mummy como referencia).

const PATHS := {
	"mummy": "res://assets/tact_units/glb/Tact_Mummy.glb",
	"badboon": "res://assets/dq_tact_units/glb/Badboon.glb",
	"ronin": "res://assets/dq_tact_units/glb/RoninRaccoon.glb",
}
const IDLE := {"mummy": "0137_00", "badboon": "0319_00", "ronin": "0295_00"}


func _init() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	for id in PATHS:
		var holder := Node3D.new()
		root.add_child(holder)
		var model := (load(PATHS[id]) as PackedScene).instantiate() as Node3D
		holder.add_child(model)
		var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
		var clip := ""
		for a in ap.get_animation_list():
			if String(a).contains(String(IDLE[id])):
				clip = String(a)
				break
		print("== ", id, " clip=", clip, " model.scale=", model.scale, " anims=", ap.get_animation_list().size())
		if clip != "":
			ap.play(clip)
			ap.seek(0.0, true)
		await process_frame
		await process_frame
		var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		print("  skeleton xf scale=", sk.global_transform.basis.get_scale(), " origin=", sk.global_transform.origin)
		var miny := 1e9
		var maxy := -1e9
		var minb := ""
		for i in range(sk.get_bone_count()):
			var p := (sk.global_transform * sk.get_bone_global_pose(i)).origin
			if p.y < miny:
				miny = p.y
				minb = sk.get_bone_name(i)
			maxy = maxf(maxy, p.y)
		print("  bones y: min=", snappedf(miny, 0.001), " (", minb, ") max=", snappedf(maxy, 0.001))
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var box: AABB = m.global_transform * m.get_aabb()
			print("  mesh ", m.name, " aabb pos=", box.position, " size=", box.size)
			var baked := m.bake_mesh_from_current_skeleton_pose()
			if baked != null:
				var bb: AABB = m.global_transform * baked.get_aabb()
				print("  BAKED ", m.name, " y=[", snappedf(bb.position.y, 0.001), ", ", snappedf(bb.end.y, 0.001), "] x=[", snappedf(bb.position.x, 0.001), ", ", snappedf(bb.end.x, 0.001), "] z=[", snappedf(bb.position.z, 0.001), ", ", snappedf(bb.end.z, 0.001), "]")
		holder.queue_free()
	quit(0)
