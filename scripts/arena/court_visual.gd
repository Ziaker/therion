extends RefCounted
## Piso de pedra da quadra, sobre as superficies antigas.
##
## As lajes sao decorativas e ficam abaixo das linhas (y = 0.016 contra a base
## das linhas em 0.0175). A colisao, a altura do piso e as regras nao mudam.
## As cores antigas da quadra continuam no substrato e aparecem nas juntas.

const RockArena = preload("res://scripts/arena/rock_arena.gd")
const SupportTerritory = preload("res://scripts/support_territory.gd")
const ArenaThemes = preload("res://scripts/arena/arena_themes.gd")

const COURT_HX := SupportTerritory.COURT_HX
const COURT_HZ := SupportTerritory.COURT_HZ
const TILE := 1.0
const TILE_H := 0.008

const TEAL_TILES := [
	Color("#5b978b"), Color("#4e887d"), Color("#42786e"), Color("#6aa89a"),
]
const TERRA_TILES := [
	Color("#8a6a56"), Color("#7a5b49"), Color("#6a4f3f"), Color("#9a7a64"),
]
const MOSS_TILE := Color("#425039")
const CREAM := Color("#d9d4b8")
const DARK_STONE := Color("#182224")
const MOSS := Color("#3f4d36")
const SAND := Color("#6b5a44")


static func build(world: Node3D) -> void:
	var root := Node3D.new()
	root.name = "CourtVisual"
	world.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xC0A7_2026
	var mats := _materials()
	var tile_meshes: Array = [_tile_mesh(701), _tile_mesh(733), _tile_mesh(769)]
	var batches := {}
	_build_tiles(rng, tile_meshes, mats, batches)
	RockArena._flush_batches(root, batches, tile_meshes, mats)
	_build_border(root)
	_build_medallions(root)
	_build_debris(root, rng)


static func _materials() -> Array:
	var mats: Array = []
	var th := ArenaThemes.theme()
	for color in th.tiles_a:
		mats.append(_mat(color))
	for color in th.tiles_b:
		mats.append(_mat(color))
	mats.append(_mat(th.moss))
	return mats


static func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.metallic = 0.0
	return mat


static func _tile_mesh(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var inset := 0.01
	var bottom: Array = []
	var top: Array = []
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var jx := rng.randf_range(-0.008, 0.008)
		var jz := rng.randf_range(-0.008, 0.008)
		bottom.append(Vector3(corner.x * 0.5 + jx, -0.5, corner.y * 0.5 + jz))
		top.append(Vector3(corner.x * (0.5 - inset) + jx, 0.5, corner.y * (0.5 - inset) + jz))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	RockArena._add_tri(st, top[0], top[1], top[2])
	RockArena._add_tri(st, top[0], top[2], top[3])
	RockArena._add_tri(st, bottom[0], bottom[3], bottom[2])
	RockArena._add_tri(st, bottom[0], bottom[2], bottom[1])
	for index in range(4):
		var next := (index + 1) % 4
		RockArena._add_tri(st, bottom[index], bottom[next], top[next])
		RockArena._add_tri(st, bottom[index], top[next], top[index])
	return st.commit()


static func _build_tiles(rng: RandomNumberGenerator, meshes: Array, mats: Array, batches: Dictionary) -> void:
	var columns := int(COURT_HX * 2.0 / TILE)
	var rows := int(COURT_HZ * 2.0 / TILE)
	for i in range(columns):
		for j in range(rows):
			if rng.randf() < 0.015:
				continue
			var cx := -COURT_HX + (i + 0.5) * TILE
			var cz := -COURT_HZ + (j + 0.5) * TILE
			var team := 0 if cx > 0.0 else 1
			var mat_index := (0 if team == 0 else 4) + rng.randi_range(0, 3)
			if rng.randf() < 0.015:
				mat_index = 8
			var mesh_index := rng.randi_range(0, meshes.size() - 1)
			var width := TILE - rng.randf_range(0.03, 0.07)
			var depth := TILE - rng.randf_range(0.03, 0.07)
			var y := 0.012 + rng.randf_range(-0.0005, 0.0005)
			RockArena._batch_block(
				batches, mesh_index, mat_index,
				Vector3(cx, y, cz),
				Vector3(width, TILE_H, depth),
				Vector3(0.0, rng.randf_range(-0.01, 0.01), 0.0)
			)


static func _build_border(root: Node3D) -> void:
	var mat := _mat(ArenaThemes.theme().border)
	_add_box(root, Vector3(COURT_HX + 0.3, 0.014, 0.0), Vector3(0.6, 0.006, COURT_HZ * 2.0 + 0.6), mat)
	_add_box(root, Vector3(-COURT_HX - 0.3, 0.014, 0.0), Vector3(0.6, 0.006, COURT_HZ * 2.0 + 0.6), mat)
	_add_box(root, Vector3(0.0, 0.014, COURT_HZ + 0.3), Vector3(COURT_HX * 2.0 + 0.6, 0.006, 0.6), mat)
	_add_box(root, Vector3(0.0, 0.014, -COURT_HZ - 0.3), Vector3(COURT_HX * 2.0 + 0.6, 0.006, 0.6), mat)


static func _build_medallions(root: Node3D) -> void:
	var dark: Color = ArenaThemes.theme().border
	var cream: Color = ArenaThemes.theme().cream
	# Centro: aro de pedra clara, miolo escuro para a linha central continuar lendo.
	_disc(root, Vector3(0.0, 0.017, 0.0), 2.2, 0.002, dark)
	_disc(root, Vector3(0.0, 0.0185, 0.0), 2.0, 0.002, cream)
	_disc(root, Vector3(0.0, 0.020, 0.0), 1.75, 0.002, dark)
	_diamond(root, Vector3(0.0, 0.021, 0.0), 0.9, 0.001, cream)
	# Emblemas de cada metade: time + losango claro.
	for side in [-1.0, 1.0]:
		var center := Vector3(side * 9.0, 0.0, 0.0)
		var team_color: Color = ArenaThemes.theme().emblem_a if side > 0.0 else ArenaThemes.theme().emblem_b
		_disc(root, center + Vector3(0.0, 0.017, 0.0), 1.5, 0.002, dark)
		_disc(root, center + Vector3(0.0, 0.0185, 0.0), 1.2, 0.002, team_color)
		_diamond(root, center + Vector3(0.0, 0.020, 0.0), 0.85, 0.001, cream)


static func _build_debris(root: Node3D, rng: RandomNumberGenerator) -> void:
	for _index in range(18):
		var use_x := rng.randf() < 0.5
		var x := 0.0
		var z := 0.0
		if use_x:
			x = (1.0 if rng.randf() < 0.5 else -1.0) * (COURT_HX + 0.8 + rng.randf_range(0.0, 2.0))
			z = rng.randf_range(-COURT_HZ, COURT_HZ)
		else:
			x = rng.randf_range(-COURT_HX, COURT_HX)
			z = (1.0 if rng.randf() < 0.5 else -1.0) * (COURT_HZ + 0.8 + rng.randf_range(0.0, 2.0))
		_disc(root, Vector3(x, 0.014, z), rng.randf_range(0.15, 0.5), 0.003, MOSS)
	for _index in range(12):
		var corner_x := (1.0 if rng.randf() < 0.5 else -1.0) * (COURT_HX + rng.randf_range(0.9, 2.1))
		var corner_z := (1.0 if rng.randf() < 0.5 else -1.0) * (COURT_HZ + rng.randf_range(0.9, 2.1))
		_disc(root, Vector3(corner_x, 0.014, corner_z), rng.randf_range(0.3, 0.8), 0.003, SAND)
	var pebble_mesh := RockArena._rock_mesh(51, 1)
	var pebble_mat := _mat(Color("#384244"))
	for _index in range(16):
		var x := (1.0 if rng.randf() < 0.5 else -1.0) * (COURT_HX + rng.randf_range(0.3, 0.9))
		var z := rng.randf_range(-COURT_HZ, COURT_HZ)
		var size := rng.randf_range(0.08, 0.2)
		RockArena._add_rock(
			root, pebble_mesh, pebble_mat,
			Vector3(x, size * 0.4, z),
			Vector3(size, size * 0.7, size),
			Vector3(0.0, rng.randf_range(0.0, TAU), 0.0),
			false
		)


static func _add_box(root: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)


static func _disc(root: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 24
	cylinder.rings = 1
	mesh.mesh = cylinder
	mesh.material_override = _mat(color)
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)


static func _diamond(root: Node3D, pos: Vector3, size: float, height: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size, height, size)
	mesh.mesh = box
	mesh.material_override = _mat(color)
	mesh.position = pos
	mesh.rotation.y = PI * 0.25
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
