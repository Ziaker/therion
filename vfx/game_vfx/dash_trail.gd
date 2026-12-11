extends MeshInstance3D

const SHADER_RIBBON: Shader = preload("res://vfx/game_vfx/dash_ribbon.gdshader")
const SHADER_FIN: Shader = preload("res://vfx/game_vfx/dash_fin.gdshader")
const SHADER_RAMP: Shader = preload("res://vfx/game_vfx/dash_ramp.gdshader")
const SHADER_DUST: Shader = preload("res://vfx/game_vfx/dust_puff.gdshader")

@export var lifetime := 0.50
@export var sample_distance := 0.05
@export var trail_width := 0.92
@export var max_points := 180
@export var sprint_speed := 8.0

var _player: CharacterBody3D
var _points: Array[Dictionary] = []
var _last_pos := Vector3.ZERO
var _has_last := false
var _cum_dist := 0.0
var _time := 0.0
var _mesh := ArrayMesh.new()
var _material := ShaderMaterial.new()
var _fins_mesh := ArrayMesh.new()
var _fins_node: MeshInstance3D

var _run_dust: GPUParticles3D
var _grains: GPUParticles3D
var _burst_dust: GPUParticles3D
var _was_sprinting := false
var _was_moving := false
var _last_move_dir := Vector3.FORWARD
var _last_speed := 0.0
var _burst_cd := 0.0

var _ramp_root: Node3D
var _ramps: Array[MeshInstance3D] = []
var _ramp_mat: ShaderMaterial
var _ramp_fade := 0.0

func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	if _player != null and is_instance_valid(_player):
		_last_pos = _player.global_position
		_has_last = true

	_material.shader = SHADER_RIBBON
	_material.set_shader_parameter("core_color", Color(0.98, 0.97, 0.93, 0.90))
	_material.set_shader_parameter("edge_color", Color(0.68, 0.72, 0.74, 0.14))
	mesh = _mesh
	material_override = _material
	extra_cull_margin = 30.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var fin_mat := ShaderMaterial.new()
	fin_mat.shader = SHADER_FIN
	fin_mat.set_shader_parameter("color", Color(0.95, 0.95, 0.95, 0.8))
	_fins_node = MeshInstance3D.new()
	_fins_node.name = "Fins"
	_fins_node.mesh = _fins_mesh
	_fins_node.material_override = fin_mat
	_fins_node.extra_cull_margin = 30.0
	_fins_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fins_node)

	_build_dust()
	_build_ramps()

func _build_dust() -> void:
	var aabb := AABB(Vector3(-30.0, -2.0, -20.0), Vector3(60.0, 10.0, 40.0))

	var puff_mat := ShaderMaterial.new()
	puff_mat.shader = SHADER_DUST
	puff_mat.set_shader_parameter("tint", Color(0.93, 0.90, 0.83, 1.0))
	puff_mat.set_shader_parameter("shadow_tint", Color(0.65, 0.62, 0.56, 1.0))
	var puff_quad := QuadMesh.new()
	puff_quad.size = Vector2(1.0, 1.0)
	puff_quad.material = puff_mat

	# 1. Continuous foot-kick dust left in world space while running/sprinting
	_run_dust = GPUParticles3D.new()
	_run_dust.name = "RunDust"
	_run_dust.amount = 42
	_run_dust.lifetime = 0.50
	_run_dust.preprocess = 0.0
	_run_dust.randomness = 0.35
	_run_dust.emitting = false
	_run_dust.local_coords = false
	_run_dust.visibility_aabb = aabb
	_run_dust.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	_run_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_run_dust.draw_pass_1 = puff_quad

	var run_ppm := ParticleProcessMaterial.new()
	run_ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	run_ppm.emission_box_extents = Vector3(0.28, 0.05, 0.22)
	run_ppm.direction = Vector3(0.0, 0.38, 1.0)
	run_ppm.spread = 36.0
	run_ppm.initial_velocity_min = 0.8
	run_ppm.initial_velocity_max = 1.9
	run_ppm.gravity = Vector3(0.0, 0.42, 0.0)
	run_ppm.damping_min = 2.4
	run_ppm.damping_max = 3.8
	run_ppm.scale_min = 0.28
	run_ppm.scale_max = 0.58
	run_ppm.scale_curve = _make_scale_curve([
		Vector2(0.0, 0.35),
		Vector2(0.22, 0.88),
		Vector2(0.65, 1.24),
		Vector2(1.0, 1.48),
	])
	run_ppm.angle_min = -180.0
	run_ppm.angle_max = 180.0
	run_ppm.angular_velocity_min = -65.0
	run_ppm.angular_velocity_max = 65.0
	run_ppm.color_ramp = _make_color_ramp([0.0, 0.12, 0.55, 1.0], [0.0, 0.46, 0.24, 0.0])
	_run_dust.process_material = run_ppm
	add_child(_run_dust)

	# 2. Crisp ballistic dust grains
	var grain_mat := ShaderMaterial.new()
	grain_mat.shader = load("res://vfx/shaders/soft_disc.gdshader")
	grain_mat.set_shader_parameter("tint", Color(0.94, 0.90, 0.82, 0.9))
	var grain_quad := QuadMesh.new()
	grain_quad.size = Vector2(1.0, 1.0)
	grain_quad.material = grain_mat

	_grains = GPUParticles3D.new()
	_grains.name = "DustGrains"
	_grains.amount = 26
	_grains.lifetime = 0.36
	_grains.preprocess = 0.0
	_grains.randomness = 0.35
	_grains.emitting = false
	_grains.local_coords = false
	_grains.visibility_aabb = aabb
	_grains.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	_grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grains.draw_pass_1 = grain_quad

	var grain_ppm := ParticleProcessMaterial.new()
	grain_ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	grain_ppm.emission_box_extents = Vector3(0.28, 0.04, 0.18)
	grain_ppm.direction = Vector3(0.0, 0.55, 1.0)
	grain_ppm.spread = 38.0
	grain_ppm.initial_velocity_min = 1.8
	grain_ppm.initial_velocity_max = 3.8
	grain_ppm.gravity = Vector3(0.0, -7.2, 0.0)
	grain_ppm.damping_min = 0.6
	grain_ppm.damping_max = 1.1
	grain_ppm.scale_min = 0.04
	grain_ppm.scale_max = 0.08
	grain_ppm.scale_curve = _make_scale_curve([
		Vector2(0.0, 0.75),
		Vector2(0.25, 1.0),
		Vector2(0.75, 0.55),
		Vector2(1.0, 0.0),
	])
	grain_ppm.color_ramp = _make_color_ramp([0.0, 0.10, 0.65, 1.0], [0.0, 0.68, 0.45, 0.0])
	_grains.process_material = grain_ppm
	add_child(_grains)

	# 3. One-shot burst dust for sprint start / sharp cuts / hard braking
	_burst_dust = GPUParticles3D.new()
	_burst_dust.name = "BurstDust"
	_burst_dust.amount = 18
	_burst_dust.lifetime = 0.48
	_burst_dust.one_shot = true
	_burst_dust.explosiveness = 0.90
	_burst_dust.preprocess = 0.0
	_burst_dust.randomness = 0.35
	_burst_dust.emitting = false
	_burst_dust.local_coords = false
	_burst_dust.visibility_aabb = aabb
	_burst_dust.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	_burst_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst_dust.draw_pass_1 = puff_quad
	_burst_dust.finished.connect(func(): _burst_dust.emitting = false)

	var burst_ppm := ParticleProcessMaterial.new()
	burst_ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	burst_ppm.emission_sphere_radius = 0.22
	burst_ppm.flatness = 0.72
	burst_ppm.direction = Vector3(0.0, 0.32, 1.0)
	burst_ppm.spread = 68.0
	burst_ppm.initial_velocity_min = 1.6
	burst_ppm.initial_velocity_max = 3.4
	burst_ppm.gravity = Vector3(0.0, 0.35, 0.0)
	burst_ppm.damping_min = 3.2
	burst_ppm.damping_max = 4.6
	burst_ppm.scale_min = 0.36
	burst_ppm.scale_max = 0.68
	burst_ppm.scale_curve = run_ppm.scale_curve
	burst_ppm.angle_min = -180.0
	burst_ppm.angle_max = 180.0
	burst_ppm.angular_velocity_min = -85.0
	burst_ppm.angular_velocity_max = 85.0
	burst_ppm.color_ramp = _make_color_ramp([0.0, 0.10, 0.55, 1.0], [0.0, 0.56, 0.30, 0.0])
	_burst_dust.process_material = burst_ppm
	add_child(_burst_dust)

