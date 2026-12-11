extends Node3D

const SHADER_DUST: Shader = preload("res://vfx/game_vfx/dust_puff.gdshader")

var _power := 1.0
var _pending_finished := 0
var _dust: GPUParticles3D
var _grains: GPUParticles3D
var _dust_ppm: ParticleProcessMaterial
var _grains_ppm: ParticleProcessMaterial
var pooled := false
var busy := false

func configure(impact_speed: float) -> void:
	_power = clampf(remap(impact_speed, 2.0, 24.0, 0.28, 1.35), 0.28, 1.35)

func _ready() -> void:
	_build_dust()
	_build_grains()
	if not pooled:
		_fire_emitters()

func fire(pos: Vector3, impact_speed: float) -> void:
	configure(impact_speed)
	global_position = pos
	if _dust == null:
		return
	_dust.amount_ratio = clampf(_power / 1.2, 0.25, 1.0)
	_dust_ppm.initial_velocity_min = 1.8 * _power
	_dust_ppm.initial_velocity_max = 4.0 * _power
	_dust_ppm.scale_min = 0.32 * _power
	_dust_ppm.scale_max = 0.68 * _power
	_grains_ppm.initial_velocity_min = 2.6 * _power
	_grains_ppm.initial_velocity_max = 5.2 * _power
	visible = true
	busy = true
	_fire_emitters()

func _fire_emitters() -> void:
	_pending_finished = 2
	_dust.emitting = true
	_grains.emitting = true
	_dust.restart()
	_grains.restart()

func _build_dust() -> void:
	_dust = GPUParticles3D.new()
	_dust.name = "ImpactDust"
	_dust.amount = maxi(4, int(round(20.0 * clampf(_power, 0.25, 1.2))))
	_dust.lifetime = 0.58
	_dust.one_shot = true
	_dust.explosiveness = 0.92
	_dust.emitting = false
	_dust.local_coords = false
	_dust.preprocess = 0.0
	_dust.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 8.0, 16.0))
	_dust.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.finished.connect(_on_emitter_finished)

	var mat := ShaderMaterial.new()
	mat.shader = SHADER_DUST
	mat.set_shader_parameter("tint", Color(0.92, 0.88, 0.80, 0.75))
	mat.set_shader_parameter("shadow_tint", Color(0.64, 0.61, 0.55, 1.0))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = mat
	_dust.draw_pass_1 = quad

	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = 0.22
	ppm.flatness = 0.78
	ppm.direction = Vector3.UP
	ppm.spread = 85.0
	ppm.initial_velocity_min = 1.8 * _power
	ppm.initial_velocity_max = 4.0 * _power
	ppm.gravity = Vector3(0.0, 0.35, 0.0)
	ppm.damping_min = 3.2
	ppm.damping_max = 4.6
	ppm.scale_min = 0.32 * _power
	ppm.scale_max = 0.68 * _power
	ppm.scale_curve = _make_scale_curve([
		Vector2(0.0, 0.35),
		Vector2(0.22, 0.95),
		Vector2(0.65, 1.28),
		Vector2(1.0, 1.50),
	])
	ppm.angle_min = -180.0
	ppm.angle_max = 180.0
	ppm.angular_velocity_min = -90.0
	ppm.angular_velocity_max = 90.0
	ppm.color_ramp = _make_color_ramp([0.0, 0.10, 0.55, 1.0], [0.0, 0.72, 0.38, 0.0])
	_dust_ppm = ppm
	_dust.process_material = ppm
	add_child(_dust)

func _build_grains() -> void:
	_grains = GPUParticles3D.new()
	_grains.name = "ImpactGrains"
	_grains.amount = 16
	_grains.lifetime = 0.42
	_grains.one_shot = true
	_grains.explosiveness = 0.95
	_grains.emitting = false
	_grains.local_coords = false
	_grains.preprocess = 0.0
	_grains.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 8.0, 16.0))
	_grains.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	_grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grains.finished.connect(_on_emitter_finished)

	var mat := ShaderMaterial.new()
	mat.shader = load("res://vfx/shaders/soft_disc.gdshader")
	mat.set_shader_parameter("tint", Color(0.94, 0.90, 0.82, 0.9))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = mat
	_grains.draw_pass_1 = quad

	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = 0.18
	ppm.direction = Vector3.UP
	ppm.spread = 75.0
	ppm.initial_velocity_min = 2.6 * _power
	ppm.initial_velocity_max = 5.2 * _power
	ppm.gravity = Vector3(0.0, -8.0, 0.0)
	ppm.damping_min = 0.6
	ppm.damping_max = 1.0
	ppm.scale_min = 0.035
	ppm.scale_max = 0.075
	ppm.scale_curve = _make_scale_curve([
		Vector2(0.0, 0.85),
		Vector2(0.30, 1.0),
		Vector2(0.75, 0.55),
		Vector2(1.0, 0.0),
	])
	ppm.color_ramp = _make_color_ramp([0.0, 0.08, 0.65, 1.0], [0.0, 0.85, 0.55, 0.0])
	_grains_ppm = ppm
	_grains.process_material = ppm
	add_child(_grains)

func _on_emitter_finished() -> void:
	_pending_finished -= 1
	if _pending_finished <= 0:
		if pooled:
			busy = false
			visible = false
		else:
			queue_free()

func _make_scale_curve(pts: Array[Vector2]) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 2.0
	for p in pts:
		c.add_point(p)
	var tex := CurveTexture.new()
	tex.curve = c
	return tex

func _make_color_ramp(offsets: Array[float], alphas: Array[float]) -> GradientTexture1D:
	var g := Gradient.new()
	var cols := PackedColorArray()
	for a in alphas:
		cols.append(Color(1.0, 1.0, 1.0, a))
	g.colors = cols
	g.offsets = PackedFloat32Array(offsets)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex
