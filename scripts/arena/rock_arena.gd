extends RefCounted
## Muralhas de pedra construidas com blocos 3D.
##
## As paredes visiveis ficam atras do plano de colisao original (x = +-21.75,
## z = +-FLOOR_HZ-0.25): as bolas continuam quicando nesse plano invisivel. As pedras
## sao blocos angulares em fiadas, com fundo escuro, capeamento, contrafortes
## e pilares de canto. Nenhuma pedra adiciona colisao.

const SupportTerritoryRef = preload("res://scripts/support_territory.gd")
const ArenaThemes = preload("res://scripts/arena/arena_themes.gd")
const FLOOR_HX := SupportTerritoryRef.FLOOR_HX
const FLOOR_HZ := SupportTerritoryRef.FLOOR_HZ
const WALL_T := 0.5
## Topo maximo do capeamento (cap_y max 2,2 + 0,175 + 0,06, mais meia altura 0,175).
const WALL_COLLISION_H := 2.61
const WALL_H := 2.4
const STATUE_GAP := 4.0
const COURSE_H := 0.55

const BLOCK_CORNERS := [
	Vector3(-1.0, -1.0, -1.0), Vector3(1.0, -1.0, -1.0),
	Vector3(1.0, 1.0, -1.0), Vector3(-1.0, 1.0, -1.0),
	Vector3(-1.0, -1.0, 1.0), Vector3(1.0, -1.0, 1.0),
	Vector3(1.0, 1.0, 1.0), Vector3(-1.0, 1.0, 1.0),
]

const BLOCK_FACES := [
	[1, 2, 6, 5], [4, 7, 3, 0],
	[3, 7, 6, 2], [0, 1, 5, 4],
	[4, 5, 6, 7], [0, 3, 2, 1],
]

const ROCK_COLORS := [
	Color("#4a5450"), Color("#6b7066"), Color("#5b4b40"),
	Color("#3e4a4c"), Color("#7a7d70"), Color("#4f5b45"),
]

const RIDGE_COLORS := [
	Color("#252e30"), Color("#2d3535"), Color("#332e2a"),
]


static func build(world: Node3D) -> void:
	var root := Node3D.new()
	root.name = "RockArena"
	world.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EED2027
	var mats := _materials(ArenaThemes.theme().rock)
	var ridge_mats := _materials(ArenaThemes.theme().ridge)
	var blocks: Array = [
		_block_mesh(101), _block_mesh(211),
		_block_mesh(307), _block_mesh(419),
		_rock_mesh(51, 1), _rock_mesh(67, 1),
	]
	var boulders: Array = [
		_rock_mesh(51, 1), _rock_mesh(67, 1), _rock_mesh(83, 1),
	]
	var batches := {}
	_build_walls(root, rng, blocks, mats, batches)
	_flush_batches(root, batches, blocks, mats)
	_build_backing(root)
	_build_contact_strips(root)
	_build_ridge(root, rng, boulders, ridge_mats)
	_build_corner_pylons(root, rng, blocks, mats, batches)
	_flush_batches(root, batches, blocks, mats)


static func _materials(colors: Array) -> Array:
	var mats: Array = []
	for color in colors:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 1.0
		mat.metallic = 0.0
		mats.append(mat)
	return mats


static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 0.000001:
		return
	normal = normal.normalized()
	var centroid := (a + b + c) / 3.0
	if normal.dot(centroid) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	st.set_normal(normal)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _block_mesh(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var corners: Array = []
	for point in BLOCK_CORNERS:
		var corner: Vector3 = (point as Vector3) * 0.5
		corner += Vector3(rng.randf_range(-0.075, 0.075), rng.randf_range(-0.075, 0.075), rng.randf_range(-0.075, 0.075))
		corners.append(corner)
	var bevel := rng.randf_range(0.07, 0.16)
	var face_pts: Array = []
	var edge_map := {}
	for face_index in range(BLOCK_FACES.size()):
		var indices: Array = BLOCK_FACES[face_index]
		var center := Vector3.ZERO
		for index in indices:
			center += corners[index] as Vector3
		center /= 4.0
		var pts: Array = []
		for index in indices:
			var p: Vector3 = (corners[index] as Vector3).lerp(center, bevel)
			p += Vector3(rng.randf_range(-0.012, 0.012), rng.randf_range(-0.012, 0.012), rng.randf_range(-0.012, 0.012))
			pts.append(p)
		face_pts.append(pts)
		for edge_index in range(4):
			var a: int = indices[edge_index]
			var b: int = indices[(edge_index + 1) % 4]
			var key := "%d_%d" % [mini(a, b), maxi(a, b)]
			if not edge_map.has(key):
				edge_map[key] = []
			(edge_map[key] as Array).append([face_index, edge_index, a, b])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pts in face_pts:
		var p: Array = pts
		_add_tri(st, p[0], p[1], p[2])
		_add_tri(st, p[0], p[2], p[3])
	for key in edge_map:
		var entries: Array = edge_map[key]
		if entries.size() != 2:
			continue
		var e0: Array = entries[0]
		var e1: Array = entries[1]
		var f0: int = e0[0]
		var e0_index: int = e0[1]
		var f1: int = e1[0]
		var e1_index: int = e1[1]
		var a0: Vector3 = (face_pts[f0] as Array)[e0_index]
		var a1: Vector3 = (face_pts[f0] as Array)[(e0_index + 1) % 4]
		var b0: Vector3 = (face_pts[f1] as Array)[e1_index]
		var b1: Vector3 = (face_pts[f1] as Array)[(e1_index + 1) % 4]
		_add_tri(st, a0, a1, b1)
		_add_tri(st, a0, b1, b0)
	for corner_index in range(8):
		var pts: Array = []
		for face_index in range(BLOCK_FACES.size()):
			var indices: Array = BLOCK_FACES[face_index]
			for local_index in range(4):
				if indices[local_index] == corner_index:
					pts.append((face_pts[face_index] as Array)[local_index])
		if pts.size() == 3:
			_add_tri(st, pts[0], pts[1], pts[2])
	return st.commit()


static func _rock_mesh(seed: int, subdiv: int) -> ArrayMesh:
	# Icosaedro para as rochas de fundo.
	var t := (1.0 + sqrt(5.0)) * 0.5
	var verts: Array = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for index in range(verts.size()):
		verts[index] = (verts[index] as Vector3).normalized()
	var faces: Array = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7),
		Vector3i(0, 7, 10), Vector3i(0, 10, 11), Vector3i(1, 5, 9),
		Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6),
		Vector3i(7, 1, 8), Vector3i(3, 9, 4), Vector3i(3, 4, 2),
		Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10),
		Vector3i(8, 6, 7), Vector3i(9, 8, 1),
	]
	for _step in range(subdiv):
		var split := _subdivide(verts, faces)
		verts = split[0]
		faces = split[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for index in range(verts.size()):
		var dir: Vector3 = verts[index]
		var wobble := 1.0
		wobble += 0.18 * sin(dir.x * 3.7 + seed * 1.3)
		wobble += 0.15 * sin(dir.y * 4.3 + seed * 2.1)
		wobble += 0.13 * sin(dir.z * 3.1 + seed * 0.7)
		wobble *= rng.randf_range(0.9, 1.1)
		verts[index] = dir * (wobble * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces:
		var tri: Vector3i = face
		_add_tri(st, verts[tri.x], verts[tri.y], verts[tri.z])
	return st.commit()


static func _subdivide(verts: Array, faces: Array) -> Array:
	var cache := {}
	var out_faces: Array = []
	for face in faces:
		var tri: Vector3i = face
		var ab := _midpoint(verts, cache, tri.x, tri.y)
		var bc := _midpoint(verts, cache, tri.y, tri.z)
		var ca := _midpoint(verts, cache, tri.z, tri.x)
		out_faces.append(Vector3i(tri.x, ab, ca))
		out_faces.append(Vector3i(tri.y, bc, ab))
		out_faces.append(Vector3i(tri.z, ca, bc))
		out_faces.append(Vector3i(ab, bc, ca))
	return [verts, out_faces]


static func _midpoint(verts: Array, cache: Dictionary, a: int, b: int) -> int:
	var key := "%d_%d" % [mini(a, b), maxi(a, b)]
	if cache.has(key):
		return int(cache[key])
	var mid: Vector3 = ((verts[a] as Vector3) + (verts[b] as Vector3)).normalized()
	verts.append(mid)
	var index := verts.size() - 1
	cache[key] = index
	return index


static func _batch_block(batches: Dictionary, mesh_index: int, mat_index: int, pos: Vector3, size: Vector3, rot: Vector3) -> void:
	var key := "%d_%d" % [mesh_index, mat_index]
	if not batches.has(key):
		batches[key] = []
	var basis := Basis.from_euler(rot).scaled(size)
	(batches[key] as Array).append(Transform3D(basis, pos))


static func _flush_batches(root: Node3D, batches: Dictionary, meshes: Array, mats: Array) -> void:
	for key in batches.keys():
		var transforms: Array = batches[key]
		if transforms.is_empty():
			continue
		var parts := String(key).split("_")
		var mesh_index := int(parts[0])
		var mat_index := int(parts[1])
		var batch_mesh: ArrayMesh = (meshes[mesh_index] as ArrayMesh).duplicate()
		batch_mesh.surface_set_material(0, mats[mat_index])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = batch_mesh
		mm.instance_count = transforms.size()
		for index in range(transforms.size()):
			mm.set_instance_transform(index, transforms[index])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mmi)
	batches.clear()


static func _build_walls(root: Node3D, rng: RandomNumberGenerator, meshes: Array, mats: Array, batches: Dictionary) -> void:
	for side in [-1.0, 1.0]:
		# Cabeceiras (normal X) e laterais (normal Z).
		for end_wall in [true, false]:
			var along_limit := FLOOR_HZ if end_wall else FLOOR_HX
			var face_abs := (FLOOR_HX - WALL_T * 0.5) if end_wall else (FLOOR_HZ - WALL_T * 0.5)
			var length := along_limit * 2.0
			for course in range(4):
				var base_y := course * COURSE_H
				var stagger := COURSE_H if course % 2 == 1 else 0.0
				var along := -along_limit + 0.7 + stagger + rng.randf_range(-0.15, 0.15)
				while along < along_limit - 0.7:
					if rng.randf() < 0.03:
						along += rng.randf_range(0.3, 0.6)
						continue
					var width := rng.randf_range(0.7, 1.8)
					if along + width > along_limit - 0.6:
						width = along_limit - 0.6 - along
					if width < 0.4:
						break
					var height := rng.randf_range(0.5, 0.62)
					var depth := rng.randf_range(0.55, 0.8)
					var setback := rng.randf_range(0.025, 0.075) + (0.02 if course >= 2 else 0.0)
					var center_y := base_y + height * 0.5 + rng.randf_range(-0.012, 0.012)
					var mesh_index := rng.randi_range(0, 3)
					if rng.randf() < 0.16:
						mesh_index = rng.randi_range(4, 5)
					var mat_index := 5 if (course <= 1 and rng.randf() < 0.08) else rng.randi_range(0, 4)
					var along_center := along + width * 0.5
					if end_wall:
						_batch_block(
							batches, mesh_index, mat_index,
							Vector3(side * (face_abs + setback + depth * 0.5), center_y, along_center),
							Vector3(depth, height, width),
							Vector3(rng.randf_range(-0.03, 0.03), 0.0, rng.randf_range(-0.015, 0.015))
						)
					else:
						_batch_block(
							batches, mesh_index, mat_index,
							Vector3(along_center, center_y, side * (face_abs + setback + depth * 0.5)),
							Vector3(width, height, depth),
							Vector3(rng.randf_range(-0.015, 0.015), 0.0, rng.randf_range(-0.03, 0.03))
						)
					along += width + rng.randf_range(0.02, 0.05)
			# Capeamento: uma fiada mais clara fecha o topo.
			var cap_along := -along_limit + 0.55 + rng.randf_range(-0.1, 0.1)
			while cap_along < along_limit - 0.55:
				var cap_width := rng.randf_range(0.95, 1.9)
				if cap_along + cap_width > along_limit - 0.45:
					cap_width = along_limit - 0.45 - cap_along
				if cap_width < 0.45:
					break
				var cap_depth := rng.randf_range(0.7, 0.95)
				var cap_center := cap_along + cap_width * 0.5
				var cap_y := 2.2 + 0.175 + rng.randf_range(-0.03, 0.06)
				if end_wall:
					_batch_block(
						batches, rng.randi_range(0, 3), 4,
						Vector3(side * (face_abs + 0.03 + cap_depth * 0.5), cap_y, cap_center),
						Vector3(cap_depth, 0.35, cap_width),
						Vector3(rng.randf_range(-0.02, 0.02), 0.0, rng.randf_range(-0.01, 0.01))
					)
				else:
					_batch_block(
						batches, rng.randi_range(0, 3), 4,
						Vector3(cap_center, cap_y, side * (face_abs + 0.03 + cap_depth * 0.5)),
						Vector3(cap_width, 0.35, cap_depth),
						Vector3(rng.randf_range(-0.01, 0.01), 0.0, rng.randf_range(-0.02, 0.02))
					)
				cap_along += cap_width + rng.randf_range(0.03, 0.06)
			# Pedras soltas no topo quebram a linha reta do capeamento.
			for _index in range(3):
				var top_along := rng.randf_range(-along_limit + 2.0, along_limit - 2.0)
				var top_height := rng.randf_range(0.6, 1.1)
				var top_width := rng.randf_range(0.7, 1.3)
				var top_depth := rng.randf_range(0.6, 1.0)
				var top_y := 2.55 + top_height * 0.5 - 0.1
				if end_wall:
					_batch_block(
						batches, rng.randi_range(4, 5), rng.randi_range(0, 4),
						Vector3(side * (face_abs + 0.03 + top_depth * 0.5), top_y, top_along),
						Vector3(top_depth, top_height, top_width),
						Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.0, TAU), rng.randf_range(-0.15, 0.15))
					)
				else:
					_batch_block(
						batches, rng.randi_range(4, 5), rng.randi_range(0, 4),
						Vector3(top_along, top_y, side * (face_abs + 0.03 + top_depth * 0.5)),
						Vector3(top_width, top_height, top_depth),
						Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.0, TAU), rng.randf_range(-0.15, 0.15))
					)
			# Contrafortes verticais, flush com a face, quebram a parede em bays.
			var buttress_positions: Array = []
			if end_wall:
				buttress_positions = [-9.0, -4.6, 4.6, 9.0]
			else:
				var bx := -along_limit + 3.0
				while bx < along_limit - 3.0:
					buttress_positions.append(bx)
					bx += 7.0
			for buttress in buttress_positions:
				var u: float = buttress
				for course in range(4):
					var center_y := course * COURSE_H + COURSE_H * 0.5
					if end_wall:
						_batch_block(
							batches, rng.randi_range(0, 3), 0,
							Vector3(side * (face_abs + 0.02 + 0.4), center_y, u),
							Vector3(0.8, COURSE_H, 1.5),
							Vector3.ZERO
						)
					else:
						_batch_block(
							batches, rng.randi_range(0, 3), 0,
							Vector3(u, center_y, side * (face_abs + 0.02 + 0.4)),
							Vector3(1.5, COURSE_H, 0.8),
							Vector3.ZERO
						)
				if end_wall:
					_batch_block(
						batches, rng.randi_range(0, 3), 4,
						Vector3(side * (face_abs + 0.03 + 0.45), 2.375, u),
						Vector3(0.9, 0.35, 1.7),
						Vector3.ZERO
					)
				else:
					_batch_block(
						batches, rng.randi_range(0, 3), 4,
						Vector3(u, 2.375, side * (face_abs + 0.03 + 0.45)),
						Vector3(1.7, 0.35, 0.9),
						Vector3.ZERO
					)
		# Moldura da estatua: dois pilares altos no centro de cada cabeceira.
		for frame_z in [-2.35, 2.35]:
			for course in range(6):
				_batch_block(
					batches, rng.randi_range(0, 3), 0,
					Vector3(side * (FLOOR_HX - WALL_T * 0.5 + 0.02 + 0.5), course * COURSE_H + COURSE_H * 0.5, frame_z),
					Vector3(1.0, COURSE_H, 1.5),
					Vector3.ZERO
				)
			_batch_block(
				batches, rng.randi_range(0, 3), 4,
				Vector3(side * (FLOOR_HX - WALL_T * 0.5 + 0.03 + 0.55), 3.3 + 0.175, frame_z),
				Vector3(1.1, 0.35, 1.65),
				Vector3.ZERO
			)


static func _build_backing(root: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#111719")
	mat.roughness = 1.0
	for side in [-1.0, 1.0]:
		_add_box(root, Vector3(side * (FLOOR_HX + 0.65), 1.25, 0.0), Vector3(0.12, 2.5, FLOOR_HZ * 2.0), mat)
		_add_box(root, Vector3(0.0, 1.25, side * (FLOOR_HZ + 0.65)), Vector3(FLOOR_HX * 2.0, 2.5, 0.12), mat)


static func _build_contact_strips(root: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#0b1112")
	mat.roughness = 1.0
	for side in [-1.0, 1.0]:
		_add_box(root, Vector3(side * (FLOOR_HX - 0.4), 0.012, 0.0), Vector3(0.5, 0.012, FLOOR_HZ * 2.0), mat)
		_add_box(root, Vector3(0.0, 0.012, side * (FLOOR_HZ - 0.4)), Vector3(FLOOR_HX * 2.0, 0.012, 0.5), mat)


static func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)


static func _build_ridge(root: Node3D, rng: RandomNumberGenerator, meshes: Array, mats: Array) -> void:
	# Silhueta distante, atras das paredes; nao compete com os blocos da face.
	for side in [-1.0, 1.0]:
		var z := -FLOOR_HZ + 1.5
		while z < FLOOR_HZ - 1.5:
			if absf(z) < STATUE_GAP:
				z += 1.2
				continue
			var height := rng.randf_range(5.5, 8.5)
			var width := rng.randf_range(4.0, 7.0)
			var depth := rng.randf_range(3.0, 5.0)
			_add_rock(
				root, meshes[rng.randi_range(0, meshes.size() - 1)], mats[rng.randi_range(0, mats.size() - 1)],
				Vector3(side * (FLOOR_HX + 3.0 + rng.randf_range(0.0, 1.5)), height * 0.5 - 0.5, z),
				Vector3(depth, height, width),
				Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12)),
				true
			)
			z += width * rng.randf_range(0.7, 0.9)
	for side in [-1.0, 1.0]:
		var x := -FLOOR_HX + 2.0
		while x < FLOOR_HX - 2.0:
			var height := rng.randf_range(5.0, 7.5)
			var width := rng.randf_range(4.0, 6.5)
			var depth := rng.randf_range(3.0, 4.5)
			_add_rock(
				root, meshes[rng.randi_range(0, meshes.size() - 1)], mats[rng.randi_range(0, mats.size() - 1)],
				Vector3(x, height * 0.5 - 0.5, side * (FLOOR_HZ + 3.0 + rng.randf_range(0.0, 1.5))),
				Vector3(width, height, depth),
				Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12)),
				true
			)
			x += width * rng.randf_range(0.7, 0.9)


static func _build_corner_pylons(root: Node3D, rng: RandomNumberGenerator, meshes: Array, mats: Array, batches: Dictionary) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for course in range(6):
				_batch_block(
					batches, rng.randi_range(0, 3), 3,
					Vector3(sx * (FLOOR_HX + 0.6), course * COURSE_H + COURSE_H * 0.5, sz * (FLOOR_HZ + 0.6)),
					Vector3(1.4, COURSE_H, 1.4),
					Vector3(0.0, 0.0, 0.0)
				)
			_batch_block(
				batches, rng.randi_range(0, 3), 1,
				Vector3(sx * (FLOOR_HX + 0.6), 3.3 + 0.175, sz * (FLOOR_HZ + 0.6)),
				Vector3(1.6, 0.35, 1.6),
				Vector3.ZERO
			)


static func _add_rock(parent: Node3D, mesh: ArrayMesh, mat: Material, pos: Vector3, size: Vector3, rot: Vector3, shadows: bool) -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = mesh
	rock.material_override = mat
	rock.position = pos
	rock.scale = size
	rock.rotation = rot
	if not shadows:
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rock)


