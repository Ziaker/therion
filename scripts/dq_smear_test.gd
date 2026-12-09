extends Node3D

const MODELS: Array[Dictionary] = [
	{"file": "res://assets/monsters_dq/Monster_Cyclops.glb", "name": "Cyclops", "scale": 1.35},
	{"file": "res://assets/monsters_dq/Monster_Golem.glb", "name": "Golem", "scale": 1.32},
	{"file": "res://assets/monsters_dq/Monster_Imp.glb", "name": "Imp", "scale": 1.39},
	{"file": "res://assets/monsters_dq/Monster_Mandrake.glb", "name": "Mandrake", "scale": 1.33},
	{"file": "res://assets/monsters_dq/Monster_Mummy.glb", "name": "Mummy", "scale": 1.40},
	{"file": "res://assets/monsters_dq/Monster_SlimeKnight.glb", "name": "Slime Knight", "scale": 1.51},
	{"file": "res://assets/tact_units/glb/Tact_Batmandrill.glb", "name": "Batmandrill", "scale": 1.0},
	{"file": "res://assets/tact_units/glb/Tact_BloodMummy.glb", "name": "Blood Mummy", "scale": 0.85},
	{"file": "res://assets/tact_units/glb/Tact_GeyzerRaise.glb", "name": "Geyzer Raise", "scale": 0.65},
	{"file": "res://assets/tact_units/glb/Tact_LivingStatue.glb", "name": "Living Statue", "scale": 0.65},
	{"file": "res://assets/tact_units/glb/Tact_Merman.glb", "name": "Merman", "scale": 0.65},
	{"file": "res://assets/tact_units/glb/Tact_Mermaniac.glb", "name": "Mermaniac", "scale": 0.65},
	{"file": "res://assets/tact_units/glb/Tact_Mummy.glb", "name": "Tact Mummy", "scale": 0.85},
	{"file": "res://assets/tact_units/glb/Tact_Silvapithecus.glb", "name": "Silvapithecus", "scale": 1.0},
	{"file": "res://assets/dqxi_units/Dancing Devil/DQXI_DancingDevil.glb", "name": "Dancing Devil", "scale": 0.85},
]

enum EffectMode { AFTERIMAGE_BLINK, ECHO_PHASE, MANGA_SMEAR, ANIME_FLASH_STEP }

var camera: Camera3D
var ui: Control
var name_label: Label
var mode_label: Label
var status_label: Label
var index_label: Label
var holder: Node3D
var holder_meshes: Array = []

var current := 0
var effect_mode: int = EffectMode.AFTERIMAGE_BLINK
var ghost_count := 2
var dissipate_sign := 1.0
var slow_mo := false
var auto_cycle := true
var _blink_side := 1.0
var _capturing := false
var _cycle_cooldown := 0.8

var _cam_yaw := 0.0
var _cam_pitch := 0.24
var _cam_dist := 8.8
var _dragging := false

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#0a1014"))
	get_window().title = "DQ Gallery v3 — Blink, Echo, Smear & Flash-Step"
	_build_environment()
	_build_floor()
	_build_camera()
	_build_ui()
	_show(0)
	_handle_cmdline.call_deferred()

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _process(delta: float) -> void:
	_update_orbit_camera()
	if _capturing or not auto_cycle:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	if _cycle_cooldown > 0.0:
		_cycle_cooldown -= real_delta
	else:
		_cycle_cooldown = 3.2
		_trigger_effect()

func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#1b3444")
	sky_mat.sky_horizon_color = Color("#c0d2d8")
	sky_mat.sky_curve = 0.1
	sky_mat.ground_bottom_color = Color("#718187")
	sky_mat.ground_horizon_color = Color("#c0d2d8")
	sky_mat.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -30.0, 0.0)
	sun.light_energy = 1.55
	sun.light_color = Color("#fff0d6")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15.0, 145.0, 0.0)
	fill.light_energy = 0.4
	fill.light_color = Color("#a8d2ef")
	fill.shadow_enabled = false
	add_child(fill)

func _build_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(32.0, 22.0)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#d4dadb")
	mat.roughness = 0.74
	mi.material_override = mat
	add_child(mi)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 40.0
	camera.near = 0.05
	camera.far = 100.0
	add_child(camera)
	camera.current = true
	_update_orbit_camera()

