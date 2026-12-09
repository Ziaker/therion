extends SceneTree

func _init() -> void:
	var methods := ClassDB.class_get_method_list("MeshInstance3D")
	for m in methods:
		if "bake" in String(m.name):
			print("MI_METHOD ", m.name)
	var skel_methods := ClassDB.class_get_method_list("Skeleton3D")
	for m in skel_methods:
		if "bake" in String(m.name) or "pose" in String(m.name):
			print("SKEL_METHOD ", m.name)
	for file in ["Monster_Arremessador.glb", "Monster_Veloz.glb", "Monster_Tanque.glb"]:
		var path: String = "res://assets/monsters/" + file
		var ps := load(path) as PackedScene
		if ps == null:
			print("MISSING ", path)
			continue
		var root := ps.instantiate()
		print("=== ", file)
		_walk(root, 0)
		root.free()
	quit()

func _walk(node: Node, depth: int) -> void:
	var pad := "  ".repeat(depth)
	var extra := ""
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		extra = " mesh=" + str(mi.mesh) + " surfaces=" + str(mi.mesh.get_surface_count() if mi.mesh else 0)
		if mi.mesh:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(i)
				extra += " mat%d=%s" % [i, str(mat)]
	elif node is AnimationPlayer:
		var ap := node as AnimationPlayer
		var names: Array = []
		for a in ap.get_animation_list():
			names.append(a)
		extra = " anims=" + str(names)
	elif node is Skeleton3D:
		var sk := node as Skeleton3D
		extra = " bones=" + str(sk.get_bone_count())
	print(pad + node.name + " [" + node.get_class() + "]" + extra)
	for c in node.get_children():
		_walk(c, depth + 1)
