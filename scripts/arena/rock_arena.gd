extends RefCounted
## Pedras procedurais da arena.
##
## A quadra, as colisoes e o territorio de suporte nao mudam: cada pedra e uma
## placa fina na face interna da muralha, um bloco atras da muralha (fora da
## colisao) ou uma pedra pequena no canto morto, alem do alcance dos suportes.
## Nenhuma pedra adiciona colisao.

const FLOOR_HX := 22.0
const FLOOR_HZ := 13.0
const WALL_H := 2.4
const WALL_T := 0.5
## Vao livre atras de cada muralha de fundo para as estatuas.
const STATUE_GAP := 3.8

const ICO_VERTS := [
	Vector3(-1.0, 1.618034, 0.0), Vector3(1.0, 1.618034, 0.0),
	Vector3(-1.0, -1.618034, 0.0), Vector3(1.0, -1.618034, 0.0),
	Vector3(0.0, -1.0, 1.618034), Vector3(0.0, 1.0, 1.618034),
	Vector3(0.0, -1.0, -1.618034), Vector3(0.0, 1.0, -1.618034),
	Vector3(1.618034, 0.0, -1.0), Vector3(1.618034, 0.0, 1.0),
	Vector3(-1.618034, 0.0, -1.0), Vector3(-1.618034, 0.0, 1.0),
]

const ICO_FACES := [
	Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7),
	Vector3i(0, 7, 10), Vector3i(0, 10, 11), Vector3i(1, 5, 9),
	Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6),
	Vector3i(7, 1, 8), Vector3i(3, 9, 4), Vector3i(3, 4, 2),
	Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
	Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10),
	Vector3i(8, 6, 7), Vector3i(9, 8, 1),
]

const ROCK_COLORS := [
	Color("#2f3a3e"), Color("#3d4846"), Color("#4a3f38"),
	Color("#55605b"), Color("#3a4a4a"), Color("#4e3b34"),
	Color("#66716b"), Color("#75655a"),
]


static func build(world: Node3D) -> void:
	var root := Node3D.new()
	root.name = "RockArena"
	world.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EED2026
	var mats := _materials()
	var small: Array = [_rock_mesh(11, 0), _rock_mesh(23, 0), _rock_mesh(37, 0)]
	var large: Array = [
		_rock_mesh(51, 1), _rock_mesh(67, 1),
		_rock_mesh(83, 1), _rock_mesh(97, 1),
	]
	_build_inner_plates(root, rng, small, mats)
	_build_ridges(root, rng, large, mats)
	_build_corners(root, rng, large, mats)
	_build_ground_stones(root, rng, small, mats)


static func _materials() -> Array:
	var mats: Array = []
	for color in ROCK_COLORS:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 1.0
		mat.metallic = 0.0
		mats.append(mat)
	return mats


static func _rock_mesh(seed: int, subdiv: int) -> ArrayMesh:
	var verts: Array = []
	for point in ICO_VERTS:
		verts.append((point as Vector3).normalized())
	var faces: Array = ICO_FACES.duplicate()
	for _step in range(subdiv):
		var split := _subdivide(verts, faces)
		verts = split[0]
		faces = split[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for index in range(verts.size()):
		var dir: Vector3 = verts[index]
		var wobble := 1.0
		wobble += 0.16 * sin(dir.x * 3.7 + seed * 1.3)
		wobble += 0.14 * sin(dir.y * 4.3 + seed * 2.1)
		wobble += 0.12 * sin(dir.z * 3.1 + seed * 0.7)
		wobble *= rng.randf_range(0.92, 1.08)
		verts[index] = dir * (wobble * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces:
		var tri: Vector3i = face
		var a: Vector3 = verts[tri.x]
		var b: Vector3 = verts[tri.y]
		var c: Vector3 = verts[tri.z]
		var centroid := (a + b + c) / 3.0
		var normal := (b - a).cross(c - a).normalized()
		if normal.dot(centroid) < 0.0:
			var swap := b
			b = c
			c = swap
			normal = -normal
		st.set_normal(normal)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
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


static func _build_inner_plates(root: Node3D, rng: RandomNumberGenerator, meshes: Array, mats: Array) -> void:
	for side in [-1.0, 1.0]:
		# Cabeceiras: face interna em x = +-21.75.
		for row in range(2):
			var z := -FLOOR_HZ + 0.7
			while z < FLOOR_HZ - 0.7:
				var width := rng.randf_range(0.9, 1.7)
				var height := rng.randf_range(0.55, 1.1)
				var depth := rng.randf_range(0.12, 0.18)
				var y := 0.55 + row * 1.0 + rng.randf_range(-0.12, 0.18)
				_add_rock(
					root,
					meshes[rng.randi_range(0, meshes.size() - 1)],
					mats[rng.randi_range(0, mats.size() - 1)],
					Vector3(side * (FLOOR_HX - WALL_T * 0.5), y, z),
					Vector3(depth, height, width),
					Vector3(rng.randf_range(-0.3, 0.3), 0.0, 0.0),
					false
				)
				z += width * rng.randf_range(0.55, 0.78)
		# Laterais: face interna em z = +-12.75.
		for row in range(2):
			var x := -FLOOR_HX + 0.7
			while x < FLOOR_HX - 0.7:
				var width := rng.randf_range(0.9, 1.8)
				var height := rng.randf_range(0.55, 1.15)
				var depth := rng.randf_range(0.12, 0.18)
				var y := 0.55 + row * 1.0 + rng.randf_range(-0.12, 0.18)
				_add_rock(
					root,
					meshes[rng.randi_range(0, meshes.size() - 1)],
					mats[rng.randi_range(0, mats.size() - 1)],
					Vector3(x, y, side * (FLOOR_HZ - WALL_T * 0.5)),
					Vector3(width, height, depth),
					Vector3(0.0, 0.0, rng.randf_range(-0.3, 0.3)),
					false
				)
				x += width * rng.randf_range(0.55, 0.78)


static func _build_ridges(root: Node3D, rng: RandomNumberGenerator, meshes: Array, mats: Array) -> void:
	# Blocos atras das cabeceiras, deixando o vao das estatuas no centro.
	for side in [-1.0, 1.0]:
		var z := -FLOOR_HZ + 1.2
		while z < FLOOR_HZ - 1.2:
			if absf(z) < STATUE_GAP:
				z += 1.0
				continue
			var height := rng.randf_range(2.8, 4.6)
			var width := rng.randf_range(1.6, 3.2)
			var depth := rng.randf_range(1.2, 2.4)
			_add_rock(
				root,
				meshes[rng.randi_range(0, meshes.size() - 1)],
				mats[rng.randi_range(0, mats.size() - 1)],
				Vector3(side * (FLOOR_HX + 0.8 + rng.randf_range(0.0, 0.9)), height * 0.5 - 0.15, z),
				Vector3(depth, height, width),
				Vector3(rng.randf_range(-0.18, 0.18), rng.randf_range(0.0, TAU), rng.randf_range(-0.18, 0.18)),
				true
			)
			z += width * rng.randf_range(0.55, 0.8)
	# Blocos atras das laterais.
	for side in [-1.0, 1.0]:
		var x := -FLOOR_HX + 1.2
		while x < FLOOR_HX - 1.2:
			var height := rng.randf_range(2.6, 4.0)
			var width := rng.randf_range(1.4, 2.8)
			var depth := rng.randf_range(1.2, 2.2)
			_add_rock(
				root,
				meshes[rng.randi_range(0, meshes.size() - 1)],
				mats[rng.randi_range(0, mats.size() - 1)],
				Vector3(x, height * 0.5 - 0.15, side * (FLOOR_HZ + 0.8 + rng.randf_range(0.0, 0.8))),
				Vector3(width, height, depth),
				Vector3(rng.randf_range(-0.18, 0.18), rng.randf_range(0.0, TAU), rng.randf_range(-0.18, 0.18)),
				true
			)
			x += width * rng.randf_range(0.55, 0.8)


static func _build_corners(root: Node3D, rng: RandomNumberGenerator, meshes: Array, mats: Array) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for _index in range(2):
				var height := rng.randf_range(4.0, 6.0)
				var width := rng.randf_range(3.2, 4.8)
				var depth := rng.randf_range(3.0, 4.6)
				_add_rock(
					root,
					meshes[rng.randi_range(0, meshes.size() - 1)],
					mats[rng.randi_range(0, mats.size() - 1)],
					Vector3(
						sx * (FLOOR_HX + 1.1 + rng.randf_range(0.0, 0.7)),
						height * 0.5 - 0.2,
						sz * (FLOOR_HZ + 1.1 + rng.randf_range(0.0, 0.7))
					),
					Vector3(depth, height, width),
					Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.0, TAU), rng.randf_range(-0.15, 0.15)),
					true
				)


static func _build_ground_stones(root: Node3D, rng: RandomNumberGenerator, meshes: Array, mats: Array) -> void:
	# Cantos mortos entre o limite dos suportes e a muralha.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for _index in range(3):
				var size := rng.randf_range(0.35, 0.8)
				_add_rock(
					root,
					meshes[rng.randi_range(0, meshes.size() - 1)],
					mats[rng.randi_range(0, mats.size() - 1)],
					Vector3(
						sx * (FLOOR_HX - 0.9 - rng.randf_range(0.0, 0.5)),
						size * 0.35,
						sz * (FLOOR_HZ - 0.9 - rng.randf_range(0.0, 0.5))
					),
					Vector3(size, size * 0.7, size),
					Vector3(0.0, rng.randf_range(0.0, TAU), 0.0),
					false
				)
	# Pedras soltas na base das muralhas, fora do alcance dos suportes.
	for side in [-1.0, 1.0]:
		for along in [-8.0, -4.0, 4.0, 8.0]:
			var size := rng.randf_range(0.45, 0.95)
			_add_rock(
				root,
				meshes[rng.randi_range(0, meshes.size() - 1)],
				mats[rng.randi_range(0, mats.size() - 1)],
				Vector3(side * (FLOOR_HX - 0.55), size * 0.35, along + rng.randf_range(-0.4, 0.4)),
				Vector3(size, size * 0.7, size),
				Vector3(0.0, rng.randf_range(0.0, TAU), 0.0),
				false
			)
		for along in [-14.0, -8.0, 8.0, 14.0]:
			var size := rng.randf_range(0.4, 0.85)
			_add_rock(
				root,
				meshes[rng.randi_range(0, meshes.size() - 1)],
				mats[rng.randi_range(0, mats.size() - 1)],
				Vector3(along + rng.randf_range(-0.4, 0.4), size * 0.35, side * (FLOOR_HZ - 0.55)),
				Vector3(size, size * 0.7, size),
				Vector3(0.0, rng.randf_range(0.0, TAU), 0.0),
				false
			)
