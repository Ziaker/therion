extends Node3D

## Efeitos de impacto one-shot da bola: anéis, poeira, grãos, smear e pop de captura.
## Vive no espaço de mundo (top_level) e limpa todos os filhos ao ser solicitado.

const RING_SHADER: Shader = preload("res://shaders/ball_shock_ring.gdshader")
const DOT_SHADER: Shader = preload("res://shaders/ball_soft_dot.gdshader")
const SMEAR_SHADER: Shader = preload("res://shaders/ball_smear.gdshader")
const SKY_FX = preload("res://scripts/fx/sky_counter_fx.gd")
const FXC = preload("res://scripts/fx/ball_fx_config.gd")
const MARK_SHADER: Shader = preload("res://shaders/blob_shadow.gdshader")

## Cores de anel por categoria (item 8).
const RING_TINT_DEFAULT := Color(1.0, 0.985, 0.95)

const RING_FLOOR := 0
const RING_CAMERA := 1
const RING_NORMAL := 2

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY

# ------------------------------------------------------------
# reações
# ------------------------------------------------------------
func bounce_floor(pos: Vector3, _normal: Vector3, speed: float) -> void:
	if speed >= 5.0:
		_spawn_ring(pos, Vector3.UP, speed, RING_FLOOR, 0.34, 1.0, _tint(FXC.c("ring_floor")))
	if speed >= 3.0 and FXC.enabled(7):
		_spawn_floor_mark(pos, speed)
	if speed >= 2.0:
		_spawn_dust(pos, Vector3.UP, speed)
	if speed >= 10.0:
		_spawn_grains(pos, Vector3.UP, speed)


## Quique autorizado do SKY COUNTER: coroa 3D + pressão + dust_puff real.
## Chamado no contato real do piso, sem o descarte de 5 m da câmera.
func sky_bounce(pos: Vector3, _normal: Vector3, _speed: float, exit_dir: Vector3, session: int = 0) -> void:
	SKY_FX.bounce_crown(get_parent(), pos, exit_dir, session)

func bounce_wall(pos: Vector3, normal: Vector3, speed: float) -> void:
	if speed >= 6.0:
		_spawn_ring(pos, normal, speed, RING_NORMAL, 0.32, 0.9, _tint(FXC.c("ring_wall")))
	if speed >= 9.0:
		_spawn_grains(pos, normal, speed)

func ricochet(pos: Vector3, incoming_vel: Vector3, speed: float) -> void:
	var dir := Vector3.UP
	if incoming_vel.length_squared() > 0.0001:
		dir = incoming_vel.normalized()
	if speed >= 2.5:
		_spawn_ring(pos, dir, speed, RING_CAMERA, 0.30, 0.95, _tint(FXC.c("ring_hit")))
	if speed >= 3.0:
		_spawn_smear(pos, dir, speed)
	if speed >= 7.0:
		_spawn_grains(pos, dir, speed)

func drop(pos: Vector3) -> void:
	_spawn_dust(pos, Vector3.UP, 2.0)

func capture_pop(pos: Vector3) -> void:
	_spawn_ring(pos, Vector3.UP, 8.0, RING_CAMERA, 0.24, 0.9, _tint(FXC.c("ring_catch")))
	_spawn_flash(pos)

func clear_all() -> void:
	_pools.clear()
	_mesh_pools.clear()
	for child in get_children():
		if not is_instance_valid(child):
			continue
		if child is Node3D:
			(child as Node3D).visible = false
		if child is GPUParticles3D:
			(child as GPUParticles3D).emitting = false
		child.queue_free()

# ------------------------------------------------------------
# anel
# ------------------------------------------------------------
func _tint(c: Color) -> Color:
	return c if FXC.enabled(8) else RING_TINT_DEFAULT

var _mesh_pools: Dictionary = {}  # kind(String) -> Array[MeshInstance3D]
var _shared_quad: QuadMesh
var _shared_smear_quad: QuadMesh
var _shared_plane: PlaneMesh


func _quad_1x1() -> QuadMesh:
	if _shared_quad == null:
		_shared_quad = QuadMesh.new()
		_shared_quad.size = Vector2(1.0, 1.0)
	return _shared_quad


