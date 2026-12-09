extends MeshInstance3D

@export var lifetime := 0.55
@export var sample_distance := 0.05
@export var base_width := 0.78
@export var spike_height := 0.72
@export var max_points := 160
@export var camera_facing := false
@export var card_width := 0.30
@export var ground_y := 0.04
@export var head_offset := 0.24
@export var wing_lean := 0.42
@export var center_fin := true

var _points: Array[Dictionary] = []
var _last_pos := Vector3.ZERO
var _has_last := false
var _cum_dist := 0.0
var _time := 0.0
var _external_driven := false
var _follow_node: Node3D = null
var _last_dir := Vector3.RIGHT

var _mesh := ArrayMesh.new()
var _base_mesh := ArrayMesh.new()
var _material := ShaderMaterial.new()
var _base_material := ShaderMaterial.new()
var _base_node: MeshInstance3D
var _edge := FastNoiseLite.new()

func _ready() -> void:
	_follow_node = get_parent() as Node3D

	# World-space vertices are built directly into _mesh/_base_mesh, so detach transform.
	top_level = true
	global_transform = Transform3D.IDENTITY

	_edge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_edge.frequency = 0.65
	_edge.fractal_octaves = 2

	var noise_tex := VfxNoise.seamless_noise(256, 0.028, 4, 42)

	_material.shader = load("res://vfx/ribbon_trail/ribbon_trail.gdshader")
	_material.set_shader_parameter("noise_tex", noise_tex)
	_material.set_shader_parameter("base_color", Color(0.95, 0.93, 0.88, 0.52))
	_material.set_shader_parameter("tip_color", Color(0.76, 0.78, 0.78, 0.08))
	_material.set_shader_parameter("scroll_speed", 0.55)
	_material.set_shader_parameter("noise_scale", 1.1)
	_material.set_shader_parameter("tip_bias", 0.22)

	mesh = _mesh
	material_override = _material
	extra_cull_margin = 20.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_base_material.shader = load("res://vfx/ribbon_trail/ribbon_base.gdshader")
	_base_material.set_shader_parameter("noise_tex", noise_tex)
	_base_material.set_shader_parameter("color", Color(0.96, 0.94, 0.89, 0.44))
	_base_node = MeshInstance3D.new()
	_base_node.name = "BaseStrip"
	_base_node.mesh = _base_mesh
	_base_node.material_override = _base_material
	_base_node.transform = Transform3D.IDENTITY
	_base_node.extra_cull_margin = 20.0
	_base_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_base_node)

func clear_trail() -> void:
	_points.clear()
	_has_last = false
	_mesh.clear_surfaces()
	_base_mesh.clear_surfaces()

func update_from_actor(anchor_pos: Vector3, move_dir: Vector3, speed_ratio: float, emit_active: bool) -> void:
	_external_driven = true
	_step_trail(anchor_pos, move_dir, speed_ratio, emit_active)

func _process(delta: float) -> void:
	_time += delta
	if _external_driven:
		return
	if _follow_node == null or not is_instance_valid(_follow_node):
		return
	var p := _follow_node.global_position
	var anchor := Vector3(p.x, ground_y, p.z)
	var move_dir := _last_dir
	var emit_active := false
	var speed_ratio := 1.0
	if _has_last:
		var flat := anchor - _last_pos
		flat.y = 0.0
		var d := flat.length()
		if d > 0.002:
			move_dir = flat / d
			_last_dir = move_dir
			var est_speed := d / maxf(delta, 0.001)
			speed_ratio = clampf(est_speed / 6.5, 0.25, 1.0)
			emit_active = est_speed > 0.6
	else:
		emit_active = true
	_step_trail(anchor, move_dir, speed_ratio, emit_active)

