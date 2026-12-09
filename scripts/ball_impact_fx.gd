extends Node3D

## Efeitos de impacto one-shot da bola: anéis, poeira, grãos, smear e pop de captura.
## Vive no espaço de mundo (top_level) e limpa todos os filhos ao ser solicitado.

const RING_SHADER: Shader = preload("res://shaders/ball_shock_ring.gdshader")
const DOT_SHADER: Shader = preload("res://shaders/ball_soft_dot.gdshader")
const SMEAR_SHADER: Shader = preload("res://shaders/ball_smear.gdshader")
const SKY_FX = preload("res://scripts/fx/sky_counter_fx.gd")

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
		_spawn_ring(pos, Vector3.UP, speed, RING_FLOOR, 0.34, 1.0)
	if speed >= 2.0:
		_spawn_dust(pos, Vector3.UP, speed)
	if speed >= 10.0:
		_spawn_grains(pos, Vector3.UP, speed)


## Quique autorizado do SKY COUNTER: coroa 3D + pressão + dust_puff real.
## Chamado no contato real do piso, sem o descarte de 5 m da câmera.
func sky_bounce(pos: Vector3, _normal: Vector3, _speed: float, exit_dir: Vector3) -> void:
	SKY_FX.bounce_crown(get_parent(), pos, exit_dir)

func bounce_wall(pos: Vector3, normal: Vector3, speed: float) -> void:
	if speed >= 6.0:
		_spawn_ring(pos, normal, speed, RING_NORMAL, 0.32, 0.9)
	if speed >= 9.0:
		_spawn_grains(pos, normal, speed)

func ricochet(pos: Vector3, incoming_vel: Vector3, speed: float) -> void:
	var dir := Vector3.UP
	if incoming_vel.length_squared() > 0.0001:
		dir = incoming_vel.normalized()
	if speed >= 2.5:
		_spawn_ring(pos, dir, speed, RING_CAMERA, 0.30, 0.95)
	if speed >= 3.0:
		_spawn_smear(pos, dir, speed)
	if speed >= 7.0:
		_spawn_grains(pos, dir, speed)

func drop(pos: Vector3) -> void:
	_spawn_dust(pos, Vector3.UP, 2.0)

func capture_pop(pos: Vector3) -> void:
	_spawn_ring(pos, Vector3.UP, 8.0, RING_CAMERA, 0.24, 0.9)
	_spawn_flash(pos)

func clear_all() -> void:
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
func _spawn_ring(pos: Vector3, normal: Vector3, speed: float, mode: int, duration: float, alpha_scale: float) -> void:
	var node := MeshInstance3D.new()
	node.name = "BallRing"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	node.mesh = quad

	var mat := ShaderMaterial.new()
	mat.shader = RING_SHADER
	var strength := clampf(remap(speed, 2.0, 22.0, 0.35, 0.95), 0.35, 0.95) * alpha_scale
	mat.set_shader_parameter("color", Color(1.0, 0.985, 0.95, strength))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", randf())
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 8.0

	add_child(node)
	_orient_ring(node, pos, normal, mode)
	node.scale = Vector3.ONE * 0.16

	var target := clampf(remap(speed, 2.0, 24.0, 0.55, 1.55), 0.55, 1.55)
	var tw := create_tween()
	tw.bind_node(node)
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector3.ONE * target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(Callable(self, "_set_ring_progress").bind(mat), 0.0, 1.0, duration)
	tw.chain().tween_callback(Callable(node, "queue_free"))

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

	var up := normal
	if up.length_squared() < 0.0001:
		up = Vector3.UP
	up = up.normalized()
	var x := up.cross(Vector3.FORWARD)
	if x.length_squared() < 0.01:
		x = up.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(up).normalized()
	node.global_transform = Transform3D(Basis(x, up, z), pos + up * 0.02)

# ------------------------------------------------------------
# partículas
# ------------------------------------------------------------
func _spawn_dust(pos: Vector3, normal: Vector3, speed: float) -> void:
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

	var power := clampf(remap(speed, 2.0, 20.0, 0.55, 1.45), 0.55, 1.45)
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = 0.16
	ppm.flatness = 0.80
	ppm.direction = normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	ppm.spread = 80.0
	ppm.initial_velocity_min = 1.2 * power
	ppm.initial_velocity_max = 2.8 * power
	ppm.gravity = Vector3(0.0, 0.40, 0.0)
	ppm.damping_min = 2.6
	ppm.damping_max = 4.0
	ppm.scale_min = 0.22 * power
	ppm.scale_max = 0.46 * power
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

	add_child(p)
	p.global_position = pos + (normal.normalized() * 0.03 if normal.length_squared() > 0.0001 else Vector3.ZERO)
	p.emitting = true
	p.restart()
	_auto_free_particles(p)

func _spawn_grains(pos: Vector3, dir: Vector3, speed: float) -> void:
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

	var power := clampf(remap(speed, 7.0, 24.0, 0.75, 1.35), 0.75, 1.35)
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = 0.10
	ppm.direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	ppm.spread = 68.0
	ppm.initial_velocity_min = 2.4 * power
	ppm.initial_velocity_max = 5.0 * power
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

	add_child(p)
	p.global_position = pos + Vector3(0.0, 0.02, 0.0)
	p.emitting = true
	p.restart()
	_auto_free_particles(p)

func _auto_free_particles(p: GPUParticles3D) -> void:
	p.finished.connect(Callable(p, "queue_free"))
	var tw := create_tween()
	tw.bind_node(p)
	tw.tween_interval(p.lifetime + 0.35)
	tw.tween_callback(Callable(p, "queue_free"))

# ------------------------------------------------------------
# smear / flash
# ------------------------------------------------------------
func _spawn_smear(pos: Vector3, dir: Vector3, speed: float) -> void:
	var node := MeshInstance3D.new()
	node.name = "BallSmear"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.10, 1.0)
	node.mesh = quad

	var mat := ShaderMaterial.new()
	mat.shader = SMEAR_SHADER
	mat.set_shader_parameter("color", Color(1.0, 0.99, 0.96, 0.50))
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 8.0

	add_child(node)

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
	node.scale = Vector3(1.0, clampf(speed * 0.05, 0.55, 1.65), 1.0)

	var tw := create_tween()
	tw.bind_node(node)
	tw.tween_property(node, "transparency", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.02)
	tw.tween_callback(Callable(node, "queue_free"))

func _spawn_flash(pos: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.name = "BallCaptureFlash"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	node.mesh = quad

	var mat := ShaderMaterial.new()
	mat.shader = DOT_SHADER
	mat.set_shader_parameter("color", Color(1.0, 0.99, 0.95, 0.75))
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 8.0

	add_child(node)
	node.global_position = pos
	var cam := _camera()
	if cam != null:
		var to_cam := cam.global_position - pos
		if to_cam.length_squared() > 0.0001 and absf(to_cam.normalized().dot(Vector3.UP)) < 0.98:
			node.look_at(cam.global_position, Vector3.UP)
	node.scale = Vector3.ONE * 0.22

	var tw := create_tween()
	tw.bind_node(node)
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector3.ONE * 0.75, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "transparency", 1.0, 0.20)
	tw.chain().tween_callback(Callable(node, "queue_free"))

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


