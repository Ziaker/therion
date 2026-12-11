extends Node

## COURTSIDE POWER CLASH — gameplay capture runner.
##
## Usage:
##   godot --path . --write-movie captures/v6_clash.avi --fixed-fps 60 \
##     res://tests/clash_capture_runner.tscn -- --cap=duel --theme=panel
##
## It uses the real main scene, the real camera engine and the real HUD.
## No synthetic VFX path: the production PowerClashDirector renders the effect.

var game: Node
var mode := "duel"
var theme := "panel"
var _human: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cap="):
			mode = a.trim_prefix("--cap=")
		elif a.begins_with("--theme="):
			theme = a.trim_prefix("--theme=")
	seed(20261209)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game._autoplay = false
	game.start_match()
	await get_tree().process_frame
	_setup_arena()
	await _wait(0.35)
	match mode:
		"third":
			await _run_third()
		"triple":
			await _run_triple()
		_:
			await _run_duel()


func _setup_arena() -> void:
	_human = game.inner_team[0][0]
	game.human = _human
	for p in game.players:
		p.set_human(false)
		p.set_physics_process(true)
	_human.set_human(true)
	_human.global_position = Vector3(2.0, 0.03, 3.2)
	_human.velocity = Vector3.ZERO
	_human._knockback_vel = Vector3.ZERO
	_human.hp = 100.0
	_human.alive = true
	_human.has_ball = false
	_human.held_ball = null
	_human.catch_cd = 999.0
	_human.parry_cd = 999.0
	_human.throw_cd = 999.0
	for p in game.players:
		if p != _human:
			p.global_position = Vector3(15.0 if p.team == 0 else -15.0, 0.03, 10.0)
			p.velocity = Vector3.ZERO
			p._knockback_vel = Vector3.ZERO
			p._ai_timer = 999.0
			p._ai_dir = Vector3.ZERO
			p._ai_jump_want = false
			p._ai_jump_cd = 999.0
			p.catch_cd = 999.0
			p.parry_cd = 999.0
			p.special_points = 0
			p.throw_cd = 999.0
			p._throw_phase = 0
			p.has_ball = false
			p.held_ball = null
			p.hp = 100.0
			p.alive = true
	game._lock_aim = true
	game.aim_point = Vector3(0.0, 1.1, 0.0)
	_human.aim_target = Vector3(0.0, 1.1, 0.0)
	game._snap_camera()
	if game.hud_controller != null and game.hud_controller.has_method("apply_theme"):
		game.hud_controller.apply_theme(theme, false)
	await get_tree().physics_frame


func _run_duel() -> void:
	_reset_pair()
	var a = game.balls[0]
	var b = game.balls[1]
	var thrower = game.inner_team[0][1]
	a.launch(Vector3(-3.6, 1.0, 0.0), Vector3(11.0, 0.0, 0.0), thrower, 0, 20.0)
	b.launch(Vector3(3.6, 1.0, 0.0), Vector3(-11.0, 0.0, 0.0), thrower, 0, 20.0)
	var started := await _wait_session(150)
	if not started:
		push_error("CLASH_CAP duel session did not start")
		get_tree().quit(2)
		return
	await _wait(0.05)
	_still("v6_clash_start")
	var s = game.power_clash_director.sessions[0]
	if s != null and s.renderer != null:
		print("CLASH_CAP_METRICS ", s.renderer.call("metrics"))
	await _wait(0.85)
	_still("v6_clash_sustain")
	await _wait(0.14)
	_still("v6_clash_release")
	await _wait(0.5)
	_still("v6_clash_after")
	get_tree().quit(0)


func _ensure_balls(n: int) -> void:
	while game.balls.size() < n:
		var b = game.BallScript.new()
		b.name = "TestBall%d" % game.balls.size()
		game.add_child(b)
		b.setup(game, Vector3(30.0 + float(game.balls.size()), 0.0, 0.0))
		game.balls.append(b)


func _run_third() -> void:
	_reset_pair()
	_ensure_balls(3)
	var a = game.balls[0]
	var b = game.balls[1]
	var c = game.balls[2]
	var thrower = game.inner_team[0][1]
	a.launch(Vector3(-3.6, 1.0, 0.0), Vector3(11.0, 0.0, 0.0), thrower, 0, 20.0)
	b.launch(Vector3(3.6, 1.0, 0.0), Vector3(-11.0, 0.0, 0.0), thrower, 0, 20.0)
	var started := await _wait_session(150)
	if not started:
		push_error("CLASH_CAP third session did not start")
		get_tree().quit(2)
		return
	await _wait(0.45)
	_still("v6_clash_third_lock")
	c.launch(Vector3(0.0, 1.0, -3.2), Vector3(0.0, 0.0, 12.0), thrower, 0, 20.0)
	var ended := false
	for _i in range(120):
		await get_tree().physics_frame
		if game.power_clash_director.sessions.is_empty() or bool(game.power_clash_director.sessions[0].ended):
			ended = true
			break
	await _wait(0.06)
	_still("v6_clash_third_cancel")
	await _wait(0.7)
	get_tree().quit(0 if ended else 3)


func _run_triple() -> void:
	_ensure_balls(3)
	_reset_all_balls()
	var a = game.balls[0]
	var b = game.balls[1]
	var c = game.balls[2]
	var thrower = game.inner_team[0][1]
	var dirs := [Vector3(0.0, 0.0, -1.0),
		Vector3(-0.8660254, 0.0, 0.5),
		Vector3(0.8660254, 0.0, 0.5)]
	var speed := 5.0
	var r := 0.62
	a.launch(Vector3(0.0, 1.05, 0.0) + dirs[0] * r, -dirs[0] * speed, thrower, 0, 20.0)
	b.launch(Vector3(0.0, 1.05, 0.0) + dirs[1] * r, -dirs[1] * speed, thrower, 0, 20.0)
	c.launch(Vector3(0.0, 1.05, 0.0) + dirs[2] * r, -dirs[2] * speed, thrower, 0, 20.0)
	var burst := false
	for _i in range(80):
		await get_tree().physics_frame
		if int(game.power_clash_director.get("_last_triple_frame")) >= 0:
			burst = true
			break
	await _wait(0.02)
	_still("v6_triple_impact")
	await _wait(0.30)
	_still("v6_triple_after")
	await _wait(0.4)
	get_tree().quit(0 if burst else 4)


func _reset_pair() -> void:
	_reset_all_balls()
	for b in game.balls:
		if b != game.balls[0] and b != game.balls[1]:
			b.consume()


func _reset_all_balls() -> void:
	for b in game.balls:
		b.reset_to_spawn()
		b.visible = true
		b.set_physics_process(true)
		b.collision_layer = 4
		b.collision_mask = 1 | 4


func _wait_session(max_frames: int) -> bool:
	for _i in range(max_frames):
		await get_tree().physics_frame
		if game.power_clash_director != null and game.power_clash_director.sessions.size() > 0:
			return true
	return false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _still(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	var path := "res://captures/%s_%s.png" % [tag, theme]
	var err := img.save_png(path)
	print("CLASH_CAP_STILL ", path, " err=", err)
