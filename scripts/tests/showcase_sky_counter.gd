extends SceneTree

## Captura controlada do SKY COUNTER no jogo real, com cÃ¢meras fixas e atores
## controlados. NÃ£o Ã© partida: Ã© um harness de demonstraÃ§Ã£o.
## Uso:
##   godot --path <game> --write-movie <avi> --fixed-fps 30 --quit-after 400 \
##     --script res://scripts/tests/showcase_sky_counter.gd

const MAIN_SCENE := "res://main.tscn"

var main = null
var human = null
var target = null
var ball = null
var cam = null
var t0 := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed = load(MAIN_SCENE)
	main = packed.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	main.start_match()
	await physics_frame
	await physics_frame
	t0 = Time.get_ticks_msec()
	main.set_process(false)
	if main.hud_root:
		main.hud_root.visible = false
	if main.legacy_hud_root:
		main.legacy_hud_root.visible = false
	if main.camera_engine:
		main.camera_engine.set_enabled(false)
	if main.filter_fx:
		main.filter_fx.set_active("")
		main.filter_fx.set_bypass(true)
	if main.reticle:
		main.reticle.visible = false
	human = main.human
	target = main.inner_team[1][0]
	# isola o cenÃ¡rio
	for p in main.players:
		if not is_instance_valid(p):
			continue
		p.set_physics_process(false)
		p.collision_layer = 0
		p.collision_mask = 0
		p.has_ball = false
		p.held_ball = null
		p.visible = false
		if p.get("visual") is Node3D:
			(p.get("visual") as Node3D).visible = false
		if p.get("_held_mesh") != null:
			p._held_mesh.visible = false
		p.global_position = Vector3(0.0, 0.03, -11.0)
	for b in main.balls:
		if not is_instance_valid(b):
			continue
		b.reset_to_spawn()
		b.collision_layer = 0
		b.collision_mask = 0
		b.global_position = Vector3(0.0, 6.0, -11.0)
		b.visible = false
		b.freeze = true
		b.set_process(false)
		b.set_physics_process(false)
		if b.get("visual") is Node3D:
			(b.get("visual") as Node3D).visible = false
		if b.get("_mesh_instance") is MeshInstance3D:
			(b.get("_mesh_instance") as MeshInstance3D).visible = false
		if b.get("_trail_node") is Node3D:
			(b.get("_trail_node") as Node3D).visible = false
		if b.get("_shadow_node") is Node3D:
			(b.get("_shadow_node") as Node3D).visible = false
	# humano (bloco) controlado pelo harness, sem IA/input real
	human.global_position = Vector3(6.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	human.is_human = true
	human.sky_counter.lock_camera_for_capture = true
	human.set_physics_process(true)
	human.collision_layer = 2
	human.collision_mask = 1 | 2 | 8
	human._ai_timer = 1.0e9
	human._ai_dir = Vector3.ZERO
	human._ai_target = null
	human.special_points = 2
	human.parry_cd = 0.0
	human.parry_timer = 0.0
	human.catch_cd = 999.0
	human.hp = 100.0
	human.alive = true
	human.visible = true
	human.visual.visible = true
	human.sky_strength_override = 10.0
	# alvo (MÃºmia) parado
	target.global_position = Vector3(-6.0, 0.03, 0.0)
	target.velocity = Vector3.ZERO
	target.set_physics_process(false)
	target.collision_layer = 2
	target.collision_mask = 1 | 2 | 8
	target.hp = 100.0
	target.alive = true
	target.special_points = 0
	target.parry_timer = 0.0
	target.catch_timer = 0.0
	target.parry_cd = 999.0
	target.catch_cd = 999.0
	target.visible = true
	if target.get("visual") is Node3D:
		(target.get("visual") as Node3D).visible = true
	if target.get("_mummy_model") != null:
		target._mummy_model.visible = true
	# cÃ¢mera fixa
	cam = main.camera
	cam.current = true
	cam.fov = 60.0
	cam.global_position = Vector3(0.0, 7.0, 12.5)
	cam.look_at(Vector3(-1.0, 3.0, 0.0), Vector3.UP)
	await _wait(0.35)
	# bola de 40 m/s vindo do lado do alvo
	ball = main.balls[0]
	ball.reset_to_spawn()
	ball.set_process(true)
	ball.set_physics_process(true)
	ball.visible = true
	if ball.get("visual") is Node3D:
		(ball.get("visual") as Node3D).visible = true
	if ball.get("_mesh_instance") is MeshInstance3D:
		(ball.get("_mesh_instance") as MeshInstance3D).visible = true
	if ball.get("_trail_node") is Node3D:
		(ball.get("_trail_node") as Node3D).visible = true
	ball.freeze = false
	ball.state = 1
	ball.team = 1
	ball.thrown_by = target
	ball.attack_profile = 0
	ball.damage = 20.0
	ball.is_pass = false
	ball.pickable = false
	ball.visible = true
	ball.collision_layer = 4
	ball.collision_mask = 1 | 4
	ball.global_position = Vector3(3.2, 1.2, 0.0)
	ball.linear_velocity = Vector3(40.0, 0.0, 0.0)
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	ball.can_sleep = false
	ball._life = 0.0
	ball._last_pos = ball.global_position
	ball._frame_velocity = ball.linear_velocity
	ball._hit_history.clear()
	human.aim_target = target.global_position + Vector3(0.0, 1.0, 0.0)
	human.request_parry()
	var lifted := await _wait_state(2, 80)
	print("SHOWCASE_SKY lift=%s t=%.2f" % [str(lifted), _secs()])
	# cÃ¢mera lateral do salto
	cam.global_position = Vector3(0.0, 6.0, 10.0)
	cam.look_at(Vector3(2.5, 4.0, 0.0), Vector3.UP)
	cam.fov = 55.0
	await _wait(0.30)
	var jumped := false
	for _i in range(120):
		await physics_frame
		if float(human.sky_counter.lift_elapsed) >= 0.43:
			jumped = bool(human.request_sky_jump())
			break
	print("SHOWCASE_SKY jump=%s t=%.2f" % [str(jumped), _secs()])
	var locked := await _wait_state(4, 120)
	print("SHOWCASE_SKY airlock=%s t=%.2f" % [str(locked), _secs()])
	# cÃ¢mera de Air Lock incluindo personagem, bola e alvo
	cam.global_position = Vector3(10.0, 7.0, 10.0)
	cam.look_at(Vector3(0.0, 4.3, 0.0), Vector3.UP)
	cam.fov = 60.0
	human.sky_counter.set_aim_point(target.global_position + Vector3(0.0, 1.05, 0.0))
	var plan = human.sky_counter.plan
	print("SHOWCASE_SKY aim valid=%s bp=%s t=%.2f" % [
		str(human.sky_counter.aim_valid), str(plan.bounce_pos) if plan != null else "null", _secs()
	])
	# a janela Ã© medida no relÃ³gio real ativo da sessÃ£o, nÃ£o no wall clock
	for _i in range(400):
		await physics_frame
		if float(human.sky_counter.air_elapsed) >= 0.90 or int(human.sky_counter.state) != 4:
			break
	print("SHOWCASE_SKY pre_strike state=%d air=%.2f aim_valid=%s plan=%s ball_prep=%s ball_state=%d dist=%.2f err=%s bpos=%s bvel=%s t=%.2f" % [
		int(human.sky_counter.state), float(human.sky_counter.air_elapsed), str(human.sky_counter.aim_valid),
		str(human.sky_counter.plan != null), str(ball.sky_prep_active), int(ball.state),
		(human.global_position + Vector3(0.0, 1.42, 0.0)).distance_to(ball.global_position),
		str(human.sky_counter.last_error), str(ball.global_position), str(ball.linear_velocity), _secs()
	])
	var released := bool(human.request_sky_strike())
	print("SHOWCASE_SKY release=%s speed=%.1f error=%s state=%d ball_state=%d t=%.2f" % [
		str(released), float(human.sky_counter.last_release_speed), str(human.sky_counter.last_error),
		int(human.sky_counter.state), int(ball.state), _secs()
	])
	await _wait(0.12)
	# cÃ¢mera baixa no quique real, mantendo tambÃ©m o alvo no quadro
	if plan != null:
		var bp2: Vector3 = plan.bounce_pos
		cam.global_position = Vector3(bp2.x + 6.0, 2.6, bp2.z + 7.0)
		cam.look_at(Vector3(bp2.x - 2.0, 0.6, bp2.z), Vector3.UP)
		cam.fov = 55.0
	await _wait(0.28)
	var bounced := await _wait_telemetry(240)
	print("SHOWCASE_SKY first_bounce=%s pos=%s t=%.2f" % [str(bounced), str(ball.sky_first_bounce_pos), _secs()])
	await _wait(0.35)
	# mantÃ©m a cÃ¢mera do quique/alvo; o impacto acontece nesta janela
	await _wait(0.8)
	print("SHOWCASE_SKY target_hp=%.0f ball_state=%d profile=%d t=%.2f" % [
		target.hp, int(ball.state), int(ball.attack_profile), _secs()
	])
	print("SHOWCASE_SKY done")
	main.force_release_sky_time()
	quit(0)


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _wait_state(wanted: int, max_frames: int) -> bool:
	for _i in range(max_frames):
		await physics_frame
		if int(human.sky_counter.state) == wanted:
			return true
		if int(human.sky_counter.state) == 6:
			return false
	return false


func _wait_telemetry(max_frames: int) -> bool:
	for _i in range(max_frames):
		await physics_frame
		if ball.sky_first_bounce_profile != -1:
			return true
	return false


func _secs() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0

