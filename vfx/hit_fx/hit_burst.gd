extends Node3D

## Hit FX 3D v3 (THERION):
## - Superficie 3D com relevo (8 frames unicos / 16 slots / 260 ms), sem Sprite3D/billboard
## - Colar de onda de choque conico 3D volumetrico alinhado ao eixo do impacto (+ eco no KO)
## - Faiscas balisticas 3D (MultiMeshInstance3D de agulhas losango com gravidade/arrasto)
## - 4 ImpactTiers (LIGHT, NORMAL, HEAVY, KO) com paleta, escala, anel e faiscas proprios
## - Deriva direcional de recuo + squash-and-stretch + micro-hold sincronizado ao hitstop
## - OmniLight3D local fotossegura (alcance 3.4 m, decaimento suave sem flash de tela cheia)
## - Prewarm de shaders para eliminar engasgo no primeiro impacto

signal finished

enum ImpactTier { LIGHT, NORMAL, HEAVY, KO }

const UNIQUE_FRAMES := 8
const SLOT_COUNT := 16
const DURATION := 0.26
const LIFETIME := 0.32
const FADE_START := 0.195

const MESHES := [
	preload("res://vfx/hit_fx/meshes/hit_00.res"),
	preload("res://vfx/hit_fx/meshes/hit_01.res"),
	preload("res://vfx/hit_fx/meshes/hit_02.res"),
	preload("res://vfx/hit_fx/meshes/hit_03.res"),
	preload("res://vfx/hit_fx/meshes/hit_04.res"),
	preload("res://vfx/hit_fx/meshes/hit_05.res"),
	preload("res://vfx/hit_fx/meshes/hit_06.res"),
	preload("res://vfx/hit_fx/meshes/hit_07.res"),
]
const TEXS := [
	preload("res://vfx/hit_fx/frames3d/hit_00.png"),
	preload("res://vfx/hit_fx/frames3d/hit_01.png"),
	preload("res://vfx/hit_fx/frames3d/hit_02.png"),
	preload("res://vfx/hit_fx/frames3d/hit_03.png"),
	preload("res://vfx/hit_fx/frames3d/hit_04.png"),
	preload("res://vfx/hit_fx/frames3d/hit_05.png"),
	preload("res://vfx/hit_fx/frames3d/hit_06.png"),
	preload("res://vfx/hit_fx/frames3d/hit_07.png"),
]
const SLOT_MESH := [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7]
const SLOT_DURATION := [
	0.01, 0.01, 0.02, 0.02, 0.01, 0.01, 0.02, 0.02,
	0.02, 0.02, 0.01, 0.01, 0.02, 0.02, 0.02, 0.02,
]

const EXTRUDED_SHADER: Shader = preload("res://vfx/hit_fx/hit_extruded.gdshader")
const SHOCK_RING_SHADER: Shader = preload("res://vfx/hit_fx/hit_shock_ring.gdshader")

static var _cached_ring_mesh: ArrayMesh = null
static var _cached_spark_mesh: ArrayMesh = null
static var _prewarmed := false

var _mesh_instance: MeshInstance3D
var _mat: ShaderMaterial

var _shock_ring: MeshInstance3D
var _ring_mat: ShaderMaterial
var _shock_ring_echo: MeshInstance3D
var _ring_echo_mat: ShaderMaterial

var _sparks_mmi: MultiMeshInstance3D
var _sparks_mm: MultiMesh
var _spark_mat: StandardMaterial3D
var _spark_data: Array[Dictionary] = []

var _pulse_light: OmniLight3D
var _light_base_energy := 1.45

var _time := 0.0
var _raw_time := 0.0
var _slot := -1
var _current_frame := -1
var _started := false
var _face_camera := false
var _impact_dir := Vector3.ZERO
var _spawn_origin := Vector3.ZERO
var _origin_captured := false
var _roll_rad := 0.0
var _power_scale := 1.0
var _heavy_hit := false
var _tier: int = ImpactTier.NORMAL
var _hitstop_hold := 0.0
var _recoil_drift := 0.22


func _ready() -> void:
	top_level = true
	_roll_rad = randf_range(-PI, PI)
	_build()
	_start()


## Pre-aquece os shaders 3D fora da tela por 2 frames para eliminar hitch no 1o impacto.
static func prewarm_shaders(host: Node) -> void:
	if _prewarmed or host == null or not is_instance_valid(host):
		return
	_prewarmed = true
	var packed := load("res://vfx/hit_fx/hit_burst.tscn") as PackedScene
	if packed == null:
		return
	var warm := packed.instantiate() as Node3D
	if warm == null:
		return
	warm.name = "HitBurstPrewarm"
	warm.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(warm)
	warm.global_position = Vector3(0.0, -120.0, 0.0)
	warm.scale = Vector3.ONE * 0.01
	warm.set_process(false)
	var tree := host.get_tree()
	if tree != null:
		var tw := warm.create_tween()
		tw.bind_node(warm)
		tw.tween_interval(0.05)
		tw.tween_callback(warm.queue_free)
	else:
		warm.queue_free()


func get_slot_count() -> int:
	return SLOT_COUNT


func get_unique_frame_count() -> int:
	return UNIQUE_FRAMES


func get_duration() -> float:
	return DURATION


func get_slot_frame(slot: int) -> int:
	return int(SLOT_MESH[clampi(slot, 0, SLOT_COUNT - 1)])


func get_mesh_instance() -> MeshInstance3D:
	return _mesh_instance


func get_shock_ring() -> MeshInstance3D:
	return _shock_ring


func get_sparks_instance() -> MultiMeshInstance3D:
	return _sparks_mmi


func get_pulse_light() -> OmniLight3D:
	return _pulse_light


func get_power_scale() -> float:
	return _power_scale


func get_impact_tier() -> int:
	return _tier


## Classifica automaticamente o tier de impacto com base no dano, velocidade e KO letal.
static func resolve_tier(damage: float, speed: float, is_ko: bool = false) -> int:
	if is_ko or damage >= 38.0:
		return ImpactTier.KO
	if damage >= 26.0 or speed >= 26.0:
		return ImpactTier.HEAVY
	if damage <= 15.0 and speed < 17.0:
		return ImpactTier.LIGHT
	return ImpactTier.NORMAL


## Define um breve congelamento no pico inicial sincronizado com o hitstop da partida.
func set_hitstop_hold(seconds: float) -> void:
	_hitstop_hold = clampf(seconds, 0.0, 0.08)


## Compatibilidade com v2: configura escala e modo pesado.
func configure_impact(power_scale: float = 1.0, heavy: bool = false, custom_roll: float = NAN) -> void:
	var tier := ImpactTier.HEAVY if heavy else (ImpactTier.LIGHT if power_scale < 0.90 else ImpactTier.NORMAL)
	configure_tier(tier, power_scale, custom_roll)


## Configura todos os 4 sistemas visuais (Relevo, Anel Conico, Faiscas 3D, Luz Local) pelo tier.
func configure_tier(tier: int, power_scale_override: float = -1.0, custom_roll: float = NAN) -> void:
	_tier = clampi(tier, ImpactTier.LIGHT, ImpactTier.KO)
	_heavy_hit = _tier == ImpactTier.HEAVY or _tier == ImpactTier.KO
	if not is_nan(custom_roll):
		_roll_rad = custom_roll

	var core_c := Color(1.0, 0.995, 0.98)
	var bevel_c := Color(0.80, 0.87, 0.95)
	var rim_c := Color(1.0, 0.98, 0.92)
	var ring_edge_c := Color(0.76, 0.90, 1.0)
	var light_c := Color(0.95, 0.97, 1.0)
	var shade_str := 0.38
	var rim_str := 0.42
	var boost := 1.12
	var chroma := 0.0020
	var ring_chroma := 0.22
	var default_scale := 1.0
	var spark_count := 10

	match _tier:
		ImpactTier.LIGHT:
			default_scale = 0.85
			bevel_c = Color(0.76, 0.86, 0.94)
			ring_edge_c = Color(0.74, 0.88, 0.98)
			_light_base_energy = 1.05
			chroma = 0.0012
			ring_chroma = 0.10
			spark_count = 8
			_recoil_drift = 0.14
		ImpactTier.NORMAL:
			default_scale = 1.00
			_light_base_energy = 1.45
			spark_count = 10
			_recoil_drift = 0.20
		ImpactTier.HEAVY:
			default_scale = 1.24
			core_c = Color(1.0, 0.985, 0.92)
			bevel_c = Color(1.0, 0.62, 0.24)
			rim_c = Color(1.0, 0.82, 0.34)
			ring_edge_c = Color(1.0, 0.66, 0.24)
			light_c = Color(1.0, 0.82, 0.52)
			shade_str = 0.52
			rim_str = 0.66
			boost = 1.24
			chroma = 0.0052
			ring_chroma = 0.45
			_light_base_energy = 1.95
			spark_count = 14
			_recoil_drift = 0.28
		ImpactTier.KO:
			default_scale = 1.42
			core_c = Color(1.0, 0.96, 0.92)
			bevel_c = Color(1.0, 0.33, 0.35)
			rim_c = Color(1.0, 0.55, 0.38)
			ring_edge_c = Color(1.0, 0.36, 0.42)
			light_c = Color(1.0, 0.54, 0.46)
			shade_str = 0.58
			rim_str = 0.78
			boost = 1.32
			chroma = 0.0075
			ring_chroma = 0.68
			_light_base_energy = 2.30
			spark_count = 18
			_recoil_drift = 0.34

	_power_scale = clampf(power_scale_override if power_scale_override > 0.0 else default_scale, 0.70, 1.55)

	if _mat != null:
		_mat.set_shader_parameter("core_color", core_c)
		_mat.set_shader_parameter("bevel_color", bevel_c)
		_mat.set_shader_parameter("rim_color", rim_c)
		_mat.set_shader_parameter("relief_shade_strength", shade_str)
		_mat.set_shader_parameter("rim_strength", rim_str)
		_mat.set_shader_parameter("core_boost", boost)
		_mat.set_shader_parameter("chroma_split", chroma)

	if _ring_mat != null:
		_ring_mat.set_shader_parameter("core_color", core_c)
		_ring_mat.set_shader_parameter("edge_color", ring_edge_c)
		_ring_mat.set_shader_parameter("chroma_strength", ring_chroma)
		_ring_mat.set_shader_parameter("spike_amp", 0.16 if _heavy_hit else 0.10)

	if _ring_echo_mat != null:
		_ring_echo_mat.set_shader_parameter("core_color", core_c)
		_ring_echo_mat.set_shader_parameter("edge_color", ring_edge_c)
		_ring_echo_mat.set_shader_parameter("chroma_strength", ring_chroma)
	if _shock_ring_echo != null:
		_shock_ring_echo.visible = (_tier == ImpactTier.KO)

	if _spark_mat != null:
		var spark_col := rim_c.lerp(Color.WHITE, 0.35)
		spark_col.a = 0.62
		_spark_mat.albedo_color = spark_col

	if _pulse_light != null:
		_pulse_light.light_color = light_c
		_pulse_light.light_energy = _light_base_energy
		_pulse_light.omni_range = 3.8 if _heavy_hit else 3.1

	_init_sparks(spark_count)
	_update_kinetic_transform()


func aim_along(impact_dir: Vector3) -> void:
	_face_camera = false
	if impact_dir.length_squared() < 0.0001:
		return
	_impact_dir = impact_dir.normalized()
	_capture_origin()
	_orient_front_along(-_impact_dir)
	_orient_shock_rings(_impact_dir)
	_init_sparks(_spark_data.size() if not _spark_data.is_empty() else 12)


func aim_at_camera(cam_pos: Vector3, track_every_frame: bool = false) -> void:
	_face_camera = track_every_frame
	_capture_origin()
	_orient_front_to(cam_pos)
	var fallback_dir := (global_position - cam_pos).normalized() if global_position.distance_squared_to(cam_pos) > 0.0001 else Vector3.FORWARD
	_orient_shock_rings(fallback_dir)


## Orientacao 3D hibrida travada no spawn:
## - ReliefBurst mistura 70% camera + 30% normal de impacto (preserva desenho do sprite + paralaxe)
## - Shockwave Ring 3D e Faiscas ficam 100% alinhados ao eixo real de impacto da bola!
func aim_impact_3d(cam_pos: Vector3, impact_dir: Vector3, impact_tilt: float = 0.30) -> void:
	_face_camera = false
	_capture_origin()
	var to_cam := cam_pos - global_position
	var cam_n := to_cam.normalized() if to_cam.length_squared() > 0.0001 else Vector3.BACK
	var desired_z := cam_n
	if impact_dir.length_squared() > 0.0001:
		_impact_dir = impact_dir.normalized()
		var back_impact := -_impact_dir
		if back_impact.dot(cam_n) < 0.0:
			back_impact = -back_impact
		desired_z = cam_n.lerp(back_impact, clampf(impact_tilt, 0.0, 0.65)).normalized()
		_orient_shock_rings(_impact_dir)
	else:
		_orient_shock_rings(-cam_n)
	_orient_front_along(desired_z)
	_init_sparks(_spark_data.size() if not _spark_data.is_empty() else 12)


func _capture_origin() -> void:
	_spawn_origin = global_position
	_origin_captured = true


func _orient_front_to(cam_pos: Vector3) -> void:
	var z := cam_pos - global_position
	if z.length_squared() < 0.0001:
		return
	_orient_front_along(z.normalized())


func _orient_front_along(front_dir: Vector3) -> void:
	var z := front_dir.normalized()
	var up := Vector3.UP
	if absf(z.dot(up)) > 0.98:
		up = Vector3.FORWARD
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	var b := Basis(x, y, z)
	if absf(_roll_rad) > 0.0001:
		b = b * Basis(Vector3.BACK, _roll_rad)
	global_basis = b


func _orient_shock_rings(axis_dir: Vector3) -> void:
	if _shock_ring == null:
		return
	var z := axis_dir.normalized() if axis_dir.length_squared() > 0.0001 else Vector3.FORWARD
	var up := Vector3.UP
	if absf(z.dot(up)) > 0.98:
		up = Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	var world_b := Basis(x, y, z)
	var local_b := global_basis.inverse() * world_b
	_shock_ring.basis = local_b
	if _shock_ring_echo != null:
		_shock_ring_echo.basis = local_b * Basis(Vector3.BACK, 0.55)


func _build() -> void:
	# 1) Superficie 3D com relevo (sprite extrusado principal)
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "ReliefBurst"
	_mat = ShaderMaterial.new()
	_mat.shader = EXTRUDED_SHADER
	_mat.set_shader_parameter("albedo_tex", TEXS[0])
	_mat.set_shader_parameter("fade", 1.0)
	_mat.render_priority = 18
	_mesh_instance.material_override = _mat
	_mesh_instance.mesh = MESHES[0]
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.extra_cull_margin = 3.0
	add_child(_mesh_instance)
	_mesh_instance.visible = false

	# 2) Colar Conico de Onda de Choque 3D (+ Eco no KO)
	var ring_mesh := _get_or_build_ring_mesh()
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = SHOCK_RING_SHADER
	_ring_mat.set_shader_parameter("progress", 0.0)
	_ring_mat.render_priority = 17
	_shock_ring = MeshInstance3D.new()
	_shock_ring.name = "ShockwaveRing3D"
	_shock_ring.mesh = ring_mesh
	_shock_ring.material_override = _ring_mat
	_shock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_ring.extra_cull_margin = 3.0
	add_child(_shock_ring)

	_ring_echo_mat = ShaderMaterial.new()
	_ring_echo_mat.shader = SHOCK_RING_SHADER
	_ring_echo_mat.set_shader_parameter("progress", 0.0)
	_ring_echo_mat.set_shader_parameter("spike_amp", 0.18)
	_ring_echo_mat.render_priority = 16
	_shock_ring_echo = MeshInstance3D.new()
	_shock_ring_echo.name = "ShockwaveRingEcho3D"
	_shock_ring_echo.mesh = ring_mesh
	_shock_ring_echo.material_override = _ring_echo_mat
	_shock_ring_echo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_ring_echo.extra_cull_margin = 3.5
	_shock_ring_echo.visible = false
	add_child(_shock_ring_echo)

	# 3) Faiscas Balisticas 3D (agulhas losango em MultiMeshInstance3D)
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spark_mat.albedo_color = Color(1.0, 0.99, 0.94, 0.62)
	_spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_sparks_mm = MultiMesh.new()
	_sparks_mm.transform_format = MultiMesh.TRANSFORM_3D
	_sparks_mm.mesh = _get_or_build_spark_mesh()
	_sparks_mm.instance_count = 0

	_sparks_mmi = MultiMeshInstance3D.new()
	_sparks_mmi.name = "KineticSparks3D"
	_sparks_mmi.multimesh = _sparks_mm
	_sparks_mmi.material_override = _spark_mat
	_sparks_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks_mmi.extra_cull_margin = 4.0
	add_child(_sparks_mmi)

	# 4) OmniLight3D local de impacto (fotossegura, alcance curto)
	_pulse_light = OmniLight3D.new()
	_pulse_light.name = "ImpactPulseLight"
	_pulse_light.light_color = Color(0.95, 0.97, 1.0)
	_pulse_light.light_energy = _light_base_energy
	_pulse_light.omni_range = 3.1
	_pulse_light.omni_attenuation = 1.6
	_pulse_light.shadow_enabled = false
	add_child(_pulse_light)

	_init_sparks(12)
	set_process(false)


func _init_sparks(count: int) -> void:
	_spark_data.clear()
	if _sparks_mm == null:
		return
	var n := clampi(count, 0, 24)
	_sparks_mm.instance_count = n
	if n == 0:
		return

	# Cone de dispersao centrado na direcao do impacto + hemisferio radial
	var fwd := _impact_dir.normalized() if _impact_dir.length_squared() > 0.0001 else Vector3.BACK
	var up := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := up.cross(fwd).normalized()
	var ortho_up := fwd.cross(right).normalized()

	for i in range(n):
		var ang := TAU * (float(i) / float(n)) + randf_range(-0.22, 0.22)
		var radial := right * cos(ang) + ortho_up * sin(ang)
		var cone_bias := randf_range(-0.35, 0.85)
		var dir := (radial + fwd * cone_bias).normalized()
		var spd := randf_range(3.6, 7.2) * _power_scale
		var length_s := randf_range(0.08, 0.20) * _power_scale
		var thick_s := randf_range(0.010, 0.022) * _power_scale
		_spark_data.append({
			"pos": dir * randf_range(0.05, 0.16),
			"vel": dir * spd,
			"len": length_s,
			"thick": thick_s,
			"life": randf_range(0.16, 0.28),
		})
	_update_sparks(0.0)


func _update_sparks(delta: float) -> void:
	if _sparks_mm == null or _spark_data.is_empty():
		return
	var inv_basis := global_basis.inverse()
	for i in range(_spark_data.size()):
		var s: Dictionary = _spark_data[i]
		var vel: Vector3 = s["vel"]
		var pos: Vector3 = s["pos"]
		if delta > 0.0:
			vel.y -= 9.5 * delta
			vel *= exp(-4.8 * delta)
			pos += vel * delta
			s["vel"] = vel
			s["pos"] = pos
		var life_frac := clampf(_raw_time / float(s["life"]), 0.0, 1.0)
		var shrink := 1.0 - life_frac * life_frac
		if shrink <= 0.01:
			_sparks_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		var local_pos := inv_basis * pos
		var local_vel := inv_basis * vel
		var dir := local_vel.normalized() if local_vel.length_squared() > 0.001 else Vector3.UP
		var ref_up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var x := ref_up.cross(dir).normalized()
		var y := dir.cross(x).normalized()
		var spd_stretch := clampf(vel.length() / 7.2, 0.45, 1.85)
		var b := Basis(x * (float(s["thick"]) * shrink), y * (float(s["thick"]) * shrink), dir * (float(s["len"]) * spd_stretch * shrink))
		_sparks_mm.set_instance_transform(i, Transform3D(b, local_pos))


static func _get_or_build_ring_mesh() -> ArrayMesh:
	if _cached_ring_mesh != null:
		return _cached_ring_mesh
	var segs := 40
	var r_inner := 0.48
	var r_outer := 0.92
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var a := u * TAU
		var ca := cos(a)
		var sa := sin(a)
		# Borda interna (y=0) e externa chanfrada para tras (y=1)
		verts.append(Vector3(ca * r_inner, sa * r_inner, 0.06))
		norms.append(Vector3(ca * 0.45, sa * 0.45, 0.89).normalized())
		uvs.append(Vector2(u, 0.0))

		verts.append(Vector3(ca * r_outer, sa * r_outer, -0.14))
		norms.append(Vector3(ca * 0.72, sa * 0.72, 0.69).normalized())
		uvs.append(Vector2(u, 1.0))

	for i in range(segs):
		var b0 := i * 2
		var b1 := b0 + 2
		indices.append_array([b0, b1, b0 + 1, b1, b1 + 1, b0 + 1])

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cached_ring_mesh = m
	return m


static func _get_or_build_spark_mesh() -> ArrayMesh:
	if _cached_spark_mesh != null:
		return _cached_spark_mesh
	# Agulha 3D losango (octaedro alongado no eixo +Z)
	var verts := PackedVector3Array([
		Vector3(0.0, 0.0, 0.65),   # 0: ponta frontal
		Vector3(0.0, 0.0, -0.35),  # 1: cauda traseira
		Vector3(0.5, 0.0, 0.0),    # 2: direita
		Vector3(0.0, 0.5, 0.0),    # 3: topo
		Vector3(-0.5, 0.0, 0.0),   # 4: esquerda
		Vector3(0.0, -0.5, 0.0),   # 5: base
	])
	var indices := PackedInt32Array([
		0, 2, 3,  0, 3, 4,  0, 4, 5,  0, 5, 2,
		1, 3, 2,  1, 4, 3,  1, 5, 4,  1, 2, 5,
	])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cached_spark_mesh = m
	return m


func _start() -> void:
	if _started:
		return
	_started = true
	_time = 0.0
	_raw_time = 0.0
	_slot = -1
	_current_frame = -1
	_mesh_instance.visible = true
	_apply_slot(0)
	_update_kinetic_transform()
	set_process(true)


