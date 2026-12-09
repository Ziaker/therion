extends GPUParticles3D

@export_enum("TrailPuff", "BurstPuff", "DustGrains") var mode := 0
@export var is_trail := true
@export var start_emitting := false

@export var puff_amount := 44
@export var puff_lifetime := 0.52
@export var puff_scale_min := 0.28
@export var puff_scale_max := 0.56
@export var puff_alpha := 0.44
@export var puff_spread := 36.0
@export var light_tint := Color(0.93, 0.90, 0.83, 1.0)
@export var shadow_tint := Color(0.66, 0.63, 0.57, 1.0)

func _ready() -> void:
	amount = maxi(puff_amount, 1)
	lifetime = maxf(puff_lifetime, 0.05)
	preprocess = 0.0
	randomness = 0.35
	local_coords = not is_trail
	draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	visibility_aabb = AABB(Vector3(-30.0, -2.0, -20.0), Vector3(60.0, 10.0, 40.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var ppm := ParticleProcessMaterial.new()

	if mode == 2:
		# Mode 2: DustGrains — crisp ground specks kicked backward
		var disc_mat := ShaderMaterial.new()
		disc_mat.shader = load("res://vfx/shaders/soft_disc.gdshader")
		disc_mat.set_shader_parameter("tint", Color(light_tint.r, light_tint.g, light_tint.b, 1.0))
		quad.material = disc_mat

		ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		ppm.emission_box_extents = Vector3(0.30, 0.04, 0.18)
		ppm.direction = Vector3(0.0, 0.55, 1.0)
		ppm.spread = puff_spread if puff_spread > 0.0 else 38.0
		ppm.initial_velocity_min = 1.8
		ppm.initial_velocity_max = 3.8
		ppm.gravity = Vector3(0.0, -7.2, 0.0)
		ppm.damping_min = 0.6
		ppm.damping_max = 1.1
		ppm.scale_min = puff_scale_min
		ppm.scale_max = puff_scale_max
		ppm.scale_curve = _make_scale_curve([
			Vector2(0.0, 0.75),
			Vector2(0.25, 1.0),
			Vector2(0.75, 0.55),
			Vector2(1.0, 0.0),
		])
		ppm.color_ramp = _make_alpha_ramp(puff_alpha, [0.0, 0.10, 0.65, 1.0], [0.0, 1.0, 0.70, 0.0])
		one_shot = false
		emitting = start_emitting
	else:
		var puff_mat := ShaderMaterial.new()
		puff_mat.shader = load("res://vfx/ribbon_trail/dust_puff_vfx.gdshader")
		puff_mat.set_shader_parameter("noise_tex", VfxNoise.seamless_noise(256, 0.025, 4, 1337))
		puff_mat.set_shader_parameter("light_tint", light_tint)
		puff_mat.set_shader_parameter("shadow_tint", shadow_tint)
		puff_mat.set_shader_parameter("noise_scale", 1.6)
		quad.material = puff_mat

		ppm.angle_min = -180.0
		ppm.angle_max = 180.0
		ppm.scale_min = puff_scale_min
		ppm.scale_max = puff_scale_max
		ppm.scale_curve = _make_scale_curve([
			Vector2(0.0, 0.35),
			Vector2(0.22, 0.85),
			Vector2(0.65, 1.22),
			Vector2(1.0, 1.48),
		])
		ppm.color_ramp = _make_alpha_ramp(puff_alpha, [0.0, 0.12, 0.55, 1.0], [0.0, 1.0, 0.52, 0.0])

		if mode == 1:
			# Mode 1: BurstPuff — one-shot burst for sprint start / sharp cuts / braking
			one_shot = true
			explosiveness = 0.90
			emitting = false
			if not finished.is_connected(_on_burst_finished):
				finished.connect(_on_burst_finished)

			ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			ppm.emission_sphere_radius = 0.22
			ppm.flatness = 0.72
			ppm.direction = Vector3(0.0, 0.32, 1.0)
			ppm.spread = 68.0
			ppm.initial_velocity_min = 1.6
			ppm.initial_velocity_max = 3.4
			ppm.gravity = Vector3(0.0, 0.35, 0.0)
			ppm.damping_min = 3.2
			ppm.damping_max = 4.6
			ppm.angular_velocity_min = -85.0
			ppm.angular_velocity_max = 85.0
		else:
			# Mode 0: TrailPuff — continuous foot-kick dust left in world space
			one_shot = false
			emitting = start_emitting

			ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			ppm.emission_box_extents = Vector3(0.30, 0.05, 0.24)
			ppm.direction = Vector3(0.0, 0.38, 1.0)
			ppm.spread = puff_spread
			ppm.initial_velocity_min = 0.8
			ppm.initial_velocity_max = 1.9
			ppm.gravity = Vector3(0.0, 0.42, 0.0)
			ppm.damping_min = 2.4
			ppm.damping_max = 3.8
			ppm.angular_velocity_min = -65.0
			ppm.angular_velocity_max = 65.0

	draw_pass_1 = quad
	process_material = ppm

func _on_burst_finished() -> void:
	emitting = false

func trigger_burst(world_pos: Vector3, back_dir: Vector3) -> void:
	global_position = world_pos
	orient_backward(back_dir)
	restart()

func orient_backward(back_dir: Vector3) -> void:
	var z_ax := Vector3(back_dir.x, 0.0, back_dir.z)
	if z_ax.length_squared() < 0.0001:
		return
	z_ax = z_ax.normalized()
	var x_ax := Vector3.UP.cross(z_ax).normalized()
	global_basis = Basis(x_ax, Vector3.UP, z_ax)

func safe_teleport(new_pos: Vector3, resume_emitting: bool = false) -> void:
	emitting = false
	global_position = new_pos
	restart()
	if one_shot or not resume_emitting:
		emitting = false

func _make_scale_curve(pts: Array[Vector2]) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 2.0
	for p in pts:
		c.add_point(p)
	var tex := CurveTexture.new()
	tex.curve = c
	return tex

func _make_alpha_ramp(peak_alpha: float, offsets: Array[float], factors: Array[float]) -> GradientTexture1D:
	var g := Gradient.new()
	var cols := PackedColorArray()
	for f in factors:
		cols.append(Color(1.0, 1.0, 1.0, peak_alpha * f))
	g.colors = cols
	g.offsets = PackedFloat32Array(offsets)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex
