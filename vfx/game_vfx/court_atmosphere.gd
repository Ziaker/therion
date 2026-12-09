extends Node3D

var _gust: GPUParticles3D

func _ready() -> void:
	_build_motes()
	_build_gust()

func burst() -> void:
	if _gust:
		_gust.restart()

func _build_motes() -> void:
	var motes := GPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 70
	motes.lifetime = 8.0
	motes.preprocess = 4.0
	motes.emitting = true
	motes.local_coords = false
	motes.position = Vector3(0.0, 1.8, 0.0)
	motes.visibility_aabb = AABB(Vector3(-24.0, -2.0, -14.0), Vector3(48.0, 10.0, 28.0))
	motes.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := ShaderMaterial.new()
	mat.shader = load("res://vfx/game_vfx/dust_puff.gdshader")
	mat.set_shader_parameter("tint", Color(0.9, 0.92, 0.95, 0.18))
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = mat
	motes.draw_pass_1 = quad

	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ppm.emission_box_extents = Vector3(20, 2.5, 10)
	ppm.direction = Vector3(0.4, 0.02, 0.0)
	ppm.spread = 10.0
	ppm.initial_velocity_min = 0.1
	ppm.initial_velocity_max = 0.35
	ppm.gravity = Vector3(0, 0, 0)
	ppm.scale_min = 0.02
	ppm.scale_max = 0.05
	ppm.angle_min = -180.0
	ppm.angle_max = 180.0
	ppm.angular_velocity_min = -18.0
	ppm.angular_velocity_max = 18.0

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 0), Color(1, 1, 1, 0.3),
		Color(1, 1, 1, 0.18), Color(1, 1, 1, 0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	ppm.color_ramp = gtex
	motes.process_material = ppm
	add_child(motes)

func _build_gust() -> void:
	var gust := GPUParticles3D.new()
	gust.name = "WindGust"
	gust.amount = 24
	gust.lifetime = 1.4
	gust.one_shot = true
	gust.explosiveness = 0.4
	gust.emitting = false
	gust.local_coords = false
	gust.position = Vector3(-22.0, 2.2, 0.0)
	gust.visibility_aabb = AABB(Vector3(-6.0, -4.0, -14.0), Vector3(54.0, 12.0, 28.0))
	gust.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	gust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := ShaderMaterial.new()
	mat.shader = load("res://vfx/game_vfx/court_wind.gdshader")
	mat.set_shader_parameter("tint", Color(0.9, 0.94, 1.0, 0.25))
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = mat
	gust.draw_pass_1 = quad

	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ppm.emission_box_extents = Vector3(1.0, 2.5, 8.0)
	ppm.direction = Vector3(1, 0, 0)
	ppm.spread = 4.0
	ppm.initial_velocity_min = 10.0
	ppm.initial_velocity_max = 16.0
	ppm.gravity = Vector3(0, 0, 0)
	ppm.scale_min = 0.4
	ppm.scale_max = 0.8
	ppm.angle_min = 0.0
	ppm.angle_max = 0.0

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 0), Color(1, 1, 1, 0.5),
		Color(1, 1, 1, 0.5), Color(1, 1, 1, 0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	ppm.color_ramp = gtex
	gust.process_material = ppm
	add_child(gust)
	_gust = gust

	var timer := Timer.new()
	timer.wait_time = 7.0
	timer.autostart = true
	timer.timeout.connect(gust.restart)
	add_child(timer)

	await get_tree().create_timer(2.0).timeout
	gust.restart()
