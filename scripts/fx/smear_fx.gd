class_name SmearFX
extends RefCounted

const SMEAR_SHADER := preload("res://shaders/smear_material.gdshader")
const SMEAR_SHADER_UNSHADED := preload("res://shaders/smear_material_unshaded.gdshader")
const BLINK_SHADER := preload("res://shaders/blink_material.gdshader")
const BLINK_SHADER_UNSHADED := preload("res://shaders/blink_material_unshaded.gdshader")
const ECHO_SHADER := preload("res://shaders/echo_material.gdshader")
const ECHO_SHADER_UNSHADED := preload("res://shaders/echo_material_unshaded.gdshader")
const RIBBON_SHADER := preload("res://shaders/blink_trail_ribbon.gdshader")

static var _fbm_noise: NoiseTexture3D
static var _shard_noise: NoiseTexture3D
static var _shard_quad_mesh: BoxMesh

static func clear_caches() -> void:
	_fbm_noise = null
	_shard_noise = null
	_shard_quad_mesh = null

static func noise_tex() -> NoiseTexture3D:
	if _fbm_noise == null:
		var fnl := FastNoiseLite.new()
		fnl.seed = 11
		fnl.frequency = 0.055
		fnl.fractal_octaves = 3
		fnl.fractal_gain = 0.5
		var nt := NoiseTexture3D.new()
		nt.width = 64
		nt.height = 64
		nt.depth = 64
		nt.noise = fnl
		nt.seamless = true
		nt.normalize = true
		_fbm_noise = nt
	return _fbm_noise

## Textura 3D celular pré-calculada: substitui os 27 loops Voronoi na GPU por 1 lookup rápido.
static func shard_noise_tex() -> NoiseTexture3D:
	if _shard_noise == null:
		var fnl := FastNoiseLite.new()
		fnl.seed = 29
		fnl.noise_type = FastNoiseLite.TYPE_CELLULAR
		fnl.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		fnl.frequency = 0.085
		var nt := NoiseTexture3D.new()
		nt.width = 64
		nt.height = 64
		nt.depth = 64
		nt.noise = fnl
		nt.seamless = true
		nt.normalize = true
		_shard_noise = nt
	return _shard_noise

static func _get_shard_mesh() -> BoxMesh:
	if _shard_quad_mesh == null:
		_shard_quad_mesh = BoxMesh.new()
		_shard_quad_mesh.size = Vector3(0.055, 0.04, 0.24)
	return _shard_quad_mesh

static func _is_unshaded(original: Material) -> bool:
	if original is StandardMaterial3D:
		return (original as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	return false

## Copia propriedades suportadas de StandardMaterial3D (albedo, normal, metallic, roughness, AO,
## emission, uv_scale/offset e vertex color). Materiais ShaderMaterial customizados não são convertidos.
static func _copy_base_material(m: ShaderMaterial, original: Material, unshaded: bool) -> void:
	if original is StandardMaterial3D:
		var sm := original as StandardMaterial3D
		m.set_shader_parameter("base_albedo", sm.albedo_color)
		m.set_shader_parameter("uv_scale", Vector2(sm.uv1_scale.x, sm.uv1_scale.y))
		m.set_shader_parameter("uv_offset", Vector2(sm.uv1_offset.x, sm.uv1_offset.y))
		m.set_shader_parameter("use_vertex_color", sm.vertex_color_use_as_albedo)
		if sm.albedo_texture:
			m.set_shader_parameter("albedo_tex", sm.albedo_texture)
			m.set_shader_parameter("use_texture", true)
		if not unshaded:
			m.set_shader_parameter("base_metallic", sm.metallic)
			m.set_shader_parameter("base_roughness", sm.roughness)
			if sm.normal_enabled and sm.normal_texture:
				m.set_shader_parameter("normal_tex", sm.normal_texture)
				m.set_shader_parameter("use_normal_map", true)
				m.set_shader_parameter("normal_strength", sm.normal_scale)
			if sm.roughness_texture:
				m.set_shader_parameter("roughness_tex", sm.roughness_texture)
				m.set_shader_parameter("use_roughness_tex", true)
			if sm.metallic_texture:
				m.set_shader_parameter("metallic_tex", sm.metallic_texture)
				m.set_shader_parameter("use_metallic_tex", true)
			if sm.ao_enabled and sm.ao_texture:
				m.set_shader_parameter("ao_tex", sm.ao_texture)
				m.set_shader_parameter("use_ao_tex", true)
				m.set_shader_parameter("ao_strength", sm.ao_light_affect)
			if sm.emission_enabled:
				m.set_shader_parameter("base_emission", sm.emission)
				m.set_shader_parameter("base_emission_energy", sm.emission_energy_multiplier)
			else:
				m.set_shader_parameter("base_emission", Color.BLACK)
				m.set_shader_parameter("base_emission_energy", 0.0)

static func _extract_base_color(mesh: MeshInstance3D) -> Color:
	var orig: Material = mesh.material_override
	if orig == null and mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
		orig = mesh.get_surface_override_material(0)
		if orig == null:
			orig = mesh.mesh.surface_get_material(0)
	if orig is BaseMaterial3D:
		var bm := orig as BaseMaterial3D
		var col := bm.albedo_color
		# Modelos com textura tem albedo_color branco: usa a cor media da textura,
		# senao as lascas saem brancas.
		var tex := bm.albedo_texture
		if tex != null:
			var img := tex.get_image()
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
				var avg := img.get_pixel(0, 0)
				col = Color(avg.r * col.r, avg.g * col.g, avg.b * col.b, 1.0)
		return col
	return Color(0.55, 0.5, 0.45, 1.0)

static var _bake_cache := {}

static func _capture_pose_mesh(mesh: MeshInstance3D, bake_pose: bool = true) -> Mesh:
	if mesh == null or mesh.mesh == null:
		return null
	if not bake_pose:
		return mesh.mesh
	var skel := mesh.get_node_or_null(mesh.skeleton) if not mesh.skeleton.is_empty() else null
	if mesh.skin != null and skel is Skeleton3D and (skel as Skeleton3D).get_bone_count() > 0 and mesh.skin.get_bind_count() > 0 \
			and mesh.is_inside_tree() and mesh.get_skin_reference() != null and mesh.get_skin_reference().get_skeleton().is_valid() and mesh.has_method("bake_mesh_from_current_skeleton_pose"):
		# bake_mesh_from_current_skeleton_pose custa ~28 ms (leitura de buffers): reaproveita o resultado
		# quando varios efeitos da mesma esquiva pedem a mesma malha no mesmo quadro.
		var key := mesh.get_instance_id()
		var frame := Engine.get_process_frames()
		var hit = _bake_cache.get(key)
		if hit != null and int(hit[0]) == frame and hit[1] != null:
			return hit[1]
		var baked: ArrayMesh = mesh.bake_mesh_from_current_skeleton_pose()
		if baked != null and baked.get_surface_count() > 0:
			_bake_cache[key] = [frame, baked]
			return baked
	return mesh.mesh

## Captura snapshot imutável (malha com pose atual + global_transform + materiais) ANTES do teleporte.
static func capture_pose_snapshots(meshes: Array, bake_pose: bool = true) -> Array[Dictionary]:
	var snaps: Array[Dictionary] = []
	for m in meshes:
		if not (m is MeshInstance3D) or not is_instance_valid(m):
			continue
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var baked := _capture_pose_mesh(mi, bake_pose)
		if baked == null:
			continue
		var mats: Array[Material] = []
		var is_override := mi.material_override != null
		if is_override:
			mats.append(mi.material_override)
		else:
			for i in range(baked.get_surface_count()):
				var orig: Material = mi.get_surface_override_material(i)
				if orig == null and i < mi.mesh.get_surface_count():
					orig = mi.mesh.surface_get_material(i)
				mats.append(orig)
		snaps.append({
			"mesh": baked,
			"transform": mi.global_transform,
			"cast_shadow": mi.cast_shadow,
			"is_override": is_override,
			"materials": mats,
			"base_color": _extract_base_color(mi),
		})
	return snaps

static func _resolve_host(node_ref: Node, parent_node: Node) -> Node:
	if parent_node != null and is_instance_valid(parent_node):
		return parent_node
	if node_ref != null and is_instance_valid(node_ref):
		var tree := node_ref.get_tree()
		if tree != null and tree.current_scene != null:
			return tree.current_scene
		return node_ref.get_parent()
	return null

# ============================================================================
# FÁBRICAS DE MATERIAIS (3 FAMÍLIAS SEPARADAS)
# ============================================================================
static func _make_smear_mat(original: Material, dir: Vector3, aabb: AABB, strength: float, opts: Dictionary = {}) -> ShaderMaterial:
	var unshaded := _is_unshaded(original)
	var m := ShaderMaterial.new()
	m.shader = SMEAR_SHADER_UNSHADED if unshaded else SMEAR_SHADER
	m.set_shader_parameter("smear_dir_world", dir)
	m.set_shader_parameter("smear_strength", strength)
	m.set_shader_parameter("noise_tex", noise_tex())
	m.set_shader_parameter("use_noise_tex", true)
	m.set_shader_parameter("mesh_center", aabb.get_center())
	m.set_shader_parameter("mesh_half_extents", (aabb.size * 0.5).max(Vector3(0.05, 0.05, 0.05)))
	for k in opts:
		m.set_shader_parameter(String(k), opts[k])
	_copy_base_material(m, original, unshaded)
	return m

static func _make_blink_mat(original: Material, dissipate_dir: Vector3, aabb: AABB, stretch: float, dissolve: float, opts: Dictionary = {}) -> ShaderMaterial:
	var unshaded := _is_unshaded(original)
	var m := ShaderMaterial.new()
	m.shader = BLINK_SHADER_UNSHADED if unshaded else BLINK_SHADER
	m.set_shader_parameter("dissipate_dir_world", dissipate_dir)
	m.set_shader_parameter("blink_stretch", stretch)
	m.set_shader_parameter("dissolve", dissolve)
	m.set_shader_parameter("noise_tex", shard_noise_tex())
	m.set_shader_parameter("use_noise_tex", true)
	m.set_shader_parameter("mesh_center", aabb.get_center())
	m.set_shader_parameter("mesh_half_extents", (aabb.size * 0.5).max(Vector3(0.05, 0.05, 0.05)))
	for k in opts:
		m.set_shader_parameter(String(k), opts[k])
	_copy_base_material(m, original, unshaded)
	return m

static func _make_echo_mat(
	original: Material,
	dissipate_dir: Vector3,
	aabb: AABB,
	progress: float,
	spike_strength: float,
	layer_alpha: float = 1.0,
	layer_seed: float = 0.0,
	opts: Dictionary = {}
) -> ShaderMaterial:
	var unshaded := _is_unshaded(original)
	var m := ShaderMaterial.new()
	m.shader = ECHO_SHADER_UNSHADED if unshaded else ECHO_SHADER
	m.set_shader_parameter("dissipate_dir_world", dissipate_dir)
	m.set_shader_parameter("echo_progress", progress)
	m.set_shader_parameter("spike_strength", spike_strength)
	m.set_shader_parameter("layer_alpha", layer_alpha)
	m.set_shader_parameter("layer_seed", layer_seed)
	m.set_shader_parameter("mesh_center", aabb.get_center())
	m.set_shader_parameter("mesh_half_extents", (aabb.size * 0.5).max(Vector3(0.05, 0.05, 0.05)))
	for k in opts:
		m.set_shader_parameter(String(k), opts[k])
	_copy_base_material(m, original, unshaded)
	return m

# ============================================================================
# FAMÍLIA 1 — SMEAR (Esticamento + Rasuras MangÃ¡ + Impact Frame + Hit Flash)
# ============================================================================
static func apply_character_smear(
	mesh: MeshInstance3D,
	dir: Vector3,
	duration: float = 0.30,
	strength: float = 1.25,
	opts: Dictionary = {}
) -> void:
	# Smear/afterimage/echo de personagem REMOVIDO (nunca aprovado pelo criador).
	return
	# Smear no corpo do personagem fica DESLIGADO por padrao (nunca aprovado).
	# So roda quando o chamador pede de proposito (opts.force = true), como os
	# efeitos por acao configurados no LAB (F7 > ACOES).
	if not bool(opts.get("force", false)):
		return
	if mesh == null or not is_instance_valid(mesh) or mesh.mesh == null:
		return
	clear_character_smear(mesh)

	var d := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.RIGHT
	var aabb: AABB = mesh.mesh.get_aabb()
	var state := {"shaders": [], "originals": [], "tween": null}

	if mesh.material_override != null:
		var orig := mesh.material_override
		var sm := _make_smear_mat(orig, d, aabb, strength, opts)
		mesh.material_override = sm
		state["shaders"].append(sm)
		state["originals"].append(["override", orig])
	else:
		for i in range(mesh.mesh.get_surface_count()):
			var orig_ov: Material = mesh.get_surface_override_material(i)
			var orig: Material = orig_ov if orig_ov != null else mesh.mesh.surface_get_material(i)
			var sm := _make_smear_mat(orig, d, aabb, strength, opts)
			mesh.set_surface_override_material(i, sm)
			state["shaders"].append(sm)
			state["originals"].append(["surface", i, orig_ov])

	var tw := mesh.create_tween()
	tw.bind_node(mesh)
	state["tween"] = tw
	mesh.set_meta("smear_state", state)
	var setter := func(v: float) -> void:
		for sm in state["shaders"]:
			if is_instance_valid(sm):
				sm.set_shader_parameter("smear_strength", v)
	tw.tween_method(setter, strength, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(mesh):
			clear_character_smear(mesh)
	)

# ============================================================================
# FAMÍLIA 2 — AFTERIMAGE BLINK (Pose capturada ANTES + Fragmentos 3D independentes)
# ============================================================================
static func spawn_ghost_from_snapshot(
	snap: Dictionary,
	dissipate_dir: Vector3,
	duration: float = 0.45,
	strength: float = 1.25,
	parent_node: Node = null,
	world_offset: Vector3 = Vector3.ZERO,
	initial_dissolve: float = 0.16,
	opts: Dictionary = {}
) -> MeshInstance3D:
	if parent_node == null or not is_instance_valid(parent_node):
		return null
	var baked: Mesh = snap.get("mesh")
	if baked == null:
		return null

	var d := dissipate_dir.normalized() if dissipate_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var ghost := MeshInstance3D.new()
	ghost.mesh = baked
	ghost.cast_shadow = int(snap.get("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
	parent_node.add_child(ghost)
	var xform: Transform3D = snap.get("transform", Transform3D.IDENTITY)
	xform.origin += world_offset
	ghost.global_transform = xform
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ghost.reset_physics_interpolation()

	var aabb := baked.get_aabb()
	var shaders: Array[ShaderMaterial] = []
	var mats: Array = snap.get("materials", [])
	if bool(snap.get("is_override", false)) and not mats.is_empty():
		var sm := _make_blink_mat(mats[0], d, aabb, strength * 0.42, initial_dissolve, opts)
		ghost.material_override = sm
		shaders.append(sm)
	else:
		for i in range(baked.get_surface_count()):
			var orig: Material = mats[i] if i < mats.size() else null
			var sm := _make_blink_mat(orig, d, aabb, strength * 0.42, initial_dissolve, opts)
			ghost.set_surface_override_material(i, sm)
			shaders.append(sm)

	var tw := ghost.create_tween()
	tw.bind_node(ghost)
	var update_ghost := func(t: float) -> void:
		if not is_instance_valid(ghost):
			return
		var cur_stretch := lerpf(strength * 0.40, strength * 1.38, ease(t, 0.55))
		var cur_dissolve := lerpf(initial_dissolve, 1.0, ease(t, 1.25))
		for sm in shaders:
			if is_instance_valid(sm):
				sm.set_shader_parameter("blink_stretch", cur_stretch)
				sm.set_shader_parameter("dissolve", cur_dissolve)
	tw.tween_method(update_ghost, 0.0, 1.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ghost):
			ghost.queue_free()
	)
	return ghost

## Spawna fragmentos/lascas 3D GEOMETRICAMENTE INDEPENDENTES (funciona inclusive em malhas low-poly!).
static func spawn_independent_shards(
	origin_transform: Transform3D,
	aabb: AABB,
	dissipate_dir: Vector3,
	base_color: Color,
	parent_node: Node,
	shard_count: int = 22,
	duration: float = 0.44,
	up_tilt: float = 0.0
) -> MultiMeshInstance3D:
	if parent_node == null or not is_instance_valid(parent_node) or shard_count <= 0:
		return null

	var d := dissipate_dir.normalized() if dissipate_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var fly_dir := (d + Vector3(0.0, up_tilt, 0.0)).normalized()

	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _get_shard_mesh()
	mm.instance_count = shard_count
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmi.material_override = mat
	parent_node.add_child(mmi)
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	var starts: Array[Vector3] = []
	var vels: Array[Vector3] = []
	var scales: Array[Vector3] = []
	var basis_align := Basis.looking_at(fly_dir, Vector3.UP)
	var center := aabb.get_center()
	var half := (aabb.size * 0.5).max(Vector3(0.2, 0.3, 0.2))

	for i in range(shard_count):
		var local_p := center + Vector3(
			randf_range(-half.x, half.x),
			randf_range(-half.y, half.y),
			randf_range(-half.z, half.z)
		)
		var world_p := origin_transform * local_p
		starts.append(world_p)
		var spread := Vector3(randf_range(-0.35, 0.35), randf_range(-0.15, 0.4), randf_range(-0.35, 0.35))
		vels.append((fly_dir + spread).normalized() * randf_range(1.6, 4.2))
		scales.append(Vector3(randf_range(0.5, 1.3), randf_range(0.5, 1.2), randf_range(0.8, 2.2)))

	var tw := mmi.create_tween()
	tw.bind_node(mmi)
	var update_shards := func(t: float) -> void:
		if not is_instance_valid(mmi) or not is_instance_valid(mat) or not is_instance_valid(mm):
			return
		var e := ease(t, 0.55)
		var shrink := 1.0 - smoothstep(0.45, 1.0, t)
		mat.albedo_color.a = clampf(1.0 - smoothstep(0.35, 1.0, t), 0.0, 1.0)
		for i in range(shard_count):
			var pos: Vector3 = starts[i] + vels[i] * (e * duration * 1.4)
			var sc: Vector3 = scales[i] * maxf(shrink, 0.01)
			mm.set_instance_transform(i, Transform3D(basis_align * Basis.from_scale(sc), pos))
	tw.tween_method(update_shards, 0.0, 1.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(mmi):
			mmi.queue_free()
	)
	return mmi

## Executa AfterImageBlink usando snapshots capturados ANTES do teleporte.
## Separa explicitamente move_dir (start -> end) de dissipate_dir (pode ser +move_dir ou -move_dir).
static func play_afterimage_blink_from_snapshots(
	origin_snapshots: Array[Dictionary],
	live_meshes: Array,
	start_pos: Vector3,
	end_pos: Vector3,
	ghost_count: int = 2,
	ghost_duration: float = 0.46,
	settle_duration: float = 0.20,
	strength: float = 1.28,
	dissipate_sign: float = 1.0,
	spawn_shards: bool = true,
	parent_node: Node = null,
	opts: Dictionary = {}
) -> void:
	var host := _resolve_host(live_meshes[0] if not live_meshes.is_empty() else null, parent_node)
	if host == null:
		return

	var delta_vec := end_pos - start_pos
	var move_dir := delta_vec.normalized() if delta_vec.length_squared() > 0.0001 else Vector3.RIGHT
	var dissipate_dir := move_dir * (1.0 if dissipate_sign >= 0.0 else -1.0)
	var count := maxi(ghost_count, 1)

	for snap in origin_snapshots:
		for g_idx in range(count):
			var frac := float(g_idx) / float(count) * 0.62
			var world_off := delta_vec * frac
			var g_dur := ghost_duration * (1.0 - frac * 0.22)
			var init_dis := lerpf(0.14, 0.34, frac)
			spawn_ghost_from_snapshot(snap, dissipate_dir, g_dur, strength, host, world_off, init_dis, opts)
		if spawn_shards:
			var baked_m: Mesh = snap.get("mesh")
			if baked_m != null:
				spawn_independent_shards(
					snap.get("transform", Transform3D.IDENTITY),
					baked_m.get_aabb(),
					dissipate_dir,
					snap.get("base_color", Color.WHITE),
					host,
					18,
					ghost_duration * 0.9
				)

	for m in live_meshes:
		if m is MeshInstance3D and is_instance_valid(m):
			apply_arrival_settle(m, dissipate_dir, settle_duration, strength * 0.80, opts)

static func apply_arrival_settle(
	mesh: MeshInstance3D,
	dissipate_dir: Vector3,
	duration: float = 0.20,
	strength: float = 0.85,
	opts: Dictionary = {}
) -> void:
	if mesh == null or not is_instance_valid(mesh) or mesh.mesh == null:
		return
	clear_character_smear(mesh)

	var d := dissipate_dir.normalized() if dissipate_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var aabb: AABB = mesh.mesh.get_aabb()
	var state := {"shaders": [], "originals": [], "tween": null}

	if mesh.material_override != null:
		var orig := mesh.material_override
		var sm := _make_blink_mat(orig, d, aabb, strength, 0.52, opts)
		mesh.material_override = sm
		state["shaders"].append(sm)
		state["originals"].append(["override", orig])
	else:
		for i in range(mesh.mesh.get_surface_count()):
			var orig_ov: Material = mesh.get_surface_override_material(i)
			var orig: Material = orig_ov if orig_ov != null else mesh.mesh.surface_get_material(i)
			var sm := _make_blink_mat(orig, d, aabb, strength, 0.52, opts)
			mesh.set_surface_override_material(i, sm)
			state["shaders"].append(sm)
			state["originals"].append(["surface", i, orig_ov])

	var tw := mesh.create_tween()
	tw.bind_node(mesh)
	state["tween"] = tw
	mesh.set_meta("smear_state", state)
	var setter := func(t: float) -> void:
		var s := lerpf(strength, 0.0, ease(t, 0.42))
		var dis := lerpf(0.60, 0.0, ease(t, 0.50))
		for sm in state["shaders"]:
			if is_instance_valid(sm):
				sm.set_shader_parameter("blink_stretch", s)
				sm.set_shader_parameter("dissolve", dis)
	tw.tween_method(setter, 0.0, 1.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(mesh):
			clear_character_smear(mesh)
	)

# ============================================================================
# FAMÍLIA 3 — ECHO PHASE (Jitter horizontal + Multi-Echo Layers + Espinhos)
# ============================================================================
static func _spawn_echo_layer_ghost(
	snap: Dictionary,
	dissipate_dir: Vector3,
	duration: float,
	spike_strength: float,
	offset_world: Vector3,
	alpha_peak: float,
	seed_val: float,
	parent_node: Node,
	opts: Dictionary
) -> void:
	if parent_node == null or not is_instance_valid(parent_node):
		return
	var baked: Mesh = snap.get("mesh")
	if baked == null:
		return

	var ghost := MeshInstance3D.new()
	ghost.mesh = baked
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(ghost)
	var xf: Transform3D = snap.get("transform", Transform3D.IDENTITY)
	xf.origin += offset_world
	ghost.global_transform = xf
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ghost.reset_physics_interpolation()

	var aabb := baked.get_aabb()
	var shaders: Array[ShaderMaterial] = []
	var mats: Array = snap.get("materials", [])
	if bool(snap.get("is_override", false)) and not mats.is_empty():
		var sm := _make_echo_mat(mats[0], dissipate_dir, aabb, 0.22, spike_strength, alpha_peak, seed_val, opts)
		ghost.material_override = sm
		shaders.append(sm)
	else:
		for i in range(baked.get_surface_count()):
			var orig: Material = mats[i] if i < mats.size() else null
			var sm := _make_echo_mat(orig, dissipate_dir, aabb, 0.22, spike_strength, alpha_peak, seed_val, opts)
			ghost.set_surface_override_material(i, sm)
			shaders.append(sm)

	var start_origin := xf.origin
	var tw := ghost.create_tween()
	tw.bind_node(ghost)
	var update_fn := func(t: float) -> void:
		if not is_instance_valid(ghost):
			return
		ghost.global_position = start_origin + dissipate_dir * (t * 0.35)
		var p := lerpf(0.22, 1.0, ease(t, 0.75))
		var a := alpha_peak * (1.0 - smoothstep(0.15, 1.0, t))
		for sm in shaders:
			if is_instance_valid(sm):
				sm.set_shader_parameter("echo_progress", p)
				sm.set_shader_parameter("layer_alpha", a)
	tw.tween_method(update_fn, 0.0, 1.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ghost):
			ghost.queue_free()
	)

static func play_echo_phase(
	meshes: Array,
	dissipate_dir: Vector3,
	out_duration: float = 0.24,
	in_duration: float = 0.24,
	spike_strength: float = 1.12,
	on_midpoint: Callable = Callable(),
	echo_layers: int = 2,
	parent_node: Node = null,
	opts: Dictionary = {}
) -> void:
	var valid_meshes: Array[MeshInstance3D] = []
	for m in meshes:
		if m is MeshInstance3D and is_instance_valid(m) and m.mesh != null:
			valid_meshes.append(m)
	if valid_meshes.is_empty():
		return

	var host := _resolve_host(valid_meshes[0], parent_node)
	var d := dissipate_dir.normalized() if dissipate_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var origin_snaps := capture_pose_snapshots(valid_meshes)
	var all_shaders: Array[ShaderMaterial] = []

	for snap in origin_snaps:
		for k in range(echo_layers):
			var sign_dir := -1.0 if (k % 2 == 0) else 1.0
			var off := d * (sign_dir * (0.18 + 0.14 * float(k)))
			_spawn_echo_layer_ghost(
				snap, d, out_duration * 1.35, spike_strength * 1.15,
				off, 0.42 / float(k + 1), 17.3 * float(k + 1), host, opts
			)

	for mesh in valid_meshes:
		clear_character_smear(mesh)
		var aabb: AABB = mesh.mesh.get_aabb()
		var state := {"shaders": [], "originals": [], "tween": null}
		if mesh.material_override != null:
			var orig := mesh.material_override
			var sm := _make_echo_mat(orig, d, aabb, 0.0, spike_strength, 1.0, 0.0, opts)
			mesh.material_override = sm
			state["shaders"].append(sm)
			all_shaders.append(sm)
			state["originals"].append(["override", orig])
		else:
			for i in range(mesh.mesh.get_surface_count()):
				var orig_ov: Material = mesh.get_surface_override_material(i)
				var orig: Material = orig_ov if orig_ov != null else mesh.mesh.surface_get_material(i)
				var sm := _make_echo_mat(orig, d, aabb, 0.0, spike_strength, 1.0, 0.0, opts)
				mesh.set_surface_override_material(i, sm)
				state["shaders"].append(sm)
				all_shaders.append(sm)
				state["originals"].append(["surface", i, orig_ov])
		mesh.set_meta("smear_state", state)

	var tw := valid_meshes[0].create_tween()
	tw.bind_node(valid_meshes[0])
	for mesh in valid_meshes:
		var st: Dictionary = mesh.get_meta("smear_state")
		st["tween"] = tw

	var set_progress := func(p: float) -> void:
		for sm in all_shaders:
			if is_instance_valid(sm):
				sm.set_shader_parameter("echo_progress", p)

	tw.tween_method(set_progress, 0.0, 1.0, out_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if on_midpoint.is_valid():
		tw.tween_callback(on_midpoint)
	tw.tween_method(set_progress, 1.0, 0.0, in_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		for mesh in valid_meshes:
			if is_instance_valid(mesh):
				clear_character_smear(mesh)
	)

# ============================================================================
# BÔNUS — Rastro Vertical no Chão + Anime Flash-Step
# ============================================================================
static func spawn_ground_wake_ribbon(
	start_pos: Vector3,
	end_pos: Vector3,
	parent_node: Node,
	height: float = 0.85,
	duration: float = 0.36,
	tip_color: Color = Color(0.55, 0.92, 1.0)
) -> MeshInstance3D:
	if parent_node == null or not is_instance_valid(parent_node):
		return null
	var flat_start := Vector3(start_pos.x, start_pos.y + 0.03, start_pos.z)
	var flat_end := Vector3(end_pos.x, end_pos.y + 0.03, end_pos.z)
	if flat_end.distance_to(flat_start) < 0.15:
		return null

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var p0 := flat_start.lerp(flat_end, u0)
		var p1 := flat_start.lerp(flat_end, u1)
		var up := Vector3(0.0, height, 0.0)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p1 + up)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p1 + up)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p0 + up)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = RIBBON_SHADER
	mat.set_shader_parameter("tip_color", tip_color)
	mat.set_shader_parameter("progress", 0.0)
	mi.material_override = mat
	parent_node.add_child(mi)

	var tw := mi.create_tween()
	tw.bind_node(mi)
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("progress", v)
	, 0.0, 1.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(mi):
			mi.queue_free()
	)
	return mi

static func play_anime_flash_step_from_snapshots(
	origin_snapshots: Array[Dictionary],
	live_meshes: Array,
	start_pos: Vector3,
	end_pos: Vector3,
	parent_node: Node,
	energy_color: Color = Color(0.45, 0.92, 1.0),
	ghost_count: int = 3,
	dissipate_sign: float = 1.0
) -> void:
	var opts := {
		"energy_rim_strength": 1.65,
		"energy_rim_color": energy_color,
		"shard_drift": 0.85,
		"streak_up_tilt": 0.0,
	}
	play_afterimage_blink_from_snapshots(
		origin_snapshots, live_meshes, start_pos, end_pos,
		ghost_count, 0.50, 0.22, 1.38, dissipate_sign, true, parent_node, opts
	)
	spawn_ground_wake_ribbon(start_pos, end_pos, parent_node, 0.85, 0.40, energy_color)

static func clear_character_smear(mesh: MeshInstance3D) -> void:
	if mesh == null or not is_instance_valid(mesh) or not mesh.has_meta("smear_state"):
		return
	var state: Dictionary = mesh.get_meta("smear_state")
	mesh.remove_meta("smear_state")

	var tw = state.get("tween")
	if tw is Tween and tw.is_valid() and tw.is_running():
		tw.kill()

	for entry in state.get("originals", []):
		if entry[0] == "override":
			mesh.material_override = entry[1]
		else:
			mesh.set_surface_override_material(int(entry[1]), entry[2])

# ============================================================================
# EXTENSÃO BOLA — AfterImage Ghost + Lascas 3D + Eco para Arremessos/Impactos
# ============================================================================
static func spawn_ball_afterimage(
	ball_mesh: MeshInstance3D,
	dissipate_dir: Vector3,
	base_color: Color = Color(1.0, 0.541, 0.239),
	duration: float = 0.28,
	strength: float = 1.15,
	energy_color: Color = Color(1.0, 0.78, 0.35),
	parent_node: Node = null
) -> MeshInstance3D:
	if ball_mesh == null or not is_instance_valid(ball_mesh) or ball_mesh.mesh == null:
		return null
	var host := _resolve_host(ball_mesh, parent_node)
	if host == null:
		return null

	var d := dissipate_dir.normalized() if dissipate_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var ghost := MeshInstance3D.new()
	ghost.mesh = ball_mesh.mesh
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(ghost)
	ghost.global_transform = ball_mesh.global_transform
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ghost.reset_physics_interpolation()

	var aabb := ball_mesh.mesh.get_aabb()
	var mat := ShaderMaterial.new()
	mat.shader = BLINK_SHADER_UNSHADED
	mat.set_shader_parameter("base_albedo", Color(base_color.r, base_color.g, base_color.b, 1.0))
	mat.set_shader_parameter("dissipate_dir_world", d)
	mat.set_shader_parameter("blink_stretch", strength * 0.45)
	mat.set_shader_parameter("dissolve", 0.22)
	mat.set_shader_parameter("streak_up_tilt", 0.12)
	mat.set_shader_parameter("shard_density", 7.2)
	mat.set_shader_parameter("shard_drift", 0.55)
	mat.set_shader_parameter("noise_tex", shard_noise_tex())
	mat.set_shader_parameter("use_noise_tex", true)
	mat.set_shader_parameter("mesh_center", aabb.get_center())
	mat.set_shader_parameter("mesh_half_extents", (aabb.size * 0.5).max(Vector3(0.15, 0.15, 0.15)))
	mat.set_shader_parameter("energy_rim_color", energy_color)
	mat.set_shader_parameter("energy_rim_strength", 1.35)
	ghost.material_override = mat

	var tw := ghost.create_tween()
	tw.bind_node(ghost)
	var update_fn := func(t: float) -> void:
		if not is_instance_valid(ghost) or not is_instance_valid(mat):
			return
		mat.set_shader_parameter("blink_stretch", lerpf(strength * 0.45, strength * 1.35, ease(t, 0.55)))
		mat.set_shader_parameter("dissolve", lerpf(0.22, 1.0, ease(t, 1.25)))
	tw.tween_method(update_fn, 0.0, 1.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ghost):
			ghost.queue_free()
	)
	return ghost


static func apply_ball_burst_fx(
	ball_mesh: MeshInstance3D,
	move_dir: Vector3,
	speed: float,
	base_color: Color = Color(1.0, 0.541, 0.239),
	energy_color: Color = Color(1.0, 0.78, 0.35),
	parent_node: Node = null
) -> void:
	if ball_mesh == null or not is_instance_valid(ball_mesh) or ball_mesh.mesh == null:
		return
	var host := _resolve_host(ball_mesh, parent_node)
	if host == null:
		return
	var d := move_dir.normalized() if move_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var power := clampf(remap(speed, 12.0, 28.0, 0.75, 1.45), 0.75, 1.45)
	spawn_ball_afterimage(ball_mesh, -d, base_color, 0.26, 1.1 * power, energy_color, host)
	spawn_independent_shards(
		ball_mesh.global_transform,
		ball_mesh.mesh.get_aabb(),
		-d,
		energy_color,
		host,
		int(round(10.0 * power)),
		0.30,
		0.18
	)

# ============================================================================
# DODGE REFERENCE API — Vídeo 1 (AfterImageBlink) e Vídeo 2 (Echo Phase)
# Reproduz fielmente os efeitos dos vídeos de referência no dodge de qualquer
# personagem (modelo esquelético GLB ou bloco low-poly), preservando textura/cor
# original, sombra recortada no chão e limpeza garantida.
# ============================================================================

## Vídeo 1 (AfterImageBlink) — Origem:
## Congela a pose atual na origem, estica em lâminas horizontais recortadas
## (com sombra fragmentada no chão) e dissolve até restarem micro-lascas no ar.
## Retorna Array[Node] dos nós criados para limpeza segura em reset_for_match().
static func play_dodge_afterimage_origin(
	meshes: Array,
	move_dir: Vector3,
	parent_node: Node = null,
	duration: float = 0.48,
	strength: float = 1.15,
	opts: Dictionary = {},
	bake_pose: bool = true
) -> Array[Node]:
	var spawned: Array[Node] = []
	var valid: Array[MeshInstance3D] = []
	for m in meshes:
		if m is MeshInstance3D and is_instance_valid(m) and m.mesh != null:
			valid.append(m)
	if valid.is_empty():
		return spawned

	var host := _resolve_host(valid[0], parent_node)
	if host == null:
		return spawned

	var flat_dir := Vector3(move_dir.x, 0.0, move_dir.z)
	var d := flat_dir.normalized() if flat_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var snaps := capture_pose_snapshots(valid, bake_pose)

	var merged_opts := {
		"streak_up_tilt": 0.0,
		"height_shear": 0.0,
		"streak_elongation": 0.28,
		"shard_density": 6.4,
		"shard_drift": 0.52,
		"fleck_bias": 0.20,
		"directional_wipe": 0.42,
		"edge_darken": 0.24,
		"energy_rim_strength": 0.0,
	}
	for k in opts:
		merged_opts[k] = opts[k]

	var is_skinned := false
	for vm in valid:
		if vm.skin != null:
			is_skinned = true
			break

	for snap in snaps:
		# Força sombra recortada no chão (como no Vídeo 1)
		snap["cast_shadow"] = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var ghost := spawn_ghost_from_snapshot(
			snap, d, duration, strength, host, Vector3.ZERO, 0.14, merged_opts
		)
		if ghost != null:
			spawned.append(ghost)
		var baked_m: Mesh = snap.get("mesh")
		if baked_m != null:
			# Em malhas low-poly (blocos) gera mais lascas 3D independentes para leitura afiada;
			# em GLBs skinned gera um reforço sutil de micro-lascas soltas.
			var shard_n := 10 if is_skinned else 22
			var up_t := float(merged_opts.get("streak_up_tilt", 0.0))
			var mmi := spawn_independent_shards(
				snap.get("transform", Transform3D.IDENTITY),
				baked_m.get_aabb(),
				d,
				snap.get("base_color", Color.WHITE),
				host,
				shard_n,
				duration * 0.92,
				up_t
			)
			if mmi != null:
				spawned.append(mmi)
	return spawned