func _update_orbit_camera() -> void:
	if camera == null:
		return
	var target := Vector3(0.0, 1.15, 0.0)
	var cp := cos(_cam_pitch)
	camera.position = target + Vector3(
		sin(_cam_yaw) * cp * _cam_dist,
		sin(_cam_pitch) * _cam_dist,
		cos(_cam_yaw) * cp * _cam_dist
	)
	camera.look_at(target, Vector3.UP)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)

	var panel := PanelContainer.new()
	panel.position = Vector2(26.0, 24.0)
	panel.custom_minimum_size = Vector2(640.0, 0.0)
	ui.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.035, 0.045, 0.84)
	style.border_color = Color(0.25, 0.55, 0.55, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	margin.add_child(v)

	var title := Label.new()
	title.text = "DQ MODELS v3 · BLINK / ECHO / SMEAR / FLASH-STEP"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#7dffe4"))
	v.add_child(title)

	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 26)
	name_label.add_theme_color_override("font_color", Color("#ffe066"))
	v.add_child(name_label)

	mode_label = Label.new()
	mode_label.add_theme_font_size_override("font_size", 14)
	mode_label.add_theme_color_override("font_color", Color("#ffb86c"))
	v.add_child(mode_label)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color("#9ee6ff"))
	v.add_child(status_label)

	index_label = Label.new()
	index_label.add_theme_font_size_override("font_size", 12)
	index_label.add_theme_color_override("font_color", Color("#8fa6aa"))
	v.add_child(index_label)

	var help := Label.new()
	help.text = "ESPAÇO: efeito · 1/2/3/4: modo · D: sentido dissipação · S: slow-mo · +/-: fantasmas · ←/→: modelo"
	help.add_theme_font_size_override("font_size", 11)
	help.add_theme_color_override("font_color", Color("#dce6e8"))
	v.add_child(help)
	_refresh_labels()

func _refresh_labels() -> void:
	if mode_label == null:
		return
	match effect_mode:
		EffectMode.AFTERIMAGE_BLINK:
			mode_label.text = "MODO: [1] AfterImage Blink (Cellular 3D + Lascas Independentes)"
		EffectMode.ECHO_PHASE:
			mode_label.text = "MODO: [2] Echo Phase (Jitter Horizontal + Multi-Echo)"
		EffectMode.MANGA_SMEAR:
			mode_label.text = "MODO: [3] Manga Smear (Esticamento + Rasuras)"
		EffectMode.ANIME_FLASH_STEP:
			mode_label.text = "MODO: [4] Anime Flash-Step (Blink + Energy Rim + Ground Wake)"
	status_label.text = "Fantasmas: %d  ·  Dissipação: %s  ·  Slow-Mo: %s  ·  Auto: %s" % [
		ghost_count,
		"Frente (+1)" if dissipate_sign >= 0.0 else "Trás (-1)",
		"0.25x" if slow_mo else "1.0x",
		"ON" if auto_cycle else "OFF"
	]

func _clear_holder() -> void:
	if holder and is_instance_valid(holder):
		holder.queue_free()
	holder = null
	holder_meshes.clear()

func _show(i: int) -> void:
	_clear_holder()
	current = i
	_blink_side = 1.0
	var data: Dictionary = MODELS[i]
	name_label.text = String(data["name"])
	index_label.text = "%d / %d · %s" % [i + 1, MODELS.size(), String(data["file"]).get_file()]

	var ps := load(String(data["file"])) as PackedScene
	if ps == null:
		return
	holder = Node3D.new()
	add_child(holder)
	var model := ps.instantiate()
	holder.add_child(model)

	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.get_animation_list().size() > 0:
		var anim_name: String = ap.get_animation_list()[0]
		ap.play(anim_name)
		var anim := ap.get_animation(anim_name)
		if anim and anim.length > 0.0:
			ap.seek(randf_range(0.0, minf(anim.length * 0.35, 0.6)), true)

	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	var s: float = float(data["scale"])
	model.scale = Vector3(s, s, s)
	var combined := _combined_aabb(meshes)
	model.position = Vector3(-combined.get_center().x, -combined.position.y, -combined.get_center().z)
	for m in meshes:
		if is_instance_valid(m):
			holder_meshes.append(m)

func _combined_aabb(meshes: Array) -> AABB:
	var combined := AABB()
	var has := false
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var a: AABB = mi.global_transform * mi.get_aabb()
		if not has:
			combined = a
			has = true
		else:
			combined = combined.merge(a)
	return combined

