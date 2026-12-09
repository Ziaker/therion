extends SceneTree

## Captura controlada das três mecânicas do bloco 2.
## Não é uma partida: é um harness de teste, com câmera fixa e tempos fixos.
## Roda com --write-movie e 30 fps; as legendas são aplicadas depois no ffmpeg.

var game: Node
var human: Node
var target: Node
var ball: Node
var cam_close: Camera3D
var cam_wide: Camera3D
var cam_top: Camera3D
var trace_mesh: ImmediateMesh
var trace_node: MeshInstance3D
var trace_points: Array[Vector3] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load("res://main.tscn")
	game = packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._autoplay = false
	game.start_match()
	await create_timer(0.4).timeout
	human = game.human
	target = game.inner_team[1][0]
	print("SHOWCASE actors human=", human, " target=", target)
	_setup()
	_build_cameras()
	_reset_actors()
	target.global_position = Vector3(-3.0, 0.03, 0.0)
	_set_cam(cam_wide)
	await create_timer(1.0).timeout
	print("SHOWCASE intro ok")

	# ---------- POWER THROW ----------
	_set_cam(cam_close)
	_prepare_power()
	print("SHOWCASE power prepared")
	await create_timer(0.4).timeout
	await _charge_for(1.4)
	print("SHOWCASE power charged charge=", human._throw_charge)
	_set_cam(cam_wide)
	human._release_throw()
	print("SHOWCASE power released")
	await _wait_visual(2.0)
	print("SHOWCASE power flight ok")

	# ---------- FINTA ----------
	_reset_actors()
	target.global_position = Vector3(0.0, 0.03, 0.0)
	_set_cam(cam_wide)
	_prepare_power()
	await create_timer(0.6).timeout
	await _do_feint()
	print("SHOWCASE feint ok catch=", target.catch_timer, " mummy=", target.dodge.mummy_active if target.dodge != null else false)
	await _wait_visual(1.8)
	print("SHOWCASE feint hold ok")

	# ---------- CURVEBALL ----------
	_reset_actors()
	target.global_position = Vector3(-6.0, 0.03, 0.0)
	_set_cam(cam_top)
	_prepare_curve()
	print("SHOWCASE curve prepared")
	ball.collision_layer = 0
	ball.collision_mask = 0
	human._release_throw()
	print("SHOWCASE curve released curve=", ball.curve_accel)
	await _fly_trace(1.4)
	print("SHOWCASE curve flight ok points=", trace_points.size())
	await _wait_visual(1.2)
	print("SHOWCASE done")
	quit(0)


func _setup() -> void:
	var hud: Control = game.get("hud_root") as Control
	if hud != null:
		hud.visible = false
	var reticle = game.get("reticle")
	if reticle != null and reticle is Node3D:
		(reticle as Node3D).visible = false
	game._lock_aim = true
	if game.camera_engine != null:
		game.camera_engine.set_enabled(false)
	if game.filter_fx != null:
		game.filter_fx.set_active("")
		game.filter_fx.set_bypass(true)
	for p in game.players:
		if p == human or p == target:
			continue
		p.set_physics_process(false)
		p.global_position = Vector3(60.0, 0.0, 60.0)
		p.visible = false
		p.collision_layer = 0
		p.collision_mask = 0
	for b in game.balls:
		b.reset_to_spawn()
		b.set_physics_process(false)
		b.visible = false
		b.collision_layer = 0
		b.collision_mask = 0
	target.set_physics_process(false)
	target.visible = true
	var mummy = target.get("_mummy_model")
	if mummy != null and mummy is Node3D:
		(mummy as Node3D).visible = true
	human.set_physics_process(true)
	_add_actor_label(human, "VOCÊ", Color("#62f5e0"))
	_add_actor_label(target, "ALVO", Color("#ff8a3d"))
	_add_ground_ring(human, Color(0.25, 1.0, 0.85, 0.9))
	_add_ground_ring(target, Color(1.0, 0.45, 0.15, 0.9))


func _build_cameras() -> void:
	cam_close = _make_cam(Vector3(11.4, 2.9, 4.8), Vector3(8.0, 1.05, 0.0), 40.0)
	cam_wide = _make_cam(Vector3(2.0, 4.8, 10.5), Vector3(2.0, 1.0, 0.0), 55.0)
	cam_top = _make_cam(Vector3(1.0, 19.0, 1.0), Vector3(1.0, 0.3, 0.0), 52.0)