func _process(delta: float) -> void:
	if not _started:
		return
	_raw_time += delta

	# Micro-hold opcional sincronizado ao hitstop: segura o pico do frame 0/1 sem bloquear auto-free
	var effective_delta := delta
	if _hitstop_hold > 0.0:
		var hold_consume := minf(_hitstop_hold, delta)
		_hitstop_hold -= hold_consume
		effective_delta = maxf(0.0, delta - hold_consume)
	_time += effective_delta

	if _face_camera:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_orient_front_to(cam.global_position)

	# Deriva direcional de recuo acoplada ao eixo do impacto
	if _origin_captured and _impact_dir.length_squared() > 0.0001:
		var drift_u := clampf(_raw_time / DURATION, 0.0, 1.0)
		var drift_ease := 1.0 - pow(1.0 - drift_u, 2.2)
		global_position = _spawn_origin + _impact_dir * (_recoil_drift * drift_ease)

	# Atualiza faiscas 3D balisticas, anel conico e luz local
	_update_sparks(delta)
	if _ring_mat != null:
		var ring_p := clampf(_raw_time / (DURATION * 0.96), 0.0, 1.0)
		_ring_mat.set_shader_parameter("progress", ring_p)
		_shock_ring.scale = Vector3.ONE * (_power_scale * 0.60)
		_shock_ring.visible = ring_p < 0.995
	if _ring_echo_mat != null and _tier == ImpactTier.KO:
		var echo_p := clampf((_raw_time - 0.045) / (DURATION * 0.98), 0.0, 1.0)
		_ring_echo_mat.set_shader_parameter("progress", echo_p)
		_shock_ring_echo.scale = Vector3.ONE * (_power_scale * 0.78)
		_shock_ring_echo.visible = _raw_time >= 0.045 and echo_p < 0.995
	if _pulse_light != null:
		var l_u := clampf(_raw_time / 0.135, 0.0, 1.0)
		_pulse_light.light_energy = _light_base_energy * (1.0 - l_u) * (1.0 - l_u)
		_pulse_light.visible = l_u < 0.99

	if _raw_time >= LIFETIME + 0.04 and _time >= LIFETIME:
		finished.emit()
		queue_free()
		return
	if _time >= LIFETIME:
		finished.emit()
		queue_free()
		return
	if _time >= DURATION:
		_mesh_instance.visible = false
		return

	var acc := 0.0
	var slot := SLOT_COUNT - 1
	for i in range(SLOT_COUNT):
		acc += SLOT_DURATION[i]
		if _time < acc:
			slot = i
			break
	if slot != _slot:
		_apply_slot(slot)

	_update_kinetic_transform()

	var fade_val := 1.0
	if _time > FADE_START:
		var ft := clampf((_time - FADE_START) / maxf(DURATION - FADE_START, 0.001), 0.0, 1.0)
		fade_val = 1.0 - ft * ft
	_mat.set_shader_parameter("fade", fade_val)


func _update_kinetic_transform() -> void:
	if _mesh_instance == null:
		return
	var u := clampf(_time / DURATION, 0.0, 1.0)
	# Squash inicial leve no eixo Y + estalo elastico XY
	var xy_scale := 1.0
	var squash_ratio := 1.0
	if u < 0.22:
		var k := ease(u / 0.22, 0.45)
		xy_scale = lerpf(0.76, 1.10, k)
		squash_ratio = lerpf(0.88, 1.04, k)
	elif u < 0.50:
		xy_scale = lerpf(1.10, 1.02, (u - 0.22) / 0.28)
		squash_ratio = lerpf(1.04, 1.0, (u - 0.22) / 0.28)
	else:
		xy_scale = lerpf(1.02, 1.15, (u - 0.50) / 0.50)

	var z_scale := 1.0
	if u < 0.26:
		z_scale = lerpf(0.72, 1.40, ease(u / 0.26, 0.4))
	else:
		z_scale = lerpf(1.40, 0.84, (u - 0.26) / 0.74)

	_mesh_instance.scale = Vector3(
		xy_scale * _power_scale * (2.0 - squash_ratio),
		xy_scale * _power_scale * squash_ratio,
		z_scale * _power_scale
	)
	if _mat != null:
		var punch := sin(clampf(u / 0.28, 0.0, 1.0) * PI) * (0.14 if _heavy_hit else 0.07)
		_mat.set_shader_parameter("punch_expand", punch)


func _apply_slot(slot: int) -> void:
	_slot = slot
	var frame: int = SLOT_MESH[slot]
	if frame != _current_frame:
		_current_frame = frame
		_mesh_instance.mesh = MESHES[frame]
		_mat.set_shader_parameter("albedo_tex", TEXS[frame])
