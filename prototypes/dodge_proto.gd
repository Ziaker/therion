extends Node3D

## Protótipo de esquiva do Mummy com os efeitos de smear novos.
## Roda isolado do jogo: Godot ... res://prototypes/dodge_proto.tscn -- --dodge-variant=1
## Variantes:
##   1 = Passo Fantasma  (afterimage blink: fantasmas + lascas)
##   2 = Fase Eco        (echo phase: camadas de eco, juke em dois tempos)
##   3 = Passada Mangá   (manga smear no corpo + rastro no chão)

const MUMMY_SCENE := preload("res://assets/tact_units/glb/Tact_Mummy.glb")

const VARIANTS := {
	1: {
		"title": "DODGE 01 — PASSO FANTASMA",
		"sub": "sumiço 0,20 s no burst inicial · freada dinâmica por atrito (~2,1 m total) · efeito horizontal na origem · i-frames 0,30 s",
		"accent": Color("#7dd3c0"),
	},
	2: {
		"title": "DODGE 02 — FASE ECO",
		"sub": "echo phase · 1 camada · deslocamento 1,4 m · i-frames propostos 0,45 s",
		"accent": Color("#b9a7ff"),
	},
	3: {
		"title": "DODGE 03 — PASSADA MANGÁ",
		"sub": "manga smear no corpo · dash 1,65 m em 0,14 s · i-frames propostos 0,26 s",
		"accent": Color("#ffb08f"),
	},
}

var variant := 1
var camera: Camera3D
var mummy: Node3D
var mummy_ap: AnimationPlayer
var mummy_meshes: Array = []
var ball: MeshInstance3D
var label_title: Label
var label_sub: Label
var counter: Label

var m_start := Vector3.ZERO
var m_visual_offset := Vector3.ZERO
var m_yaw := 0.0
var right := Vector3.RIGHT
var forward := Vector3.FORWARD
var idle_name := ""

func _ready() -> void:
	variant = _variant_from_args()
	_build_world()
	_build_mummy()
	_build_ball()
	_build_ui()
	await get_tree().process_frame
	_apply_variant_labels()
	_run()

func _variant_from_args() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodge-variant="):
			return clampi(int(a.split("=")[1]), 1, 3)
	return 1

# ============================================================
# CENA
# ============================================================
func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#081216")
	sky_mat.sky_horizon_color = Color("#1c3032")
	sky_mat.ground_bottom_color = Color("#070a0e")
	sky_mat.ground_horizon_color = Color("#142224")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.45
	e.glow_bloom = 0.12
	env.environment = e
	add_child(env)

	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(18.0, 11.0)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#241d19")
	fm.roughness = 0.94
	fm.metallic = 0.0
	floor_mi.material_override = fm
	add_child(floor_mi)

	# linhas da quadra
	_court_line(Vector3(0, 0.012, -5.0), Vector3(16.0, 0.02, 0.035))
	_court_line(Vector3(0, 0.012, 5.0), Vector3(16.0, 0.02, 0.035))
	_court_line(Vector3(-8.0, 0.012, 0), Vector3(0.035, 0.02, 10.0))
	_court_line(Vector3(8.0, 0.012, 0), Vector3(0.035, 0.02, 10.0))
	_court_line(Vector3(0, 0.012, 0), Vector3(0.035, 0.02, 10.0))
	_court_line(Vector3(-3.6, 0.012, 0), Vector3(0.028, 0.02, 10.0))
	_court_line(Vector3(3.6, 0.012, 0), Vector3(0.028, 0.02, 10.0))

	# blocos de fundo, como no jogo
	_block(Vector3(-6.2, 0.40, -5.0), Color("#2f8f83"), 6.0)
	_block(Vector3(6.0, 0.40, -5.1), Color("#c65f3e"), -8.0)
	_block(Vector3(0.2, 0.32, -6.0), Color("#c65f3e"), 14.0)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-54, -34, 0)
	key.light_color = Color("#ffe1c2")
	key.light_energy = 0.95
	key.shadow_enabled = true
	add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(3.0, 3.0, 3.5)
	rim.light_color = Color("#62c4b5")
	rim.light_energy = 4.5
	rim.omni_range = 9.0
	add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-4.0, 2.2, 1.0)
	fill.light_color = Color("#ff9a6a")
	fill.light_energy = 1.8
	fill.omni_range = 7.0
	add_child(fill)

	camera = Camera3D.new()
	camera.fov = 44.0
	camera.position = Vector3(3.8, 2.4, 5.2)
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	camera.current = true

func _update_camera_basis() -> void:
	right = camera.global_basis.x
	right.y = 0.0
	right = right.normalized()
	forward = -camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()