func _make_cam(pos: Vector3, look: Vector3, fov: float) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	c.near = 0.05
	c.far = 200.0
	game.add_child(c)
	c.global_position = pos
	c.look_at(look, Vector3.UP)
	return c


func _add_actor_label(p: Node, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 44
	l.outline_size = 12
	l.outline_modulate = Color(0.02, 0.03, 0.04, 0.95)
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = 0.007
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.position = Vector3(0.0, 2.45, 0.0)
	p.add_child(l)


func _add_ground_ring(p: Node, color: Color) -> void:
	var mesh := ImmediateMesh.new()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(node)
	var segs := 40
	var r0 := 0.72
	var r1 := 0.86
	var y := 0.065
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var p0 := Vector3(d0.x * r0, y, d0.z * r0)
		var p1 := Vector3(d0.x * r1, y, d0.z * r1)
		var p2 := Vector3(d1.x * r1, y, d1.z * r1)
		var p3 := Vector3(d1.x * r0, y, d1.z * r0)
		mesh.surface_add_vertex(p0)
		mesh.surface_add_vertex(p1)
		mesh.surface_add_vertex(p2)
		mesh.surface_add_vertex(p0)
		mesh.surface_add_vertex(p2)
		mesh.surface_add_vertex(p3)
	mesh.surface_end()


func _set_cam(active: Camera3D) -> void:
	for c in [cam_close, cam_wide, cam_top]:
		if c != null and is_instance_valid(c):
			c.current = c == active


func _reset_actors() -> void:
	human.global_position = Vector3(8.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	human.set_physics_process(true)
	human.has_ball = false
	human.held_ball = null
	human._held_mesh.visible = false
	human._throw_phase = 0
	human._throw_timer = 0.0
	human._throw_hold_active = false
	human._throw_charge = 0.0
	human._throw_hold_time = 0.0
	human.catch_timer = 0.0
	human.catch_cd = 0.0
	human.parry_timer = 0.0
	human.throw_cd = 0.0
	human.visual.visible = true
	target.global_position = Vector3(-4.0, 0.03, 0.0)
	target.velocity = Vector3.ZERO
	target.hp = 100.0
	target.alive = true
	target.catch_timer = 0.0
	target.catch_cd = 0.0
	target.parry_timer = 0.0
	target.special_points = 0
	target.throw_cd = 0.0
	target.visual.rotation.y = PI * 0.5
	target.visible = true
	var mummy = target.get("_mummy_model")
	if mummy != null and mummy is Node3D:
		(mummy as Node3D).visible = true
		(mummy as Node3D).rotation = Vector3.ZERO
		(mummy as Node3D).scale = Vector3.ONE
	if target.dodge != null:
		target.dodge.cancel_all(true)
		target.dodge.react_cd = 0.0
		target.dodge.ai_timer = 0.0
		target.dodge.mummy_active = false
	for b in game.balls:
		b.reset_to_spawn()
		b.set_physics_process(false)
		b.visible = false
		b.collision_layer = 0
		b.collision_mask = 0


func _give_ball() -> void:
	ball = game.balls[0]
	ball.reset_to_spawn()
	ball.visible = true
	ball.set_physics_process(true)
	ball.collision_layer = 4
	ball.collision_mask = 1 | 4
	ball.pick_up(human)
	human.has_ball = true
	human.held_ball = ball
	human._held_mesh.visible = true


func _prepare_power() -> void:
	_give_ball()
	game.aim_point = target.global_position + Vector3(0.0, 1.0, 0.0)
	human._throw_phase = 1
	human._throw_timer = 10.0
	human._throw_hold_active = true
	human._throw_charge = 0.0
	human._throw_hold_time = 0.0
	human._throw_target = game.aim_point


func _charge_for(duration: float) -> void:
	var t := 0.0
	while t < duration:
		await create_timer(1.0 / 30.0).timeout
		t += 1.0 / 30.0
		human._throw_hold_time = minf(human._throw_hold_time + 1.0 / 30.0, 0.95)
		human._throw_charge = clampf(human._throw_hold_time / 0.55, 0.0, 1.0)
		_tick_target()


func _do_feint() -> void:
	for _i in range(6):
		target.catch_cd = 0.0
		target.catch_timer = 0.0
		target.parry_timer = 0.0
		if target.dodge != null:
			target.dodge.cancel_all(true)
			target.dodge.react_cd = 0.0
			target.dodge.ai_timer = 0.0
			target.dodge.mummy_active = false
		human._throw_phase = 1
		human._throw_timer = 10.0
		human._throw_hold_active = true
		human._throw_charge = 0.6
		human._throw_hold_time = 0.33
		human.throw_cd = 0.0
		human.request_feint()
		await create_timer(0.12).timeout
		_tick_target()
		if target.catch_timer > 0.0:
			return
		if target.dodge != null and (target.dodge.mummy_active or target.dodge.ai_timer > 0.0):
			return
		await create_timer(0.18).timeout
		_tick_target()


func _prepare_curve() -> void:
	_give_ball()
	human.set_physics_process(false)
	human.velocity = Vector3(0.0, 0.0, 6.0)
	game.aim_point = Vector3(-6.0, 1.0, 0.0)
	human._throw_phase = 1
	human._throw_timer = 10.0
	human._throw_hold_active = true
	human._throw_charge = 0.6
	human._throw_hold_time = 0.33
	human._throw_target = game.aim_point
	_start_trace()
	_draw_reference_line(Vector3(8.0, 0.0, 0.0), Vector3(-6.0, 0.0, 0.0))


func _start_trace() -> void:
	trace_points.clear()
	trace_mesh = ImmediateMesh.new()
	trace_node = MeshInstance3D.new()
	trace_node.mesh = trace_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.15, 1.0, 1.0, 0.95)
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	trace_node.material_override = mat
	trace_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(trace_node)


func _draw_reference_line(a: Vector3, b: Vector3) -> void:
	var mesh := ImmediateMesh.new()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.72, 0.74, 0.76, 0.55)
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(node)
	var p0 := Vector3(a.x, 0.055, a.z)
	var p1 := Vector3(b.x, 0.055, b.z)
	var d := p1 - p0
	if d.length_squared() < 0.0001:
		return
	d = d.normalized()
	var side := Vector3(-d.z, 0.0, d.x) * 0.035
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.surface_add_vertex(p0 - side)
	mesh.surface_add_vertex(p0 + side)
	mesh.surface_add_vertex(p1 + side)
	mesh.surface_add_vertex(p0 - side)
	mesh.surface_add_vertex(p1 + side)
	mesh.surface_add_vertex(p1 - side)
	mesh.surface_end()


