extends SceneTree

const DIR := "res://vfx/variations"
const SHD := "res://vfx/shaders/"
const SCR := "res://vfx/variations/scripts/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_build_gust()
	_build_vortex()
	_build_impact()
	_build_fog()
	_build_sprint()
	quit()

# ---------------------------------------------------------------- helpers

func _root(name: String, script_path: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.set_script(load(script_path))
	return n

func _add(root: Node3D, parent: Node, node: Node) -> Node:
	parent.add_child(node)
	node.owner = root
	return node

func _smat(shader_file: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHD + shader_file)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _quad(size: Vector2, mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	q.material = mat
	return q

func _plane(size: Vector2, mat: Material) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = size
	p.material = mat
	return p

func _mesh(root: Node3D, name: String, pos: Vector3, mesh: Mesh, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = name
	m.position = pos
	m.rotation_degrees = rot
	m.mesh = mesh
	_add(root, root, m)
	return m

func _grad_tex(colors: Array, offsets: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

func _curve_tex(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p in points:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t

func _noise_tex(freq: float) -> NoiseTexture2D:
	var f := FastNoiseLite.new()
	f.frequency = freq
	f.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = f
	return t

func _vol_mat(noise: NoiseTexture2D, tint: Color, scale: float) -> ShaderMaterial:
	return _smat("volume_puff.gdshader", {"noise_tex": noise, "tint": tint, "noise_scale": scale})

func _disc_mat(tint: Color) -> ShaderMaterial:
	return _smat("soft_disc.gdshader", {"tint": tint})

func _aabb(x: float, y: float, z: float, w: float, h: float, d: float) -> AABB:
	return AABB(Vector3(x, y, z), Vector3(w, h, d))

func _ppm(params: Dictionary) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	for k in params:
		m.set(k, params[k])
	return m

func _emit(root: Node3D, parent: Node, name: String, pos: Vector3, amount: int, lifetime: float, ppm: ParticleProcessMaterial, mesh: Mesh, aabb: AABB, preprocess: float = 0.0, one_shot: bool = false) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = name
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = preprocess
	p.one_shot = one_shot
	p.emitting = not one_shot
	p.process_material = ppm
	p.draw_pass_1 = mesh
	p.visibility_aabb = aabb
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	_add(root, parent, p)
	return p

func _stage(root: Node3D, fog_density: float) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.55, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_strength = 1.0
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.045, 0.065, 0.095)
	env.fog_density = fog_density

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(root, root, we)

	var floor_mat := _smat("stage_floor.gdshader", {
		"base_color": Color(0.028, 0.045, 0.062),
		"line_color": Color(0.085, 0.12, 0.15),
		"grid_scale": 22.0,
		"line_width": 0.012,
	})
	_mesh(root, "Floor", Vector3.ZERO, _plane(Vector2(60, 50), floor_mat))

	var back_mat := _smat("backdrop.gdshader", {
		"top_color": Color(0.012, 0.02, 0.03),
		"bottom_color": Color(0.05, 0.075, 0.1),
	})
	_mesh(root, "Backdrop", Vector3(0, 14, -24), _quad(Vector2(140, 60), back_mat))

func _camera(root: Node3D, pos: Vector3, rot: Vector3, fov: float) -> Camera3D:
	var c := Camera3D.new()
	c.name = "Camera3D"
	c.position = pos
	c.rotation_degrees = rot
	c.fov = fov
	c.near = 0.05
	c.far = 200.0
	c.current = true
	_add(root, root, c)
	return c

func _pole(root: Node3D, x: float, z: float) -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.36, 0.4)
	metal.metallic = 0.2
	metal.roughness = 0.5

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.045
	pole_mesh.bottom_radius = 0.05
	pole_mesh.height = 3.6
	pole_mesh.radial_segments = 12
	pole_mesh.material = metal
	_mesh(root, "FlagPole", Vector3(x, 1.8, z), pole_mesh)

	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.22
	base_mesh.bottom_radius = 0.24
	base_mesh.height = 0.08
	base_mesh.radial_segments = 24
	base_mesh.material = metal
	_mesh(root, "FlagPoleBase", Vector3(x, 0.04, z), base_mesh)

func _flag(root: Node3D, pole_x: float, z: float, strength: float) -> MeshInstance3D:
	var cloth := _smat("wind_cloth.gdshader", {
		"cloth_color": Color(0.87, 0.88, 0.85),
		"wind_strength": strength,
		"wind_speed": 2.4,
	})
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2.2, 1.1)
	mesh.subdivide_width = 36
	mesh.subdivide_depth = 12
	mesh.material = cloth
	return _mesh(root, "Flag", Vector3(pole_x + 1.1, 2.85, z), mesh, Vector3(90, 0, 0))

func _dust_ramp(max_a: float) -> GradientTexture1D:
	return _grad_tex(
		[Color(1, 1, 1, 0), Color(1, 1, 1, max_a), Color(1, 1, 1, max_a * 0.6), Color(1, 1, 1, 0)],
		[0.0, 0.12, 0.55, 0.85])

# ---------------------------------------------------------------- 1. gust

func _build_gust() -> void:
	var root := _root("GustFront", SCR + "gust_director.gd")
	_stage(root, 0.008)
	_camera(root, Vector3(7.5, 4.6, 14.2), Vector3(-5.0, 31, 0), 50.0)

	var gm := _smat("gust_lines.gdshader", {
		"color": Color(0.94, 0.97, 1.0, 0.55), "speed": 0.35, "seed": 0.13, "density": 1.0})
	var gm2 := _smat("gust_lines.gdshader", {
		"color": Color(0.9, 0.95, 1.0, 0.30), "speed": 0.25, "seed": 0.47, "density": 0.9})
	_mesh(root, "GustA", Vector3(-14, 4.3, -2.2), _quad(Vector2(18, 7), gm), Vector3(0, 24, 0))
	_mesh(root, "GustB", Vector3(-15, 4.6, -4.5), _quad(Vector2(20, 8), gm2), Vector3(0, 18, 0))

	var stream_mat := _smat("ground_stream.gdshader", {
		"color": Color(0.93, 0.9, 0.85, 0.22), "speed": 0.5, "density": 1.0})
	_mesh(root, "DustSheet", Vector3(0, 0.04, 1.5), _plane(Vector2(26, 10), stream_mat))

	_pole(root, -4.4, 1.8)
	_flag(root, -4.4, 1.8, 1.3)

	var noise := _noise_tex(0.02)
	var dust_mat := _vol_mat(noise, Color(0.95, 0.93, 0.90), 2.4)
	var dust_quad := _quad(Vector2(1, 1), dust_mat)
	var smoke_mat := _vol_mat(noise, Color(0.88, 0.92, 0.97), 1.5)
	var smoke_quad := _quad(Vector2(1, 1), smoke_mat)
	var grain_mat := _disc_mat(Color(0.95, 0.94, 0.90, 0.5))
	var grain_quad := _quad(Vector2(1, 1), grain_mat)

	var fine := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(1.4, 0.1, 2.6),
		"direction": Vector3(1, 0.1, 0),
		"spread": 10.0,
		"initial_velocity_min": 3.0,
		"initial_velocity_max": 5.0,
		"gravity": Vector3(0, 0.4, 0),
		"scale_min": 0.12,
		"scale_max": 0.28,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.09),
	})
	_emit(root, root, "DustFront", Vector3(-14, 0.3, 0.8), 380, 1.0, fine, dust_quad, _aabb(-32, -2, -8, 64, 10, 16), 0.8)

	var floor_fine := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(10, 0.12, 3),
		"direction": Vector3(1, 0.08, 0),
		"spread": 8.0,
		"initial_velocity_min": 2.0,
		"initial_velocity_max": 4.0,
		"gravity": Vector3(0, 0.3, 0),
		"scale_min": 0.10,
		"scale_max": 0.24,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.06),
	})
	_emit(root, root, "DustFloor", Vector3(0, 0.2, 1.0), 320, 1.4, floor_fine, dust_quad, _aabb(-12, -2, -6, 24, 8, 12), 1.2)

	var billow := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(1.2, 0.1, 2.4),
		"direction": Vector3(1, 0.15, 0),
		"spread": 10.0,
		"initial_velocity_min": 3.0,
		"initial_velocity_max": 4.2,
		"gravity": Vector3(0, 0.35, 0),
		"scale_min": 1.0,
		"scale_max": 2.0,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.05),
	})
	_emit(root, root, "DustBillows", Vector3(-14, 0.6, 0.8), 40, 1.4, billow, dust_quad, _aabb(-32, -2, -8, 64, 10, 16), 0.5)

	var smoke := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.4,
		"direction": Vector3(0.4, 1, 0),
		"spread": 18.0,
		"initial_velocity_min": 0.8,
		"initial_velocity_max": 1.2,
		"gravity": Vector3(1.4, 0.06, 0),
		"damping_min": 0.1,
		"damping_max": 0.3,
		"scale_min": 0.7,
		"scale_max": 1.15,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(0, 0, 0, 0), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0)],
			[0.0, 0.2, 0.6, 0.85]),
	})
	_emit(root, root, "Smoke", Vector3(4.2, 0.2, -0.4), 300, 4.0, smoke, smoke_quad, _aabb(-6, -2, -8, 24, 12, 14), 3.0)

	var wisp := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.3,
		"direction": Vector3(1, 0.2, 0),
		"spread": 10.0,
		"initial_velocity_min": 1.4,
		"initial_velocity_max": 2.0,
		"gravity": Vector3(0.8, 0.05, 0),
		"damping_min": 0.1,
		"damping_max": 0.2,
		"scale_min": 1.2,
		"scale_max": 2.0,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(0, 0, 0, 0), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.03), Color(1, 1, 1, 0)],
			[0.0, 0.25, 0.65, 0.85]),
	})
	_emit(root, root, "SmokeWisp", Vector3(3.2, 1.6, -1.8), 80, 3.0, wisp, smoke_quad, _aabb(-6, -2, -8, 24, 12, 14), 1.8)

	var grains := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(9, 2.5, 3),
		"direction": Vector3(1, 0, 0),
		"spread": 4.0,
		"initial_velocity_min": 6.0,
		"initial_velocity_max": 9.0,
		"gravity": Vector3(0, 0, 0),
		"scale_min": 0.02,
		"scale_max": 0.06,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)],
			[0.0, 0.1, 0.6, 0.9]),
	})
	_emit(root, root, "Grains", Vector3(-4, 3.8, -1.0), 180, 0.9, grains, grain_quad, _aabb(-20, -2, -8, 40, 10, 16), 0.4)

	_save(root, DIR + "/gust_front.tscn")