func _step_trail(anchor_pos: Vector3, move_dir: Vector3, speed_ratio: float, emit_active: bool) -> void:
	var dir_flat := Vector3(move_dir.x, 0.0, move_dir.z)
	if dir_flat.length_squared() > 0.0001:
		_last_dir = dir_flat.normalized()

	var strength := clampf(speed_ratio, 0.0, 1.0)
	if not _has_last:
		_last_pos = anchor_pos
		_has_last = true
		if emit_active:
			_points.append({"pos": anchor_pos, "time": _time, "dist": _cum_dist, "strength": strength})
	else:
		var flat := anchor_pos - _last_pos
		flat.y = 0.0
		var d := flat.length()
		if d > 2.5:
			_points.clear()
			_last_pos = anchor_pos
			if emit_active:
				_points.append({"pos": anchor_pos, "time": _time, "dist": _cum_dist, "strength": strength})
		elif emit_active:
			if _points.is_empty():
				_last_pos = anchor_pos
				_points.append({"pos": anchor_pos, "time": _time, "dist": _cum_dist, "strength": strength})
			elif d >= sample_distance:
				var steps := int(maxf(1.0, floor(d / sample_distance)))
				var step_dist := d / float(steps)
				for i in range(1, steps + 1):
					var t := float(i) / float(steps)
					_cum_dist += step_dist
					_points.append({
						"pos": _last_pos.lerp(anchor_pos, t),
						"time": _time,
						"dist": _cum_dist,
						"strength": strength,
					})
				_last_pos = anchor_pos

	while not _points.is_empty():
		var head: Dictionary = _points[0]
		if _time - float(head["time"]) > lifetime:
			_points.remove_at(0)
		else:
			break
	while _points.size() > max_points:
		_points.remove_at(0)

	_rebuild()

func _rebuild() -> void:
	var n := _points.size()
	_mesh.clear_surfaces()
	_base_mesh.clear_surfaces()
	if n < 2:
		return

	var sides: Array[Vector3] = []
	var heights: Array[float] = []
	var lifes: Array[float] = []
	var strengths: Array[float] = []
	var cum_dists: Array[float] = []
	var active_len := 0.0
	var fallback_side := _last_dir.cross(Vector3.UP).normalized()
	if fallback_side.length_squared() < 0.001:
		fallback_side = Vector3.RIGHT

	for i in n:
		var pt: Dictionary = _points[i]
		var p: Vector3 = pt["pos"]
		var prev: Vector3 = _points[maxi(i - 1, 0)]["pos"]
		var next: Vector3 = _points[mini(i + 1, n - 1)]["pos"]
		var tangent := next - prev
		tangent.y = 0.0
		var side := fallback_side
		if tangent.length_squared() > 0.00001:
			side = tangent.normalized().cross(Vector3.UP).normalized()
			fallback_side = side

		if i > 0:
			active_len += p.distance_to(_points[i - 1]["pos"])

		var life: float = clampf(1.0 - (_time - float(pt["time"])) / lifetime, 0.0, 1.0)
		var cd: float = float(pt["dist"])
		var str_val: float = float(pt["strength"])

		# Smooth 2-octave swept height from monotonic arc distance (no jumping sine teeth).
		var n1: float = 0.5 + 0.5 * _edge.get_noise_2d(cd * 0.85, _time * 0.85)
		var n2: float = 0.5 + 0.5 * _edge.get_noise_2d(cd * 2.10 + 11.3, _time * 1.35)
		var wave := 0.58 + 0.42 * (n1 * 0.68 + n2 * 0.32)
		var h: float = spike_height * wave * pow(life, 0.55) * str_val

		sides.append(side)
		heights.append(h)
		lifes.append(life)
		strengths.append(str_val)
		cum_dists.append(cd)

	if active_len < 0.005:
		return

	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	var bverts := PackedVector3Array()
	var bcolors := PackedColorArray()
	var buvs := PackedVector2Array()
	var buv2s := PackedVector2Array()
	var bnormals := PackedVector3Array()
	var bindices := PackedInt32Array()

	# Build 2 angled V-wake curtains (left/right) + optional center spine fin for 360-degree legibility.
	var strip_count := 3 if center_fin else 2
	for s_idx in strip_count:
		var base_v := verts.size()
		for i in n:
			var pt: Dictionary = _points[i]
			var p: Vector3 = pt["pos"]
			var side := sides[i]
			var h := heights[i]
			var life := lifes[i]
			var cd := cum_dists[i]
			var str_val := strengths[i]
			var u_norm := float(i) / float(n - 1)
			var width_taper := (0.18 + 0.82 * life) * str_val

			var bot_pos: Vector3
			var top_pos: Vector3
			var nrm: Vector3
			var strip_alpha := 1.0

			if s_idx == 0:
				# Left angled V-wake curtain
				bot_pos = p - side * (base_width * 0.36 * width_taper) + Vector3.UP * 0.01
				top_pos = bot_pos + (-side * wing_lean + Vector3.UP) * h
				nrm = (-side * 0.7 + Vector3.UP * 0.7).normalized()
				strip_alpha = 0.88
			elif s_idx == 1:
				# Right angled V-wake curtain
				bot_pos = p + side * (base_width * 0.36 * width_taper) + Vector3.UP * 0.01
				top_pos = bot_pos + (side * wing_lean + Vector3.UP) * h
				nrm = (side * 0.7 + Vector3.UP * 0.7).normalized()
				strip_alpha = 0.88
			else:
				# Center spine smear
				bot_pos = p + Vector3.UP * 0.01
				top_pos = bot_pos + Vector3.UP * (h * 1.12)
				nrm = side
				strip_alpha = 0.78

			var c := Color(1.0, 1.0, 1.0, life * strip_alpha)
			verts.append(bot_pos)
			colors.append(c)
			uvs.append(Vector2(u_norm, 0.0))
			uv2s.append(Vector2(cd, life))
			normals.append(nrm)

			verts.append(top_pos)
			colors.append(c)
			uvs.append(Vector2(u_norm, 1.0))
			uv2s.append(Vector2(cd, life))
			normals.append(nrm)

		for i in n - 1:
			var bi := base_v + i * 2
			indices.append(bi)
			indices.append(bi + 2)
			indices.append(bi + 1)
			indices.append(bi + 2)
			indices.append(bi + 3)
			indices.append(bi + 1)

	# Ground friction smear strip.
	for i in n:
		var p: Vector3 = _points[i]["pos"]
		var life := lifes[i]
		var cd := cum_dists[i]
		var str_val := strengths[i]
		var u_norm := float(i) / float(n - 1)
		var half_b := base_width * 0.5 * pow(life, 0.72) * str_val
		var left := p - sides[i] * half_b
		var right_b := p + sides[i] * half_b
		var bc := Color(1.0, 1.0, 1.0, pow(life, 0.7))

		bverts.append(left)
		bcolors.append(bc)
		buvs.append(Vector2(u_norm, 0.0))
		buv2s.append(Vector2(cd, life))
		bnormals.append(Vector3.UP)

		bverts.append(right_b)
		bcolors.append(bc)
		buvs.append(Vector2(u_norm, 1.0))
		buv2s.append(Vector2(cd, life))
		bnormals.append(Vector3.UP)

	for i in n - 1:
		var bi := i * 2
		bindices.append(bi)
		bindices.append(bi + 2)
		bindices.append(bi + 1)
		bindices.append(bi + 2)
		bindices.append(bi + 3)
		bindices.append(bi + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var barrays := []
	barrays.resize(Mesh.ARRAY_MAX)
	barrays[Mesh.ARRAY_VERTEX] = bverts
	barrays[Mesh.ARRAY_COLOR] = bcolors
	barrays[Mesh.ARRAY_TEX_UV] = buvs
	barrays[Mesh.ARRAY_TEX_UV2] = buv2s
	barrays[Mesh.ARRAY_NORMAL] = bnormals
	barrays[Mesh.ARRAY_INDEX] = bindices
	_base_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, barrays)