func _court_line(pos: Vector3, size: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#f4f1de")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color("#f4f1de")
	mat.emission_energy_multiplier = 0.18
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _block(pos: Vector3, color: Color, yaw_deg: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.72, 0.72, 0.72)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_mummy() -> void:
	mummy = MUMMY_SCENE.instantiate()
	add_child(mummy)
	for node in mummy.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var m2 := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mi.set_surface_override_material(s, m2)
		mummy_meshes.append(mi)

	var aps := mummy.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		mummy_ap = aps[0] as AnimationPlayer
	if mummy_ap:
		for n in mummy_ap.get_animation_list():
			if "0137_00" in n:
				idle_name = n
				break
		if idle_name != "":
			var a := mummy_ap.get_animation(idle_name)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR
			mummy_ap.play(idle_name)

	m_start = Vector3.ZERO
	mummy.global_position = m_start

	# Centro visual do modelo (o GLB não tem o pivô exatamente no centro do corpo).
	var combined := AABB()
	var has_box := false
	for m in mummy_meshes:
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		if not has_box:
			combined = box
			has_box = true
		else:
			combined = combined.merge(box)
	if has_box:
		var c := combined.get_center()
		m_visual_offset = Vector3(c.x, 0.0, c.z)

	var chest := m_start + m_visual_offset + Vector3(0.0, 1.0, 0.0)
	camera.look_at(chest, Vector3.UP)
	camera.current = true
	_update_camera_basis()

	# A bola nasce no fundo, à esquerda do peito; o Mummy olha para ela.
	var ball_origin := m_start + m_visual_offset - right * 1.1 - forward * 4.6
	var to_ball := ball_origin - (m_start + m_visual_offset)
	to_ball.y = 0.0
	m_yaw = atan2(to_ball.x, to_ball.z)
	mummy.rotation.y = m_yaw

func _build_ball() -> void:
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.17
	sm.height = 0.34
	sm.radial_segments = 24
	sm.rings = 12
	ball.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ff8a3d")
	mat.roughness = 0.45
	mat.metallic = 0.05
	mat.emission_enabled = true
	mat.emission = Color("#ff6a20")
	mat.emission_energy_multiplier = 0.35
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ball.visible = false
	add_child(ball)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bar := ColorRect.new()
	bar.position = Vector2.ZERO
	bar.size = Vector2(1600, 82)
	bar.color = Color(0.03, 0.05, 0.07, 0.92)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)
	var accent := ColorRect.new()
	accent.position = Vector2.ZERO
	accent.size = Vector2(7, 82)
	accent.color = VARIANTS[variant]["accent"]
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(accent)
	label_title = Label.new()
	label_title.position = Vector2(26, 10)
	label_title.size = Vector2(1540, 36)
	label_title.add_theme_font_size_override("font_size", 28)
	label_title.add_theme_color_override("font_color", Color("#f2e9d8"))
	label_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label_title)
	label_sub = Label.new()
	label_sub.position = Vector2(26, 46)
	label_sub.size = Vector2(1540, 28)
	label_sub.add_theme_font_size_override("font_size", 15)
	label_sub.add_theme_color_override("font_color", Color("#9fb0bb"))
	label_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label_sub)

	var foot := ColorRect.new()
	foot.position = Vector2(0, 872)
	foot.size = Vector2(1600, 28)
	foot.color = Color(0.03, 0.05, 0.07, 0.86)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(foot)
	counter = Label.new()
	counter.position = Vector2(26, 875)
	counter.size = Vector2(1548, 22)
	counter.add_theme_font_size_override("font_size", 12)
	counter.add_theme_color_override("font_color", Color("#8fa0ab"))
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(counter)

func _apply_variant_labels() -> void:
	var v: Dictionary = VARIANTS[variant]
	label_title.text = String(v["title"])
	label_sub.text = String(v["sub"])
	counter.text = "Mummy · idle 0137_00 · 3 repetições · bola = referência de timing · 30 fps"

# ============================================================
# LOOP DE PROTÓTIPO
# ============================================================
func _run() -> void:
	await get_tree().create_timer(0.65).timeout
	for i in range(3):
		counter.text = "repetição %d / 3 · %s" % [i + 1, String(VARIANTS[variant]["title"])]
		await _loop()
	await get_tree().create_timer(0.45).timeout
	get_tree().quit()

func _loop() -> void:
	_reset()
	await get_tree().create_timer(0.32).timeout

	var chest := m_start + m_visual_offset + Vector3(0, 1.05, 0)
	var side := chest - right * 1.05
	var ball_start := side - forward * 4.6
	var ball_end := side + forward * 4.6
	ball.global_position = ball_start
	ball.visible = true
	var flight := 0.65
	var tw := create_tween()
	tw.tween_property(ball, "global_position", ball_end, flight).set_trans(Tween.TRANS_LINEAR)

	# A bola chega perto do peito; a esquiva começa na janela de cada variante.
	var trigger_frac := 0.35
	if variant == 2:
		trigger_frac = 0.22
	elif variant == 3:
		trigger_frac = 0.33
	await get_tree().create_timer(flight * trigger_frac).timeout
	await _dodge()

	await get_tree().create_timer(0.85).timeout
	ball.visible = false
	await get_tree().create_timer(0.22).timeout