# ---------------------------------------------------------------- 2. vortex

func _build_vortex() -> void:
	var root := _root("DustVortex", SCR + "vortex_director.gd")
	_stage(root, 0.006)
	_camera(root, Vector3(3.0, 2.3, 8.0), Vector3(-4, 18, 0), 50.0)

	var vm := _smat("vortex_streams.gdshader", {
		"color": Color(0.95, 0.98, 1.0, 0.5), "spin": 2.6, "rise": 0.3, "seed": 0.13, "density": 1.0})
	var vm2 := _smat("vortex_streams.gdshader", {
		"color": Color(0.9, 0.95, 1.0, 0.35), "spin": 3.4, "rise": 0.22, "seed": 0.47, "density": 0.9})
	_mesh(root, "VortexA", Vector3(0, 3.9, 0), _quad(Vector2(6, 8), vm))
	_mesh(root, "VortexB", Vector3(0.2, 3.7, 0.3), _quad(Vector2(5, 6.5), vm2))

	var ground_mat := _smat("vortex_ground.gdshader", {
		"color": Color(0.93, 0.92, 0.88, 0.3), "spin": 2.4, "seed": 0.31, "density": 1.0})
	_mesh(root, "VortexGround", Vector3(0, 0.03, 0), _plane(Vector2(10, 10), ground_mat))

	var noise := _noise_tex(0.02)
	var dust_mat := _vol_mat(noise, Color(0.96, 0.93, 0.87), 2.2)
	var dust_quad := _quad(Vector2(1, 1), dust_mat)
	var smoke_mat := _vol_mat(noise, Color(0.88, 0.92, 0.97), 1.4)
	var smoke_quad := _quad(Vector2(1, 1), smoke_mat)

	var column := _ppm({
		"emission_shape": 6,
		"emission_ring_axis": Vector3(0, 1, 0),
		"emission_ring_radius": 0.5,
		"emission_ring_inner_radius": 0.1,
		"emission_ring_height": 0.15,
		"direction": Vector3(0, 1, 0),
		"spread": 18.0,
		"initial_velocity_min": 1.0,
		"initial_velocity_max": 1.8,
		"gravity": Vector3(0.05, 0.05, 0),
		"scale_min": 0.15,
		"scale_max": 0.35,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.10),
	})
	_emit(root, root, "DustColumn", Vector3(0, 0.15, 0), 200, 2.2, column, dust_quad, _aabb(-3, -1, -3, 6, 8, 6), 1.6)

	var puff := _ppm({
		"emission_shape": 6,
		"emission_ring_axis": Vector3(0, 1, 0),
		"emission_ring_radius": 0.8,
		"emission_ring_inner_radius": 0.2,
		"emission_ring_height": 0.3,
		"direction": Vector3(0, 1, 0),
		"spread": 25.0,
		"initial_velocity_min": 0.6,
		"initial_velocity_max": 1.1,
		"gravity": Vector3(0.05, 0.04, 0),
		"scale_min": 0.6,
		"scale_max": 1.1,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.05),
	})
	_emit(root, root, "DustPuffs", Vector3(0, 0.2, 0), 60, 2.8, puff, dust_quad, _aabb(-3, -1, -3, 6, 9, 6), 2.0)

	var wisp := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.3,
		"direction": Vector3(0.15, 1, 0),
		"spread": 15.0,
		"initial_velocity_min": 0.8,
		"initial_velocity_max": 1.2,
		"gravity": Vector3(0.05, 0.06, 0),
		"scale_min": 0.7,
		"scale_max": 1.1,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(0, 0, 0, 0), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0)],
			[0.0, 0.25, 0.65, 0.85]),
	})
	_emit(root, root, "SmokeWisp", Vector3(0, 0.8, 0), 60, 2.8, wisp, smoke_quad, _aabb(-3, -1, -3, 6, 9, 6), 1.5)

	# Rotating emitter rig: real tangential swirl.
	var rig := Node3D.new()
	rig.name = "SwirlRig"
	_add(root, root, rig)
	var base_ppm := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.12,
		"direction": Vector3(0, 0.1, 1),
		"spread": 10.0,
		"initial_velocity_min": 1.4,
		"initial_velocity_max": 2.2,
		"gravity": Vector3(0, 0.25, 0),
		"scale_min": 0.15,
		"scale_max": 0.35,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.12),
	})
	var arms := [
		{"pos": Vector3(1.0, 0.25, 0), "dir": Vector3(0, 0.1, 1)},
		{"pos": Vector3(0, 0.25, 1.0), "dir": Vector3(-1, 0.1, 0)},
		{"pos": Vector3(-1.0, 0.25, 0), "dir": Vector3(0, 0.1, -1)},
		{"pos": Vector3(0, 0.25, -1.0), "dir": Vector3(1, 0.1, 0)},
	]
	var i := 0
	for a in arms:
		var ppm := base_ppm.duplicate() as ParticleProcessMaterial
		ppm.direction = a["dir"]
		_emit(root, rig, "Swirl%d" % i, a["pos"], 70, 1.6, ppm, dust_quad, _aabb(-6, -2, -6, 12, 6, 12), 1.0)
		i += 1

	_save(root, DIR + "/dust_vortex.tscn")

# ---------------------------------------------------------------- 3. impact

func _build_impact() -> void:
	var root := _root("ImpactDust", SCR + "impact_director.gd")
	_stage(root, 0.01)
	_camera(root, Vector3(5.6, 0.95, 8.4), Vector3(-5, 34, 0), 60.0)

	var ring_a_mat := _smat("shock_ring.gdshader", {
		"color": Color(0.96, 0.95, 0.92, 0.6), "progress": 0.0, "seed": 0.13})
	var ring_b_mat := _smat("shock_ring.gdshader", {
		"color": Color(0.92, 0.90, 0.86, 0.3), "progress": 0.0, "seed": 0.61})
	var sheet_mat := _smat("shock_sheet.gdshader", {
		"color": Color(0.92, 0.89, 0.84, 0.22), "progress": 0.0, "seed": 0.27})

	_mesh(root, "RingA", Vector3(0, 0.025, 0), _plane(Vector2(10, 10), ring_a_mat))
	_mesh(root, "RingB", Vector3(0, 0.02, 0), _plane(Vector2(12, 12), ring_b_mat))
	_mesh(root, "Sheet", Vector3(0, 0.015, 0), _plane(Vector2(16, 16), sheet_mat))

	var noise := _noise_tex(0.02)
	var dust_mat := _vol_mat(noise, Color(0.96, 0.93, 0.87), 2.6)
	var dust_quad := _quad(Vector2(1, 1), dust_mat)
	var smoke_mat := _vol_mat(noise, Color(0.9, 0.93, 0.98), 1.4)
	var smoke_quad := _quad(Vector2(1, 1), smoke_mat)
	var speck_quad := _quad(Vector2(1, 1), _disc_mat(Color(0.97, 0.98, 1.0, 0.6)))

	var ambient := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(4, 0.1, 2.5),
		"direction": Vector3(1, 0.1, 0),
		"spread": 30.0,
		"initial_velocity_min": 0.15,
		"initial_velocity_max": 0.4,
		"gravity": Vector3(0, 0, 0),
		"scale_min": 0.4,
		"scale_max": 0.9,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.04),
	})
	_emit(root, root, "AmbientDust", Vector3(0, 0.15, 0), 50, 2.4, ambient, dust_quad, _aabb(-8, -2, -6, 16, 6, 12), 1.6)

	var blast_fine := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.3,
		"direction": Vector3(0, 1, 0),
		"spread": 85.0,
		"flatness": 0.8,
		"initial_velocity_min": 5.0,
		"initial_velocity_max": 9.0,
		"gravity": Vector3(0, 0.3, 0),
		"damping_min": 1.6,
		"damping_max": 2.4,
		"scale_min": 0.12,
		"scale_max": 0.30,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.08),
	})
	_emit(root, root, "BlastFine", Vector3(0, 0.2, 0), 520, 1.6, blast_fine, dust_quad, _aabb(-12, -2, -12, 24, 8, 24), 0.0, true)

	var blast_puffs := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.35,
		"direction": Vector3(0, 1, 0),
		"spread": 75.0,
		"flatness": 0.7,
		"initial_velocity_min": 3.0,
		"initial_velocity_max": 5.5,
		"gravity": Vector3(0, 0.4, 0),
		"damping_min": 1.4,
		"damping_max": 2.0,
		"scale_min": 0.7,
		"scale_max": 1.4,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.05),
	})
	_emit(root, root, "BlastPuffs", Vector3(0, 0.2, 0), 110, 2.2, blast_puffs, dust_quad, _aabb(-12, -2, -12, 24, 10, 24), 0.0, true)

	var kick := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.3,
		"direction": Vector3(0, 1, 0),
		"spread": 40.0,
		"initial_velocity_min": 1.4,
		"initial_velocity_max": 2.4,
		"gravity": Vector3(0, 0.25, 0),
		"damping_min": 0.2,
		"damping_max": 0.4,
		"scale_min": 0.8,
		"scale_max": 1.5,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(0, 0, 0, 0), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0)],
			[0.0, 0.2, 0.65, 0.9]),
	})
	_emit(root, root, "ImpactSmoke", Vector3(0, 0.2, 0), 120, 3.6, kick, smoke_quad, _aabb(-10, -1, -10, 20, 12, 20), 0.0, true)

	var specks := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.2,
		"direction": Vector3(0, 1, 0),
		"spread": 75.0,
		"initial_velocity_min": 7.0,
		"initial_velocity_max": 11.0,
		"gravity": Vector3(0, -5.0, 0),
		"damping_min": 0.4,
		"damping_max": 0.6,
		"scale_min": 0.02,
		"scale_max": 0.05,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)],
			[0.0, 0.1, 0.6, 0.9]),
	})
	_emit(root, root, "ImpactSpecks", Vector3(0, 0.3, 0), 200, 1.0, specks, speck_quad, _aabb(-14, -4, -14, 28, 12, 28), 0.0, true)

	_save(root, DIR + "/impact_dust.tscn")