func _append_trace(pos: Vector3) -> void:
	trace_points.append(Vector3(pos.x, 0.065, pos.z))
	_update_trace()


func _update_trace() -> void:
	if trace_mesh == null:
		return
	trace_mesh.clear_surfaces()
	if trace_points.size() < 2:
		return
	trace_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(trace_points.size() - 1):
		var a: Vector3 = trace_points[i]
		var b: Vector3 = trace_points[i + 1]
		var d: Vector3 = b - a
		if d.length_squared() < 0.0001:
			continue
		d = d.normalized()
		var side := Vector3(-d.z, 0.0, d.x) * 0.055
		trace_mesh.surface_add_vertex(a - side)
		trace_mesh.surface_add_vertex(a + side)
		trace_mesh.surface_add_vertex(b + side)
		trace_mesh.surface_add_vertex(a - side)
		trace_mesh.surface_add_vertex(b + side)
		trace_mesh.surface_add_vertex(b - side)
	trace_mesh.surface_end()


func _fly_trace(duration: float) -> void:
	var t := 0.0
	while t < duration:
		await create_timer(1.0 / 30.0).timeout
		t += 1.0 / 30.0
		if ball != null and is_instance_valid(ball) and int(ball.state) == 1:
			_append_trace(ball.global_position)
		_tick_target()


func _wait_visual(duration: float) -> void:
	var t := 0.0
	while t < duration:
		await create_timer(1.0 / 30.0).timeout
		t += 1.0 / 30.0
		_tick_target()


func _tick_target() -> void:
	if target != null and is_instance_valid(target):
		target._animate(1.0 / 30.0, 0.0)