## Vídeo 1 (AfterImageBlink) — Chegada / Rematerialização:
## Materializa a malha viva a partir de cacos horizontais puxando de volta à forma sólida.
static func play_dodge_arrival_settle(
	meshes: Array,
	move_dir: Vector3,
	duration: float = 0.18,
	strength: float = 0.82,
	opts: Dictionary = {}
) -> void:
	var flat_dir := Vector3(move_dir.x, 0.0, move_dir.z)
	var d := flat_dir.normalized() if flat_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var merged_opts := {
		"streak_up_tilt": 0.0,
		"height_shear": 0.0,
		"streak_elongation": 0.30,
		"shard_density": 6.4,
		"shard_drift": 0.24,
		"fleck_bias": 0.16,
		"edge_darken": 0.22,
		"energy_rim_strength": 0.0,
	}
	for k in opts:
		merged_opts[k] = opts[k]
	for m in meshes:
		if m is MeshInstance3D and is_instance_valid(m) and m.mesh != null:
			apply_arrival_settle(m, d, duration, strength, merged_opts)


## Vídeo 2 (Echo Phase) — Saída:
## Spawna camadas fantasma deslocadas com jitter horizontal + espinhos na direção do dodge.
static func play_dodge_echo_departure(
	meshes: Array,
	move_dir: Vector3,
	parent_node: Node = null,
	duration: float = 0.36,
	spike_strength: float = 1.20,
	echo_layers: int = 2,
	opts: Dictionary = {},
	bake_pose: bool = true
) -> Array[Node]:
	var spawned: Array[Node] = []
	var valid: Array[MeshInstance3D] = []
	for m in meshes:
		if m is MeshInstance3D and is_instance_valid(m) and m.mesh != null:
			valid.append(m)
	if valid.is_empty():
		return spawned

	var host := _resolve_host(valid[0], parent_node)
	if host == null:
		return spawned

	var flat_dir := Vector3(move_dir.x, 0.0, move_dir.z)
	var d := flat_dir.normalized() if flat_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var snaps := capture_pose_snapshots(valid, bake_pose)

	var merged_opts := {
		"band_frequency": 28.0,
		"band_jitter": 0.30,
		"echo_tint_strength": 0.0,
	}
	for k in opts:
		merged_opts[k] = opts[k]

	for snap in snaps:
		for k in range(maxi(echo_layers, 1)):
			var sign_dir := -1.0 if (k % 2 == 0) else 1.0
			var off := d * (sign_dir * (0.14 + 0.14 * float(k)))
			var g := _spawn_echo_layer_ghost_ret(
				snap, d, duration, spike_strength,
				off, 0.65 / float(k + 1), 17.3 * float(k + 1), host, merged_opts
			)
			if g != null:
				spawned.append(g)
	return spawned