func _reset() -> void:
	for m in mummy_meshes:
		if m is MeshInstance3D and is_instance_valid(m):
			SmearFX.clear_character_smear(m)
	mummy.visible = true
	mummy.global_position = m_start
	mummy.rotation = Vector3(0.0, m_yaw, 0.0)
	mummy.scale = Vector3.ONE
	if mummy_ap and idle_name != "":
		mummy_ap.play(idle_name)
	ball.visible = false

func _dodge() -> void:
	match variant:
		1:
			await _dodge_blink()
		2:
			await _dodge_echo()
		3:
			await _dodge_manga()

func _dodge_blink() -> void:
	var move_dir := Vector3(right.x, 0.0, right.z).normalized()
	var horiz_opts := {
		"streak_up_tilt": 0.0,
		"height_shear": 0.0,
		"shard_drift": 0.28,
		"energy_rim_color": Color("#7dd3c0"),
		"energy_rim_strength": 0.85,
	}
	var snaps := SmearFX.capture_pose_snapshots(mummy_meshes)
	# Efeito estritamente horizontal e parado na origem enquanto o personagem avança.
	for snap in snaps:
		SmearFX.spawn_ghost_from_snapshot(
			snap, move_dir, 0.45, 0.80, self, Vector3.ZERO, 0.12, horiz_opts
		)

	# Deslocamento físico contínuo com impulso inicial forte + atrito de chão na freada:
	# - 0,00 s -> 0,20 s: invisível no burst inicial (velocidade alta, arrasto leve)
	# - 0,20 s -> parada: reaparece embalado (~6,5 m/s) e freia por atrito viscoso + seco com inclinação de freada
	var speed := 8.8
	var hidden_time := 0.20
	var burst_drag := 1.5
	var brake_drag := 6.0
	var dry_friction := 12.0
	var elapsed := 0.0
	var reappeared := false

	# Projeção do eixo de movimento no espaço local do Mummy para inclinar na freada (sem alterar yaw)
	var local_dir := (Basis(Vector3.UP, -m_yaw) * move_dir).normalized()
	var lean_current := 0.0

	mummy.visible = false
	while elapsed < 0.58 and (speed > 0.05 or elapsed < hidden_time):
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		elapsed += dt

		if elapsed < hidden_time:
			speed = maxf(0.0, speed * exp(-burst_drag * dt))
		else:
			if not reappeared:
				reappeared = true
				mummy.visible = true
				for m in mummy_meshes:
					if m is MeshInstance3D and is_instance_valid(m):
						SmearFX.apply_arrival_settle(m, move_dir, 0.16, 0.50, {
							"streak_up_tilt": 0.0,
							"height_shear": 0.0,
							"shard_drift": 0.18,
						})
			speed = maxf(0.0, speed * exp(-brake_drag * dt) - dry_friction * dt)

		mummy.global_position += move_dir * (speed * dt)

		# Dinâmica de freada visível: inclinação proporcional à velocidade restante + leve compressão no piso
		if reappeared:
			var brake_ratio := clampf(speed / 6.5, 0.0, 1.0)
			var target_lean := -0.18 * brake_ratio # recua o tronco contra o atrito ao cravar os pés
			lean_current = lerpf(lean_current, target_lean, clampf(dt * 18.0, 0.0, 1.0))
			mummy.rotation = Vector3(
				local_dir.z * lean_current,
				m_yaw,
				-local_dir.x * lean_current
			)
			var sq := 0.06 * brake_ratio
			mummy.scale = Vector3(1.0 + sq * 0.5, 1.0 - sq, 1.0 + sq * 0.5)

	# Recuperação elástica rápida da postura ao zerar a velocidade
	var tw_recover := create_tween()
	tw_recover.set_parallel(true)
	tw_recover.tween_property(mummy, "rotation", Vector3(0.0, m_yaw, 0.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_recover.tween_property(mummy, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw_recover.finished
	await get_tree().create_timer(0.18).timeout

func _dodge_echo() -> void:
	var p0 := mummy.global_position
	var p1 := p0 + right * 1.4
	var move_to_p1 := func() -> void:
		if is_instance_valid(mummy):
			mummy.global_position = p1
	SmearFX.play_echo_phase(
		mummy_meshes, right, 0.12, 0.20, 0.55,
		move_to_p1, 1, self,
		{"echo_tint": Color("#b9a7ff"), "echo_tint_strength": 0.5}
	)
	await get_tree().create_timer(0.36).timeout

func _dodge_manga() -> void:
	var start := mummy.global_position
	var end := start + right * 1.65
	var tw := create_tween()
	tw.tween_property(mummy, "global_position", end, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	for m in mummy_meshes:
		if m is MeshInstance3D and is_instance_valid(m):
			SmearFX.apply_character_smear(m, right, 0.32, 1.35, {
				"accent_color": Color("#ffb08f"),
				"accent_strength": 0.38,
				"stripe_intensity": 0.55,
			})
	await tw.finished
	for m in mummy_meshes:
		if m is MeshInstance3D and is_instance_valid(m):
			SmearFX.apply_arrival_settle(m, right, 0.18, 0.9)
	await get_tree().create_timer(0.35).timeout
