extends SceneTree

func _init() -> void:
	var dirs := [
		"res://assets/monsters_dq",
		"res://assets/tact_units/glb",
		"res://assets/dqxi_units/Dancing Devil",
	]
	for dpath in dirs:
		var d := DirAccess.open(dpath)
		if d == null:
			print("MISSING_DIR ", dpath)
			continue
		d.list_dir_begin()
		var f := d.get_next()
		while f != "":
			if f.ends_with(".glb"):
				_inspect(dpath + "/" + f)
			f = d.get_next()
		d.list_dir_end()
	quit()

func _inspect(path: String) -> void:
	var ps := load(path) as PackedScene
	if ps == null:
		print("LOAD_FAIL ", path)
		return
	var root := ps.instantiate()
	print("=== ", path)
	print("  root=", root.name, " type=", root.get_class())
	_walk(root, 1)
	root.free()

func _walk(node: Node, depth: int) -> void:
	var pad := "  ".repeat(depth)
	var extra := ""
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		extra = " MESH skel=" + str(mi.skeleton)
		if mi.mesh:
			extra += " aabb=" + str(mi.mesh.get_aabb()) + " surf=" + str(mi.mesh.get_surface_count())
			for i in range(mini(2, mi.mesh.get_surface_count())):
				extra += " mat" + str(i) + "=" + str(mi.mesh.surface_get_material(i))
	elif node is Skeleton3D:
		var sk := node as Skeleton3D
		extra = " SKELETON bones=" + str(sk.get_bone_count())
	elif node is AnimationPlayer:
		var ap := node as AnimationPlayer
		var names := ap.get_animation_list()
		extra = " ANIM n=" + str(names.size())
		if names.size() > 0:
			extra += " first=" + str(names[0])
	print(pad + node.name + " [" + node.get_class() + "]" + extra)
	for c in node.get_children():
		_walk(c, depth + 1)
