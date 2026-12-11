extends SceneTree

## Calibração física do SKY COUNTER.
## Mede, no Godot real: gravidade efetiva da bola, amortecimento linear,
## restituição/retensão do primeiro quique no piso e comportamento a 90 m/s.
## Uso:
##   godot --headless --path <game> --script res://scripts/tests/sky_calibration.gd

const MAIN_SCENE := "res://main.tscn"

var main = null
var ball = null


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed = load(MAIN_SCENE)
	if packed == null:
		print("CALIB load_failed")
		quit(1)
		return
	main = packed.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	main.start_match()
	await physics_frame
	await physics_frame
	for p in main.players:
		if is_instance_valid(p):
			p.set_physics_process(false)
			p.collision_layer = 0
			p.global_position = Vector3(0.0, 0.03, -12.0)
			p.has_ball = false
	ball = main.balls[0]
	for i in range(1, main.balls.size()):
		var other = main.balls[i]
		if is_instance_valid(other):
			other.collision_layer = 0
			other.collision_mask = 0
			other.global_position = Vector3(0.0, 6.0, -12.0)
	await _measure_gravity()
	await _measure_damping()
	await _measure_bounce()
	await _measure_bounce_high()
	await _measure_ccd_90()
	print("CALIB done")
	quit(0)


func _fresh(pos: Vector3, vel: Vector3) -> void:
	ball.reset_to_spawn()
	ball.state = 1
	ball.team = 0
	ball.thrown_by = null
	ball.is_pass = false
	ball.pickable = false
	ball.damage = 20.0
	ball.freeze = false
	ball.visible = true
	ball.collision_layer = 4
	ball.collision_mask = 1 | 4
	ball.global_position = pos
	ball.linear_velocity = vel
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	ball.can_sleep = false
	ball._life = 0.0
	ball._last_pos = pos
	ball._frame_velocity = vel
	ball._bounces = 0


func _measure_gravity() -> void:
	_fresh(Vector3(0, 6.0, 12.0), Vector3.ZERO)
	var t := 0.0
	var samples: Array = []
	var prev_vy := 0.0
	for i in range(40):
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
		var vy: float = ball.linear_velocity.y
		samples.append([t, vy, ball.global_position.y])
		prev_vy = vy
	var p0: Array = samples[0]
	var p1: Array = samples[8]
	var p2: Array = samples[19]
	# ajuste por diferenças finitas entre amostras (ignora o 1º tick)
	var dv1: float = (float(p1[1]) - float(p0[1])) / (float(p1[0]) - float(p0[0]))
	var dv2: float = (float(p2[1]) - float(p1[1])) / (float(p2[0]) - float(p1[0]))
	print("CALIB gravity samples y=%.4f vy0=%.4f vy8=%.4f vy19=%.4f dvdt1=%.4f dvdt2=%.4f" % [
		float(p0[2]), float(p0[1]), float(p1[1]), float(p2[1]), dv1, dv2
	])
	print("CALIB gravity_scale=%.4f linear_damp=%.4f effective_damp_setting=%.4f" % [
		ball.gravity_scale, ball.linear_damp,
		float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))
	])


func _measure_damping() -> void:
	# sem gravidade: mede a queda da velocidade horizontal
	_fresh(Vector3(0, 6.0, 12.0), Vector3(12.0, 0.0, 0.0))
	var t := 0.0
	var samples: Array = []
	for i in range(60):
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
		if i % 10 == 0:
			samples.append([t, ball.linear_velocity.x, ball.global_position.x])
	var s0: Array = samples[0]
	var s1: Array = samples[samples.size() - 1]
	var dt: float = float(s1[0]) - float(s0[0])
	var ratio: float = float(s1[1]) / maxf(float(s0[1]), 0.0001)
	var damp_est: float = -log(maxf(ratio, 0.0001)) / maxf(dt, 0.0001)
	print("CALIB damping x0=%.4f xN=%.4f ratio=%.4f damp_est=%.4f" % [
		float(s0[1]), float(s1[1]), ratio, damp_est
	])


