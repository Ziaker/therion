extends Node

## Capturas v5: normal, slow motion e partida IA vs IA na câmera do jogo.
## Uso: godot --path <projeto> --write-movie <avi> res://tests/capture_runner.tscn -- --cap=normal

var game: Node
var mode := "normal"
var _human: Node
var _move_key := KEY_W

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cap="):
			mode = a.trim_prefix("--cap=")
	seed(20261208)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	if mode == "game":
		await _run_game()
	elif mode == "clash":
		await _run_clash()
	elif mode == "clash_third":
		await _run_clash_third()
	else:
		await _run_controlled(mode == "slow")

func _run_clash() -> void:
	game._autoplay = false
	game.start_match()
	await get_tree().process_frame
	_human = _use_human(Vector3(2.0, 0.03, 3.0))
	for p in game.players:
		if p != _human:
			_place(p, Vector3(14.0 if p.team == 0 else -14.0, 0.03, 8.0))
			_neutralize(p)
	game._snap_camera()
	Engine.time_scale = 0.5
	await _wait(0.5)
	_reset_balls()
	var shooter = game.inner_team[0][1]
	var b1 = game.balls[0]
	var b2 = game.balls[1]
	for b in game.balls:
		if b != b1 and b != b2:
			b.consume()
	b1.launch(Vector3(-4.0, 1.0, 0.0), Vector3(12.0, 0.0, 0.0), shooter, 0, 20.0)
	b2.launch(Vector3(4.0, 1.0, 0.0), Vector3(-12.0, 0.0, 0.0), shooter, 0, 20.0)
	await _wait(0.12)
	_still("v5_clash_before")
	await _wait(0.22)
	_still("v5_clash_impact")
	await _wait(1.00)
	_still("v5_clash_hold")
	await _wait(0.90)
	_still("v5_clash_after")
	await _wait(0.40)
	Engine.time_scale = 1.0
	get_tree().quit()

func _run_clash_third() -> void:
	game._autoplay = false
	game.start_match()
	await get_tree().process_frame
	_human = _use_human(Vector3(2.0, 0.03, 3.0))
	for p in game.players:
		if p != _human:
			_place(p, Vector3(14.0 if p.team == 0 else -14.0, 0.03, 8.0))
			_neutralize(p)
	game._snap_camera()
	Engine.time_scale = 0.5
	await _wait(0.4)
	_reset_balls()
	var shooter = game.inner_team[0][1]
	var b1 = game.balls[0]
	var b2 = game.balls[1]
	var b3 = game.balls[2]
	for b in game.balls:
		if b != b1 and b != b2 and b != b3:
			b.consume()
	b1.launch(Vector3(-4.0, 1.0, 0.0), Vector3(12.0, 0.0, 0.0), shooter, 0, 20.0)
	b2.launch(Vector3(4.0, 1.0, 0.0), Vector3(-12.0, 0.0, 0.0), shooter, 0, 20.0)
	for _i in range(120):
		await get_tree().physics_frame
		if b1._clash_active or b2._clash_active:
			break
	await _wait(0.20)
	_still("v5_clash3_lock")
	b3.launch(Vector3(0.0, 1.0, -3.0), Vector3(0.0, 0.0, 10.0), shooter, 0, 20.0)
	await _wait(0.35)
	_still("v5_clash3_cancel")
	await _wait(0.60)
	Engine.time_scale = 1.0
	get_tree().quit()

