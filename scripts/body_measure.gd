extends RefCounted

## Mede o corpo real de um personagem (vertices do mesh com a pose de esqueleto aplicada),
## no referencial do jogador, para derivar a colisao. Usado pelo baker e pelo lab.

static func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

## Pontos do mesh (pose atual, com skinning) no referencial do jogador girado pela direcao do visual.
static func skinned_points(player: Node3D, model: Node) -> PackedVector3Array:
	return _collect(player, model)


## Pegada convexa do corpo inteiro no plano XZ (referencial do visual) + altura.
## {poly: PackedVector2Array, height, bottom, equiv_radius}. Descarta 0,5% dos vertices mais
## distantes (lixo isolado) e arredonda em grade de 6 cm para o casco ficar com poucos vertices.
static func footprint(player: Node3D, model: Node, margin: float = 0.03) -> Dictionary:
	var pts := _collect(player, model)
	if pts.is_empty():
		return {}
	var ys := PackedFloat32Array()
	for p in pts:
		ys.append(p.y)
	ys.sort()
	var bottom: float = ys[int(ys.size() * 0.005)]
	var top: float = ys[int(ys.size() * 0.995)]
	var flat: Array = []
	for p in pts:
		if p.y >= bottom - 0.02:
			flat.append(Vector2(p.x, p.z))
	var ctr := Vector2.ZERO
	for v in flat:
		ctr += v
	ctr /= float(flat.size())
	flat.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(ctr) < b.distance_squared_to(ctr))
	flat.resize(int(flat.size() * 0.995))
	var grid := {}
	for v in flat:
		var q := Vector2(roundf(v.x / 0.06) * 0.06, roundf(v.y / 0.06) * 0.06)
		grid[q] = true
	var hull := Geometry2D.convex_hull(PackedVector2Array(grid.keys()))
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.remove_at(hull.size() - 1)
	# margem para fora
	var c2 := Vector2.ZERO
	for v in hull:
		c2 += v
	c2 /= float(hull.size())
	var out := PackedVector2Array()
	for v in hull:
		out.append(v + (v - c2).normalized() * margin)
	var area := 0.0
	for i in range(out.size()):
		var a: Vector2 = out[i]
		var b: Vector2 = out[(i + 1) % out.size()]
		area += a.x * b.y - b.x * a.y
	area = absf(area) * 0.5
	# tronco: distancia mediana ao centro do corpo (faixa 15%-75% da altura) = raio da capsula de movimento
	var h: float = top - bottom
	var band: Array = []
	for p in pts:
		if p.y > bottom + h * 0.15 and p.y < bottom + h * 0.75:
			band.append(Vector2(p.x, p.z))
	var bc := Vector2.ZERO
	for v in band:
		bc += v
	bc /= float(maxi(band.size(), 1))
	var ds := PackedFloat32Array()
	for v in band:
		ds.append(v.distance_to(bc))
	ds.sort()
	var core: float = ds[int(ds.size() * 0.5)] if ds.size() > 0 else 0.45
	return {"poly": out, "height": h, "bottom": bottom, "equiv_radius": sqrt(area / PI), "core_radius": core, "center": bc}


## Devolve {height, radius, width_x, depth_z, center, count} ou {} se nao houver mesh.
static func measure(player: Node3D, model: Node) -> Dictionary:
	var pts := _collect(player, model)
	return _stats(pts)


static func _collect(player: Node3D, model: Node) -> PackedVector3Array:
	var meshes: Array = []
	_meshes(model, meshes)
	var inv := player.global_transform.affine_inverse()
	var yaw: float = 0.0
	var vis = player.get("visual")
	if vis is Node3D:
		yaw = (vis as Node3D).rotation.y
	var rot := Basis(Vector3.UP, -yaw)
	var pts := PackedVector3Array()
	for mi: MeshInstance3D in meshes:
		var skel: Skeleton3D = null
		if mi.skeleton != NodePath() and mi.has_node(mi.skeleton):
			skel = mi.get_node(mi.skeleton)
		var skin: Skin = mi.skin
		for s in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(s)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones = arr[Mesh.ARRAY_BONES]
			var weights = arr[Mesh.ARRAY_WEIGHTS]
			var skinned: bool = skel != null and skin != null and bones != null and weights != null and bones.size() > 0
			var per: int = 4
			if skinned:
				per = int(bones.size() / verts.size())
			# cache das matrizes por bind
			var mats: Array = []
			if skinned:
				for b in range(skin.get_bind_count()):
					var bi: int = skin.get_bind_bone(b)
					if bi < 0:
						bi = skel.find_bone(skin.get_bind_name(b))
					if bi < 0:
						mats.append(Transform3D.IDENTITY)
					else:
						mats.append(skel.global_transform * skel.get_bone_global_pose(bi) * skin.get_bind_pose(b))
			for i in range(verts.size()):
				var wp: Vector3
				if skinned:
					var acc := Vector3.ZERO
					var wsum := 0.0
					for k in range(per):
						var w: float = weights[i * per + k]
						if w <= 0.0:
							continue
						var bidx: int = bones[i * per + k]
						if bidx < mats.size():
							acc += (mats[bidx] as Transform3D) * verts[i] * w
							wsum += w
					wp = acc / wsum if wsum > 0.0 else mi.global_transform * verts[i]
				else:
					wp = mi.global_transform * verts[i]
				pts.append(rot * (inv * wp))
	return pts


static func _stats(pts: PackedVector3Array) -> Dictionary:
	if pts.is_empty():
		return {}
	var ys := PackedFloat32Array()
	for p in pts:
		ys.append(p.y)
	ys.sort()
	var top: float = ys[int(ys.size() * 0.995)]
	var bottom: float = ys[int(ys.size() * 0.005)]
	var h: float = top - bottom
	# horizontais: tronco/quadril (15% a 75% da altura)
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	for p in pts:
		if p.y > bottom + h * 0.15 and p.y < bottom + h * 0.75:
			xs.append(p.x)
			zs.append(p.z)
	xs.sort()
	zs.sort()
	var cx: float = xs[xs.size() / 2]
	var cz: float = zs[zs.size() / 2]
	var dists := PackedFloat32Array()
	for i in range(xs.size()):
		pass
	for p in pts:
		if p.y > bottom + h * 0.15 and p.y < bottom + h * 0.75:
			dists.append(Vector2(p.x - cx, p.z - cz).length())
	dists.sort()
	var r85: float = dists[int(dists.size() * 0.85)]
	var r95: float = dists[int(dists.size() * 0.95)]
	return {
		"height": h, "bottom": bottom, "radius85": r85, "radius95": r95,
		"width_x": xs[int(xs.size() * 0.95)] - xs[int(xs.size() * 0.05)],
		"depth_z": zs[int(zs.size() * 0.95)] - zs[int(zs.size() * 0.05)],
		"center": Vector2(cx, cz), "count": pts.size(),
	}