# ---------------------------------------------------------------- 4. fog

func _build_fog() -> void:
	var root := _root("FogDrift", SCR + "fog_director.gd")
	_stage(root, 0.02)
	_camera(root, Vector3(5.4, 1.6, 10.8), Vector3(-2.5, 30, 0), 55.0)

	var noise := _noise_tex(0.015)
	var fog_mat := _vol_mat(noise, Color(0.80, 0.86, 0.94), 1.2)
	var fog_quad := _quad(Vector2(1, 1), fog_mat)
	var mote_quad := _quad(Vector2(1, 1), _disc_mat(Color(0.9, 0.94, 1.0, 0.4)))

	var far := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(18, 1.2, 6),
		"direction": Vector3(1, 0, 0),
		"spread": 3.0,
		"initial_velocity_min": 0.12,
		"initial_velocity_max": 0.28,
		"gravity": Vector3(0, 0, 0),
		"scale_min": 3.0,
		"scale_max": 5.5,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(1, 1, 1, 0), Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.018), Color(1, 1, 1, 0)],
			[0.0, 0.2, 0.7, 0.95]),
	})
	_emit(root, root, "FogFar", Vector3(0, 1.8, -6), 140, 14.0, far, fog_quad, _aabb(-20, -2, -12, 40, 10, 24), 6.0)

	var main := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(16, 1.0, 5),
		"direction": Vector3(1, 0, 0),
		"spread": 3.0,
		"initial_velocity_min": 0.22,
		"initial_velocity_max": 0.42,
		"gravity": Vector3(0, 0, 0),
		"scale_min": 2.5,
		"scale_max": 4.5,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(1, 1, 1, 0), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0)],
			[0.0, 0.2, 0.7, 0.95]),
	})
	_emit(root, root, "FogMain", Vector3(0, 1.1, -1.5), 180, 12.0, main, fog_quad, _aabb(-20, -2, -10, 40, 10, 20), 5.0)

	var low := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(16, 0.5, 4),
		"direction": Vector3(1, 0.02, 0),
		"spread": 3.0,
		"initial_velocity_min": 0.32,
		"initial_velocity_max": 0.55,
		"gravity": Vector3(0, 0, 0),
		"scale_min": 1.8,
		"scale_max": 3.2,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(1, 1, 1, 0), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0)],
			[0.0, 0.2, 0.7, 0.95]),
	})
	_emit(root, root, "FogLow", Vector3(0, 0.6, 1.0), 120, 10.0, low, fog_quad, _aabb(-20, -2, -8, 40, 8, 16), 4.0)

	var lanes_mat := _smat("fog_lanes.gdshader", {
		"color": Color(0.88, 0.93, 1.0, 0.16), "speed": 1.0, "seed": 0.2, "density": 0.35})
	_mesh(root, "Lanes", Vector3(0, 2.6, -1.0), _quad(Vector2(24, 5), lanes_mat))

	var motes := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(12, 1.6, 7),
		"direction": Vector3(1, 0.02, 0),
		"spread": 4.0,
		"initial_velocity_min": 0.25,
		"initial_velocity_max": 0.5,
		"gravity": Vector3(0, 0, 0),
		"scale_min": 0.02,
		"scale_max": 0.05,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)],
			[0.0, 0.2, 0.75, 0.95]),
	})
	_emit(root, root, "Motes", Vector3(0, 1.6, 0.5), 160, 6.0, motes, mote_quad, _aabb(-14, -2, -10, 28, 8, 20), 3.0)

	# Foreground post for parallax against the drifting bank.
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.06, 0.07, 0.09)
	post_mat.roughness = 0.9
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.06
	post_mesh.bottom_radius = 0.07
	post_mesh.height = 3.0
	post_mesh.radial_segments = 10
	post_mesh.material = post_mat
	_mesh(root, "ForePost", Vector3(-4.2, 1.5, 3.2), post_mesh)

	_save(root, DIR + "/fog_drift.tscn")