func _run_controlled(slow: bool) -> void:
	game._autoplay = false
	game.start_match()
	await get_tree().process_frame
	_human = _use_human(Vector3(4.0, 0.03, 0.0))
	game._snap_camera()
	if slow:
		Engine.time_scale = 0.35
	await _wait(0.5)

	# 1) Ricochete físico em cadeia.
	var v1 = game.inner_team[1][0]
	var v2 = game.inner_team[1][1]
	_place(v1, Vector3(-4.0, 0.03, 0.0))
	_place(v2, Vector3(10.0, 0.03, 8.0))
	_neutralize(v1)
	_neutralize(v2)
	_set_aim(v1.global_position + Vector3(0.0, 1.0, 0.0))
	_reset_balls()
	var b = game.balls[0]
	b.capture(_human)
	_human.has_ball = true
	_human.held_ball = b
	if _human._held_mesh:
		_human._held_mesh.visible = true
	await _wait(0.35)
	_still("v5_ricochet_hold")
	game._send_mouse_click()
	var ricochet_placed := false
	for _i in range(90):
		await get_tree().physics_frame
		if b.ricochet_count >= 1:
			var d: Vector3 = b.linear_velocity.normalized()
			var p2: Vector3 = b.global_position + d * 1.5
			p2.y = 0.03
			p2.x = clampf(p2.x, -17.0, 17.0)
			p2.z = clampf(p2.z, -8.0, 8.0)
			_place(v2, p2)
			_neutralize(v2)
			ricochet_placed = true
			break
	await _wait(0.5)
	_still("v5_ricochet")
	if not ricochet_placed:
		_neutralize(v2)

	# 2) Tapa / parry por alcance.
	_clear_hands(_human)
	_human.special_points = 1
	_human.hp = 100.0
	_human.catch_cd = 999.0
	_set_aim(Vector3(-6.0, 0.0, 0.0))
	var enemy = game.inner_team[1][0]
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	_reset_balls()
	var pb = game.balls[0]
	pb.launch(Vector3(2.2, 1.0, 0.0), Vector3(18.0, 0.0, 0.0), enemy, 1, 20.0)
	await _wait(0.08)
	game._send_key(KEY_F, true)
	game._send_key(KEY_F, false)
	await _wait(0.35)
	_still("v5_parry")
	await _wait(0.5)

	# 3) Voleio em passe aliado.
	_clear_hands(_human)
	_human.special_points = 0
	_human.catch_cd = 999.0
	var ally = game.inner_team[0][1]
	_place(ally, Vector3(8.0, 0.03, 0.0))
	_place(enemy, Vector3(-8.0, 0.03, 0.0))
	_neutralize(enemy)
	_set_aim(Vector3(-8.0, 1.0, 0.0))
	_reset_balls()
	var vb = game.balls[0]
	vb.launch(Vector3(4.9, 1.1, 0.0), Vector3(-6.0, 1.0, 0.0), ally, 0, 0.0, true, _human)
	await get_tree().physics_frame
	game._send_mouse_click()
	await _wait(0.45)
	_still("v5_volley")
	await _wait(0.5)

	# 4) Invasão aérea (vídeo normal; no slow o foco é tapa/voleio).
	if slow:
		Engine.time_scale = 1.0
		await _wait(0.3)
		get_tree().quit()
		return
	_clear_hands(_human)
	_human.hp = 100.0
	_place(_human, Vector3(2.0, 0.03, 0.0))
	_place(enemy, Vector3(-6.0, 0.03, 0.0))
	_neutralize(enemy)
	_reset_balls()
	_move_key = _key_toward_x(-1.0)
	game._send_key(_move_key, true)
	await get_tree().physics_frame
	game._send_key(KEY_SPACE, true)
	await get_tree().physics_frame
	game._send_key(KEY_SPACE, false)
	await _wait(0.7)
	_still("v5_air_invasion")
	game._send_key(_move_key, false)
	await _wait(0.9)
	_still("v5_air_landing")

	Engine.time_scale = 1.0
	await _wait(0.4)
	get_tree().quit()

func _run_game() -> void:
	game._autoplay = true
	game.start_match()
	Engine.time_scale = 1.0
	await _wait(1.2)
	_still("v5_game_01")
	await _wait(6.0)
	_still("v5_game_02")
	await _wait(6.0)
	_still("v5_game_03")
	await _wait(1.0)
	get_tree().quit()

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _use_human(pos: Vector3) -> Node:
	var h = game.inner_team[0][0]
	game.human = h
	for p in game.players:
		p.set_human(false)
		p.set_physics_process(true)
	h.set_human(true)
	h.set_physics_process(true)
	_place(h, pos)
	h.hp = 100.0
	h.alive = true
	h.catch_cd = 0.0
	h.catch_timer = 0.0
	h.parry_cd = 0.0
	h.parry_timer = 0.0
	h.throw_cd = 0.0
	h._throw_phase = 0
	h.has_ball = false
	h.held_ball = null
	h.special_points = 0
	return h

func _neutralize(p: Node) -> void:
	p.set_physics_process(true)
	p._ai_timer = 999.0
	p._ai_dir = Vector3.ZERO
	p._ai_jump_want = false
	p._ai_jump_cd = 999.0
	p.catch_cd = 999.0
	p.catch_timer = 0.0
	p.parry_cd = 999.0
	p.parry_timer = 0.0
	p.special_points = 0
	p.throw_cd = 999.0
	p._throw_phase = 0
	p.has_ball = false
	p.held_ball = null
	p.velocity = Vector3.ZERO
	p._knockback_vel = Vector3.ZERO

func _place(p: Node, pos: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p._knockback_vel = Vector3.ZERO

func _clear_hands(p: Node) -> void:
	if p.held_ball and is_instance_valid(p.held_ball):
		p.held_ball.drop_at(p.global_position)
	p.has_ball = false
	p.held_ball = null
	if p._held_mesh:
		p._held_mesh.visible = false

func _reset_balls() -> void:
	for b in game.balls:
		if is_instance_valid(b):
			b.reset_to_spawn()

func _set_aim(pos: Vector3) -> void:
	game._lock_aim = true
	game.aim_point = pos
	if game.human:
		game.human.aim_target = pos

func _key_toward_x(target_x: float) -> int:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return KEY_W if target_x < 0.0 else KEY_S
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var dirs := {KEY_W: fwd, KEY_S: -fwd, KEY_D: right, KEY_A: -right}
	var best := KEY_W
	var best_dot := -2.0
	for k in dirs:
		var d: float = (dirs[k] as Vector3).x
		if d * target_x > best_dot:
			best_dot = d * target_x
			best = k
	return best

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _still(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	var path := "res://captures/%s.png" % tag
	var err := img.save_png(path)
	print("STILL ", path, " err=", err)