## Vídeo 2 (Echo Phase) — Chegada:
## Rematerializa a malha viva a partir de fatias horizontais e espinhos (echo_progress: 0.85 -> 0.0).
static func play_dodge_echo_arrival(
	meshes: Array,
	move_dir: Vector3,
	duration: float = 0.22,
	spike_strength: float = 1.15,
	opts: Dictionary = {}
) -> void:
	var valid: Array[MeshInstance3D] = []
	for m in meshes:
		if m is MeshInstance3D and is_instance_valid(m) and m.mesh != null:
			valid.append(m)
	if valid.is_empty():
		return

	var flat_dir := Vector3(move_dir.x, 0.0, move_dir.z)
	var d := flat_dir.normalized() if flat_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var merged_opts := {
		"band_frequency": 28.0,
		"band_jitter": 0.28,
		"echo_tint_strength": 0.0,
	}
	for k in opts:
		merged_opts[k] = opts[k]

	var all_shaders: Array[ShaderMaterial] = []
	for mesh in valid:
		clear_character_smear(mesh)
		var aabb: AABB = mesh.mesh.get_aabb()
		var state := {"shaders": [], "originals": [], "tween": null}
		if mesh.material_override != null:
			var orig := mesh.material_override
			var sm := _make_echo_mat(orig, -d, aabb, 0.82, spike_strength, 1.0, 7.1, merged_opts)
			mesh.material_override = sm
			state["shaders"].append(sm)
			all_shaders.append(sm)
			state["originals"].append(["override", orig])
		else:
			for i in range(mesh.mesh.get_surface_count()):
				var orig_ov: Material = mesh.get_surface_override_material(i)
				var orig: Material = orig_ov if orig_ov != null else mesh.mesh.surface_get_material(i)
				var sm := _make_echo_mat(orig, -d, aabb, 0.82, spike_strength, 1.0, 7.1, merged_opts)
				mesh.set_surface_override_material(i, sm)
				state["shaders"].append(sm)
				all_shaders.append(sm)
				state["originals"].append(["surface", i, orig_ov])
		mesh.set_meta("smear_state", state)

	var tw := valid[0].create_tween()
	tw.bind_node(valid[0])
	for mesh in valid:
		var st: Dictionary = mesh.get_meta("smear_state")
		st["tween"] = tw
	var set_p := func(p: float) -> void:
		for sm in all_shaders:
			if is_instance_valid(sm):
				sm.set_shader_parameter("echo_progress", p)
	tw.tween_method(set_p, 0.82, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		for mesh in valid:
			if is_instance_valid(mesh):
				clear_character_smear(mesh)
	)


static func _spawn_echo_layer_ghost_ret(
	snap: Dictionary,
	dissipate_dir: Vector3,
	duration: float,
	spike_strength: float,
	offset_world: Vector3,
	alpha_peak: float,
	seed_val: float,
	parent_node: Node,
	opts: Dictionary
) -> MeshInstance3D:
	if parent_node == null or not is_instance_valid(parent_node):
		return null
	var baked: Mesh = snap.get("mesh")
	if baked == null:
		return null

	var ghost := MeshInstance3D.new()
	ghost.mesh = baked
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(ghost)
	var xf: Transform3D = snap.get("transform", Transform3D.IDENTITY)
	xf.origin += offset_world
	ghost.global_transform = xf
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ghost.reset_physics_interpolation()

	var aabb := baked.get_aabb()
	var shaders: Array[ShaderMaterial] = []
	var mats: Array = snap.get("materials", [])
	if bool(snap.get("is_override", false)) and not mats.is_empty():
		var sm := _make_echo_mat(mats[0], dissipate_dir, aabb, 0.18, spike_strength, alpha_peak, seed_val, opts)
		ghost.material_override = sm
		shaders.append(sm)
	else:
		for i in range(baked.get_surface_count()):
			var orig: Material = mats[i] if i < mats.size() else null
			var sm := _make_echo_mat(orig, dissipate_dir, aabb, 0.18, spike_strength, alpha_peak, seed_val, opts)
			ghost.set_surface_override_material(i, sm)
			shaders.append(sm)

	var start_origin := xf.origin
	var tw := ghost.create_tween()
	tw.bind_node(ghost)
	var update_fn := func(t: float) -> void:
		if not is_instance_valid(ghost):
			return
		ghost.global_position = start_origin + dissipate_dir * (t * 0.42)
		var p := lerpf(0.18, 1.0, ease(t, 0.72))
		var a := alpha_peak * (1.0 - smoothstep(0.12, 1.0, t))
		for sm in shaders:
			if is_instance_valid(sm):
				sm.set_shader_parameter("echo_progress", p)
				sm.set_shader_parameter("layer_alpha", a)
	tw.tween_method(update_fn, 0.0, 1.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ghost):
			ghost.queue_free()
	)
	return ghost
