extends Control

## Previa isolada dos filtros: SubViewport 960x540 com a mesma quadra,
## personagens, bolas e VFX do jogo. Nao compartilha nos, fisica nem
## simulacao da partida; usa o mesmo shader e os mesmos parametros.

const BLOCK_SCENE: PackedScene = preload("res://assets/models/player_block.glb")
const BALL_SCENE: PackedScene = preload("res://assets/models/ball.glb")
const IMPACT_PUFF_SCENE: PackedScene = preload("res://vfx/game_vfx/impact_puff.tscn")
const ATMO_SCENE: PackedScene = preload("res://vfx/game_vfx/court_atmosphere.tscn")
const FILTER_SHADER: Shader = preload("res://shaders/therion_filter.gdshader")
const SupportTerritory = preload("res://scripts/support_territory.gd")

const VIEW_SIZE := Vector2i(960, 540)
const TEAM_TEAL := Color("#62c4b5")
const TEAM_TERRA := Color("#ef9a78")
const YELLOW := Color("#ffe066")

var _viewport: SubViewport
var _texture_rect: TextureRect
var _stage: Node3D
var _camera: Camera3D
var _backbuffer: BackBufferCopy
var _filter_rect: ColorRect
var _filter_material: ShaderMaterial
var _actors: Array[Dictionary] = []
var _balls: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _paused := false
var _active := false
var _noise_frozen := false
var _frame := 0
var _frozen_frame := 0
var _last_frame_sent := -1
var _vfx_timer := 1.10
var _camera_phase := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(450, 253)
	clip_contents = true
	_rng.seed = 0x5EEDF117
	_build_viewport()
	_build_stage()
	_build_filter()
	visibility_changed.connect(_on_visibility_changed)
	set_process(true)
	_sync_render_mode()


func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "FilterPreviewViewport"
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.own_world_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	_texture_rect = TextureRect.new()
	_texture_rect.name = "FilterPreviewTexture"
	_texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_texture_rect.texture = _viewport.get_texture()
	_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_texture_rect)


func _build_stage() -> void:
	_stage = Node3D.new()
	_stage.name = "PreviewStage"
	_stage.process_mode = Node.PROCESS_MODE_ALWAYS
	_viewport.add_child(_stage)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0a1014")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#becbd4")
	env.ambient_light_energy = 0.65
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
	key.light_color = Color("#fff1db")
	key.light_energy = 1.05
	key.shadow_enabled = true
	_stage.add_child(key)

	_build_court()
	_build_actors()
	_build_balls()

	var atmo := ATMO_SCENE.instantiate()
	_stage.add_child(atmo)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 52.0
	_camera.near = 0.05
	_camera.far = 120.0
	_stage.add_child(_camera)
	_camera.position = Vector3(18.5, 10.8, 17.5)
	_camera.look_at(Vector3(-0.5, 0.55, 0.0), Vector3.UP)
	_camera.current = true