func _trigger_effect() -> void:
	if holder_meshes.is_empty() or holder == null:
		return
	var right_axis := camera.global_basis.x
	right_axis.y = 0.0
	if right_axis.length_squared() < 0.001:
		right_axis = Vector3.RIGHT
	right_axis = right_axis.normalized()

	var d := right_axis * _blink_side
	var start_pos := holder.global_position
	var end_pos := Vector3(1.95 * _blink_side, start_pos.y, 0.0)
	_blink_side *= -1.0

	match effect_mode:
		EffectMode.AFTERIMAGE_BLINK:
			# Captura pose ANTES de mover o personagem!
			var snaps := SmearFX.capture_pose_snapshots(holder_meshes)
			holder.global_position = end_pos
			SmearFX.play_afterimage_blink_from_snapshots(
				snaps, holder_meshes, start_pos, end_pos,
				ghost_count, 0.48, 0.22, 1.32, dissipate_sign, true, self
			)
		EffectMode.ECHO_PHASE:
			SmearFX.play_echo_phase(
				holder_meshes, d * dissipate_sign, 0.24, 0.24, 1.12,
				func() -> void:
					if is_instance_valid(holder):
						holder.global_position = end_pos,
				ghost_count, self
			)
		EffectMode.MANGA_SMEAR:
			for m in holder_meshes:
				if is_instance_valid(m):
					SmearFX.apply_character_smear(m, d, 0.36, 1.4)
		EffectMode.ANIME_FLASH_STEP:
			var snaps := SmearFX.capture_pose_snapshots(holder_meshes)
			holder.global_position = end_pos
			SmearFX.play_anime_flash_step_from_snapshots(
				snaps, holder_meshes, start_pos, end_pos, self,
				Color(0.45, 0.92, 1.0), maxi(ghost_count, 2), dissipate_sign
			)

func _unhandled_input(event: InputEvent) -> void:
	if _capturing:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 0.6, 3.8, 16.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 0.6, 3.8, 16.0)
		return
	if event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.007
		_cam_pitch = clampf(_cam_pitch + mm.relative.y * 0.006, 0.06, 1.15)
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		match k.keycode:
			KEY_SPACE:
				_cycle_cooldown = 3.2
				_trigger_effect()
			KEY_1:
				effect_mode = EffectMode.AFTERIMAGE_BLINK; _refresh_labels()
			KEY_2:
				effect_mode = EffectMode.ECHO_PHASE; _refresh_labels()
			KEY_3:
				effect_mode = EffectMode.MANGA_SMEAR; _refresh_labels()
			KEY_4:
				effect_mode = EffectMode.ANIME_FLASH_STEP; _refresh_labels()
			KEY_D:
				dissipate_sign *= -1.0; _refresh_labels()
			KEY_S:
				slow_mo = not slow_mo
				Engine.time_scale = 0.25 if slow_mo else 1.0
				_refresh_labels()
			KEY_A:
				auto_cycle = not auto_cycle; _refresh_labels()
			KEY_EQUAL, KEY_KP_ADD:
				ghost_count = mini(ghost_count + 1, 5); _refresh_labels()
			KEY_MINUS, KEY_KP_SUBTRACT:
				ghost_count = maxi(ghost_count - 1, 1); _refresh_labels()
			KEY_RIGHT:
				_show((current + 1) % MODELS.size())
			KEY_LEFT:
				_show((current - 1 + MODELS.size()) % MODELS.size())
			KEY_ESCAPE:
				Engine.time_scale = 1.0
				get_tree().quit()

func _capture_frame(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := "res://captures/%s.png" % tag
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("CAPTURE ", path, " err=", err)

func _handle_cmdline() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--capture-seq"):
		_run_capture_sequence.call_deferred()
	elif args.has("--capture"):
		_run_capture.call_deferred()

func _run_capture() -> void:
	_capturing = true
	for i in range(MODELS.size()):
		_show(i)
		await get_tree().create_timer(0.35).timeout
		_trigger_effect()
		await get_tree().create_timer(0.14).timeout
		await _capture_frame("dq_smear_%02d" % i)
		await get_tree().create_timer(0.55).timeout
	get_tree().quit()

## Captura sequência completa de 5 frames para os 3 efeitos principais (Blink, Echo, Smear).
func _run_capture_sequence() -> void:
	_capturing = true
	var modes := [
		[EffectMode.AFTERIMAGE_BLINK, "blink"],
		[EffectMode.ECHO_PHASE, "echo"],
		[EffectMode.MANGA_SMEAR, "smear"],
	]
	var delays := [0.02, 0.06, 0.08, 0.10, 0.14]
	for mode_info in modes:
		effect_mode = int(mode_info[0])
		var tag_prefix: String = String(mode_info[1])
		_show(0)
		_refresh_labels()
		await get_tree().create_timer(0.35).timeout
		_trigger_effect()
		for f_idx in range(delays.size()):
			await get_tree().create_timer(delays[f_idx]).timeout
			await _capture_frame("seq_%s_%02d" % [tag_prefix, f_idx])
		await get_tree().create_timer(0.6).timeout
	get_tree().quit()