func _measure_bounce() -> void:
	_fresh(Vector3(0.0, 3.2, 12.0), Vector3(8.0, -2.0, 0.0))
	var prev_y: float = ball.global_position.y
	var prev_vy: float = ball.linear_velocity.y
	var prev_vx: float = ball.linear_velocity.x
	var bounces: Array = []
	for i in range(90):
		await physics_frame
		var y: float = ball.global_position.y
		var vy: float = ball.linear_velocity.y
		var vx: float = ball.linear_velocity.x
		if (prev_vy < -0.5 and vy > 0.5 and y <= 0.55):
			bounces.append({
				"i": i,
				"prev_y": prev_y,
				"y": y,
				"prev_vy": prev_vy,
				"vy": vy,
				"prev_vx": prev_vx,
				"vx": vx,
				"pos": ball.global_position,
			})
		prev_y = y
		prev_vy = vy
		prev_vx = vx
		if bounces.size() >= 2:
			break
	for b in bounces:
		var before := absf(float(b["prev_vy"]))
		var after := absf(float(b["vy"]))
		print("CALIB bounce i=%d y=%.4f prev_vy=%.4f vy=%.4f e_est=%.4f prev_vx=%.4f vx=%.4f keep_est=%.4f pos=(%.3f,%.3f,%.3f)" % [
			int(b["i"]), float(b["y"]), float(b["prev_vy"]), float(b["vy"]),
			after / maxf(before, 0.0001), float(b["prev_vx"]), float(b["vx"]),
			float(b["vx"]) / maxf(float(b["prev_vx"]), 0.0001),
			float(b["pos"].x), float(b["pos"].y), float(b["pos"].z)
		])
	if bounces.is_empty():
		print("CALIB bounce NONE state=%s pos=%s vel=%s" % [
			ball.state, str(ball.global_position), str(ball.linear_velocity)
		])


func sprivate_bounce(prev_y: float, y: float) -> bool:
	return prev_y > 0.29 and y <= 0.29


func _measure_bounce_high() -> void:
	for hz in [60, 120, 240, 360, 480]:
		Engine.physics_ticks_per_second = hz
		await physics_frame
		await _bounce_high_once(hz)
	Engine.physics_ticks_per_second = 60


func _bounce_high_once(hz: int) -> void:
	# ângulo típico do voleio: 90 m/s, ~30° abaixo da horizontal.
	_fresh(Vector3(-8.0, 5.5, 0.0), Vector3(78.0, -45.0, 0.0))
	var prev_y: float = ball.global_position.y
	var prev_vy: float = ball.linear_velocity.y
	var prev_vx: float = ball.linear_velocity.x
	var found := false
	var t := 0.0
	for i in range(int(60 * 1.2)):
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
		var y: float = ball.global_position.y
		var vy: float = ball.linear_velocity.y
		var vx: float = ball.linear_velocity.x
		if prev_vy < -0.5 and vy > 0.5:
			print("CALIB high_bounce hz=%d i=%d t=%.4f y=%.4f prev_vy=%.4f vy=%.4f e=%.4f prev_vx=%.4f vx=%.4f keep=%.4f pos=(%.3f,%.3f,%.3f)" % [
				hz, i, t, y, prev_vy, vy, absf(vy) / maxf(absf(prev_vy), 0.0001),
				prev_vx, vx, vx / maxf(prev_vx, 0.0001),
				ball.global_position.x, ball.global_position.y, ball.global_position.z
			])
			found = true
			break
		prev_y = y
		prev_vy = vy
		prev_vx = vx
	if not found:
		print("CALIB high_bounce hz=%d NONE pos=%s vel=%s" % [hz, str(ball.global_position), str(ball.linear_velocity)])


func _measure_ccd_90() -> void:
	# dispara a 90 m/s na diagonal descendente; mede se o primeiro contato é piso
	# e se a bola não atravessa a parede.
	_fresh(Vector3(8.0, 3.0, 10.0), Vector3(-78.0, -44.0, -8.0))
	var bounced := []
	var cb := func(pos: Vector3, speed: float, is_floor: bool) -> void:
		bounced.append({"pos": pos, "speed": speed, "floor": is_floor})
	ball.connect("bounced", cb)
	var first_contact := ""
	var min_clearance := 999.0
	var max_speed := 0.0
	for i in range(40):
		await physics_frame
		var p: Vector3 = ball.global_position
		max_speed = maxf(max_speed, ball.linear_velocity.length())
		min_clearance = minf(min_clearance, p.y - 0.28)
		if first_contact == "" and p.y <= 0.30 and ball.linear_velocity.y > 0.0:
			first_contact = "floor"
			print("CALIB ccd first_floor i=%d pos=(%.3f,%.3f,%.3f) vy=%.3f" % [i, p.x, p.y, p.z, ball.linear_velocity.y])
		if first_contact == "" and (absf(p.x) > 21.9 or absf(p.z) > 12.9):
			first_contact = "wall"
			print("CALIB ccd first_wall i=%d pos=(%.3f,%.3f,%.3f)" % [i, p.x, p.y, p.z])
	for b in bounced:
		print("CALIB ccd bounced floor=%s speed=%.2f pos=(%.3f,%.3f,%.3f)" % [
			str(b["floor"]), float(b["speed"]), b["pos"].x, b["pos"].y, b["pos"].z
		])
	print("CALIB ccd result=%s min_clearance=%.4f max_speed=%.2f state=%s bounces=%d" % [
		first_contact, min_clearance, max_speed, ball.state, bounced.size()
	])