func _build_court() -> void:
	var floor_color := Color("#17222a")
	var teal_floor := Color("#2b5050")
	var terra_floor := Color("#3d3531")
	_box(Vector3(44.0, 0.4, 26.0), Vector3(0.0, -0.2, 0.0), floor_color, false)
	_box(Vector3(36.0, 0.02, 18.0), Vector3(9.0, 0.001, 0.0), teal_floor, false)
	_box(Vector3(36.0, 0.02, 18.0), Vector3(-9.0, 0.001, 0.0), terra_floor, false)

	var line := Color("#e9edd8")
	_box(Vector3(36.0, 0.015, 0.08), Vector3(0.0, 0.025, 9.0), line, false)
	_box(Vector3(36.0, 0.015, 0.08), Vector3(0.0, 0.025, -9.0), line, false)
	_box(Vector3(0.08, 0.015, 18.0), Vector3(18.0, 0.025, 0.0), line, false)
	_box(Vector3(0.08, 0.015, 18.0), Vector3(-18.0, 0.025, 0.0), line, false)
	_box(Vector3(0.08, 0.015, 18.0), Vector3(0.0, 0.025, 0.0), line, false)
	for zz in [-2.4, 2.4]:
		_box(Vector3(4.8, 0.015, 0.07), Vector3(0.0, 0.026, zz), line, false)
	for xx in [-2.4, 2.4]:
		_box(Vector3(0.07, 0.015, 4.8), Vector3(xx, 0.026, 0.0), line, false)

	# Faixas de posse e marcas de formacao, como na quadra real.
	_box(Vector3(18.0, 0.012, 0.09), Vector3(9.0, 0.028, 9.4), TEAM_TEAL, false)
	_box(Vector3(18.0, 0.012, 0.09), Vector3(-9.0, 0.028, 9.4), TEAM_TERRA, false)
	_box(Vector3(18.0, 0.012, 0.09), Vector3(9.0, 0.028, -9.4), TEAM_TEAL, false)
	_box(Vector3(18.0, 0.012, 0.09), Vector3(-9.0, 0.028, -9.4), TEAM_TERRA, false)

	# Corredores externos em U e marcas de formacao dos suportes.
	var lane_depth: float = SupportTerritory.OUTER_Z + 0.7 - SupportTerritory.COURT_HZ + 0.35
	var rear_depth: float = SupportTerritory.OUTER_X + 0.7 - SupportTerritory.COURT_HX + 0.35
	for team in range(2):
		var side := -1.0 if team == 0 else 1.0
		var lane_color := Color("#30534f") if team == 0 else Color("#68463a")
		var accent := TEAM_TEAL if team == 0 else TEAM_TERRA
		for z_sign in [-1.0, 1.0]:
			_box(Vector3(SupportTerritory.COURT_HX, 0.02, lane_depth), Vector3(side * SupportTerritory.COURT_HX * 0.5, 0.001, z_sign * (SupportTerritory.COURT_HZ + lane_depth * 0.5)), lane_color, false)
			_box(Vector3(SupportTerritory.COURT_HX, 0.012, 0.09), Vector3(side * SupportTerritory.COURT_HX * 0.5, 0.028, z_sign * (SupportTerritory.COURT_HZ + lane_depth)), accent, false)
		_box(Vector3(rear_depth, 0.02, (SupportTerritory.COURT_HZ + lane_depth) * 2.0), Vector3(side * (SupportTerritory.COURT_HX + rear_depth * 0.5), 0.001, 0.0), lane_color, false)
		_box(Vector3(0.09, 0.012, (SupportTerritory.COURT_HZ + lane_depth) * 2.0), Vector3(side * (SupportTerritory.COURT_HX + rear_depth), 0.028, 0.0), accent, false)
		for index in range(3):
			var mark := SupportTerritory.spawn(team, index)
			for offset in [-0.55, 0.55]:
				_box(Vector3(1.1, 0.012, 0.07), Vector3(mark.x, 0.028, mark.z + offset), accent, false)
				_box(Vector3(0.07, 0.012, 1.1), Vector3(mark.x + offset, 0.028, mark.z), accent, false)

	var wall_color := Color("#0f171c")
	for z in [-13.0, 13.0]:
		_box(Vector3(44.0, 2.4, 0.5), Vector3(0.0, 1.2, z), wall_color, false)
	for x in [-22.0, 22.0]:
		_box(Vector3(0.5, 2.4, 26.0), Vector3(x, 1.2, 0.0), wall_color, false)

	# Arquibancada blocky, mesma linguagem da arena do jogo.
	for side in [-1.0, 1.0]:
		for i in range(12):
			var x := -20.0 + float(i) * 3.6
			_box(Vector3(3.2, 0.65, 1.2), Vector3(x, 0.35, side * 14.0), Color("#263b3e"), false)
			_box(Vector3(3.2, 1.0, 1.5), Vector3(x, 0.9, side * 15.0), Color("#1d2c30"), false)
			_box(Vector3(3.2, 0.55, 1.5), Vector3(x, 1.72, side * 16.0), Color("#18262a"), false)


func _build_actors() -> void:
	var mesh := MeshUtils.first_mesh(BLOCK_SCENE)
	if mesh == null:
		return
	var spawns := [
		[Vector3(8.0, 0.0, 0.0), 0, 0],
		[Vector3(14.0, 0.0, -5.0), 0, 1],
		[Vector3(14.0, 0.0, 5.0), 0, 2],
		[Vector3(-8.0, 0.0, 0.0), 1, 0],
		[Vector3(-14.0, 0.0, 5.0), 1, 1],
		[Vector3(-14.0, 0.0, -5.0), 1, 2],
	]
	for spawn_def in spawns:
		var base: Vector3 = spawn_def[0]
		var team := int(spawn_def[1])
		var index := int(spawn_def[2])
		var color := TEAM_TEAL if team == 0 else TEAM_TERRA
		var node := MeshInstance3D.new()
		node.name = "PreviewActor_%d_%d" % [team, index]
		node.mesh = mesh
		node.material_override = MeshUtils.mat(color, {"unshaded": true})
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = base
		_stage.add_child(node)
		if team == 0 and index == 0:
			var marker := MeshInstance3D.new()
			var mtop := BoxMesh.new()
			mtop.size = Vector3(0.46, 0.12, 0.46)
			marker.mesh = mtop
			marker.material_override = MeshUtils.mat(YELLOW, {"unshaded": true})
			marker.position = Vector3(0.0, 2.02, 0.0)
			marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(marker)
		_actors.append({
			"node": node,
			"base": base,
			"team": team,
			"index": index,
			"phase": float(team * 1.7 + index * 1.3),
			"outer": false,
		})
	for team in range(2):
		var outer_color := (TEAM_TEAL if team == 0 else TEAM_TERRA).lerp(Color("#8a9aa3"), 0.42)
		for index in range(3):
			var base := SupportTerritory.spawn(team, index)
			var node := MeshInstance3D.new()
			node.name = "PreviewSupport_%d_%d" % [team, index]
			node.mesh = mesh
			node.material_override = MeshUtils.mat(outer_color, {"unshaded": true})
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.scale = Vector3(0.72, 0.72, 0.72)
			node.position = base
			_stage.add_child(node)
			_actors.append({
				"node": node,
				"base": base,
				"team": team,
				"index": index,
				"phase": float(team * 2.1 + index * 1.9 + 0.7),
				"outer": true,
			})


func _build_balls() -> void:
	var mesh := MeshUtils.first_mesh(BALL_SCENE)
	if mesh == null:
		return
	var paths := [
		[Vector3(7.0, 0.4, 1.0), Vector3(-6.0, 0.4, -3.0), 0.00, 3.2],
		[Vector3(-9.0, 0.4, 4.0), Vector3(5.0, 0.4, -5.0), 0.36, 2.8],
		[Vector3(13.0, 0.4, -7.0), Vector3(1.0, 0.4, 6.0), 0.68, 3.6],
	]
	for def in paths:
		var ball := MeshInstance3D.new()
		ball.name = "PreviewBall"
		ball.mesh = mesh
		ball.material_override = MeshUtils.ball_mat()
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(ball)
		_balls.append({
			"node": ball,
			"from": def[0],
			"to": def[1],
			"offset": float(def[2]),
			"period": float(def[3]),
		})