func _build_ramps() -> void:
	_ramp_root = Node3D.new()
	_ramp_root.name = "Ramps"
	_ramp_root.top_level = true
	_ramp_root.global_transform = Transform3D.IDENTITY
	add_child(_ramp_root)

	_ramp_mat = ShaderMaterial.new()
	_ramp_mat.shader = SHADER_RAMP
	_ramp_mat.set_shader_parameter("color", Color(1.0, 1.0, 1.0, 0.78))

	for i in 3:
		var m := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.4, 1.05)
		plane.material = _ramp_mat
		m.mesh = plane
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ramp_root.add_child(m)
		_ramps.append(m)

func _spawn_ramps(origin: Vector3, dir_flat: Vector3) -> void:
	var flat := dir_flat
	if flat.length_squared() < 0.01:
		flat = Vector3(0.0, 0.0, -1.0)
	flat = flat.normalized()
	var yaw := atan2(-flat.z, flat.x)
	for i in _ramps.size():
		var m := _ramps[i]
		m.visible = true
		m.global_position = Vector3(origin.x, 0.036, origin.z) + flat * (0.9 + float(i) * 0.95)
		m.global_rotation = Vector3(0.0, yaw, 0.0)
	_ramp_fade = 1.0
	_ramp_mat.set_shader_parameter("fade", 1.0)

func reset_vfx() -> void:
	_player = get_parent() as CharacterBody3D
	_points.clear()
	_mesh.clear_surfaces()
	_was_sprinting = false
	_was_moving = false
	_last_speed = 0.0
	_burst_cd = 0.0
	_ramp_fade = 0.0
	for m in _ramps:
		m.visible = false
	var pos := _player.global_position if (_player != null and is_instance_valid(_player)) else global_position
	_last_pos = Vector3(pos.x, pos.y + 0.04, pos.z)
	_has_last = _player != null and is_instance_valid(_player)
	for em in [_run_dust, _grains, _burst_dust]:
		if em:
			em.emitting = false
			em.global_position = pos
			em.restart()
			em.emitting = false

func _process(delta: float) -> void:
	_time += delta
	if _burst_cd > 0.0:
		_burst_cd -= delta

	var parent_body := get_parent() as CharacterBody3D
	if parent_body != _player:
		_player = parent_body

	if _player == null or not is_instance_valid(_player) or ("alive" in _player and not _player.alive):
		_run_dust.emitting = false
		_grains.emitting = false
		_was_sprinting = false
		_was_moving = false
		_expire_points()
		_rebuild()
		return

	var cur_pos := _player.global_position
	var pos := Vector3(cur_pos.x, 0.04, cur_pos.z)
	if _has_last and pos.distance_to(_last_pos) > 2.5:
		reset_vfx()
		return

	var flat := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var speed := flat.length()
	var moving := speed > 1.2
	var is_sprinting: bool = bool(_player.get("sprinting")) or speed >= sprint_speed

	if moving:
		var move_dir := flat / speed
		var back_dir := -move_dir
		var foot_pos := cur_pos + back_dir * 0.42 + Vector3(0.0, 0.09, 0.0)

		# Redução gradual: andar normal emite apenas um sopro mínimo; sprint/curva forte escala até 1.0
		var walk_ratio := clampf(remap(speed, 1.8, sprint_speed, 0.16, 1.0), 0.12, 1.0)
		_run_dust.global_position = foot_pos
		_orient_backward(_run_dust, back_dir)
		_run_dust.amount_ratio = 1.0 if is_sprinting else walk_ratio * 0.35
		_run_dust.emitting = speed > 2.2

		_grains.global_position = foot_pos
		_orient_backward(_grains, back_dir)
		_grains.amount_ratio = 1.0 if is_sprinting else 0.0
		_grains.emitting = is_sprinting

		var sharp_cut := _was_moving and _last_move_dir.dot(move_dir) < 0.20 and speed > 6.5
		var sprint_start := is_sprinting and not _was_sprinting
		if (sprint_start or sharp_cut) and _burst_cd <= 0.0:
			_burst_dust.global_position = foot_pos
			_orient_backward(_burst_dust, back_dir)
			_burst_dust.restart()
			_burst_cd = 0.24

		if sprint_start:
			_points.clear()
			_last_pos = pos
			_has_last = true
			_points.append({"pos": pos, "time": _time, "dist": _cum_dist})
			_spawn_ramps(cur_pos, move_dir)
			var game = _player.get("game")
			if game != null and game.has_method("spawn_dash_ground_skirt"):
				game.spawn_dash_ground_skirt(cur_pos, move_dir)

		if is_sprinting:
			if not _has_last:
				_last_pos = pos
				_has_last = true
			var delta_flat := pos - _last_pos
			delta_flat.y = 0.0
			var d := delta_flat.length()
			if d >= sample_distance:
				var steps := int(maxf(1.0, floor(d / sample_distance)))
				var step_dist := d / float(steps)
				for i in range(1, steps + 1):
					var t := float(i) / float(steps)
					_cum_dist += step_dist
					_points.append({"pos": _last_pos.lerp(pos, t), "time": _time, "dist": _cum_dist})
				_last_pos = pos
		else:
			_last_pos = pos
			_has_last = true

		_last_move_dir = move_dir
		_was_moving = true
		_last_speed = speed
	else:
		if _was_moving and _last_speed > 7.2 and _burst_cd <= 0.0:
			var skid_back := -_last_move_dir
			_burst_dust.global_position = cur_pos + skid_back * 0.32 + Vector3(0.0, 0.09, 0.0)
			_orient_backward(_burst_dust, skid_back)
			_burst_dust.restart()
			_burst_cd = 0.24

		_run_dust.emitting = false
		_grains.emitting = false
		_last_pos = pos
		_has_last = true
		_was_moving = false
		_last_speed = 0.0

	_was_sprinting = is_sprinting

	if _ramp_fade > 0.0:
		_ramp_fade = maxf(0.0, _ramp_fade - delta * 2.2)
		_ramp_mat.set_shader_parameter("fade", _ramp_fade)
		if _ramp_fade <= 0.0:
			for m in _ramps:
				m.visible = false

	_expire_points()
	_rebuild()

func _expire_points() -> void:
	while not _points.is_empty():
		var head: Dictionary = _points[0]
		if _time - float(head["time"]) > lifetime:
			_points.remove_at(0)
		else:
			break
	while _points.size() > max_points:
		_points.remove_at(0)

func _orient_backward(node: Node3D, back_dir: Vector3) -> void:
	var z_ax := Vector3(back_dir.x, 0.0, back_dir.z)
	if z_ax.length_squared() < 0.0001:
		return
	z_ax = z_ax.normalized()
	var x_ax := Vector3.UP.cross(z_ax).normalized()
	node.global_basis = Basis(x_ax, Vector3.UP, z_ax)

func _rebuild() -> void:
	var n := _points.size()
	_mesh.clear_surfaces()
	if n < 2:
		return

	var inv := global_transform.affine_inverse()
	var active_len := 0.0
	var locals: Array[Vector3] = []
	var lifes: Array[float] = []
	var cum_dists: Array[float] = []

	for i in n:
		var pt: Dictionary = _points[i]
		var p: Vector3 = pt["pos"]
		var life: float = clampf(1.0 - (_time - float(pt["time"])) / lifetime, 0.0, 1.0)
		if i > 0:
			active_len += p.distance_to(_points[i - 1]["pos"])
		locals.append(inv * p)
		lifes.append(life)
		cum_dists.append(float(pt["dist"]))

	if active_len < 0.005:
		return

	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	var fallback_side := _last_move_dir.cross(Vector3.UP).normalized()
	if fallback_side.length_squared() < 0.001:
		fallback_side = Vector3.RIGHT

	for i in n:
		var p: Vector3 = locals[i]
		var prev: Vector3 = locals[maxi(i - 1, 0)]
		var next: Vector3 = locals[mini(i + 1, n - 1)]
		var tangent := next - prev
		tangent.y = 0.0
		var side := fallback_side
		if tangent.length_squared() > 0.00001:
			side = tangent.normalized().cross(Vector3.UP).normalized()
			fallback_side = side

		var life: float = lifes[i]
		var u_norm: float = float(i) / float(n - 1)
		var cd: float = cum_dists[i]
		var half: float = trail_width * 0.5 * (0.14 + 0.86 * pow(life, 0.72))
		var left: Vector3 = p - side * half
		var right: Vector3 = p + side * half
		var c := Color(1.0, 1.0, 1.0, life)

		verts.append(left)
		colors.append(c)
		uvs.append(Vector2(u_norm, 0.0))
		uv2s.append(Vector2(cd, life))
		normals.append(Vector3.UP)

		verts.append(right)
		colors.append(c)
		uvs.append(Vector2(u_norm, 1.0))
		uv2s.append(Vector2(cd, life))
		normals.append(Vector3.UP)

	for i in n - 1:
		var bi := i * 2
		indices.append(bi)
		indices.append(bi + 2)
		indices.append(bi + 1)
		indices.append(bi + 2)
		indices.append(bi + 3)
		indices.append(bi + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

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
