class_name WorldBuilder
extends RefCounted

## Constroi a arena 3D (iluminacao, piso, linhas, paredes, guardioes, rochas e piso visual).
## Extraido de main.gd mantendo geometria, colisao e visual identicos.

const SupportTerritory = preload("res://scripts/support_territory.gd")
const ArenaThemesScript = preload("res://scripts/arena/arena_themes.gd")
const RockArena = preload("res://scripts/arena/rock_arena.gd")
const CourtVisual = preload("res://scripts/arena/court_visual.gd")


static func _flat(color: Color) -> StandardMaterial3D:
	return MeshUtils.mat(color, {"unshaded": true})


static func _box_mesh(size: Vector3, pos: Vector3, color: Color, parent: Node, shadows: bool = false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	m.material_override = _flat(color)
	m.position = pos
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


static func _surface(size: Vector3, pos: Vector3, color: Color, parent: Node, roughness: float = 0.78) -> MeshInstance3D:
	var mesh := _box_mesh(size, pos, color, parent, true)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mesh.material_override = mat
	return mesh


static func build(host: Node3D, dims: Dictionary, guardian_scene: PackedScene) -> Node3D:
	var floor_hx := float(dims.floor_hx)
	var floor_hz := float(dims.floor_hz)
	var court_hx := float(dims.court_hx)
	var court_hz := float(dims.court_hz)
	var outer_x := float(dims.outer_x)
	var outer_z := float(dims.outer_z)
	var teal_light: Color = dims.teal_light
	var terra_light: Color = dims.terra_light

	var th: Dictionary = ArenaThemesScript.theme()
	var world := Node3D.new()
	world.name = "CourtArena"
	host.add_child(world)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = th.bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = th.ambient
	env.ambient_light_energy = float(th.ambient_energy)
	env_node.environment = env
	world.add_child(env_node)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
	key.light_color = th.key
	key.light_energy = float(th.key_energy)
	key.shadow_enabled = true
	world.add_child(key)

	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(floor_hx * 2.0, 0.4, floor_hz * 2.0)
	col.shape = fshape
	col.position.y = -0.2
	floor_body.add_child(col)
	world.add_child(floor_body)

	_surface(Vector3(floor_hx * 2.0, 0.4, floor_hz * 2.0), Vector3(0, -0.2, 0), th.floor, world)

	var lane_depth := outer_z + 0.7 - court_hz + 0.35
	var rear_depth := outer_x + 0.7 - court_hx + 0.35
	for team in range(2):
		var side := SupportTerritory.side(team)
		var color: Color = th.lane_a if team == 0 else th.lane_b
		var accent := teal_light if team == 0 else terra_light
		for z_sign in [-1.0, 1.0]:
			_surface(Vector3(court_hx, 0.02, lane_depth), Vector3(side * court_hx * 0.5, 0.001, z_sign * (court_hz + lane_depth * 0.5)), color, world)
			_box_mesh(Vector3(court_hx, 0.012, 0.09), Vector3(side * court_hx * 0.5, 0.025, z_sign * (court_hz + lane_depth)), accent, world)
		_surface(Vector3(rear_depth, 0.02, (court_hz + lane_depth) * 2.0), Vector3(side * (court_hx + rear_depth * 0.5), 0.001, 0), color, world)
		_box_mesh(Vector3(0.09, 0.012, (court_hz + lane_depth) * 2.0), Vector3(side * (court_hx + rear_depth), 0.025, 0), accent, world)
		for index in range(3):
			var mark := SupportTerritory.spawn(team, index)
			for offset in [-0.55, 0.55]:
				_box_mesh(Vector3(1.1, 0.012, 0.07), Vector3(mark.x, 0.025, mark.z + offset), accent, world)
				_box_mesh(Vector3(0.07, 0.012, 1.1), Vector3(mark.x + offset, 0.025, mark.z), accent, world)

	var line_color: Color = th.line
	_box_mesh(Vector3(court_hx * 2.0, 0.015, 0.08), Vector3(0, 0.030, court_hz), line_color, world)
	_box_mesh(Vector3(court_hx * 2.0, 0.015, 0.08), Vector3(0, 0.030, -court_hz), line_color, world)
	_box_mesh(Vector3(0.08, 0.015, court_hz * 2.0), Vector3(court_hx, 0.030, 0), line_color, world)
	_box_mesh(Vector3(0.08, 0.015, court_hz * 2.0), Vector3(-court_hx, 0.030, 0), line_color, world)
	_box_mesh(Vector3(0.08, 0.015, court_hz * 2.0), Vector3(0, 0.030, 0), line_color, world)
	for zz in [-2.4, 2.4]:
		_box_mesh(Vector3(4.8, 0.015, 0.07), Vector3(0, 0.030, zz), line_color, world)
	for xx in [-2.4, 2.4]:
		_box_mesh(Vector3(0.07, 0.015, 4.8), Vector3(xx, 0.030, 0), line_color, world)

	var wall_defs := [
		[Vector3(floor_hx * 2.0, 2.4, 0.5), Vector3(0, 0.7, floor_hz)],
		[Vector3(floor_hx * 2.0, 2.4, 0.5), Vector3(0, 0.7, -floor_hz)],
		[Vector3(0.5, 2.4, floor_hz * 2.0), Vector3(floor_hx, 0.7, 0)],
		[Vector3(0.5, 2.4, floor_hz * 2.0), Vector3(-floor_hx, 0.7, 0)],
	]
	for wd in wall_defs:
		var wsize: Vector3 = wd[0]
		var wpos: Vector3 = wd[1]
		wpos.y = wsize.y * 0.5
		var wb := StaticBody3D.new()
		wb.collision_layer = 1
		wb.collision_mask = 0
		var wc := CollisionShape3D.new()
		var ws := BoxShape3D.new()
		ws.size = wsize
		wc.shape = ws
		wc.position = wpos
		wb.add_child(wc)
		world.add_child(wb)

	_build_arena_guardians(world, floor_hx, guardian_scene)
	RockArena.build(world)
	CourtVisual.build(world)
	return world


static func _build_arena_guardians(world: Node3D, floor_hx: float, guardian_scene: PackedScene) -> void:
	var guardians := Node3D.new()
	guardians.name = "ArenaGuardians"
	world.add_child(guardians)
	for team in range(2):
		var side := 1.0 if team == 0 else -1.0
		var stone := Color("#63b8aa") if team == 0 else Color("#d4947c")
		var center_x := side * (floor_hx + 2.3)
		_surface(Vector3(4.4, 1.1, 3.0), Vector3(center_x, 0.55, 0.0), Color("#2f3a3e"), guardians, 0.94)
		var statue: Node3D = guardian_scene.instantiate()
		statue.name = "Guardian_%d" % team
		statue.position = Vector3(center_x, 1.1, 0.0)
		statue.rotation.y = PI if team == 0 else 0.0
		statue.scale = Vector3.ONE * 5.5
		var stone_mat := StandardMaterial3D.new()
		stone_mat.albedo_color = stone
		stone_mat.roughness = 0.92
		stone_mat.metallic = 0.0
		stone_mat.emission_enabled = true
		stone_mat.emission = stone * 0.34
		for mesh in statue.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = stone_mat
		guardians.add_child(statue)