func _build_filter() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FilterPreviewCanvas"
	layer.layer = 1
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_viewport.add_child(layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	_backbuffer = BackBufferCopy.new()
	_backbuffer.name = "FilterPreviewBackBuffer"
	_backbuffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	root.add_child(_backbuffer)

	_filter_rect = ColorRect.new()
	_filter_rect.name = "FilterPreviewPass"
	_filter_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter_rect.color = Color.WHITE
	_filter_material = ShaderMaterial.new()
	_filter_material.shader = FILTER_SHADER
	_filter_rect.material = _filter_material
	root.add_child(_filter_rect)
	_filter_rect.visible = false
	_backbuffer.visible = false


func apply_state(id: String, values: Dictionary, compare: bool, split: float, bypass: bool) -> void:
	var active := FilterCatalog.has_filter(id)
	var p := FilterCatalog.sanitize_params(id, values) if active else {}
	var strength := float(p.get("strength", 0.0))
	var should_draw := active and not bypass and strength > 0.00001
	_filter_material.set_shader_parameter("mode", FilterCatalog.mode_for(id) if active else 0)
	for key in ["strength", "detail", "grain", "tone"]:
		_filter_material.set_shader_parameter(key, float(p.get(key, 0.0)))
	_filter_material.set_shader_parameter("compare", compare)
	_filter_material.set_shader_parameter("split", clampf(split, 0.0, 1.0))
	_filter_material.set_shader_parameter("bypass", bypass)
	_filter_material.set_shader_parameter("frame", float(_frame))
	_backbuffer.visible = should_draw
	_filter_rect.visible = should_draw
	_last_frame_sent = _frame


func set_active(active: bool) -> void:
	_active = active
	_sync_render_mode()


func is_preview_active() -> bool:
	return _active


func pause_preview(paused: bool) -> void:
	_paused = paused


func is_paused() -> bool:
	return _paused


func replay() -> void:
	_time = 0.0
	_frame = 0
	_frozen_frame = 0
	_last_frame_sent = -1
	_vfx_timer = 0.20
	_camera_phase = 0.0
	_filter_material.set_shader_parameter("frame", 0.0)
	_apply_ball_positions(0.0)
	_apply_actor_positions(0.0)


func set_noise_frozen(frozen: bool) -> void:
	_noise_frozen = frozen
	if frozen:
		_frozen_frame = _frame
	else:
		_last_frame_sent = -1


func freeze_noise_at(value: int) -> void:
	_noise_frozen = true
	_frame = value
	_frozen_frame = value
	_last_frame_sent = -1
	if _filter_material != null:
		_filter_material.set_shader_parameter("frame", float(value))


func is_noise_frozen() -> bool:
	return _noise_frozen


func get_texture() -> Texture2D:
	if _viewport == null:
		return null
	return _viewport.get_texture()


func get_preview_viewport() -> SubViewport:
	return _viewport


func _sync_render_mode() -> void:
	if _viewport == null:
		return
	var should_render := _active and is_visible_in_tree()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if should_render else SubViewport.UPDATE_DISABLED
	if should_render and _texture_rect != null:
		_texture_rect.texture = _viewport.get_texture()


func _on_visibility_changed() -> void:
	_sync_render_mode()


func _process(delta: float) -> void:
	if not _active or not is_visible_in_tree():
		return
	if _paused:
		return
	_time += delta
	_camera_phase += delta
	_apply_actor_positions(_time)
	_apply_ball_positions(_time)
	_animate_camera()
	_vfx_timer -= delta
	if _vfx_timer <= 0.0:
		_vfx_timer = _rng.randf_range(0.95, 1.55)
		_spawn_impact()
	if not _noise_frozen:
		var next_frame := int(floor(_time * 24.0))
		if next_frame != _frame:
			_frame = next_frame
	else:
		_frame = _frozen_frame
	if _frame != _last_frame_sent:
		_filter_material.set_shader_parameter("frame", float(_frame))
		_last_frame_sent = _frame


func _apply_actor_positions(t: float) -> void:
	for entry in _actors:
		var node: MeshInstance3D = entry["node"]
		if not is_instance_valid(node):
			continue
		var base: Vector3 = entry["base"]
		var phase := float(entry["phase"])
		var outer := bool(entry.get("outer", false))
		var amp := 0.55 if outer else 1.15
		var x := base.x + sin(t * 0.62 + phase) * amp
		var z := base.z + cos(t * 0.48 + phase * 1.3) * amp * 0.72
		var y := absf(sin(t * 3.0 + phase)) * (0.06 if outer else 0.10)
		node.position = Vector3(x, y, z)
		node.rotation.y = atan2(-x, -z)


func _apply_ball_positions(t: float) -> void:
	for entry in _balls:
		var node: MeshInstance3D = entry["node"]
		if not is_instance_valid(node):
			continue
		var from: Vector3 = entry["from"]
		var to: Vector3 = entry["to"]
		var period := float(entry["period"])
		var offset := float(entry["offset"])
		var f := fmod(t / period + offset, 1.0)
		var pos := from.lerp(to, f)
		pos.y = 0.38 + sin(f * PI) * 4.2
		node.position = pos
		node.rotation = Vector3(f * TAU * 1.8, f * TAU * 1.2, f * TAU * 0.9)


func _animate_camera() -> void:
	if _camera == null:
		return
	var sway := sin(_camera_phase * 0.22) * 0.7
	_camera.position = Vector3(18.5 + sway, 10.8 + sin(_camera_phase * 0.30) * 0.18, 17.5 - sway * 0.6)
	_camera.look_at(Vector3(-0.5, 0.55, 0.0), Vector3.UP)


func _spawn_impact() -> void:
	if _balls.is_empty() or _actors.is_empty():
		return
	var target: Vector3
	if _rng.randf() < 0.55:
		var ball := _balls[_rng.randi_range(0, _balls.size() - 1)]["node"] as MeshInstance3D
		target = ball.position if is_instance_valid(ball) else Vector3.ZERO
	else:
		var actor := _actors[_rng.randi_range(0, _actors.size() - 1)]["node"] as MeshInstance3D
		target = actor.position + Vector3(0.0, 1.1, 0.0) if is_instance_valid(actor) else Vector3.ZERO
	var puff := IMPACT_PUFF_SCENE.instantiate()
	puff.position = target
	if puff.has_method("configure"):
		puff.configure(_rng.randf_range(6.0, 18.0))
	_stage.add_child(puff)


func _box(size: Vector3, pos: Vector3, color: Color, shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = MeshUtils.mat(color, {"unshaded": false, "roughness": 0.78})
	mi.position = pos
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(mi)
	return mi