func _smear_quad() -> QuadMesh:
	if _shared_smear_quad == null:
		_shared_smear_quad = QuadMesh.new()
		_shared_smear_quad.size = Vector2(0.10, 1.0)
	return _shared_smear_quad


func _plane_1x1() -> PlaneMesh:
	if _shared_plane == null:
		_shared_plane = PlaneMesh.new()
		_shared_plane.size = Vector2(1.0, 1.0)
		_shared_plane.orientation = PlaneMesh.FACE_Y
	return _shared_plane


func _acquire_mesh(kind: String, build: Callable) -> MeshInstance3D:
	var pool: Array = _mesh_pools.get(kind, [])
	_mesh_pools[kind] = pool
	for i in range(pool.size() - 1, -1, -1):
		if not is_instance_valid(pool[i]):
			pool.remove_at(i)
	for n in pool:
		if not (n as MeshInstance3D).visible:
			return n
	var node: MeshInstance3D
	if pool.size() >= POOL_MAX:
		node = pool.pop_front()
		pool.append(node)
		if node.has_meta("_tw"):
			var old_tw = node.get_meta("_tw")
			if old_tw is Tween and (old_tw as Tween).is_valid():
				(old_tw as Tween).kill()
		node.visible = false
		return node
	node = build.call()
	add_child(node)
	pool.append(node)
	return node


func _make_pooled_mesh(mesh_name: String, mesh_res: Mesh, shader: Shader, cull_margin: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh_res
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = cull_margin
	node.visible = false
	return node


func _start_mesh_tween(node: MeshInstance3D) -> Tween:
	if node.has_meta("_tw"):
		var old_tw = node.get_meta("_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	var tw := create_tween()
	tw.bind_node(node)
	node.set_meta("_tw", tw)
	return tw


## Item 7: disco escuro curto no chao a cada quique.
func _spawn_floor_mark(pos: Vector3, speed: float) -> void:
	var node := _acquire_mesh("floor_mark", func() -> MeshInstance3D:
		return _make_pooled_mesh("BallFloorMark", _plane_1x1(), MARK_SHADER, 4.0))
	var mat := node.material_override as ShaderMaterial
	var a := clampf(remap(speed, 3.0, 20.0, 0.22, 0.5), 0.22, 0.5)
	mat.set_shader_parameter("color", Color(0.0, 0.0, 0.0, a))
	node.global_position = Vector3(pos.x, 0.046, pos.z)
	node.scale = Vector3.ONE * clampf(remap(speed, 3.0, 20.0, 0.45, 0.95), 0.45, 0.95) * FXC.FX_SCALE
	node.visible = true
	var tw := _start_mesh_tween(node)
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("color", Color(0.0, 0.0, 0.0, a * v)),
		1.0, 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			node.visible = false)

func _spawn_ring(pos: Vector3, normal: Vector3, speed: float, mode: int, duration: float, alpha_scale: float, tint: Color = RING_TINT_DEFAULT) -> void:
	var node := _acquire_mesh("ring", func() -> MeshInstance3D:
		return _make_pooled_mesh("BallRing", _quad_1x1(), RING_SHADER, 8.0))
	var mat := node.material_override as ShaderMaterial
	var strength := clampf(remap(speed, 2.0, 22.0, 0.35, 0.95), 0.35, 0.95) * alpha_scale
	mat.set_shader_parameter("color", Color(tint.r, tint.g, tint.b, strength))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", randf())
	_orient_ring(node, pos, normal, mode)
	node.scale = Vector3.ONE * 0.16 * FXC.FX_SCALE
	node.visible = true

	var target := clampf(remap(speed, 2.0, 24.0, 0.55, 1.55), 0.55, 1.55) * FXC.FX_SCALE
	var tw := _start_mesh_tween(node)
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector3.ONE * target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(Callable(self, "_set_ring_progress").bind(mat), 0.0, 1.0, duration)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(node):
			node.visible = false)

func _set_ring_progress(value: float, mat: ShaderMaterial) -> void:
	if is_instance_valid(mat):
		mat.set_shader_parameter("progress", value)