# ---------------------------------------------------------------- 5. sprint ramps

func _build_sprint() -> void:
	var root := _root("SprintRamps", SCR + "sprint_director.gd")
	_stage(root, 0.008)
	_camera(root, Vector3(0, 3.2, 12.5), Vector3(-4, 0, 0), 55.0)

	var wedge_mat := _smat("sprint_wedge.gdshader", {})
	var ramp_defs := [
		{"name": "Ramp0", "pos": Vector3(-8.5, 0.02, 3.2), "size": Vector2(7.0, 4.5), "yaw": 38.0},
		{"name": "Ramp1", "pos": Vector3(-4.5, 0.02, -0.5), "size": Vector2(5.8, 3.8), "yaw": 38.0},
		{"name": "Ramp2", "pos": Vector3(-0.5, 0.02, -4.2), "size": Vector2(5.0, 3.2), "yaw": 38.0},
	]
	for d in ramp_defs:
		var ramp_mesh := PlaneMesh.new()
		ramp_mesh.size = d["size"]
		ramp_mesh.material = wedge_mat
		var ramp_node := _mesh(root, d["name"], d["pos"], ramp_mesh, Vector3(0, d["yaw"], 0))
		ramp_node.set_instance_shader_parameter("tint", Color(1, 1, 1, 0))

	var lane_mat := _smat("sprint_lane.gdshader", {
		"color": Color(0.90, 0.93, 1.0, 0.06), "speed": 0.4, "density": 1.0})
	_mesh(root, "Lane", Vector3(-4.0, 0.015, -0.5), _plane(Vector2(24, 9), lane_mat), Vector3(0, 38, 0))

	var lines_mat := _smat("sprint_lines.gdshader", {
		"color": Color(0.9, 0.95, 1.0, 0.32), "speed": 0.6, "slope": 0.55, "seed": 0.2, "density": 1.0})
	_mesh(root, "SpeedLines", Vector3(0, 6.0, -8.0), _quad(Vector2(30, 14), lines_mat))

	var wedges := Node3D.new()
	wedges.name = "Wedges"
	_add(root, root, wedges)

	var noise := _noise_tex(0.02)
	var dust_quad := _quad(Vector2(1, 1), _vol_mat(noise, Color(0.95, 0.94, 0.92), 2.8))
	var grain_quad := _quad(Vector2(1, 1), _disc_mat(Color(0.96, 0.97, 1.0, 0.5)))

	var dust := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.25,
		"direction": Vector3(0.8, 0.3, -0.55),
		"spread": 18.0,
		"initial_velocity_min": 2.0,
		"initial_velocity_max": 3.8,
		"gravity": Vector3(0, -0.3, 0),
		"damping_min": 1.2,
		"damping_max": 2.0,
		"scale_min": 0.12,
		"scale_max": 0.30,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _dust_ramp(0.14),
	})
	_emit(root, root, "DustKick", Vector3(-6.5, 0.15, 2.2), 280, 1.0, dust, dust_quad, _aabb(-14, -2, -8, 28, 10, 16), 0.0, true)

	var grains := _ppm({
		"emission_shape": 1,
		"emission_sphere_radius": 0.2,
		"direction": Vector3(0.8, 0.3, -0.55),
		"spread": 25.0,
		"initial_velocity_min": 4.0,
		"initial_velocity_max": 7.0,
		"gravity": Vector3(0, -2.5, 0),
		"damping_min": 0.4,
		"damping_max": 0.6,
		"scale_min": 0.02,
		"scale_max": 0.05,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(1, 1, 1, 0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)],
			[0.0, 0.1, 0.6, 0.9]),
	})
	_emit(root, root, "GrainKick", Vector3(-6.5, 0.15, 2.2), 140, 0.9, grains, grain_quad, _aabb(-14, -2, -8, 28, 10, 16), 0.0, true)

	var motes := _ppm({
		"emission_shape": 3,
		"emission_box_extents": Vector3(9, 1.0, 6),
		"direction": Vector3(0.4, 0.02, 0),
		"spread": 8.0,
		"initial_velocity_min": 0.08,
		"initial_velocity_max": 0.25,
		"gravity": Vector3(0, 0, 0),
		"scale_min": 0.015,
		"scale_max": 0.04,
		"angle_min": -180.0,
		"angle_max": 180.0,
		"color_ramp": _grad_tex(
			[Color(1, 1, 1, 0), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)],
			[0.0, 0.2, 0.75, 0.95]),
	})
	_emit(root, root, "Motes", Vector3(0, 1.1, 0.5), 90, 6.0, motes, grain_quad, _aabb(-12, -2, -8, 24, 8, 16), 3.0)

	_save(root, DIR + "/sprint_ramps.tscn")

# ---------------------------------------------------------------- save

func _save(root: Node3D, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("pack failed for %s: %s" % [path, err])
		return
	err = ResourceSaver.save(packed, path)
	if err != OK:
		push_error("save failed for %s: %s" % [path, err])
	else:
		print("[variations] saved ", path)