func _orient_ring(node: Node3D, pos: Vector3, normal: Vector3, mode: int) -> void:
	if mode == RING_CAMERA:
		node.global_position = pos
		var cam := _camera()
		if cam != null:
			var to_cam := cam.global_position - pos
			if to_cam.length_squared() > 0.0001:
				var dir := to_cam.normalized()
				if absf(dir.dot(Vector3.UP)) < 0.98:
					node.look_at(cam.global_position, Vector3.UP)
				else:
					node.basis = Basis(Vector3.RIGHT, Vector3.UP, Vector3.FORWARD)
		return

	var n := normal
	if n.length_squared() < 0.0001:
		n = Vector3.UP
	n = n.normalized()
	# QuadMesh tem normal em +Z (plano XY): alinhar +Z com `n` para ficar paralelo ao chao/parede.
	var ref := Vector3.FORWARD if absf(n.dot(Vector3.FORWARD)) < 0.98 else Vector3.RIGHT
	var x := ref.cross(n).normalized()
	var y := n.cross(x).normalized()
	node.global_transform = Transform3D(Basis(x, y, n), pos + n * 0.02)

# ------------------------------------------------------------
# partículas
# ------------------------------------------------------------
## Pool de particulas one-shot (dust/grains): reaproveita GPUParticles3D, material e mesh
## em vez de criar e liberar nos a cada impacto. Visual identico ao anterior.
const POOL_MAX := 8
var _pools: Dictionary = {}   # kind(String) -> Array[GPUParticles3D]

func _acquire_particles(kind: String, build: Callable) -> GPUParticles3D:
	var pool: Array = _pools.get(kind, [])
	_pools[kind] = pool
	for i in range(pool.size() - 1, -1, -1):
		if not is_instance_valid(pool[i]):
			pool.remove_at(i)
	for p in pool:
		if not (p as GPUParticles3D).emitting:
			return p
	if pool.size() >= POOL_MAX:
		var oldest: GPUParticles3D = pool.pop_front()
		pool.append(oldest)
		oldest.emitting = false
		return oldest
	var np: GPUParticles3D = build.call()
	add_child(np)
	pool.append(np)
	return np

func _build_dust() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "BallDust"
	p.amount = 10
	p.lifetime = 0.50
	p.one_shot = true
	p.explosiveness = 0.82
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 8.0, 16.0))
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = DOT_SHADER
	mat.set_shader_parameter("color", Color(0.97, 0.97, 0.96, 0.50))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	quad.material = mat
	p.draw_pass_1 = quad
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = 0.16
	ppm.flatness = 0.80
	ppm.spread = 80.0
	ppm.gravity = Vector3(0.0, 0.40, 0.0)
	ppm.damping_min = 2.6
	ppm.damping_max = 4.0
	ppm.scale_curve = _make_scale_curve([
		Vector2(0.0, 0.35),
		Vector2(0.22, 0.95),
		Vector2(0.65, 1.25),
		Vector2(1.0, 1.50),
	])
	ppm.angle_min = -180.0
	ppm.angle_max = 180.0
	ppm.angular_velocity_min = -70.0
	ppm.angular_velocity_max = 70.0
	ppm.color_ramp = _make_fade_ramp(0.0, 0.60, 0.0)
	p.process_material = ppm
	return p

func _build_grains() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "BallGrains"
	p.amount = 10
	p.lifetime = 0.38
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 8.0, 16.0))
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = DOT_SHADER
	mat.set_shader_parameter("color", Color(0.98, 0.98, 0.97, 0.90))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.055)
	quad.material = mat
	p.draw_pass_1 = quad
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = 0.10
	ppm.spread = 68.0
	ppm.gravity = Vector3(0.0, -9.0, 0.0)
	ppm.damping_min = 0.5
	ppm.damping_max = 1.0
	ppm.scale_min = 0.032
	ppm.scale_max = 0.070
	ppm.scale_curve = _make_scale_curve([
		Vector2(0.0, 0.85),
		Vector2(0.25, 1.0),
		Vector2(0.75, 0.55),
		Vector2(1.0, 0.0),
	])
	ppm.color_ramp = _make_fade_ramp(0.0, 0.88, 0.0)
	p.process_material = ppm
	return p

func _spawn_dust(pos: Vector3, normal: Vector3, speed: float) -> void:
	var p := _acquire_particles("dust", _build_dust)
	var power := clampf(remap(speed, 2.0, 20.0, 0.55, 1.45), 0.55, 1.45)
	var ppm := p.process_material as ParticleProcessMaterial
	ppm.direction = normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	ppm.initial_velocity_min = 1.2 * power
	ppm.initial_velocity_max = 2.8 * power
	ppm.scale_min = 0.22 * power * FXC.FX_SCALE
	ppm.scale_max = 0.46 * power * FXC.FX_SCALE
	p.global_position = pos + (normal.normalized() * 0.03 if normal.length_squared() > 0.0001 else Vector3.ZERO)
	p.emitting = true
	p.restart()

func _spawn_grains(pos: Vector3, dir: Vector3, speed: float) -> void:
	var p := _acquire_particles("grains", _build_grains)
	var power := clampf(remap(speed, 7.0, 24.0, 0.75, 1.35), 0.75, 1.35)
	var ppm := p.process_material as ParticleProcessMaterial
	ppm.direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	ppm.initial_velocity_min = 2.4 * power
	ppm.initial_velocity_max = 5.0 * power
	p.global_position = pos + Vector3(0.0, 0.02, 0.0)
	p.emitting = true
	p.restart()

# ------------------------------------------------------------
# smear / flash
# ------------------------------------------------------------
func _spawn_smear(pos: Vector3, dir: Vector3, speed: float) -> void:
	var node := _acquire_mesh("smear", func() -> MeshInstance3D:
		return _make_pooled_mesh("BallSmear", _smear_quad(), SMEAR_SHADER, 8.0))
	var mat := node.material_override as ShaderMaterial
	mat.set_shader_parameter("color", Color(1.0, 0.99, 0.96, 0.50))
	node.transparency = 0.0

	var y_axis := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	var cam := _camera()
	var z_axis := Vector3(0.0, 0.0, 1.0)
	if cam != null:
		var to_cam := cam.global_position - pos
		if to_cam.length_squared() > 0.0001:
			z_axis = to_cam.normalized()
	if absf(z_axis.dot(y_axis)) > 0.95:
		z_axis = y_axis.cross(Vector3.UP)
		if z_axis.length_squared() < 0.0001:
			z_axis = Vector3.RIGHT
		z_axis = z_axis.normalized()
	var x_axis := y_axis.cross(z_axis).normalized()
	z_axis = x_axis.cross(y_axis).normalized()
	node.global_transform = Transform3D(Basis(x_axis, y_axis, z_axis), pos)
	node.scale = Vector3(1.0, clampf(speed * 0.05, 0.55, 1.65), 1.0) * FXC.FX_SCALE
	node.visible = true

	var tw := _start_mesh_tween(node)
	tw.tween_property(node, "transparency", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.02)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			node.visible = false)

func _spawn_flash(pos: Vector3) -> void:
	var node := _acquire_mesh("flash", func() -> MeshInstance3D:
		return _make_pooled_mesh("BallCaptureFlash", _quad_1x1(), DOT_SHADER, 8.0))
	var mat := node.material_override as ShaderMaterial
	mat.set_shader_parameter("color", Color(1.0, 0.99, 0.95, 0.75))
	node.transparency = 0.0
	node.global_position = pos
	var cam := _camera()
	if cam != null:
		var to_cam := cam.global_position - pos
		if to_cam.length_squared() > 0.0001 and absf(to_cam.normalized().dot(Vector3.UP)) < 0.98:
			node.look_at(cam.global_position, Vector3.UP)
	node.scale = Vector3.ONE * 0.22 * FXC.FX_SCALE
	node.visible = true

	var tw := _start_mesh_tween(node)
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector3.ONE * 0.75 * FXC.FX_SCALE, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "transparency", 1.0, 0.20)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(node):
			node.visible = false)

# ------------------------------------------------------------
# utilidades
# ------------------------------------------------------------
func _camera() -> Camera3D:
	if not is_inside_tree():
		return null
	var vp := get_viewport()
	if vp == null:
		return null
	return vp.get_camera_3d()

func _make_scale_curve(pts: Array[Vector2]) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 2.0
	for pt in pts:
		c.add_point(pt)
	var tex := CurveTexture.new()
	tex.curve = c
	return tex

func _make_fade_ramp(a0: float, a1: float, a2: float) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.20, 1.0])
	g.colors = PackedColorArray([Color(1.0, 1.0, 1.0, a0), Color(1.0, 1.0, 1.0, a1), Color(1.0, 1.0, 1.0, a2)])
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


